"""Tests for updating yt-dlp without a new app release (see test_downloader.py)."""

import hashlib
import importlib.util
import io
import json
import os
import subprocess
import sys
import tempfile
import threading
import time
import unittest
import zipfile
from http.server import BaseHTTPRequestHandler, HTTPServer
from unittest import mock

sys.dont_write_bytecode = True
APP_PYTHON = os.path.abspath(os.path.join(
    os.path.dirname(__file__), '..', '..', 'python'))
sys.path.insert(0, APP_PYTHON)

import engine  # noqa: E402

WHEEL_URL = 'https://files.pythonhosted.org/packages/yt_dlp-9999.1.2-py3-none-any.whl'


REAL_ENGINE = os.path.dirname(importlib.util.find_spec('yt_dlp').origin)


def read(*path):
    with open(os.path.join(*path), encoding='utf-8') as f:
        return f.read()


def wheel():
    out = io.BytesIO()
    with zipfile.ZipFile(out, 'w') as z:
        z.writestr('yt_dlp/__init__.py', '')
        z.writestr('yt_dlp/version.py', "__version__ = '9999.1.2'")
        z.writestr('yt_dlp-9999.1.2.data/data/share/man/yt-dlp.1', 'manual')
    return out.getvalue()


class UpdateTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = os.path.join(tmp.name, 'engine')

    def update(self, current='2026.03.17', served=None, **release):
        """Runs an update against a PyPI that offers version 9999.1.2."""
        release = {'version': '9999.1.2', 'requires_python': '>=3.11', **release}
        answers = {
            engine.RELEASE_URL: json.dumps({
                'info': release,
                'urls': [
                    {'packagetype': 'sdist', 'url': 'https://files.pythonhosted.org/x.tar.gz',
                     'digests': {'sha256': ''}},
                    {'packagetype': 'bdist_wheel', 'url': WHEEL_URL,
                     'digests': {'sha256': hashlib.sha256(wheel()).hexdigest()}},
                ],
            }).encode(),
            WHEEL_URL: wheel() if served is None else served,
        }
        self.requested = []

        def get(url):
            self.requested.append(url)
            return answers[url]

        with mock.patch.object(engine, '_get', get):
            return engine.update(self.root, current)

    def test_a_newer_release_is_installed(self):
        self.assertEqual(self.update(), '9999.1.2')

        self.assertEqual(os.listdir(self.root), ['9999.1.2'])
        self.assertEqual(os.listdir(os.path.join(self.root, '9999.1.2')), ['yt_dlp'])

    def test_nothing_is_downloaded_when_up_to_date(self):
        # The same version, written the way yt-dlp itself writes it.
        self.assertIsNone(self.update(current='9999.01.02'))

        self.assertEqual(self.requested, [engine.RELEASE_URL])

    def test_an_installed_update_is_not_downloaded_twice(self):
        self.update()

        self.assertEqual(self.update(), '9999.1.2')
        self.assertEqual(self.requested, [engine.RELEASE_URL])

    def test_a_release_for_a_newer_python_is_left_alone(self):
        self.assertIsNone(self.update(requires_python='>=3.99'))

    def assert_update_fails(self, **kwargs):
        with self.assertRaises(RuntimeError) as caught:
            self.update(**kwargs)
        self.assertTrue(str(caught.exception).startswith('[[update_failed]]'), caught.exception)

    def test_a_release_that_did_not_start_is_not_tried_again(self):
        engine.refuse(self.root, '9999.1.2')

        self.assertIsNone(self.update())
        self.assertEqual(self.update(version='9999.1.3'), '9999.1.3')

    def test_is_due_once_in_a_while(self):
        day = 24 * 60 * 60
        self.assertTrue(engine.due(self.root, day), 'never looked')
        self.update()
        self.assertFalse(engine.due(self.root, day))

        with mock.patch.object(engine.time, 'time', return_value=time.time() + day + 1):
            self.assertTrue(engine.due(self.root, day))
        with mock.patch.object(engine.time, 'time', return_value=time.time() - day):
            self.assertTrue(engine.due(self.root, day), 'the clock was wrong')

    def test_stays_due_after_a_failure(self):
        self.assert_update_fails(served=b'')

        self.assertTrue(engine.due(self.root, 60))

    def test_a_damaged_note_does_not_matter(self):
        os.makedirs(os.path.dirname(self.root), exist_ok=True)
        with open(self.root + '.json', 'w', encoding='utf-8') as f:
            f.write('{')

        self.assertTrue(engine.due(self.root, 60))
        self.assertEqual(self.update(), '9999.1.2')

    def test_a_damaged_download_is_not_installed(self):
        self.assert_update_fails(served=wheel()[:-10])

        self.assertFalse(os.path.exists(os.path.join(self.root, '9999.1.2')))

    def test_no_connection_is_reported(self):
        with mock.patch.object(engine, 'RELEASE_URL', 'https://127.0.0.1:9/json'), \
                mock.patch.object(engine, 'TRIES', 1), \
                self.assertRaises(RuntimeError) as caught:
            engine.update(self.root, '2026.03.17')

        self.assertTrue(str(caught.exception).startswith('[[update_failed]]'), caught.exception)


class DownloadTest(unittest.TestCase):
    BODY = bytes(range(256)) * 2000

    def download(self, bytes_per_connection):
        """Downloads BODY from a server that hangs up after some bytes."""
        body = self.BODY
        self.starts = starts = []

        class Server(BaseHTTPRequestHandler):
            def do_GET(self):
                start = int(self.headers.get('Range', 'bytes=0-')[6:-1])
                starts.append(start)
                self.send_response(206 if start else 200)
                self.send_header('Content-Length', str(len(body) - start))
                self.end_headers()
                self.wfile.write(body[start:start + bytes_per_connection])

            def log_message(self, *args):
                pass

        server = HTTPServer(('127.0.0.1', 0), Server)
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        with mock.patch.object(engine.time, 'sleep'):
            return engine._get('http://127.0.0.1:{}/'.format(server.server_port))

    def test_a_dropped_download_goes_on_where_it_stopped(self):
        self.assertEqual(self.download(bytes_per_connection=100_000), self.BODY)

        self.assertEqual(self.starts, [0, 100_000, 200_000, 300_000, 400_000, 500_000])

    def test_a_download_that_makes_no_progress_ends(self):
        with self.assertRaises(OSError):
            self.download(bytes_per_connection=0)

        self.assertEqual(len(self.starts), engine.TRIES)


class StartupTest(unittest.TestCase):
    """Starts the app's Python in a fresh process, as Android does."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = tmp.name

    def install(self, version, code=None):
        package = os.path.join(self.home, engine.FOLDER, version, 'yt_dlp')
        os.makedirs(package)
        # Without `code` it is the real yt-dlp under another version, since the
        # rest of the app has to start with it.
        with open(os.path.join(package, '__init__.py'), 'w', encoding='utf-8') as f:
            f.write(code or '__path__.append({!r})\n{}'.format(
                REAL_ENGINE, read(REAL_ENGINE, '__init__.py').replace(
                    'from __future__ import annotations', '')))
        with open(os.path.join(package, 'version.py'), 'w', encoding='utf-8') as f:
            f.write('{}\n__version__ = {!r}'.format(read(REAL_ENGINE, 'version.py'), version))

    def installed(self):
        return os.listdir(os.path.join(self.home, engine.FOLDER))

    def running_version(self, before=''):
        run = subprocess.run(
            [sys.executable, '-B', '-c',
             'import ytdlp_runner\n' + before + '\nprint(ytdlp_runner.get_ytdlp_version())'],
            env={**os.environ, 'HOME': self.home,
                 'PYTHONPATH': os.pathsep.join([APP_PYTHON, os.environ.get('PYTHONPATH', '')])},
            capture_output=True, text=True, timeout=60)
        self.assertEqual(run.returncode, 0, run.stderr)
        return run.stdout.splitlines()[-1]

    def test_the_newest_installed_engine_is_used(self):
        self.install('9999.1.2')
        self.install('9998.1.2')

        self.assertEqual(self.running_version(), '9999.1.2')
        self.assertEqual(self.installed(), ['9999.1.2'], 'the old one only takes up space')

    def test_an_engine_older_than_the_app_is_dropped(self):
        self.install('2020.1.1')

        self.assertNotEqual(self.running_version(), '2020.1.1')
        self.assertEqual(self.installed(), [])

    def test_a_broken_engine_does_not_break_the_app(self):
        self.install('9999.1.2', code='from . import version\nraise RuntimeError("broken")')

        self.assertRegex(self.running_version(), r'^20\d\d\.')
        self.assertEqual(self.installed(), [])
        self.assertFalse(engine.wanted(os.path.join(self.home, engine.FOLDER), '9999.1.2'),
                         'would be fetched again each day')

    RELOAD = '''
import os, sys, link_fetcher
old = link_fetcher.yt_dlp
os.rename(os.path.expandvars('$HOME/new'), os.path.expandvars('$HOME/{}'))
assert ytdlp_runner._newer_engine_is_there()
ytdlp_runner._reload_engine()
assert not ytdlp_runner._newer_engine_is_there()
import downloader, link_fetcher
new = link_fetcher.yt_dlp
assert downloader.yt_dlp is new and issubclass(downloader._Downloader, new.YoutubeDL)
assert new.YoutubeDL({{'quiet': True}}).get_info_extractor('TikTok').suitable(
    'https://www.tiktok.com/@a/video/1')
print('replaced' if new is not old else 'kept')
'''.format(engine.FOLDER)

    def test_a_newer_engine_can_replace_the_running_one(self):
        self.install('9999.1.2')
        os.rename(os.path.join(self.home, engine.FOLDER), os.path.join(self.home, 'new'))

        self.assertEqual(self.running_version(self.RELOAD), '9999.1.2')

    def test_a_broken_one_does_not_replace_the_running_one_for_good(self):
        self.install('9999.1.2', code='raise RuntimeError("broken")')
        os.rename(os.path.join(self.home, engine.FOLDER), os.path.join(self.home, 'new'))

        self.assertRegex(self.running_version(self.RELOAD), r'^20\d\d\.')

    def test_an_engine_that_does_not_fit_the_app_is_not_used(self):
        # It starts, but lacks what link_fetcher.py and downloader.py take from it.
        self.install('9999.1.2', code='from . import version')

        self.assertRegex(self.running_version(), r'^20\d\d\.')
        self.assertEqual(self.installed(), [])


if __name__ == '__main__':
    unittest.main()
