"""Fetches a large file of YouTube in several parts at a time.

YouTube sends each piece at a speed of its own, however much more the connection
could take. The pieces are those that yt-dlp asks for, only not one after the
other, so the site is not asked more often than without this.

What is on disk is always the beginning of the file, as yt-dlp leaves it too.
Anyone can go on from there: this after a pause, another version of the app, or
yt-dlp when something goes wrong here. The last piece is always left to yt-dlp,
which looks at the size and gives the file its name.
"""

import os
import threading
import time
from collections import deque
from urllib.parse import urlsplit

from yt_dlp.networking import Request
from yt_dlp.networking.exceptions import HTTPError, IncompleteRead, TransportError

HOSTS = ('.googlevideo.com',)

# As large as yt-dlp's: YouTube slows down those who ask for more at once.
PIECE = 10 * 1024 * 1024
# More than three made no difference (measured in December 2026).
AT_A_TIME = 3
_BLOCK = 128 * 1024

# About every fourth address is good for the first 20 or 30 MB only, and a new one
# helps. That is so in parts or not: 8 of 35 against 9 of 35, in December 2026.
# When two in a row are refused, there may be another reason: then all goes as
# calmly as before there was this.
_CALM_SECONDS = 60 * 60
_calm_until = 0
_refused = 0


def worth_it(info):
    """Whether this is a large file of YouTube, which has not refused anything lately."""
    host = urlsplit(info.get('url') or '').hostname or ''
    return (
        time.monotonic() >= _calm_until
        and host.endswith(HOSTS)
        and info.get('protocol') in ('http', 'https')
        and not info.get('fragments')
        and (info.get('filesize') or 0) > PIECE * AT_A_TIME)


def fetch(ydl, name, info, report):
    """Fetches all but the end of the file `name`. `report(have)` is told how much
    of it is there; what it raises ends this. So does any trouble, with an
    exception; what has come until then stays."""
    global _refused
    path, size = name + '.part', info['filesize']
    if os.path.exists(name):
        return
    have = os.path.getsize(path) if os.path.exists(path) else 0
    starts = deque(range(have, size, PIECE))
    if len(starts) < 3:
        return
    starts.pop()

    # Before that, YouTube refuses.
    while time.time() < (info.get('available_at') or 0) + 1:
        report(have)
        time.sleep(0.2)

    stop, running = threading.Event(), deque()
    try:
        with open(path, 'ab') as file:
            while starts or running:
                while starts and len(running) < AT_A_TIME:
                    start = starts.popleft()
                    running.append(_Part(ydl, info, start, start + PIECE, stop))
                first = running[0]
                finished = first.done.wait(0.1)
                data = first.take()
                file.write(data)
                have += len(data)
                report(have + sum(part.waiting for part in running))
                if finished:
                    if first.error is not None:
                        raise first.error
                    running.popleft()
    except HTTPError as e:
        _refused += 1
        if _refused > 1 or e.status == 429:
            _calm_down()
        raise
    except ValueError:
        _calm_down()
        raise
    finally:
        stop.set()
    _refused = 0


def _calm_down():
    global _calm_until, _refused
    _calm_until, _refused = time.monotonic() + _CALM_SECONDS, 0


class _Part:
    """The bytes from `start` up to `end`, fetched in a thread of their own."""

    def __init__(self, ydl, info, start, end, stop):
        self._ydl, self._info, self._at, self._end, self._stop = ydl, info, start, end, stop
        self._lock, self._blocks = threading.Lock(), []
        # How much has come that nobody has taken yet.
        self.waiting = 0
        self.error = None
        self.done = threading.Event()
        threading.Thread(target=self._run, name='part', daemon=True).start()

    def take(self):
        """What has come since the last time."""
        with self._lock:
            data = b''.join(self._blocks)
            self._blocks.clear()
            self.waiting = 0
        return data

    def _run(self):
        try:
            try:
                self._fetch()
            except TransportError:
                # Once is no reason to give up. HTTPError is not one of these.
                self._fetch()
        except BaseException as e:  # noqa: BLE001 — whoever waits for this raises it
            self.error = e
        finally:
            self.done.set()

    def _fetch(self):
        if self._stop.is_set():
            return
        size = self._info['filesize']
        with self._ydl.urlopen(Request(self._info['url'], headers={
            **(self._info.get('http_headers') or {}),
            'Accept-Encoding': 'identity',
            'Range': 'bytes={}-{}'.format(self._at, self._end - 1),
        })) as response:
            answer = response.headers.get('Content-Range')
            if answer != 'bytes {}-{}/{}'.format(self._at, self._end - 1, size):
                raise ValueError('asked for {}-{}/{}, got {}'.format(
                    self._at, self._end - 1, size, answer))
            while self._at < self._end and not self._stop.is_set():
                block = response.read(min(_BLOCK, self._end - self._at))
                if not block:
                    raise IncompleteRead(self._at, self._end - self._at)
                with self._lock:
                    self._blocks.append(block)
                    self.waiting += len(block)
                self._at += len(block)
