import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/models/tiktok_video.dart';
import '../../../core/services/download_queue_service.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/menu_row.dart';

/// How good the pictures shall be: the best there is, unless the user wants
/// smaller files.
class QualityButton extends StatelessWidget {
  const QualityButton({super.key, required this.queue});

  final DownloadQueueService queue;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final single = queue.videos.length == 1;
    final qualities = queue.qualities;
    final best = queue.bestQuality;
    String name(VideoQuality quality) => single
        ? _name(quality.label)
        : l10n.qualityAtMost(_name(quality.label));
    final bestName =
        best == null ? l10n.qualityBest : l10n.qualityBestIs(_name(best.label));
    final chosen =
        qualities.where((quality) => quality.res == queue.quality).firstOrNull;
    return MenuRow(
      buttonKey: const Key('quality'),
      icon: Icons.high_quality_outlined,
      label: chosen == null ? bestName : name(chosen),
      choices: [
        [
          MenuChoice(
            title: bestName,
            details: _size(context, best?.size),
            chosen: chosen == null,
            onChosen: () => queue.chooseQuality(null),
          ),
          for (final quality in qualities)
            MenuChoice(
              title: name(quality),
              details: single ? _size(context, quality.size) : '',
              chosen: quality == chosen,
              onChosen: () => queue.chooseQuality(quality),
            ),
        ],
      ],
    );
  }

  static String _name(int label) => switch (label) {
        4320 => '8K',
        2160 => '4K',
        _ => '${label}p',
      };

  static String _size(BuildContext context, int? bytes) {
    if (bytes == null) return '';
    final mb = bytes / (1024 * 1024);
    final number = NumberFormat(
      mb < 10 || mb >= 1024 ? '0.#' : '0',
      Localizations.localeOf(context).languageCode,
    );
    return mb >= 1024
        ? '${number.format(mb / 1024)} GB'
        : '${number.format(mb)} MB';
  }
}
