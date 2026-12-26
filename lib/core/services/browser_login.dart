import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'settings_store.dart';

/// Lets the user log in to TikTok in a window of a browser of this PC, and hands
/// over the cookies of the new session.
///
/// Every Windows has Edge. It runs with an empty profile that only exists as long
/// as the window: the user's own browser, with its history and logins, is not
/// touched, and nothing is left behind. The password goes to TikTok only; the
/// app never sees it.
class BrowserLogin {
  BrowserLogin({
    Directory? profile,
    List<String>? browsers,
    Future<Process> Function(String program, List<String> args)? start,
    Duration every = const Duration(seconds: 1),
  })  : _profile = profile ?? Directory('${appData.path}\\login-window'),
        _browsers = browsers ?? _installedBrowsers(),
        _start = start ?? Process.start,
        _every = every;

  static const _loginPage = 'https://www.tiktok.com/login';

  final Directory _profile;
  final List<String> _browsers;
  final Future<Process> Function(String, List<String>) _start;

  /// How often it looks whether the user is done.
  final Duration _every;

  static List<String> _installedBrowsers() {
    final folders = [
      for (final name in ['ProgramFiles(x86)', 'ProgramFiles', 'LOCALAPPDATA'])
        ?Platform.environment[name],
    ];
    return [
      for (final program in [
        r'Microsoft\Edge\Application\msedge.exe',
        r'Google\Chrome\Application\chrome.exe',
        r'BraveSoftware\Brave-Browser\Application\brave.exe',
      ])
        for (final folder in folders)
          if (File('$folder\\$program').existsSync()) '$folder\\$program',
    ];
  }

  /// The window that is open, and what comes of it.
  static Process? _window;
  static Future<void>? _running;

  /// Closes the window, if there is one, and everything that belongs to it.
  static Future<void> end() async {
    _window?.kill();
    await _running;
  }

  /// The cookies as the content of a cookies.txt file, or null when the user
  /// closed the window without logging in. Throws when no window can be opened.
  Future<String?> run() {
    final login = _run();
    _running = login.then<void>((_) {}, onError: (_) {});
    return login;
  }

  Future<String?> _run() async {
    if (_browsers.isEmpty) {
      throw const FileSystemException('There is no Edge or Chrome');
    }
    await _forget();
    await _profile.create(recursive: true);
    final port = await _freePort();
    final browser = await _start(_browsers.first, [
      '--app=$_loginPage',
      '--user-data-dir=${_profile.path}',
      // Where it can be asked for the cookies, from this PC only. Left to choose
      // a port itself, it would tell every site that a robot is using it.
      '--remote-debugging-port=$port',
      '--no-first-run',
      '--no-default-browser-check',
      '--disable-sync',
      '--disable-extensions',
      '--window-size=520,820',
    ]);
    _window = browser;
    var closed = false;
    unawaited(browser.exitCode.then((_) => closed = true));
    // Nobody reads it, and a full pipe would stop the browser.
    unawaited(browser.stdout.drain<void>());
    unawaited(browser.stderr.drain<void>());
    try {
      final talk = await _connect(port, () => closed);
      if (talk == null) return null;
      unawaited(browser.exitCode.then((_) => talk.close()));
      return await _waitForSession(talk, () => closed);
    } finally {
      if (!closed) {
        browser.kill();
        await browser.exitCode.timeout(
          const Duration(seconds: 5),
          onTimeout: () => 0,
        );
      }
      _window = null;
      await _forget();
    }
  }

  static Future<int> _freePort() async {
    final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = socket.port;
    await socket.close();
    return port;
  }

  Future<WebSocket?> _connect(int port, bool Function() closed) async {
    while (!closed()) {
      try {
        final answer =
            await http.get(Uri.parse('http://127.0.0.1:$port/json/version'));
        final browser = jsonDecode(answer.body) as Map<String, dynamic>;
        return await WebSocket.connect(
          browser['webSocketDebuggerUrl'] as String,
        );
      } on Exception {
        // It is still starting.
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    return null;
  }

  Future<String?> _waitForSession(
    WebSocket talk,
    bool Function() closed,
  ) async {
    var question = 0;
    void ask(String method) {
      // The connection takes longer to end than the window.
      if (closed()) return;
      talk.add(jsonEncode({'id': ++question, 'method': method}));
    }

    final timer = Timer.periodic(_every, (_) => ask('Storage.getCookies'));
    try {
      await for (final message in talk) {
        if (jsonDecode(message as String)
            case {'result': {'cookies': final List<Object?> all}}) {
          final cookies = [
            for (final cookie in all.cast<Map<String, dynamic>>())
              if ('.${cookie['domain']}'.endsWith('.tiktok.com')) cookie,
          ];
          // TikTok only sets it when somebody is logged in.
          if (cookies.any(
              (c) => c['name'] == 'sessionid' && '${c['value']}'.isNotEmpty)) {
            ask('Browser.close');
            return _netscape(cookies);
          }
        }
      }
    } on WebSocketException catch (e) {
      debugPrint('the login window is gone: $e');
    } finally {
      timer.cancel();
    }
    return null;
  }

  static String _netscape(List<Map<String, dynamic>> cookies) {
    final file = StringBuffer('# Netscape HTTP Cookie File\n');
    for (final cookie in cookies) {
      final domain = cookie['domain'] as String;
      final expires = cookie['expires'];
      file.writeAll([
        domain,
        domain.startsWith('.') ? 'TRUE' : 'FALSE',
        cookie['path'],
        cookie['secure'] == true ? 'TRUE' : 'FALSE',
        // 0 for one that lasts as long as the browser is open.
        expires is num && expires > 0 ? expires.floor() : 0,
        cookie['name'],
        cookie['value'],
      ], '\t');
      file.write('\n');
    }
    return file.toString();
  }

  /// Deletes the profile. The browser may hold on to it for a moment.
  Future<void> _forget() async {
    for (var tries = 0; tries < 20 && await _profile.exists(); tries++) {
      try {
        await _profile.delete(recursive: true);
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }
  }
}
