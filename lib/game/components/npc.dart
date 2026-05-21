import 'dart:math';
import 'package:flame/components.dart';
import '../dark_alley_game.dart';

enum AmbientNpcPose { idle, lying }

class AmbientNPC extends SpriteAnimationComponent
    with HasGameReference<DarkAlleyGame> {
  AmbientNPC({
    required Vector2 position,
    required this.npcType,
    this.pose = AmbientNpcPose.idle,
  }) : super(
          position: position,
          size:
              pose == AmbientNpcPose.lying ? Vector2(78, 52) : Vector2(64, 64),
          anchor: Anchor.bottomCenter,
        );

  final String npcType;
  final AmbientNpcPose pose;
  final Random random = Random();

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    try {
      final file = pose == AmbientNpcPose.lying ? 'Dead.png' : 'Idle.png';
      final spriteSheet = await game.images.load(
        'Free-Homeless-Character-Sprite-Sheets-Pixel-Art/$npcType/$file',
      );

      final maxFrames = (spriteSheet.width / 128).floor().clamp(1, 20);
      animation = SpriteAnimation.fromFrameData(
        spriteSheet,
        SpriteAnimationData.sequenced(
          amount: maxFrames,
          stepTime: pose == AmbientNpcPose.lying
              ? 0.16
              : 0.2 + random.nextDouble() * 0.2,
          textureSize: Vector2(128, 128),
          loop: pose != AmbientNpcPose.lying,
        ),
      );
    } catch (e) {
      removeFromParent();
    }
  }
}
