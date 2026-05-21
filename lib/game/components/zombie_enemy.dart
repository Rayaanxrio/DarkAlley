import 'package:flame/components.dart';
import 'enemy.dart';

class ZombieEnemy extends Enemy {
  ZombieEnemy({required super.position, this.variant}) {
    health = 80;
    maxHealth = 80;
    speed = 30.0;
    attackRange = 54.0;
    chaseRange = 300.0;
    attackDamage = 10.0;
    attackCooldownBase = 1.2;
  }

  final String? variant;
  double _attackTimer = 0;
  bool _damageApplied = false;

  @override
  Vector2 get renderSize => Vector2(96, 96);

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    final idle = await _loadAnim('idle', 6);
    final walk = await _loadAnim('walk', 10);
    final atk = await _loadAnim(
      'attack',
      5,
      stepTime: 0.08 / game.aiDirector.zombieAttackSpeed,
      loop: false,
    );
    final hurt = await _loadAnim('hurt', 4, stepTime: 0.08, loop: false);
    final death = await _loadAnim('death', 5, stepTime: 0.12, loop: false);

    setupAnimGroup({
      EnemyState.idle: idle,
      EnemyState.walk: walk,
      EnemyState.chase: walk,
      EnemyState.attack: atk,
      EnemyState.hurt: hurt,
      EnemyState.death: death,
    });

    applyAiScaling();
  }

  Future<SpriteAnimation> _loadAnim(
    String name,
    int frames, {
    double stepTime = 0.1,
    bool loop = true,
  }) async {
    final file = variant == null
        ? 'Enemy Sprites/Zombie/spritesheets/$name.png'
        : 'Enemy Sprites/Zombie/$variant/${_variantFileName(name)}.png';
    final sheet = await game.images.load(file);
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

  String _variantFileName(String name) {
    return switch (name) {
      'attack' => 'Attack',
      'walk' => 'Walk',
      'idle' => 'Idle',
      'hurt' => 'Hurt',
      'death' => 'Dead',
      _ => name,
    };
  }

  @override
  void updateBehavior(double dt) {
    final player = game.player;
    final playerPos = player.body.position;
    final toPlayer = playerPos - body.position;
    final horizontalDistance = toPlayer.x.abs();
    final verticalDistance = toPlayer.y.abs();
    final dirX = toPlayer.x;
    final ai = game.aiDirector;
    final adaptiveAttackRange = ai.zombieAttackRange;

    faceTowardPlayer(dirX);

    if (animGroup.current == EnemyState.attack) {
      _attackTimer += dt * ai.zombieAttackSpeed;
      body.linearVelocity = Vector2(0, body.linearVelocity.y);
      final damageFrameTime =
          ai.zombieDamageFrameTime / ai.zombieAttackSpeed.clamp(0.7, 1.8);
      if (!_damageApplied && _attackTimer >= damageFrameTime) {
        _damageApplied = true;
        if (horizontalDistance < adaptiveAttackRange + 14 &&
            verticalDistance < 56) {
          player.takeDamage(attackDamage);
          game.triggerHitStop();
        }
      }
      if (animGroup.animationTicker?.done() ?? false) {
        animGroup.current = EnemyState.chase;
        attackCooldown = attackCooldownBase;
        _attackTimer = 0;
        _damageApplied = false;
      }
      return;
    }

    if (horizontalDistance < adaptiveAttackRange &&
        verticalDistance < 56 &&
        attackCooldown <= 0) {
      animGroup.current = EnemyState.attack;
      animGroup.animationTicker?.reset();
      _attackTimer = 0;
      _damageApplied = false;
      body.linearVelocity = Vector2(0, body.linearVelocity.y);
      return;
    }

    if (horizontalDistance < chaseRange) {
      final moveDir = dirX > 0 ? 1.0 : -1.0;
      body.linearVelocity = Vector2(
        moveDir * speed * ai.enemyAggressionMultiplier,
        body.linearVelocity.y,
      );
      animGroup.current = EnemyState.chase;
    } else {
      body.linearVelocity = Vector2(0, body.linearVelocity.y);
      animGroup.current = EnemyState.idle;
    }
  }
}
