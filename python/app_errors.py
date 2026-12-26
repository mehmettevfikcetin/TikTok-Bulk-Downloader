"""Error codes shared with the Flutter UI.

Errors leave Python as "[[code]] technical detail". The UI translates the code
(lib/core/services/error_messages.dart) and shows the detail on the error
screen, so no user-facing sentence is written here.
"""

import re


# Said by this app, not by yt-dlp.
LIVE = 'This is a live stream'

# YouTube says that the video is not available, to whoever has opened too many
# within an hour. The second one is what yt-dlp adds.
_TOO_OFTEN = ('available, try again later', 'rate-limited')

# Order matters: the first group with a matching phrase wins. For example
# "Unable to download webpage: HTTP Error 404" is not a network problem.
CODES = (
    ('bad_cookies', ('failed to load cookies', 'netscape format')),
    ('save_failed', ('no space left', 'disk is full',)),
    ('live', (LIVE.lower(), 'live event')),
    ('drm', ('drm protect',)),
    ('region_blocked', (
        'ip address is blocked', 'geo restriction', 'not available from your location',
        'available in your country', 'available in your region', 'http error 451',
    )),
    ('no_videos', (
        'does not have any videos', 'no video could be found', 'there is no video',
        'no video formats found',
    )),
    ('rejected', ('not a bot', *_TOO_OFTEN)),
    ('login_required', (
        'log in', 'log into', 'sign in', 'requiring login', '--cookies', 'is private',
    )),
    # Code 0: TikTok sent a page without the video in it.
    ('extraction_failed', ('video not available, status code 0',)),
    ('not_found', ('http error 404', 'video not available', 'video unavailable')),
    ('rejected', ('http error 403', 'http error 429', 'access forbidden')),
    ('unsupported', ('unsupported url', 'is not a valid url', 'requested format is not available')),
    ('not_found', (
        'is unavailable', 'is not available', "isn't available", 'no longer available',
        'does not exist',
    )),
    ('network', (
        'urlopen error', 'timed out', 'failed to resolve', 'no address associated',
        'name resolution', 'connection', 'network is unreachable', 'unable to connect', '[ssl',
        # What yt-dlp calls them all, whatever the system says about it.
        'transporterror',
    )),
    ('extraction_failed', (
        'unable to extract', 'unexpected response', 'js challenge', 'webpage video data',
        'failed to parse json',
    )),
)

_ERROR_PREFIX_RE = re.compile(r'^ERROR:\s*')
# "[extractor] video-id-or-user-name: " — chosen by users, so never matched on.
_SOURCE_RE = re.compile(r'^\[[^\]]+\]\s*\S+:\s')
_REPORT_HINT_RE = re.compile(r';?\s*please report this issue on\s.*$', re.DOTALL)


def _strip_noise(message):
    message = _ERROR_PREFIX_RE.sub('', (message or '').strip())
    return _REPORT_HINT_RE.sub('', message)


def classify(message):
    text = _SOURCE_RE.sub('', _strip_noise(message)).lower()
    for code, phrases in CODES:
        if any(phrase in text for phrase in phrases):
            return code
    # yt-dlp asks for a report whenever a site answered in a way it does not know.
    return 'extraction_failed' if _REPORT_HINT_RE.search(message or '') else 'unknown'


def asked_too_often(message):
    """Whether the site wants to be left alone for a while."""
    return any(phrase in (message or '').lower() for phrase in _TOO_OFTEN)


def coded(code, detail=''):
    return '[[{}]] {}'.format(code, detail).strip()


def code_of(message):
    """The code of an error that has one already, or None."""
    match = re.match(r'\[\[([a-z_]+)\]\]', message)
    return match and match.group(1)


def from_message(message):
    """Turn a raw yt-dlp (or any other) error message into a coded one."""
    return coded(classify(message), _strip_noise(message))
