import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'python_service.dart';
import 'settings_store.dart';

/// How the app looks and sounds, and where it saves.
@immutable
class Preferences {
  const Preferences({
    this.themeMode = ThemeMode.system,
    this.sounds = true,
    this.folder = '',
    this.recentFolders = const [],
  });

  final ThemeMode themeMode;
  final bool sounds;

  /// Where the videos are saved.
  final String folder;

  /// The folders that were used last, beginning with [folder].
  final List<String> recentFolders;

  /// Whether that makes the app dark at the moment.
  bool get isDark => switch (themeMode) {
        ThemeMode.dark => true,
        ThemeMode.light => false,
        ThemeMode.system =>
          PlatformDispatcher.instance.platformBrightness == Brightness.dark,
      };

  Preferences copyWith({
    ThemeMode? themeMode,
    bool? sounds,
    String? folder,
    List<String>? recentFolders,
  }) =>
      Preferences(
        themeMode: themeMode ?? this.themeMode,
        sounds: sounds ?? this.sounds,
        folder: folder ?? this.folder,
        recentFolders: recentFolders ?? this.recentFolders,
      );
}

final ValueNotifier<Preferences> appPreferences =
    ValueNotifier(const Preferences());

class PreferencesController {
  PreferencesController({SettingsStore? store, PythonService? python})
      : _store = store ?? settings,
        _python = python ?? PythonService();

  static const _kThemeMode = 'theme_mode';
  static const _kSounds = 'sounds';
  static const _kFolder = 'folder';
  static const _kRecentFolders = 'recent_folders';

  /// More would be harder to choose from than to find again.
  static const _keptFolders = 6;

  final SettingsStore _store;
  final PythonService _python;

  Future<void> loadInitial() async {
    final folder = _store.read(_kFolder);
    appPreferences.value = Preferences(
      themeMode: ThemeMode.values.asNameMap()[_store.read(_kThemeMode)] ??
          ThemeMode.system,
      sounds: _store.read(_kSounds) != 'false',
      folder: folder ?? await _usualFolder(),
      recentFolders:
          folder == null ? const [] : _putFirst(folder, _readRecentFolders()),
    );
  }

  List<String> _readRecentFolders() {
    try {
      return List<String>.from(
        jsonDecode(_store.read(_kRecentFolders) ?? '[]') as List,
      );
    } on Object {
      // Somebody else has written it. It is not worth more than starting anew.
      return const [];
    }
  }

  static List<String> _putFirst(String folder, List<String> others) => [
        folder,
        // Windows does not tell capitals from small letters.
        ...others.where((o) => o.toLowerCase() != folder.toLowerCase()),
      ].take(_keptFolders).toList();

  static Future<String> _usualFolder() async {
    final downloads = await getDownloadsDirectory();
    return '${downloads?.path ?? r'C:\Users\Public\Downloads'}\\TikTok Downloader';
  }

  /// Tells the backend where to save. The first time that the app is used, it
  /// goes on with the folder of version 1 of the program, and answers with how
  /// many videos are there; null in any other case.
  Future<int?> prepareFolder() async {
    int? found;
    if (_store.read(_kFolder) == null) {
      final old = await _python.oldFolder();
      if (old != null) found = old.videos;
      // Now it is chosen, and Windows may move its own folders as it likes.
      _keepFolder(old?.path ?? appPreferences.value.folder);
    }
    final all = appPreferences.value.recentFolders;
    await _python.setFolder(
      appPreferences.value.folder,
      others: all.skip(1).toList(),
    );
    return found;
  }

  void setThemeMode(ThemeMode mode) {
    appPreferences.value = appPreferences.value.copyWith(themeMode: mode);
    _store.write(_kThemeMode, mode.name);
  }

  void setSounds(bool on) {
    appPreferences.value = appPreferences.value.copyWith(sounds: on);
    _store.write(_kSounds, '$on');
  }

  /// Fails while downloads are running, and when nothing can be saved there.
  Future<void> setFolder(String path) async {
    final all = _putFirst(path, appPreferences.value.recentFolders);
    await _python.setFolder(path, others: all.skip(1).toList(), check: true);
    _keepFolder(path);
  }

  void _keepFolder(String path) {
    final recent = _putFirst(path, appPreferences.value.recentFolders);
    appPreferences.value =
        appPreferences.value.copyWith(folder: path, recentFolders: recent);
    _store
      ..write(_kFolder, path)
      ..write(_kRecentFolders, jsonEncode(recent));
  }
}
