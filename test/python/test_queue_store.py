"""Tests for the download list that is kept on disk."""

import contextlib
import json
import os
import sqlite3
import sys
import tempfile
import threading
import unittest

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(
    os.path.dirname(__file__), '..', '..', 'python'))

from queue_store import QueueStore  # noqa: E402


def video(number):
    return {
        'id': str(number),
        'url': 'https://www.tiktok.com/@user/video/{}'.format(number),
        'title': 'clip {}'.format(number),
        'thumbnail': '',
        'duration': 5,
    }


class QueueStoreTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.path = os.path.join(tmp.name, 'queue.db')
        self.store = None
        self.addCleanup(lambda: self.store.close())
        self.reopen()

    def reopen(self):
        """What happens when the app is closed and opened again."""
        if self.store:
            self.store.close()
        self.store = QueueStore(self.path)

    def saved(self):
        return json.loads(self.store.load())

    def results(self):
        return {v['id']: v['status'] for v in self.saved()['videos'] if v['status']}

    def waiting(self):
        return [v['id'] for v in self.store.waiting()]

    def test_starts_empty(self):
        self.assertEqual(self.saved(), {'videos': [], 'waiting': 0, 'stopReason': None})

    def test_a_fetched_list_survives_and_waits_for_the_user_to_start(self):
        self.store.replace([video(1), video(2)])

        self.reopen()

        saved = self.saved()
        self.assertEqual([v['title'] for v in saved['videos']], ['clip 1', 'clip 2'])
        self.assertEqual(saved['waiting'], 0)

    def test_what_is_done_and_what_is_left_survive(self):
        self.store.replace([video(1), video(2), video(3)])
        self.store.start()
        self.store.finish('1', 'completed')
        self.store.finish('2', 'error', '[[not_found]] gone')

        self.reopen()

        self.assertEqual(self.waiting(), ['3'])
        self.assertEqual(self.saved()['waiting'], 1)
        self.assertEqual(self.results(), {'1': 'completed', '2': 'error'})
        self.assertEqual(self.saved()['videos'][1]['error'], '[[not_found]] gone')

    def test_starting_again_forgets_the_earlier_results(self):
        self.store.replace([video(1), video(2)])
        self.store.start()
        self.store.finish('1', 'error', 'x')
        self.store.stopped('rejected')

        self.store.start()

        self.assertEqual(self.waiting(), ['1', '2'])
        self.assertEqual(self.results(), {})
        self.assertIsNone(self.saved()['stopReason'])

    def test_a_paused_queue_goes_on_without_its_failed_videos(self):
        self.store.replace([video(1), video(2)])
        self.store.start()
        self.store.finish('1', 'error', 'x')

        self.store.resume()

        self.assertEqual(self.waiting(), ['2'])
        self.assertEqual(self.results(), {'1': 'error'})

    def test_a_stopped_queue_tries_its_failed_videos_last(self):
        self.store.replace([video(1), video(2), video(3)])
        self.store.start()
        self.store.finish('1', 'error', 'x')
        self.store.stopped('rejected')
        self.assertEqual(self.saved()['stopReason'], 'rejected')

        self.store.resume()

        self.assertEqual(self.waiting(), ['2', '3', '1'])
        self.assertEqual(self.results(), {})
        self.assertIsNone(self.saved()['stopReason'])

    def test_cancelling_leaves_nothing_waiting_but_keeps_the_results(self):
        self.store.replace([video(1), video(2)])
        self.store.start()
        self.store.finish('1', 'error', 'x')
        self.store.stopped('rejected')

        self.store.cancel()

        self.assertEqual(self.waiting(), [])
        self.assertEqual(self.results(), {'1': 'error'})
        self.assertIsNone(self.saved()['stopReason'])

    def opened(self, running=False):
        """The ids that are shown when the app is opened again."""
        self.reopen()
        saved = json.loads(self.store.load(opening=True, running=running))
        return [v['id'] for v in saved['videos']]

    def test_a_list_that_is_over_is_gone_when_the_app_is_opened_again(self):
        for results in (['completed', 'completed'], ['skipped', 'error']):
            with self.subTest(results=results):
                self.store.replace([video(1), video(2)])
                self.store.start()
                for number, status in enumerate(results, 1):
                    self.store.finish(str(number), status)
                self.assertEqual(len(self.saved()['videos']), 2, 'shown while the app is open')

                self.assertEqual(self.opened(), [])
                self.assertEqual(self.saved()['videos'], [])

    def test_a_list_that_ended_without_the_app_is_shown_once(self):
        self.store.replace([video(1)])
        self.store.start()
        self.store.finish('1', 'completed')

        self.assertEqual(self.opened(), ['1'])
        self.assertEqual(self.opened(), [])

    def test_a_cancelled_list_is_not_shown_again(self):
        self.store.replace([video(1), video(2)])
        self.store.start()
        self.store.cancel()

        self.assertEqual(self.opened(), [])

    def test_a_list_that_is_not_over_stays(self):
        self.store.replace([video(1), video(2)])
        self.assertEqual(self.opened(), ['1', '2'], 'not started')
        self.assertEqual(self.opened(), ['1', '2'], 'not started')

        self.store.start()
        self.store.finish('1', 'completed')
        self.assertEqual(self.opened(), ['1', '2'], 'one is waiting')
        self.assertEqual(self.opened(), ['1', '2'], 'one is waiting')

    def test_a_list_is_not_dropped_while_one_of_its_videos_is_tried_again(self):
        self.store.replace([video(1), video(2)])
        self.store.start()
        self.store.finish('1', 'completed')
        self.store.finish('2', 'error', 'x')
        self.store.load()

        self.assertEqual(self.opened(running=True), ['1', '2'])

        self.store.finish('2', 'completed')
        self.assertEqual(self.opened(), ['1', '2'], 'the result was not seen yet')
        self.assertEqual(self.opened(), [])

    def test_the_user_can_clear_the_list(self):
        self.store.remember('cookie_path', '/cookies.txt')
        self.store.replace([video(1), video(2)])
        self.store.start()
        self.store.stopped('rejected')

        self.store.clear()

        self.assertEqual(self.saved(), {'videos': [], 'waiting': 0, 'stopReason': None})
        self.assertEqual(self.store.setting('cookie_path'), '/cookies.txt')

    def test_keeps_which_of_several_videos_in_a_post_is_meant(self):
        self.store.replace([video(1), {**video(2), 'item': 2}])
        self.store.start()

        self.assertEqual([v['item'] for v in self.store.waiting()], [None, 2])
        self.assertEqual(self.store.video('2')['item'], 2)

    def test_keeps_the_qualities_of_a_video_and_the_one_that_was_chosen(self):
        qualities = [{'label': 1080, 'res': 1080, 'size': 5}, {'label': 720, 'res': 720, 'size': None}]
        self.store.replace([{**video(1), 'qualities': qualities}, video(2)])
        self.store.start(quality=720)

        self.reopen()

        self.assertEqual([v['qualities'] for v in self.saved()['videos']], [qualities, None])
        self.assertEqual(self.store.quality(), 720)
        self.store.start()
        self.assertIsNone(self.store.quality(), 'the best again')
        self.store.start(quality=720)
        self.store.replace([video(3)])
        self.assertIsNone(self.store.quality(), 'it was chosen for the other list')

    def test_a_new_list_replaces_the_old_one(self):
        self.store.replace([video(1), video(2)])
        self.store.start()
        self.store.stopped('rejected')

        self.store.replace([video(3)])

        saved = self.saved()
        self.assertEqual([v['id'] for v in saved['videos']], ['3'])
        self.assertEqual((saved['waiting'], saved['stopReason']), (0, None))

    def test_counts_the_results(self):
        self.store.replace([video(n) for n in range(4)])
        self.store.start()
        self.store.finish('0', 'completed')
        self.store.finish('1', 'completed')
        self.store.finish('2', 'skipped')

        self.assertEqual(self.store.count('completed'), 2)
        self.assertEqual(self.store.count('error'), 0)

    def test_only_the_chosen_videos_wait_and_count(self):
        self.store.replace([video(n) for n in range(4)])

        self.store.start(['3', '1'])
        self.store.finish('1', 'completed')
        self.reopen()

        self.assertEqual(self.waiting(), ['3'])
        self.assertEqual((self.store.total(), self.store.count('completed')), (2, 1))
        self.assertEqual([v['selected'] for v in self.saved()['videos']], [0, 1, 0, 1])

    def test_choosing_other_videos_keeps_the_results_of_the_first_ones(self):
        self.store.replace([video(1), video(2)])
        self.store.start(['1'])
        self.store.finish('1', 'completed')

        self.store.start(['2'])

        self.assertEqual(self.results(), {'1': 'completed'})
        self.assertEqual((self.store.total(), self.store.count('completed')), (1, 0))

    def test_a_new_list_is_chosen_as_a_whole(self):
        self.store.replace([video(1)])

        self.assertEqual(self.saved()['videos'][0]['selected'], 1)

    def test_all_failed_videos_can_be_tried_again(self):
        self.store.replace([video(n) for n in range(4)])
        self.store.start()
        self.store.finish('0', 'error', 'x')
        self.store.finish('1', 'completed')
        self.store.finish('2', 'skipped')
        self.store.finish('3', 'error', 'x')

        self.store.retry_failed()

        self.assertEqual(self.waiting(), ['0', '3'])
        self.assertEqual(self.results(), {'1': 'completed', '2': 'skipped'})

    def test_a_failure_from_an_earlier_choice_is_left_alone(self):
        self.store.replace([video(1), video(2)])
        self.store.start(['1'])
        self.store.finish('1', 'error', 'x')
        self.store.start(['2'])
        self.store.stopped('network')

        self.store.resume()
        self.store.retry_failed()

        self.assertEqual(self.waiting(), ['2'])

    def test_opens_a_list_from_before_videos_could_be_chosen(self):
        self.store.close()
        os.remove(self.path)
        with contextlib.closing(sqlite3.connect(self.path)) as db, db:
            db.execute('''CREATE TABLE videos (
                position INTEGER PRIMARY KEY, id TEXT NOT NULL UNIQUE, url TEXT NOT NULL,
                title TEXT NOT NULL, thumbnail TEXT NOT NULL, duration INTEGER NOT NULL,
                status TEXT, error TEXT, turn INTEGER)''')
            db.execute("INSERT INTO videos VALUES (0, '1', 'u', 't', '', 5, NULL, NULL, 0)")

        self.reopen()

        self.assertEqual((self.waiting(), self.store.total()), (['1'], 1))

    def test_finds_one_video(self):
        self.store.replace([video(1), video(2)])

        self.assertEqual(self.store.video('2')['title'], 'clip 2')

    def test_remembers_the_cookie_path(self):
        self.assertIsNone(self.store.setting('cookie_path'))
        self.store.remember('cookie_path', '/cookies.txt')

        self.reopen()

        self.assertEqual(self.store.setting('cookie_path'), '/cookies.txt')

    def test_a_damaged_file_does_not_block_the_app(self):
        self.store.close()
        with open(self.path, 'wb') as f:
            f.write(b'this is not a database' * 100)

        self.reopen()

        self.assertEqual(self.saved()['videos'], [])
        self.store.replace([video(1)])
        self.assertEqual(len(self.saved()['videos']), 1)

    def test_can_be_read_while_another_thread_downloads(self):
        self.store.replace([video(1)])
        self.store.start()

        worker = threading.Thread(target=self.store.finish, args=('1', 'completed'))
        worker.start()
        worker.join()

        self.assertEqual(self.results(), {'1': 'completed'})

    def test_holds_a_very_long_list(self):
        # An Android intent, which used to carry the list, holds about 1 MB.
        videos = [dict(video(n), title='x' * 300) for n in range(20000)]

        self.store.replace(videos)
        self.store.start()

        self.assertGreater(len(self.store.load()), 6_000_000)
        self.assertEqual(self.store.waiting()[-1]['id'], '19999')


if __name__ == '__main__':
    unittest.main()
