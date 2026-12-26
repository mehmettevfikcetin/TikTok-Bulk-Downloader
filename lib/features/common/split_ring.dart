import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/motion.dart';

/// A progress ring out of two layers, a cyan and a red one, that are apart while
/// [working] and become one when it is over.
class SplitRing extends StatelessWidget {
  const SplitRing({
    super.key,
    required this.value,
    required this.size,
    this.working = false,
    this.child,
  });

  /// From 0 to 1.
  final double value;
  final double size;
  final bool working;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final duration = motion(context, 500);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: working ? 1 : 0),
      duration: duration,
      curve: Curves.easeOutBack,
      builder: (context, apart, child) => TweenAnimationBuilder<double>(
        tween: Tween(end: value.clamp(0, 1)),
        duration: duration,
        curve: Curves.easeOutCubic,
        builder: (context, shown, child) => CustomPaint(
          painter: _RingPainter(
            colors: context.colors,
            cyanSweep: shown,
            redSweep: shown,
            apart: apart,
          ),
          child: child,
        ),
        child: child,
      ),
      child: SizedBox.square(
        dimension: size,
        child: child == null ? null : Center(child: child),
      ),
    );
  }
}

/// The same ring when there is no telling how long it takes: the layers chase
/// each other.
class SplitSpinner extends StatefulWidget {
  const SplitSpinner({super.key, required this.size, this.child});

  final double size;
  final Widget? child;

  @override
  State<SplitSpinner> createState() => _SplitSpinnerState();
}

class _SplitSpinnerState extends State<SplitSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turns = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _turns.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _turns,
      builder: (context, child) {
        final t = _turns.value;
        return CustomPaint(
          painter: _RingPainter(
            colors: context.colors,
            cyanStart: t,
            redStart: 0.5 + t + 0.18 * math.sin(2 * math.pi * t),
            cyanSweep: 0.3,
            redSweep: 0.3,
            apart: 0.4,
          ),
          child: child,
        );
      },
      child: SizedBox.square(
        dimension: widget.size,
        child: widget.child == null ? null : Center(child: widget.child),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.colors,
    required this.cyanSweep,
    required this.redSweep,
    required this.apart,
    this.cyanStart = 0,
    this.redStart = 0,
  });

  final AppColors colors;

  /// All in turns, beginning at the top.
  final double cyanStart;
  final double redStart;
  final double cyanSweep;
  final double redSweep;

  /// How far the layers are from each other: 0 is on top of each other.
  final double apart;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.shortestSide * 0.09;
    final shift = Offset(stroke * 0.45 * apart, 0);
    final circle = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (size.shortestSide - stroke * 1.9) / 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(circle, 0, 2 * math.pi, false, paint..color = colors.line);

    void layer(Color color, Offset by, double start, double sweep) {
      if (sweep <= 0) return;
      canvas.drawArc(
        circle.shift(by),
        2 * math.pi * (start - 0.25),
        2 * math.pi * sweep,
        false,
        paint..color = color,
      );
    }

    if (apart == 0) {
      layer(colors.text, Offset.zero, cyanStart, cyanSweep);
      return;
    }
    layer(AppColors.layerCyan, -shift, cyanStart, cyanSweep);
    paint.blendMode = colors.layerBlend;
    layer(AppColors.layerRed, shift, redStart, redSweep);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.colors != colors ||
      old.cyanStart != cyanStart ||
      old.redStart != redStart ||
      old.cyanSweep != cyanSweep ||
      old.redSweep != redSweep ||
      old.apart != apart;
}
