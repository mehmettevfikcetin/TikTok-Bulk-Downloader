import 'package:flutter/material.dart';

import '../../core/services/cookie_service.dart';
import '../../l10n/app_localizations.dart';
import '../common/messages.dart';
import '../common/split_ring.dart';

/// Opens the login window of TikTok and waits for the user to be done with it.
/// Returns whether they are logged in now.
Future<bool> logIn(BuildContext context, CookieService cookies) async {
  final l10n = AppLocalizations.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  // Nothing else can be done meanwhile, and a second window would not help.
  final waiting = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => AlertDialog(
      content: Row(
        children: [
          const SplitSpinner(size: 32),
          const SizedBox(width: 20),
          Expanded(child: Text(l10n.loginWindowOpen)),
        ],
      ),
    ),
  );
  navigator.push(waiting);
  var loggedIn = false;
  String? problem;
  try {
    loggedIn = await cookies.logIn();
  } on Exception catch (e) {
    debugPrint('logging in failed: $e');
    problem = l10n.loginFailed;
  }
  if (waiting.isActive) navigator.removeRoute(waiting);
  if (!context.mounted) return loggedIn;
  if (problem != null) {
    showProblem(context, problem);
  } else if (loggedIn) {
    showMessage(context, l10n.loggedIn);
  }
  return loggedIn;
}
