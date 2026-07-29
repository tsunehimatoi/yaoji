import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

class MoonTextureDisc extends StatelessWidget {
  const MoonTextureDisc({
    super.key,
    required this.phaseAngle,
    this.cacheWidth = 240,
    this.shadowStrength = 0.78,
  });

  final double phaseAngle;
  final int cacheWidth;
  final double shadowStrength;

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      clipBehavior: Clip.antiAliasWithSaveLayer,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Color(0xFF101820)),
          Transform.scale(
            scale: 1.18,
            child: Image.asset(
              'assets/moon/moon_lro_full_1024.jpg',
              fit: BoxFit.cover,
              cacheWidth: cacheWidth,
              filterQuality: FilterQuality.high,
              errorBuilder: (context, error, stackTrace) =>
                  const ColoredBox(color: Color(0xFFC1CCD2)),
            ),
          ),
          CustomPaint(
            painter: _MoonSphereShadePainter(
              phaseAngle,
              shadowStrength: shadowStrength,
            ),
          ),
        ],
      ),
    );
  }
}

class _MoonSphereShadePainter extends CustomPainter {
  const _MoonSphereShadePainter(this.phase, {required this.shadowStrength});

  final double phase;
  final double shadowStrength;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final divisions = size.shortestSide < 28 ? 36 : 64;
    final positions = <Offset>[];
    final colors = <Color>[];
    final indices = <int>[];
    final sunX = math.sin(phase);
    final sunZ = -math.cos(phase);

    for (var row = 0; row <= divisions; row++) {
      final y = size.height * row / divisions;
      final normalY = (y - center.dy) / radius;
      for (var column = 0; column <= divisions; column++) {
        final x = size.width * column / divisions;
        final normalX = (x - center.dx) / radius;
        final radialSquared = normalX * normalX + normalY * normalY;
        final normalZ = math.sqrt(math.max(0, 1 - radialSquared));
        final lambert = math.max(0, normalX * sunX + normalZ * sunZ);
        final softenedLight = math.pow(lambert, 0.38).toDouble();
        final shadowAlpha = (shadowStrength * (1 - softenedLight)).clamp(
          0.0,
          shadowStrength,
        );
        positions.add(Offset(x, y));
        colors.add(Color.fromARGB((shadowAlpha * 255).round(), 5, 11, 17));
      }
    }

    final stride = divisions + 1;
    for (var row = 0; row < divisions; row++) {
      for (var column = 0; column < divisions; column++) {
        final topLeft = row * stride + column;
        final topRight = topLeft + 1;
        final bottomLeft = topLeft + stride;
        final bottomRight = bottomLeft + 1;
        indices.addAll([
          topLeft,
          bottomLeft,
          topRight,
          topRight,
          bottomLeft,
          bottomRight,
        ]);
      }
    }

    canvas.drawVertices(
      ui.Vertices(
        ui.VertexMode.triangles,
        positions,
        colors: colors,
        indices: indices,
      ),
      BlendMode.srcOver,
      Paint(),
    );
  }

  @override
  bool shouldRepaint(_MoonSphereShadePainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.shadowStrength != shadowStrength;
}
