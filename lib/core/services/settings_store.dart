import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Where the app keeps its own files: settings, login, the list, a newer yt-dlp.
/// Not the videos.
final Directory appData = Directory(
  Platform.environment['TIKTOK_INDIRICI_DATA'] ??
      '${Platform.environment['LOCALAPPDATA']}\\TikTok Indirici',
);

/// The settings of the app.
SettingsStore settings = SettingsStore(File('${appData.path}\\settings.json'));

/// Small values that are kept in a file.
class SettingsStore {
  SettingsStore(this._file) : _values = _read(_file);

  final File _file;
  final Map<String, String> _values;

  static Map<String, String> _read(File file) {
    try {
      return Map<String, String>.from(jsonDecode(file.readAsStringSync()) as Map);
    } on FileSystemException {
      // The first start.
    } on Object catch (e) {
      // Damaged, for example by a power cut. The app starts all the same.
      debugPrint('the settings cannot be read: $e');
    }
    return {};
  }

  String? read(String key) => _values[key];

  void write(String key, String value) {
    if (_values[key] == value) return;
    _values[key] = value;
    _save();
  }

  void delete(String key) {
    if (_values.remove(key) != null) _save();
  }

  void _save() {
    try {
      _file.parent.createSync(recursive: true);
      // Written aside first: a power cut leaves the old or the new settings.
      File('${_file.path}.new')
        ..writeAsStringSync(jsonEncode(_values), flush: true)
        ..renameSync(_file.path);
    } on FileSystemException catch (e) {
      debugPrint('the settings cannot be kept: $e');
    }
  }
}
