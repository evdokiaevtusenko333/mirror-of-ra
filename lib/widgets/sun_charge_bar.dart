import 'package:flutter/material.dart';
import '../theme.dart';

/// Animated horizontal sun-charge bar. Every mirror rotation drains it.
class SunChargeBar extends StatelessWidget {
  final int value;
  final int max;

  const SunChargeBar({super.key, required this.value, required this.max});

  @override
  Widget build(BuildContext context) {
    final ratio = (max == 0) ? 0.0 : (value / max).clamp(0.0, 1.0);
    return Row(
      children: [
        const Icon(Icons.wb_sunny, size: 20, color: AppTheme.sun),
        const SizedBox(width: 8),
        const Text(
          'SUN CHARGE',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            color: AppTheme.textSecondary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            height: 14,
            decoration: BoxDecoration(
              color: AppTheme.bgDeep,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.gold.withValues(alpha: 0.3)),
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: ratio, end: ratio),
                duration: const Duration(milliseconds: 300),
                builder: (context, t, _) => FractionallySizedBox(
                  widthFactor: t == 0 ? 0.001 : t,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: AppTheme.goldGradient,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          '$value/$max',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: AppTheme.textPrimary,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
