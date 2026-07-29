import 'package:flutter/material.dart';
import '../theme.dart';

/// Draws the sun ray as a glowing polyline over the board.
/// [points] are in tile-units (x = col+0.5, y = row+0.5); they are scaled by
/// [tile] and offset by [frame] to board pixels.
class RayPainter extends CustomPainter {
  final List<Offset> points;
  final double tile;
  final double frame;

  RayPainter({required this.points, required this.tile, required this.frame});

  Offset _toPx(Offset p) =>
      Offset(frame + p.dx * tile, frame + p.dy * tile);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;

    final path = Path()..moveTo(_toPx(points.first).dx, _toPx(points.first).dy);
    for (var i = 1; i < points.length; i++) {
      final px = _toPx(points[i]);
      path.lineTo(px.dx, px.dy);
    }

    // Soft outer glow.
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = AppTheme.sun.withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawPath(path, glow);

    // Bright core.
    final core = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = const LinearGradient(
        colors: [AppTheme.sun, AppTheme.textPrimary],
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, core);

    // Emitter node.
    canvas.drawCircle(
      _toPx(points.first),
      5,
      Paint()..color = AppTheme.sun,
    );
  }

  @override
  bool shouldRepaint(covariant RayPainter old) =>
      old.points != points || old.tile != tile;
}
