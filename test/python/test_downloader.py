"""Tests for the Python that runs inside the app.

From the project root:
    pip install -r python/requirements.txt
    python -m unittest discover -s test/python
"""

import io
import json
import os
import re
import sys
import tempfile
import threading
import unittest
from contextlib import redirect_stderr, redirect_stdout
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from unittest import mock

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(
    os.path.dirname(__file__), '..', '..', 'python'))

import yt_dlp  # noqa: E402
from yt_dlp.extractor.tiktok import TikTokIE  # noqa: E402

import app_errors  # noqa: E402
import downloader  # noqa: E402
import link_fetcher  # noqa: E402
from queue_store import QueueStore  # noqa: E402

VIDEO_URL = 'https://www.tiktok.com/@user/video/123'
COOKIES = (
    '# Netscape HTTP Cookie File\n'
    '.tiktok.com\tTRUE\t/\tTRUE\t1999999999\tsessionid\tDUMMY\n'
)


class Recorder:
    def __init__(self):
        self.events = []

    def report(self, payload):
        self.events.append(json.loads(payload))

    def last_for(self, video_id):
        return [e for e in self.events if e['videoId'] == video_id][-1]


class Storage:
    """Plays the Kotlin FileStorageHelper.PythonBridge."""

    def __init__(self, result='content://1', error=None, existing=()):
        self.result, self.error, self.existing = result, error, list(existing)
        self.saved = {}

    def list_existing_ids(self):
        return self.existing

    def copy_to_media_store(self, path, name):
        if self.error:
            raise self.error
        with open(path, 'rb') as f:
            self.saved[name] = f.read()
        return self.result


class TempDirTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = tmp.name

    def path(self, name):
        return os.path.join(self.dir, name)


class QueueTest(TempDirTest):
    """Runs the queue against a real list on disk."""

    def setUp(self):
        super().setUp()
        self.store = QueueStore(self.path('queue.db'))
        self.addCleanup(self.store.close)
        self.ledger = self.path('ids.txt')
        self.cache = self.path('cache')

    def fill(self, urls):
        self.store.replace([
            {'id': str(i), 'url': url, 'title': '', 'thumbnail': '', 'duration': 0}
            for i, url in enumerate(urls)])
        self.store.start()

    def run_store(self, storage=None, stop_check=None, only=None):
        self.recorder = Recorder()
        with mock.patch.object(downloader, 'INTER_VIDEO_DELAY', 0), \
                redirect_stdout(io.StringIO()):
            downloader.process_queue(
                self.store, self.cache, None, None, self.ledger, self.recorder,
                stop_check, storage or Storage(), only)
        return self.recorder.events[-1]

    def waiting(self):
        return [v['id'] for v in self.store.waiting()]

    def status_of(self, video_id):
        return self.store.video(video_id)['status']


class SavingTest(QueueTest):
    def run_queue(self, storage):
        cached = self.path('clip_123.mp4')
        with open(cached, 'wb') as f:
            f.write(b'video')
        self.store.replace([
            {'id': '123', 'url': VIDEO_URL, 'title': 'clip', 'thumbnail': '', 'duration': 0}])
        self.store.start()
        done = {'status': 'completed', 'files': [cached], 'error': None}
        with mock.patch.object(downloader, 'download_video', return_value=done):
            end = self.run_store(storage)
        return end, self.recorder.last_for('123')

    def test_saved_video_is_reported_as_completed(self):
        end, event = self.run_queue(Storage(result='content://1'))

        self.assertEqual((end['completed'], end['errors']), (1, 0))
        self.assertEqual(event['status'], 'completed')
        self.assertEqual(self.status_of('123'), 'completed')
        with redirect_stdout(io.StringIO()):
            self.assertEqual(downloader.load_downloaded_ids(self.ledger), {'123'})

    def assert_reported_as_save_failure(self, storage):
        end, event = self.run_queue(storage)

        self.assertEqual((end['completed'], end['errors']), (0, 1))
        self.assertEqual(event['status'], 'error')
        self.assertEqual(self.status_of('123'), 'error')
        self.assertTrue(event['error'].startswith('[[save_failed]]'), event['error'])
        self.assertFalse(os.path.exists(self.ledger), 'must not be remembered as downloaded')
        return event

    def test_video_that_was_not_saved_is_an_error(self):
        self.assert_reported_as_save_failure(Storage(result=None))

    def test_the_reason_for_a_failed_save_is_reported(self):
        event = self.assert_reported_as_save_failure(
            Storage(error=OSError('No space left on device')))

        self.assertIn('No space left on device', event['error'])


class CookieFileTest(TempDirTest):
    """yt-dlp writes its cookie jar back on close; that must not reach the file."""

    def setUp(self):
        super().setUp()
        self.cookies = self.path('cookies.txt')
        with open(self.cookies, 'w', encoding='utf-8', newline='\n') as f:
            f.write(COOKIES)

    def test_cookies_cleared_during_a_download_stay_cleared(self):
        seen = {}

        def clear_then_fail(ydl, url, download=True, **_):
            seen['cookies'] = [c.name for c in ydl.cookiejar]
            os.remove(self.cookies)
            raise yt_dlp.utils.DownloadError('ERROR: HTTP Error 404: Not Found')

        with mock.patch.object(yt_dlp.YoutubeDL, 'extract_info', clear_then_fail):
            downloader.download_video(
                VIDEO_URL, '123', self.dir, self.cookies, None, 0, 1, 'clip', None, None)

        self.assertEqual(seen['cookies'], ['sessionid'], 'cookies must still be sent')
        self.assertFalse(os.path.exists(self.cookies))

    def test_cookies_cleared_during_a_fetch_stay_cleared(self):
        def clear_then_return(ydl, url, download=True, **_):
            self.assertEqual([c.name for c in ydl.cookiejar], ['sessionid'])
            os.remove(self.cookies)
            return {'_type': 'playlist', 'entries': [{'id': '1', 'url': VIDEO_URL}]}

        with mock.patch.object(yt_dlp.YoutubeDL, 'extract_info', clear_then_return):
            link_fetcher.fetch_collection_links(VIDEO_URL, self.cookies)

        self.assertFalse(os.path.exists(self.cookies))

    def test_an_unreadable_cookie_file_is_recognised(self):
        for content in ('not a cookie file', '[{"name": "sessionid"}]'):
            with self.subTest(content=content), redirect_stderr(io.StringIO()):
                with open(self.cookies, 'w', encoding='utf-8') as f:
                    f.write(content)

                result = downloader.download_video(
                    VIDEO_URL, '123', self.dir, self.cookies, None, 0, 1, 'clip', None, None)

                self.assertEqual(result['code'], 'bad_cookies', result['error'])

    def test_the_login_of_the_app_is_sent_to_tiktok(self):
        with open(self.cookies, 'w', encoding='utf-8', newline='\n') as f:
            # As cookie_service.dart writes it.
            f.write('# Netscape HTTP Cookie File\n'
                    '.tiktok.com\tTRUE\t/\tTRUE\t0\tttwid\t1%7Ca=b\n'
                    '.tiktok.com\tTRUE\t/\tTRUE\t0\tsessionid\tabc\n')
        sent = []

        def look(ydl, url, **_):
            sent.append(ydl.cookiejar.get_cookie_header(url))
            return {'id': '123'}

        with mock.patch.object(yt_dlp.YoutubeDL, 'extract_info', look):
            link_fetcher.fetch_collection_links(VIDEO_URL, self.cookies)

        self.assertEqual(sent, ['ttwid=1%7Ca=b; sessionid=abc'])

    def test_a_missing_cookie_file_is_ignored(self):
        os.remove(self.cookies)
        entry = {'_type': 'playlist', 'entries': [{'id': '1', 'url': VIDEO_URL}]}

        with mock.patch.object(yt_dlp.YoutubeDL, 'extract_info', return_value=entry):
            videos = link_fetcher.fetch_collection_links(VIDEO_URL, self.cookies)

        self.assertEqual([v['id'] for v in videos], ['1'])


class FetchErrorTest(unittest.TestCase):
    def test_no_connection_is_reported_as_a_network_error(self):
        # Port 9 on this machine refuses connections, like a phone with no internet.
        dead_proxy = dict.fromkeys(
            ('HTTP_PROXY', 'HTTPS_PROXY', 'http_proxy', 'https_proxy'), 'http://127.0.0.1:9')
        with mock.patch.dict(os.environ, dead_proxy), self.assertRaises(RuntimeError) as caught:
            link_fetcher.fetch_collection_links(VIDEO_URL, None)

        self.assertTrue(str(caught.exception).startswith('[[network]]'), caught.exception)

    def test_a_video_that_is_listed_twice_is_fetched_once(self):
        entries = [{'id': '1', 'url': VIDEO_URL}, {'id': '2', 'url': VIDEO_URL},
                   {'id': '1', 'url': VIDEO_URL}]
        listed = {'_type': 'playlist', 'entries': entries}
        with mock.patch.object(yt_dlp.YoutubeDL, 'extract_info', return_value=listed):
            videos = link_fetcher.fetch_collection_links(VIDEO_URL, None)

        self.assertEqual([v['id'] for v in videos], ['1', '2'])

    def test_an_empty_collection_is_reported_as_no_videos(self):
        empty = {'_type': 'playlist', 'entries': []}
        with mock.patch.object(yt_dlp.YoutubeDL, 'extract_info', return_value=empty), \
                self.assertRaises(RuntimeError) as caught:
            link_fetcher.fetch_collection_links(VIDEO_URL, None)

        self.assertTrue(str(caught.exception).startswith('[[no_videos]]'), caught.exception)


class LinkTest(unittest.TestCase):
    def fetch(self, url, *answers):
        """Fetches `url`; yt-dlp gives each of `answers` in turn."""
        self.recorder = []
        progress = mock.Mock(report=self.recorder.append)
        with mock.patch.object(yt_dlp.YoutubeDL, 'extract_info', side_effect=answers) as extract:
            videos = link_fetcher.fetch_collection_links(url, None, progress)
        self.asked_for = [call.args[0] for call in extract.call_args_list]
        return [v['id'] for v in videos]

    def test_links_are_brought_into_the_form_that_yt_dlp_knows(self):
        post = 'https://www.tiktok.com/@user/video/123'
        for link, asked_for in {
            post: post,
            'https://www.tiktok.com/@user/photo/123': post,
            'https://www.tiktok.com/@user/photo/123?lang=tr': post + '?lang=tr',
            'http://tiktok.com/@user/video/123': post,
            'https://m.tiktok.com/@user/video/123': post,
            'https://www.tiktok.com/@user/collection/photo/-1':
                'https://www.tiktok.com/@user/collection/photo/-1',
        }.items():
            with self.subTest(link=link):
                self.fetch(link, {'id': '123', 'formats': []})
                self.assertEqual(self.asked_for, [asked_for])

    def test_short_links_may_lead_to_a_photo_post(self):
        for link in ('https://vm.tiktok.com/ZM1/', 'https://vt.tiktok.com/ZS1/',
                     'https://www.tiktok.com/t/ZT1/'):
            with self.subTest(link=link), mock.patch.object(
                    link_fetcher, '_expand_short_url',
                    return_value='https://www.tiktok.com/@user/photo/123?_r=1'):
                self.fetch(link, {'id': '123', 'formats': []})
                self.assertEqual(self.asked_for, ['https://www.tiktok.com/@user/video/123?_r=1'])

    def test_a_link_that_leads_to_another_one_is_followed(self):
        found = self.fetch(
            VIDEO_URL,
            {'_type': 'url', 'url': 'https://www.tiktok.com/@user', 'ie_key': None},
            {'_type': 'playlist', 'entries': [{'id': '1', 'url': VIDEO_URL}]})

        self.assertEqual(found, ['1'])
        self.assertEqual(self.asked_for[1], 'https://www.tiktok.com/@user')

    def test_yt_dlp_has_the_parts_for_every_kind_of_link(self):
        ydl = yt_dlp.YoutubeDL({'quiet': True})
        for link, part in {
            'https://www.tiktok.com/@user/video/123': 'TikTok',
            'https://www.tiktok.com/@user': 'TikTokUser',
            'https://www.tiktok.com/@user/collection/name-123': 'TikTokCollection',
            'https://www.tiktok.com/@user/live': 'TikTokLive',
            'https://vm.tiktok.com/ZM1': 'TikTokVM',
            'https://www.tiktok.com/explore': 'Generic',
        }.items():
            with self.subTest(link=link):
                found = next(key for key, ie in ydl._ies.items() if ie.suitable(link))
                self.assertEqual(found, part)
                ydl.get_info_extractor(found)

    def test_the_number_of_videos_is_reported_while_they_come_in(self):
        entries = ({'id': str(n), 'url': VIDEO_URL} for n in range(25))

        self.fetch(VIDEO_URL, {'_type': 'playlist', 'entries': entries})

        self.assertEqual(self.recorder, [0, 10, 20])

    def test_a_list_that_breaks_off_is_an_error(self):
        def entries():
            yield {'id': '1', 'url': VIDEO_URL}
            raise yt_dlp.utils.ExtractorError('Unable to download JSON metadata: timed out')

        with self.assertRaises(RuntimeError) as caught:
            self.fetch(VIDEO_URL, {'_type': 'playlist', 'entries': entries()})

        self.assertTrue(str(caught.exception).startswith('[[network]]'), caught.exception)

    def test_a_single_post_is_marked_as_such(self):
        with mock.patch.object(yt_dlp.YoutubeDL, 'extract_info', return_value={
                'id': '123', 'title': 'clip', 'duration': 7,
                'thumbnails': [{'url': 'small'}, {'url': 'large'}]}):
            video, = link_fetcher.fetch_collection_links(VIDEO_URL, None)

        self.assertEqual(video, {
            'id': '123', 'title': 'clip', 'url': VIDEO_URL, 'thumbnail': 'large',
            'duration': 7, 'qualities': None, 'single': 'true'})

    def test_the_cover_is_the_one_that_tiktok_shows(self):
        # The last one is the first frame of the video, which is often black.
        with mock.patch.object(yt_dlp.YoutubeDL, 'extract_info', return_value={
                'id': '123', 'title': 'clip', 'duration': 7, 'thumbnails': [
                    {'id': 'cover', 'url': 'shown'}, {'id': 'dynamicCover', 'url': 'moving'},
                    {'id': 'originCover', 'url': 'first frame'}]}):
            video, = link_fetcher.fetch_collection_links(VIDEO_URL, None)

        self.assertEqual(video['thumbnail'], 'shown')


class ClassifyTest(unittest.TestCase):
    # Wording taken from yt-dlp and its TikTok extractor.
    CASES = {
        'network': [
            "ERROR: [TikTok] 123: Unable to download webpage: <urlopen error [Errno 7] No address associated with hostname>",
            "ERROR: [TikTok] 123: Unable to download webpage: The read operation timed out",
            "ERROR: [TikTok] 123: Unable to download webpage: Failed to resolve 'www.tiktok.com'",
            "ERROR: unable to download video data: [Errno 104] Connection reset by peer",
            "ERROR: [TikTok] 123: Unable to download webpage: [Errno 113] No route to host (caused by TransportError('[Errno 113] No route to host'))",
            "ERROR: [tiktok:user] someone: Unable to download JSON metadata: [SSL: DECRYPTION_FAILED_OR_BAD_RECORD_MAC] decryption failed or bad record mac (_ssl.c:2580)",
        ],
        'login_required': [
            "ERROR: [TikTok] 123: This post may not be comfortable for some audiences. Log in for access. Use --cookies-from-browser or --cookies for the authentication.",
            "ERROR: [tiktok:user] someone: This user's account is private. Log into an account that has access. Use --cookies",
            "ERROR: [TikTok] 123: TikTok is requiring login for access to this content",
            "ERROR: [youtube] 123: Private video. Sign in if you've been granted access to this video",
            "ERROR: [youtube] 123: Sign in to confirm your age. This video may be inappropriate for some users.",
        ],
        'not_found': [
            "ERROR: [TikTok] 123: Video not available, status code 10204",
            "ERROR: [TikTok] 123: Unable to download webpage: HTTP Error 404: Not Found",
            "ERROR: [youtube] 123: Video unavailable. This video has been removed by the uploader",
            "ERROR: [youtube] 123: This video is unavailable",
            "ERROR: [youtube] 123: This live stream recording is not available.",
            "ERROR: [youtube] 123: This video isn't available anymore",
            "ERROR: [twitch:vod] 123: The VOD does not exist",
            "ERROR: [x] 123: This content is no longer available",
        ],
        'bad_cookies': [
            "failed to load cookies",
        ],
        'region_blocked': [
            "ERROR: [TikTok] 123: Your IP address is blocked from accessing this post",
            "ERROR: [youtube] 123: Video unavailable. The uploader has not made this video available in your country",
            "ERROR: [x] 123: This video is not available from your location due to geo restriction",
            "ERROR: [x] 123: This video is not available in your region",
        ],
        'rejected': [
            # It says that nothing is there, and means that it was asked too often.
            "[youtube] abc: Video unavailable. This content isn't available, try again later. "
            'The current session has been rate-limited by YouTube for up to an hour. It is '
            'recommended to use `-t sleep`',
            "ERROR: unable to download video data: HTTP Error 403: Forbidden",
            "ERROR: [TikTok] 123: Unable to download webpage: HTTP Error 429: Too Many Requests",
            "ERROR: [youtube] 123: Sign in to confirm you're not a bot. Use --cookies-from-browser or --cookies for the authentication.",
            "ERROR: [dailymotion] x8jjqzb: Access forbidden.",
        ],
        'unsupported': [
            "ERROR: Unsupported URL: https://www.tiktok.com/@user/photo/123",
            "ERROR: [TikTok] 123: Requested format is not available. Use --list-formats for a list of available formats",
        ],
        'no_videos': [
            "ERROR: [tiktok:user] someone: This account does not have any videos posted",
            "ERROR: [twitter] 123: No video could be found in this tweet",
            "ERROR: [Instagram] 123: There is no video in this post",
            "ERROR: [x] 123: No video formats found!",
        ],
        'live': [
            "This is a live stream",
            "ERROR: [youtube] 123: This live event will begin in 3 hours.",
        ],
        'drm': [
            "ERROR: [DRM] The requested site is known to use DRM protection. It will NOT be supported.",
            "ERROR: [x] 123: This video is DRM protected",
        ],
        'save_failed': [
            "ERROR: unable to write data: [Errno 28] No space left on device",
            "database or disk is full",
        ],
        'extraction_failed': [
            # Code 0 means that TikTok sent a page without the video in it.
            "ERROR: [TikTok] 123: Video not available, status code 0; please report this issue on https://github.com/yt-dlp/yt-dlp/issues?q=",
            "ERROR: [TikTok] 123: Unable to extract universal data for rehydration; please report this issue on https://github.com/yt-dlp/yt-dlp/issues?q=",
            "ERROR: [TikTok] 123: Unexpected response from webpage request",
            "ERROR: [TikTok] 123: Unable to solve JS challenge",
            # yt-dlp asks for a report whenever a site surprised it.
            "ERROR: [x] 123: list index out of range; please report this issue on https://github.com/yt-dlp/yt-dlp/issues?q=",
        ],
        'unknown': [
            "File not found after download",
            # The words that matter must come from the message, not from the id or user name.
            "ERROR: [TikTok] 7404123: Something new",
            "ERROR: [tiktok:user] private.login: Something new",
        ],
    }

    def test_messages_get_the_right_code(self):
        for code, messages in self.CASES.items():
            for message in messages:
                with self.subTest(message=message):
                    self.assertEqual(app_errors.classify(message), code)

    def test_failed_download_carries_its_code(self):
        def fail(ydl, url, download=True, **_):
            raise yt_dlp.utils.DownloadError('ERROR: HTTP Error 403: Forbidden')

        with tempfile.TemporaryDirectory() as tmp, \
                mock.patch.object(downloader, '_interruptible_sleep'), \
                mock.patch.object(yt_dlp.YoutubeDL, 'extract_info', fail):
            result = downloader.download_video(
                VIDEO_URL, '123', tmp, None, None, 0, 1, 'clip', None, None)

        self.assertEqual(result['error'], '[[rejected]] HTTP Error 403: Forbidden')


class IdentityTest(TempDirTest):
    def test_fetching_and_downloading_look_like_the_same_desktop_browser(self):
        seen = []

        def look(ydl, url, download=True, **_):
            seen.append(ydl.params['http_headers']['User-Agent'])
            raise yt_dlp.utils.DownloadError('ERROR: Unsupported URL: x')

        with mock.patch.object(yt_dlp.YoutubeDL, 'extract_info', look):
            downloader.download_video(
                VIDEO_URL, '123', self.dir, None, None, 0, 1, 'clip', None, None)
            with self.assertRaises(RuntimeError):
                link_fetcher.fetch_collection_links(VIDEO_URL, None)

        self.assertEqual(seen[0], seen[1])
        # The cookies come from Firefox, but TikTok sends mobile browsers a
        # page that yt-dlp cannot read.
        self.assertIn('Firefox/', seen[0])
        self.assertNotRegex(seen[0], 'Mobile|Android')


REFUSED = 'ERROR: unable to download video data: HTTP Error 403: Forbidden'
UNREADABLE = 'ERROR: [TikTok] 123: Unable to extract universal data for rehydration'
NO_CONNECTION = "ERROR: [TikTok] 123: Unable to download webpage: Failed to resolve 'www.tiktok.com'"


class RetryTest(TempDirTest):
    def download(self, errors, online=lambda url: True, stop_check=None):
        """yt-dlp fails with each of `errors` in turn and then succeeds."""
        errors = list(errors)
        self.calls = 0
        self.pauses = []
        self.recorder = Recorder()

        def extract(ydl, url, download=True, **_):
            self.calls += 1
            if errors:
                raise yt_dlp.utils.DownloadError(errors.pop(0))
            info = {'id': '123', 'title': 'clip', 'ext': 'mp4'}
            os.makedirs(os.path.dirname(ydl.prepare_filename(info)), exist_ok=True)
            with open(ydl.prepare_filename(info), 'wb') as f:
                f.write(b'video')
            return info

        with mock.patch.object(yt_dlp.YoutubeDL, 'extract_info', extract), \
                mock.patch.object(downloader, '_is_online', online), \
                mock.patch.object(downloader, '_interruptible_sleep',
                                  lambda seconds, _: self.pauses.append(seconds)):
            return downloader.download_video(
                VIDEO_URL, '123', self.dir, None, None, 0, 1, 'clip',
                self.recorder, stop_check)

    def test_a_refused_request_is_tried_again_after_a_longer_pause(self):
        self.assertEqual(self.download([UNREADABLE])['status'], 'completed')
        short = self.pauses[0]
        self.assertEqual(self.download([REFUSED])['status'], 'completed')

        self.assertGreater(self.pauses[0], short)

    def test_a_dropped_connection_is_tried_again(self):
        result = self.download(['ERROR: unable to download video data: Connection reset by peer'])

        self.assertEqual(result['status'], 'completed')

    def test_attempts_are_limited(self):
        result = self.download([REFUSED] * 10)

        self.assertEqual((result['status'], result['code']), ('error', 'rejected'))
        self.assertEqual(self.calls, 3)

    def test_errors_that_would_repeat_are_not_tried_again(self):
        for error in (
            'ERROR: [TikTok] 123: Your IP address is blocked from accessing this post',
            'ERROR: [TikTok] 123: TikTok is requiring login for access to this content',
            'ERROR: Unsupported URL: https://www.tiktok.com/@user/photo/123',
        ):
            with self.subTest(error=error):
                self.assertEqual(self.download([error])['status'], 'error')
                self.assertEqual((self.calls, self.pauses), (1, []))

    def test_outages_are_waited_out_and_do_not_use_up_attempts(self):
        online = iter([False, False, True] * 4)

        result = self.download([NO_CONNECTION] * 4, online=lambda url: next(online))

        self.assertEqual(result['status'], 'completed')
        self.assertEqual(self.recorder.last_for('123')['status'], 'waiting_network')

    def test_gives_up_when_the_connection_does_not_return(self):
        with mock.patch.object(downloader, 'NETWORK_WAIT_SECONDS', 0):
            result = self.download([NO_CONNECTION] * 10, online=lambda url: False)

        self.assertEqual((result['status'], result['code']), ('error', 'network'))
        self.assertTrue(result['offline'])
        self.assertEqual(self.calls, 1)

    def test_waiting_for_the_connection_can_be_stopped(self):
        checks = iter([False, False])

        result = self.download(
            [NO_CONNECTION], online=lambda url: False, stop_check=lambda: next(checks, True))

        self.assertEqual(result['status'], 'stopped')


class TooOftenTest(TempDirTest):
    def test_nothing_is_tried_again_when_the_site_was_asked_too_often(self):
        calls = []

        def extract(*_, **__):
            calls.append(1)
            raise yt_dlp.utils.DownloadError(
                "ERROR: [youtube] abc: Video unavailable. This content isn't available, try "
                'again later. The current session has been rate-limited by YouTube for up to an hour')

        with mock.patch.object(yt_dlp.YoutubeDL, 'extract_info', extract), \
                mock.patch.object(downloader, 'RETRY_DELAYS', {'rejected': (0, 0)}):
            result = downloader.download_video(
                'https://youtu.be/abc', '1', self.dir, None, None, 0, 1, '', Recorder(), None)

        self.assertEqual((result['code'], result['enough'], len(calls)), ('rejected', True, 1))


class StopTest(QueueTest):
    @staticmethod
    def failed(code, **extra):
        return {'status': 'error', 'files': [], 'code': code,
                'error': app_errors.coded(code), **extra}

    def run_queue(self, results, storage=None):
        """`results` holds what becomes of each video: an error, or None when it is saved."""
        self.fill([VIDEO_URL] * len(results))
        results = iter(results)
        self.attempts = 0

        def download(**arguments):
            self.attempts += 1
            result = next(results)
            if result:
                return result
            path = self.path('clip.mp4')
            with open(path, 'wb') as f:
                f.write(b'video')
            return {'status': 'completed', 'files': [path], 'error': None}

        with mock.patch.object(downloader, 'download_video', download):
            return self.run_store(storage)

    def test_stops_when_tiktok_keeps_refusing(self):
        end = self.run_queue([self.failed('rejected')] * 8)

        self.assertEqual((end['status'], end['stopReason']), ('queue_finished', 'rejected'))
        self.assertEqual(self.attempts, 5)
        self.assertEqual((end['errors'], end['waiting']), (5, 3))
        self.assertEqual(self.waiting(), ['5', '6', '7'])

    def test_stops_when_nothing_can_be_saved(self):
        end = self.run_queue([None] * 8, Storage(error=OSError('No space left')))

        self.assertEqual((end['stopReason'], self.attempts), ('save_failed', 5))

    def test_stops_at_once_when_the_site_was_asked_too_often(self):
        end = self.run_queue([self.failed('rejected', enough=True)] * 3)

        self.assertEqual((end['stopReason'], self.attempts), ('rejected', 1))
        self.assertEqual(self.waiting(), ['1', '2'])

    def test_a_long_list_of_youtube_stays_below_what_youtube_allows(self):
        def pauses(url, count, saved=0):
            self.fill([url] * count)
            with open(self.ledger, 'w', encoding='utf-8') as f:
                f.write(''.join('{}\n'.format(i) for i in range(saved)))
            path = self.path('clip.mp4')

            def download(**_):
                with open(path, 'wb'):
                    pass
                return {'status': 'completed', 'files': [path], 'error': None}

            with mock.patch.object(downloader, 'download_video', download), \
                    mock.patch.object(downloader, '_interruptible_sleep') as sleep, \
                    mock.patch.object(downloader, 'YOUTUBE_PER_HOUR', 20), \
                    redirect_stdout(io.StringIO()):
                downloader.process_queue(
                    self.store, self.cache, None, None, self.ledger, Recorder(), None,
                    Storage(existing=[str(i) for i in range(saved)]))
            return {round(call.args[0] / 10) * 10 for call in sleep.call_args_list}

        youtube = 'https://www.youtube.com/watch?v=abc'
        self.assertEqual(pauses(youtube, 21), {180})
        self.assertEqual(pauses(youtube, 20), {0}, 'as always')
        self.assertEqual(pauses(youtube, 25, saved=5), {0}, 'those are not asked for')
        self.assertEqual(pauses(VIDEO_URL, 30), {0}, 'TikTok has nothing to do with it')

    def test_a_saved_video_starts_the_count_again(self):
        four = [self.failed('rejected')] * 4

        end = self.run_queue(four + [None] + four)

        self.assertIsNone(end['stopReason'])
        self.assertEqual(self.attempts, 9)

    def test_deleted_or_private_videos_do_not_stop_the_queue(self):
        end = self.run_queue([self.failed('region_blocked'), self.failed('login_required')] * 4)

        self.assertIsNone(end['stopReason'])
        self.assertEqual(self.attempts, 8)

    def test_stops_at_once_when_the_connection_did_not_return(self):
        end = self.run_queue([self.failed('network', offline=True)] * 3)

        self.assertEqual((end['stopReason'], self.attempts), ('network', 1))

    def test_has_not_stopped_early_when_no_video_was_left(self):
        end = self.run_queue([self.failed('rejected')] * 5)

        self.assertIsNone(end['stopReason'])


class RenewTest(QueueTest):
    """A video that cannot be read waits for a newer yt-dlp, if there is one."""

    def run_failing(self, code, renew, only=None):
        def download(*_, **__):
            return {'status': 'error', 'files': [], 'code': code, 'error': '[[{}]]'.format(code)}

        self.recorder = Recorder()
        with mock.patch.object(downloader, 'INTER_VIDEO_DELAY', 0), \
                mock.patch.object(downloader, 'download_video', download), \
                redirect_stdout(io.StringIO()):
            return downloader.process_queue(
                self.store, self.cache, None, None, self.ledger, self.recorder,
                None, Storage(), only, renew)

    def test_the_video_waits_and_nothing_is_reported(self):
        self.fill([VIDEO_URL] * 2)

        self.assertTrue(self.run_failing('extraction_failed', lambda: True))

        self.assertEqual(self.waiting(), ['0', '1'])
        self.assertEqual({e['status'] for e in self.recorder.events}, {'downloading'})

    def test_a_single_video_too(self):
        self.fill([VIDEO_URL])
        self.store.finish('0', 'error', 'x')

        self.assertTrue(self.run_failing('extraction_failed', lambda: True, only='0'))

    def test_without_a_newer_one_it_has_failed(self):
        self.fill([VIDEO_URL])

        self.assertFalse(self.run_failing('extraction_failed', lambda: False))

        self.assertEqual(self.status_of('0'), 'error')
        self.assertEqual(self.recorder.events[-1]['status'], 'queue_finished')

    def test_other_errors_do_not_ask_for_one(self):
        self.fill([VIDEO_URL])
        asked = []

        self.run_failing('not_found', lambda: asked.append(1) or True)

        self.assertEqual((asked, self.status_of('0')), ([], 'error'))


class ClipServer:
    """Serves clips like TikTok's file servers, which can continue in the middle."""

    def __init__(self, test):
        self.content = os.urandom(1024) * 2048
        self.requests = []
        outer = self

        class Handler(BaseHTTPRequestHandler):
            def do_HEAD(self):
                self.answer(body=False)

            def do_GET(self):
                self.answer(body=True)

            def answer(self, body):
                if 'missing' in self.path:
                    return self.send_error(404)
                asked = re.match(r'bytes=(\d+)-', self.headers.get('Range') or '')
                start = int(asked.group(1)) if asked else 0
                if body:
                    outer.requests.append((self.path, start))
                self.send_response(206 if asked else 200)
                self.send_header('Content-Type', (
                    'image/jpeg' if 'photo' in self.path else 'video/mp4'))
                self.send_header('Content-Length', str(len(outer.content) - start))
                if asked:
                    self.send_header('Content-Range', 'bytes {}-{}/{}'.format(
                        start, len(outer.content) - 1, len(outer.content)))
                self.end_headers()
                if body:
                    try:
                        self.wfile.write(outer.content[start:])
                    except OSError:
                        pass  # the app hung up

            def log_message(self, *_):
                pass

        server = ThreadingHTTPServer(('127.0.0.1', 0), Handler)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        test.addCleanup(server.server_close)
        test.addCleanup(server.shutdown)
        self.address = 'http://127.0.0.1:{}/'.format(server.server_port)

    def url(self, name):
        return self.address + name + '.mp4'


class PauseTest(QueueTest):
    def setUp(self):
        super().setUp()
        self.server = ClipServer(self)
        self.fill([self.server.url(name) for name in 'abc'])
        self.storage = Storage()

    def halfway(self, what):
        """Asks for `what` once a good part of the first video is there."""
        def check():
            return what if any(e['percent'] >= 20 for e in self.recorder.events) else None
        return check

    def files_in_cache(self):
        return [name for _, _, names in os.walk(self.cache) for name in names]

    def test_a_paused_video_continues_where_it_was(self):
        end = self.run_store(self.storage, self.halfway('pause'))
        self.assertEqual((end['waiting'], end['stopReason']), (3, None))
        self.assertEqual(self.waiting(), ['0', '1', '2'])
        self.assertEqual(self.storage.saved, {})
        self.server.requests.clear()

        self.run_store(self.storage)

        starts = [start for path, start in self.server.requests if path == '/a.mp4']
        self.assertGreater(max(starts), len(self.server.content) // 10)
        self.assertEqual(self.waiting(), [])
        self.assertEqual(self.storage.saved, dict.fromkeys(
            ['a_0.mp4', 'b_1.mp4', 'c_2.mp4'], self.server.content))

    def test_progress_goes_on_counting_after_a_pause(self):
        self.store.finish('0', 'completed')

        self.run_store(self.storage)

        first = self.recorder.events[0]
        self.assertEqual((first['videoId'], first['index'], first['total']), ('1', 1, 3))
        self.assertEqual(self.recorder.events[-1]['completed'], 3)

    def test_pausing_between_videos_loses_nothing(self):
        end = self.run_store(self.storage, lambda: 'pause')

        self.assertEqual((end['waiting'], self.server.requests), (3, []))

    def test_pausing_does_not_wait_for_a_slow_answer(self):
        checks = iter([None, None])

        self.run_store(self.storage, lambda: next(checks, 'pause'))

        self.assertEqual(self.server.requests, [], 'asked for a page after the pause')
        self.assertEqual(self.waiting(), ['0', '1', '2'])

    def test_cancelling_drops_the_rest_and_the_unfinished_file(self):
        end = self.run_store(self.storage, self.halfway('cancel'))

        self.assertEqual((end['waiting'], self.waiting()), (0, []))
        self.assertEqual((self.status_of('0'), self.status_of('1')), ('cancelled', None))
        self.assertEqual(self.files_in_cache(), [])

    def test_nothing_stays_in_the_cache_after_a_full_run(self):
        self.run_store(self.storage)

        self.assertEqual(self.files_in_cache(), [])

    def test_unfinished_files_of_a_replaced_list_are_deleted(self):
        self.run_store(self.storage, self.halfway('pause'))
        self.assertNotEqual(self.files_in_cache(), [])
        self.store.replace([])

        self.run_store(self.storage)

        self.assertEqual(self.files_in_cache(), [])

    def test_retrying_one_video_leaves_the_others_waiting(self):
        self.store.finish('0', 'error', 'x')

        end = self.run_store(self.storage, only='0')

        self.assertEqual(self.status_of('0'), 'completed')
        self.assertEqual((end['waiting'], self.waiting()), (2, ['1', '2']))

    def test_retrying_one_video_keeps_the_reason_the_queue_stopped_for(self):
        self.store.finish('0', 'error', 'x')
        self.store.stopped('rejected')

        end = self.run_store(self.storage, only='0')

        self.assertEqual(end['stopReason'], 'rejected')

    def test_a_retry_that_is_paused_stays_failed(self):
        self.store.finish('0', 'error', 'x')

        self.run_store(self.storage, self.halfway('pause'), only='0')

        self.assertEqual(self.status_of('0'), 'error')

    def test_progress_is_reported_once_per_percent(self):
        self.run_store(self.storage)

        percents = [e['percent'] for e in self.recorder.events
                    if e['videoId'] == '0' and e['status'] == 'downloading']
        self.assertEqual(percents, sorted(set(percents)))


    def test_shows_that_it_goes_on_when_the_connection_is_back(self):
        real, errors = yt_dlp.YoutubeDL.extract_info, [NO_CONNECTION]

        def extract(ydl, url, download=True, **_):
            if errors:
                raise yt_dlp.utils.DownloadError(errors.pop())
            return real(ydl, url, download)

        with mock.patch.object(yt_dlp.YoutubeDL, 'extract_info', extract), \
                mock.patch.object(downloader, '_is_online', side_effect=[False, True]):
            self.run_store(self.storage)

        shown = [(e['status'], e['percent']) for e in self.recorder.events]
        self.assertEqual(shown[:3], [
            ('downloading', 0), ('waiting_network', 0), ('downloading', 0)])


class SkipTest(QueueTest):
    def setUp(self):
        super().setUp()
        self.server = ClipServer(self)
        self.fill([self.server.url(name) for name in 'ab'])
        with open(self.ledger, 'w', encoding='utf-8') as f:
            f.write('0\n1\n')

    def test_only_videos_that_are_still_on_the_phone_are_skipped(self):
        end = self.run_store(Storage(existing=['0']))

        self.assertEqual((self.status_of('0'), self.status_of('1')), ('skipped', 'completed'))
        self.assertEqual((end['skipped'], end['completed']), (1, 1))

    def test_a_long_list_of_saved_videos_is_passed_quickly(self):
        self.fill([VIDEO_URL] * 2000)
        ids = [str(i) for i in range(2000)]
        with open(self.ledger, 'w', encoding='utf-8') as f:
            f.write('\n'.join(ids))

        with mock.patch('time.sleep') as sleep:
            end = self.run_store(Storage(existing=ids))

        self.assertEqual(end['skipped'], 2000)
        self.assertEqual(sum(call.args[0] for call in sleep.call_args_list), 0)


class PhotoPostTest(QueueTest):
    """A post with pictures instead of a video, as TikTok's page describes it."""

    def setUp(self):
        super().setUp()
        self.server = ClipServer(self)
        self.storage = Storage()
        self.pictures = [['photo1'], ['photo2'], ['photo3']]
        self.store.replace([{
            'id': '123', 'url': VIDEO_URL, 'title': 'Trip', 'thumbnail': '', 'duration': 0}])
        self.store.start()

    def run_post(self, stop_check=None):
        page = {
            'id': '123',
            'desc': 'Trip',
            'video': {'duration': 0},
            'music': {'playUrl': self.server.url('music') + '?mime_type=audio_mpeg'},
            'imagePost': {'images': [
                {'imageURL': {'urlList': [self.server.address + name for name in names]}}
                for names in self.pictures]},
        }
        if not self.pictures:
            del page['imagePost']
        with mock.patch.object(
                TikTokIE, '_extract_web_data_and_status', return_value=(page, 0)), \
                mock.patch.object(downloader, 'RETRY_DELAYS', {}), \
                redirect_stderr(io.StringIO()):
            return self.run_store(self.storage, stop_check)

    def asked_for(self):
        return [path for path, _ in self.server.requests]

    def test_all_pictures_are_saved_instead_of_the_music(self):
        self.run_post()

        self.assertEqual(self.status_of('123'), 'completed')
        self.assertEqual(self.storage.saved, dict.fromkeys(
            ['Trip_01_123.jpg', 'Trip_02_123.jpg', 'Trip_03_123.jpg'], self.server.content))
        self.assertEqual(self.asked_for(), ['/photo1', '/photo2', '/photo3'])

    def test_progress_counts_the_pictures(self):
        self.run_post()

        percents = [e['percent'] for e in self.recorder.events if e['status'] == 'downloading']
        self.assertEqual(percents, [0, 33, 66, 100])

    def test_each_picture_has_more_than_one_address(self):
        self.pictures[1] = ['missing-photo', 'photo2']

        self.run_post()

        self.assertEqual(len(self.storage.saved), 3)

    def test_nothing_is_saved_when_a_picture_is_missing(self):
        self.pictures[2] = ['missing-photo']

        self.run_post()

        self.assertEqual(self.status_of('123'), 'error')
        self.assertEqual(self.recorder.last_for('123')['error'], '[[not_found]] HTTP Error 404: Not Found')
        self.assertEqual(self.storage.saved, {})
        self.assertFalse(os.path.exists(self.ledger))

    def test_a_paused_post_goes_on_with_the_pictures_that_are_left(self):
        self.run_post(lambda: 'pause' if len(self.server.requests) == 2 else None)
        self.assertEqual(self.waiting(), ['123'])
        self.server.requests.clear()

        self.run_post()

        self.assertEqual(self.asked_for(), ['/photo3'])
        self.assertEqual(len(self.storage.saved), 3)

    def test_the_music_alone_does_not_pass_for_the_post(self):
        # What is left if an updated engine no longer tells about the pictures.
        self.pictures = []

        self.run_post()

        error = self.recorder.last_for('123')['error']
        self.assertTrue(error.startswith('[[extraction_failed]]'), error)
        self.assertEqual(self.storage.saved, {})


if __name__ == '__main__':
    unittest.main()
