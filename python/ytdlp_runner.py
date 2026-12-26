import contextlib
import json
import os
import threading
import traceback
from importlib import metadata
from typing import Optional

import engine

# On Android HOME is the app's private files folder.
_ENGINE_ROOT = os.path.join(os.path.expandvars('$HOME'), engine.FOLDER)
_BUNDLED_VERSION = metadata.version('yt-dlp')

# These use yt_dlp. They are imported where they are needed, since a newer
# engine replaces them too.
_ENGINE_USERS = ('downloader', 'link_fetcher')

engine.activate(_ENGINE_ROOT, _BUNDLED_VERSION, _ENGINE_USERS)

import app_errors  # noqa: E402
import queue_store  # noqa: E402

DAY = 24 * 60 * 60
HOUR = 60 * 60

# What a newer yt-dlp may know how to deal with. See app_errors.py.
_ENGINE_ERRORS = ('extraction_failed', 'rejected', 'unknown')


_cookie_path: Optional[str] = None

_update_lock = threading.Lock()
_use_lock = threading.Lock()
_uses = 0

# The engines that were taken into use while the app was running. If one of them
# still counts as newer, using it again would go on for ever.
_taken = set()


def get_ytdlp_version() -> str:
    import yt_dlp
    return yt_dlp.version.__version__


def update_engine() -> Optional[str]:
    with _update_lock:
        return engine.update(_ENGINE_ROOT, get_ytdlp_version())


def update_engine_if_due():
    """Called at each start of the app. What is found here is used from the next
    start on, or as soon as something fails."""
    if engine.due(_ENGINE_ROOT, DAY):
        try:
            update_engine()
        except RuntimeError as e:
            # Without a connection, for example. There is a next time.
            print('[engine] {}'.format(e))


@contextlib.contextmanager
def _engine_in_use():
    global _uses
    with _use_lock:
        _uses += 1
    try:
        yield
    finally:
        with _use_lock:
            _uses -= 1


def _newer_engine_is_there():
    newest = engine.newest(_ENGINE_ROOT)
    return (
        newest is not None
        and newest not in _taken
        and engine.is_newer(newest, get_ytdlp_version())
    )


def _find_newer_engine():
    """After an error that may come from an old engine: whether there is a newer
    one, which `_reload_engine` can take into use now."""
    if engine.due(_ENGINE_ROOT, HOUR):
        try:
            update_engine()
        except RuntimeError as e:
            print('[engine] {}'.format(e))
    # The caller is one of the uses.
    return _newer_engine_is_there() and _uses == 1


def _reload_engine():
    newest = engine.newest(_ENGINE_ROOT)
    print('[engine] taking {} into use'.format(newest))
    _taken.add(newest)
    engine.forget(_ENGINE_ROOT, _ENGINE_USERS)
    engine.activate(_ENGINE_ROOT, _BUNDLED_VERSION, _ENGINE_USERS)


def set_cookie_path(path: str) -> str:
    global _cookie_path
    _cookie_path = path
    # For a queue that goes on without the app being opened.
    queue_store.default().remember('cookie_path', path)
    return path


def fetch_links(url, progress_callback=None):
    """Fetches a list, keeps it as the new queue and returns it as JSON.

    If the engine turns out to be too old for the link, a newer one gets a try
    before the user hears of it. `progress_callback` is told so with -1.
    """
    with _engine_in_use():
        try:
            videos = _fetch(url, progress_callback)
        except RuntimeError as e:
            if app_errors.code_of(str(e)) not in _ENGINE_ERRORS:
                raise
            if progress_callback is not None and engine.due(_ENGINE_ROOT, HOUR):
                progress_callback.report(-1)
            if not _find_newer_engine():
                raise
            _reload_engine()
            videos = _fetch(url, progress_callback)
    queue_store.default().replace(videos)
    return json.dumps(videos)


def _fetch(url, progress_callback):
    import link_fetcher
    return link_fetcher.fetch_collection_links(url, _cookie_path, progress_callback)


def run_queue(
    only,
    ffmpeg_path,
    output_dir,
    ids_file_path,
    progress_callback,
    stop_check,
    storage_helper,
):
    """Entry point for DownloadService: downloads what is waiting, or just the
    video `only`. Returns when that is done, or when `stop_check` says so."""
    store = queue_store.default()
    try:
        if only is None:
            store.resume()
        with _engine_in_use():
            while _process_queue(
                store=store,
                output_dir=output_dir,
                cookie_path=_cookie_path or store.setting('cookie_path'),
                ffmpeg_path=ffmpeg_path,
                ids_file_path=ids_file_path,
                progress_callback=progress_callback,
                stop_check=stop_check,
                storage_helper=storage_helper,
                only=only,
                renew=_find_newer_engine,
            ):
                _reload_engine()
    except Exception as e:
        traceback.print_exc()
        if only is None:
            store.stopped(app_errors.classify(str(e)))
        raise RuntimeError(app_errors.from_message(str(e))) from e


def _process_queue(**kwargs):
    import downloader
    return downloader.process_queue(**kwargs)
