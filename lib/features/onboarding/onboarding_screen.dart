import 'package:flutter/material.dart';

import '../../core/services/cookie_service.dart';
import '../../core/services/locale_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../common/page_body.dart';
import '../common/split_button.dart';
import '../cookie/log_in.dart';
import 'cookie_file_screen.dart';
import 'tour.dart';

/// The way into the app: an exercise the first time, then the login.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.cookieService,
    required this.onCompleted,
  });

  final CookieService cookieService;
  final VoidCallback onCompleted;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final LocaleController _localeController = LocaleController();

  late bool _tourSeen = widget.cookieService.isTourSeen;

  void _toggleLanguage() {
    final isEnglish = appLocale.value.languageCode == 'en';
    _localeController.setLocale(isEnglish ? kDefaultLocale : kEnglishLocale);
  }

  void _endTour() {
    widget.cookieService.rememberTour();
    setState(() => _tourSeen = true);
  }

  Future<void> _logIn() async {
    if (await logIn(context, widget.cookieService) && mounted) {
      widget.onCompleted();
    }
  }

  void _goOnWithoutLogin() {
    widget.cookieService.skipLogin();
    widget.onCompleted();
  }

  Future<void> _useCookieFile() async {
    final imported = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CookieFileScreen(cookieService: widget.cookieService),
      ),
    );
    if (imported == true && mounted) widget.onCompleted();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).appTitle),
        actions: [
          TextButton.icon(
            onPressed: _toggleLanguage,
            icon: const Icon(Icons.language_rounded, size: 20),
            label: Text(appLocale.value.languageCode == 'en' ? 'EN' : 'TR'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _tourSeen ? _buildLogin() : Tour(onDone: _endTour),
    );
  }

  Widget _buildLogin() {
    final l10n = AppLocalizations.of(context);
    final hint = TextStyle(fontSize: 14, color: context.colors.muted);
    return PageBody(
      children: [
        const SizedBox(height: 16),
        Text(
          l10n.loginTitle,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 24),
        _Reason(
          icon: Icons.public_rounded,
          title: l10n.loginNotNeeded,
          body: l10n.loginNotNeededBody,
        ),
        const SizedBox(height: 18),
        _Reason(
          icon: Icons.lock_open_rounded,
          title: l10n.loginNeeded,
          body: l10n.loginNeededBody,
        ),
        const SizedBox(height: 36),
        SplitButton(
          onPressed: _logIn,
          icon: Icons.login_rounded,
          label: l10n.logIn,
        ),
        const SizedBox(height: 8),
        Text(l10n.logInSub, textAlign: TextAlign.center, style: hint),
        const SizedBox(height: 20),
        OutlinedButton(
          onPressed: _goOnWithoutLogin,
          child: Text(l10n.goOnWithoutLogin),
        ),
        const SizedBox(height: 8),
        Text(l10n.loginLater, textAlign: TextAlign.center, style: hint),
        const SizedBox(height: 20),
        TextButton(
          onPressed: _useCookieFile,
          child: Text(
            l10n.loginWithFile,
            textAlign: TextAlign.center,
            style: hint,
          ),
        ),
      ],
    );
  }
}

class _Reason extends StatelessWidget {
  const _Reason({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 28),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 4),
              Text(
                body,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.4,
                  color: context.colors.muted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
