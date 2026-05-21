import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../dark_alley_game.dart';

class CheckpointFlag extends PositionComponent
    with HasGameReference<DarkAlleyGame> {
  CheckpointFlag({required Vector2 position})
      : super(
            position: position,
            size: Vector2(28, 54),
            anchor: Anchor.bottomCenter);

  bool isActivated = false;

  @override
  void update(double dt) {
    super.update(dt);
    final player = game.player;
    if (!isActivated &&
        player.isMounted &&
        player.isBodyInitialized &&
        player.body.position.x >= position.x) {
      isActivated = true;
      game.activateCheckpoint(this);
    }
  }

  @override
  void render(Canvas canvas) {
    final polePaint = Paint()..color = const Color(0xFFE6E6E6);
    canvas.drawRect(const Rect.fromLTWH(-1.5, 0, 3, 54), polePaint);

    final flagPaint = Paint()
      ..color = isActivated ? const Color(0xFF00FF66) : const Color(0xFFFF3344);
    final path = Path()
      ..moveTo(2, 2)
      ..lineTo(24, 8)
      ..lineTo(2, 18)
      ..close();
    canvas.drawPath(path, flagPaint);

    canvas.drawCircle(
      const Offset(0, 0),
      3,
      Paint()..color = Colors.white,
    );
    canvas.drawOval(
      const Rect.fromLTWH(-8, 51, 16, 6),
      Paint()
        ..color =
            isActivated ? const Color(0xAA00FF66) : const Color(0xAAFF3344),
    );
  }
}
