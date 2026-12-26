import 'package:flutter/material.dart';

import '../../core/models/download_progress_event.dart';
import '../../core/models/tiktok_video.dart';
import '../../core/services/device_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/motion.dart';
import '../../l10n/app_localizations.dart';
import '../common/split_button.dart';
import '../home/widgets/video_tile.dart';
import 'cover_art.dart';

/// The exercise as a page of its own, for the settings.
class TourScreen extends StatelessWidget {
  const TourScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: Tour(onDone: () => Navigator.of(context).pop()),
      );
}

enum _Step { share, copy, copied, pick, run, done }

/// Shows how the app is used by letting the user do it: copy a link, choose
/// covers, download them. Nothing in it is real, but it looks and sounds so.
class Tour extends StatefulWidget {
  const Tour({super.key, required this.onDone});

  /// Finished or skipped.
  final VoidCallback onDone;

  @override
  State<Tour> createState() => _TourState();
}

class _TourState extends State<Tour> with SingleTickerProviderStateMixin {
  _Step _step = _Step.share;
  final Set<int> _picked = {for (var i = 0; i < CoverArt.count; i++) i};
  late final AnimationController _run;

  @override
  void initState() {
    super.initState();
    _run = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  void _go(_Step step, [Cue? cue]) {
    if (cue != null) playCue(cue);
    setState(() => _step = step);
  }

  void _toggle(int cover) {
    final added = !_picked.remove(cover);
    if (added) _picked.add(cover);
    playCue(added ? Cue.select : Cue.deselect);
    setState(() {});
  }

  void _start() {
    _go(_Step.run, Cue.start);
    // Skipping the exercise stops it, and then nothing is done.
    _run.forward().then((_) => _go(_Step.done, Cue.done), onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (title, body) = switch (_step) {
      _Step.share || _Step.copy => (
          l10n.tourShareTitle,
          l10n.tourShareBody
        ),
      _Step.copied => (l10n.tourShareDoneTitle, l10n.tourShareDoneBody),
      _Step.pick => (l10n.tourPickTitle, l10n.tourPickBody),
      _Step.run => (l10n.tourRunTitle, l10n.tourRunBody),
      _Step.done => (l10n.tourDoneTitle, l10n.tourDoneBody),
    };
    final next = switch (_step) {
      _Step.copied => SplitButton(
          icon: Icons.arrow_forward_rounded,
          label: l10n.next,
          onPressed: () => _go(_Step.pick),
        ),
      _Step.pick => SplitButton(
          icon: Icons.arrow_downward_rounded,
          label: l10n.startButton(_picked.length),
          onPressed: _picked.isEmpty ? null : _start,
        ),
      _Step.done => SplitButton(
          icon: Icons.check_rounded,
          label: l10n.next,
          onPressed: widget.onDone,
        ),
      _ => null,
    };
    final buttons = Row(
      children: [
        TextButton(onPressed: widget.onDone, child: Text(l10n.skip)),
        const SizedBox(width: 12),
        Expanded(child: next ?? const SizedBox(height: 52)),
      ],
    );
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          body,
          style: TextStyle(
            fontSize: 16,
            height: 1.45,
            color: context.colors.muted,
          ),
        ),
      ],
    );

    return SafeArea(
      child: LayoutBuilder(
        builder: (context, area) {
          final wide = area.maxWidth > area.maxHeight;
          // On a phone that is a little more than half of it, which leaves the
          // text room at any size; it scrolls if it has to.
          final demo = AnimatedSwitcher(
            duration: motion(context, 250),
            child: SizedBox(
              key: ValueKey(_step.index >= _Step.pick.index),
              height: (area.maxHeight * (wide ? 0.86 : 0.54)).clamp(170, 520),
              child: FittedBox(
                child: MediaQuery.withNoTextScaling(child: _buildDemo()),
              ),
            ),
          );
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: wide
                ? Row(
                    children: [
                      Expanded(child: Center(child: demo)),
                      const SizedBox(width: 28),
                      Expanded(
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 440),
                            child: SingleChildScrollView(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  texts,
                                  const SizedBox(height: 28),
                                  buttons,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  demo,
                                  const SizedBox(height: 24),
                                  texts,
                                  const SizedBox(height: 12),
                                ],
                              ),
                            ),
                          ),
                          buttons,
                        ],
                      ),
                    ),
                  ),
          );
        },
      ),
    );
  }

  Widget _buildDemo() {
    if (_step.index < _Step.pick.index) {
      return _SharedPost(
        choosing: _step == _Step.copy,
        copied: _step == _Step.copied,
        onShare: () => _go(_Step.copy),
        onCopy: () => _go(_Step.copied, Cue.found),
      );
    }
    return SizedBox(
      width: 330,
      height: 296,
      child: AnimatedBuilder(
        animation: _run,
        builder: (context, _) => GridView.count(
          crossAxisCount: 3,
          childAspectRatio: kCoverRatio,
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          children: [for (var i = 0; i < CoverArt.count; i++) _buildCover(i)],
        ),
      ),
    );
  }

  Widget _buildCover(int i) {
    final started = _step.index > _Step.pick.index;
    final included = _picked.contains(i);
    // One after the other, like the real ones.
    final place = (_picked.toList()..sort()).indexOf(i);
    final percent = ((_run.value * _picked.length - place) * 100).floor();
    final status = switch (percent) {
      _ when !started || !included => null,
      >= 100 => DownloadStatus.completed,
      > 0 => DownloadStatus.downloading,
      _ => DownloadStatus.queued,
    };
    return VideoTile(
      video: TikTokVideo(
        id: '$i',
        title: '',
        url: '',
        thumbnail: '',
        duration: 12 + i * 7,
      ),
      event: status == null
          ? null
          : DownloadProgressEvent(
              videoId: '$i',
              index: place,
              total: _picked.length,
              percent: percent.clamp(0, 100),
              status: status,
              title: '',
            ),
      included: included,
      onToggle: started ? null : () => _toggle(i),
      cover: (_, {required grey}) => CoverArt(i, grey: grey),
    );
  }
}

/// A post as TikTok shows it, with the way to its link.
class _SharedPost extends StatelessWidget {
  const _SharedPost({
    required this.choosing,
    required this.copied,
    required this.onShare,
    required this.onCopy,
  });

  final bool choosing;
  final bool copied;
  final VoidCallback onShare;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: SizedBox(
        width: 264,
        height: 352,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const CoverArt(0),
            Positioned(
              right: 8,
              bottom: 20,
              child: Column(
                children: [
                  const _PostIcon(Icons.favorite_rounded),
                  const _PostIcon(Icons.mode_comment_rounded),
                  const SizedBox(height: 6),
                  _ShareButton(onPressed: choosing || copied ? null : onShare),
                ],
              ),
            ),
            if (choosing || copied) const ColoredBox(color: Color(0x80000000)),
            AnimatedAlign(
              duration: motion(context, 320),
              curve: Curves.easeOutCubic,
              alignment: Alignment(0, choosing ? 1 : 3.4),
              child: Container(
                height: 132,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: colors.raised,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(22)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const _OtherApp(Icons.sms_rounded),
                    Flexible(
                      child: InkWell(
                        onTap: choosing ? onCopy : null,
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const CircleAvatar(
                                radius: 29,
                                backgroundColor: AppColors.layerCyan,
                                child: Icon(
                                  Icons.link_rounded,
                                  size: 32,
                                  color: Colors.black,
                                ),
                              ),
                              const SizedBox(height: 8),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  AppLocalizations.of(context).tourCopyLink,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const _OtherApp(Icons.mail_rounded),
                  ],
                ),
              ),
            ),
            if (copied)
              Center(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.6, end: 1),
                  duration: motion(context, 420),
                  curve: Curves.easeOutBack,
                  builder: (context, scale, child) =>
                      Transform.scale(scale: scale, child: child),
                  child: const CircleAvatar(
                    radius: 58,
                    backgroundColor: Colors.black,
                    child: Icon(
                      Icons.link_rounded,
                      size: 56,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PostIcon extends StatelessWidget {
  const _PostIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Icon(icon, color: Colors.white, size: 32),
      );
}

/// Stands out by the two layers behind it: this is what is to be tapped.
class _ShareButton extends StatelessWidget {
  const _ShareButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(color: AppColors.layerCyan, offset: Offset(-3, 0)),
            BoxShadow(color: AppColors.layerRed, offset: Offset(3, 0)),
          ],
        ),
        child: IconButton.filled(
          tooltip: AppLocalizations.of(context).tourShareButton,
          onPressed: onPressed,
          iconSize: 30,
          style: IconButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: Colors.black,
            disabledBackgroundColor: Colors.white,
            disabledForegroundColor: Colors.black,
            fixedSize: const Size.square(56),
          ),
          icon: const Icon(Icons.reply_rounded, textDirection: TextDirection.rtl),
        ),
      );
}

class _OtherApp extends StatelessWidget {
  const _OtherApp(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: 24,
        backgroundColor: context.colors.line,
        child: Icon(icon, color: context.colors.muted),
      );
}
