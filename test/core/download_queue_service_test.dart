import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tiktok_indirici/core/models/download_progress_event.dart';
import 'package:tiktok_indirici/core/models/saved_queue.dart';
import 'package:tiktok_indirici/core/models/tiktok_video.dart';
import 'package:tiktok_indirici/core/services/download_queue_service.dart';
import 'package:tiktok_indirici/core/services/python_service.dart';

/// Plays the native side: it keeps the list, the test decides what happens.
class _FakePython extends PythonService {
  final events = StreamController<DownloadProgressEvent>.broadcast(sync: true);
  final calls = <String>[];

  /// Whether each look at the saved list was the first one of the app.
  final openings = <bool>[];
  bool failOnStart = false;
  bool failOnClear = false;

  var saved = const SavedQueue();

  /// When set, the saved queue is not handed out before this completes.
  Completer<void>? loading;

  @override
  Stream<DownloadProgressEvent> get downloadProgressStream => events.stream;

  @override
  Future<SavedQueue> loadQueue({bool opening = false}) async {
    openings.add(opening);
    final answer = saved;
    await loading?.future;
    return answer;
  }

  Future<void> _start(String call) async {
    if (failOnStart) throw StateError('service refused');
    calls.add(call);
    save(running: true);
  }

  @override
  Future<void> startDownloads(List<String> ids, {int? quality}) =>
      _start('start ${ids.join(',')}');
  @override
  Future<void> retryFailedDownloads() => _start('retry failed');
  @override
  Future<void> resumeDownloads() => _start('resume');
  @override
  Future<void> retryDownload(String videoId) => _start('retry $videoId');
  @override
  Future<void> pauseDownloads() async => calls.add('pause');
  @override
  Future<void> cancelDownloads() async {
    calls.add('cancel');
    if (!saved.running) save(waiting: 0);
  }

  @override
  Future<void> clearQueue() async {
    if (failOnClear) throw StateError('no space left');
    calls.add('clear');
    saved = const SavedQueue();
  }

  void save({
    List<String>? ids,
    Set<String>? selected,
    Map<String, String>? results,
    int? waiting,
    bool running = false,
    String? stopReason,
  }) {
    saved = SavedQueue(
      videos: ids == null ? saved.videos : [for (final id in ids) _video(id)],
      selected: selected ?? ids?.toSet() ?? saved.selected,
      results: results == null
          ? saved.results
          : {
              for (final MapEntry(:key, :value) in results.entries)
                key: _event(key, value),
            },
      waiting: waiting ?? saved.waiting,
      running: running,
      stopReason: stopReason,
    );
  }

  void report(String id, String status, {int percent = 0, String? error}) =>
      events.add(_event(id, status, percent: percent, error: error));

  /// The queue ends and leaves the given state on disk.
  Future<void> finish({
    Map<String, String>? results,
    int waiting = 0,
    String? stopReason,
  }) async {
    save(results: results, waiting: waiting, stopReason: stopReason);
    int count(String status) =>
        results?.values.where((s) => s == status).length ?? 0;
    events.add(DownloadProgressEvent.fromMap({
      'videoId': '',
      'status': 'queue_finished',
      'completed': count('completed'),
      'skipped': count('skipped'),
      'errors': count('error'),
      'cancelled': count('cancelled'),
    }));
    await pumpEventQueue();
  }
}

DownloadProgressEvent _event(
  String id,
  String status, {
  int percent = 0,
  String? error,
}) =>
    DownloadProgressEvent.fromMap({
      'videoId': id,
      'status': status,
      'percent': percent,
      'error': error,
    });

TikTokVideo _video(String id) =>
    TikTokVideo(id: id, title: id, url: id, thumbnail: '', duration: 1);

void main() {
  late _FakePython python;
  late DownloadQueueService queue;

  setUp(() {
    python = _FakePython();
    queue = DownloadQueueService(python);
  });

  tearDown(() => queue.dispose());

  group('when the app is opened', () {
    test('the list of the last time is back with its results', () async {
      python.save(
        ids: ['1', '2', '3'],
        results: {'1': 'completed', '2': 'error'},
        waiting: 1,
      );
      expect(queue.isLoaded, isFalse);

      await queue.reload();

      expect(queue.isLoaded, isTrue);
      expect([for (final video in queue.videos) video.id], ['1', '2', '3']);
      expect(queue.completedCount, 1);
      expect(queue.errorCount, 1);
      expect(queue.isActive, isFalse);
      expect(queue.canResume, isTrue);
    });

    test('a finished list has nothing to continue', () async {
      python.save(ids: ['1'], results: {'1': 'completed'});

      await queue.reload();

      expect(queue.canResume, isFalse);
    });

    test('downloads that kept running are followed', () async {
      python.save(ids: ['1', '2'], waiting: 2, running: true);

      await queue.reload();
      python.report('1', 'downloading', percent: 40);

      expect(queue.isActive, isTrue);
      expect(queue.canResume, isFalse);
      expect(queue.eventFor('1')?.percent, 40);
    });

    test('news that comes in while the list is read is newer than the list',
        () async {
      python.save(ids: ['1', '2'], waiting: 2, running: true);
      python.loading = Completer();

      final reloaded = queue.reload();
      python.report('1', 'completed');
      python.loading!.complete();
      await reloaded;

      expect(queue.eventFor('1')?.status, DownloadStatus.completed);
      expect(queue.completedCount, 1);
    });

    test('a queue that was continued from its notification is followed',
        () async {
      python.save(ids: ['1', '2'], waiting: 2);
      await queue.reload();
      expect(queue.isActive, isFalse);

      python.save(waiting: 2, running: true);
      python.report('1', 'downloading', percent: 5);
      await pumpEventQueue();

      expect(queue.isActive, isTrue);
      expect(queue.eventFor('1')?.percent, 5);
    });

    test('a report that comes after the end does not bring the queue back',
        () async {
      python.save(ids: ['1', '2'], waiting: 2);
      await queue.reload();

      python.report('1', 'downloading');
      await pumpEventQueue();

      expect(queue.isActive, isFalse);
      expect(queue.canResume, isTrue);
    });

    test('a list that cannot be read does not keep the app waiting', () async {
      python.loading = Completer();

      final reloaded = queue.reload();
      python.loading!.completeError(StateError('no python'));
      await reloaded;

      expect(queue.isLoaded, isTrue);
      expect(queue.isActive, isFalse);
    });
  });

  group('while downloading', () {
    setUp(() async {
      python.save(ids: ['1', '2', '3'], waiting: 3);
      await queue.reload();
      await queue.start();
    });

    test('counts what became of each video', () {
      python.report('1', 'downloading');
      python.report('1', 'completed');
      python.report('2', 'skipped');
      python.report('3', 'error');

      expect(python.calls, ['start 1,2,3']);
      expect(
        [queue.completedCount, queue.skippedCount, queue.errorCount],
        [1, 1, 1],
      );
      expect(queue.isActive, isTrue);
    });

    test('a pause takes effect when the native side has stopped', () async {
      python.report('1', 'downloading', percent: 30);

      await queue.pause();

      expect(python.calls, ['start 1,2,3', 'pause']);
      expect(queue.isActive, isTrue);
      expect(queue.isStopping, isTrue);

      await python.finish(waiting: 3);

      expect(queue.isActive, isFalse);
      expect(queue.isStopping, isFalse);
      expect(queue.canResume, isTrue);
      expect(queue.eventFor('1'), isNull, reason: 'it is waiting again');
    });

    test('cancelling stops the native side', () async {
      await queue.cancel();

      expect(python.calls, ['start 1,2,3', 'cancel']);
      expect(queue.isStopping, isTrue);

      await python.finish(results: {'1': 'cancelled'});

      expect(queue.canResume, isFalse);
      expect(queue.eventFor('1')?.status, DownloadStatus.cancelled);
    });

    test('says why the queue stopped by itself', () async {
      await python.finish(waiting: 2, stopReason: 'rejected');

      expect(queue.stopError, '[[rejected]]');
      expect(queue.canResume, isTrue);
    });

    test('says why the queue crashed', () async {
      python.report('', 'error', error: '[[unknown]] KeyError: x');
      await python.finish(waiting: 3);

      expect(queue.stopError, '[[unknown]] KeyError: x');
    });
  });

  group('how far it is', () {
    setUp(() async {
      python.save(ids: ['1', '2', '3', '4'], waiting: 4);
      await queue.reload();
    });

    test('nothing at first', () => expect(queue.progress, 0));

    test('counts finished videos and the part of the current one', () async {
      await queue.start();
      python.report('1', 'completed');
      python.report('2', 'error');
      python.report('3', 'downloading', percent: 50);

      expect(queue.progress, 0.625);
    });

    test('a video that was not chosen does not count', () async {
      python.save(selected: {'1', '2', '3'});
      await queue.start();
      for (final id in ['1', '2', '3']) {
        python.report(id, 'completed');
      }

      expect(queue.progress, 1);
    });
  });

  group('how it ended', () {
    late List<QueueEnd> ends;

    setUp(() async {
      python.save(ids: ['1', '2'], waiting: 2);
      await queue.reload();
      await queue.start();
      ends = [];
      queue.ends.listen(ends.add);
    });

    test('done, also if one video failed', () async {
      await python.finish(results: {'1': 'completed', '2': 'error'});
      expect(ends, [QueueEnd.done]);
    });

    test('failed when nothing was saved', () async {
      await python.finish(results: {'1': 'error', '2': 'error'});
      expect(ends, [QueueEnd.failed]);
    });

    test('failed when it stopped by itself', () async {
      await python.finish(
        results: {'1': 'completed'},
        waiting: 1,
        stopReason: 'rejected',
      );
      expect(ends, [QueueEnd.failed]);
    });

    test('paused', () async {
      await python.finish(results: {'1': 'completed'}, waiting: 1);
      expect(ends, [QueueEnd.paused]);
    });

    test('cancelled', () async {
      await python.finish(results: {'1': 'completed', '2': 'cancelled'});
      expect(ends, [QueueEnd.cancelled]);
    });
  });

  group('choosing videos', () {
    setUp(() async {
      await queue.reload();
      queue.show([_video('1'), _video('2'), _video('3')]);
    });

    test('a new list is chosen as a whole', () {
      expect(queue.selectedCount, 3);
      expect(queue.isSelected('2'), isTrue);
      expect(queue.canSelect, isTrue);
    });

    test('only the chosen videos are downloaded and counted', () async {
      queue.toggle('2');
      python.save(ids: ['1', '2', '3'], selected: {'1', '3'}, waiting: 2);

      await queue.start();
      python.report('1', 'completed');

      expect(python.calls, ['start 1,3']);
      expect((queue.total, queue.completedCount), (2, 1));
      expect(queue.canSelect, isFalse, reason: 'it is running');
      expect(queue.isIncluded('2'), isFalse);
      expect(queue.isIncluded('3'), isTrue);
    });

    test('all can be chosen or dropped at once', () {
      queue.selectAll(false);
      expect(queue.selectedCount, 0);

      queue.toggle('3');
      expect(queue.selectedCount, 1);

      queue.selectAll(true);
      expect(queue.selectedCount, 3);
    });

    test('the choice cannot change while a queue is unfinished', () async {
      python.save(ids: ['1', '2'], waiting: 1);

      await queue.reload();

      expect(queue.canSelect, isFalse);
    });

    test('there is nothing to choose from in a single video', () {
      queue.show([_video('1')]);

      expect(queue.canSelect, isFalse);
      expect(queue.selectedCount, 1);
    });

    test('knows whether something new is chosen', () async {
      queue.toggle('2');
      await queue.start();
      await python.finish(results: {'1': 'completed', '3': 'error'});
      expect(queue.hasNewSelection, isFalse);

      queue.toggle('2');
      expect(queue.hasNewSelection, isTrue);
    });

    test('results from an earlier choice are not counted', () async {
      python.save(
        ids: ['1', '2', '3'],
        selected: {'2'},
        results: {'1': 'completed', '2': 'error'},
      );

      await queue.reload();

      expect((queue.total, queue.completedCount, queue.errorCount), (1, 0, 1));
      expect(queue.eventFor('1')?.status, DownloadStatus.completed);
    });

    test('a new choice survives a retry of the last queue', () async {
      python.save(ids: ['1', '2', '3'], results: {'1': 'error'});
      await queue.reload();
      queue.toggle('3');

      await queue.retryFailed();
      expect(queue.total, 3, reason: 'the queue has not changed');
      await python.finish(results: {'1': 'completed'});

      expect(python.calls, ['retry failed']);
      expect(queue.isSelected('3'), isFalse);
      expect(queue.selectedCount, 2);
    });
  });

  test('the choice is back when the app is opened again', () async {
    python.save(ids: ['1', '2'], selected: {'2'}, results: {'2': 'completed'});

    await queue.reload();

    expect(queue.isSelected('1'), isFalse);
    expect(queue.selectedCount, 1);
  });

  group('a queue that stopped by itself', () {
    setUp(() async {
      python.save(
        ids: ['1', '2', '3'],
        results: {'1': 'completed', '2': 'error'},
        waiting: 1,
        stopReason: 'rejected',
      );
      await queue.reload();
    });

    test('continues', () async {
      python.save(results: {'1': 'completed'}, waiting: 2);

      await queue.resume();

      expect(python.calls, ['resume']);
      expect(queue.isActive, isTrue);
      expect(queue.stopError, isNull);
      expect(queue.completedCount, 1);
      expect(queue.errorCount, 0, reason: 'the failed one waits again');
    });

    test('can still continue when continuing did not start', () async {
      python.failOnStart = true;

      await expectLater(queue.resume(), throwsStateError);

      expect(queue.isActive, isFalse);
      expect(queue.canResume, isTrue);
      expect(queue.stopError, '[[rejected]]');
    });

    test('can be given up', () async {
      await queue.cancel();

      expect(python.calls, ['cancel']);
      expect(queue.canResume, isFalse);
      expect(queue.isStopping, isFalse);
    });

    test('can still continue after one video was retried', () async {
      await queue.retry(queue.videos[1]);
      python.report('2', 'downloading');
      expect(queue.errorCount, 0);
      python.report('2', 'completed');
      await python.finish(
        results: {'1': 'completed', '2': 'completed'},
        waiting: 1,
        stopReason: 'rejected',
      );

      expect(python.calls, ['retry 2']);
      expect(queue.completedCount, 2);
      expect(queue.errorCount, 0);
      expect(queue.canResume, isTrue);
    });

    test('a retry that cannot start leaves the video marked as failed',
        () async {
      python.failOnStart = true;

      await expectLater(queue.retry(queue.videos[1]), throwsStateError);

      expect(queue.errorCount, 1);
      expect(queue.eventFor('2')?.status, DownloadStatus.error);
    });

    test('is forgotten when a new list is shown', () async {
      queue.show([_video('9')]);

      expect([for (final video in queue.videos) video.id], ['9']);
      expect(queue.stopError, isNull);
      expect(queue.canResume, isFalse);
      expect(queue.completedCount, 0);
      expect(queue.eventFor('1'), isNull);
    });
  });

  test('only the first look at the list may drop one that is over', () async {
    await queue.reload();
    await queue.reload();

    expect(python.openings, [true, false]);
  });

  group('the list can be put away', () {
    test('when it is over, and nothing of it is left', () async {
      python.save(
        ids: ['1', '2'],
        results: {'1': 'completed', '2': 'error'},
      );
      await queue.reload();
      expect(queue.canClear, isTrue);

      await queue.clear();

      expect(python.calls, ['clear']);
      expect(queue.videos, isEmpty);
      expect(queue.completedCount + queue.errorCount, 0);
      expect(queue.canClear, isFalse);
    });

    test('but not while something is left to do', () async {
      python.save(ids: ['1', '2'], waiting: 1);
      await queue.reload();
      expect(queue.canClear, isFalse, reason: 'paused');

      python.save(waiting: 1, running: true);
      await queue.reload();
      expect(queue.canClear, isFalse, reason: 'running');
    });

    test('and stays when the phone cannot do it', () async {
      python.save(ids: ['1'], results: {'1': 'completed'});
      await queue.reload();
      python.failOnClear = true;

      await expectLater(queue.clear(), throwsStateError);

      expect(queue.videos, hasLength(1));
    });
  });
}
