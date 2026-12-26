"""Tests for fetching a large file in several parts at a time."""

import contextlib
import io
import os
import re
import sys
import tempfile
import threading
import time
import unittest
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from unittest import mock

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(
    os.path.dirname(__file__), '..', '..', 'python'))

import downloader  # noqa: E402
import parts  # noqa: E402

PIECE = 64 * 1024


class VideoServer:
    """Serves one large file by pieces, as YouTube does. `behave(number, start)`
    may answer 'refuse', 'too many', 'cut', 'whole', 'other' or 'slow'."""

    def __init__(self, test):
        self.content = os.urandom(PIECE * 12 + 777)
        self.behave = lambda number, start: None
        self.requests, self.at_a_time, self.most = [], 0, 0
        self.addresses = []
        lock, outer = threading.Lock(), self

        class Handler(BaseHTTPRequestHandler):
            def do_GET(self):
                asked = re.match(r'bytes=(\d+)-(\d*)', self.headers.get('Range') or '')
                start = int(asked[1]) if asked else 0
                size = len(outer.content)
                end = min(int(asked[2]) if asked and asked[2] else size - 1, size - 1)
                with lock:
                    outer.requests.append((start, end))
                    outer.addresses.append(self.path)
                    outer.at_a_time += 1
                    outer.most = max(outer.most, outer.at_a_time)
                    how = outer.behave(len(outer.requests), start)
                try:
                    self.answer(how, start, end, size)
                except OSError:
                    pass  # the app hung up
                finally:
                    with lock:
                        outer.at_a_time -= 1

            def answer(self, how, start, end, size):
                if how in ('refuse', 'too many'):
                    return self.send_error(403 if how == 'refuse' else 429)
                if how == 'whole':
                    start, end = 0, size - 1
                self.send_response(200 if how == 'whole' else 206)
                self.send_header('Content-Length', str(end - start + 1))
                if how != 'whole':
                    self.send_header('Content-Range', 'bytes {}-{}/{}'.format(
                        start, end, size + 5 if how == 'other' else size))
                self.end_headers()
                body = outer.content[start:end + 1]
                time.sleep(0.02)
                half = len(body) // 2
                self.wfile.write(body[:half])
                self.wfile.flush()
                if how == 'cut':
                    return self.connection.close()
                if how == 'slow':
                    time.sleep(0.6)
                self.wfile.write(body[half:])

            def log_message(self, *_):
                pass

        class Server(ThreadingHTTPServer):
            def handle_error(self, *_):
                pass

        server = Server(('127.0.0.1', 0), Handler)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        test.addCleanup(server.server_close)
        test.addCleanup(server.shutdown)
        self.url = 'http://127.0.0.1:{}/videoplayback'.format(server.server_port)


class PartsBase(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory(ignore_cleanup_errors=True)
        self.addCleanup(folder.cleanup)
        self.name = os.path.join(folder.name, 'video.f299.mp4')
        self.server = VideoServer(self)
        self.stop = None
        self.seen = []
        for patch in (mock.patch.object(parts, 'PIECE', PIECE),
                      mock.patch.object(parts, 'HOSTS', ('127.0.0.1',)),
                      mock.patch.object(parts, '_calm_until', 0),
                      mock.patch.object(parts, '_refused', 0)):
            patch.start()
            self.addCleanup(patch.stop)

    def info(self, **more):
        return {
            'id': '1', 'title': 'a', 'ext': 'mp4', 'format_id': '299', 'protocol': 'https',
            'url': self.server.url, 'filesize': len(self.server.content), 'http_headers': {},
            'downloader_options': {'http_chunk_size': PIECE}, **more}

    def download(self, **more):
        """As `downloader` does it; what yt-dlp says about it."""
        def hook(d):
            if self.stop and self.stop(d):
                self.stopped = True
                raise downloader._Stopped()
            self.seen.append((d['status'], d.get('downloaded_bytes'), d.get('total_bytes')))

        self.stopped = False
        with downloader._Downloader({
                'quiet': True, 'no_warnings': True, 'noprogress': True, 'retries': 2,
                'overwrites': False, 'progress_hooks': [hook],
                'logger': mock.Mock()}, lambda: self.stopped) as ydl:
            return ydl.dl(self.name, self.info(**more))

    def assert_whole(self):
        with open(self.name, 'rb') as f:
            self.assertTrue(f.read() == self.server.content, 'the file is not the same')
        self.assertEqual(os.listdir(os.path.dirname(self.name)), ['video.f299.mp4'])

    def unfinished(self):
        with open(self.name + '.part', 'rb') as f:
            return f.read()


class PartsTest(PartsBase):
    def test_the_file_is_the_same_and_comes_in_parts(self):
        self.download()

        self.assert_whole()
        self.assertGreater(self.server.most, 1)
        self.assertLessEqual(self.server.most, parts.AT_A_TIME)

    def test_the_site_is_not_asked_more_often(self):
        self.download()
        in_parts = len(self.server.requests)
        os.remove(self.name)
        self.server.requests.clear()
        with mock.patch.object(parts, 'worth_it', return_value=False):
            self.download()

        # yt-dlp asks for a little less than a piece at a time.
        self.assertLessEqual(in_parts, len(self.server.requests))

    def test_progress_only_goes_up_and_ends_once(self):
        self.download()

        sizes = [size for status, size, _ in self.seen if status == 'downloading']
        self.assertEqual(sizes, sorted(sizes))
        self.assertGreater(len(sizes), 2)
        self.assertEqual({total for _, _, total in self.seen}, {len(self.server.content)})
        self.assertEqual([status for status, *_ in self.seen].count('finished'), 1)

    def test_only_large_files_of_youtube(self):
        for more in (
                {'filesize': PIECE * parts.AT_A_TIME}, {'filesize': None},
                {'protocol': 'http_dash_segments'}, {'protocol': 'm3u8_native'},
                {'fragments': [{'url': 'x'}]}):
            with self.subTest(**more):
                self.assertFalse(parts.worth_it(self.info(**more)))
        with mock.patch.object(parts, 'HOSTS', ('.googlevideo.com',)):
            for host, wanted in (
                    ('rr3---sn-a.googlevideo.com', True), ('v16-webapp.tiktok.com', False),
                    ('v19.tiktokcdn.com', False), ('googlevideo.com.example.org', False),
                    ('notgooglevideo.com', False), ('video.twimg.com', False)):
                with self.subTest(host=host):
                    info = self.info(url='https://{}/videoplayback?x=1'.format(host))
                    self.assertEqual(parts.worth_it(info), wanted)

    def test_a_pause_leaves_the_beginning_of_the_file_and_it_goes_on_from_there(self):
        self.stop = lambda d: (d.get('downloaded_bytes') or 0) > PIECE * 4

        with self.assertRaises(downloader._Stopped):
            self.download()

        # Parts that are ahead of the others are lost.
        have = self.unfinished()
        self.assertGreater(len(have), PIECE)
        self.assertTrue(self.server.content.startswith(have))
        self.stop = None
        self.server.requests.clear()
        self.download()
        self.assert_whole()
        self.assertEqual(min(start for start, _ in self.server.requests), len(have))

    def test_goes_on_from_what_another_version_has_left(self):
        for have in (1, PIECE - 1, PIECE * 3 + 5, PIECE * 11, len(self.server.content) - 1):
            with self.subTest(have=have):
                with open(self.name + '.part', 'wb') as f:
                    f.write(self.server.content[:have])
                self.server.requests.clear()

                self.download()

                self.assert_whole()
                self.assertEqual(min(start for start, _ in self.server.requests), have)
                os.remove(self.name)

    def test_what_it_leaves_can_be_finished_without_it(self):
        self.stop = lambda d: (d.get('downloaded_bytes') or 0) > PIECE * 5
        with self.assertRaises(downloader._Stopped):
            self.download()
        self.stop = None

        with mock.patch.object(parts, 'worth_it', return_value=False):
            self.download()

        self.assert_whole()

    def refuse_after(self, good, status='refuse'):
        self.server.behave = lambda number, start: status if number > good else None

    def test_a_refused_address_is_not_asked_again(self):
        self.refuse_after(4)

        with self.assertRaisesRegex(Exception, '403'):
            self.download()

        # Only those that were on their way already.
        self.assertLess(len(self.server.requests), 4 + parts.AT_A_TIME + 1)
        self.assertTrue(self.server.content.startswith(self.unfinished()))
        self.server.behave = lambda number, start: None
        self.download()
        self.assert_whole()

    def test_two_refusals_in_a_row_end_it_for_an_hour(self):
        self.refuse_after(4)
        for goes_on in (True, False):
            self.server.requests.clear()
            with self.assertRaises(Exception):
                self.download()
            self.assertEqual(parts.worth_it(self.info()), goes_on)
        self.server.behave = lambda number, start: None
        for thread in threading.enumerate():
            if thread.name == 'part':
                thread.join()
        while self.server.at_a_time:
            time.sleep(0.01)
        self.server.most = 0

        self.download()

        self.assert_whole()
        self.assertEqual(self.server.most, 1)
        with mock.patch('time.monotonic', return_value=time.monotonic() + 3601):
            self.assertTrue(parts.worth_it(self.info()))

    def test_a_file_that_comes_whole_makes_up_for_a_refusal(self):
        for _ in range(3):
            self.refuse_after(4)
            self.server.requests.clear()
            with self.assertRaises(Exception):
                self.download()
            self.server.behave = lambda number, start: None
            self.download()
            os.remove(self.name)

        self.assertTrue(parts.worth_it(self.info()))

    def test_too_many_requests_end_it_at_once(self):
        self.refuse_after(4, 'too many')

        with self.assertRaisesRegex(Exception, '429'):
            self.download()

        self.assertFalse(parts.worth_it(self.info()))

    def test_a_connection_that_breaks_goes_on_where_it_was(self):
        self.server.behave = lambda number, start: 'cut' if number in (2, 5) else None

        self.download()

        self.assert_whole()
        self.assertTrue(parts.worth_it(self.info()), 'that was no refusal')

    def test_a_bad_connection_is_left_to_yt_dlp(self):
        self.server.behave = lambda number, start: 'cut' if 3 <= number <= 9 else None

        self.download()

        self.assert_whole()

    def test_an_answer_that_is_not_what_was_asked_for_is_not_used(self):
        for how in ('whole', 'other'):
            with self.subTest(how=how):
                self.server.requests.clear()
                self.server.behave = lambda number, start: how if number <= 4 else None

                self.download()

                self.assert_whole()
                os.remove(self.name)

    def test_a_slow_part_holds_nothing_up_and_keeps_the_order(self):
        self.server.behave = lambda number, start: 'slow' if start == PIECE * 2 else None

        self.download()

        self.assert_whole()

    def test_waits_until_the_site_lets_the_video_be_loaded(self):
        begin = time.time()

        self.download(available_at=int(begin) + 2)

        self.assert_whole()
        self.assertGreaterEqual(time.time() - int(begin), 2)

    def test_a_file_that_cannot_be_written_is_left_to_yt_dlp(self):
        # It says what is wrong with the disk, if that is what it is.
        with mock.patch.object(parts, 'open', side_effect=OSError(28, 'No space left'), create=True):
            self.download()

        self.assert_whole()
        self.assertTrue(parts.worth_it(self.info()), 'that was not the site')

    def test_a_fault_of_its_own_does_not_cost_the_video(self):
        with mock.patch.object(parts, '_Part', side_effect=TypeError('another yt-dlp')):
            self.download()

        self.assert_whole()


class AddressTest(PartsBase):
    """YouTube sometimes gives an address that is good for the beginning only."""

    def run_video(self, bad, url='https://www.youtube.com/watch?v=abc'):
        given = []

        def extract(ydl, *_, **__):
            given.append(self.server.url + '?a={}'.format(len(given)))
            return ydl.process_ie_result({
                'id': 'abc', 'title': 'a', 'extractor': 'youtube', 'extractor_key': 'Youtube',
                'formats': [{**self.info(url=given[-1]), 'vcodec': 'avc1', 'acodec': 'mp4a'}],
            }, download=True)

        def behave(number, start):
            address = self.server.addresses[-1]
            is_bad = int(address.split('=')[1]) < bad
            return 'refuse' if is_bad and self.server.addresses.count(address) > 2 else None

        self.server.behave = behave
        with mock.patch.object(downloader.yt_dlp.YoutubeDL, 'extract_info', extract), \
                mock.patch.object(downloader, 'RETRY_DELAYS', {'rejected': (0, 0)}), \
                contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            result = downloader.download_video(
                url, 'x', os.path.dirname(self.name), None, None, 0, 1, '', None, None)
        return result, len(given)

    def test_new_ones_bring_the_file_to_its_end(self):
        result, given = self.run_video(bad=5)

        self.assertEqual((result['status'], given), ('completed', 6))
        with open(result['files'][0], 'rb') as f:
            self.assertTrue(f.read() == self.server.content, 'the file is not the same')

    def test_gives_up_when_they_bring_nothing(self):
        given = []

        def extract(*_, **__):
            given.append(1)
            raise downloader.yt_dlp.utils.DownloadError('HTTP Error 403: Forbidden')

        with mock.patch.object(downloader.yt_dlp.YoutubeDL, 'extract_info', extract), \
                mock.patch.object(downloader, 'RETRY_DELAYS', {'rejected': (0, 0)}):
            result = downloader.download_video(
                'https://youtu.be/abc', 'x', os.path.dirname(self.name), None, None, 0, 1, '',
                None, None)

        self.assertEqual((result['code'], len(given)), ('rejected', 3))

    def test_other_sites_are_tried_as_often_as_always(self):
        result, given = self.run_video(bad=99, url='https://www.tiktok.com/@a/video/1')

        self.assertEqual((result['code'], given), ('rejected', 3))


if __name__ == '__main__':
    unittest.main()
