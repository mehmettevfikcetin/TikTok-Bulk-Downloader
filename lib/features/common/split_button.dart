import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/motion.dart';

/// The one main action of a screen. A cyan and a red layer show at its sides;
/// pressing it pushes them together.
class SplitButton extends StatefulWidget {
  const SplitButton({
    super.key,
    required this.onPressed,
    required this.icon,
    required this.label,
  });

  final VoidCallback? onPressed;
  final IconData icon;
  final String label;

  @override
  State<SplitButton> createState() => _SplitButtonState();
}

class _SplitButtonState extends State<SplitButton> {
  static const _shift = 4.0;

  final WidgetStatesController _states = WidgetStatesController();

  @override
  void initState() {
    super.initState();
    _states.addListener(_onStates);
  }

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  void _onStates() {
    // The button also reports a change while it is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) {
    final together = widget.onPressed == null ||
        _states.value.contains(WidgetState.pressed);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _shift),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: together ? 0 : _shift),
        duration: motion(context, 140),
        curve: Curves.easeOut,
        builder: (context, shift, button) => Stack(
          clipBehavior: Clip.none,
          fit: StackFit.passthrough,
          children: [
            if (shift > 0) ...[
              _layer(AppColors.layerCyan, -shift),
              _layer(AppColors.layerRed, shift),
            ],
            button!,
          ],
        ),
        child: FilledButton(
          statesController: _states,
          onPressed: widget.onPressed,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon, size: 22),
              const SizedBox(width: 10),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(widget.label, maxLines: 1),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _layer(Color color, double shift) => Positioned(
        left: shift,
        right: -shift,
        top: 0,
        bottom: 0,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
}
