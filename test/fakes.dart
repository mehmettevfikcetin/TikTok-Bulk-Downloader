import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiktok_indirici/core/services/backend.dart';
import 'package:tiktok_indirici/core/services/python_service.dart';
import 'package:tiktok_indirici/core/services/settings_store.dart';

/// Stands in for the process of python/main.py.
class FakeProcess implements Process {
  FakeProcess(this.answer) {
    _input.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(_hear, onDone: () {
      if (!hangs) end(0);
    });
  }

  /// What a question comes to: a result, or an exception.
  final FutureOr<Object?> Function(String method, Map<String, Object?> args)
      answer;

  /// It does not end when it should.
  bool hangs = false;
  bool killed = false;

  final StreamController<List<int>> _input = StreamController();
  final StreamController<List<int>> _output = StreamController();
  final Completer<int> _exit = Completer();

  Future<void> _hear(String line) async {
    final question = jsonDecode(line) as Map<String, dynamic>;
    try {
      final result = await answer(
        question['method'] as String,
        question['args'] as Map<String, dynamic>,
      );
      if (result == 'silence') return;
      say({'id': question['id'], 'result': result});
    } on Exception catch (e) {
      say({'id': question['id'], 'error': {'message': '$e'}});
    }
  }

  void say(Object message) =>
      _output.add(utf8.encode('${jsonEncode(message)}\n'));

  void end(int code) {
    if (!_exit.isCompleted) _exit.complete(code);
  }

  @override
  late final IOSink stdin = IOSink(_input.sink);
  @override
  Stream<List<int>> get stdout => _output.stream;
  @override
  Stream<List<int>> get stderr => const Stream.empty();
  @override
  Future<int> get exitCode => _exit.future;
  @override
  int get pid => 1;
  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    end(1);
    return killed = true;
  }
}

/// Lets [answer] take the place of the backend, and gives the app settings that
/// do not outlast the test. Returns the process, once the app has started it.
FakeProcess Function() fakeBackend(
  FutureOr<Object?> Function(String method, Map<String, Object?> args) answer,
) {
  FakeProcess? process;
  PythonService.shared =
      Backend(start: () async => process = FakeProcess(answer));
  settings = MemorySettings();
  return () => process!;
}

class MemorySettings implements SettingsStore {
  final Map<String, String> values = {};

  @override
  String? read(String key) => values[key];
  @override
  void write(String key, String value) => values[key] = value;
  @override
  void delete(String key) => values.remove(key);
}

/// The user chooses [folder], or nothing.
class FakePicker extends FilePicker {
  String? folder;

  /// Where the window for choosing began.
  String? startedAt;

  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    bool lockParentWindow = false,
    String? initialDirectory,
  }) async {
    startedAt = initialDirectory;
    return folder;
  }
}

/// What the app tells Windows: the method, and its arguments.
List<(String, Map<Object?, Object?>)> listenToDesktop() {
  final calls = <(String, Map<Object?, Object?>)>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('tiktok_indirici/desktop'),
          (call) async {
    calls.add((call.method, call.arguments as Map));
    return null;
  });
  return calls;
}

/// The names of the sounds among [calls].
List<String> soundsOf(List<(String, Map<Object?, Object?>)> calls) => [
      for (final (method, args) in calls)
        if (method == 'playSound')
          RegExp(r'cue_(\w+)\.wav$').firstMatch('${args['path']}')!.group(1)!,
    ];
