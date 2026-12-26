import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'split_ring.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.actions = const [],
  });

  final IconData icon;
  final String title;
  final String body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SplitRing(
            value: 0.8,
            size: 116,
            working: true,
            child: Icon(icon, size: 52),
          ),
          const SizedBox(height: 22),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w500,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              color: context.colors.muted,
              height: 1.45,
            ),
          ),
          if (actions.isNotEmpty) const SizedBox(height: 20),
          for (final action in actions)
            Padding(padding: const EdgeInsets.only(bottom: 6), child: action),
        ],
      ),
    );
  }
}
