"""How the login to TikTok is kept: so that only this user of this PC can read it.

Whoever has these cookies is logged in, and any program can read the files of the
user. Windows encrypts them with a key that belongs to the user's account.
"""

import ctypes
import io
import os
import sys

_ENCRYPTED = b'dpapi:'


def open_cookies(path):
    """Return the cookies as an in-memory file for yt-dlp, or None.

    yt-dlp writes its cookie jar back to `cookiefile` when it closes. Given the
    real path, that would bring back cookies the user cleared, or overwrite
    ones they re-imported, while a download was running.
    """
    if not path:
        return None
    try:
        with open(path, 'rb') as f:
            content = f.read()
        if content.startswith(_ENCRYPTED):
            content = _crypt('CryptUnprotectData', content[len(_ENCRYPTED):])
    except FileNotFoundError:
        return None
    except OSError as e:
        # The key is lost, for example with a password that was reset by force.
        # The user has to log in again.
        print('[login] cannot be read: {}'.format(e))
        return None
    return io.StringIO(content.decode('utf-8', 'replace').replace('\r\n', '\n'))


def save_cookies(path, text):
    content = text.encode('utf-8')
    if sys.platform == 'win32':
        content = _ENCRYPTED + _crypt('CryptProtectData', content)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path + '.new', 'wb') as f:
        f.write(content)
    os.replace(path + '.new', path)


class _Blob(ctypes.Structure):
    _fields_ = [('size', ctypes.c_uint32), ('data', ctypes.c_void_p)]


def _crypt(function, content):
    """Calls one of the two functions of Windows for this."""
    buffer = ctypes.create_string_buffer(content, len(content))
    given = _Blob(len(content), ctypes.cast(buffer, ctypes.c_void_p).value)
    result = _Blob()
    no_questions = 1
    done = getattr(ctypes.WinDLL('crypt32', use_last_error=True), function)(
        ctypes.byref(given), None, None, None, None, no_questions, ctypes.byref(result))
    if not done:
        raise ctypes.WinError(ctypes.get_last_error())
    try:
        return ctypes.string_at(result.data, result.size)
    finally:
        free = ctypes.windll.kernel32.LocalFree
        free.argtypes = [ctypes.c_void_p]
        free(result.data)
