import 'package:flutter/widgets.dart';

import 'settings_store.dart';

const String _storageKey = 'app_language';

const Locale kDefaultLocale = Locale('tr');
const Locale kEnglishLocale = Locale('en');

final ValueNotifier<Locale> appLocale = ValueNotifier<Locale>(kDefaultLocale);

class LocaleController {
  LocaleController({SettingsStore? store}) : _store = store ?? settings;

  final SettingsStore _store;

  void loadInitial() => appLocale.value =
      _store.read(_storageKey) == 'en' ? kEnglishLocale : kDefaultLocale;

  void setLocale(Locale locale) {
    final isEnglish = locale.languageCode == 'en';
    appLocale.value = isEnglish ? kEnglishLocale : kDefaultLocale;
    _store.write(_storageKey, isEnglish ? 'en' : 'tr');
  }
}
