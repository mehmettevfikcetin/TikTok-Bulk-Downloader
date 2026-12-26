"""Tests for the folder that the videos are saved in."""

import os
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', '..', 'python'))

from storage import Storage  # noqa: E402


class StorageTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.unfinished = os.path.join(temp.name, 'unfinished')
        self.folder = os.path.join(temp.name, 'Videolarım', 'TikTok')
        os.mkdir(self.unfinished)
        self.storage = Storage(self.folder)

    def finished(self, name, content='video'):
        path = os.path.join(self.unfinished, name)
        with open(path, 'w', encoding='utf-8') as f:
            f.write(content)
        return path

    def save(self, name, content='video'):
        return self.storage.copy_to_media_store(self.finished(name, content), name)

    def test_a_finished_video_is_moved_to_the_folder(self):
        path = self.save('Çiçek ✨_123.mp4')

        self.assertEqual(path, os.path.join(self.folder, 'Çiçek ✨_123.mp4'))
        self.assertEqual(os.listdir(self.unfinished), [])
        self.assertEqual(os.listdir(self.folder), ['Çiçek ✨_123.mp4'])

    def test_nothing_is_overwritten(self):
        first, second = self.save('a_1.mp4', 'one'), self.save('a_1.mp4', 'two')

        self.assertTrue(second.endswith('a_1 (1).mp4'))
        with open(first, encoding='utf-8') as f:
            self.assertEqual(f.read(), 'one')

    def test_a_folder_that_cannot_be_written_to_is_an_error(self):
        with open(os.path.join(os.path.dirname(self.unfinished), 'file'), 'w'):
            pass
        storage = Storage(os.path.join(os.path.dirname(self.unfinished), 'file', 'folder'))
        path = self.finished('a_1.mp4')

        with self.assertRaises(OSError):
            storage.copy_to_media_store(path, 'a_1.mp4')
        self.assertTrue(os.path.exists(path))

    def test_the_ids_of_the_saved_videos_are_known(self):
        for name in ('Bir başlık_7311.mp4', 'a_b_c_42.mp4', 'a_42 (1).mp4',
                     'Clip_youtube-0123456789ab.webm', 'Trip_01_99.jpg', 'no id.mp4',
                     # Only the music of a photo post: its pictures are missing.
                     'Trip_55.m4a', 'Song_soundcloud-aabbccddeeff.mp3',
                     # Still being written by some other program.
                     'half_66.mp4.part'):
            self.save(name)

        self.assertEqual(set(self.storage.list_existing_ids()), {
            '7311', '42', 'youtube-0123456789ab', '99', 'soundcloud-aabbccddeeff'})

    def test_a_folder_that_is_not_there_yet_has_no_videos(self):
        self.assertEqual(self.storage.list_existing_ids(), [])
        self.assertIsNone(self.storage.find('1'))

    def test_a_saved_video_is_found_by_its_id(self):
        self.save('Trip_02_7.jpg')
        first = self.save('Trip_01_7.jpg')
        self.save('Other_77.mp4')

        self.assertEqual(self.storage.find('7'), first)
        self.assertIsNone(self.storage.find('8'))
        self.assertIsNone(self.storage.find(''))


if __name__ == '__main__':
    unittest.main()
