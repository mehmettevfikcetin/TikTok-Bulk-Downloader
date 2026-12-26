import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:tiktok_indirici/core/services/backend.dart';
import 'package:tiktok_indirici/core/services/cookie_service.dart';
import 'package:tiktok_indirici/core/services/preferences.dart';
import 'package:tiktok_indirici/core/services/python_service.dart';
import 'package:tiktok_indirici/features/settings/settings_screen.dart';
import 'package:tiktok_indirici/l10n/app_localizations.dart';

import '../fakes.dart';

class _ValidCookies extends CookieService {
  int logins = 0;

  @override
  Future<bool> logIn() async => ++logins > 0;
  @override
  Future<CookieStatus> getStatus() async => CookieStatus.valid;
  @override
  int? get cookieAgeDays => 1;
}

void main() {
  late List<String> calls;

  late _ValidCookies cookies;

  /// Opens the settings. [update] is what the backend answers when asked for a
  /// new engine: a version, null when there is nothing newer, or an exception.
  Future<void> pumpSettings(
    WidgetTester tester, {
    Object? update,
    bool downloading = false,
  }) async {
    calls = [];
    cookies = _ValidCookies();
    appPreferences.value = const Preferences(folder: r'C:\saved');
    PackageInfo.setMockInitialValues(
      appName: 'app',
      packageName: 'app',
      version: '1.2.3',
      buildNumber: '1',
      buildSignature: '',
    );
    tester.view.physicalSize = const Size(1080, 6000);
    addTearDown(tester.view.reset);
    var version = '2026.03.17';
    fakeBackend((method, args) {
      calls.add(method == 'setFolder' ? 'folder ${args['path']}' : method);
      switch (method) {
        case 'getYtdlpVersion':
          return version;
        case 'updateEngine':
          if (update is Exception) throw update;
          if (update == null) return null;
          return version = update as String;
        case 'loadQueue':
          return {
            'running': downloading,
            'queue': jsonEncode({'videos': [], 'waiting': 0, 'stopReason': null}),
          };
        case 'setFolder' when '${args['path']}'.startsWith('Z:'):
          throw const BackendException('no such drive');
      }
      return null;
    });
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: SettingsScreen(
          cookieService: cookies,
          python: PythonService(),
          onCookieCleared: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> updateEngine(
    WidgetTester tester, {
    Object? update,
    bool downloading = false,
  }) async {
    await pumpSettings(tester, update: update, downloading: downloading);
    await tester.tap(find.textContaining('yt-dlp 2026.03.17'));
    await tester.pumpAndSettle();
  }

  testWidgets('offers to log in', (tester) async {
    await pumpSettings(tester);
    expect(find.text('TikTok girişi'), findsOneWidget);

    await tester.tap(find.text('TikTok\'a giriş yap'));
    await tester.pumpAndSettle();

    expect(cookies.logins, 1);
    expect(find.text('Giriş yapıldı.'), findsOneWidget);
  });

  testWidgets('a new engine is used at once', (tester) async {
    await updateEngine(tester, update: '2026.12.12');

    expect(find.text('Motor güncellendi: yt-dlp 2026.12.12'), findsOneWidget);
    expect(find.textContaining('yt-dlp 2026.12.12. Kendili'), findsOneWidget);
  });

  group('the folder', () {
    late FakePicker picker;
    setUp(() => FilePicker.platform = picker = FakePicker());

    Future<void> change(WidgetTester tester, String? to) async {
      picker.folder = to;
      await tester.tap(find.text('Değiştir'));
      await tester.pumpAndSettle();
    }

    testWidgets('can be changed', (tester) async {
      await pumpSettings(tester);
      expect(find.text(r'C:\saved'), findsOneWidget);

      await change(tester, r'D:\Videolar');

      expect(calls.last, r'folder D:\Videolar');
      expect(find.text(r'D:\Videolar'), findsOneWidget);
    });

    testWidgets('stays when nothing is chosen, or it does not work',
        (tester) async {
      await pumpSettings(tester);

      await change(tester, null);
      await change(tester, r'Z:\gone');

      expect(find.textContaining('no such drive'), findsOneWidget);
      expect(find.text(r'C:\saved'), findsOneWidget);
    });

    testWidgets('stays while something is downloaded', (tester) async {
      await pumpSettings(tester, downloading: true);

      await change(tester, r'D:\Videolar');

      expect(find.textContaining('İndirme sürerken'), findsOneWidget);
      expect(find.text(r'C:\saved'), findsOneWidget);
    });
  });

  testWidgets('says so when there is nothing newer', (tester) async {
    await updateEngine(tester);

    expect(find.text('Motor zaten güncel.'), findsOneWidget);
  });

  testWidgets('a failed update is explained', (tester) async {
    await updateEngine(
      tester,
      update: const BackendException('[[update_failed]] timed out'),
    );

    expect(find.textContaining('Motor güncellenemedi'), findsOneWidget);
    expect(find.textContaining('[['), findsNothing);
  });

  testWidgets('sounds can be switched off', (tester) async {
    await pumpSettings(tester);

    await tester.tap(find.text('Sesler'));
    await tester.pumpAndSettle();

    expect(appPreferences.value.sounds, isFalse);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
  });

  testWidgets('the theme can be chosen', (tester) async {
    await pumpSettings(tester);

    await tester.tap(find.text('Açık'));
    await tester.pumpAndSettle();

    expect(appPreferences.value.themeMode, ThemeMode.light);
  });

  testWidgets('the exercise can be done again', (tester) async {
    await pumpSettings(tester);

    await tester.tap(find.text('Nasıl kullanılır?'));
    await tester.pumpAndSettle();
    expect(find.text('Bağlantıyı kopyalayın'), findsOneWidget);
    await tester.tap(find.byTooltip('Paylaş'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bağlantıyı kopyala'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Devam'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Başlat (6)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Devam'));
    await tester.pumpAndSettle();

    expect(find.text('Nasıl kullanılır?'), findsOneWidget);
  });

  for (final size in const [Size(424, 520), Size(1366, 700)]) {
    testWidgets('fits ${size.width} x ${size.height} with large text',
        (tester) async {
      await pumpSettings(tester);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearAllTestValues);

      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  }
}
