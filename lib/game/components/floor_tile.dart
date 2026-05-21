import 'package:flame/components.dart';
import 'package:flame_forge2d/flame_forge2d.dart';
import '../dark_alley_game.dart';

/// A 2×2 world-unit static floor tile (= 20×20 px at zoom 10).
class FloorTile extends BodyComponent<DarkAlleyGame> {
  FloorTile({required this.position, required this.texturePath});

  @override
  final Vector2 position;
  final String texturePath;
  bool isBodyInitialized = false;

  @override
  void onMount() {
    super.onMount();
    renderBody = false;
    isBodyInitialized = true;
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final sprite = await game.loadSprite(texturePath);
    // 32x32 world units centered on body
    add(SpriteComponent(
      sprite: sprite,
      size: Vector2(32, 32),
      anchor: Anchor.center,
    ));
  }

  @override
  Body createBody() {
    // Half-extents: 16.0 x 16.0 (full size 32x32)
    final shape = PolygonShape()..setAsBox(16.0, 16.0, Vector2.zero(), 0);
    final fixture = FixtureDef(shape, friction: 0.5);
    final bd = BodyDef(type: BodyType.static, position: position);
    return world.createBody(bd)..createFixture(fixture);
  }
}
