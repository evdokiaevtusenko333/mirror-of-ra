import 'package:flutter/material.dart';
import '../assets.dart';
import '../theme.dart';
import '../widgets/primary_button.dart';
import '../widgets/stat_card.dart';
import '../widgets/stone_card.dart';

/// M2 layout: hero sun disk on top, big centered PLAY CTA, BEST/LEVEL cards.
class MenuScreen extends StatefulWidget {
  final VoidCallback onPlay;
  final int bestGates;
  final int level;

  const MenuScreen({
    super.key,
    required this.onPlay,
    required this.bestGates,
    required this.level,
  });

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin;
  bool _muted = false;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    )..repeat();
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  Widget _rule(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppTheme.sun),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage(AppAssets.bgMenu),
            fit: BoxFit.cover,
          ),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x8C241811), Color(0xBF3D2B1F)],
            ),
          ),
          child: SafeArea(
            child: Stack(
              children: [
                // Sound toggle (decorative).
                Positioned(
                  top: 8,
                  right: 12,
                  child: IconButton(
                    onPressed: () => setState(() => _muted = !_muted),
                    icon: Icon(
                      _muted ? Icons.volume_off : Icons.volume_up,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 40, 24, 28),
                  child: Column(
                    children: [
                      // Hero disk.
                      Container(
                        margin: const EdgeInsets.only(top: 20),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.sun.withValues(alpha: 0.4),
                              blurRadius: 34,
                            ),
                          ],
                        ),
                        child: RotationTransition(
                          turns: _spin,
                          child: Image.asset(
                            AppAssets.iconSun,
                            width: 96,
                            height: 96,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Book of Scarab',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2,
                          color: AppTheme.textPrimary,
                          shadows: [
                            Shadow(
                              color: AppTheme.sun.withValues(alpha: 0.7),
                              blurRadius: 16,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'TEMPLE OF LIGHT PUZZLES',
                        style: TextStyle(
                          fontSize: 12,
                          letterSpacing: 3,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.gold,
                        ),
                      ),
                      const SizedBox(height: 24),
                      StoneCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _rule(Icons.wb_sunny, 'ROUTE THE SUN RAY'),
                            _rule(
                              Icons.auto_awesome,
                              'HIT SCARAB · OBELISK · CRYSTAL',
                            ),
                            _rule(Icons.dangerous, 'AVOID CURSED TILES'),
                          ],
                        ),
                      ),
                      const Spacer(),
                      PrimaryButton(label: 'PLAY', onTap: widget.onPlay),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          StatCard(
                            value: '${widget.bestGates}',
                            label: 'best gates',
                            valueColor: AppTheme.turquoise,
                          ),
                          const SizedBox(width: 16),
                          StatCard(
                            value: '${widget.level}',
                            label: 'level',
                            valueColor: AppTheme.gold,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
