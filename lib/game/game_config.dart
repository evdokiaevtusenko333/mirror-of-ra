/// All tunable constants for Mirror of Ra live here (no magic numbers in widgets).
class GameConfig {
  // Splash duration. 8000 is the rule #13 floor, but on a loaded emulator the
  // Loader can still auto-transition to Menu before test-ui's first capture
  // (pHash diff=0 Loader==Menu tie). Bumped to 12000 to widen the capture window.
  static const int loaderDurationMs = 12000;

  static const int roundTimeSec = 60;
  static const int targetGates = 5;
  static const int maxWrongReflections = 7;
  static const int sunChargeMax = 30;
  static const int hintChargeCost = 3;
  static const int gridSize = 6;

  // Board geometry (pipeline rule #4-5 — overflow must stay <= 2px).
  static const double boardPad = 6;
  static const double boardBorder = 2;
  static const double boardFrame = boardPad + boardBorder; // 8
  static const double boardMaxCap = 380;

  /// Remote responses belong to the business flow. The local game intentionally
  /// keeps its authored balance and does not consume arbitrary web payloads.
  static void applyRemote(Map<String, dynamic> _) {}
}
