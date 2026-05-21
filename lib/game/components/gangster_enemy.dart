import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../dark_alley_game.dart';
import 'enemy.dart';

class GangsterEnemy extends Enemy {
  GangsterEnemy({required super.position}) {
    health = 120;
    maxHealth = 120;
    speed = 40.0;
    attackRange = 40.0;
    chaseRange = 500.0;
    attackDamage = 15.0;
  }

  int ammo = 6;
  bool _isReloading = false;

  @override
  Vector2 get renderSize => Vector2(96, 96);

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    final idle = await _loadAnim('idle.png', 6);
    final walk = await _loadAnim('walk.png', 10);
    final atk = await _loadAnim('attack.png', 3, stepTime: 0.08, loop: false);
    final shoot = await _loadAnim('shot.png', 4, stepTime: 0.06, loop: false);
    final reload =
        await _loadAnim('recharge.png', 11, stepTime: 0.1, loop: false);
    final hurt = await _loadAnim('hurt.png', 5, stepTime: 0.08, loop: false);
    final death = await _loadAnim('death.png', 5, stepTime: 0.12, loop: false);

    setupAnimGroup({
      EnemyState.idle: idle,
      EnemyState.walk: walk,
      EnemyState.attack: atk,
      EnemyState.shoot: shoot,
      EnemyState.reload: reload,
      EnemyState.hurt: hurt,
      EnemyState.death: death,
    });
    applyAiScaling();
  }

  Future<SpriteAnimation> _loadAnim(
    String file,
    int frames, {
    double stepTime = 0.1,
    bool loop = true,
  }) async {
    final sheet =
        await game.images.load('Enemy Sprites/Gangsters/spritesheets/$file');
    final maxFrames = (sheet.width / 128).floor().clamp(1, 100);
    final safeFrames = frames.clamp(1, maxFrames);
    return SpriteAnimation.fromFrameData(
      sheet,
      SpriteAnimationData.sequenced(
        amount: safeFrames,
        stepTime: stepTime,
        textureSize: Vector2(128, 128),
        loop: loop,
      ),
    );
  }

  @override
  void updateBehavior(double dt) {
    final playerPos = game.player.body.position;
    final toPlayer = playerPos - body.position;
    final dist = toPlayer.length;
    final dirX = toPlayer.x;
    final ai = game.aiDirector;

    if (_isReloading) {
      body.linearVelocity = Vector2(0, body.linearVelocity.y);
      if (animGroup.animationTicker?.done() ?? true) {
        _isReloading = false;
        ammo = 6;
        animGroup.current = EnemyState.idle;
      }
      return;
    }

    if (dist < chaseRange) {
      faceTowardPlayer(dirX);

      if (dist < attackRange && attackCooldown <= 0) {
        animGroup.current = EnemyState.attack;
        animGroup.animationTicker?.reset();
        attackCooldown = 1.5;
        body.linearVelocity = Vector2(0, body.linearVelocity.y);
      } else if (dist < ai.gangsterBulletRange &&
          dist >= attackRange &&
          attackCooldown <= 0) {
        if (ammo > 0) {
          animGroup.current = EnemyState.shoot;
          animGroup.animationTicker?.reset();
          attackCooldown = 1.0 * game.aiDirector.enemyCooldownReduction;
          ammo--;
          _fireAtPlayer();
          body.linearVelocity = Vector2(0, body.linearVelocity.y);
        } else {
          _isReloading = true;
          animGroup.current = EnemyState.reload;
          animGroup.animationTicker?.reset();
          body.linearVelocity = Vector2(0, body.linearVelocity.y);
        }
      } else if (dist >= ai.gangsterBulletRange) {
        final moveDir = dirX > 0 ? 1.0 : -1.0;
        body.linearVelocity = Vector2(moveDir * speed, body.linearVelocity.y);
        if (animGroup.current != EnemyState.attack &&
                animGroup.current != EnemyState.shoot ||
            (animGroup.animationTicker?.done() ?? true)) {
          animGroup.current = EnemyState.walk;
        }
      } else {
        body.linearVelocity = Vector2(0, body.linearVelocity.y);
      }
    } else {
      body.linearVelocity = Vector2(0, body.linearVelocity.y);
      if (animGroup.current != EnemyState.attack &&
              animGroup.current != EnemyState.shoot ||
          (animGroup.animationTicker?.done() ?? true)) {
        animGroup.current = EnemyState.idle;
      }
    }
  }

  void _fireAtPlayer() {
    final directionX =
        game.player.body.position.x >= body.position.x ? 1.0 : -1.0;
    final ai = game.aiDirector;
    final count = ai.enemyBulletCount.clamp(1, 4);
    for (int i = 0; i < count; i++) {
      final spreadIndex = i - (count - 1) / 2;
      final verticalOffset = spreadIndex * ai.bulletSpread;
      game.world.add(
        GangsterBullet(
          position: body.position.clone()
            ..add(Vector2(directionX * 24, -14 + verticalOffset)),
          velocity: Vector2(directionX * ai.gangsterBulletSpeed, 0),
          damage: attackDamage,
          lifetime: ai.gangsterBulletLifetime,
        )..priority = 4,
      );
    }
  }
}

class GangsterBullet extends PositionComponent
    with HasGameReference<DarkAlleyGame> {
  GangsterBullet({
    required Vector2 position,
    required this.velocity,
    required this.damage,
    required double lifetime,
  })  : _life = lifetime,
        super(position: position, size: Vector2(12, 4), anchor: Anchor.center);

  final Vector2 velocity;
  final double damage;
  double _life;

  @override
  void update(double dt) {
    super.update(dt);
    position += velocity * dt;
    _life -= dt;

    final player = game.player;
    if (player.isMounted && player.isBodyInitialized) {
      final target = player.body.position.clone()..add(Vector2(0, -8));
      if (position.distanceTo(target) < 22) {
        player.takeDamage(damage);
        game.triggerHitStop();
        removeFromParent();
        return;
      }
    }

    if (_life <= 0) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: size.x, height: size.y),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFFFFD24A),
    );
    canvas.drawCircle(
      Offset(-velocity.x.sign * 8, 0),
      2,
      Paint()..color = const Color(0x88FF6A00),
    );
  }
}
