import 'package:flutter_test/flutter_test.dart';
import 'package:tiktok_indirici/core/services/error_messages.dart';
import 'package:tiktok_indirici/l10n/app_localizations_en.dart';
import 'package:tiktok_indirici/l10n/app_localizations_tr.dart';

void main() {
  final tr = AppLocalizationsTr();
  final en = AppLocalizationsEn();

  test('a coded error is shown in the app language', () {
    const raw = 'RuntimeError: [[network]] Unable to download webpage';

    expect(describeError(tr, raw).message, tr.errorNetwork);
    expect(describeError(en, raw).message, en.errorNetwork);
  });

  test('every code sent by Python has its own text', () {
    // Keep in step with CODES in android/app/src/main/python/app_errors.py
    // and the update_failed of engine.py.
    const codes = [
      'bad_cookies',
      'network',
      'login_required',
      'not_found',
      'region_blocked',
      'rejected',
      'unsupported',
      'no_videos',
      'extraction_failed',
      'live',
      'drm',
      'save_failed',
      'update_failed',
      'unknown',
    ];

    for (final link in ['https://www.tiktok.com/@a', 'https://youtu.be/a']) {
      final texts = {
        for (final c in codes)
          describeError(tr, '[[$c]] x', link: link).message,
      };

      expect(texts, hasLength(codes.length), reason: link);
      expect(texts.where((t) => t.contains('[[')), isEmpty);
    }
  });

  test('a login to TikTok is not offered for other sites', () {
    for (final code in ['login_required', 'no_videos', 'bad_cookies']) {
      bool offered(String link) =>
          describeError(tr, '[[$code]] x', link: link).loginMayHelp;

      expect(offered('https://vm.tiktok.com/a'), isTrue, reason: code);
      expect(offered('https://www.instagram.com/p/a'), isFalse, reason: code);
    }
  });

  test('other sites are not called TikTok', () {
    for (final code in ['rejected', 'extraction_failed', 'region_blocked', 'no_videos']) {
      final text =
          describeError(tr, '[[$code]] x', link: 'https://youtu.be/a').message;

      expect(text, isNot(contains('TikTok')), reason: code);
    }
  });

  test('the technical detail stays available for the error screen', () {
    final error = describeError(tr, '[[save_failed]] No space left on device');

    expect(error.detail, 'No space left on device');
    expect(error.full, '${tr.errorSaveFailed}\n\nNo space left on device');
  });

  test('an error without a code loses only its Python class prefix', () {
    final error = describeError(tr, 'ValueError: something odd');

    expect(error.message, 'something odd');
    expect(error.full, 'something odd');
  });

  test('an unexpected error without a detail does not end in a colon', () {
    expect(describeError(tr, '[[unknown]]').message, tr.unknownError);
  });

  test('a missing error falls back to the generic text', () {
    expect(describeError(tr, null).message, tr.unknownError);
    expect(describeError(tr, '  ').message, tr.unknownError);
  });
}
