"""Updates yt-dlp without a new app release.

TikTok changes often and yt-dlp follows within days. A newer yt-dlp is taken
from PyPI, its official source, into the app's private files. The next start of
the app uses it instead of the bundled copy, or ytdlp_runner.py does so at once.
"""

import hashlib
import importlib
import io
import json
import os
import re
import shutil
import sys
import time
import urllib.request
import zipfile

import app_errors


RELEASE_URL = 'https://pypi.org/pypi/yt-dlp/json'
FOLDER = 'yt-dlp-engine'
TRIES = 3

_VERSION_RE = re.compile(r'\d+(\.\d+)+')
_MIN_PYTHON_RE = re.compile(r'>=\s*(\d+)\.(\d+)')


def _parse(version):
    return tuple(int(part) for part in re.findall(r'\d+', version))


def _installed(root):
    """Downloaded versions, newest first."""
    if not os.path.isdir(root):
        return []
    versions = [name for name in os.listdir(root) if _VERSION_RE.fullmatch(name)]
    return sorted(versions, key=_parse, reverse=True)


def _get(url):
    """Download `url`, going on where a dropped connection stopped.

    Gives up after TRIES connections in a row that brought nothing new.
    """
    data = bytearray()
    tries = TRIES
    while True:
        before = len(data)
        try:
            request = urllib.request.Request(url, headers={'Range': 'bytes={}-'.format(before)})
            with urllib.request.urlopen(request, timeout=30) as response:
                if response.status != 206:
                    data.clear()
                while chunk := response.read(64 * 1024):
                    data += chunk
                if not response.length:
                    return bytes(data)
                raise ConnectionError('The connection was closed early')
        except OSError:
            tries = TRIES if len(data) > before else tries - 1
            if tries == 0:
                raise
            time.sleep(1)


def _notes(root):
    """When a release was last looked for, and which one does not work here."""
    try:
        with open(root + '.json', encoding='utf-8') as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def _note(root, **news):
    notes = {**_notes(root), **news}
    os.makedirs(os.path.dirname(root), exist_ok=True)
    with open(root + '.json', 'w', encoding='utf-8') as f:
        json.dump(notes, f)


def due(root, after):
    """Whether the last look for a release was more than `after` seconds ago."""
    # A negative age means that the clock was wrong then, or is now.
    return not 0 <= time.time() - _notes(root).get('looked', 0) < after


def refuse(root, version):
    """Do not download this release again."""
    _note(root, refused=version)


def wanted(root, version):
    return version != _notes(root).get('refused')


def newest(root):
    """The newest version that was downloaded, or None."""
    return next(iter(_installed(root)), None)


def is_newer(version, than):
    return _parse(version) > _parse(than)


def forget(root, modules):
    """Makes room for `activate` in a process that has an engine loaded. The other
    `modules` that use it go as well. Nothing may be running in them."""
    for name in [m for m in sys.modules if m.split('.')[0] in ('yt_dlp', *modules)]:
        del sys.modules[name]
    sys.path[:] = [p for p in sys.path if os.path.dirname(p) != root]
    # It looks for plugins there.
    sys.meta_path[:] = [
        f for f in sys.meta_path if not type(f).__module__.startswith('yt_dlp.')]
    importlib.invalidate_caches()


def activate(root, bundled_version, modules=()):
    """Put the newest downloaded engine in front of the bundled one, if it works
    with the other `modules` of the app.

    Must run before the first `import yt_dlp`.
    """
    for version in _installed(root):
        path = os.path.join(root, version)
        if 'yt_dlp' not in sys.modules and _parse(version) > _parse(bundled_version):
            sys.path.insert(0, path)
            try:
                for name in ('yt_dlp', *modules):
                    importlib.import_module(name)
                continue
            except Exception as e:  # noqa: BLE001 — the bundled engine must still start
                print('[engine] {} does not start: {!r}'.format(version, e))
                forget(root, modules)
                refuse(root, version)
        shutil.rmtree(path, ignore_errors=True)


def update(root, current_version):
    """Install the latest yt-dlp for the next start of the app.

    Returns its version, or None when `current_version` is the latest.
    """
    try:
        release = json.loads(_get(RELEASE_URL))
        version = release['info']['version']
        needs = _MIN_PYTHON_RE.search(release['info'].get('requires_python') or '')
        if (
            not is_newer(version, current_version)
            or not wanted(root, version)
            or needs and sys.version_info < tuple(map(int, needs.groups()))
        ):
            version = None
        elif version not in _installed(root):
            wheel = next(f for f in release['urls'] if f['packagetype'] == 'bdist_wheel')
            _install(root, version, _get(wheel['url']), wheel['digests']['sha256'])
        _note(root, looked=time.time())
        return version
    except Exception as e:  # noqa: BLE001 — every cause ends in the same advice
        print('[engine] update failed: {!r}'.format(e))
        raise RuntimeError(app_errors.coded('update_failed', str(e) or type(e).__name__))


def _install(root, version, wheel, sha256):
    if hashlib.sha256(wheel).hexdigest() != sha256:
        raise ValueError('The download is damaged')
    unfinished = os.path.join(root, 'unfinished')
    shutil.rmtree(unfinished, ignore_errors=True)
    with zipfile.ZipFile(io.BytesIO(wheel)) as z:
        z.extractall(unfinished, [n for n in z.namelist() if n.startswith('yt_dlp/')])
    # Only a complete copy gets a version for its name.
    os.rename(unfinished, os.path.join(root, version))
