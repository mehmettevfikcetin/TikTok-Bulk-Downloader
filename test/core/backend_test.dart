import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tiktok_indirici/core/services/backend.dart';
import 'package:tiktok_indirici/core/services/python_service.dart';

import '../fakes.dart';

void main() {
  late List<FakeProcess> processes;
  late Object? Function(String, Map<String, Object?>) answer;

  Backend create() => Backend(start: () async {
        processes.add(FakeProcess((method, args) => answer(method, args)));
        return processes.last;
      });

  setUp(() => processes = []);

  test('answers come to those who asked', () async {
    answer = (method, args) => '$method ${args['a']}';
    final backend = create();

    final answers = await Future.wait([
      backend.ask<String>('one', {'a': 1}),
      backend.ask<String>('two', {'a': 'ğ'}),
    ]);

    expect(answers, ['one 1', 'two ğ']);
    expect(processes, hasLength(1));
  });

  test('an error keeps its message', () async {
    answer = (_, _) => throw const BackendException('[[drm]] protected');

    await expectLater(
      create().ask<void>('fetch'),
      throwsA(isA<BackendException>()
          .having((e) => e.message, 'message', '[[drm]] protected')),
    );
  });

  test('events are told apart by their name', () async {
    answer = (_, _) => null;
    final backend = create();
    final python = PythonService(backend);
    final counts = python.linkProgressStream.first;
    final events = python.downloadProgressStream.first;
    await backend.ask<void>('anything');

    processes.single
      ..say({
        'event': 'download_progress',
        'data': {'videoId': '7', 'percent': 40, 'status': 'downloading'},
      })
      ..say({'event': 'link_progress', 'data': 10});

    expect(await counts, 10);
    expect((await events).percent, 40);
  });

  test('a breakdown is told and does not last', () async {
    answer = (method, _) => method == 'hang' ? 'silence' : 'fine';
    final backend = create();
    final end = backend.events('download_progress').first;
    final hanging = backend.ask<String>('hang');
    await pumpEventQueue();

    processes.single.end(3);

    await expectLater(hanging, throwsA(isA<BackendException>()));
    expect((await end)! as Map, containsPair('status', 'queue_finished'));
    expect(await backend.ask<String>('again'), 'fine');
    expect(processes, hasLength(2));
  });

  test('once closed it stays closed', () async {
    answer = (_, _) => 'fine';
    final backend = create();
    await backend.ask<String>('x');

    await backend.close();

    expect(await processes.single.exitCode, 0);
    await expectLater(
        backend.ask<void>('x'), throwsA(isA<BackendException>()));
    expect(processes, hasLength(1));
  });

  test('closing does not wait for ever', () async {
    answer = (_, _) => 'fine';
    final backend = create();
    await backend.ask<String>('x');
    processes.single.hangs = true;

    await backend.close(patience: const Duration(milliseconds: 50));

    expect(processes.single.killed, isTrue);
  });

  test('a program that is missing is an error like any other', () async {
    final backend = Backend(
      start: () => throw const ProcessException('python.exe', [], 'not found'),
    );

    await expectLater(
        backend.ask<void>('x'), throwsA(isA<BackendException>()));
  });

  test('a newer engine is used at once', () async {
    var running = false;
    answer = (method, _) => switch (method) {
          'updateEngine' => '2027.01.01',
          'loadQueue' => {
              'running': running,
              'queue': '{"videos": [], "waiting": 0, "stopReason": null}',
            },
          _ => 'version of process ${processes.length}',
        };
    final python = PythonService(create());

    expect(await python.updateEngine(), '2027.01.01');
    expect(await python.getYtdlpVersion(), 'version of process 2');

    // But never at the cost of a download.
    running = true;
    await python.updateEngine();
    expect(await python.getYtdlpVersion(), 'version of process 2');
  });
}
