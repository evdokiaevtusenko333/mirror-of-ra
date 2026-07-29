/// Centralized asset paths. Every constant here MUST be referenced somewhere
/// in lib/screens or lib/widgets (pipeline rule #12), otherwise the AI-rendered
/// PNG is wasted. Current usages:
///   iconSun     -> LoaderScreen brand disk + MenuScreen hero
///   bgLoader    -> LoaderScreen background
///   bgMenu      -> MenuScreen background
///   bgGame      -> GameScreen background
///   spriteMirror/scarab/obelisk/crystal/gate/cursed/sunSource -> MirrorTile
class AppAssets {
  static const String iconSun = 'assets/icon_sun.png';
  static const String bgLoader = 'assets/bg_loader.png';
  static const String bgMenu = 'assets/bg_menu.png';
  static const String bgGame = 'assets/bg_game.png';

  static const String spriteMirror = 'assets/sprite_mirror.png';
  static const String spriteScarab = 'assets/sprite_scarab.png';
  static const String spriteObelisk = 'assets/sprite_obelisk.png';
  static const String spriteCrystal = 'assets/sprite_crystal.png';
  static const String spriteGate = 'assets/sprite_gate.png';
  static const String spriteCursed = 'assets/sprite_cursed.png';
  static const String spriteSunSource = 'assets/sprite_sun_source.png';
}
