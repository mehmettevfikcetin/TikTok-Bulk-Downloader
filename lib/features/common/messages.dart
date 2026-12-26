import 'package:flutter/material.dart';

import '../../core/services/device_service.dart';
import '../../core/theme/app_colors.dart';

/// Tells the user something at the bottom of the screen.
void showMessage(BuildContext context, String message) =>
    _show(context, message);

/// The same for something that did not work, with a way to help it.
void showProblem(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
}) {
  playCue(Cue.problem);
  _show(
    context,
    message,
    background: AppColors.problem,
    foreground: Colors.white,
    seconds: onAction == null ? 6 : 10,
    action: onAction == null
        ? null
        : SnackBarAction(
            label: actionLabel!,
            textColor: Colors.white,
            onPressed: onAction,
          ),
  );
}

void _show(
  BuildContext context,
  String message, {
  Color? background,
  Color? foreground,
  int seconds = 4,
  SnackBarAction? action,
}) {
  final width = MediaQuery.sizeOf(context).width;
  ScaffoldMessenger.of(context)
    // The newest is what matters: do not make it wait for the others.
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: background,
        duration: Duration(seconds: seconds),
        // An action would otherwise keep it there for good.
        persist: false,
        behavior: SnackBarBehavior.floating,
        // On a wide screen the buttons are on the left.
        margin: EdgeInsets.fromLTRB(width > 640 ? width - 456 : 16, 0, 16, 16),
        content: Text(message, style: TextStyle(color: foreground)),
        action: action,
      ),
    );
}
