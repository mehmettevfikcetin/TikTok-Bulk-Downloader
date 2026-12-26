"""Tests for how the login is kept."""

import os
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', '..', 'python'))

import cookie_file  # noqa: E402

COOKIES = (
    '# Netscape HTTP Cookie File\n'
    '.tiktok.com\tTRUE\t/\tTRUE\t1999999999\tsessionid\tDUMMY\n'
)


class KeptLoginTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.path = os.path.join(temp.name, 'login', 'cookies')

    def test_it_comes_back_as_it_was(self):
        cookie_file.save_cookies(self.path, COOKIES)

        self.assertEqual(cookie_file.open_cookies(self.path).read(), COOKIES)

    @unittest.skipUnless(sys.platform == 'win32', 'Windows keeps the key')
    def test_the_file_is_of_no_use_to_others(self):
        cookie_file.save_cookies(self.path, COOKIES)

        with open(self.path, 'rb') as f:
            content = f.read()
        self.assertNotIn(b'DUMMY', content)
        self.assertNotIn(b'sessionid', content)

    def test_no_login_is_none(self):
        self.assertIsNone(cookie_file.open_cookies(self.path))
        self.assertIsNone(cookie_file.open_cookies(None))

    @unittest.skipUnless(sys.platform == 'win32', 'Windows keeps the key')
    def test_a_login_that_windows_cannot_open_any_more_is_none(self):
        # After a new password was forced on the account, or on another PC.
        cookie_file.save_cookies(self.path, COOKIES)
        with open(self.path, 'r+b') as f:
            f.seek(-8, os.SEEK_END)
            f.write(b'\0' * 8)

        self.assertIsNone(cookie_file.open_cookies(self.path))


if __name__ == '__main__':
    unittest.main()
