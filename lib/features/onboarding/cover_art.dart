import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Drawn covers for the exercise, where there are no videos yet.
class CoverArt extends StatelessWidget {
  const CoverArt(this.scene, {super.key, this.grey = false});

  static const count = 6;

  final int scene;
  final bool grey;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _Scene(scene % count, grey), size: Size.infinite);
}

class _Scene extends CustomPainter {
  const _Scene(this.scene, this.grey);

  final int scene;
  final bool grey;

  Paint _paint(int rgb) {
    final color = Color(0xFF000000 | rgb);
    if (!grey) return Paint()..color = color;
    final light = (color.computeLuminance() * 0.75 + 0.08).clamp(0.0, 1.0);
    final value = (math.sqrt(light) * 255).round();
    return Paint()..color = Color.fromARGB(255, value, value, value);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    void fill(int rgb) => canvas.drawRect(Offset.zero & size, _paint(rgb));
    void disc(double x, double y, double r, int rgb) =>
        canvas.drawCircle(Offset(w * x, h * y), w * r, _paint(rgb));
    void shape(List<(double, double)> points, int rgb) => canvas.drawPath(
          Path()
            ..addPolygon(
                [for (final (x, y) in points) Offset(w * x, h * y)], true),
          _paint(rgb),
        );
    void block(double left, double top, double right, int rgb) => canvas
        .drawRect(Rect.fromLTRB(w * left, h * top, w * right, h), _paint(rgb));

    /// A wave across the picture, filled down to its lower end.
    void wave(double y, double height, double turns, int rgb) {
      final path = Path()..moveTo(0, h);
      for (var i = 0; i <= 24; i++) {
        final x = i / 24;
        path.lineTo(
            w * x, h * (y + height * math.sin((x + turns) * 2 * math.pi)));
      }
      canvas.drawPath(path..lineTo(w, h), _paint(rgb));
    }

    canvas.clipRect(Offset.zero & size);
    switch (scene) {
      case 0: // Sunset by the sea.
        fill(0xFF8A5C);
        disc(0.5, 0.46, 0.27, 0xFFE28A);
        wave(0.56, 0.018, 0, 0x2A6F97);
        wave(0.68, 0.022, 0.4, 0x1D4E77);
        wave(0.82, 0.026, 0.1, 0x12324F);
      case 1: // A cat.
        fill(0x8FD3C8);
        shape([(0.22, 0.22), (0.24, 0.52), (0.5, 0.36)], 0x3B2E4A);
        shape([(0.78, 0.22), (0.76, 0.52), (0.5, 0.36)], 0x3B2E4A);
        disc(0.5, 0.52, 0.32, 0x3B2E4A);
        disc(0.38, 0.49, 0.065, 0xFFE28A);
        disc(0.62, 0.49, 0.065, 0xFFE28A);
        disc(0.38, 0.49, 0.03, 0x14101C);
        disc(0.62, 0.49, 0.03, 0x14101C);
        shape([(0.46, 0.565), (0.54, 0.565), (0.5, 0.6)], 0xFF9DB0);
        disc(0.5, 1.05, 0.42, 0x3B2E4A);
      case 2: // Mountains.
        fill(0xB9C6FF);
        disc(0.74, 0.22, 0.11, 0xFFFFFF);
        shape([(-0.2, 1), (0.34, 0.3), (0.9, 1)], 0x6B7BD6);
        shape([(0.34, 0.3), (0.227, 0.446), (0.33, 0.42), (0.457, 0.446)],
            0xFFFFFF);
        shape([(0.2, 1), (0.76, 0.46), (1.3, 1)], 0x3C4691);
        wave(0.86, 0.02, 0.2, 0x232A5C);
      case 3: // A city at night.
        fill(0x2B1B54);
        disc(0.26, 0.2, 0.1, 0xFFF3C4);
        block(0.04, 0.5, 0.3, 0x5B3FA0);
        block(0.36, 0.34, 0.62, 0x7C56CF);
        block(0.68, 0.46, 0.96, 0x5B3FA0);
        for (final (x, y) in const [
          (0.1, 0.56), (0.2, 0.66), (0.42, 0.42), (0.52, 0.42), //
          (0.42, 0.54), (0.52, 0.66), (0.75, 0.54), (0.85, 0.66),
        ]) {
          canvas.drawRect(
              Rect.fromLTWH(w * x, h * y, w * 0.05, h * 0.045),
              _paint(0xFFE28A));
        }
      case 4: // A plant.
        fill(0xFFD6DE);
        for (final (angle, rgb) in const [
          (-0.95, 0x2F9E6E), (0.95, 0x2F9E6E), //
          (-0.45, 0x42C089), (0.45, 0x42C089), (0.0, 0x2F9E6E),
        ]) {
          canvas
            ..save()
            ..translate(w * 0.5, h * 0.68)
            ..rotate(angle)
            ..drawOval(
                Rect.fromLTRB(-w * 0.08, -h * 0.42, w * 0.08, 0), _paint(rgb))
            ..restore();
        }
        shape([(0.3, 0.66), (0.7, 0.66), (0.63, 0.88), (0.37, 0.88)], 0xE0567A);
      default: // A record.
        fill(0xFFC93C);
        disc(0.5, 0.46, 0.4, 0x1B1B24);
        disc(0.5, 0.46, 0.33, 0x2C2C39);
        disc(0.5, 0.46, 0.26, 0x1B1B24);
        disc(0.5, 0.46, 0.15, 0xFE2C55);
        disc(0.5, 0.46, 0.03, 0xFFC93C);
    }
  }

  @override
  bool shouldRepaint(_Scene old) => old.scene != scene || old.grey != grey;
}
