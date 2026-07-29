import 'package:flutter/material.dart';
import '../game/game_config.dart';
import '../theme.dart';
import '../widgets/primary_button.dart';
import '../widgets/secondary_button.dart';
import '../widgets/stat_card.dart';

/// Result screen. Reached on win (5 gates) or lose (7 wrong / charge 0 / time).
class GameOverScreen extends StatelessWidget {
  final bool win;
  final int gates;
  final int timeLeft;
  final int wrong;
  final VoidCallback onPlayAgain;
  final VoidCallback onMenu;

  const GameOverScreen({
    super.key,
    required this.win,
    required this.gates,
    required this.timeLeft,
    required this.wrong,
    required this.onPlayAgain,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[];
    if (gates > 0) {
      cards.add(StatCard(
        value: '$gates/${GameConfig.targetGates}',
        label: 'gates',
        valueColor: AppTheme.turquoise,
      ));
    }
    if (timeLeft > 0) {
      cards.add(StatCard(
        value: '${timeLeft}s',
        label: 'time',
        valueColor: AppTheme.gold,
      ));
    }
    if (wrong > 0) {
      cards.add(StatCard(
        value: '$wrong',
        label: 'wrong',
        valueColor: AppTheme.danger,
      ));
    }
    // Guarantee at least two pills so the row never looks orphaned.
    while (cards.length < 2) {
      cards.add(StatCard(
        value: '$gates',
        label: 'score',
        valueColor: AppTheme.turquoise,
      ));
    }

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1F150E), Color(0xFF3D2B1F)],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              if (win) ..._sparks(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      win ? Icons.wb_sunny : Icons.dark_mode,
                      size: 72,
                      color: win ? AppTheme.sun : AppTheme.danger,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      win ? 'LIGHT RESTORED!' : 'DARKNESS FALLS',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                        color: win ? AppTheme.sun : AppTheme.danger,
                        shadows: [
                          Shadow(
                            color: (win ? AppTheme.sun : AppTheme.danger)
                                .withValues(alpha: 0.6),
                            blurRadius: 18,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      win
                          ? 'The temple of Ra awakens.'
                          : 'The sacred ray has faded.',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppTheme.textPrimary.withValues(alpha: 0.8),
                      ),
                    ),
                    const SizedBox(height: 32),
                    Wrap(
                      spacing: 16,
                      runSpacing: 12,
                      alignment: WrapAlignment.center,
                      children: cards,
                    ),
                    const SizedBox(height: 40),
                    PrimaryButton(
                      label: 'PLAY AGAIN',
                      icon: Icons.replay,
                      onTap: onPlayAgain,
                    ),
                    const SizedBox(height: 16),
                    SecondaryButton(
                      label: 'MENU',
                      icon: Icons.home,
                      onTap: onMenu,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _sparks() {
    const spots = [
      [40.0, 100.0],
      [320.0, 140.0],
      [80.0, 300.0],
      [300.0, 360.0],
      [180.0, 60.0],
      [230.0, 460.0],
    ];
    return spots
        .map((s) => Positioned(
              left: s[0],
              top: s[1],
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.sun.withValues(alpha: 0.5),
                ),
              ),
            ))
        .toList();
  }
}
