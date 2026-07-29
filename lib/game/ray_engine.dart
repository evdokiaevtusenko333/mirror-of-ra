import 'dart:ui' show Offset;
import 'game_config.dart';

/// Kind of every cell on the temple board.
enum TileType { empty, mirror, scarab, obelisk, crystal, gate, cursed, source }

/// A single board cell.
class Tile {
  TileType type;
  int angle; // 0/90/180/270 — only meaningful for mirrors
  int solutionAngle; // orientation that solves the level (0 = '\', 90 = '/')
  int groupId; // linked-mirror group (-1 = not linked)

  Tile({
    this.type = TileType.empty,
    this.angle = 0,
    this.solutionAngle = 0,
    this.groupId = -1,
  });
}

/// The full mutable board state for one level.
class Board {
  final int size;
  final List<List<Tile>> cells;
  final int sourceRow;
  final int sourceCol;
  final int sourceDr;
  final int sourceDc;

  Board({
    required this.size,
    required this.cells,
    required this.sourceRow,
    required this.sourceCol,
    required this.sourceDr,
    required this.sourceDc,
  });

  Tile at(int r, int c) => cells[r][c];
  int index(int r, int c) => r * size + c;
}

/// Outcome of a single ray trace.
class TraceResult {
  final List<Offset> points; // polyline in tile-units (x = col+0.5, y = row+0.5)
  final bool gateReached;
  final bool cursedHit;
  final bool solved; // gate reached with scarab -> obelisk -> crystal in order

  TraceResult(this.points, this.gateReached, this.cursedHit, this.solved);
}

/// A mirror at angle 0/180 acts as '\' (backslash), otherwise as '/'.
bool _isBackslash(int angle) => angle % 180 == 0;

/// Reflect a direction off a mirror. Returns [newDr, newDc].
List<int> _reflect(int dr, int dc, bool backslash) {
  if (backslash) {
    // right->down, down->right, left->up, up->left
    return [dc, dr];
  }
  // slash: right->up, up->right, left->down, down->left
  return [-dc, -dr];
}

/// Deterministically trace the single sun ray across the board.
///
/// Guards against infinite mirror loops via a visited (cell, direction) set
/// plus a hard step cap, so this can never hang the UI thread.
TraceResult traceRay(Board b) {
  final size = b.size;
  final visited = <String>{};
  final points = <Offset>[];

  int r = b.sourceRow;
  int c = b.sourceCol;
  int dr = b.sourceDr;
  int dc = b.sourceDc;

  points.add(Offset(c + 0.5, r + 0.5)); // start at the emitter

  final relics = <TileType>[];
  bool gateReached = false;
  bool cursedHit = false;

  final maxSteps = size * size * 4;
  for (int step = 0; step < maxSteps; step++) {
    final nr = r + dr;
    final nc = c + dc;
    if (nr < 0 || nr >= size || nc < 0 || nc >= size) {
      break; // ray leaves the temple
    }

    final key = '$nr,$nc,$dr,$dc';
    if (visited.contains(key)) break; // closed loop between mirrors
    visited.add(key);

    final tile = b.at(nr, nc);
    points.add(Offset(nc + 0.5, nr + 0.5));

    switch (tile.type) {
      case TileType.mirror:
        final nd = _reflect(dr, dc, _isBackslash(tile.angle));
        dr = nd[0];
        dc = nd[1];
        r = nr;
        c = nc;
        break;
      case TileType.scarab:
      case TileType.obelisk:
      case TileType.crystal:
        relics.add(tile.type);
        r = nr;
        c = nc;
        break;
      case TileType.cursed:
        cursedHit = true;
        r = nr;
        c = nc;
        step = maxSteps; // absorbed — stop
        break;
      case TileType.gate:
        gateReached = true;
        r = nr;
        c = nc;
        step = maxSteps;
        break;
      case TileType.empty:
      case TileType.source:
        r = nr;
        c = nc;
        break;
    }
    if (step >= maxSteps) break;
  }

  final solved = gateReached &&
      relics.length >= 3 &&
      relics[0] == TileType.scarab &&
      relics[1] == TileType.obelisk &&
      relics[2] == TileType.crystal;

  return TraceResult(points, gateReached, cursedHit, solved);
}

/// Rotate the mirror at [row],[col] by +90 degrees, plus every mirror that
/// shares its linked group. Returns true if a mirror was actually rotated.
bool rotateMirror(Board b, int row, int col) {
  final tile = b.at(row, col);
  if (tile.type != TileType.mirror) return false;

  final group = tile.groupId;
  if (group < 0) {
    tile.angle = (tile.angle + 90) % 360;
    return true;
  }
  for (var r = 0; r < b.size; r++) {
    for (var c = 0; c < b.size; c++) {
      final t = b.at(r, c);
      if (t.type == TileType.mirror && t.groupId == group) {
        t.angle = (t.angle + 90) % 360;
      }
    }
  }
  return true;
}

/// Convenience used by the config-driven UI to keep grid size in one place.
int get boardSize => GameConfig.gridSize;
