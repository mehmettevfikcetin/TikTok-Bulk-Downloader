import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'settings_store.dart';

/// An answer of the backend that says what went wrong; see `describeError`.
class BackendException implements Exception {
  const BackendException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The process that fetches and downloads. See python/main.py for what is said.
///
/// It is started when it is first asked for something, and again if it should
/// break down.
class Backend {
  Backend({Future<Process> Function()? start, this.logFile})
      : _start = start ?? _startBundled;

  final Future<Process> Function() _start;

  /// Where goes what it prints.
  final File? logFile;

  final StreamController<(String, Object?)> _events =
      StreamController.broadcast();
  final Map<int, Completer<Object?>> _questions = {};

  Future<Process>? _process;
  int _lastQuestion = 0;
  bool _closed = false;

  static Future<Process> _startBundled() async {
    final folder = '${File(Platform.resolvedExecutable).parent.path}\\backend';
    await appData.create(recursive: true);
    return Process.start(
      '$folder\\python.exe',
      [
        '$folder\\app\\main.py',
        '--data',
        appData.path,
        '--ffmpeg',
        '$folder\\ffmpeg.exe',
      ],
      workingDirectory: appData.path,
    );
  }

  /// What it tells by itself under the name [event].
  Stream<Object?> events(String event) =>
      _events.stream.where((e) => e.$1 == event).map((e) => e.$2);

  Future<T> ask<T>(String method, [Map<String, Object?> args = const {}]) async {
    if (_closed) throw const BackendException('The app is being closed');
    final Process process;
    try {
      process = await (_process ??= _open());
    } on Exception catch (e) {
      _process = null;
      throw BackendException('The download process does not start: $e');
    }
    final number = ++_lastQuestion;
    final answer = _questions[number] = Completer();
    process.stdin.writeln(
      jsonEncode({'id': number, 'method': method, 'args': args}),
    );
    return await answer.future as T;
  }

  Future<Process> _open() async {
    final process = await _start();
    process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(_hear);
    unawaited(_log(process.stderr));
    // Writing to a process that is gone fails here. `_onExit` tells everyone.
    process.stdin.done.ignore();
    unawaited(process.exitCode.then((code) => _onExit(process, code)));
    return process;
  }

  void _hear(String line) {
    final message = jsonDecode(line) as Map<String, dynamic>;
    if (message['event'] case final String event) {
      _events.add((event, message['data']));
      return;
    }
    final question = _questions.remove(message['id']);
    if (message['error'] case {'message': final String error}) {
      question?.completeError(BackendException(error));
    } else {
      question?.complete(message['result']);
    }
  }

  void _onExit(Process process, int code) {
    debugPrint('the download process has ended: $code');
    _process = null;
    final open = [..._questions.values];
    _questions.clear();
    for (final question in open) {
      question.completeError(const BackendException('The download process broke down'));
    }
    // Whatever was being downloaded is not any more.
    _events.add((
      'download_progress',
      {'videoId': '', 'status': 'queue_finished'},
    ));
  }

  /// Ends it for good. The app must not end before this has: on Windows, Flutter
  /// breaks down when a process that it has started ends while it does so itself.
  Future<void> close({Duration patience = const Duration(seconds: 3)}) async {
    _closed = true;
    final process = await _process;
    if (process == null) return;
    process.stdin.close().ignore();
    await process.exitCode.timeout(patience, onTimeout: () {
      process.kill();
      return process.exitCode;
    });
  }

  /// Ends it. It starts anew with the next question, and so with the newest
  /// yt-dlp.
  Future<void> restart() async {
    final process = await _process;
    if (process == null) return;
    await process.stdin.close();
    await process.exitCode;
  }

  Future<void> _log(Stream<List<int>> lines) async {
    final file = logFile;
    if (file == null) return lines.drain();
    try {
      final isLong = await file.exists() && await file.length() > 1024 * 1024;
      final log = file.openWrite(mode: isLong ? FileMode.write : FileMode.append);
      await log.addStream(lines);
      await log.close();
    } on FileSystemException catch (e) {
      debugPrint('the log cannot be written: $e');
      await lines.drain<void>().catchError((_) {});
    }
  }
}
