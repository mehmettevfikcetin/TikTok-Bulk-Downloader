import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/download_progress_event.dart';
import '../models/saved_queue.dart';
import '../models/tiktok_video.dart';
import 'python_service.dart';
import 'shared_link.dart';

/// How a run of the queue ended.
enum QueueEnd { done, failed, paused, cancelled }

/// Shows the download queue. The queue itself is kept on disk by the native
/// side, which goes on without the app; this reads it with [reload] and then
/// follows the progress events.
class DownloadQueueService extends ChangeNotifier {
  DownloadQueueService(this._python) {
    _subscription = _python.downloadProgressStream.listen(_onEvent);
  }

  final PythonService _python;
  StreamSubscription<DownloadProgressEvent>? _subscription;

  List<TikTokVideo> _videos = const [];

  /// The videos that the queue was started with, and those that are ticked for
  /// the next start.
  Set<String> _queued = const {};
  final Set<String> _selected = {};

  final Map<String, DownloadProgressEvent> _eventsById = {};
  final Map<DownloadStatus, int> _counts = {};
  final StreamController<QueueEnd> _ends = StreamController.broadcast();

  // Events since the saved queue was last asked for: newer than the answer.
  final Map<String, DownloadProgressEvent> _news = {};

  bool _isLoaded = false;
  bool _isActive = false;
  bool _isStopping = false;
  int _waiting = 0;
  String? _stopReason;
  String? _crash;
  bool _disposed = false;

  List<TikTokVideo> get videos => _videos;

  /// False until the queue of the last time was read.
  bool get isLoaded => _isLoaded;
  bool get isActive => _isActive;

  /// Paused or cancelled, but the current video has not let go yet.
  bool get isStopping => _isStopping;

  /// Whether there is an unfinished queue to go on with.
  bool get canResume => !_isActive && _waiting > 0;

  /// Whether the user can choose among the videos now.
  bool get canSelect => !_isActive && !canResume && _videos.length > 1;

  /// Whether the list can be put away: nothing in it is left to do.
  bool get canClear => !_isActive && !canResume && _videos.isNotEmpty;
  int get selectedCount => _selected.length;
  bool isSelected(String videoId) => _selected.contains(videoId);

  /// Whether the video belongs to the queue, or will when it is started.
  bool isIncluded(String videoId) =>
      (canSelect ? _selected : _queued).contains(videoId);

  /// How many videos the queue has, finished or not.
  int get total => _queued.length;
  int get completedCount => _counts[DownloadStatus.completed] ?? 0;
  int get skippedCount => _counts[DownloadStatus.skipped] ?? 0;
  int get errorCount => _counts[DownloadStatus.error] ?? 0;

  /// How much of the queue is behind it, from 0 to 1, with the part of the
  /// video that is coming in.
  double get progress {
    if (_queued.isEmpty) return 0;
    var percent = 0;
    for (final event in _eventsById.values) {
      if (!_queued.contains(event.videoId)) continue;
      percent += switch (event.status) {
        DownloadStatus.completed ||
        DownloadStatus.skipped ||
        DownloadStatus.error =>
          100,
        DownloadStatus.downloading => event.percent,
        _ => 0,
      };
    }
    return percent / 100 / _queued.length;
  }

  /// Whether a video is ticked that no queue has dealt with yet, or not in this
  /// quality.
  bool get hasNewSelection =>
      _videos.length == 1 && _quality != _startedQuality ||
      _selected.any(
        (id) => !const {
          DownloadStatus.completed,
          DownloadStatus.skipped,
          DownloadStatus.error,
        }.contains(_eventsById[id]?.status),
      );

  /// What the user wants for the next start, and had for the last one: the most
  /// lines of the picture, or null for the best there is.
  int? _quality;
  int? _startedQuality;

  /// What sites offer that do not say so in their lists. TikTok's smallest one
  /// has a few lines more than its name says.
  static const _usual = [
    VideoQuality(label: 2160, res: 2160),
    VideoQuality(label: 1440, res: 1440),
    VideoQuality(label: 1080, res: 1080),
    VideoQuality(label: 720, res: 720),
    VideoQuality(label: 480, res: 480),
    VideoQuality(label: 360, res: 360),
  ];
  static const _usualForTikTok = [
    VideoQuality(label: 720, res: 720),
    VideoQuality(label: 540, res: 576),
  ];

  int? get quality => _quality;

  /// The best quality of all videos, if it is known.
  VideoQuality? get bestQuality => _allQualities?.firstOrNull;

  /// What can be chosen instead of the best one, beginning with the next best.
  List<VideoQuality> get qualities =>
      _allQualities?.skip(1).toList() ??
      (_videos.every((video) => isTikTokLink(video.url))
          ? _usualForTikTok
          : _usual);

  /// Null unless it is known for every video.
  List<VideoQuality>? get _allQualities {
    final byLabel = <int, VideoQuality>{};
    for (final video in _videos) {
      final qualities = video.qualities;
      if (qualities == null) return null;
      for (final quality in qualities) {
        final other = byLabel[quality.label];
        if (other == null || quality.res > other.res) {
          byLabel[quality.label] = quality;
        }
      }
    }
    return byLabel.values.toList()..sort((a, b) => b.label - a.label);
  }

  /// Whether the user can choose a quality for something that they can start. A
  /// single video can be downloaded once more in another one.
  bool get canChooseQuality =>
      !_isActive &&
      !canResume &&
      qualities.isNotEmpty &&
      (_videos.length == 1 || hasNewSelection);

  void chooseQuality(VideoQuality? quality) {
    _quality = quality?.res;
    notifyListeners();
  }

  /// Tells each time that the queue has come to an end while the app is open.
  Stream<QueueEnd> get ends => _ends.stream;

  /// Why the queue stopped by itself, for `describeError`; null if it did not.
  String? get stopError =>
      _crash ?? (_stopReason == null ? null : '[[$_stopReason]]');

  DownloadProgressEvent? eventFor(String videoId) => _eventsById[videoId];

  /// Reads the queue from disk.
  Future<void> reload() async {
    _news.clear();
    SavedQueue saved;
    try {
      saved = await _python.loadQueue(opening: !_isLoaded);
    } catch (e) {
      debugPrint('could not read the saved queue: $e');
      saved = SavedQueue(
        videos: _videos,
        selected: _queued,
        results: Map.of(_eventsById),
      );
    }
    if (_disposed) return;
    _queued = saved.selected;
    if (!_isLoaded) _selected.addAll(_queued);
    _isLoaded = true;
    _isActive = saved.running;
    if (!saved.running) _isStopping = false;
    _waiting = saved.waiting;
    _stopReason = saved.stopReason;
    _videos = saved.videos;
    _setEvents({...saved.results, ..._news});
    notifyListeners();
  }

  /// Shows a list that was just fetched, and so is on disk already.
  void show(List<TikTokVideo> videos) {
    _videos = videos;
    _queued = {for (final video in videos) video.id};
    _selected
      ..clear()
      ..addAll(_queued);
    _waiting = 0;
    _stopReason = null;
    _crash = null;
    _quality = _startedQuality = null;
    _setEvents(const {});
    notifyListeners();
  }

  /// Puts the list away. The saved files stay.
  Future<void> clear() async {
    await _python.clearQueue();
    show(const []);
  }

  void toggle(String videoId) {
    if (!_selected.remove(videoId)) _selected.add(videoId);
    notifyListeners();
  }

  void selectAll(bool selected) {
    _selected.clear();
    if (selected) _selected.addAll([for (final video in _videos) video.id]);
    notifyListeners();
  }

  /// Downloads the videos that are ticked.
  Future<void> start() {
    _startedQuality = _quality;
    return _run(() => _python.startDownloads(
          [
            for (final video in _videos)
              if (isSelected(video.id)) video.id,
          ],
          quality: _quality,
        ));
  }

  /// Goes on with a queue that was paused, interrupted or stopped by itself.
  Future<void> resume() => _run(_python.resumeDownloads);

  /// Downloads all videos again that the last queue failed to download.
  Future<void> retryFailed() => _run(_python.retryFailedDownloads);

  /// Downloads one video again; the others stay as they are.
  Future<void> retry(TikTokVideo video) =>
      _run(() => _python.retryDownload(video.id));

  Future<void> _run(Future<void> Function() start) async {
    if (_isActive) return;
    _isActive = true;
    _crash = null;
    notifyListeners();
    try {
      await start();
    } finally {
      await reload();
    }
  }

  Future<void> pause() => _stop(_python.pauseDownloads);

  /// Gives up what is still waiting.
  Future<void> cancel() => _stop(_python.cancelDownloads);

  Future<void> _stop(Future<void> Function() stop) async {
    if (_isStopping) return;
    await stop();
    if (_isActive) {
      _isStopping = true;
      notifyListeners();
    } else {
      await reload();
    }
  }

  void _onEvent(DownloadProgressEvent event) {
    if (event.status == DownloadStatus.queueFinished) {
      unawaited(_onFinished(event));
      return;
    }
    if (event.videoId.isEmpty) {
      // It belongs to no video: the queue itself failed.
      _crash = event.error;
      return;
    }
    if (_isLoaded && !_isActive) {
      // Started from outside: by its notification, or by Android after it had
      // killed the app.
      _isActive = true;
      unawaited(reload());
    }
    _news[event.videoId] = event;
    _count(_eventsById[event.videoId], -1);
    _eventsById[event.videoId] = event;
    _count(event, 1);
    notifyListeners();
  }

  Future<void> _onFinished(DownloadProgressEvent event) async {
    await reload();
    // Not if the next one is running already.
    if (_disposed || _isActive) return;
    final saved = (event.completedCount ?? 0) + (event.skippedCount ?? 0);
    _ends.add(switch (0) {
      _ when stopError != null => QueueEnd.failed,
      _ when _waiting > 0 => QueueEnd.paused,
      _ when (event.cancelledCount ?? 0) > 0 => QueueEnd.cancelled,
      _ when saved == 0 && (event.errorCount ?? 0) > 0 => QueueEnd.failed,
      _ => QueueEnd.done,
    });
  }

  void _setEvents(Map<String, DownloadProgressEvent> events) {
    _eventsById
      ..clear()
      ..addAll(events);
    _counts.clear();
    for (final event in events.values) {
      _count(event, 1);
    }
  }

  void _count(DownloadProgressEvent? event, int by) {
    if (event == null || !_queued.contains(event.videoId)) return;
    _counts.update(event.status, (n) => n + by, ifAbsent: () => by);
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    _ends.close();
    super.dispose();
  }
}
