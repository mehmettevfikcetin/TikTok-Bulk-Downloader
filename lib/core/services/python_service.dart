import 'dart:convert';
import 'dart:io';

import '../models/download_progress_event.dart';
import '../models/saved_queue.dart';
import '../models/tiktok_video.dart';
import 'backend.dart';
import 'settings_store.dart';

/// What the app asks of its backend.
class PythonService {
  PythonService([Backend? backend]) : _backend = backend ?? shared;

  /// The one of the app. There can only be one, since it keeps the list.
  static Backend shared =
      Backend(logFile: File('${appData.path}\\log.txt'));

  final Backend _backend;

  /// How many videos of a list were found so far, beginning with 0; or -1 while
  /// a newer yt-dlp is being looked for, after which it begins again.
  Stream<int> get linkProgressStream =>
      _backend.events('link_progress').cast<int>();

  Stream<DownloadProgressEvent> get downloadProgressStream => _backend
      .events('download_progress')
      .map((event) => DownloadProgressEvent.fromMap(event! as Map));

  Future<String> getYtdlpVersion() => _backend.ask('getYtdlpVersion');

  /// Downloads the latest yt-dlp and takes it into use, unless downloads are
  /// [running]: then it is used from the next start on. Returns its version, or
  /// null when there is nothing newer.
  Future<String?> updateEngine() async {
    final version = await _backend.ask<String?>('updateEngine');
    if (version != null && !(await loadQueue()).running) {
      await _backend.restart();
    }
    return version;
  }

  /// Fetches a list. It is kept on disk as the new queue.
  Future<List<TikTokVideo>> fetchLinks(String url) async {
    final json = await _backend.ask<String>('fetchLinks', {'url': url});
    return [
      for (final video in jsonDecode(json) as List)
        TikTokVideo.fromMap(video as Map<String, dynamic>),
    ];
  }

  /// The queue as it is on disk. When the app is [opening], one that is over and
  /// was shown before is dropped.
  Future<SavedQueue> loadQueue({bool opening = false}) async {
    final answer = await _backend
        .ask<Map<String, dynamic>>('loadQueue', {'opening': opening});
    return SavedQueue.fromJson(
      answer['queue'] as String,
      running: answer['running'] as bool,
    );
  }

  /// Downloads the videos of the list that have these [ids]. The pictures have at
  /// most [quality] lines, or as many as there are.
  Future<void> startDownloads(List<String> ids, {int? quality}) =>
      _backend.ask('startDownloads', {'ids': ids, 'quality': quality});

  Future<void> resumeDownloads() => _backend.ask('resumeDownloads');

  Future<void> retryFailedDownloads() => _backend.ask('retryFailedDownloads');

  Future<void> retryDownload(String videoId) =>
      _backend.ask('retryDownload', {'id': videoId});

  Future<void> pauseDownloads() => _backend.ask('pauseDownloads');

  Future<void> cancelDownloads() => _backend.ask('cancelDownloads');

  /// Drops the list. The saved files stay.
  Future<void> clearQueue() => _backend.ask('clearQueue');

  /// Where the videos are saved from now on. Fails while downloads are running
  /// and, with [check], when nothing can be saved there. Saved videos are also
  /// looked for in the [others].
  Future<void> setFolder(
    String path, {
    List<String> others = const [],
    bool check = false,
  }) =>
      _backend.ask('setFolder', {
        'path': path,
        'others': others,
        if (check) 'check': true,
      });

  /// The file of a video, or null when it is not in the folder any more.
  Future<String?> findSaved(String videoId) =>
      _backend.ask('findSaved', {'id': videoId});

  /// The folder that version 1 of the program saved to, if it was ever used
  /// here and is still there, and how many videos are in it.
  Future<({String path, int videos})?> oldFolder() async {
    final answer = await _backend.ask<Map<String, dynamic>?>('oldFolder');
    return answer == null
        ? null
        : (path: answer['path'] as String, videos: answer['videos'] as int);
  }

  Future<bool> hasLogin() => _backend.ask('hasLogin');

  /// Keeps the cookies of a login, given as the content of a cookies.txt file.
  Future<void> saveLogin(String cookies) =>
      _backend.ask('saveLogin', {'cookies': cookies});

  /// The same from a file that a browser has exported.
  Future<void> importLogin(String path) =>
      _backend.ask('importLogin', {'path': path});

  Future<void> clearLogin() => _backend.ask('clearLogin');
}
