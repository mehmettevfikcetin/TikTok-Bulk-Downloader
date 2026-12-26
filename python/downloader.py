"""Downloads the queue, one video after the other.

Began as a port of DownloaderThread from reference/tiktok_downloader.py (lines
484-656), with its yt-dlp flags, pause between videos and filename template.
"""

import json
import os
import re
import shutil
import socket
import time
from urllib.parse import urlsplit

import yt_dlp
from yt_dlp.extractor.tiktok import TikTokIE as _TikTokIE
from yt_dlp.networking import Request
from yt_dlp.networking.exceptions import HTTPError
from yt_dlp.utils import mimetype2ext, traverse_obj

import app_errors
import parts
import sites
from cookie_file import open_cookies


# Seconds to wait before each further attempt, by error code. An error that is
# not listed would only happen again.
RETRY_DELAYS = {
    'network': (3, 10),
    'rejected': (10, 30),
    'extraction_failed': (3, 3),
    'unknown': (3, 3),
}

# After this many failures in a row the queue stops: the rest would fail too,
# and going on only gives the site a reason to block the account. Errors that
# are about one video, such as a deleted one, are not counted.
MAX_FAILURES_IN_A_ROW = 5
STOPPING_ERRORS = ('network', 'rejected', 'extraction_failed', 'bad_cookies', 'save_failed')

# What a newer yt-dlp may know how to deal with.
ENGINE_ERRORS = ('extraction_failed', 'rejected', 'unknown')

NETWORK_WAIT_SECONDS = 10 * 60
NETWORK_POLL_SECONDS = 3
INTER_VIDEO_DELAY = 2.0

# YouTube shuts out for up to an hour whoever opens about 300 videos within one.
YOUTUBE_PER_HOUR = 250

PHOTO_TYPES = ('.jpg', '.jpeg', '.webp', '.png', '.heic')


def _log(msg):
    # Chaquopy routes stdout to logcat (tag python.stdout).
    print('[smartskip] ' + str(msg))


def load_downloaded_ids(ids_file_path):
    ids = set()
    if not ids_file_path or not os.path.exists(ids_file_path):
        _log('loaded 0 ledger ids from {}'.format(ids_file_path))
        return ids
    try:
        with open(ids_file_path, 'r', encoding='utf-8') as f:
            for line in f:
                vid = line.strip()
                if vid:
                    ids.add(vid)
    except Exception:
        pass
    _log('loaded {} ledger ids from {}'.format(len(ids), ids_file_path))
    return ids


def save_downloaded_id(ids_file_path, video_id):
    if not ids_file_path or not video_id:
        return
    try:
        os.makedirs(os.path.dirname(ids_file_path), exist_ok=True)
        with open(ids_file_path, 'a', encoding='utf-8') as f:
            f.write(video_id + '\n')
        _log('saved id={} -> {}'.format(video_id, ids_file_path))
    except Exception:
        pass


def load_on_disk_ids(storage_helper):
    """Set of video IDs whose files actually exist in Downloads/TikTok Downloader/.

    The persisted files live in MediaStore, not `output_dir` (which is the
    ephemeral app cache), so disk presence must be queried via the Kotlin
    bridge rather than scanned from the filesystem.
    """
    ids = set()
    if storage_helper is None:
        _log('on_disk: storage_helper is None')
        return ids
    try:
        raw = storage_helper.list_existing_ids()
        try:
            items = list(raw)
        except TypeError:
            # Chaquopy may hand back a java.util.List proxy that isn't directly
            # iterable; fall back to index access.
            items = [raw.get(i) for i in range(raw.size())]
        for vid in items:
            vid = str(vid).strip()
            if vid:
                ids.add(vid)
    except Exception as e:  # noqa: BLE001 — surface the real cause in logcat
        _log('on_disk: list_existing_ids failed: {}'.format(e))
    _log('on_disk {} ids sample={}'.format(len(ids), list(ids)[:5]))
    return ids


def _stop_request(stop_check):
    """'pause', 'cancel', or None to go on. `stop_check` is a Kotlin object with
    `requested()`, or a plain Python callable."""
    if stop_check is None:
        return None
    try:
        return getattr(stop_check, 'requested', stop_check)()
    except Exception:
        return None


class _Stopped(Exception):
    """Ends a download from within, because the user paused or cancelled."""


class TikTokIE(_TikTokIE):
    """Also tells about the pictures of a photo post, of which yt-dlp itself only
    knows the music. It has to have the name of the original to replace it."""

    def _parse_aweme_video_web(self, aweme_detail, *args, **kwargs):
        info = super()._parse_aweme_video_web(aweme_detail, *args, **kwargs)
        # For each picture, the addresses it can be found at.
        info['photos'] = traverse_obj(
            aweme_detail, ('imagePost', 'images', ..., 'imageURL', 'urlList', {list}))
        return info


class _Downloader(yt_dlp.YoutubeDL):
    """Takes note of a pause before each request, not only between videos, and
    leaves the pictures of a photo post to `_download_photos`."""

    def __init__(self, params, stop_check, remux=None):
        super().__init__(params)
        self._stop_check = stop_check
        self._remux = remux
        # The sizes of the files that make up the video, 0 for unknown ones.
        self.part_sizes = []
        self.add_info_extractor(TikTokIE())

    def process_video_result(self, info_dict, download=True):
        if info_dict.get('photos'):
            return info_dict
        if info_dict.get('is_live') or info_dict.get('live_status') == 'is_live':
            raise yt_dlp.utils.DownloadError(app_errors.LIVE)
        return super().process_video_result(info_dict, download)

    def process_info(self, info_dict):
        self.part_sizes = [
            part.get('filesize') or part.get('filesize_approx') or 0
            for part in info_dict.get('requested_formats') or ()]
        return super().process_info(info_dict)

    def _fetch_parts(self, name, info):
        """Fetches most of the file faster than yt-dlp would. When something goes
        wrong, yt-dlp goes on from what is there; but an address that is refused is
        not asked again."""
        def report(have):
            if _stop_request(self._stop_check):
                raise _Stopped()
            for hook in self._progress_hooks:
                hook({'status': 'downloading', 'filename': name,
                      'downloaded_bytes': have, 'total_bytes': info['filesize']})

        try:
            parts.fetch(self, name, info, report)
        except _Stopped:
            raise
        except Exception as e:  # noqa: BLE001 — yt-dlp meets it too, if it matters
            _log('not in parts any more: {}'.format(e))
            if isinstance(e, HTTPError) and e.status in (403, 429):
                raise yt_dlp.utils.DownloadError(
                    'unable to download video data: {}'.format(e)) from e

    def dl(self, name, info, *args, **kwargs):
        if parts.worth_it(info):
            self._fetch_parts(name, info)
        result = super().dl(name, info, *args, **kwargs)
        # Streams come in pieces of a kind that neither the FFmpeg of the app nor
        # every gallery can read. Android itself can.
        if self._remux is not None and _is_transport_stream(name):
            seconds, expected = self._remux(name, name + '.remuxed'), info.get('duration')
            if seconds and expected and seconds < expected * 0.95 - 2:
                os.remove(name + '.remuxed')
                raise yt_dlp.utils.DownloadError(
                    'Only {:.0f} of {:.0f} seconds of the stream could be read'.format(
                        seconds, expected))
            os.replace(name + '.remuxed', name)
        return result

    def urlopen(self, req):
        if _stop_request(self._stop_check):
            raise _Stopped()
        return super().urlopen(req)


def _is_transport_stream(path):
    """Whether it is MPEG-TS: packets of 188 bytes that begin with a G."""
    try:
        with open(path, 'rb') as f:
            return f.read(188 * 3)[::188] == b'GGG'
    except OSError:
        return False


def _overall_percent(part_sizes, number, percent):
    """What `percent` of part `number` is of the whole."""
    if number >= len(part_sizes):
        return percent
    # Where sizes are unknown, the picture comes first and is most of it.
    sizes = part_sizes if all(part_sizes) else [9] + [1] * (len(part_sizes) - 1)
    return int((sum(sizes[:number]) * 100 + sizes[number] * percent) / sum(sizes))


def _emit(callback, payload):
    """Serialize payload to JSON and hand it to a Kotlin reporter.

    Chaquopy does not auto-convert Python dicts to java.util.Map when the
    receiving parameter is typed loosely; a JSON string is unambiguous on
    both sides.
    """
    if callback is None:
        return
    try:
        callback.report(json.dumps(payload, default=str))
    except Exception:
        pass


def _interruptible_sleep(seconds, stop_check):
    """Sleep up to `seconds`, waking every 200ms to check for a stop."""
    if seconds <= 0:
        return
    end = time.time() + seconds
    while True:
        remaining = end - time.time()
        if remaining <= 0:
            return
        if _stop_request(stop_check):
            return
        time.sleep(min(0.2, remaining))


def _is_online(url):
    """Whether the site of this link can be reached."""
    try:
        site = urlsplit(url)
        port = site.port or (80 if site.scheme == 'http' else 443)
        socket.create_connection((site.hostname, port), timeout=5).close()
        return True
    except OSError:
        return False


def _wait_for_network(url, stop_check):
    """True once the site can be reached, False if that takes too long."""
    deadline = time.time() + NETWORK_WAIT_SECONDS
    while time.time() < deadline and not _stop_request(stop_check):
        if _is_online(url):
            return True
        _interruptible_sleep(NETWORK_POLL_SECONDS, stop_check)
    return False


def _size_of(folder):
    return sum(
        os.path.getsize(os.path.join(where, name))
        for where, _, names in os.walk(folder) for name in names)


def _video_dir(output_dir, video_id):
    """Where the unfinished files of one video are kept."""
    return os.path.join(output_dir, re.sub(r'\W', '_', video_id) or '_')


def _build_ydl_opts(
        cookie_path, ffmpeg_path, output_dir, progress_hook, url, video_id, item, quality):
    # A paused download goes on from its unfinished file, which must hold the
    # same format: hence a folder for each.
    outtmpl = os.path.join(
        output_dir, '%(format_id)s', '%(title).30s_{}.%(ext)s'.format(video_id))
    opts = {
        'outtmpl': outtmpl,
        'merge_output_format': 'mp4',
        'fixup': 'force',
        'postprocessor_args': {'ffmpeg': ['-avoid_negative_ts', 'make_zero']},
        'overwrites': False,
        'noplaylist': True,
        'quiet': True,
        'no_warnings': True,
        'ignoreerrors': False,  # we handle errors ourselves so retry logic kicks in
        'retries': 5,
        'fragment_retries': 5,
        # A video with a hole in it is not passed off as a whole one.
        'skip_unavailable_fragments': False,
        'extractor_retries': 3,
        'socket_timeout': 30,
        'cachedir': False,
        'progress_hooks': [progress_hook] if progress_hook else [],
        **sites.options(url, quality),
    }
    if item is not None:
        opts['playlist_items'] = str(item)
    cookies = open_cookies(cookie_path)
    if cookies:
        opts['cookiefile'] = cookies
    if ffmpeg_path:
        opts['ffmpeg_location'] = ffmpeg_path
    return opts


def _download_photos(ydl, info, video_id, output_dir, on_progress):
    """Downloads the pictures that are not there yet. Returns the paths of all."""
    folder = os.path.join(output_dir, 'photos')
    os.makedirs(folder, exist_ok=True)
    files = []
    for number, addresses in enumerate(info['photos'], 1):
        # The id comes last, as in the name of a video: that is how a saved post
        # is recognised.
        name = '%(title).30s_{:02}_{}'.format(number, video_id)
        base = ydl.prepare_filename(info, outtmpl=os.path.join(folder, name))
        path = next((base + ext for ext in PHOTO_TYPES if os.path.exists(base + ext)), None)
        if path is None:
            content, ext = _download_photo(ydl, addresses)
            path = base + ext
            with open(path + '.part', 'wb') as f:
                f.write(content)
            os.replace(path + '.part', path)
        files.append(path)
        on_progress(number * 100 // len(info['photos']))
    return files


def _download_photo(ydl, addresses):
    error = ValueError('Unable to extract the pictures of this post')
    for address in addresses:
        try:
            response = ydl.urlopen(Request(address))
            ext = '.{}'.format(mimetype2ext(response.headers.get('Content-Type')))
            return response.read(), ext if ext in PHOTO_TYPES else '.jpg'
        except _Stopped:
            raise
        except Exception as e:  # noqa: BLE001 — the next address may do
            error = e
    raise error


def download_video(
    video_url,
    video_id,
    output_dir,
    cookie_path,
    ffmpeg_path,
    index,
    total,
    title,
    progress_callback,
    stop_check,
    item=None,
    remux=None,
    quality=None,
):
    """Download a single video or photo post, trying again where that can help.

    `item` tells which video of a post with several it is, counted from 1.
    `remux(source, target)` turns an MPEG-TS file into an MP4 and returns how many
    seconds that has. `quality` is that of sites.py.

    Returns dict: {'status', 'files', 'error'}, where the status is
    'completed', 'error' or 'stopped'. An error also has its 'code', 'offline'
    when the connection did not come back, and 'enough' when the site wants to be
    left alone for a while.
    """
    os.makedirs(output_dir, exist_ok=True)
    captured = {'path': None, 'parts': 0}
    reported = {'percent': 0}

    def _report_percent(percent):
        # What was estimated too high is not taken back.
        if reported['percent'] is not None and percent <= reported['percent']:
            return
        reported['percent'] = percent
        _emit(progress_callback, {
            'videoId': video_id or '',
            'index': index,
            'total': total,
            'percent': percent,
            'status': 'downloading',
            'error': None,
            'title': title or '',
        })

    def _hook(d):
        if _stop_request(stop_check):
            raise _Stopped()

        status = d.get('status')
        if status == 'downloading':
            total_bytes = d.get('total_bytes') or d.get('total_bytes_estimate') or 0
            downloaded = d.get('downloaded_bytes') or 0
            percent = 0
            if total_bytes > 0:
                percent = int(downloaded * 100 / total_bytes)
                if percent > 100:
                    percent = 100
            _report_percent(_overall_percent(ydl.part_sizes, captured['parts'], percent))
        elif status == 'finished':
            captured['parts'] += 1
            info = d.get('info_dict') or {}
            captured['path'] = info.get('_filename') or d.get('filename')

    attempt = 0
    had = _size_of(output_dir)
    while True:
        if _stop_request(stop_check):
            return {'status': 'stopped', 'files': [], 'error': None}
        captured['parts'] = 0
        try:
            opts = _build_ydl_opts(
                cookie_path, ffmpeg_path, output_dir, _hook, video_url, video_id, item, quality)
            with _Downloader(opts, stop_check, remux) as ydl:
                info = ydl.extract_info(video_url, download=True)
                if info.get('entries') is not None:
                    info = next(iter(info['entries']))
                if info.get('photos'):
                    files = _download_photos(ydl, info, video_id, output_dir, _report_percent)
                    return {'status': 'completed', 'files': files, 'error': None}
                requested = ydl.prepare_filename(info)
                base, _ = os.path.splitext(requested)
                merged = base + '.mp4'
                file_path = None
                if os.path.exists(merged):
                    file_path = merged
                elif captured['path'] and os.path.exists(captured['path']):
                    file_path = captured['path']
                else:
                    file_path = requested if os.path.exists(requested) else None

            # Of a photo post on TikTok, the music alone is not what was asked for.
            if file_path and not (info.get('vcodec') == 'none' and sites.is_tiktok(video_url)):
                return {'status': 'completed', 'files': [file_path], 'error': None}
            last_error = (
                'Unable to extract the pictures of this post' if file_path
                else 'File not found after download')
        except _Stopped:
            return {'status': 'stopped', 'files': [], 'error': None}
        except Exception as e:  # noqa: BLE001 — one video must not end the queue
            last_error = str(e)

        code = app_errors.classify(last_error)
        offline = code == 'network' and not _is_online(video_url)
        if offline:
            _emit(progress_callback, {
                'videoId': video_id or '',
                'index': index,
                'total': total,
                'percent': 0,
                'status': 'waiting_network',
                'error': None,
                'title': title or '',
            })
            reported['percent'] = None
            if _wait_for_network(video_url, stop_check):
                continue
            if _stop_request(stop_check):
                return {'status': 'stopped', 'files': [], 'error': None}

        # As long as each address of YouTube brings a large file further, there is
        # no reason to give up. See parts.py.
        have = _size_of(output_dir)
        if code == 'rejected' and sites.is_youtube(video_url) and have >= had + parts.PIECE:
            attempt = 0
        had = max(had, have)

        enough = app_errors.asked_too_often(last_error)
        delays = () if enough else RETRY_DELAYS.get(code, ())
        if offline or attempt == len(delays):
            return {
                'status': 'error',
                'files': [],
                'error': app_errors.from_message(last_error),
                'code': code,
                'offline': offline,
                'enough': enough,
            }
        _interruptible_sleep(delays[attempt], stop_check)
        attempt += 1


def process_queue(
    store,
    output_dir,
    cookie_path,
    ffmpeg_path,
    ids_file_path,
    progress_callback,
    stop_check,
    storage_helper,
    only=None,
    renew=None,
):
    """Downloads what waits in `store` (a QueueStore), or just the video `only`.

    When a video fails for a reason that a newer yt-dlp may not have, `renew`
    looks for one. If there is one, this ends early and returns True: the caller
    takes it into use and calls again, and nobody is told of the failure.

    Each result is written to the store before it is reported, so whoever reads
    the store after a report finds it there.

    `storage_helper` is a Kotlin object exposing:
        copy_to_media_store(cache_file_path, display_name) -> str
        remux_ts(source_path, target_path) -> seconds
    The first is called after each successful download to move the file from the app
    cache into the public Downloads/TikTok Downloader/ folder. It raises when
    the file could not be saved.
    """
    if only is None:
        videos = store.waiting()
        total = store.total()
    else:
        videos = [v for v in [store.video(only)] if v]
        total = len(videos)
    done_before = total - len(videos)

    os.makedirs(output_dir, exist_ok=True)
    _delete_unfinished(output_dir, except_for=store.waiting() + videos)
    # A video the user deleted from the phone is downloaded again.
    saved_ids = load_downloaded_ids(ids_file_path) & load_on_disk_ids(storage_helper)
    _log('queue start: {} of {} videos, {} already saved'.format(
        len(videos), total, len(saved_ids)))
    stats = {'completed': 0, 'skipped': 0, 'error': 0}
    failures_in_a_row = 0
    quality = store.quality()
    slowly = YOUTUBE_PER_HOUR < sum(
        sites.is_youtube(v['url']) and v['id'] not in saved_ids for v in videos)

    for i, entry in enumerate(videos, done_before):
        if _stop_request(stop_check):
            break

        video_id, url, title = entry['id'], entry['url'], entry['title']

        def report(status, percent=0, error=None):
            _emit(progress_callback, {
                'videoId': video_id,
                'index': i,
                'total': total,
                'percent': percent,
                'status': status,
                'error': error,
                'title': title,
            })

        # Those of files that were deleted do not count any more.
        there = store.saved_qualities(video_id) if video_id in saved_ids else set()
        if there and _is_enough(there, quality, alone=total == 1):
            stats['skipped'] += 1
            store.finish(video_id, 'skipped')
            report('skipped', percent=100)
            continue

        begun = time.time()
        report('downloading')
        video_dir = _video_dir(output_dir, video_id)
        result = download_video(
            video_url=url,
            video_id=video_id,
            output_dir=video_dir,
            cookie_path=cookie_path,
            ffmpeg_path=ffmpeg_path,
            index=i,
            total=total,
            title=title,
            progress_callback=progress_callback,
            stop_check=stop_check,
            item=entry['item'],
            remux=getattr(storage_helper, 'remux_ts', None),
            quality=quality,
        )

        if result.get('code') in ENGINE_ERRORS and renew is not None and renew():
            return True

        if result['status'] == 'stopped':
            if only is None and _stop_request(stop_check) == 'cancel':
                store.finish(video_id, 'cancelled')
            break

        if result['status'] == 'completed':
            save_error = None
            for path in result['files']:
                save_error = save_error or _save(storage_helper, path)
            if save_error is not None:
                result = {
                    'status': 'error',
                    'code': 'save_failed',
                    'error': app_errors.coded('save_failed', save_error),
                }

        # Without a connection the unfinished file is still good for later.
        if not result.get('offline'):
            shutil.rmtree(video_dir, ignore_errors=True)

        stats[result['status']] += 1
        if result['status'] == 'completed':
            failures_in_a_row = 0
            save_downloaded_id(ids_file_path, video_id)
            store.remember_qualities(video_id, there | {quality})
            store.finish(video_id, 'completed')
            report('completed', percent=100)
        else:
            store.finish(video_id, 'error', result['error'])
            report('error', error=result['error'])
            if result['code'] in STOPPING_ERRORS:
                failures_in_a_row += 1
            stop = (
                result.get('offline') or result.get('enough')
                or failures_in_a_row == MAX_FAILURES_IN_A_ROW)
            if stop and only is None and store.waiting_count():
                store.stopped(result['code'])
                break

        pause = INTER_VIDEO_DELAY
        if slowly and sites.is_youtube(url):
            pause = max(pause, begun + 3600 / YOUTUBE_PER_HOUR - time.time())
        _interruptible_sleep(pause, stop_check)

    if only is None and _stop_request(stop_check) == 'cancel':
        store.cancel()
        _delete_unfinished(output_dir)

    # A queue may take several runs, so its results are counted over all of them.
    if only is None:
        stats = {status: store.count(status) for status in stats}
    _emit(progress_callback, {
        'videoId': '',
        'index': total,
        'total': total,
        'percent': 100,
        'status': 'queue_finished',
        'error': None,
        'title': '',
        'completed': stats['completed'],
        'skipped': stats['skipped'],
        'errors': stats['error'],
        'waiting': store.waiting_count(),
        'stopReason': store.stop_reason(),
    })
    return False


def _is_enough(saved, wanted, alone):
    """Whether one of the `saved` qualities of a video will do; None is the best.
    Whoever asks for a single video in another quality wants just that. In a list,
    a better one will do."""
    if alone:
        return wanted in saved
    return None in saved or wanted is not None and max(saved) >= wanted


def _save(storage_helper, cached_file):
    """Moves a finished file to the Downloads folder. Returns what went wrong."""
    try:
        if storage_helper.copy_to_media_store(cached_file, os.path.basename(cached_file)):
            return None
        return 'storage returned no file'
    except Exception as e:  # noqa: BLE001 — one video must not end the queue
        return str(e) or type(e).__name__


def _delete_unfinished(output_dir, except_for=()):
    keep = {_video_dir(output_dir, video['id']) for video in except_for}
    for name in os.listdir(output_dir):
        path = os.path.join(output_dir, name)
        if path in keep:
            continue
        if os.path.isdir(path):
            shutil.rmtree(path, ignore_errors=True)
        else:
            os.remove(path)
