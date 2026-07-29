import 'package:flutter/material.dart';
import '../game/game_config.dart';
import '../game/ray_engine.dart';
import '../theme.dart';
import 'mirror_tile.dart';
import 'ray_painter.dart';

/// The square 6x6 temple grid: stone frame, tiles, and the glowing ray overlay.
/// Geometry follows pipeline rule #4-5 so nothing overflows the frame.
class MirrorBoard extends StatelessWidget {
  final Board board;
  final List<Offset> rayPoints;
  final bool gateOpen;
  final void Function(int row, int col) onMirrorTap;
  final double maxWidth;

  const MirrorBoard({
    super.key,
    required this.board,
    required this.rayPoints,
    required this.onMirrorTap,
    required this.gateOpen,
    required this.maxWidth,
  });

  @override
  Widget build(BuildContext context) {
    final size = GameConfig.gridSize;
    final frame = GameConfig.boardFrame;
    final boardMax = maxWidth < GameConfig.boardMaxCap
        ? maxWidth
        : GameConfig.boardMaxCap;
    final tile = ((boardMax - 2 * frame) / size).floorToDouble();
    final boardW = tile * size + 2 * frame;

    return SizedBox(
      width: boardW,
      height: boardW,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            color: AppTheme.stone,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.gold, width: GameConfig.boardBorder),
            boxShadow: [
              BoxShadow(
                color: AppTheme.sun.withValues(alpha: 0.15),
                blurRadius: 24,
              ),
            ],
          ),
          padding: const EdgeInsets.all(GameConfig.boardPad),
          child: Stack(
            children: [
              // Tile grid.
              Column(
                children: List.generate(size, (r) {
                  return Row(
                    children: List.generate(size, (c) {
                      final t = board.at(r, c);
                      final cell = MirrorTile(
                        tile: t,
                        size: tile - 2, // account for tile margin
                        gateOpen: gateOpen && t.type == TileType.gate,
                      );
                      if (t.type == TileType.mirror) {
                        return GestureDetector(
                          onTap: () => onMirrorTap(r, c),
                          child: cell,
                        );
                      }
                      return cell;
                    }),
                  );
                }),
              ),
              // Ray overlay.
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: RayPainter(
                      points: rayPoints,
                      tile: tile,
                      frame: 0,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
