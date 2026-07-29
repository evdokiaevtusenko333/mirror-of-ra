import 'package:flutter/material.dart';

import 'screens/game_over_screen.dart';
import 'screens/game_screen.dart';
import 'screens/loader_screen.dart';
import 'screens/menu_screen.dart';

enum Screen { loader, menu, game, gameover }

/// The local game root. AppFlowScreen keeps this widget mounted for the entire
/// process lifetime, even while a web surface is painted above it.
class RootView extends StatefulWidget {
  const RootView({super.key});

  @override
  State<RootView> createState() => _RootViewState();
}

class _RootViewState extends State<RootView> {
  Screen _screen = Screen.loader;

  int _bestGates = 0;
  int _level = 1;
  bool _lastWin = false;
  int _lastGates = 0;
  int _lastTime = 0;
  int _lastWrong = 0;

  void _go(Screen screen) => setState(() => _screen = screen);

  void _onGameOver(bool win, int gates, int timeLeft, int wrong) {
    setState(() {
      _lastWin = win;
      _lastGates = gates;
      _lastTime = timeLeft;
      _lastWrong = wrong;
      if (gates > _bestGates) {
        _bestGates = gates;
      }
      if (win) {
        _level++;
      }
      _screen = Screen.gameover;
    });
  }

  Widget _current() {
    switch (_screen) {
      case Screen.loader:
        return LoaderScreen(
          key: const ValueKey('loader'),
          onDone: () => _go(Screen.menu),
        );
      case Screen.menu:
        return MenuScreen(
          key: const ValueKey('menu'),
          bestGates: _bestGates,
          level: _level,
          onPlay: () => _go(Screen.game),
        );
      case Screen.game:
        return GameScreen(
          key: const ValueKey('game'),
          startLevel: _level - 1,
          onBack: () => _go(Screen.menu),
          onGameOver: _onGameOver,
        );
      case Screen.gameover:
        return GameOverScreen(
          key: const ValueKey('gameover'),
          win: _lastWin,
          gates: _lastGates,
          timeLeft: _lastTime,
          wrong: _lastWrong,
          onPlayAgain: () => _go(Screen.game),
          onMenu: () => _go(Screen.menu),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 380),
      child: _current(),
    );
  }
}
