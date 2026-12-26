"""Tests for links to other sites than TikTok (see test_downloader.py)."""

import os
import sys
import unittest
from unittest import mock

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(__file__))

import test_downloader as base  # noqa: E402 — puts the Python of the app on the path

import yt_dlp  # noqa: E402

import downloader  # noqa: E402
import link_fetcher  # noqa: E402
import sites  # noqa: E402

WATCH = 'https://www.youtube.com/watch?v=a_b-c'
TWEET = 'https://x.com/user/status/1'


class OtherLinkTest(unittest.TestCase):
    def fetch(self, url, *answers):
        """Fetches `url`; yt-dlp gives each of `answers` in turn."""
        with mock.patch.object(yt_dlp.YoutubeDL, 'extract_info', side_effect=answers) as extract:
            videos = link_fetcher.fetch_collection_links(url, None)
        self.asked_for = [call.args[0] for call in extract.call_args_list]
        return videos

    def error(self, url, *answers):
        with self.assertRaises(RuntimeError) as caught:
            self.fetch(url, *answers)
        return str(caught.exception)

    def test_a_single_video(self):
        video, = self.fetch(WATCH, {
            'id': 'a_b-c', 'extractor_key': 'Youtube', 'title': 'clip', 'duration': 7.4,
            'webpage_url': WATCH, 'formats': [], 'thumbnail': 'cover'})

        self.assertEqual({k: video[k] for k in ('title', 'url', 'duration', 'thumbnail', 'single')},
                         {'title': 'clip', 'url': WATCH, 'duration': 7, 'thumbnail': 'cover',
                          'single': 'true'})

    def test_the_link_is_left_as_it_is(self):
        self.fetch(WATCH + '&list=x', {'id': '1', 'extractor_key': 'Youtube', 'formats': []})

        self.assertEqual(self.asked_for, [WATCH + '&list=x'])

    def test_ids_can_be_told_from_the_name_of_a_file(self):
        # FileStorageHelper.kt takes what follows the last underscore.
        ids = [
            self.fetch(link, {'id': an_id, 'extractor_key': site, 'formats': []})[0]['id']
            for link, site, an_id in [
                (WATCH, 'Youtube', 'a_b-c'),
                (WATCH, 'Youtube', 'a-b_c'),
                (TWEET, 'Twitter', '1'),
                ('https://vk.com/video-1_2', 'VK', '-1_2'),
                # Named after the file in the link, so many have the same one.
                ('https://a.example/index.m3u8', 'Generic', 'index'),
                ('https://b.example/index.m3u8', 'Generic', 'index'),
            ]]

        self.assertEqual(len(set(ids)), 6, ids)
        for an_id in ids:
            self.assertRegex(an_id, r'^[a-z0-9]+-[0-9a-f]+$')

    def test_a_video_has_the_same_id_alone_and_in_a_list(self):
        alone, = self.fetch(WATCH, {'id': 'a_b-c', 'extractor_key': 'Youtube', 'formats': []})
        listed, = self.fetch('https://www.youtube.com/playlist?list=x', {
            '_type': 'playlist', 'extractor_key': 'YoutubeTab', 'entries': [
                {'_type': 'url', 'ie_key': 'Youtube', 'id': 'a_b-c', 'title': 'clip', 'url': WATCH}]})

        self.assertEqual(alone['id'], listed['id'])
        self.assertEqual(listed['url'], WATCH)

    def test_videos_of_which_only_the_link_is_known(self):
        videos = self.fetch('https://news.example/story', {
            '_type': 'playlist', 'extractor_key': 'Generic', 'entries': [
                {'_type': 'url', 'url': 'https://news.example/first', 'ie_key': None},
                {'_type': 'url', 'url': 'https://news.example/second', 'ie_key': None}]})

        self.assertEqual([v['title'] for v in videos], ['first', 'second'])
        self.assertEqual(len({v['id'] for v in videos}), 2)

    def test_several_videos_in_one_post_are_told_apart(self):
        videos = self.fetch(TWEET, {
            '_type': 'playlist', 'extractor_key': 'Twitter', 'webpage_url': TWEET, 'entries': [
                {'id': '11', 'title': 'one', 'formats': [{'url': 'https://video.example/11.mp4'}]},
                {'id': '12', 'title': 'two', 'url': 'https://video.example/12.mp4'}]})

        self.assertEqual([(v['url'], v['item']) for v in videos], [(TWEET, 1), (TWEET, 2)])

    def test_lists_within_a_list_are_opened(self):
        channel = 'https://www.youtube.com/@channel'
        tab = {'_type': 'url', 'ie_key': 'YoutubeTab'}
        video = {'_type': 'url', 'ie_key': 'Youtube'}

        videos = self.fetch(
            channel,
            {'_type': 'playlist', 'entries': [
                {**tab, 'url': channel + '/videos'}, {**tab, 'url': channel + '/shorts'}]},
            {'_type': 'playlist', 'entries': [{**video, 'id': '1', 'url': WATCH + '1'}]},
            {'_type': 'playlist', 'entries': [{**video, 'id': '2', 'url': WATCH + '2'},
                                              {**video, 'id': '1', 'url': WATCH + '1'}]})

        self.assertEqual([v['url'] for v in videos], [WATCH + '1', WATCH + '2'])
        self.assertEqual(self.asked_for, [channel, channel + '/videos', channel + '/shorts'])

    def test_one_unreadable_part_does_not_cost_the_rest_of_a_list(self):
        tab = {'_type': 'url', 'ie_key': 'YoutubeTab'}
        listed = {'_type': 'playlist', 'entries': [{**tab, 'url': 'a'}, {**tab, 'url': 'b'}]}
        failure = yt_dlp.utils.DownloadError('ERROR: [youtube:tab] a: HTTP Error 404: Not Found')
        videos = {'_type': 'playlist', 'entries': [
            {'_type': 'url', 'ie_key': 'Youtube', 'id': '1', 'url': WATCH}]}

        self.assertEqual(len(self.fetch('https://www.youtube.com/@a', listed, failure, videos)), 1)
        self.assertIn('[[not_found]]', self.error(
            'https://www.youtube.com/@a', listed, failure, failure))

    def test_live_streams_are_not_offered(self):
        live = {'id': '1', 'extractor_key': 'Youtube', 'is_live': True, 'formats': []}
        self.assertTrue(self.error(WATCH, live).startswith('[[live]]'))

        videos = self.fetch('https://www.youtube.com/@a/streams', {'_type': 'playlist', 'entries': [
            {'_type': 'url', 'ie_key': 'Youtube', 'id': '1', 'url': WATCH + '1',
             'live_status': 'is_live'},
            {'_type': 'url', 'ie_key': 'Youtube', 'id': '2', 'url': WATCH + '2',
             'live_status': 'is_upcoming'},
            {'_type': 'url', 'ie_key': 'Youtube', 'id': '3', 'url': WATCH + '3',
             'live_status': 'was_live'}]})
        self.assertEqual([v['url'] for v in videos], [WATCH + '3'])

    def test_what_a_page_embeds_is_described_by_what_it_leads_to(self):
        page = 'https://news.example/story'

        video, = self.fetch(
            page, {'_type': 'url_transparent', 'url': WATCH, 'ie_key': 'Youtube', 'title': 'Story'},
            {'id': 'a_b-c', 'extractor_key': 'Youtube', 'title': 'clip', 'duration': 3})

        # The page itself is asked again: it may be the only one allowed to embed it.
        self.assertEqual((video['title'], video['duration'], video['url']), ('Story', 3, page))


class SiteOptionsTest(unittest.TestCase):
    def test_only_tiktok_is_told_what_is_meant_for_tiktok(self):
        for link in ('https://www.tiktok.com/@a/video/1', 'https://vm.tiktok.com/a',
                     'http://tiktok.com/@a'):
            self.assertTrue(sites.is_tiktok(link), link)
            self.assertIn('tiktok', sites.options(link)['http_headers']['Referer'])
        for link in (WATCH, 'https://tiktok.com.example.org/@a', 'https://a.example/tiktok.com/',
                     'https://nottiktok.com/@a', '', None):
            self.assertFalse(sites.is_tiktok(link), link)
            self.assertNotIn('http_headers', sites.options(link))

    def test_knows_the_links_of_youtube(self):
        for link in (WATCH, 'https://youtu.be/abc', 'https://m.youtube.com/watch?v=abc',
                     'https://music.youtube.com/playlist?list=x', 'http://YOUTUBE.com/shorts/abc',
                     'https://www.youtube-nocookie.com/embed/abc'):
            self.assertTrue(sites.is_youtube(link), link)
        for link in ('https://www.tiktok.com/@youtube.com/video/1', 'https://notyoutube.com/a',
                     'https://youtube.com.example.org/a', 'https://example.org/youtube.com', '', None):
            self.assertFalse(sites.is_youtube(link), link)

    def chosen(self, *videos, url=WATCH, quality=None):
        formats = [{'format_id': name, 'url': 'https://a.example/v', 'height': height,
                    'width': height * 16 // 9, 'vcodec': codec, 'acodec': 'none', 'ext': ext,
                    'dynamic_range': more[0] if more else 'SDR'}
                   for name, height, codec, ext, *more in videos] + [
            {'format_id': 'opus', 'url': 'https://a.example/a', 'vcodec': 'none',
             'acodec': 'opus', 'ext': 'webm', 'abr': 160},
            {'format_id': 'aac', 'url': 'https://a.example/a', 'vcodec': 'none',
             'acodec': 'mp4a.40.2', 'ext': 'm4a', 'abr': 128},
        ]
        with yt_dlp.YoutubeDL({'quiet': True, **sites.options(url, quality)}) as ydl:
            info = ydl.process_video_result(
                {'id': '1', 'title': 'a', 'extractor': 'x', 'formats': formats}, download=False)
        return info['format_id'].split('+')[0]

    ALL = (
        ('360', 360, 'avc1.4d401e', 'mp4'), ('720', 720, 'avc1.4d401f', 'mp4'),
        ('1080-vp9', 1080, 'vp9', 'webm'), ('1080', 1080, 'avc1.640028', 'mp4'),
        ('2160', 2160, 'vp9', 'webm'), ('2160-av1', 2160, 'av01.0.12M.08', 'mp4'),
    )

    def test_the_best_there_is_unless_the_user_wants_less(self):
        # Among the same size, what every player of Windows can show.
        for quality, best in ((None, '2160'), (2160, '2160'), (1440, '1080'), (1080, '1080'),
                              (720, '720'), (480, '360'),
                              # Less than there is: then the least.
                              (240, '360')):
            with self.subTest(quality=quality):
                self.assertEqual(self.chosen(*self.ALL, quality=quality), best)

    def test_the_same_for_tiktok(self):
        link = 'https://www.tiktok.com/@a/video/1'
        videos = (('h265', 1080, 'h265', 'mp4'), ('h264-720', 720, 'h264', 'mp4'),
                  ('h265-720', 720, 'h265', 'mp4'), ('h264-1080', 1080, 'h264', 'mp4'))

        self.assertEqual(self.chosen(*videos, url=link), 'h264-1080')
        self.assertEqual(self.chosen(*videos[:3], url=link), 'h265')
        self.assertEqual(self.chosen(*videos, url=link, quality=720), 'h264-720')

    def test_colours_that_most_screens_cannot_show_are_left_out(self):
        self.assertEqual(self.chosen(('hdr', 2160, 'vp9.2', 'webm', 'HDR10'),
                                     ('sdr', 2160, 'vp9', 'webm')), 'sdr')

    def test_a_picture_that_was_blown_up_is_only_the_last_resort(self):
        blown_up = ('248-sr', 1080, 'vp9', 'webm')

        self.assertEqual(self.chosen(('136', 720, 'avc1.4d401f', 'mp4'), blown_up), '136')
        self.assertEqual(self.chosen(blown_up), '248-sr')


class QualitiesTest(unittest.TestCase):
    """What the user can choose from."""

    def qualities(self, formats, **info):
        with mock.patch.object(yt_dlp.YoutubeDL, 'extract_info', return_value={
                'id': '1', 'title': 'a', 'formats': formats, **info}):
            video, = link_fetcher.fetch_collection_links(WATCH, None)
        return video['qualities']

    @staticmethod
    def video(width, height, codec='avc1', size=None, sound='none', **more):
        return {'format_id': 'x', 'width': width, 'height': height, 'vcodec': codec,
                'acodec': sound, 'filesize': size, **more}

    SOUND = {'format_id': 'a', 'vcodec': 'none', 'acodec': 'mp4a.40.2', 'filesize': 1000}

    def test_each_size_once_the_best_first(self):
        self.assertEqual(
            self.qualities([
                self.video(640, 360, size=5000), self.video(1920, 1080, 'vp9', size=70000),
                self.video(1920, 1080, size=90000), self.video(3840, 2160, 'av01', size=200000),
                self.video(3840, 2160, 'vp9', size=400000), self.SOUND,
                {'format_id': 'sb0', 'vcodec': 'none', 'acodec': 'none', 'width': 48, 'height': 27},
            ]),
            # With the sound, and of the file that would be chosen.
            [{'label': 2160, 'res': 2160, 'size': 401000},
             {'label': 1080, 'res': 1080, 'size': 91000},
             {'label': 360, 'res': 360, 'size': 6000}])

    def test_they_have_the_names_that_people_know(self):
        for width, height, label in ((1080, 1920, 1080), (576, 1024, 540), (608, 1080, 540),
                                     (1920, 1072, 1080), (1920, 804, 1080),
                                     (854, 480, 480), (320, 240, 240), (640, 640, 640)):
            with self.subTest(width=width, height=height):
                quality, = self.qualities([self.video(width, height)])

                self.assertEqual(quality, {'label': label, 'res': min(width, height), 'size': None})

    def test_a_size_that_is_not_known_is_not_made_up(self):
        quality, = self.qualities([self.video(1920, 1080, size=90000), {**self.SOUND, 'filesize': None}])

        self.assertIsNone(quality['size'])

    def test_sound_of_unknown_size_is_reckoned_from_its_length(self):
        # As TikTok has it.
        quality, = self.qualities(
            [self.video(1080, 1920, 'h265', size=9000000),
             {'format_id': 'audio', 'vcodec': 'none', 'acodec': 'mp3'}], duration=177)

        self.assertEqual(quality['size'], 9000000 + 177 * 16000)

    def test_sound_within_the_video_counts_once(self):
        quality, = self.qualities([self.video(720, 1280, size=90000, sound='aac'), self.SOUND])

        self.assertEqual(quality['size'], 90000)

    def test_photos_and_music_have_none(self):
        self.assertEqual(self.qualities([self.SOUND]), [])

    def test_a_list_does_not_tell_them(self):
        entries = [{'_type': 'url', 'ie_key': 'Youtube', 'id': '1', 'url': WATCH},
                   {'_type': 'url', 'ie_key': 'TikTok', 'id': '2', 'url': WATCH, 'formats': []}]
        with mock.patch.object(yt_dlp.YoutubeDL, 'extract_info', return_value={
                '_type': 'playlist', 'entries': entries}):
            videos = link_fetcher.fetch_collection_links(WATCH, None)

        self.assertEqual([v['qualities'] for v in videos], [None, None])


def transport_stream(ydl, name, info, *args, **kwargs):
    with open(name, 'wb') as f:
        f.write((b'G' + bytes(187)) * 5)
    return True, True


class OtherDownloadTest(base.QueueTest):
    def setUp(self):
        super().setUp()
        self.server = base.ClipServer(self)
        self.storage = base.Storage()

    def queue(self, *videos):
        self.store.replace([
            {'title': '', 'thumbnail': '', 'duration': 0, **video} for video in videos])
        self.store.start()

    def run_with(self, *infos, storage=None):
        """Downloads the queue; yt-dlp finds each of `infos` in turn."""
        infos = list(infos)
        self.params = []

        def extract(ydl, url, download=True, **_):
            self.params.append(dict(ydl.params))
            return ydl.process_ie_result(infos.pop(0), download)

        with mock.patch.object(yt_dlp.YoutubeDL, 'extract_info', extract), \
                mock.patch.object(downloader, 'RETRY_DELAYS', {}):
            return self.run_store(storage or self.storage)

    def clip(self, name='clip', **more):
        return {'id': 'x_y', 'title': name, 'extractor': 'x', 'extractor_key': 'X',
                'url': self.server.url(name), 'ext': 'mp4', **more}

    def error_of(self, video_id):
        return self.recorder.last_for(video_id)['error']

    def test_the_file_ends_with_the_id_that_the_list_has(self):
        self.queue({'id': 'x-0123', 'url': WATCH})

        self.run_with(self.clip())

        self.assertEqual(list(self.storage.saved), ['clip_x-0123.mp4'])

    def test_one_of_several_videos_in_a_post(self):
        self.queue({'id': 'x-2', 'url': TWEET, 'item': 2})

        self.run_with({'_type': 'playlist', 'id': '1', 'extractor': 'x', 'extractor_key': 'X',
                       'entries': [self.clip('one'), self.clip('two')]})

        self.assertEqual(self.params[0]['playlist_items'], '2')
        self.assertEqual(list(self.storage.saved), ['two_x-2.mp4'])

    def test_sound_without_a_picture_is_saved_too(self):
        self.queue({'id': 'x-1', 'url': 'https://soundcloud.com/a/b'})

        self.run_with(self.clip('song', vcodec='none', acodec='mp3', ext='mp3'))

        self.assertEqual(list(self.storage.saved), ['song_x-1.mp3'])

    def test_a_live_stream_is_not_recorded_without_end(self):
        self.queue({'id': 'x-1', 'url': WATCH})

        self.run_with(self.clip(is_live=True))

        self.assertTrue(self.error_of('x-1').startswith('[[live]]'), self.error_of('x-1'))
        self.assertEqual(self.server.requests, [])

    def test_a_stream_is_turned_into_a_file_that_phones_can_play(self):
        def remux_ts(source, target):
            with open(target, 'wb') as f:
                f.write(b'mp4 of ' + os.path.basename(source).encode()[:4])
            return 0.5
        self.storage.remux_ts = remux_ts
        self.queue({'id': 'x-1', 'url': WATCH})

        with mock.patch.object(yt_dlp.YoutubeDL, 'dl', transport_stream):
            self.run_with(self.clip())

        self.assertEqual(self.storage.saved, {'clip_x-1.mp4': b'mp4 of clip'})

    def test_a_stream_that_cannot_be_turned_into_one_is_an_error(self):
        def remux_ts(source, target):
            raise OSError('no track')
        self.storage.remux_ts = remux_ts
        self.queue({'id': 'x-1', 'url': WATCH})

        with mock.patch.object(yt_dlp.YoutubeDL, 'dl', transport_stream):
            self.run_with(self.clip())

        self.assertIn('no track', self.error_of('x-1'))
        self.assertEqual(self.storage.saved, {})

    def test_a_stream_that_lost_its_end_is_not_passed_off_as_whole(self):
        for written, is_whole in ((39.2, True), (30.0, False)):
            with self.subTest(written=written):
                storage = base.Storage()

                def remux_ts(source, target):
                    os.replace(source, target)
                    open(source, 'wb').close()
                    return written
                storage.remux_ts = remux_ts
                self.queue({'id': 'x-1', 'url': WATCH})

                with mock.patch.object(yt_dlp.YoutubeDL, 'dl', transport_stream), \
                        mock.patch.object(downloader, 'save_downloaded_id'):
                    self.run_with(*[self.clip(duration=40)] * 3, storage=storage)

                self.assertEqual(bool(storage.saved), is_whole)
                self.assertEqual('30 of 40 seconds' in (self.error_of('x-1') or ''), not is_whole)

    def test_a_stream_with_a_missing_piece_is_an_error(self):
        self.queue({'id': 'x-1', 'url': WATCH})

        self.run_with(*[self.clip(protocol='http_dash_segments', fragments=[
            {'url': self.server.url(name)} for name in ('one', 'missing', 'three')])] * 3)

        self.assertEqual(self.storage.saved, {})
        self.assertIn('HTTP Error 404', self.error_of('x-1'))

    def test_progress_does_not_start_again_with_the_sound(self):
        def part(name, codecs, size):
            return {'format_id': name, 'url': self.server.url(name), 'ext': 'mp4',
                    'filesize': size, **codecs}
        size = len(self.server.content)
        for sizes, video_share in {(size * 3, size): 75, (None, None): 90}.items():
            with self.subTest(sizes=sizes):
                self.queue({'id': 'x-1', 'url': WATCH})
                self.assertEqual(self.store.waiting_count(), 1)
                with mock.patch.object(yt_dlp.postprocessor.FFmpegMergerPP, 'available', True), \
                        mock.patch.object(yt_dlp.postprocessor.FFmpegMergerPP, 'run',
                                          lambda pp, info: ([], info)), \
                        mock.patch.object(downloader, 'save_downloaded_id'):
                    self.run_with(self.clip(url=None, formats=[
                        part('v', {'vcodec': 'avc1', 'acodec': 'none', 'height': 720}, sizes[0]),
                        part('a', {'vcodec': 'none', 'acodec': 'mp4a'}, sizes[1])]))

                percents = [e['percent'] for e in self.recorder.events
                            if e['status'] == 'downloading']
                self.assertEqual(percents, sorted(set(percents)))
                self.assertIn(video_share, percents)
                self.assertGreater(max(percents), 97)

    def test_the_connection_is_checked_at_the_site_itself(self):
        with mock.patch('socket.create_connection') as connect:
            self.assertTrue(downloader._is_online('https://www.youtube.com/watch?v=1'))
            self.assertTrue(downloader._is_online('http://a.example:8080/x'))

        self.assertEqual([call.args[0] for call in connect.call_args_list],
                         [('www.youtube.com', 443), ('a.example', 8080)])


if __name__ == '__main__':
    unittest.main()
