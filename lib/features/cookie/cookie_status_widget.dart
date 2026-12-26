import 'package:flutter/material.dart';

import '../../core/services/cookie_service.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';

class CookieStatusWidget extends StatelessWidget {
  const CookieStatusWidget({
    super.key,
    required this.status,
    this.ageDays,
    this.onTap,
    this.compact = false,
  });

  final CookieStatus status;
  final int? ageDays;
  final VoidCallback? onTap;

  /// When true, render as a small icon-only chip suitable for an AppBar.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final (icon, color, label) = _present(l10n, colors);
    if (compact) {
      return IconButton(
        tooltip: label,
        onPressed: onTap,
        icon: Stack(
          alignment: Alignment.center,
          children: [
            const Icon(Icons.account_circle_outlined),
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.background, width: 2),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }

  (IconData, Color, String) _present(AppLocalizations l10n, AppColors colors) {
    // "0 days" says nothing.
    final ageDays = this.ageDays == 0 ? null : this.ageDays;
    switch (status) {
      case CookieStatus.valid:
        return (
          Icons.check_circle_rounded,
          colors.cyan,
          ageDays == null ? l10n.cookiesOkNoAge : l10n.cookiesOkWithAge(ageDays),
        );
      case CookieStatus.aging:
        return (
          Icons.schedule_rounded,
          colors.amber,
          ageDays == null
              ? l10n.cookiesAgingNoAge
              : l10n.cookiesAgingWithAge(ageDays),
        );
      case CookieStatus.expired:
        return (
          Icons.error_rounded,
          colors.red,
          ageDays == null
              ? l10n.cookiesExpiredNoAge
              : l10n.cookiesExpiredWithAge(ageDays),
        );
      case CookieStatus.missing:
        return (
          Icons.account_circle_outlined,
          colors.muted,
          l10n.noCookiesImported,
        );
    }
  }
}
