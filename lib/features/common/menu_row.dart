import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// One thing to choose in the menu of a [MenuRow].
class MenuChoice {
  const MenuChoice({
    required this.title,
    required this.onChosen,
    this.icon,
    this.details = '',
    this.chosen = false,
  });

  final String title;
  final String details;
  final VoidCallback onChosen;

  /// None for one of several answers to the same question.
  final IconData? icon;

  /// Whether it is what is in use now.
  final bool chosen;
}

/// Shows what is chosen, and opens a menu with everything else.
class MenuRow extends StatelessWidget {
  const MenuRow({
    super.key,
    required this.icon,
    required this.label,
    required this.choices,
    this.tooltip,
    this.buttonKey,
  });

  final IconData icon;
  final String label;
  final String? tooltip;

  /// Groups of choices, with a line in between.
  final List<List<MenuChoice>> choices;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return LayoutBuilder(
      builder: (_, area) => MenuAnchor(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(colors.raised),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: colors.line),
            ),
          ),
        ),
        menuChildren: [
          for (final (i, group) in choices.indexed) ...[
            if (i > 0) Divider(height: 9, color: colors.line),
            for (final choice in group)
              _buildChoice(colors, choice, area.maxWidth),
          ],
        ],
        builder: (_, menu, _) => _buildButton(colors, menu),
      ),
    );
  }

  Widget _buildButton(AppColors colors, MenuController menu) {
    final button = InkWell(
      key: buttonKey,
      borderRadius: BorderRadius.circular(12),
      onTap: () => menu.isOpen ? menu.close() : menu.open(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 20, color: colors.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15),
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.expand_more_rounded, size: 20, color: colors.muted),
          ],
        ),
      ),
    );
    return tooltip == null
        ? button
        : Tooltip(
            message: tooltip,
            waitDuration: const Duration(milliseconds: 500),
            child: button,
          );
  }

  static Widget _buildChoice(AppColors colors, MenuChoice choice, double width) {
    return MenuItemButton(
      onPressed: choice.onChosen,
      leadingIcon: choice.chosen
          ? Icon(Icons.check_rounded, size: 20, color: colors.cyan)
          : Icon(choice.icon, size: 20, color: colors.muted),
      child: SizedBox(
        width: (width - 72).clamp(160, 320),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                choice.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                  color: colors.text,
                ),
              ),
              if (choice.details.isNotEmpty)
                Text(
                  choice.details,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w400,
                    color: colors.muted,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
