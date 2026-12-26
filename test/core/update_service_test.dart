import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:tiktok_indirici/core/services/update_service.dart';

/// Stands in for GitHub.
class _GitHub {
  _GitHub(this._server) {
    _server.listen(_answer);
  }

  static Future<_GitHub> start() async =>
      _GitHub(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _server;
  final List<int> setup = List.generate(300000, (i) => i * 7 % 251);

  String version = '1.3.0';

  /// What the release says about its file; null for no file at all.
  String? digest;
  bool hasSetup = true;

  /// GitHub has had enough of this address.
  bool limited = false;

  /// After how many bytes each of the next downloads breaks off.
  final List<int> breaks = [];

  /// Downloads stop here without an end, until the client goes away.
  int? stallsAt;
  bool ignoresRange = false;

  int checks = 0;
  final List<String?> ranges = [];

  String get address => 'http://127.0.0.1:${_server.port}';

  Future<void> close() => _server.close(force: true);

  Future<void> _answer(HttpRequest request) async {
    final response = request.response;
    switch (request.uri.path) {
      case '/api/releases/latest':
        checks++;
        if (limited) {
          response.statusCode = HttpStatus.forbidden;
          break;
        }
        response.write(jsonEncode({
          'tag_name': 'v$version',
          'html_url': '$address/site/releases/tag/v$version',
          'assets': [
            {'name': 'notes.txt', 'browser_download_url': '$address/notes'},
            if (hasSetup)
              {
                'name': 'setup.exe',
                'browser_download_url': '$address/setup.exe',
                'size': setup.length,
                'digest': digest,
              },
          ],
        }));
      case '/site/releases/latest':
        response.statusCode = HttpStatus.found;
        response.headers.set('location', '$address/site/releases/tag/v$version');
      case final path when path.endsWith('.exe'):
        await _sendSetup(request);
        return;
      default:
        response.statusCode = HttpStatus.notFound;
    }
    await response.close();
  }

  Future<void> _sendSetup(HttpRequest request) async {
    final range = request.headers.value('range');
    ranges.add(range);
    final from = range == null || ignoresRange
        ? 0
        : int.parse(RegExp(r'bytes=(\d+)-').firstMatch(range)!.group(1)!);
    final response = request.response;
    if (from > 0) response.statusCode = HttpStatus.partialContent;
    response.contentLength = setup.length - from;
    final until = breaks.isEmpty ? stallsAt : from + breaks.removeAt(0);
    if (until == null) {
      response.add(setup.sublist(from));
      await response.close();
      return;
    }
    final socket = await response.detachSocket();
    // The client may be gone by then.
    unawaited(socket.done.catchError((_) {}));
    socket.add(setup.sublist(from, until));
    await socket.flush().catchError((_) {});
    if (stallsAt == null) socket.destroy();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Real requests, to the server above.
  HttpOverrides.global = null;

  late _GitHub github;
  late Directory cache;
  late List<String> installed;
  late List<String> stages;
  late DateTime now;
  Exception? installError;

  AppUpdates create({Duration stall = const Duration(seconds: 5)}) {
    final updates = AppUpdates(
      api: '${github.address}/api',
      site: '${github.address}/site',
      stall: stall,
      retryAfter: const [Duration.zero, Duration.zero],
      now: () => now,
      folder: cache,
      install: (setup) async {
        if (installError != null) throw installError!;
        installed.add(setup.path);
      },
    );
    updates.addListener(() {
      if (stages.isEmpty || stages.last != updates.stage.name) {
        stages.add(updates.stage.name);
      }
    });
    addTearDown(updates.dispose);
    return updates;
  }

  setUp(() async {
    github = await _GitHub.start();
    github.digest = 'sha256:${sha256.convert(github.setup)}';
    cache = await Directory.systemTemp.createTemp('update_test');
    installed = [];
    stages = [];
    installError = null;
    now = DateTime(2026, 12, 26);
    PackageInfo.setMockInitialValues(
      appName: 'app',
      packageName: 'app',
      version: '1.2.3',
      buildNumber: '6',
      buildSignature: '',
    );
  });

  tearDown(() async {
    await github.close();
    await cache.delete(recursive: true);
  });

  List<String> files() => [
        for (final file in cache.listSync(recursive: true).whereType<File>())
          file.uri.pathSegments.last,
      ];

  group('looking for a new version', () {
    test('finds one that is newer', () async {
      final updates = create();

      expect(await updates.check(), isTrue);

      expect(updates.stage, UpdateStage.available);
      expect(updates.release!.version, '1.3.0');
      expect(updates.release!.size, github.setup.length);
      expect(updates.release!.page.path, '/site/releases/tag/v1.3.0');
    });

    for (final (version, newer) in [
      ('1.2.3', false),
      ('1.2.2', false),
      ('1.2.4', true),
      ('1.10.0', true),
      ('0.9.9', false),
      ('2.0', true),
    ]) {
      test('$version is ${newer ? '' : 'not '}newer than 1.2.3', () async {
        github.version = version;
        final updates = create();

        expect(await updates.check(), newer);
        expect(updates.stage,
            newer ? UpdateStage.available : UpdateStage.none);
      });
    }

    test('goes on when GitHub has had too many questions from this network',
        () async {
      github.limited = true;
      final updates = create();

      expect(await updates.check(), isTrue);
      await updates.update();

      expect(updates.release!.version, '1.3.0');
      expect(installed, hasLength(1));
    });

    test('does not know without the internet', () async {
      final updates = create();
      await github.close();

      expect(await updates.check(), isNull);
      expect(updates.stage, UpdateStage.none);
    });

    test('a release without an app is none', () async {
      github.hasSetup = false;

      expect(await create().check(), isNull);
    });

    test('looks again when the app is opened again hours later', () async {
      final updates = create();
      await updates.check();

      now = now.add(const Duration(hours: 1));
      updates.onResumed();
      await pumpEventQueue(times: 200);
      expect(github.checks, 1);

      now = now.add(const Duration(hours: 6));
      updates.onResumed();
      await updates.check();
      expect(github.checks, 2);
    });
  });

  group('one tap', () {
    test('downloads and installs it', () async {
      final updates = create();
      await updates.check();

      await updates.update();

      expect(installed.single, endsWith('setup-1.3.0.exe'));
      expect(await File(installed.single).readAsBytes(), github.setup);
      expect(stages, ['available', 'downloading', 'installing']);
    });

    test('tells how far it is', () async {
      final updates = create();
      await updates.check();
      final seen = <double>[];
      updates.addListener(() => seen.add(updates.progress));

      await updates.update();

      expect(seen, contains(1));
      expect(seen, orderedEquals([...seen]..sort()));
    });

    test('a connection that breaks off is taken up where it was', () async {
      github.breaks.addAll([100000, 50000, 1000, 1000]);
      final updates = create();
      await updates.check();

      await updates.update();

      expect(github.ranges, [
        null,
        'bytes=100000-',
        'bytes=150000-',
        'bytes=151000-',
        'bytes=152000-',
      ]);
      expect(await File(installed.single).readAsBytes(), github.setup);
    });

    test('a server that starts over is no problem', () async {
      github
        ..breaks.add(100000)
        ..ignoresRange = true;
      final updates = create();
      await updates.check();

      await updates.update();

      expect(await File(installed.single).readAsBytes(), github.setup);
    });

    test('gives up on a dead connection and goes on with the next tap',
        () async {
      github.breaks.addAll([100000, 0, 0, 0]);
      final updates = create();
      await updates.check();

      await updates.update();
      expect(updates.stage, UpdateStage.failed);
      expect(updates.problem, UpdateProblem.download);
      expect(installed, isEmpty);

      await updates.update();
      expect(github.ranges.last, 'bytes=100000-');
      expect(await File(installed.single).readAsBytes(), github.setup);
    });

    test('a connection that falls silent counts as broken', () async {
      github.stallsAt = 1000;
      final updates = create(stall: const Duration(milliseconds: 100));
      await updates.check();

      await updates.update();

      expect(updates.problem, UpdateProblem.download);
    });

    test('never installs a file that is not the published one', () async {
      github.digest = 'sha256:${sha256.convert([1, 2, 3])}';
      final updates = create();
      await updates.check();

      await updates.update();

      expect(updates.problem, UpdateProblem.download);
      expect(installed, isEmpty);
      expect(files(), isEmpty);
      // Not again and again: that costs the user's data.
      expect(github.ranges, hasLength(2));
    });

    test('a file that is there already is not downloaded again', () async {
      final updates = create();
      await updates.check();
      await updates.update();

      await updates.update();

      expect(github.ranges, hasLength(1));
      expect(installed, hasLength(2));
    });

    test('leftovers of other versions are removed', () async {
      final old = File('${cache.path}/update/setup-1.2.9.exe');
      await old.create(recursive: true);
      final updates = create();
      await updates.check();

      await updates.update();

      expect(files(), ['setup-1.3.0.exe']);
    });

    test('the setup program does not stay once it has done its work', () async {
      final updates = create();
      await updates.check();
      await updates.update();
      expect(files(), ['setup-1.3.0.exe']);

      // The new version looks whether there is a newer one still.
      github.version = '1.2.3';
      await create().check();
      for (var i = 0; i < 100 && files().isNotEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }

      expect(files(), isEmpty);
    });

    test('can be stopped, and goes on later', () async {
      github.stallsAt = 100000;
      final updates = create();
      await updates.check();
      final run = updates.update();
      while (updates.progress == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }

      updates.cancel();
      await run;
      expect(updates.stage, UpdateStage.available);
      expect(installed, isEmpty);

      github.stallsAt = null;
      await updates.update();
      expect(github.ranges, hasLength(2));
      expect(await File(installed.single).readAsBytes(), github.setup);
    });

    test('says so when nothing can install it', () async {
      installError = const ProcessException('setup.exe', []);
      final updates = create();
      await updates.check();

      await updates.update();

      expect(updates.problem, UpdateProblem.install);
    });
  });
}
