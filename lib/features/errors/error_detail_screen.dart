import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models/tiktok_video.dart';
import '../../core/services/error_messages.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../common/messages.dart';
import '../common/page_body.dart';
import '../common/split_button.dart';

/// The whole technical text of an error, for reporting it.
class ErrorDetailScreen extends StatelessWidget {
  const ErrorDetailScreen({
    super.key,
    required this.video,
    required this.error,
    required this.onRetry,
  });

  final TikTokVideo video;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final message = describeError(l10n, error, link: video.url).full;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.errorScreenTitle)),
      body: PageBody(
        children: [
          Text(
            video.title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 6),
          SelectableText(
            video.url,
            style: TextStyle(fontSize: 14, color: colors.muted),
          ),
          const SizedBox(height: 20),
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.raised,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SelectableText(
                message,
                style: const TextStyle(fontSize: 15, height: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 24),
          SplitButton(
            onPressed: () {
              Navigator.of(context).pop();
              onRetry();
            },
            icon: Icons.refresh_rounded,
            label: l10n.retry,
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: message));
              showMessage(context, l10n.errorCopiedToClipboard);
            },
            icon: const Icon(Icons.copy_rounded, size: 20),
            label: Text(l10n.copy),
          ),
        ],
      ),
    );
  }
}
