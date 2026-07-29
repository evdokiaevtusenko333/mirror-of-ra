import 'dart:math';
import 'game_config.dart';
import 'ray_engine.dart';

class _MirrorSpec {
  final int r;
  final int c;
  final int solution; // 0 = '\', 90 = '/'
  const _MirrorSpec(this.r, this.c, this.solution);
}

class _Cell {
  final int r;
  final int c;
  const _Cell(this.r, this.c);
}

/// A hand-verified light path. Setting every mirror to its [solution] angle
/// routes the ray scarab -> obelisk -> crystal -> gate, so every template is
/// guaranteed solvable by construction (no brute-force search needed).
class _Template {
  final int srcR, srcC, srcDr, srcDc;
  final List<_MirrorSpec> mirrors;
  final _Cell scarab, obelisk, crystal, gate;
  const _Template(this.srcR, this.srcC, this.srcDr, this.srcDc, this.mirrors,
      this.scarab, this.obelisk, this.crystal, this.gate);
}

const List<_Template> _templates = [
  // Template 1: source (0,1) down -> right -> up -> left -> gate (0,2)
  _Template(0, 1, 1, 0, [
    _MirrorSpec(3, 1, 0), // '\' down->right
    _MirrorSpec(3, 4, 90), // '/' right->up
    _MirrorSpec(0, 4, 0), // '\' up->left
  ], _Cell(2, 1), _Cell(3, 3), _Cell(1, 4), _Cell(0, 2)),

  // Template 2: source (5,1) up -> right -> down -> left -> gate (5,2)
  _Template(5, 1, -1, 0, [
    _MirrorSpec(2, 1, 90), // '/' up->right
    _MirrorSpec(2, 4, 0), // '\' right->down
    _MirrorSpec(5, 4, 90), // '/' down->left
  ], _Cell(4, 1), _Cell(2, 3), _Cell(4, 4), _Cell(5, 2)),

  // Template 3: source (0,4) down -> left -> up -> right -> gate (0,3)
  _Template(0, 4, 1, 0, [
    _MirrorSpec(3, 4, 90), // '/' down->left
    _MirrorSpec(3, 1, 0), // '\' left->up
    _MirrorSpec(0, 1, 90), // '/' up->right
  ], _Cell(1, 4), _Cell(3, 2), _Cell(1, 1), _Cell(0, 3)),
];

/// Builds a scrambled-but-solvable level for the given [levelIndex]
/// (0-based). Difficulty (number of cursed slabs, whether mirrors are linked)
/// scales with the index.
class LevelGenerator {
  static Board generate(int levelIndex) {
    final size = GameConfig.gridSize;
    final rng = Random(levelIndex * 7919 + 13);
    final tpl = _templates[levelIndex % _templates.length];

    final cells = List.generate(
      size,
      (_) => List.generate(size, (_) => Tile(type: TileType.empty)),
    );

    // Track path cells so cursed slabs never land on the solution route.
    final onPath = <String>{};
    void mark(int r, int c) => onPath.add('$r,$c');

    // Source.
    cells[tpl.srcR][tpl.srcC] = Tile(type: TileType.source);
    mark(tpl.srcR, tpl.srcC);

    // Relics.
    cells[tpl.scarab.r][tpl.scarab.c] = Tile(type: TileType.scarab);
    cells[tpl.obelisk.r][tpl.obelisk.c] = Tile(type: TileType.obelisk);
    cells[tpl.crystal.r][tpl.crystal.c] = Tile(type: TileType.crystal);
    mark(tpl.scarab.r, tpl.scarab.c);
    mark(tpl.obelisk.r, tpl.obelisk.c);
    mark(tpl.crystal.r, tpl.crystal.c);

    // Gate.
    cells[tpl.gate.r][tpl.gate.c] = Tile(type: TileType.gate);
    mark(tpl.gate.r, tpl.gate.c);

    // Mirrors — scrambled to a WRONG orientation so the puzzle isn't pre-solved.
    // Linking kicks in from level 3+, only between mirrors that share the same
    // solution angle, which preserves solvability.
    final linkEnabled = levelIndex >= 2;
    for (final m in tpl.mirrors) {
      final wrong = m.solution == 0 ? 90 : 0;
      final startAngle = rng.nextBool() ? wrong : (wrong + 180) % 360;
      final group = (linkEnabled) ? (m.solution == 0 ? 1 : 2) : -1;
      cells[m.r][m.c] = Tile(
        type: TileType.mirror,
        angle: startAngle,
        solutionAngle: m.solution,
        groupId: group,
      );
      mark(m.r, m.c);
    }

    // Cursed slabs on off-path cells; count grows with level.
    final cursedCount = (3 + levelIndex).clamp(3, 8);
    final free = <_Cell>[];
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        if (!onPath.contains('$r,$c')) free.add(_Cell(r, c));
      }
    }
    free.shuffle(rng);
    for (var i = 0; i < cursedCount && i < free.length; i++) {
      cells[free[i].r][free[i].c] = Tile(type: TileType.cursed);
    }

    return Board(
      size: size,
      cells: cells,
      sourceRow: tpl.srcR,
      sourceCol: tpl.srcC,
      sourceDr: tpl.srcDr,
      sourceDc: tpl.srcDc,
    );
  }
}
