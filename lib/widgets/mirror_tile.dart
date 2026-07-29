import 'package:flutter/material.dart';
import '../assets.dart';
import '../game/ray_engine.dart';
import '../theme.dart';

/// Renders a single board cell using the AI-generated sprites.
class MirrorTile extends StatelessWidget {
  final Tile tile;
  final double size;
  final bool gateOpen;

  const MirrorTile({
    super.key,
    required this.tile,
    required this.size,
    this.gateOpen = false,
  });

  @override
  Widget build(BuildContext context) {
    final pad = size * 0.12;
    Widget? content;

    switch (tile.type) {
      case TileType.mirror:
        content = AnimatedRotation(
          turns: tile.angle / 360,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          child: Image.asset(AppAssets.spriteMirror, fit: BoxFit.contain),
        );
        break;
      case TileType.scarab:
        content = Image.asset(AppAssets.spriteScarab, fit: BoxFit.contain);
        break;
      case TileType.obelisk:
        content = Image.asset(AppAssets.spriteObelisk, fit: BoxFit.contain);
        break;
      case TileType.crystal:
        content = Image.asset(AppAssets.spriteCrystal, fit: BoxFit.contain);
        break;
      case TileType.gate:
        content = Opacity(
          opacity: gateOpen ? 0.45 : 1.0,
          child: Image.asset(AppAssets.spriteGate, fit: BoxFit.contain),
        );
        break;
      case TileType.cursed:
        content = Image.asset(AppAssets.spriteCursed, fit: BoxFit.contain);
        break;
      case TileType.source:
        content = Image.asset(AppAssets.spriteSunSource, fit: BoxFit.contain);
        break;
      case TileType.empty:
        content = null;
        break;
    }

    final isLinked = tile.type == TileType.mirror && tile.groupId >= 0;

    return Container(
      width: size,
      height: size,
      margin: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        color: AppTheme.stone.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isLinked
              ? AppTheme.turquoise.withValues(alpha: 0.8)
              : Colors.white.withValues(alpha: 0.05),
          width: isLinked ? 1.6 : 1,
        ),
      ),
      child: content == null
          ? null
          : Padding(padding: EdgeInsets.all(pad), child: content),
    );
  }
}
