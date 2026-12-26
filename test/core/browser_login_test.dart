import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tiktok_indirici/core/services/browser_login.dart';

import '../fakes.dart';

/// Stands in for Edge: its window, and the port it can be asked at.
class _Browser {
  Future<void> open(int port) async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    server!.listen((request) async {
      if (request.uri.path == '/json/version') {
        request.response.write(jsonEncode(
            {'webSocketDebuggerUrl': 'ws://127.0.0.1:$port/devtools/browser/x'}));
        await request.response.close();
        return;
      }
      final socket = await WebSocketTransformer.upgrade(request);
      _sockets.add(socket);
      _listening.add(socket.listen((message) {
        // This question was on its way when the window closed.
        if (_closed) return;
        final question = jsonDecode(message as String) as Map<String, dynamic>;
        asked.add(question['method'] as String);
        if (question['method'] == 'Storage.getCookies') {
          socket.add(jsonEncode({
            'id': question['id'],
            'result': {'cookies': cookies},
          }));
        } else {
          close();
        }
      }));
    });
  }

  HttpServer? server;
  final List<WebSocket> _sockets = [];
  final List<StreamSubscription<Object?>> _listening = [];
  final FakeProcess process = FakeProcess((_, _) => null);
  final List<String> asked = [];
  List<Map<String, Object>> cookies = [];
  bool _closed = false;

  /// Ends without saying goodbye on the connection at once.
  Future<void> closeSlowly() async {
    for (final listening in _listening) {
      listening.pause();
    }
    process.end(0);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    for (final listening in _listening) {
      listening.resume();
    }
  }

  Future<void> close() async {
    _closed = true;
    process.end(0);
    for (final socket in _sockets) {
      await socket.close();
    }
  }
}

Map<String, Object> _cookie(String name, String value, {String? domain}) => {
      'name': name,
      'value': value,
      'domain': domain ?? '.tiktok.com',
      'path': '/',
      'expires': name == 'sessionid' ? 1999999999.5 : -1,
      'secure': true,
    };

void main() {
  late Directory profile;
  late _Browser browser;
  late List<String> args;

  setUp(() async {
    final folder = await Directory.systemTemp.createTemp('login');
    profile = Directory('${folder.path}\\window');
    browser = _Browser();
    addTearDown(() async {
      await browser.server?.close(force: true);
      await folder.delete(recursive: true);
    });
  });

  BrowserLogin create() => BrowserLogin(
        profile: profile,
        browsers: ['msedge.exe'],
        every: const Duration(milliseconds: 10),
        start: (program, given) async {
          args = given;
          // It takes a moment to come up.
          final port = given
              .firstWhere((arg) => arg.startsWith('--remote-debugging-port='))
              .split('=')
              .last;
          Timer(const Duration(milliseconds: 50),
              () => browser.open(int.parse(port)));
          return browser.process;
        },
      );

  test('hands over the cookies once the user is logged in', () async {
    browser.cookies = [
      _cookie('ttwid', 'before'),
      _cookie('sessionid', ''),
      _cookie('sessionid', 'of another site', domain: '.example.org'),
      _cookie('sessionid', 'of a fraud', domain: '.nottiktok.com'),
    ];
    final login = create().run();
    while (browser.asked.length < 3) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    browser.cookies = [
      _cookie('sessionid', 'abc'),
      _cookie('ttwid', '1%7Ca=b', domain: 'www.tiktok.com'),
      _cookie('sessionid', 'other', domain: '.example.org'),
    ];

    expect(await login, '''
# Netscape HTTP Cookie File
.tiktok.com\tTRUE\t/\tTRUE\t1999999999\tsessionid\tabc
www.tiktok.com\tFALSE\t/\tTRUE\t0\tttwid\t1%7Ca=b
''');
    expect(args.first, '--app=https://www.tiktok.com/login');
    expect(args, isNot(contains('--remote-debugging-port=0')),
        reason: 'would tell TikTok that a robot logs in');
    expect(browser.asked.last, 'Browser.close');
    expect(await profile.exists(), isFalse, reason: 'it holds the login too');
  });

  test('closing the window is no login', () async {
    final login = create().run();
    while (browser.asked.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    await browser.close();

    expect(await login, isNull);
    expect(await profile.exists(), isFalse);
  });

  test('a window that is closing is not asked any more', () async {
    final login = create().run();
    while (browser.asked.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    await browser.closeSlowly();

    expect(await login, isNull);
  });

  test('closing it at once is none either', () async {
    final login = create().run();
    browser.process.end(0);

    expect(await login, isNull);
  });

  test('the window goes with the app', () async {
    final login = create().run();
    while (browser.asked.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    await BrowserLogin.end();

    expect(browser.process.killed, isTrue);
    expect(await login, isNull);
    expect(await profile.exists(), isFalse);
  });

  test('without a browser it says so', () async {
    await expectLater(
      BrowserLogin(profile: profile, browsers: []).run(),
      throwsA(isA<FileSystemException>()),
    );
  });
}
