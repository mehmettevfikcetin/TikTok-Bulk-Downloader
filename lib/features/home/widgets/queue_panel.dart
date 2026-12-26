import 'package:flutter/material.dart';

import '../../../core/services/download_queue_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/split_button.dart';
import '../../common/split_ring.dart';
import 'quality_button.dart';

extension on DownloadQueueService {
  int get finished => completedCount + skippedCount + errorCount;
  bool get hasSaved => completedCount + skippedCount > 0;
  bool get hasBegun => isActive || canResume || finished > 0;
}

/// How far the queue is: a line on a phone, or [large] with everything around
/// the ring where there is room.
class QueueStatus extends StatelessWidget {
  const QueueStatus({
    super.key,
    required this.queue,
    this.onClear,
    this.large = false,
  });

  final DownloadQueueService queue;

  /// Null where [QueueActions] has the button for it.
  final VoidCallback? onClear;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final onClear = this.onClear;
    final clear = queue.canClear && onClear != null
        ? _ClearButton(onPressed: onClear)
        : null;
    if (large) {
      return Column(
        children: [
          _ring(size: 184, child: _count(context)),
          const SizedBox(height: 12),
          _Details(queue: queue, center: true),
        ],
      );
    }
    // Very large text needs the whole width.
    final below = MediaQuery.textScalerOf(context).scale(10) > 14;
    final status = Row(
      children: [
        if (queue.hasBegun) ...[
          _ring(size: 56, child: _icon()),
          const SizedBox(width: 14),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (queue.hasBegun) _count(context),
              _Details(queue: queue),
            ],
          ),
        ),
        if (!below) ?clear,
      ],
    );
    if (clear == null || !below) return status;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [status, clear],
    );
  }

  Widget _ring({required double size, required Widget child}) => SplitRing(
        value: queue.progress,
        size: size,
        working: queue.isActive,
        // The number is inside: it may not touch the ring.
        child: Padding(padding: EdgeInsets.all(size * 0.17), child: child),
      );

  Widget _count(BuildContext context) {
    // Before the start there is nothing to compare the number with.
    final text = queue.hasBegun
        ? AppLocalizations.of(context)
            .doneOverTotal(queue.completedCount, queue.total)
        : '${queue.selectedCount}';
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        style: TextStyle(
          fontSize: large ? 38 : 24,
          fontWeight: FontWeight.w700,
          height: 1.15,
        ),
      ),
    );
  }

  Widget _icon() => Icon(
        switch (0) {
          _ when queue.isActive => Icons.arrow_downward_rounded,
          _ when queue.canResume => Icons.pause_rounded,
          _ when queue.hasSaved => Icons.check_rounded,
          _ => Icons.priority_high_rounded,
        },
        size: 26,
      );
}

/// What can be done with the queue now, side by side or [stacked].
class QueueActions extends StatelessWidget {
  const QueueActions({
    super.key,
    required this.queue,
    required this.onStart,
    required this.onResume,
    required this.onRetryFailed,
    required this.onPause,
    required this.onCancel,
    required this.onOpenDownloads,
    this.onClear,
    this.stacked = false,
  });

  final DownloadQueueService queue;
  final VoidCallback onStart;
  final VoidCallback onResume;
  final VoidCallback onRetryFailed;
  final VoidCallback onPause;
  final VoidCallback onCancel;
  final VoidCallback onOpenDownloads;

  /// Null where [QueueStatus] has the button for it.
  final VoidCallback? onClear;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final primary = _primary(l10n);
    final secondary = _secondary(context, l10n);
    final quality = queue.canChooseQuality ? QualityButton(queue: queue) : null;
    final onClear = this.onClear;
    final clear = queue.canClear && onClear != null
        ? _ClearButton(onPressed: onClear)
        : null;
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (quality != null) ...[quality, const SizedBox(height: 6)],
          primary,
          if (secondary != null) ...[const SizedBox(height: 10), secondary],
          if (clear != null) ...[const SizedBox(height: 10), clear],
        ],
      );
    }
    final buttons = Row(
      children: [
        Expanded(flex: 3, child: primary),
        if (secondary != null) ...[
          const SizedBox(width: 8),
          Expanded(flex: 2, child: secondary),
        ],
      ],
    );
    if (quality == null && clear == null) return buttons;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (quality != null) ...[quality, const SizedBox(height: 4)],
        buttons,
        if (clear != null) ...[const SizedBox(height: 8), clear],
      ],
    );
  }

  /// The one thing that is most likely wanted next.
  Widget _primary(AppLocalizations l10n) {
    final (String label, IconData icon, VoidCallback? onPressed) = switch (0) {
      _ when queue.isStopping => (l10n.stopping, Icons.pause_rounded, null),
      _ when queue.isActive => (l10n.pause, Icons.pause_rounded, onPause),
      _ when queue.canResume => (
          l10n.resume,
          Icons.play_arrow_rounded,
          onResume
        ),
      _ when queue.hasSaved && !queue.hasNewSelection => (
          l10n.openDownloads,
          Icons.folder_open_rounded,
          onOpenDownloads
        ),
      _ => (
          l10n.startButton(queue.selectedCount),
          Icons.arrow_downward_rounded,
          queue.selectedCount > 0 ? onStart : null
        ),
    };
    return SplitButton(label: label, icon: icon, onPressed: onPressed);
  }

  Widget? _secondary(BuildContext context, AppLocalizations l10n) {
    if (queue.isActive || queue.canResume) {
      return _SecondaryButton(
        label: l10n.cancel,
        color: context.colors.red,
        onPressed: queue.isStopping ? null : onCancel,
      );
    }
    if (queue.errorCount > 0) {
      return _SecondaryButton(
        label: l10n.retryAllFailed(queue.errorCount),
        onPressed: onRetryFailed,
      );
    }
    if (queue.hasSaved && queue.hasNewSelection) {
      return _SecondaryButton(
        label: l10n.openDownloads,
        onPressed: onOpenDownloads,
      );
    }
    return null;
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.queue, this.center = false});

  final DownloadQueueService queue;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    Widget text(String text, Color color) =>
        Text(text, style: TextStyle(fontSize: 14, color: color));
    return Wrap(
      alignment: center ? WrapAlignment.center : WrapAlignment.start,
      spacing: 12,
      runSpacing: 2,
      children: [
        text(
          queue.hasBegun
              ? l10n.videosSaved
              : l10n.videosFetched(queue.videos.length),
          colors.muted,
        ),
        if (queue.skippedCount > 0)
          text(l10n.countSkipped(queue.skippedCount), colors.amber),
        if (queue.errorCount > 0)
          text(l10n.countFailed(queue.errorCount), colors.red),
      ],
    );
  }
}

/// Puts the list away. The files stay.
class _ClearButton extends StatelessWidget {
  const _ClearButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.playlist_remove_rounded, size: 20),
        label: Text(AppLocalizations.of(context).clearList),
      );
}

class _SecondaryButton extends StatelessWidget {
  const _SecondaryButton({
    required this.label,
    required this.onPressed,
    this.color,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) => OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, maxLines: 1),
        ),
      );
}
