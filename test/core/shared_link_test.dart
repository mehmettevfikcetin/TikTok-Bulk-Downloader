import 'package:flutter_test/flutter_test.dart';
import 'package:tiktok_indirici/core/services/shared_link.dart';

void main() {
  test('finds the link in what TikTok shares or the user pastes', () {
    for (final (text, link) in [
      ('https://vm.tiktok.com/ZM1abc/', 'https://vm.tiktok.com/ZM1abc/'),
      (
        'Şu videoya bak! #TikTok > https://vm.tiktok.com/ZM1abc/ harika',
        'https://vm.tiktok.com/ZM1abc/'
      ),
      (
        'Bak:\nhttps://www.tiktok.com/@a.b/video/12?lang=tr\n',
        'https://www.tiktok.com/@a.b/video/12?lang=tr'
      ),
      ('(https://www.tiktok.com/t/ZT1).', 'https://www.tiktok.com/t/ZT1'),
      (' tiktok.com/@user ', 'https://tiktok.com/@user'),
      ('www.tiktok.com/@user/photo/1', 'https://www.tiktok.com/@user/photo/1'),
      ('HTTPS://VM.TIKTOK.COM/ZM1/', 'HTTPS://VM.TIKTOK.COM/ZM1/'),
      // Other sites, and how they share.
      (
        'https://youtu.be/a_b-C?si=xyz',
        'https://youtu.be/a_b-C?si=xyz',
      ),
      (
        'Bir X gönderisi: https://x.com/user/status/12?s=20.',
        'https://x.com/user/status/12?s=20'
      ),
      (
        'https://www.instagram.com/reel/AbC/?igsh=MTI=',
        'https://www.instagram.com/reel/AbC/?igsh=MTI='
      ),
      ('youtube.com/watch?v=1', 'https://youtube.com/watch?v=1'),
      // One that is written in full is meant rather than what looks like one.
      ('Yeni.Bölüm.com/a https://x.com/1', 'https://x.com/1'),
    ]) {
      expect(findLink(text), link, reason: text);
    }
  });

  test('finds nothing in other texts', () {
    for (final text in [
      '',
      'merhaba',
      'tiktok.com',
      'Geldim.sonra gittim',
      'ali@example.com/x',
      'https://',
      'https://localhost',
    ]) {
      expect(findLink(text), isNull, reason: text);
    }
  });

  test('knows TikTok from other sites', () {
    for (final (link, isTikTok) in [
      ('https://vm.tiktok.com/ZM1/', true),
      ('HTTPS://WWW.TIKTOK.COM/@user', true),
      ('https://tiktok.com.example.org/@user', false),
      ('https://nottiktok.com/@user', false),
      ('https://www.youtube.com/watch?v=tiktok.com/', false),
    ]) {
      expect(isTikTokLink(link), isTikTok, reason: link);
    }
  });

  test('some links are most likely for this app', () {
    for (final link in [
      'https://vm.tiktok.com/ZM1/',
      'https://www.tiktok.com/@a/video/1',
      'https://youtu.be/a',
      'https://m.youtube.com/watch?v=a',
      'https://x.com/a/status/1',
      'https://www.instagram.com/reel/a/',
      'https://tr.pinterest.com/pin/1/',
    ]) {
      expect(isVideoLink(link), isTrue, reason: link);
    }
    for (final link in [
      'https://example.org/watch',
      'https://www.youtube.com/',
      'https://nottiktok.com/@a',
      'https://netflix.com/title/1',
      'https://example.org/?to=https://youtu.be/a',
    ]) {
      expect(isVideoLink(link), isFalse, reason: link);
    }
  });
}
