import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import '../theme/jamap_tokens.dart';

/// Animacion vectorial fluida con Lottie (+2 pts) para estados de carga,
/// lista vacia o procesamiento del asistente IA.
class WaterLottieIndicator extends StatelessWidget {
  final double size;
  final String? label;
  final bool repeat;

  const WaterLottieIndicator({
    super.key,
    this.size = 86,
    this.label,
    this.repeat = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: Lottie.asset(
            'assets/animations/water_pulse.json',
            repeat: repeat,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Center(
              child: CircularProgressIndicator(
                color: JaMapTokens.aquaAccent,
                strokeWidth: 2.5,
              ),
            ),
          ),
        ),
        if (label != null) ...[
          const SizedBox(height: 8),
          Text(
            label!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'monospace',
              color: JaMapTokens.onSurfaceVariant,
              fontSize: 12.5,
            ),
          ),
        ],
      ],
    );
  }
}
