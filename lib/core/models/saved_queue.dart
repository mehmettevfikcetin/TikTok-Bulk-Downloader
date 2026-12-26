import 'dart:convert';

import 'download_progress_event.dart';
import 'tiktok_video.dart';

/// The download list as the native side keeps it on disk; see queue_store.py.
class SavedQueue {
  const SavedQueue({
    this.videos = const [],
    this.selected = const {},
    this.results = const {},
    this.waiting = 0,
    this.stopReason,
    this.running = false,
  });

  final List<TikTokVideo> videos;

  /// The ids of the videos that were chosen when it was started; all, before.
  final Set<String> selected;

  /// How the last attempt at each video ended, by video id.
  final Map<String, DownloadProgressEvent> results;

  /// How many videos are still to be downloaded.
  final int waiting;

  /// The error code that made the queue stop by itself, or null.
  final String? stopReason;

  /// Whether it is being downloaded at the moment.
  final bool running;

  factory SavedQueue.fromJson(String json, {required bool running}) {
    final map = jsonDecode(json) as Map<String, dynamic>;
    final videos = (map['videos'] as List).cast<Map<String, dynamic>>();
    return SavedQueue(
      videos: [for (final video in videos) TikTokVideo.fromMap(video)],
      selected: {
        for (final video in videos)
          if (video['selected'] != 0) video['id'] as String,
      },
      results: {
        for (final video in videos)
          if (video['status'] != null)
            video['id'] as String: DownloadProgressEvent.fromMap({
              'videoId': video['id'],
              'title': video['title'],
              'status': video['status'],
              'error': video['error'],
            }),
      },
      waiting: map['waiting'] as int,
      stopReason: map['stopReason'] as String?,
      running: running,
    );
  }
}
