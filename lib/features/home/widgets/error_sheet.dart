import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/models/tiktok_video.dart';
import '../../../core/services/error_messages.dart';
import '../../../core/theme/app_colors.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/messages.dart';
import '../../common/split_button.dart';
import '../../errors/error_detail_screen.dart';

/// Says why a video could not be downloaded and what can be done about it.
Future<void> showErrorSheet(
  BuildContext context, {
  required TikTokVideo video,
  required String? error,
  required VoidCallback onRetry,
  required VoidCallback onLogIn,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) {
      final l10n = AppLocalizations.of(sheet);
      final described = describeError(l10n, error, link: video.url);

      /// Closes the sheet first: what follows is about the screen behind it.
      VoidCallback after(VoidCallback action) => () {
            Navigator.of(sheet).pop();
            action();
          };

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.notDownloadedTitle,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                video.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: sheet.colors.muted),
              ),
              const SizedBox(height: 16),
              Text(
                described.message,
                style: const TextStyle(fontSize: 16, height: 1.45),
              ),
              const SizedBox(height: 24),
              SplitButton(
                onPressed: after(onRetry),
                icon: Icons.refresh_rounded,
                label: l10n.retry,
              ),
              if (described.loginMayHelp) ...[
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: after(onLogIn),
                  child: Text(l10n.logIn),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: Text(l10n.copy),
                    onPressed: after(() {
                      Clipboard.setData(ClipboardData(text: described.full));
                      showMessage(context, l10n.errorCopiedToClipboard);
                    }),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.subject_rounded, size: 18),
                    label: Text(l10n.viewFullError),
                    onPressed: after(
                      () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ErrorDetailScreen(
                            video: video,
                            error: error,
                            onRetry: onRetry,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
