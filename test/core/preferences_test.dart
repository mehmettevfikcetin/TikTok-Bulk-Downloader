import 'package:flutter_test/flutter_test.dart';
import 'package:tiktok_indirici/core/services/preferences.dart';
import 'package:tiktok_indirici/core/services/settings_store.dart';

import '../fakes.dart';

void main() {
  late List<Map<String, Object?>> told;

  setUp(() {
    told = [];
    fakeBackend((method, args) {
      if (method == 'setFolder') told.add(args);
      return null;
    });
    appPreferences.value = const Preferences(folder: r'C:\usual');
  });

  test('the last folders are kept, the newest first and each once', () async {
    final preferences = PreferencesController();
    await preferences.prepareFolder();
    for (final folder in [
      r'D:\1', r'D:\2', r'D:\3', r'D:\4', r'd:\2', r'D:\5', r'D:\6', //
    ]) {
      await preferences.setFolder(folder);
    }

    // The next time that the app is opened.
    appPreferences.value = const Preferences();
    await PreferencesController(store: settings).loadInitial();

    expect(appPreferences.value.folder, r'D:\6');
    expect(appPreferences.value.recentFolders,
        [r'D:\6', r'D:\5', r'd:\2', r'D:\4', r'D:\3', r'D:\1']);
  });

  test('the backend hears where else videos may be', () async {
    final preferences = PreferencesController();
    await preferences.prepareFolder();
    await preferences.setFolder(r'D:\1');

    expect(told.first, {'path': r'C:\usual', 'others': <String>[]});
    expect(told.last, {
      'path': r'D:\1',
      'others': [r'C:\usual'],
      'check': true,
    });
  });

  test('settings that make no sense do no harm', () async {
    settings
      ..write('folder', r'D:\1')
      ..write('recent_folders', 'not a list');

    await PreferencesController().loadInitial();

    expect(appPreferences.value.recentFolders, [r'D:\1']);
  });
}
