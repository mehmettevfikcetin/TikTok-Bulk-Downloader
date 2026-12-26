import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/services/backend.dart';
import '../../core/services/device_service.dart';
import '../../core/services/preferences.dart';
import '../../core/services/python_service.dart';
import '../../l10n/app_localizations.dart';
import 'menu_row.dart';
import 'messages.dart';

/// Lets the user choose a folder for the videos. Returns whether it is used now.
Future<bool> chooseFolder(BuildContext context) async {
  final path = await FilePicker.platform.getDirectoryPath(
    initialDirectory: appPreferences.value.folder,
    lockParentWindow: true,
  );
  if (path == null || !context.mounted) return false;
  return useFolder(context, path);
}

/// Saves to [path] from now on, or says why that is not possible.
Future<bool> useFolder(BuildContext context, String path) async {
  final l10n = AppLocalizations.of(context);
  String problem;
  try {
    if (!(await PythonService().loadQueue()).running) {
      await PreferencesController().setFolder(path);
      return true;
    }
    problem = l10n.folderBusy;
  } on BackendException catch (e) {
    problem = l10n.folderFailed(e.message);
  }
  if (context.mounted) showProblem(context, problem);
  return false;
}

/// Shows the folder of the downloaded videos, or says that it is gone.
Future<void> showFolder(BuildContext context) async {
  if (await openDownloads() || !context.mounted) return;
  showMessage(
    context,
    AppLocalizations.of(context)
        .openDownloadsYourself(appPreferences.value.folder),
  );
}

/// Splits a path into the folder and where it is.
(String name, String parent) _split(String path) {
  final end = path.lastIndexOf(r'\');
  return end <= 0 || end == path.length - 1
      ? (path, '')
      : (path.substring(end + 1), path.substring(0, end));
}

/// Where the videos go, with the folders that were used last one click away.
class FolderButton extends StatelessWidget {
  const FolderButton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ValueListenableBuilder<Preferences>(
      valueListenable: appPreferences,
      builder: (context, preferences, _) => MenuRow(
        buttonKey: const Key('folder'),
        icon: Icons.folder_open_rounded,
        label: _split(preferences.folder).$1,
        tooltip: l10n.folderTooltip(preferences.folder),
        choices: [
          if (preferences.recentFolders.isNotEmpty)
            [
              for (final folder in preferences.recentFolders)
                if (_split(folder) case (final name, final parent))
                  MenuChoice(
                    icon: Icons.folder_outlined,
                    title: name,
                    details: parent,
                    chosen: folder == preferences.folder,
                    onChosen: () {
                      if (folder != preferences.folder) {
                        unawaited(useFolder(context, folder));
                      }
                    },
                  ),
            ],
          [
            MenuChoice(
              icon: Icons.create_new_folder_outlined,
              title: l10n.folderOther,
              onChosen: () => unawaited(chooseFolder(context)),
            ),
            MenuChoice(
              icon: Icons.open_in_new_rounded,
              title: l10n.folderOpen,
              onChosen: () => unawaited(showFolder(context)),
            ),
          ],
        ],
      ),
    );
  }
}
