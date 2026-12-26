import 'dart:async';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/services/backend.dart';
import '../../core/services/cookie_service.dart';
import '../../core/services/device_service.dart';
import '../../core/services/error_messages.dart';
import '../../core/services/locale_controller.dart';
import '../../core/services/preferences.dart';
import '../../core/services/python_service.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../common/app_update.dart';
import '../common/folder.dart';
import '../common/messages.dart';
import '../common/page_body.dart';
import '../common/split_ring.dart';
import '../cookie/cookie_status_widget.dart';
import '../cookie/log_in.dart';
import '../onboarding/tour.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.cookieService,
    required this.python,
    required this.onCookieCleared,
  });

  final CookieService cookieService;
  final PythonService python;
  final VoidCallback onCookieCleared;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final LocaleController _localeController = LocaleController();
  final PreferencesController _preferences = PreferencesController();

  CookieStatus _status = CookieStatus.missing;
  int? _ageDays;
  bool _loading = true;
  String _appVersion = '';
  String _engineVersion = '';
  bool _updatingEngine = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    _loadVersion();
    _loadEngineVersion();
  }

  Future<void> _loadVersion() async {
    final info = await PackageInfo.fromPlatform();
    if (!mounted) return;
    setState(() => _appVersion = info.version);
  }

  Future<void> _loadEngineVersion() async {
    final version = await widget.python.getYtdlpVersion();
    if (mounted) setState(() => _engineVersion = version);
  }

  Future<void> _updateEngine() async {
    setState(() => _updatingEngine = true);
    String? version;
    String? error;
    try {
      version = await widget.python.updateEngine();
    } on BackendException catch (e) {
      error = e.message;
    }
    if (!mounted) return;
    setState(() => _updatingEngine = false);

    final l10n = AppLocalizations.of(context);
    if (error != null) {
      showProblem(context, describeError(l10n, error).message);
      return;
    }
    showMessage(
      context,
      version == null ? l10n.engineUpToDate : l10n.engineUpdated(version),
    );
    await _loadEngineVersion();
  }

  Future<void> _refresh() async {
    final status = await widget.cookieService.getStatus();
    if (!mounted) return;
    setState(() {
      _status = status;
      _ageDays = widget.cookieService.cookieAgeDays;
      _loading = false;
    });
  }

  Future<void> _logIn() async {
    if (await logIn(context, widget.cookieService)) await _refresh();
  }

  Future<void> _reimport() async {
    try {
      final ok = await widget.cookieService.importCookieFile();
      if (ok) await _refresh();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showMessage(context, ok ? l10n.cookiesImported : l10n.noFileSelected);
    } catch (e) {
      if (!mounted) return;
      showProblem(
          context, AppLocalizations.of(context).reimportFailed(e.toString()));
    }
  }

  void _setSounds(bool on) {
    _preferences.setSounds(on);
    // This is how it sounds.
    if (on) unawaited(playCue(Cue.found));
  }

  Future<void> _changeFolder() async {
    if (!await chooseFolder(context) || !mounted) return;
    showMessage(
      context,
      AppLocalizations.of(context).folderChanged(appPreferences.value.folder),
    );
  }

  Future<void> _confirmClear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final cl10n = AppLocalizations.of(ctx);
        return AlertDialog(
          title: Text(cl10n.clearCookiesDialogTitle),
          content: Text(cl10n.clearCookiesDialogBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(cl10n.cancel),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: ctx.colors.red),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(cl10n.clear),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;

    try {
      await widget.cookieService.clearCookie();
    } catch (e) {
      if (!mounted) return;
      showProblem(context,
          AppLocalizations.of(context).clearCookiesFailed(e.toString()));
      return;
    }

    if (!mounted) return;
    widget.onCookieCleared();
  }

  Future<void> _pickLanguage() async {
    final selected = await showModalBottomSheet<Locale>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        final l10n = AppLocalizations.of(sheetCtx);
        final current = appLocale.value;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    l10n.language,
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 20,
                    ),
                  ),
                ),
              ),
              RadioGroup<Locale>(
                groupValue: current,
                onChanged: (loc) {
                  if (loc != null) Navigator.of(sheetCtx).pop(loc);
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RadioListTile<Locale>(
                      value: kDefaultLocale,
                      title: Text(l10n.languageTurkish),
                    ),
                    RadioListTile<Locale>(
                      value: kEnglishLocale,
                      title: Text(l10n.languageEnglish),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (selected == null) return;
    _localeController.setLocale(selected);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final red = context.colors.red;
    if (_loading) return Scaffold(appBar: AppBar());
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTooltip)),
      body: PageBody(
        children: [
          _Group(
            title: l10n.sectionCookies,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: CookieStatusWidget(status: _status, ageDays: _ageDays),
              ),
              ListTile(
                leading: const Icon(Icons.login_rounded),
                title: Text(l10n.logIn),
                subtitle: Text(l10n.logInSub),
                onTap: _logIn,
              ),
              ListTile(
                leading: const Icon(Icons.file_open_outlined),
                title: Text(l10n.reimportCookiesItem),
                subtitle: Text(l10n.reimportCookiesItemSub),
                onTap: _reimport,
              ),
              ListTile(
                leading: Icon(Icons.delete_outline_rounded, color: red),
                title: Text(l10n.clearCookies, style: TextStyle(color: red)),
                onTap: _confirmClear,
              ),
            ],
          ),
          ValueListenableBuilder<Preferences>(
            valueListenable: appPreferences,
            builder: (context, preferences, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Group(
                  title: l10n.sectionFeel,
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.volume_up_outlined),
                      title: Text(l10n.sounds),
                      subtitle: Text(l10n.soundsSub),
                      value: preferences.sounds,
                      onChanged: _setSounds,
                    ),
                  ],
                ),
                _Group(
                  title: l10n.sectionAppearance,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.contrast_rounded),
                      title: Text(l10n.theme),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Wrap(
                          spacing: 8,
                          children: [
                            for (final (mode, label) in [
                              (ThemeMode.system, l10n.themeSystem),
                              (ThemeMode.light, l10n.themeLight),
                              (ThemeMode.dark, l10n.themeDark),
                            ])
                              ChoiceChip(
                                label: Text(label),
                                showCheckmark: false,
                                selected: preferences.themeMode == mode,
                                onSelected: (_) =>
                                    _preferences.setThemeMode(mode),
                              ),
                          ],
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.language_rounded),
                      title: Text(l10n.language),
                      subtitle: Text(
                        Localizations.localeOf(context).languageCode == 'en'
                            ? l10n.languageEnglish
                            : l10n.languageTurkish,
                      ),
                      onTap: _pickLanguage,
                    ),
                  ],
                ),
              ],
            ),
          ),
          ValueListenableBuilder<Preferences>(
            valueListenable: appPreferences,
            builder: (context, preferences, _) => _Group(
              title: l10n.sectionDownloadLocation,
              children: [
                ListTile(
                  leading: const Icon(Icons.folder_open_rounded),
                  title: Text(preferences.folder),
                  subtitle: Text(l10n.downloadLocationBody),
                  trailing: OutlinedButton(
                    onPressed: _changeFolder,
                    child: Text(l10n.changeFolder),
                  ),
                  onTap: () => showFolder(context),
                ),
              ],
            ),
          ),
          _Group(
            title: l10n.sectionAbout,
            children: [
              ListTile(
                leading: const Icon(Icons.school_outlined),
                title: Text(l10n.howItWorks),
                subtitle: Text(l10n.howItWorksSub),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const TourScreen()),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.system_update_alt_rounded),
                title: Text(l10n.engine),
                subtitle: Text(l10n.engineSub(_engineVersion)),
                trailing: _updatingEngine ? const SplitSpinner(size: 26) : null,
                onTap: _updatingEngine ? null : _updateEngine,
              ),
              AppVersionTile(version: _appVersion),
              ListTile(
                leading: const Icon(Icons.balance_rounded),
                title: Text(l10n.licenses),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: l10n.appTitle,
                  applicationVersion: _appVersion,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
            ),
          ),
          Material(
            color: context.colors.raised,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}
