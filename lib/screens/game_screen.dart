import 'dart:async';
import 'package:flutter/material.dart';
import '../assets.dart';
import '../game/game_config.dart';
import '../game/level_generator.dart';
import '../game/ray_engine.dart';
import '../theme.dart';
import '../widgets/mirror_board.dart';
import '../widgets/secondary_button.dart';
import '../widgets/stat_card.dart';
import '../widgets/sun_charge_bar.dart';

class GameScreen extends StatefulWidget {
  /// win, gatesOpened, secondsLeft, wrongReflections
  final void Function(bool win, int gates, int timeLeft, int wrong) onGameOver;
  final VoidCallback onBack;
  final int startLevel;

  const GameScreen({
    super.key,
    required this.onGameOver,
    required this.onBack,
    this.startLevel = 0,
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late Board _board;
  List<Offset> _rayPoints = const [];
  late int _levelIndex;
  int _gatesOpened = 0;
  int _wrong = 0;
  int _sunCharge = GameConfig.sunChargeMax;
  int _timeLeft = GameConfig.roundTimeSec;
  bool _gateOpen = false;
  bool _finished = false;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _levelIndex = widget.startLevel;
    _loadLevel(_levelIndex);
    _clock = Timer.periodic(const Duration(seconds: 1), _tick);
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  void _loadLevel(int index) {
    _board = LevelGenerator.generate(index);
    _rayPoints = traceRay(_board).points;
    _gateOpen = false;
  }

  void _tick(Timer t) {
    if (_finished) return;
    setState(() => _timeLeft--);
    if (_timeLeft <= 0) {
      _end(_gatesOpened >= GameConfig.targetGates);
    }
  }

  void _end(bool win) {
    if (_finished) return;
    _finished = true;
    _clock?.cancel();
    widget.onGameOver(win, _gatesOpened, _timeLeft.clamp(0, 999), _wrong);
  }

  void _onMirrorTap(int r, int c) {
    if (_finished || _sunCharge <= 0) return;
    setState(() {
      rotateMirror(_board, r, c);
      _sunCharge--;
      final res = traceRay(_board);
      _rayPoints = res.points;

      if (res.cursedHit) {
        _wrong++;
      }
      if (res.solved) {
        _onGateSolved();
        return;
      }
      if (_wrong >= GameConfig.maxWrongReflections) {
        _end(false);
      } else if (_sunCharge <= 0) {
        _end(false);
      }
    });
  }

  void _onGateSolved() {
    _gatesOpened++;
    _gateOpen = true;
    if (_gatesOpened >= GameConfig.targetGates) {
      _end(true);
      return;
    }
    // Brief celebration, then advance to the next level.
    Future.delayed(const Duration(milliseconds: 550), () {
      if (!mounted || _finished) return;
      setState(() {
        _levelIndex++;
        _loadLevel(_levelIndex);
      });
    });
  }

  void _hint() {
    if (_finished || _sunCharge < GameConfig.hintChargeCost) return;
    setState(() {
      for (var r = 0; r < _board.size; r++) {
        for (var c = 0; c < _board.size; c++) {
          final t = _board.at(r, c);
          if (t.type == TileType.mirror &&
              (t.angle % 180) != (t.solutionAngle % 180)) {
            rotateMirror(_board, r, c);
            _sunCharge -= GameConfig.hintChargeCost;
            final res = traceRay(_board);
            _rayPoints = res.points;
            if (res.solved) _onGateSolved();
            return;
          }
        }
      }
    });
  }

  void _reset() {
    if (_finished) return;
    setState(() => _loadLevel(_levelIndex));
  }

  String _fmtTime(int s) {
    final m = (s ~/ 60).clamp(0, 9);
    final sec = (s % 60).toString().padLeft(2, '0');
    return '$m:$sec';
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.of(context).size.width;
    final boardMax = screenW - 32;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage(AppAssets.bgGame),
            fit: BoxFit.cover,
          ),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xD91F150E), Color(0xE63D2B1F)],
            ),
          ),
          child: Column(
            children: [
              _header(),
              Expanded(
                child: Center(
                  child: MirrorBoard(
                    board: _board,
                    rayPoints: _rayPoints,
                    gateOpen: _gateOpen,
                    onMirrorTap: _onMirrorTap,
                    maxWidth: boardMax,
                  ),
                ),
              ),
              _controls(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Container(
      padding: const EdgeInsets.only(top: 44, left: 8, right: 16, bottom: 10),
      decoration: BoxDecoration(
        color: AppTheme.bgMid.withValues(alpha: 0.6),
        border: Border(
          bottom: BorderSide(color: AppTheme.gold.withValues(alpha: 0.3)),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: widget.onBack,
            icon: const Icon(Icons.arrow_back, color: AppTheme.textPrimary),
          ),
          const Spacer(),
          const Icon(Icons.timer, size: 20, color: AppTheme.sun),
          const SizedBox(width: 6),
          Text(
            _fmtTime(_timeLeft),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppTheme.sun,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const Spacer(),
          Text(
            'GATES $_gatesOpened/${GameConfig.targetGates}',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _controls() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      decoration: BoxDecoration(
        color: AppTheme.bgMid,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: AppTheme.gold.withValues(alpha: 0.3)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 16,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SunChargeBar(value: _sunCharge, max: GameConfig.sunChargeMax),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              StatCard(
                value: '$_wrong/${GameConfig.maxWrongReflections}',
                label: 'wrong',
                valueColor: AppTheme.danger,
              ),
              const SizedBox(width: 16),
              StatCard(
                value: '$_gatesOpened/${GameConfig.targetGates}',
                label: 'gates',
                valueColor: AppTheme.turquoise,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SecondaryButton(
                label: 'HINT',
                icon: Icons.lightbulb,
                accent: AppTheme.sun,
                onTap: _hint,
              ),
              const SizedBox(width: 16),
              SecondaryButton(
                label: 'RESET',
                icon: Icons.refresh,
                accent: AppTheme.gold,
                onTap: _reset,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
