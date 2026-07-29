import 'package:flutter/material.dart';
import 'theme.dart';
import 'screens/loader_screen.dart';
import 'screens/menu_screen.dart';
import 'screens/game_screen.dart';
import 'screens/game_over_screen.dart';

void main() {
  runApp(const MirrorOfRaApp());
}

class MirrorOfRaApp extends StatelessWidget {
  const MirrorOfRaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mirror Of Ra',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      home: const RootFlow(),
    );
  }
}

enum Screen { loader, menu, game, gameover }

class RootFlow extends StatefulWidget {
  const RootFlow({super.key});

  @override
  State<RootFlow> createState() => _RootFlowState();
}

class _RootFlowState extends State<RootFlow> {
  Screen _screen = Screen.loader;

  // Persisted-in-memory progression + last result.
  int _bestGates = 0;
  int _level = 1;
  bool _lastWin = false;
  int _lastGates = 0;
  int _lastTime = 0;
  int _lastWrong = 0;

  void _go(Screen s) => setState(() => _screen = s);

  void _onGameOver(bool win, int gates, int timeLeft, int wrong) {
    setState(() {
      _lastWin = win;
      _lastGates = gates;
      _lastTime = timeLeft;
      _lastWrong = wrong;
      if (gates > _bestGates) _bestGates = gates;
      if (win) _level++;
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
