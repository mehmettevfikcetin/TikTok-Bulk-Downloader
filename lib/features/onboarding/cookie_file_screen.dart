import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/cookie_service.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../common/messages.dart';
import '../common/page_body.dart';
import '../common/split_button.dart';

/// The way to bring a login over from the user's own browser, for those whose
/// login window does not work. Closes with true once that is done.
class CookieFileScreen extends StatefulWidget {
  const CookieFileScreen({super.key, required this.cookieService});

  final CookieService cookieService;

  @override
  State<CookieFileScreen> createState() => _CookieFileScreenState();
}

class _CookieFileScreenState extends State<CookieFileScreen> {
  static const _chromeUrl =
      'https://chromewebstore.google.com/search/Get%20cookies.txt%20LOCALLY';
  static const _firefoxUrl =
      'https://addons.mozilla.org/en-US/firefox/addon/cookies-txt/';

  bool _importing = false;

  Future<void> _open(String url) async {
    final ok = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (ok || !mounted) return;
    showProblem(context, AppLocalizations.of(context).couldNotOpenUrl(url));
  }

  Future<void> _import() async {
    setState(() => _importing = true);
    try {
      final ok = await widget.cookieService.importCookieFile();
      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pop(true);
      } else {
        showMessage(context, AppLocalizations.of(context).noFileSelected);
      }
    } catch (e) {
      if (!mounted) return;
      showProblem(
          context, AppLocalizations.of(context).importFailed(e.toString()));
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('cookies.txt')),
      body: PageBody(
        children: [
          _Instruction(
            number: 1,
            title: l10n.onboardingStep1Title,
            description: l10n.onboardingStep1Body,
            action: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton(
                  onPressed: () => _open(_chromeUrl),
                  child: Text(l10n.openChromeStore),
                ),
                OutlinedButton(
                  onPressed: () => _open(_firefoxUrl),
                  child: Text(l10n.openAddonPage),
                ),
              ],
            ),
          ),
          _Instruction(
            number: 2,
            title: l10n.onboardingStep2Title,
            description: l10n.onboardingStep2Body,
          ),
          _Instruction(
            number: 3,
            title: l10n.onboardingStep3Title,
            description: l10n.onboardingStep3Body,
          ),
          SplitButton(
            onPressed: _importing ? null : _import,
            icon: Icons.file_open_outlined,
            label: _importing ? l10n.importing : l10n.importCookieFile,
          ),
        ],
      ),
    );
  }
}

class _Instruction extends StatelessWidget {
  const _Instruction({
    required this.number,
    required this.title,
    required this.description,
    this.action,
  });

  final int number;
  final String title;
  final String description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$number',
            style: const TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.5,
                    color: context.colors.muted,
                  ),
                ),
                if (action != null) ...[const SizedBox(height: 14), action!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
