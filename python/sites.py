"""What differs between TikTok, for which this app is made, and all the other sites
that yt-dlp knows."""

import hashlib
import re

# How the app introduces itself to TikTok, for fetching as well as downloading.
# The cookies come from Firefox on Android, but its mobile identity does not
# work: TikTok answers it with a page that yt-dlp cannot read (0 of 4 videos when
# measured in December 2026, against 4 of 4 for desktop Firefox).
_TIKTOK_HEADERS = {
    'User-Agent': 'Mozilla/5.0 (X11; Linux x86_64; rv:146.0) Gecko/20100101 Firefox/146.0',
    'Referer': 'https://www.tiktok.com/',
}

_TIKTOK_RE = re.compile(r'https?://([\w-]+\.)*tiktok\.com([/?#]|$)', re.IGNORECASE)
_YOUTUBE_RE = re.compile(
    r'https?://([\w-]+\.)*(youtube\.com|youtu\.be|youtube-nocookie\.com)([/?#]|$)', re.IGNORECASE)


def is_tiktok(url):
    return bool(_TIKTOK_RE.match(url or ''))


def is_youtube(url):
    return bool(_YOUTUBE_RE.match(url or ''))


def options(url, quality=None):
    """What yt-dlp is told for this link, besides what it is always told.

    `quality` is how many lines the picture may have at most, None for any.
    """
    sort = [
        'res:{}'.format(quality) if quality else 'res', 'fps',
        # What every player and screen can show, if the size is the same.
        'hdr:sdr', 'vcodec:h264', 'acodec:aac',
    ]
    if is_tiktok(url):
        return {
            'http_headers': _TIKTOK_HEADERS,
            'extractor_args': {'tiktok': {'api_hostname': ['api22-normal-c-useast2a.tiktokv.com']}},
            'format': 'bv*+ba/b[ext=mp4]/b',
            'format_sort': sort,
        }
    return {
        # YouTube marks what it has blown up from a smaller picture with -sr.
        'format': 'bv*[format_id!$=-sr]+ba/bv*+ba/b',
        'format_sort': sort,
    }


def video_id(url, site, site_id, item=None):
    """The id of a video in the list, by which its file is recognised later.

    That of TikTok is a number and stays as it is. Others may have any
    characters, or the same id on two sites.
    """
    if is_tiktok(url):
        return site_id
    if not site_id or site in (None, 'Generic'):
        # Without a site that knows it, the id is no more than a guess.
        site, site_id = 'web', '{} {}'.format(url, item)
    digest = hashlib.sha256('{} {}'.format(site, site_id).encode()).hexdigest()
    return '{}-{}'.format(re.sub(r'[^a-z0-9]', '', site.lower()) or 'web', digest[:12])
