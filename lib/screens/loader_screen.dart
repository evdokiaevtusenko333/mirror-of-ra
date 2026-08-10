import 'dart:async';
import 'package:flutter/material.dart';
import '../assets.dart';
import '../game/game_config.dart';
import '../theme.dart';

/// Splash: EXACTLY 8000ms, switched via a wall-clock Timer (not an animation
/// completion listener — animator_duration_scale can be 0 on CI). Visually
/// distinct from Menu: near-black stone gradient, no PLAY CTA.
class LoaderScreen extends StatefulWidget {
  final VoidCallback onDone;
  const LoaderScreen({super.key, required this.onDone});

  @override
  State<LoaderScreen> createState() => _LoaderScreenState();
}

class _LoaderScreenState extends State<LoaderScreen>
    with TickerProviderStateMixin {
  late final AnimationController _enter;
  late final AnimationController _spin;
  late final AnimationController _progress;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
    _progress = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: GameConfig.loaderDurationMs),
    )..forward();

    _timer = Timer(
      const Duration(milliseconds: GameConfig.loaderDurationMs),
      widget.onDone,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _enter.dispose();
    _spin.dispose();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Dark temple background.
          Image.asset(AppAssets.bgLoader, fit: BoxFit.cover),
          // Near-opaque, COOL near-black overlay so Loader is a distinct
          // brand-card screen, not a duplicate of the warm bright Menu
          // (rule #14). Different hue + far lower luminance => pHash separates.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFA05060B),
                  Color(0xFC0A1018),
                  Color(0xFF010203),
                ],
              ),
            ),
            child: SizedBox.expand(),
          ),
          // Static light motes.
          ..._motes(),
          Center(
            child: FadeTransition(
              opacity: _enter,
              child: ScaleTransition(
                scale: CurvedAnimation(
                  parent: _enter,
                  curve: Curves.elasticOut,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 200,
                      height: 200,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppTheme.stone,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppTheme.gold, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.sun.withValues(alpha: 0.35),
                            blurRadius: 40,
                          ),
                        ],
                      ),
                      child: RotationTransition(
                        turns: _spin,
                        child: Image.asset(
                          AppAssets.iconSun,
                          width: 120,
                          height: 120,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Book of Scarab',
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 3,
                        color: AppTheme.textPrimary,
                        shadows: [
                          Shadow(
                            color: AppTheme.sun.withValues(alpha: 0.8),
                            blurRadius: 18,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'GUIDE THE ETERNAL LIGHT',
                      style: TextStyle(
                        fontSize: 13,
                        letterSpacing: 4,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.gold.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Progress bar.
          Positioned(
            bottom: 80,
            left: 0,
            right: 0,
            child: Column(
              children: [
                SizedBox(
                  width: 180,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: AnimatedBuilder(
                      animation: _progress,
                      builder: (context, _) => LinearProgressIndicator(
                        value: _progress.value,
                        minHeight: 4,
                        backgroundColor: AppTheme.bgDeep,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppTheme.sun,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'LOADING…',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 3,
                    color: AppTheme.textPrimary.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _motes() {
    const spots = [
      [40.0, 120.0, 0.25],
      [300.0, 80.0, 0.2],
      [80.0, 400.0, 0.18],
      [260.0, 520.0, 0.3],
      [160.0, 260.0, 0.15],
      [320.0, 620.0, 0.22],
    ];
    return spots
        .map(
          (s) => Positioned(
            left: s[0],
            top: s[1],
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.sun.withValues(alpha: s[2]),
              ),
            ),
          ),
        )
        .toList();
  }
}
