import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Ola gradiente 100% ASCII reutilizable (misma firma visual del Login)
/// para transiciones suaves al cambiar entre pestañas en HomeShellScreen.
class WaterWaveTransitionPainter extends CustomPainter {
  final double progress;
  final bool isLight;

  const WaterWaveTransitionPainter({
    required this.progress,
    this.isLight = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final eased = Curves.easeInOutCubic.transform(progress);
    final waveY = size.height * (eased * 1.28 - 0.10);
    final fade = (1.0 - ((progress - 0.68) / 0.32).clamp(0.0, 1.0));
    if (fade <= 0.01) return;

    const cellW = 11.0;
    const cellH = 15.0;
    final cols = (size.width / cellW).ceil();
    final rows = (size.height / cellH).ceil();

    // Velo suave debajo de la cresta
    final maskPath = Path()..moveTo(0, size.height);
    for (double x = 0; x <= size.width; x += 12) {
      maskPath.lineTo(x, _crestAt(x, size.width, waveY));
    }
    maskPath
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      maskPath,
      Paint()
        ..color = (isLight ? const Color(0xFFE6F6F4) : const Color(0xFF061010))
            .withValues(alpha: 0.90 * fade),
    );

    const style = TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: ['Menlo', 'Courier New'],
      fontSize: 12,
      height: 1.0,
      fontWeight: FontWeight.w600,
    );
    final cache = <String, TextPainter>{};

    TextPainter glyph(String ch, Color color) {
      final key = '${ch}_${color.toARGB32()}';
      return cache.putIfAbsent(key, () {
        return TextPainter(
          text: TextSpan(text: ch, style: style.copyWith(color: color)),
          textDirection: TextDirection.ltr,
        )..layout();
      });
    }

    final cFoam = (isLight ? const Color(0xFF0D9488) : const Color(0xFFA5F3FC))
        .withValues(alpha: 0.92 * fade);
    final cCrest = (isLight ? const Color(0xFF0F766E) : const Color(0xFF5EEAD4))
        .withValues(alpha: 0.88 * fade);
    final cShallow =
        (isLight ? const Color(0xFF14B8A6) : const Color(0xFF14B8A6))
            .withValues(alpha: 0.72 * fade);
    final cMid = (isLight ? const Color(0xFF0E7490) : const Color(0xFF0E7490))
        .withValues(alpha: 0.58 * fade);
    final cDeep = (isLight ? const Color(0xFF5EEAD4) : const Color(0xFF164E63))
        .withValues(alpha: 0.45 * fade);

    for (int c = 0; c < cols; c++) {
      final x = c * cellW;
      final crestY = _crestAt(x, size.width, waveY);
      final startRow = ((crestY - cellH) / cellH).floor().clamp(0, rows - 1);
      final maxRow = math.min(rows, startRow + 9);

      for (int r = startRow; r < maxRow; r++) {
        final y = r * cellH;
        final dy = y - crestY;

        String ch;
        Color color;
        if (dy < -2) {
          if ((c + (progress * 20).floor()) % 5 != 0) continue;
          ch = c.isEven ? '°' : '*';
          color = cFoam;
        } else if (dy < 16) {
          ch = (c + r).isEven ? '~' : '^';
          color = cCrest;
        } else if (dy < 42) {
          ch = (c % 3 == 0) ? '≈' : '~';
          color = cShallow;
        } else if (dy < 80) {
          ch = ((c + r) % 2 == 0) ? '=' : '-';
          color = cMid;
        } else {
          if ((c + r) % 2 != 0) continue;
          ch = ':';
          color = cDeep;
        }

        glyph(ch, color).paint(canvas, Offset(x, y));
      }
    }
  }

  double _crestAt(double x, double width, double waveY) {
    final nx = x / width;
    return waveY +
        math.sin(nx * math.pi * 2.5 + progress * 9.0) * 14 +
        math.cos(nx * math.pi * 4.0 - progress * 5.5) * 5;
  }

  @override
  bool shouldRepaint(covariant WaterWaveTransitionPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.isLight != isLight;
}
