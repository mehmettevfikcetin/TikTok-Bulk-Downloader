"""Tests for the entry points that Kotlin calls."""

import io
import json
import os
import sys
import tempfile
import unittest
from contextlib import redirect_stderr
from unittest import mock

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(
    os.path.dirname(__file__), '..', '..', 'python'))

import downloader  # noqa: E402
import link_fetcher  # noqa: E402
import queue_store  # noqa: E402

with tempfile.TemporaryDirectory() as _home, mock.patch.dict(os.environ, HOME=_home):
    import ytdlp_runner  # noqa: E402

VIDEOS = [
    {'id': str(n), 'url': 'u{}'.format(n), 'title': 't', 'thumbnail': '', 'duration': 1}
    for n in range(3)
]


class RunnerTestBase(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = tmp.name
        self.new_process()
        self.addCleanup(lambda: queue_store.default().close())

    def new_process(self):
        """Forgets everything that is only in memory."""
        if queue_store._default:
            queue_store._default.close()
        queue_store._default = None
        ytdlp_runner._cookie_path = None
        env = mock.patch.dict(os.environ, HOME=self.dir)
        env.start()
        self.addCleanup(env.stop)

    def run_queue(self, only=None):
        with mock.patch.object(downloader, 'process_queue', return_value=False) as process:
            ytdlp_runner.run_queue(only, '/ffmpeg', self.dir, 'ids.txt', None, None, None)
        return process.call_args.kwargs

    def waiting(self):
        return [v['id'] for v in queue_store.default().waiting()]


class RunnerTest(RunnerTestBase):
    def test_a_fetched_list_is_kept(self):
        with mock.patch.object(link_fetcher, 'fetch_collection_links', return_value=VIDEOS):
            shown = json.loads(ytdlp_runner.fetch_links('url'))

        self.new_process()
        kept = json.loads(queue_store.default().load())['videos']
        self.assertEqual([v['id'] for v in shown], ['0', '1', '2'])
        self.assertEqual([v['id'] for v in kept], ['0', '1', '2'])

    def test_a_failed_fetch_leaves_the_current_list_alone(self):
        queue_store.default().replace(VIDEOS)
        queue_store.default().start()

        with mock.patch.object(link_fetcher, 'fetch_collection_links',
                               side_effect=RuntimeError('[[network]]')), \
                self.assertRaises(RuntimeError):
            ytdlp_runner.fetch_links('url')

        self.assertEqual(self.waiting(), ['0', '1', '2'])

    def test_the_queue_goes_on_with_the_same_cookies_in_a_new_process(self):
        ytdlp_runner.set_cookie_path('/cookies.txt')

        self.new_process()

        self.assertEqual(self.run_queue()['cookie_path'], '/cookies.txt')

    def test_running_a_stopped_queue_resumes_it(self):
        store = queue_store.default()
        store.replace(VIDEOS)
        store.start()
        store.finish('0', 'error', 'x')
        store.stopped('rejected')

        self.run_queue()

        self.assertEqual(self.waiting(), ['1', '2', '0'])

    def test_running_one_video_does_not_resume_the_others(self):
        store = queue_store.default()
        store.replace(VIDEOS)
        store.start()
        store.finish('0', 'error', 'x')
        store.stopped('rejected')

        self.assertEqual(self.run_queue(only='0')['only'], '0')

        self.assertEqual(self.waiting(), ['1', '2'])

    def test_a_crash_of_the_queue_is_reported_with_its_code(self):
        with mock.patch.object(downloader, 'process_queue',
                               side_effect=OSError('database or disk is full')), \
                redirect_stderr(io.StringIO()), self.assertRaises(RuntimeError) as caught:
            ytdlp_runner.run_queue(None, '/ffmpeg', self.dir, 'ids.txt', None, None, None)

        self.assertTrue(str(caught.exception).startswith('[[save_failed]]'), caught.exception)
        self.assertEqual(queue_store.default().stop_reason(), 'save_failed')


class RenewTest(RunnerTestBase):
    """A site has changed, and only a newer yt-dlp can read it."""

    UNREADABLE = '[[extraction_failed]] Unable to extract'

    def setUp(self):
        super().setUp()
        self.newest = '1'      # what PyPI has
        self.installed = '1'
        self.running = '1'
        self.due = True
        self.log = []

        def update():
            self.log.append('update')
            self.due = False
            self.installed = self.newest

        def reload():
            self.log.append('reload')
            self.running = self.installed

        for name, new in {
            'update_engine': update,
            '_reload_engine': reload,
            '_newer_engine_is_there': lambda: self.installed != self.running,
        }.items():
            patch = mock.patch.object(ytdlp_runner, name, new)
            patch.start()
            self.addCleanup(patch.stop)
        patch = mock.patch.object(ytdlp_runner.engine, 'due', lambda root, after: self.due)
        patch.start()
        self.addCleanup(patch.stop)

    def fetch(self, error=UNREADABLE):
        def links(url, cookies, progress):
            self.log.append('fetch')
            if self.running == '1':
                raise RuntimeError(error)
            return VIDEOS

        self.progress = mock.Mock()
        with mock.patch.object(link_fetcher, 'fetch_collection_links', links):
            return json.loads(ytdlp_runner.fetch_links('url', self.progress))

    def test_a_fetch_that_fails_is_tried_again_with_a_newer_engine(self):
        self.newest = '2'

        self.assertEqual(len(self.fetch()), 3)

        self.assertEqual(self.log, ['fetch', 'update', 'reload', 'fetch'])
        self.progress.report.assert_called_once_with(-1)

    def test_an_engine_that_was_fetched_before_is_enough(self):
        self.installed, self.due = '2', False

        self.fetch()

        self.assertEqual(self.log, ['fetch', 'reload', 'fetch'])

    def test_the_error_is_reported_when_there_is_no_newer_engine(self):
        for due, log in ((True, ['fetch', 'update']), (False, ['fetch'])):
            with self.subTest(due=due), self.assertRaisesRegex(RuntimeError, 'extraction_failed'):
                self.due = due
                self.log.clear()
                self.fetch()
            self.assertEqual(self.log, log)

    def test_a_newer_engine_does_not_help_against_every_error(self):
        self.newest = '2'
        for error in ('[[network]] x', '[[not_found]] x', '[[login_required]] x', '[[drm]] x'):
            with self.subTest(error=error), self.assertRaises(RuntimeError):
                self.log.clear()
                self.fetch(error)
            self.assertEqual(self.log, ['fetch'])

    def test_the_error_is_reported_when_the_update_fails(self):
        with mock.patch.object(ytdlp_runner, 'update_engine', side_effect=RuntimeError('offline')), \
                self.assertRaisesRegex(RuntimeError, 'extraction_failed'):
            self.fetch()

    def test_the_engine_is_not_swapped_under_a_running_download(self):
        self.newest = '2'
        with ytdlp_runner._engine_in_use(), \
                self.assertRaisesRegex(RuntimeError, 'extraction_failed'):
            self.fetch()

        self.assertNotIn('reload', self.log)

    def test_the_queue_goes_on_with_a_newer_engine(self):
        self.newest = '2'
        queue_store.default().replace(VIDEOS)
        queue_store.default().start()

        def process(renew, **_):
            self.log.append('queue')
            return self.running == '1' and renew()

        with mock.patch.object(downloader, 'process_queue', process):
            ytdlp_runner.run_queue(None, '/ffmpeg', self.dir, 'ids.txt', None, None, None)

        self.assertEqual(self.log, ['queue', 'update', 'reload', 'queue'])


class UselessEngineTest(RunnerTestBase):
    def test_an_engine_that_changes_nothing_is_tried_only_once(self):
        queue_store.default().replace(VIDEOS)
        queue_store.default().start()
        runs = []

        def process(renew, **_):
            runs.append(1)
            self.assertLess(len(runs), 5, 'it never ends')
            return renew()

        with mock.patch.multiple(
            ytdlp_runner.engine,
            due=lambda root, after: False,
            newest=lambda root: '9.1',
            forget=lambda root, modules: None,
            activate=lambda root, bundled, modules: None,
        ), mock.patch.object(ytdlp_runner, 'get_ytdlp_version', return_value='1.0'), \
                mock.patch.object(downloader, 'process_queue', process):
            ytdlp_runner.run_queue(None, '/ffmpeg', self.dir, 'ids.txt', None, None, None)

        self.assertEqual(len(runs), 2)


class DailyUpdateTest(RunnerTestBase):
    def test_looks_for_an_update_once_a_day(self):
        with mock.patch.object(ytdlp_runner, 'update_engine') as update, \
                mock.patch.object(ytdlp_runner.engine, 'due', side_effect=[True, False]) as due:
            ytdlp_runner.update_engine_if_due()
            ytdlp_runner.update_engine_if_due()

        self.assertEqual(update.call_count, 1)
        self.assertEqual(due.call_args.args[1], 24 * 60 * 60)

    def test_a_failure_is_not_the_users_concern(self):
        with mock.patch.object(ytdlp_runner, 'update_engine', side_effect=RuntimeError('x')), \
                mock.patch.object(ytdlp_runner.engine, 'due', return_value=True):
            ytdlp_runner.update_engine_if_due()


if __name__ == '__main__':
    unittest.main()
