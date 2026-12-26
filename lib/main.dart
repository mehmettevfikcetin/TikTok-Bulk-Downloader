import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/services/browser_login.dart';
import 'core/services/cookie_service.dart';
import 'core/services/desktop.dart';
import 'core/services/locale_controller.dart';
import 'core/services/preferences.dart';
import 'core/services/python_service.dart';
import 'core/services/update_service.dart';
import 'core/theme/app_theme.dart';
import 'features/home/home_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'l10n/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      ['Rubik'],
      await rootBundle.loadString('assets/fonts/OFL.txt'),
    );
  });
  LocaleController().loadInitial();
  await PreferencesController().loadInitial();
  runApp(const TikTokDownloaderApp());
}

class TikTokDownloaderApp extends StatelessWidget {
  const TikTokDownloaderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([appLocale, appPreferences]),
      builder: (context, _) => MaterialApp(
        onGenerateTitle: (ctx) => AppLocalizations.of(ctx).appTitle,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: appPreferences.value.themeMode,
        locale: appLocale.value,
        supportedLocales: const [Locale('tr'), Locale('en')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (_, page) => _WindowFrame(child: page!),
        home: const _Bootstrap(),
      ),
    );
  }
}

/// Keeps what Windows shows of the app in the theme and the language of the app.
class _WindowFrame extends StatefulWidget {
  const _WindowFrame({required this.child});

  final Widget child;

  @override
  State<_WindowFrame> createState() => _WindowFrameState();
}

class _WindowFrameState extends State<_WindowFrame> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l10n = AppLocalizations.of(context);
    unawaited(
      showTitleBar(dark: Theme.of(context).brightness == Brightness.dark),
    );
    unawaited(
      setDesktopTexts(
        open: l10n.trayOpen,
        quit: l10n.trayQuit,
        workingTitle: l10n.trayWorkingTitle,
        workingText: l10n.trayWorkingText,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Bootstrap extends StatefulWidget {
  const _Bootstrap();

  @override
  State<_Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<_Bootstrap> {
  final CookieService _cookieService = CookieService();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: appUpdates.onResumed,
      onExitRequested: _onExit,
    );
    unawaited(appUpdates.check());
  }

  /// Everything that the app has started has to end before it does.
  Future<AppExitResponse> _onExit() async {
    await Future.wait([PythonService.shared.close(), BrowserLogin.end()]);
    return AppExitResponse.exit;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _cookieService.isSetUp
      ? HomeScreen(cookieService: _cookieService)
      : OnboardingScreen(
          cookieService: _cookieService,
          onCompleted: () => setState(() {}),
        );
}
