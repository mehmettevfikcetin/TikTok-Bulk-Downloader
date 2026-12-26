import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import 'desktop.dart';
import 'preferences.dart';
import 'python_service.dart';

/// Moments that can be heard. The sounds are made by tool/make_sounds.py.
enum Cue {
  /// A video was ticked, and the opposite.
  select,
  deselect,

  /// The videos behind a link are there.
  found,

  /// Downloading begins.
  start,

  /// Everything is saved.
  done,

  /// Something did not work.
  problem,
}

Future<void> playCue(Cue cue) async {
  if (!appPreferences.value.sounds) return;
  final app = File(Platform.resolvedExecutable).parent.path;
  await playSoundFile(
    '$app\\data\\flutter_assets\\assets\\sounds\\cue_${cue.name}.wav',
  );
}

/// Shows a saved video or photo in the user's own player. False when it is not
/// there any more, or nothing can show it.
Future<bool> openVideo(String id) async {
  try {
    final path = await PythonService().findSaved(id);
    return path != null && await launchUrl(Uri.file(path));
  } on Exception catch (e) {
    debugPrint('cannot open the video $id: $e');
    return false;
  }
}

/// Shows the folder with everything that was saved.
Future<bool> openDownloads() async {
  try {
    final folder = Directory(appPreferences.value.folder)
      ..createSync(recursive: true);
    return await launchUrl(Uri.directory(folder.path));
  } on Exception catch (e) {
    debugPrint('cannot open the folder: $e');
    return false;
  }
}
