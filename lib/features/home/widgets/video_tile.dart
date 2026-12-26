import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/models/download_progress_event.dart';
import '../../../core/models/tiktok_video.dart';
import '../../../core/services/status_labels.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion.dart';
import '../../common/pressable.dart';

/// Width to height of a cover, as in a TikTok profile.
const double kCoverRatio = 3 / 4;

/// The cover of a video. It is grey while the video waits, and its colour rises
/// from the bottom as the file comes in.
class VideoTile extends StatelessWidget {
  const VideoTile({
    super.key,
    required this.video,
    required this.event,
    this.included = true,
    this.begun = false,
    this.onToggle,
    this.onTap,
    this.cover,
  });

  final TikTokVideo video;
  final DownloadProgressEvent? event;

  /// Whether it is among the videos to download.
  final bool included;

  /// Whether the download has begun, though perhaps not with this video.
  final bool begun;

  /// Adds it to those or takes it out; null when that is not possible now.
  final VoidCallback? onToggle;

  /// Null for a tap that does the same as [onToggle].
  final VoidCallback? onTap;

  /// Draws the cover, in colour or in grey, instead of loading it.
  final Widget Function(BuildContext context, {required bool grey})? cover;

  /// How much of the cover has its colour.
  double get _filled {
    final event = this.event;
    if (event == null) return included && !begun ? 1 : 0;
    return switch (event.status) {
      DownloadStatus.completed || DownloadStatus.skipped => 1,
      DownloadStatus.downloading ||
      DownloadStatus.waitingNetwork ||
      DownloadStatus.paused =>
        event.percent.clamp(0, 100) / 100,
      _ => 0,
    };
  }

  @override
  Widget build(BuildContext context) {
    final status = event?.status;
    final cover = this.cover ?? _loadCover;
    // A cover is small: very large text would leave nothing of it.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Pressable(
        onTap: onTap ?? onToggle,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: ColoredBox(
            color: AppColors.dark.raised,
            child: Stack(
              fit: StackFit.expand,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(end: _filled),
                  duration: motion(context, 450),
                  curve: Curves.easeOutCubic,
                  builder: (context, filled, _) => Stack(
                    fit: StackFit.expand,
                    children: [
                      if (filled < 1) cover(context, grey: true),
                      if (filled > 0)
                        ClipRect(
                          clipper: _Risen(filled),
                          child: cover(context, grey: false),
                        ),
                      if (filled > 0 && filled < 1)
                        CustomPaint(painter: _Edge(filled)),
                    ],
                  ),
                ),
                if (!included) const ColoredBox(color: Color(0x99000000)),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.center,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0xD9000000)],
                    ),
                  ),
                ),
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 8,
                  child: _Caption(video: video, status: _shownStatus),
                ),
                if (status == DownloadStatus.downloading)
                  Center(child: _Percent(event!.percent))
                else if (status == DownloadStatus.completed ||
                    status == DownloadStatus.skipped)
                  const Center(child: _Mark(Icons.play_arrow_rounded))
                else if (status == DownloadStatus.error)
                  const Center(
                    child: _Mark(
                      Icons.priority_high_rounded,
                      color: AppColors.problem,
                    ),
                  ),
                if (video.duration > 0) _Duration(video.durationLabel),
                if (onToggle != null)
                  Align(
                    alignment: Alignment.topRight,
                    child: _Tick(ticked: included, onChanged: onToggle!),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// What is worth saying: that a video waits only once it does.
  DownloadStatus? get _shownStatus =>
      event?.status ??
      (included && begun ? DownloadStatus.queued : null);

  Widget _loadCover(BuildContext context, {required bool grey}) {
    if (video.thumbnail.isEmpty) return _buildNoCover();
    return CachedNetworkImage(
      imageUrl: video.thumbnail,
      fit: BoxFit.cover,
      // More than a tile shows would only fill the memory of a small phone.
      memCacheWidth: 360,
      color: grey ? Colors.grey : null,
      colorBlendMode: grey ? BlendMode.saturation : null,
      fadeInDuration: grey ? motion(context, 200) : Duration.zero,
      fadeOutDuration: Duration.zero,
      placeholder: (_, _) => const SizedBox.shrink(),
      errorWidget: (_, _, _) => _buildNoCover(),
    );
  }

  /// Dark in both themes: everything on it is made for pictures.
  Widget _buildNoCover() => ColoredBox(
        color: AppColors.dark.raised,
        // Where the state of the video is shown there is no room for it.
        child: event == null || event!.status == DownloadStatus.queued
            ? Icon(Icons.movie_outlined, color: AppColors.dark.muted, size: 32)
            : null,
      );
}

/// The lower part of a cover.
class _Risen extends CustomClipper<Rect> {
  const _Risen(this.filled);

  final double filled;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
      0, size.height * (1 - filled), size.width, size.height);

  @override
  bool shouldReclip(_Risen old) => old.filled != filled;
}

/// Where the colour ends, in the two layers of the app.
class _Edge extends CustomPainter {
  const _Edge(this.filled);

  final double filled;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height * (1 - filled);
    canvas
      ..drawRect(Rect.fromLTWH(0, y - 2, size.width, 2),
          Paint()..color = AppColors.layerCyan)
      ..drawRect(Rect.fromLTWH(0, y, size.width, 2),
          Paint()..color = AppColors.layerRed);
  }

  @override
  bool shouldRepaint(_Edge old) => old.filled != filled;
}

/// Lies on the dark lower end of the cover, so it has the colours of the dark
/// theme in both.
class _Caption extends StatelessWidget {
  const _Caption({required this.video, required this.status});

  final TikTokVideo video;
  final DownloadStatus? status;

  @override
  Widget build(BuildContext context) {
    final status = this.status;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (status != null)
          Text(
            downloadStatusLabel(context, status),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              // Grey on a grey cover could not be read.
              color: status == DownloadStatus.queued
                  ? Colors.white
                  : AppTheme.statusColor(AppColors.dark, status),
            ),
          ),
        Text(
          video.title,
          maxLines: status == null ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, height: 1.25, color: Colors.white),
        ),
      ],
    );
  }
}

class _Percent extends StatelessWidget {
  const _Percent(this.percent);

  final int percent;

  @override
  Widget build(BuildContext context) => Text(
        '$percent%',
        style: const TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          shadows: [
            Shadow(color: AppColors.layerCyan, offset: Offset(-1.5, 0)),
            Shadow(color: AppColors.layerRed, offset: Offset(1.5, 0)),
            Shadow(color: Color(0x99000000), blurRadius: 12),
          ],
        ),
      );
}

class _Mark extends StatelessWidget {
  const _Mark(this.icon, {this.color = const Color(0x99000000)});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, color: Colors.white, size: 26),
        ),
      );
}

class _Duration extends StatelessWidget {
  const _Duration(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topLeft,
        child: Container(
          margin: const EdgeInsets.all(6),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: const Color(0x99000000),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            label,
            style: const TextStyle(fontSize: 11, color: Colors.white),
          ),
        ),
      );
}

class _Tick extends StatelessWidget {
  const _Tick({required this.ticked, required this.onChanged});

  final bool ticked;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => AnimatedScale(
        scale: ticked ? 1.15 : 1,
        duration: motion(context, 220),
        curve: Curves.easeOutBack,
        child: Checkbox(
          value: ticked,
          onChanged: (_) => onChanged(),
          activeColor: Colors.white,
          checkColor: Colors.black,
          // Covers may be white as well.
          side: ticked
              ? const BorderSide(color: Color(0x80000000))
              : const BorderSide(color: Colors.white, width: 2),
        ),
      );
}
