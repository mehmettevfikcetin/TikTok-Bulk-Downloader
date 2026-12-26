/// A size that a video can be had in; see link_fetcher.py.
class VideoQuality {
  const VideoQuality({required this.label, required this.res, this.size});

  /// How people call it, such as 1080.
  final int label;

  /// How the backend calls it: 1072 for the same, if the picture has no more.
  final int res;

  /// Of the file, in bytes, if that is known.
  final int? size;
}

class TikTokVideo {
  const TikTokVideo({
    required this.id,
    required this.title,
    required this.url,
    required this.thumbnail,
    required this.duration,
    this.isSingleVideo = false,
    this.qualities,
  });

  final String id;
  final String title;
  final String url;
  final String thumbnail;
  final int duration;
  final bool isSingleVideo;

  /// The best first; empty for photos and music. Null if the site has not told,
  /// as in most lists.
  final List<VideoQuality>? qualities;

  factory TikTokVideo.fromMap(Map<dynamic, dynamic> map) {
    final rawDuration = map['duration'];
    final duration = rawDuration is num ? rawDuration.toInt() : 0;
    return TikTokVideo(
      id: (map['id'] ?? '').toString(),
      title: (map['title'] ?? 'Untitled').toString(),
      url: (map['url'] ?? '').toString(),
      thumbnail: (map['thumbnail'] ?? '').toString(),
      duration: duration,
      isSingleVideo: (map['single'] ?? '').toString() == 'true',
      qualities: switch (map['qualities']) {
        final List<Object?> all => [
            for (final quality in all.cast<Map<String, dynamic>>())
              VideoQuality(
                label: quality['label'] as int,
                res: quality['res'] as int,
                size: quality['size'] as int?,
              ),
          ],
        _ => null,
      },
    );
  }

  String get durationLabel {
    if (duration <= 0) return '--:--';
    final m = duration ~/ 60;
    final s = duration % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}
