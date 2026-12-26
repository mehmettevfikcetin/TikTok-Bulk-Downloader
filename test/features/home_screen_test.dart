import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiktok_indirici/core/services/backend.dart';
import 'package:tiktok_indirici/core/services/cookie_service.dart';
import 'package:tiktok_indirici/core/services/preferences.dart';
import 'package:tiktok_indirici/features/home/home_screen.dart';
import 'package:tiktok_indirici/l10n/app_localizations.dart';

import '../fakes.dart';

class _Cookies extends CookieService {
  var status = CookieStatus.valid;

  @override
  Future<CookieStatus> getStatus() async => status;
  @override
  int? get cookieAgeDays => 1;
  @override
  Future<bool> logIn() async {
    status = CookieStatus.valid;
    return true;
  }
}

Map<String, Object?> _video(String id) =>
    {
      'id': id,
      'title': 'video $id',
      'url': 'https://www.tiktok.com/@a/video/$id',
      'thumbnail': '',
      'duration': 5,
    };

void main() {
  late List<Map<String, Object?>> nextFetch;
  BackendException? fetchError;
  late FakeProcess Function() backend;
  late _Cookies cookies;

  /// Whether each look at the saved list was the first one of the app.
  late List<bool> opened;

  /// When set, fetching takes until it completes.
  Completer<void>? fetching;

  /// What the clipboard has.
  String? clipboard;

  /// What version 1 of the program has left on this PC.
  Map<String, Object>? oldFolder;

  /// The file of any video, or null when it is gone.
  String? savedFile;

  /// What was opened in other programs.
  late List<String> opens;

  /// What Windows was told.
  late List<(String, Map<Object?, Object?>)> desktop;

  /// What the backend keeps on disk, and what it was asked to do.
  late Map<String, Object?> saved;
  late bool running;
  late List<String> calls;

  /// It tells something by itself.
  void tell(String event, Object data) =>
      backend().say({'event': event, 'data': data});
  void progress(Map<String, Object> event) => tell('download_progress', event);

  void save(
    List<Map<String, Object?>> videos, {
    int waiting = 0,
    String? stopReason,
  }) =>
      saved = {'videos': videos, 'waiting': waiting, 'stopReason': stopReason};

  setUp(() {
    fetchError = null;
    fetching = null;
    cookies = _Cookies();
    running = false;
    clipboard = null;
    oldFolder = null;
    savedFile = r'C:\saved\video.mp4';
    opens = [];
    calls = [];
    opened = [];
    save([]);
    appPreferences.value = const Preferences(folder: r'C:\saved');
  });

  Future<void> pumpHome(WidgetTester tester) async {
    desktop = listenToDesktop();
    backend = fakeBackend((method, args) async {
      switch (method) {
        case 'fetchLinks':
          calls.add('fetch ${args['url']}');
          await fetching?.future;
          if (fetchError != null) throw fetchError!;
          save(nextFetch);
          return jsonEncode(nextFetch);
        case 'loadQueue':
          opened.add(args['opening']! as bool);
          return {'running': running, 'queue': jsonEncode(saved)};
        case 'startDownloads':
          running = true;
          calls.add([
            'start ${(args['ids']! as List).join(',')}',
            if (args['quality'] != null) 'in ${args['quality']}',
          ].join(' '));
        case 'resumeDownloads' || 'retryFailedDownloads':
          running = true;
          calls.add(method);
        case 'clearQueue':
          calls.add(method);
          save([]);
        case 'retryDownload' || 'pauseDownloads' || 'cancelDownloads':
          calls.add(method);
        case 'oldFolder':
          return oldFolder;
        case 'setFolder':
          if ('${args['path']}'.startsWith('Z:')) {
            throw const BackendException('no such drive');
          }
          calls.add('folder ${args['path']}');
        case 'findSaved':
          return savedFile;
      }
      return null;
    });
    // The list is what these tests are about.
    addTearDown(() => calls.clear());
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      return switch (call.method) {
        'Clipboard.getData' when clipboard != null => {'text': clipboard},
        _ => null,
      };
    });
    messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'), (call) async {
      opens.add((call.arguments as Map)['url'] as String);
      return true;
    });
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: HomeScreen(cookieService: cookies),
      ),
    );
    await tester.pumpAndSettle();
    calls.removeWhere((call) => call.startsWith('folder'));
  }

  /// The user comes back from another window.
  Future<void> comeBack(WidgetTester tester) async {
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  }

  Future<void> fetch(
    WidgetTester tester, {
    String link = 'https://www.tiktok.com/@a/collection/b-1',
  }) async {
    await tester.enterText(find.byType(TextField), link);
    await tester.tap(find.text('Bağlantıları Getir'));
    await tester.pumpAndSettle();
  }

  /// The queue ends and leaves [saved] behind.
  Future<void> finish(
    WidgetTester tester, {
    int completed = 0,
    int errors = 0,
    int cancelled = 0,
  }) async {
    running = false;
    progress({
      'videoId': '',
      'status': 'queue_finished',
      'completed': completed,
      'errors': errors,
      'cancelled': cancelled,
    });
    await tester.pumpAndSettle();
  }

  testWidgets('shows how many videos were fetched', (tester) async {
    await pumpHome(tester);
    nextFetch = [_video('1'), _video('2')];

    await fetch(tester);

    expect(find.text('2 video alındı'), findsOneWidget);
  });

  testWidgets('says how to download many at once, only for TikTok',
      (tester) async {
    await pumpHome(tester);

    for (final (link, helps) in [
      ('https://vm.tiktok.com/ZM1/', true),
      ('https://youtu.be/a', false),
    ]) {
      nextFetch = [
        {..._video('1'), 'single': true},
      ];
      await fetch(tester, link: link);

      expect(find.textContaining('tek bir gönderiye ait'),
          helps ? findsOneWidget : findsNothing,
          reason: link);
    }
  });

  testWidgets('a new list does not inherit the counters of the last one',
      (tester) async {
    await pumpHome(tester);
    nextFetch = [_video('1'), _video('2')];
    await fetch(tester);
    await tester.tap(find.text('Başlat (2)'));
    await tester.pumpAndSettle();
    save([
      for (final id in ['1', '2']) {..._video(id), 'status': 'completed'},
    ]);
    await finish(tester);
    expect(find.text('2/2'), findsOneWidget);

    nextFetch = [_video('3')];
    await fetch(tester);

    expect(find.text('2/1'), findsNothing);
    expect(find.text('1 video alındı'), findsOneWidget);
  });

  testWidgets('explains why the queue stopped and offers to continue',
      (tester) async {
    await pumpHome(tester);
    nextFetch = [_video('1'), _video('2')];
    await fetch(tester);
    await tester.tap(find.text('Başlat (2)'));
    await tester.pumpAndSettle();
    save(
      [
        {..._video('1'), 'status': 'error', 'error': '[[rejected]] 403'},
        _video('2'),
      ],
      waiting: 1,
      stopReason: 'rejected',
    );
    await finish(tester);
    expect(find.textContaining('TikTok isteği reddetti'), findsOneWidget);

    save(nextFetch, waiting: 2);
    await tester.tap(find.text('Devam Et'));
    await tester.pumpAndSettle();

    expect(calls.skip(1), ['start 1,2', 'resumeDownloads']);
    expect(find.text('Devam Et'), findsNothing);
    expect(find.textContaining('TikTok isteği reddetti'), findsNothing);
  });

  testWidgets('goes on with the unfinished list when the app is opened again',
      (tester) async {
    save([
      {..._video('1'), 'status': 'completed'},
      _video('2'),
    ], waiting: 1);

    await pumpHome(tester);

    expect(find.text('video 1'), findsOneWidget);
    expect(find.text('Kaydedildi'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);

    await tester.tap(find.text('Devam Et'));
    await tester.pumpAndSettle();
    expect(calls, ['resumeDownloads']);
  });

  testWidgets('only the first look at the list may drop one that is over',
      (tester) async {
    await pumpHome(tester);
    nextFetch = [_video('1')];
    await fetch(tester);
    await tester.tap(find.text('Başlat (1)'));
    await tester.pumpAndSettle();
    await finish(tester, completed: 1);

    expect(opened.first, isTrue);
    expect(opened.skip(1), isNotEmpty);
    expect(opened.skip(1), everyElement(isFalse));
  });

  group('the list can be put away', () {
    testWidgets('without having to look for the button', (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final size in const [
        Size(1104, 741), Size(1366, 700), Size(900, 560), Size(424, 520), //
      ]) {
        tester.view.physicalSize = size;
        await pumpHome(tester);
        nextFetch = [
          {
            ..._video('1'),
            'single': 'true',
            'qualities': [
              for (final res in [1080, 720]) {'label': res, 'res': res, 'size': null},
            ],
          },
        ];
        clipboard = 'https://vm.tiktok.com/other/';
        await comeBack(tester);
        await fetch(tester);

        expect(find.text('Temizle').hitTestable(), findsOneWidget, reason: '$size');
        expect(find.text('Başlat (1)').hitTestable(), findsOneWidget, reason: '$size');
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('with a button that looks like one', (tester) async {
      save([
        {..._video('1'), 'status': 'completed'},
      ]);
      await pumpHome(tester);

      expect(find.widgetWithText(OutlinedButton, 'Temizle'), findsOneWidget);
    });

    testWidgets('when it is over', (tester) async {
      save([
        {..._video('1'), 'status': 'completed'},
        {..._video('2'), 'status': 'error', 'error': '[[network]] x'},
      ]);
      await pumpHome(tester);

      await tester.tap(find.text('Temizle'));
      await tester.pumpAndSettle();

      expect(calls, ['clearQueue']);
      expect(find.text('video 1'), findsNothing);
      expect(find.text('Temizle'), findsNothing);
      expect(find.text('Bir video bağlantısıyla başlayın'), findsOneWidget);
    });

    testWidgets('before it is started, with its link', (tester) async {
      await pumpHome(tester);
      nextFetch = [_video('1'), _video('2')];
      await fetch(tester);

      await tester.tap(find.text('Temizle'));
      await tester.pumpAndSettle();

      expect(find.text('Bir video bağlantısıyla başlayın'), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty);
    });

    testWidgets('but not while something is left to do', (tester) async {
      save([_video('1')], waiting: 1);
      await pumpHome(tester);
      expect(find.text('Temizle'), findsNothing, reason: 'paused');

      await tester.tap(find.text('Devam Et'));
      await tester.pumpAndSettle();
      expect(find.text('Temizle'), findsNothing, reason: 'running');
    });
  });

  testWidgets('shows downloads that went on while the app was closed',
      (tester) async {
    save([_video('1')], waiting: 1);
    running = true;

    await pumpHome(tester);
    progress({'videoId': '1', 'status': 'downloading', 'percent': 42});
    await tester.pumpAndSettle();

    expect(find.text('42%'), findsOneWidget);
    expect(find.text('Duraklat'), findsOneWidget);
  });

  testWidgets('pauses, and offers to continue or give up', (tester) async {
    save([_video('1')], waiting: 1);
    running = true;
    await pumpHome(tester);

    await tester.tap(find.text('Duraklat'));
    await tester.pumpAndSettle();

    expect(calls, ['pauseDownloads']);
    expect(find.text('Durduruluyor…'), findsOneWidget);
    await tester.tap(find.text('İptal'));
    expect(calls, ['pauseDownloads'], reason: 'it is stopping already');

    await finish(tester);

    expect(find.text('Devam Et'), findsOneWidget);
    await tester.tap(find.text('İptal'));
    await tester.pumpAndSettle();
    expect(calls, ['pauseDownloads', 'cancelDownloads']);
  });

  testWidgets('keeps the current list when fetching a new one fails',
      (tester) async {
    save([_video('1')], waiting: 1);
    await pumpHome(tester);
    fetchError = const BackendException('[[network]] timed out');

    await fetch(tester);

    expect(find.text('video 1'), findsOneWidget);
    expect(find.text('Devam Et'), findsOneWidget);
  });

  testWidgets('shows that a video is waiting for the connection',
      (tester) async {
    await pumpHome(tester);
    nextFetch = [_video('1')];
    await fetch(tester);
    await tester.tap(find.text('Başlat (1)'));
    await tester.pumpAndSettle();

    progress({'videoId': '1', 'status': 'waiting_network'});
    await tester.pumpAndSettle();

    expect(find.text('İnternet bekleniyor'), findsOneWidget);
  });

  testWidgets('a single video does not wait before it is started',
      (tester) async {
    save([_video('1')]);
    await pumpHome(tester);

    expect(find.text('Sıraya alındı'), findsNothing);

    await tester.tap(find.text('Başlat (1)'));
    await tester.pumpAndSettle();

    expect(find.text('Sıraya alındı'), findsOneWidget);
  });

  testWidgets('downloads only the videos that are ticked', (tester) async {
    await pumpHome(tester);
    nextFetch = [_video('1'), _video('2'), _video('3')];
    await fetch(tester);

    await tester.tap(find.text('video 2'));
    await tester.pumpAndSettle();
    expect(find.text('2/3 seçili'), findsOneWidget);
    save([
      _video('1'),
      {..._video('2'), 'selected': 0},
      _video('3'),
    ], waiting: 2);
    await tester.tap(find.text('Başlat (2)'));
    await tester.pumpAndSettle();

    expect(calls.last, 'start 1,3');
    expect(find.byType(Checkbox), findsNothing, reason: 'it is running');
    expect(find.text('Sıraya alındı'), findsNWidgets(2));
    expect(find.text('0/2'), findsOneWidget);
  });

  testWidgets('cannot start without a ticked video', (tester) async {
    await pumpHome(tester);
    nextFetch = [_video('1'), _video('2')];
    await fetch(tester);

    await tester.tap(find.text('Tümünü seç'));
    await tester.pumpAndSettle();
    expect(find.text('0/2 seçili'), findsOneWidget);
    await tester.tap(find.text('Başlat (0)'));
    await tester.pumpAndSettle();
    expect(calls, hasLength(1), reason: 'only fetched');

    await tester.tap(find.text('Tümünü seç'));
    await tester.pumpAndSettle();
    expect(find.text('Başlat (2)'), findsOneWidget);
  });

  testWidgets('retries all failed videos at once', (tester) async {
    final failed = {'status': 'error', 'error': '[[network]] x'};
    save([
      {..._video('1'), ...failed},
      {..._video('2'), 'status': 'completed'},
      {..._video('3'), ...failed},
    ]);
    await pumpHome(tester);

    await tester.tap(find.text('Başarısızları Dene (2)'));
    await tester.pumpAndSettle();

    expect(calls, ['retryFailedDownloads']);
    expect(find.text('İptal'), findsOneWidget);
  });

  group('a copied link', () {
    const text = 'Şuna bak! https://vm.tiktok.com/ZM1/ süper';

    testWidgets('is fetched with one click', (tester) async {
      await pumpHome(tester);
      expect(find.text('Getir'), findsNothing);
      nextFetch = [_video('1')];
      clipboard = text;

      await comeBack(tester);
      expect(find.text('vm.tiktok.com/ZM1/'), findsOneWidget);
      expect(calls, isEmpty, reason: 'not without being asked');
      await tester.tap(find.text('Getir'));
      await tester.pumpAndSettle();

      expect(calls, ['fetch https://vm.tiktok.com/ZM1/']);
      expect(find.text('video 1'), findsOneWidget);
      await comeBack(tester);
      expect(find.text('Getir'), findsNothing, reason: 'it was just fetched');
    });

    testWidgets('may have been there before the app', (tester) async {
      clipboard = text;

      await pumpHome(tester);

      expect(find.text('Getir'), findsOneWidget);
    });

    testWidgets('can be left alone', (tester) async {
      clipboard = text;
      await pumpHome(tester);

      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();
      await comeBack(tester);
      expect(find.text('Getir'), findsNothing);

      clipboard = 'https://youtu.be/a';
      await comeBack(tester);
      expect(find.text('Getir'), findsOneWidget);
    });

    testWidgets('has to be for this app', (tester) async {
      await pumpHome(tester);

      for (final other in ['Merhaba', 'https://haber.example/yazi', 'https://youtube.com/']) {
        clipboard = other;
        await comeBack(tester);
        expect(find.text('Getir'), findsNothing, reason: other);
      }
    });

    testWidgets('waits while something is downloaded', (tester) async {
      save([_video('1')], waiting: 1);
      running = true;
      clipboard = text;

      await pumpHome(tester);

      expect(find.text('Getir'), findsNothing);
      await finish(tester);
      expect(find.text('Getir'), findsOneWidget);
    });
  });

  group('the keyboard', () {
    Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    testWidgets('pastes, chooses and pauses', (tester) async {
      await pumpHome(tester);
      nextFetch = [_video('1'), _video('2')];
      clipboard = 'https://vm.tiktok.com/ZM1/';

      await press(tester, LogicalKeyboardKey.keyV);
      expect(calls.last, 'fetch https://vm.tiktok.com/ZM1/');

      await press(tester, LogicalKeyboardKey.keyA);
      expect(find.text('0/2 seçili'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.keyA);

      await tester.tap(find.text('Başlat (2)'));
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.keyP);
      expect(calls.last, 'pauseDownloads');
      save(nextFetch, waiting: 2);
      await finish(tester);
      await press(tester, LogicalKeyboardKey.keyP);
      expect(calls.last, 'resumeDownloads');
    });

    testWidgets('does what it always does in the field', (tester) async {
      await pumpHome(tester);
      clipboard = 'https://vm.tiktok.com/ZM1/';
      await tester.tap(find.byType(TextField));
      await tester.pump();

      await press(tester, LogicalKeyboardKey.keyV);

      expect(calls, isEmpty);
      expect(find.text('https://vm.tiktok.com/ZM1/'), findsOneWidget);
    });
  });

  group('the folder', () {
    testWidgets('of version 1 is taken over once', (tester) async {
      oldFolder = {'path': r'D:\Edits', 'videos': 36};

      await pumpHome(tester);

      expect(find.textContaining(r'D:\Edits'), findsOneWidget);
      expect(find.textContaining('36 video'), findsOneWidget);
      expect(appPreferences.value.folder, r'D:\Edits');

      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();
      expect(find.textContaining('36 video'), findsNothing);
    });

    Future<void> openMenu(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('folder')));
      await tester.pumpAndSettle();
    }

    testWidgets('can be changed on the main screen', (tester) async {
      final picker = FakePicker()..folder = r'D:\Edits\Dans';
      FilePicker.platform = picker;
      await pumpHome(tester);
      expect(find.text('saved'), findsOneWidget);

      await openMenu(tester);
      await tester.tap(find.text('Başka klasör seç…'));
      await tester.pumpAndSettle();

      expect(calls.last, r'folder D:\Edits\Dans');
      expect(find.text('Dans'), findsOneWidget);
      expect(picker.startedAt, r'C:\saved');
    });

    testWidgets('that was used before is two clicks away', (tester) async {
      appPreferences.value = const Preferences(
        folder: r'C:\saved',
        recentFolders: [r'C:\saved', r'D:\Edits\Dans', r'E:\Komik'],
      );
      await pumpHome(tester);

      await openMenu(tester);
      expect(find.text('Komik'), findsOneWidget);
      expect(find.text(r'D:\Edits'), findsOneWidget, reason: 'where it is');
      await tester.tap(find.text('Dans'));
      await tester.pumpAndSettle();

      expect(calls.last, r'folder D:\Edits\Dans');
      expect(find.text('Dans'), findsOneWidget);
      expect(find.text('Komik'), findsNothing, reason: 'the menu is closed');
      expect(appPreferences.value.recentFolders,
          [r'D:\Edits\Dans', r'C:\saved', r'E:\Komik']);
    });

    testWidgets('stays the same while something is downloaded', (tester) async {
      save([_video('1')], waiting: 1);
      running = true;
      appPreferences.value = const Preferences(
        folder: r'C:\saved',
        recentFolders: [r'C:\saved', r'E:\Komik'],
      );
      await pumpHome(tester);

      await openMenu(tester);
      await tester.tap(find.text('Komik'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(calls, isEmpty);
      expect(appPreferences.value.folder, r'C:\saved');
      expect(find.textContaining('İndirme sürerken'), findsOneWidget);
    });

    testWidgets('that does not work is explained', (tester) async {
      appPreferences.value = const Preferences(
        folder: r'C:\saved',
        recentFolders: [r'C:\saved', r'Z:\gone'],
      );
      await pumpHome(tester);

      await openMenu(tester);
      await tester.tap(find.text('gone'));
      await tester.pumpAndSettle();

      expect(find.textContaining('no such drive'), findsOneWidget);
      expect(appPreferences.value.folder, r'C:\saved');
    });

    testWidgets('is the usual one for everybody else', (tester) async {
      await pumpHome(tester);

      expect(appPreferences.value.folder, r'C:\saved');
      expect(find.textContaining('Eski program'), findsNothing);
    });
  });

  group('the quality', () {
    const known = [
      {'label': 2160, 'res': 2160, 'size': 734003200},
      {'label': 1080, 'res': 1072, 'size': 94371840},
      {'label': 720, 'res': 720, 'size': null},
    ];

    Future<void> choose(WidgetTester tester, String quality) async {
      await tester.tap(find.byKey(const Key('quality')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(quality).last);
      await tester.pumpAndSettle();
    }

    testWidgets('is the best unless something else is chosen', (tester) async {
      await pumpHome(tester);
      nextFetch = [
        {..._video('1'), 'qualities': known},
      ];
      await fetch(tester);
      expect(find.text('En yüksek kalite (4K)'), findsOneWidget);

      await tester.tap(find.text('Başlat (1)'));
      await tester.pumpAndSettle();

      expect(calls.last, 'start 1');
      expect(find.byKey(const Key('quality')), findsNothing,
          reason: 'too late now');
    });

    testWidgets('of a video can be chosen, with its size', (tester) async {
      await pumpHome(tester);
      nextFetch = [
        {..._video('1'), 'qualities': known},
      ];
      await fetch(tester);
      await tester.tap(find.byKey(const Key('quality')));
      await tester.pumpAndSettle();
      expect(find.text('700 MB'), findsOneWidget);
      expect(find.text('90 MB'), findsOneWidget);
      await tester.tap(find.text('1080p'));
      await tester.pumpAndSettle();
      expect(find.text('1080p'), findsOneWidget);

      await tester.tap(find.text('Başlat (1)'));
      await tester.pumpAndSettle();

      expect(calls.last, 'start 1 in 1072');
    });

    testWidgets('of a list is a limit', (tester) async {
      await pumpHome(tester);
      nextFetch = [
        {..._video('1'), 'url': 'https://youtu.be/1'},
        {..._video('2'), 'url': 'https://youtu.be/2', 'qualities': known},
      ];
      await fetch(tester);
      expect(find.text('En yüksek kalite'), findsOneWidget);

      await choose(tester, 'En fazla 720p');
      await tester.tap(find.text('Başlat (2)'));
      await tester.pumpAndSettle();

      expect(calls.last, 'start 1,2 in 720');
    });

    testWidgets('of a TikTok list has what TikTok has', (tester) async {
      await pumpHome(tester);
      nextFetch = [_video('1'), _video('2')];
      await fetch(tester);

      await tester.tap(find.byKey(const Key('quality')));
      await tester.pumpAndSettle();

      expect(find.textContaining('En fazla'), findsNWidgets(2));
      await tester.tap(find.text('En fazla 540p'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Başlat (2)'));
      await tester.pumpAndSettle();
      expect(calls.last, 'start 1,2 in 576', reason: 'TikTok calls that 540');
    });

    testWidgets('is the best again for the next list', (tester) async {
      await pumpHome(tester);
      nextFetch = [
        {..._video('1'), 'qualities': known},
      ];
      await fetch(tester);
      await choose(tester, '720p');

      nextFetch = [
        {..._video('2'), 'qualities': known},
      ];
      await fetch(tester);

      expect(find.text('En yüksek kalite (4K)'), findsOneWidget);
    });

    testWidgets('can be tried again with a single video', (tester) async {
      await pumpHome(tester);
      nextFetch = [
        {..._video('1'), 'qualities': known},
      ];
      await fetch(tester);
      await tester.tap(find.text('Başlat (1)'));
      await tester.pumpAndSettle();
      save([
        {..._video('1'), 'qualities': known, 'status': 'completed'},
      ]);
      await finish(tester, completed: 1);
      expect(find.textContaining('Başlat'), findsNothing);

      await choose(tester, '720p');
      await tester.tap(find.text('Başlat (1)'));
      await tester.pumpAndSettle();

      expect(calls.last, 'start 1 in 720');
    });

    testWidgets('is not asked for where there is only one', (tester) async {
      await pumpHome(tester);
      for (final qualities in [
        <Map<String, Object?>>[],
        [known.first],
      ]) {
        nextFetch = [
          {..._video('1'), 'qualities': qualities},
        ];
        await fetch(tester);

        expect(find.byKey(const Key('quality')), findsNothing);
        expect(find.text('Başlat (1)'), findsOneWidget);
      }
    });
  });

  group('Windows', () {
    testWidgets('shows how far it is', (tester) async {
      await pumpHome(tester);
      nextFetch = [_video('1'), _video('2')];
      await fetch(tester);
      desktop.clear();
      await tester.tap(find.text('Başlat (2)'));
      await tester.pumpAndSettle();
      progress({'videoId': '1', 'status': 'downloading', 'percent': 50});
      await tester.pumpAndSettle();
      List<Object?> work() => [
            for (final (method, args) in desktop)
              if (method == 'setWork') args['percent'],
          ];
      expect(work().last, 25);

      save([
        for (final id in ['1', '2']) {..._video(id), 'status': 'completed'},
      ]);
      await finish(tester, completed: 2);

      expect(work().last, -1);
      expect(
        desktop.where((call) => call.$1 == 'notify').single.$2,
        {'title': 'İndirme bitti', 'text': '2 video kaydedildi'},
      );
    });

    testWidgets('hears what went wrong', (tester) async {
      save([_video('1')], waiting: 1);
      running = true;
      await pumpHome(tester);
      save([
        {..._video('1'), 'status': 'error', 'error': '[[network]] x'},
        _video('2'),
      ], waiting: 1, stopReason: 'network');
      await finish(tester, errors: 1);

      final (_, notice) = desktop.lastWhere((call) => call.$1 == 'notify');
      expect(notice['title'], 'İndirme durdu');
      expect(notice['text'], contains('İnternet bağlantısı'));
    });
  });

  group('without a login', () {
    setUp(() => cookies.status = CookieStatus.missing);

    testWidgets('videos can be fetched and downloaded', (tester) async {
      await pumpHome(tester);
      nextFetch = [_video('1')];

      await fetch(tester);
      await tester.tap(find.text('Başlat (1)'));
      await tester.pumpAndSettle();

      expect(calls.last, 'start 1');
    });

    testWidgets('the empty list offers one', (tester) async {
      await pumpHome(tester);

      await tester.tap(find.text('TikTok\'a giriş yap'));
      await tester.pumpAndSettle();

      expect(find.text('Giriş yapıldı.'), findsOneWidget);
      expect(find.text('TikTok\'a giriş yap'), findsNothing);
    });

    testWidgets('private content offers one', (tester) async {
      await pumpHome(tester);
      fetchError = const BackendException('[[login_required]] x');
      await fetch(tester);

      await tester.tap(find.text('Giriş yap'));
      await tester.pumpAndSettle();

      expect(cookies.status, CookieStatus.valid);
    });
  });

  testWidgets('an old login does not keep anyone from downloading',
      (tester) async {
    cookies.status = CookieStatus.expired;
    await pumpHome(tester);
    nextFetch = [_video('1')];

    await fetch(tester);

    expect(find.text('Başlat (1)'), findsOneWidget);
  });

  testWidgets('says how many videos were found while it fetches',
      (tester) async {
    await pumpHome(tester);
    nextFetch = [_video('1')];
    fetching = Completer();
    await tester.enterText(find.byType(TextField), 'tiktok.com/@a');
    await tester.tap(find.text('Bağlantıları Getir'));
    await tester.pump();
    expect(find.text('Bağlanılıyor…'), findsOneWidget);

    tell('link_progress', 0);
    await tester.pump();
    expect(find.text('Bağlanılıyor…'), findsOneWidget);

    tell('link_progress', 120);
    await tester.pump();
    expect(find.text('120 video bulundu…'), findsOneWidget);

    fetching!.complete();
    await tester.pumpAndSettle();
  });

  group('the paste button', () {
    testWidgets('fetches the link of the clipboard', (tester) async {
      await pumpHome(tester);
      nextFetch = [_video('1')];
      clipboard = 'Bak: https://vm.tiktok.com/ZM1/ :)';

      await tester.tap(find.byTooltip('Yapıştır'));
      await tester.pumpAndSettle();

      expect(calls, ['fetch https://vm.tiktok.com/ZM1/']);
      expect(find.text('video 1'), findsOneWidget);
    });

    testWidgets('says so when there is none', (tester) async {
      await pumpHome(tester);
      clipboard = 'merhaba';

      await tester.tap(find.byTooltip('Yapıştır'));
      await tester.pumpAndSettle();

      expect(calls, isEmpty);
      expect(find.text('Panoda bağlantı yok.'), findsOneWidget);
    });
  });

  group('when everything is downloaded', () {
    Future<void> downloadAll(WidgetTester tester) async {
      await pumpHome(tester);
      nextFetch = [_video('1'), _video('2')];
      await fetch(tester);
      await tester.tap(find.text('Başlat (2)'));
      await tester.pumpAndSettle();
      save([
        for (final id in ['1', '2']) {..._video(id), 'status': 'completed'},
      ]);
      desktop.clear();
      await finish(tester, completed: 2);
    }

    testWidgets('that can be heard, and the files can be opened',
        (tester) async {
      await downloadAll(tester);
      expect(soundsOf(desktop), ['done']);
      final folder = Directory.systemTemp.createTempSync('saved');
      addTearDown(() => folder.deleteSync());
      appPreferences.value = Preferences(folder: folder.path);

      await tester.tap(find.text('İndirilenleri aç'));
      await tester.pumpAndSettle();

      expect(opens.last, contains(folder.uri.pathSegments[folder.uri.pathSegments.length - 2]));
    });

    testWidgets('a cover opens its video', (tester) async {
      await downloadAll(tester);

      await tester.tap(find.text('video 2'));
      await tester.pumpAndSettle();

      expect(opens.last, 'file:///C:/saved/video.mp4');
      expect(find.text('2/2 seçili'), findsOneWidget);
    });

    testWidgets('a deleted file is explained', (tester) async {
      await downloadAll(tester);
      savedFile = null;

      await tester.tap(find.text('video 2'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Dosya bulunamadı'), findsOneWidget);
    });

    testWidgets('others of the list can still be chosen', (tester) async {
      save([
        {..._video('1'), 'status': 'completed'},
        {..._video('2'), 'selected': 0},
      ]);
      await pumpHome(tester);
      expect(find.text('İndirilenleri aç'), findsOneWidget);
      expect(find.textContaining('Başlat'), findsNothing);

      await tester.tap(find.text('video 2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Başlat (2)'));
      await tester.pumpAndSettle();

      expect(calls, ['start 1,2']);
    });
  });

  testWidgets('a pause makes no sound, a failure does', (tester) async {
    save([_video('1')], waiting: 1);
    running = true;
    await pumpHome(tester);
    await tester.tap(find.text('Duraklat'));
    await tester.pumpAndSettle();
    await finish(tester);
    expect(soundsOf(desktop), isEmpty);

    await tester.tap(find.text('Devam Et'));
    await tester.pumpAndSettle();
    desktop.clear();
    save([
      {..._video('1'), 'status': 'error', 'error': '[[not_found]] x'},
    ]);
    await finish(tester, errors: 1);
    expect(soundsOf(desktop), ['problem']);
  });

  testWidgets('a failed video says why and can be tried again',
      (tester) async {
    save([
      {..._video('1'), 'status': 'error', 'error': '[[not_found]] 404'},
      {..._video('2'), 'status': 'completed'},
    ]);
    await pumpHome(tester);
    expect(find.textContaining('İçerik bulunamadı'), findsNothing);

    await tester.tap(find.text('video 1'));
    await tester.pumpAndSettle();
    expect(find.textContaining('İçerik bulunamadı'), findsOneWidget);
    await tester.tap(find.text('Yeniden Dene'));
    await tester.pumpAndSettle();

    expect(calls, ['retryDownload']);
    expect(find.textContaining('İçerik bulunamadı'), findsNothing);
  });

  group('fits', () {
    const sizes = {
      'the smallest window': Size(424, 520),
      'half a small screen': Size(683, 700),
      'a small screen': Size(1366, 700),
      'a big screen': Size(2560, 1400),
    };
    for (final MapEntry(key: name, value: size) in sizes.entries) {
      for (final textScale in [1.0, 2.0]) {
        testWidgets('$name with text at $textScale', (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = size;
          tester.platformDispatcher.textScaleFactorTestValue = textScale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearAllTestValues);
          cookies.status = CookieStatus.missing;

          await pumpHome(tester);
          expect(tester.takeException(), isNull, reason: 'empty');

          final failed = {'status': 'error', 'error': '[[network]] x'};
          nextFetch = [for (var i = 0; i < 40; i++) _video('$i')];
          await tester.tap(find.byTooltip('Yapıştır'));
          clipboard = 'https://vm.tiktok.com/ZM1/';
          await tester.tap(find.byTooltip('Yapıştır'));
          await tester.pumpAndSettle();
          expect(find.text('Başlat (40)'), findsOneWidget);

          await tester.tap(find.text('Başlat (40)'));
          await tester.pumpAndSettle();
          progress(
              {'videoId': '0', 'status': 'downloading', 'percent': 42});
          await tester.pumpAndSettle();
          save([
            for (var i = 0; i < 40; i++)
              {..._video('$i'), if (i < 9) ...failed else 'status': 'completed'},
          ]);
          await finish(tester, completed: 31, errors: 9);
          expect(find.text('31/40'), findsOneWidget);
          await tester.tap(find.text('Başarısızları Dene (9)'));
          await tester.pumpAndSettle();
          expect(calls.last, 'retryFailedDownloads');
        });
      }
    }
  });

  testWidgets('says there is no connection when the network fails',
      (tester) async {
    await pumpHome(tester);
    fetchError = const BackendException('[[network]] Unable to download webpage: timed out');

    await fetch(tester);

    expect(find.textContaining('İnternet'), findsOneWidget);
    expect(find.textContaining('[['), findsNothing);
  });
}
