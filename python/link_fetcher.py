import re
import urllib.request

import yt_dlp
from yt_dlp.utils import url_basename

import app_errors
import sites
from cookie_file import open_cookies


_SHORT_LINKS = ('vt.tiktok.com/', 'vm.tiktok.com/', 'tiktok.com/t/')

# The parts of yt-dlp that read a list, such as the "Shorts" of a channel.
_LIST_RE = re.compile(
    r'(Tab|Playlist|Channel|User|Collection|Season|Series|Show|Album|Set|Profile)$')
_MAX_DEPTH = 3


def canonical_url(url):
    """yt-dlp only knows posts as www.tiktok.com/@user/video/id, although photo
    posts can be read under that address too."""
    url = re.sub(r'^https?://(?:www\.|m\.)?tiktok\.com/', 'https://www.tiktok.com/', url.strip())
    return re.sub(r'(tiktok\.com/@[^/]*)/photo/(\d)', r'\1/video/\2', url)


def fetch_collection_links(collection_url, cookie_path, progress_callback=None):
    """Lists the videos behind a link. `progress_callback.report` is told how many
    were found so far, beginning with 0."""
    def _emit(count):
        if progress_callback is None:
            return
        try:
            progress_callback.report(count)
        except Exception:
            pass

    _emit(0)

    if _is_short_url(collection_url):
        collection_url = _expand_short_url(collection_url) or collection_url
    collection_url = canonical_url(collection_url)

    opts = {
        'skip_download': True,
        'quiet': True,
        'no_warnings': True,
        'cachedir': False,
        'socket_timeout': 30,
        'retries': 10,
        'fragment_retries': 10,
        'extractor_retries': 5,
        # Of a video that is part of a list, only the video.
        'noplaylist': True,
        **sites.options(collection_url),
    }
    if sites.is_tiktok(collection_url):
        opts['sleep_interval_requests'] = 1.5

    try:
        cookies = open_cookies(cookie_path)
        if cookies:
            opts['cookiefile'] = cookies
        with yt_dlp.YoutubeDL(opts) as ydl:
            info = _read(ydl, collection_url)
            if info.get('entries') is not None:
                results = _Entries(ydl, _emit).read(info, collection_url)
            elif _is_live(info):
                raise RuntimeError(app_errors.LIVE)
            else:
                # The link leads to one post. It is tagged so that the UI can
                # say so.
                address = collection_url
                if sites.is_tiktok(collection_url):
                    address = info.get('webpage_url') or collection_url
                results = [{**_describe(info, address), 'single': 'true'}]
    except Exception as e:
        # Any failure from yt-dlp (DownloadError or otherwise) becomes a coded
        # error that the UI can translate.
        raise RuntimeError(app_errors.from_message(str(e)))

    if not results:
        raise RuntimeError(app_errors.coded('no_videos'))
    return results


def _read(ydl, url, site=None):
    """What yt-dlp says about a link. Unprocessed, a list hands out its entries
    while it is being read."""
    info = ydl.extract_info(url, download=False, process=False, ie_key=site)
    known = {}
    while info.get('_type') in ('url', 'url_transparent'):
        if info['_type'] == 'url_transparent':
            # The page around a video may say more about it than its own.
            known = {**{k: v for k, v in info.items()
                        if k in ('title', 'thumbnail', 'duration') and v}, **known}
        info = ydl.extract_info(
            info['url'], download=False, process=False, ie_key=info.get('ie_key'))
    return {**info, **known}


class _Entries:
    """Collects the videos of a list, and of the lists in it."""

    def __init__(self, ydl, emit):
        self._ydl, self._emit = ydl, emit
        self._found = {}

    def read(self, info, address):
        """`address` is the link of the list."""
        problem = self._read(info, address, 1)
        if problem and not self._found:
            raise problem
        return list(self._found.values())

    def _read(self, info, address, depth):
        problem = None
        for number, entry in enumerate(info['entries'], 1):
            if entry is None or _is_live(entry):
                continue
            if _is_list(entry) and depth < _MAX_DEPTH:
                # One that cannot be read does not make the others useless.
                try:
                    if entry.get('entries') is None:
                        inner = _read(self._ydl, entry['url'], entry.get('ie_key'))
                        address_of_inner = entry['url']
                    else:
                        inner, address_of_inner = entry, entry.get('webpage_url') or address
                    if inner.get('entries') is not None:
                        problem = self._read(inner, address_of_inner, depth + 1) or problem
                except yt_dlp.utils.YoutubeDLError as e:
                    problem = e
                continue
            self._add(_describe(entry, *_find(entry, address, number)))
        return problem

    def _add(self, video):
        # New uploads during a long fetch push videos onto the next page, where
        # they are listed again.
        if video['id'] in self._found:
            return
        self._found[video['id']] = video
        if len(self._found) % 10 == 0:
            self._emit(len(self._found))


def _is_list(entry):
    return entry.get('_type') in ('playlist', 'multi_video') or (
        entry.get('_type') in ('url', 'url_transparent')
        and bool(_LIST_RE.search(entry.get('ie_key') or '')))


def _is_live(info):
    return bool(info.get('is_live')) or info.get('live_status') in ('is_live', 'is_upcoming')


def _find(entry, list_address, number):
    """Where an entry can be downloaded from: its own address, or that of the list
    and its number in it."""
    if entry.get('_type') in ('url', 'url_transparent') or sites.is_tiktok(list_address):
        return entry.get('url') or entry.get('webpage_url') or '', None
    own = entry.get('webpage_url')
    if own and own != list_address:
        return own, None
    # Its `url`, if any, is that of the file, which does not work for long.
    return list_address, number


def _describe(entry, url, item=None):
    video = {
        'id': sites.video_id(
            url, entry.get('ie_key') or entry.get('extractor_key'), entry.get('id') or '', item),
        'title': entry.get('title') or entry.get('id') or url_basename(url) or 'Untitled',
        'url': url,
        'thumbnail': _pick_thumbnail(entry),
        'duration': int(entry.get('duration') or 0),
        'qualities': _qualities(entry),
    }
    return video if item is None else {**video, 'item': item}


# How people call the size of a picture.
_LABELS = (144, 240, 360, 480, 540, 720, 1080, 1440, 2160, 4320)

# In the order that sites.py prefers them.
_CODECS = ('avc', 'h264', 'h265', 'hev', 'hvc', 'vp', 'av01')


# What sound usually takes, in bytes.
_SOUND_PER_SECOND = 128000 // 8


def _qualities(entry):
    """The sizes that a video can be had in, the best first, each with its `label`,
    what `sites.options` calls it (`res`), and the size of the file in bytes, if
    that is known. None if the site has not told, as in most lists."""
    if not entry.get('formats'):
        return None
    sizes, sound = {}, None
    for f in entry['formats']:
        if f.get('vcodec') != 'none' and f.get('width') and f.get('height'):
            sizes.setdefault(_label(f['width'], f['height']), []).append(f)
        elif f.get('vcodec') == 'none' and (f.get('acodec') or '').startswith('mp4a'):
            sound = max(sound or 0, _size(f) or 0) or None
    if sound is None and entry.get('duration'):
        sound = int(entry['duration'] * _SOUND_PER_SECOND)
    qualities = []
    for label, formats in sorted(sizes.items(), reverse=True):
        best = min(formats, key=lambda f: (-(f.get('fps') or 0), _codec(f), -(_size(f) or 0)))
        size = _size(best)
        if size and best.get('acodec') == 'none':
            size = sound and size + sound
        qualities.append({
            'label': label,
            'res': max(min(f['width'], f['height']) for f in formats),
            'size': size,
        })
    return qualities


def _label(width, height):
    short, long = sorted((width, height))
    # Wide films have fewer lines than their name says.
    lines = max(short, round(long * 9 / 16))
    # Upright videos often have a few more. A name shall not promise too much.
    return next((label for label in _LABELS if 0.95 <= lines / label <= 1.13), lines)


def _codec(f):
    codec = f.get('vcodec') or ''
    return next((i for i, name in enumerate(_CODECS) if codec.startswith(name)), len(_CODECS))


def _size(f):
    return f.get('filesize') or f.get('filesize_approx')


def _is_short_url(url):
    if not url:
        return False
    u = url.strip().lower()
    return any(link in u for link in _SHORT_LINKS)


def _expand_short_url(url):
    try:
        req = urllib.request.Request(
            url,
            headers={
                'User-Agent': sites.options(url)['http_headers']['User-Agent'],
                'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
            },
        )
        # urlopen follows redirects by default; geturl() returns the final URL.
        with urllib.request.urlopen(req, timeout=15) as resp:
            return resp.geturl()
    except Exception:
        return None


def _pick_thumbnail(entry):
    t = entry.get('thumbnail')
    if t:
        return t
    thumbs = entry.get('thumbnails') or []
    # yt-dlp puts the best one last. For TikTok that is the first frame of the
    # video, which is often black; `cover` is what TikTok itself shows.
    thumbs = [t for t in thumbs if t.get('id') == 'cover'] or thumbs
    if thumbs:
        return thumbs[-1].get('url') or ''
    return ''
