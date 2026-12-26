"""Tests for the process that the window talks to."""

import json
import os
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from unittest import mock

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', '..', 'python'))

import queue_store  # noqa: E402

with tempfile.TemporaryDirectory() as _home, mock.patch.dict(os.environ, HOME=_home):
    import main  # noqa: E402

runner = main.ytdlp_runner
VIDEOS = [
    {'id': str(n), 'url': 'https://www.tiktok.com/@a/video/{}'.format(n), 'title': 't',
     'thumbnail': '', 'duration': 1} for n in range(3)]


class HostTest(unittest.TestCase):
    """Talks to the host without a process in between."""

    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.dir = temp.name
        for patch in (mock.patch.dict(os.environ, HOME=self.dir),
                      mock.patch.object(queue_store, '_default', None),
                      mock.patch.object(runner, '_cookie_path', None),
                      mock.patch.object(runner, 'update_engine_if_due')):
            patch.start()
            self.addCleanup(patch.stop)
        self.said, self.news = [], threading.Condition()
        self.host = main.Host(self.hear, self.dir, 'ffmpeg.exe')
        self.addCleanup(self.close)
        self.last_id = 0

    def close(self):
        self.host.close()
        if queue_store._default:
            queue_store._default.close()

    def hear(self, message):
        with self.news:
            self.said.append(json.loads(json.dumps(message)))
            self.news.notify_all()

    def wait_for(self, wanted, what):
        with self.news:
            found = self.news.wait_for(
                lambda: next((m for m in self.said if wanted(m)), None), timeout=10)
        self.assertIsNotNone(found, 'nothing came: {}; only {}'.format(what, self.said))
        return found

    def ask(self, method, **args):
        self.last_id += 1
        asked = self.last_id
        self.host.handle({'id': asked, 'method': method, 'args': args})
        return self.wait_for(lambda m: m.get('id') == asked, method)

    def result(self, method, **args):
        answer = self.ask(method, **args)
        self.assertNotIn('error', answer)
        return answer['result']

    def event(self, status):
        return self.wait_for(
            lambda m: m.get('event') == 'download_progress' and m['data']['status'] == status,
            status)['data']

    def have_list(self):
        with mock.patch.object(runner, '_fetch', return_value=VIDEOS):
            return self.result('fetchLinks', url='https://www.tiktok.com/@a')


class AnswerTest(HostTest):
    def test_every_question_gets_its_answer(self):
        self.assertRegex(self.result('getYtdlpVersion'), r'^20\d\d\.')

    def test_an_error_has_the_code_for_the_window(self):
        with mock.patch.object(runner, '_fetch', side_effect=RuntimeError('[[drm]] protected')):
            answer = self.ask('fetchLinks', url='https://a.example/v')

        self.assertEqual(answer['error']['message'], '[[drm]] protected')

    def test_an_unknown_question_is_an_error(self):
        self.assertIn('error', self.ask('dance'))

    def test_fetching_tells_how_many_there_are_so_far(self):
        def fetch(url, progress):
            progress.report(0)
            progress.report(10)
            return VIDEOS

        with mock.patch.object(runner, '_fetch', fetch):
            videos = json.loads(self.result('fetchLinks', url='https://www.tiktok.com/@a'))

        self.assertEqual([v['id'] for v in videos], ['0', '1', '2'])
        self.assertEqual(
            [m['data'] for m in self.said if m.get('event') == 'link_progress'], [0, 10])

    def test_a_long_fetch_keeps_nothing_else_waiting(self):
        go_on = threading.Event()
        self.addCleanup(go_on.set)
        with mock.patch.object(runner, '_fetch', side_effect=lambda *_: go_on.wait(10) and VIDEOS):
            self.host.handle({'id': 99, 'method': 'fetchLinks', 'args': {'url': 'u'}})

            self.assertFalse(self.result('loadQueue', opening=True)['running'])
            go_on.set()
            self.wait_for(lambda m: m.get('id') == 99, 'the list')


class DownloadTest(HostTest):
    def setUp(self):
        super().setUp()
        self.folder = os.path.join(self.dir, 'saved')
        self.result('setFolder', path=self.folder)
        self.have_list()

    def run_with(self, queue):
        """Lets `queue` take the place of the real downloading."""
        patch = mock.patch.object(runner, 'run_queue', queue)
        patch.start()
        self.addCleanup(patch.stop)

    def test_the_chosen_videos_are_downloaded_to_the_folder(self):
        seen = {}

        def queue(only, ffmpeg, output_dir, ids_file, progress, stop, storage):
            seen.update(only=only, ffmpeg=ffmpeg, folder=storage.folder, waiting=[
                v['id'] for v in queue_store.default().waiting()])
            progress.report(json.dumps({'videoId': '1', 'status': 'completed'}))
            progress.report(json.dumps({'videoId': '', 'status': 'queue_finished'}))

        self.run_with(queue)
        self.result('startDownloads', ids=['1', '2'])

        self.event('queue_finished')
        self.assertEqual(seen, {'only': None, 'ffmpeg': 'ffmpeg.exe', 'folder': self.folder,
                                'waiting': ['1', '2']})
        self.assertFalse(self.result('loadQueue', opening=False)['running'],
                         'has to be over before the window hears of the end')

    def test_the_chosen_quality_is_what_is_downloaded(self):
        asked = []

        def download(**kwargs):
            asked.append(kwargs['quality'])
            return {'status': 'error', 'files': [], 'error': '[[not_found]] x', 'code': 'not_found'}

        with mock.patch('downloader.download_video', download), \
                mock.patch('downloader.INTER_VIDEO_DELAY', 0):
            for quality in (720, None):
                self.said.clear()
                self.result('startDownloads', ids=['1'], quality=quality)
                self.event('queue_finished')

        self.assertEqual(asked, [720, None])

    def test_what_is_there_comes_again_only_in_a_quality_that_is_missing(self):
        os.makedirs(self.folder)
        with open(os.path.join(self.folder, 'Old_1.mp4'), 'w'):
            pass  # From before there was a choice: the best.
        fetched = []

        def download(**kwargs):
            fetched.append(kwargs['video_id'])
            path = os.path.join(self.dir, 'New_{}.mp4'.format(kwargs['video_id']))
            with open(path, 'w'):
                pass
            return {'status': 'completed', 'files': [path], 'error': None}

        with mock.patch('downloader.download_video', download), \
                mock.patch('downloader.INTER_VIDEO_DELAY', 0):
            for ids, quality, expected in (
                    (['1'], None, []),
                    # Whoever asks for a single one in another quality wants it.
                    (['1'], 720, ['1']), (['1'], 720, []), (['1'], None, []),
                    (['2'], 540, ['2']), (['2'], None, ['2']), (['2'], None, []),
                    # In a list, a better one will do, but not a worse one.
                    (['0', '1'], 720, ['0']), (['0', '1'], 540, []),
                    (['0', '1'], 1080, ['0']), (['0', '1', '2'], None, ['0']),
                    (['0', '1', '2'], None, [])):
                with self.subTest(ids=ids, quality=quality):
                    self.said.clear()
                    fetched.clear()
                    self.result('startDownloads', ids=ids, quality=quality)
                    self.event('queue_finished')

                    self.assertEqual(fetched, expected)

    def test_there_is_only_one_queue_at_a_time(self):
        go_on = threading.Event()
        self.addCleanup(go_on.set)
        self.run_with(lambda *_: go_on.wait(10))
        self.result('startDownloads', ids=['1'])

        self.assertTrue(self.result('loadQueue', opening=False)['running'])
        self.assertIn('error', self.ask('startDownloads', ids=['2']))
        self.assertIn('error', self.ask('clearQueue'))
        self.assertIn('error', self.ask('setFolder', path='x'))
        go_on.set()
        self.event('queue_finished')
        self.result('clearQueue')

    def test_the_user_can_pause_and_cancel(self):
        for method, reason in (('pauseDownloads', 'pause'), ('cancelDownloads', 'cancel')):
            with self.subTest(method):
                heard = []

                def queue(*args):
                    stop = args[5]
                    while not stop.requested():
                        time.sleep(0.01)
                    heard.append(stop.requested())

                self.run_with(queue)
                self.said.clear()
                self.result('startDownloads', ids=['1'])
                self.result(method)

                self.event('queue_finished')
                self.assertEqual(heard, [reason])

    def test_what_stopped_the_last_queue_does_not_stop_the_next(self):
        self.result('pauseDownloads')
        heard = []
        self.run_with(lambda *args: heard.append(args[5].requested()))

        self.result('startDownloads', ids=['1'])

        self.event('queue_finished')
        self.assertEqual(heard, [None])

    def test_a_queue_that_breaks_down_says_so(self):
        self.run_with(mock.Mock(side_effect=RuntimeError('[[unknown]] bang')))

        self.result('startDownloads', ids=['1'])

        self.assertEqual(self.event('error')['error'], '[[unknown]] bang')
        self.event('queue_finished')
        self.assertFalse(self.result('loadQueue', opening=False)['running'])

    def test_a_video_is_found_in_the_folder_that_was_used_before(self):
        # The list may have been saved to one, and the user has chosen another.
        os.makedirs(self.folder)
        with open(os.path.join(self.folder, 'Old_1.mp4'), 'w'):
            pass
        other = os.path.join(self.dir, 'other')

        self.result('setFolder', path=other, others=[self.folder], check=True)

        self.assertTrue(self.result('findSaved', id='1').endswith('Old_1.mp4'))
        self.assertTrue(os.path.isdir(other), 'the user shall see it')

    def test_a_folder_that_does_not_work_is_not_taken(self):
        blocked = os.path.join(self.dir, 'file')
        with open(blocked, 'w'):
            pass

        answer = self.ask('setFolder', path=os.path.join(blocked, 'x'), check=True)

        self.assertIn('error', answer)
        self.assertEqual(self.host.storage.folder, self.folder)
        # But a drive that is missing when the app starts must not lead to the
        # videos being saved somewhere else.
        self.result('setFolder', path=os.path.join(blocked, 'x'))
        self.assertEqual(self.host.storage.folder, os.path.join(blocked, 'x'))

    def test_videos_that_are_in_the_folder_are_not_downloaded_again(self):
        # As version 1 of the program has left them.
        os.makedirs(self.folder)
        with open(os.path.join(self.folder, 'Old_1.mp4'), 'w'):
            pass
        with mock.patch('downloader.download_video', return_value={
                'status': 'error', 'files': [], 'error': '[[not_found]] x', 'code': 'not_found'}), \
                mock.patch('downloader.INTER_VIDEO_DELAY', 0):
            self.result('startDownloads', ids=['0', '1'])
            end = self.event('queue_finished')

        self.assertEqual((end['skipped'], end['errors']), (1, 1))
        self.assertTrue(self.result('findSaved', id='1').endswith('Old_1.mp4'))
        self.assertIsNone(self.result('findSaved', id='0'))


class LoginTest(HostTest):
    COOKIES = '# Netscape HTTP Cookie File\n.tiktok.com\tTRUE\t/\tTRUE\t0\tsessionid\tabc\n'

    def test_the_login_is_used_from_then_on(self):
        self.assertFalse(self.result('hasLogin'))
        self.result('saveLogin', cookies=self.COOKIES)

        self.assertTrue(self.result('hasLogin'))
        self.assertEqual(main.open_cookies(runner._cookie_path).read(), self.COOKIES)

        self.result('clearLogin')
        self.assertFalse(self.result('hasLogin'))
        self.assertIsNone(main.open_cookies(runner._cookie_path))

    def test_it_is_still_there_the_next_time(self):
        self.result('saveLogin', cookies=self.COOKIES)
        runner._cookie_path = None

        next_time = main.Host(self.hear, self.dir, None)
        self.addCleanup(next_time.close)

        self.assertIsNotNone(main.open_cookies(runner._cookie_path))

    def test_a_file_from_a_browser_can_be_used(self):
        path = os.path.join(self.dir, 'cookies.txt')
        with open(path, 'w', encoding='utf-8') as f:
            f.write(self.COOKIES)

        self.result('importLogin', path=path)

        self.assertTrue(self.result('hasLogin'))
        with open(path, encoding='utf-8') as f:
            self.assertEqual(f.read(), self.COOKIES)

    def test_some_other_file_is_refused(self):
        path = os.path.join(self.dir, 'list.txt')
        with open(path, 'w', encoding='utf-8') as f:
            f.write('milk, bread')

        answer = self.ask('importLogin', path=path)

        self.assertTrue(answer['error']['message'].startswith('[[bad_cookies]]'))
        self.assertFalse(self.result('hasLogin'))


class ProcessTest(unittest.TestCase):
    """The real process, as the window starts it."""

    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.process = subprocess.Popen(
            [sys.executable, '-B', main.__file__, '--data', temp.name],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
            encoding='utf-8')
        self.addCleanup(self.process.stderr.close)
        self.addCleanup(self.process.stdout.close)
        self.addCleanup(self.process.kill)

    def test_it_speaks_only_json_and_ends_with_the_window(self):
        self.assertEqual(json.loads(self.process.stdout.readline())['event'], 'ready')
        self.process.stdin.write(
            'nonsense\n' + json.dumps({'id': 1, 'method': 'setFolder', 'args': {'path': 'ğüş'}})
            + '\n' + json.dumps({'id': 2, 'method': 'loadQueue', 'args': {}}) + '\n')
        self.process.stdin.flush()
        answers = [json.loads(self.process.stdout.readline()) for _ in range(2)]
        self.assertEqual(sorted(a['id'] for a in answers), [1, 2])

        self.process.stdin.close()
        self.assertEqual(self.process.wait(timeout=15), 0)


if __name__ == '__main__':
    unittest.main()
