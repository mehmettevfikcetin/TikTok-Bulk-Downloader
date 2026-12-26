import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/update_service.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import 'messages.dart';
import 'split_ring.dart';

/// What there is to say about an update, and what can be done about it.
class _UpdateState {
  _UpdateState(BuildContext context, AppUpdates updates)
      : this._(context, updates, AppLocalizations.of(context),
            updates.release?.version ?? '');

  _UpdateState._(
    BuildContext context,
    AppUpdates updates,
    AppLocalizations l10n,
    String version,
  )   : title = switch (updates.stage) {
          UpdateStage.downloading =>
            l10n.updateDownloading(version, (updates.progress * 100).floor()),
          UpdateStage.installing => l10n.updateInstalling(version),
          _ => l10n.updateReady(version),
        },
        details = switch (updates.stage) {
          UpdateStage.downloading || UpdateStage.none => null,
          UpdateStage.installing => l10n.updateInstallingSub,
          UpdateStage.available => switch (updates.release?.size) {
              null => l10n.updateReadySub,
              final size =>
                l10n.updateReadySubSize((size / (1024 * 1024)).round()),
            },
          UpdateStage.failed => switch (updates.problem) {
              UpdateProblem.space => l10n.updateFailedSpace,
              UpdateProblem.install => l10n.updateFailedInstall,
              _ => l10n.updateFailedDownload,
            },
        },
        action = switch (updates.stage) {
          UpdateStage.available => (l10n.updateAction, updates.update),
          UpdateStage.failed when updates.problem == UpdateProblem.install => (
              l10n.updatePage,
              () => _openPage(updates.release!.page)
            ),
          UpdateStage.failed => (l10n.retry, updates.update),
          _ => null,
        };

  final String title;
  final String? details;
  final (String, VoidCallback)? action;

  static Future<void> _openPage(Uri page) =>
      launchUrl(page, mode: LaunchMode.externalApplication);
}

/// Offers a new version of the app and shows how the update goes. Takes no room
/// as long as there is none.
class UpdateBanner extends StatelessWidget {
  UpdateBanner({super.key, AppUpdates? updates})
      : updates = updates ?? appUpdates;

  final AppUpdates updates;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: updates,
        builder: (context, _) => updates.stage == UpdateStage.none
            ? const SizedBox.shrink()
            : _build(context, _UpdateState(context, updates)),
      );

  Widget _build(BuildContext context, _UpdateState state) {
    final colors = context.colors;
    final downloading = updates.stage == UpdateStage.downloading;
    final Widget? button = switch (state.action) {
      (final label, final onPressed) => OutlinedButton(
          onPressed: onPressed,
          child: Text(label),
        ),
      null when downloading => IconButton(
          icon: const Icon(Icons.close_rounded, size: 20),
          tooltip: AppLocalizations.of(context).cancel,
          onPressed: updates.cancel,
        ),
      null => null,
    };
    // Beside a long explanation or large text the button would leave no room.
    final below = !downloading &&
        (updates.stage == UpdateStage.failed ||
            MediaQuery.textScalerOf(context).scale(10) > 12);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.raised,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                children: [
                  Expanded(child: _buildText(context, state)),
                  if (button != null && !below) ...[
                    const SizedBox(width: 12),
                    button,
                  ],
                ],
              ),
              if (button != null && below) ...[
                const SizedBox(height: 10),
                button,
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildText(BuildContext context, _UpdateState state) {
    final colors = context.colors;
    final downloading = updates.stage == UpdateStage.downloading;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          state.title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
        ),
        if (downloading || updates.stage == UpdateStage.installing) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(
            // Nobody knows how long that takes.
            value: downloading ? updates.progress : null,
            minHeight: 4,
            borderRadius: BorderRadius.circular(2),
            color: colors.cyan,
            backgroundColor: colors.line,
          ),
        ],
        if (state.details != null) ...[
          SizedBox(height: updates.stage == UpdateStage.installing ? 8 : 2),
          Text(
            state.details!,
            style: TextStyle(fontSize: 14, height: 1.35, color: colors.muted),
          ),
        ],
      ],
    );
  }
}

/// The version of the app in the settings. A tap looks for a newer one.
class AppVersionTile extends StatefulWidget {
  AppVersionTile({super.key, required this.version, AppUpdates? updates})
      : updates = updates ?? appUpdates;

  final String version;
  final AppUpdates updates;

  @override
  State<AppVersionTile> createState() => _AppVersionTileState();
}

class _AppVersionTileState extends State<AppVersionTile> {
  bool _checking = false;

  Future<void> _check() async {
    setState(() => _checking = true);
    final newer = await widget.updates.check();
    if (!mounted) return;
    setState(() => _checking = false);
    final l10n = AppLocalizations.of(context);
    if (newer == null) {
      showProblem(context, l10n.updateCheckFailed);
    } else if (!newer) {
      showMessage(context, l10n.appUpToDate);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: widget.updates,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: const Icon(Icons.info_outline_rounded),
            title: Text(l10n.aboutAppName),
            subtitle: Text(l10n.appVersionSub(widget.version)),
            trailing: _checking ? const SplitSpinner(size: 26) : null,
            onTap: _checking ? null : _check,
          ),
          if (widget.updates.stage != UpdateStage.none)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: UpdateBanner(updates: widget.updates),
            ),
        ],
      ),
    );
  }
}
