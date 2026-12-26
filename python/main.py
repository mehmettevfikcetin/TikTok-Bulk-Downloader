"""The part of the app that fetches and downloads, as a process of its own.

The window (lib/core/services/backend.dart) starts it and talks to it in lines of
JSON. A question is {"id", "method", "args"}; it is answered by {"id", "result"}
or {"id", "error": {"message"}}. {"event", "data"} comes by itself. The process
ends when the window does.
"""

import argparse
import json
import os
import shutil
import sys
import threading
import traceback
from concurrent.futures import ThreadPoolExecutor

if __name__ == '__main__':
    _options = argparse.ArgumentParser()
    _options.add_argument('--data', required=True, help='where the app keeps its files')
    _options.add_argument('--ffmpeg', help='the program that joins picture and sound')
    _options = _options.parse_args()
    # Read by the modules that this app has in common with the one for Android,
    # where it is the private folder of the app. Needed before they are loaded.
    os.environ['HOME'] = _options.data
    # Besides the certificates of Windows; see requirements.txt.
    _certificates = os.path.join(os.path.dirname(sys.executable), 'cacert.pem')
    if os.path.exists(_certificates):
        os.environ['SSL_CERT_FILE'] = _certificates

import app_errors  # noqa: E402
import queue_store  # noqa: E402
import ytdlp_runner  # noqa: E402
from cookie_file import open_cookies, save_cookies  # noqa: E402
from storage import Storage  # noqa: E402


class _Downloads:
    """Runs the queue in the background: one at a time."""

    def __init__(self, host):
        self._host = host
        self._lock = threading.Lock()
        self._stop = None
        self.running = False

    def start(self, only=None):
        with self._lock:
            if self.running:
                raise RuntimeError('Downloads are already running')
            self.running, self._stop = True, None
        # Not waited for when the window closes: the list is on disk, and so is
        # what there is of the current video.
        threading.Thread(target=self._run, args=(only,), daemon=True).start()

    def stop(self, reason):
        if self.running:
            self._stop = reason

    def requested(self):
        """Asked by downloader.py before each step."""
        return self._stop

    def report(self, payload):
        """Told by downloader.py what is going on."""
        event = json.loads(payload)
        if event['status'] == 'queue_finished':
            self._end = event
        else:
            self._host.tell('download_progress', event)

    def _run(self, only):
        host = self._host
        self._end = {'videoId': '', 'status': 'queue_finished'}
        try:
            host.remember_saved()
            ytdlp_runner.run_queue(
                only, host.ffmpeg, host.unfinished, host.ids_file, self, self, host.storage)
        except Exception as e:  # noqa: BLE001 — the window has to hear of it
            traceback.print_exc()
            host.tell('download_progress', {'videoId': '', 'status': 'error', 'error': str(e)})
        # Whoever hears of the end may start the next one.
        self.running = False
        host.tell('download_progress', self._end)


class Host:
    """Answers the window. `send` takes a message to it, from any thread."""

    def __init__(self, send, data, ffmpeg):
        self._send = send
        self.ffmpeg = ffmpeg
        self.unfinished = os.path.join(data, 'downloads')
        self.ids_file = os.path.join(data, 'downloaded_ids.txt')
        self.storage = Storage(os.path.join(os.path.expanduser('~'), 'Downloads'))
        self._login = os.path.join(data, 'login', 'cookies')
        self._downloads = _Downloads(self)
        ytdlp_runner.set_cookie_path(self._login)

        # Each does one thing after the other, and none keeps the others waiting:
        # fetching a long list takes minutes.
        fetching, queue, engine = self._threads = [
            ThreadPoolExecutor(1, thread_name_prefix=name) for name in ('fetch', 'queue', 'engine')]
        self._methods = {
            'getYtdlpVersion': (engine, ytdlp_runner.get_ytdlp_version),
            'updateEngine': (engine, ytdlp_runner.update_engine),
            'fetchLinks': (fetching, self._fetch_links),
            'loadQueue': (queue, self._load_queue),
            'startDownloads': (queue, self._start_downloads),
            'resumeDownloads': (queue, self._resume_downloads),
            'retryFailedDownloads': (queue, self._retry_failed),
            'retryDownload': (queue, lambda id: self._downloads.start(id)),
            'pauseDownloads': (queue, lambda: self._downloads.stop('pause')),
            'cancelDownloads': (queue, self._cancel_downloads),
            'clearQueue': (queue, self._clear_queue),
            'setFolder': (queue, self._set_folder),
            'findSaved': (queue, lambda id: self.storage.find(id)),
            'oldFolder': (queue, _old_folder),
            'hasLogin': (queue, lambda: open_cookies(self._login) is not None),
            'saveLogin': (queue, lambda cookies: save_cookies(self._login, cookies)),
            'importLogin': (queue, self._import_login),
            'clearLogin': (queue, self._clear_login),
        }
        engine.submit(ytdlp_runner.update_engine_if_due)

    def close(self):
        for threads in self._threads:
            threads.shutdown(wait=True, cancel_futures=True)

    def tell(self, event, data):
        self._send({'event': event, 'data': data})

    def handle(self, question):
        number, method = question['id'], question['method']
        if method not in self._methods:
            self._send({'id': number, 'error': {'message': 'There is no ' + method}})
            return
        threads, function = self._methods[method]
        threads.submit(self._answer, number, function, question.get('args') or {})

    def _answer(self, number, function, args):
        try:
            answer = {'result': function(**args)}
        except Exception as e:  # noqa: BLE001 — the window shows it
            traceback.print_exc()
            answer = {'error': {'message': str(e) or type(e).__name__}}
        self._send({'id': number, **answer})

    # -- the list -------------------------------------------------------------

    def _fetch_links(self, url):
        return ytdlp_runner.fetch_links(url, _Counter(self))

    def _load_queue(self, opening=False):
        running = self._downloads.running
        return {'running': running, 'queue': queue_store.default().load(opening, running)}

    def _start_downloads(self, ids, quality=None):
        self._not_while_downloading()
        queue_store.default().start(ids, quality)
        self._downloads.start()

    def _resume_downloads(self):
        self._not_while_downloading()
        queue_store.default().resume()
        self._downloads.start()

    def _retry_failed(self):
        self._not_while_downloading()
        queue_store.default().retry_failed()
        self._downloads.start()

    def _cancel_downloads(self):
        if self._downloads.running:
            self._downloads.stop('cancel')
        else:
            queue_store.default().cancel()
            shutil.rmtree(self.unfinished, ignore_errors=True)

    def _clear_queue(self):
        self._not_while_downloading()
        queue_store.default().clear()
        shutil.rmtree(self.unfinished, ignore_errors=True)

    def _not_while_downloading(self):
        if self._downloads.running:
            raise RuntimeError('Downloads are running')

    # -- the saved files ------------------------------------------------------

    def _set_folder(self, path, others=(), check=False):
        """With `check`, a folder that does not work is refused. Not when the app
        starts: the drive may be missing, and then nothing shall be saved to some
        other place that the user does not know of."""
        self._not_while_downloading()
        storage = Storage(path, others)
        if check:
            storage.try_out()
        self.storage = storage

    def remember_saved(self):
        """Counts everything that is in the folder as downloaded, also by an
        earlier version of the program."""
        known = set()
        if os.path.exists(self.ids_file):
            with open(self.ids_file, encoding='utf-8') as f:
                known = set(f.read().split())
        new = [i for i in self.storage.list_existing_ids() if i not in known]
        if new:
            with open(self.ids_file, 'a', encoding='utf-8') as f:
                f.write('\n'.join(new) + '\n')

    # -- the login ------------------------------------------------------------

    def _import_login(self, path):
        with open(path, encoding='utf-8-sig', errors='replace') as f:
            cookies = f.read(1024 * 1024)
        if 'tiktok.com\t' not in cookies:
            raise RuntimeError(app_errors.coded('bad_cookies', 'No cookies of TikTok in the file'))
        save_cookies(self._login, cookies)

    def _clear_login(self):
        if os.path.exists(self._login):
            os.remove(self._login)


def _old_folder():
    """Where version 1 of the program saved to on this PC, if it was ever used."""
    try:
        import winreg
        with winreg.OpenKey(
                winreg.HKEY_CURRENT_USER, r'Software\MyCompany\KolayTikTokIndirici') as key:
            path = os.path.normpath(winreg.QueryValueEx(key, 'downloadPath')[0])
    except (ImportError, OSError):
        return None
    if not os.path.isabs(path) or not os.path.isdir(path):
        return None
    return {'path': path, 'videos': len(Storage(path).list_existing_ids())}


class _Counter:
    """Told by link_fetcher.py how many videos were found so far."""

    def __init__(self, host):
        self._host = host

    def report(self, count):
        self._host.tell('link_progress', count)


def _serve():
    # Whatever is printed goes to the log. Only answers go to the window.
    answers, sys.stdout = sys.stdout, sys.stderr
    answers.reconfigure(encoding='utf-8', newline='\n')
    sys.stderr.reconfigure(encoding='utf-8', errors='replace', line_buffering=True)
    sys.stdin.reconfigure(encoding='utf-8')
    lock = threading.Lock()

    def send(message):
        with lock:
            try:
                answers.write(json.dumps(message) + '\n')
                answers.flush()
            except OSError:
                pass  # The window is gone, and this ends too.

    host = Host(send, _options.data, _options.ffmpeg)
    host.tell('ready', None)
    for line in sys.stdin:
        try:
            host.handle(json.loads(line))
        except (ValueError, KeyError, TypeError) as e:
            print('[main] not a question: {!r}'.format(e))
    # Not waiting for anything: a download that is cut off goes on next time.
    sys.stderr.flush()
    os._exit(0)


if __name__ == '__main__':
    _serve()
