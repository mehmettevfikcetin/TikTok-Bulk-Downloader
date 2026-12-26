import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tiktok_indirici/core/services/settings_store.dart';

void main() {
  late File file;

  setUp(() async {
    final folder = await Directory.systemTemp.createTemp('settings');
    addTearDown(() => folder.delete(recursive: true));
    file = File('${folder.path}/new/settings.json');
  });

  test('settings are there the next time', () {
    SettingsStore(file)
      ..write('folder', r'D:\Videolarım')
      ..write('theme', 'dark')
      ..delete('theme');

    final next = SettingsStore(file);

    expect(next.read('folder'), r'D:\Videolarım');
    expect(next.read('theme'), isNull);
  });

  for (final damaged in ['', '{"a": ', '[1]', '{"a": 1}']) {
    test('the app starts with damaged settings: "$damaged"', () {
      file
        ..createSync(recursive: true)
        ..writeAsStringSync(damaged);

      final settings = SettingsStore(file);

      expect(settings.read('a'), isNull);
      settings.write('a', 'b');
      expect(SettingsStore(file).read('a'), 'b');
    });
  }
}
