import 'package:flame/components.dart';
import '../dark_alley_game.dart';
import 'enemy.dart';

class MicrowaveEnemy extends Enemy {
  MicrowaveEnemy({
    required super.position,
    this.isBoss = false,
    this.isFinalBoss = false,
  }) {
    health = isFinalBoss ? 420 : (isBoss ? 260 : 60);
    maxHealth = isFinalBoss ? 420 : (isBoss ? 260 : 60);
    speed = 50.0;
    attackRange = isFinalBoss ? 280.0 : 220.0;
    chaseRange = isFinalBoss ? 460.0 : 360.0;
    attackDamage = isFinalBoss ? 34.0 : (isBoss ? 28.0 : 20.0);
    attackCooldownBase = isFinalBoss ? 1.9 : (isBoss ? 2.2 : 3.0);
  }

  final bool isBoss;
  final bool isFinalBoss;
  double _phaseTimer = 0;
  double _attackTimer = 0;
  bool _hasFired = false;
  bool _isVulnerable = false;
  int bossPhase = 1;

  String get phaseLabel => switch (animGroup.current) {
        EnemyState.open => 'Open',
        EnemyState.shoot => 'Shoot',
        EnemyState.close => 'Close',
        EnemyState.cooldown => 'Cooldown',
        EnemyState.runAway => 'RunAway',
        EnemyState.hurt => 'Hurt',
        EnemyState.death => 'Death',
        _ => 'Idle',
      };

  @override
  Vector2 get renderSize => isFinalBoss
      ? Vector2(116, 116)
      : isBoss
          ? Vector2(96, 96)
          : Vector2(64, 64);

  @override
  void faceTowardPlayer(double dirX) {
    if (dirX > 5) {
      facingRight = true;
      animGroup.scale.x = -1;
    } else if (dirX < -5) {
      facingRight = false;
      animGroup.scale.x = 1;
    }
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    final idle = await _loadAnim('idle.png', 5);
    final walk = await _loadAnim('walk.png', 6);
    final atk = await _loadAnim('attack.png', 15, stepTime: 0.04, loop: false);
    final hurt = await _loadAnim('hurt.png', 4, stepTime: 0.08, loop: false);
    final death = await _loadAnim('death.png', 8, stepTime: 0.1, loop: false);

    setupAnimGroup({
      EnemyState.idle: idle,
      EnemyState.walk: walk,
      EnemyState.open: atk,
      EnemyState.shoot: atk,
      EnemyState.close: atk,
      EnemyState.cooldown: idle,
      EnemyState.runAway: walk,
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
        await game.images.load('Enemy Sprites/Microwave/spritesheets/$file');
    final maxFrames = (sheet.width / 80).floor().clamp(1, 100);
    final safeFrames = frames.clamp(1, maxFrames);
    return SpriteAnimation.fromFrameData(
      sheet,
      SpriteAnimationData.sequenced(
        amount: safeFrames,
        stepTime: stepTime,
        textureSize: Vector2(80, 80),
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

    faceTowardPlayer(dirX);
    _updateBossPhase();

    if (animGroup.current == EnemyState.shoot ||
        animGroup.current == EnemyState.open ||
        animGroup.current == EnemyState.close) {
      _attackTimer += dt;
      body.linearVelocity = Vector2.zero();
      if (!_hasFired && _attackTimer >= ai.microwaveTelegraphSeconds) {
        _hasFired = true;
        _spawnFireballs(dirX);
      }
      if (animGroup.animationTicker?.done() ?? false) {
        _enterCooldown();
      }
      return;
    }

    if (animGroup.current == EnemyState.cooldown ||
        animGroup.current == EnemyState.runAway) {
      _phaseTimer -= dt;
      _isVulnerable = true;
      animGroup.current = EnemyState.runAway;
      final moveDir = dirX > 0 ? -1.0 : 1.0;
      body.linearVelocity = Vector2(moveDir * speed, body.linearVelocity.y);
      if (_phaseTimer <= 0) {
        _isVulnerable = false;
        animGroup.current = EnemyState.idle;
        attackCooldown = ai.microwaveCooldownSeconds;
      }
      return;
    }

    if (attackCooldown > 0) {
      body.linearVelocity = Vector2(0, body.linearVelocity.y);
      animGroup.current = EnemyState.idle;
      return;
    }

    if (dist < attackRange) {
      animGroup.current = EnemyState.shoot;
      animGroup.animationTicker?.reset();
      _attackTimer = 0;
      _hasFired = false;
      body.linearVelocity = Vector2.zero();
    } else if (dist < chaseRange) {
      final moveDir = dirX > 0 ? 1.0 : -1.0;
      body.linearVelocity = Vector2(moveDir * speed, body.linearVelocity.y);
      animGroup.current = EnemyState.walk;
    } else {
      body.linearVelocity = Vector2(0, body.linearVelocity.y);
      animGroup.current = EnemyState.idle;
    }
  }

  @override
  void takeDamage(double amount) {
    super.takeDamage(_isVulnerable ? amount * 1.5 : amount);
  }

  void _spawnFireballs(double dirX) {
    final directionX = dirX >= 0 ? 1.0 : -1.0;
    final phaseBonus = isBoss ? (bossPhase - 1).clamp(0, 2) : 0;
    final count = (game.aiDirector.microwaveFireballCount + phaseBonus)
        .clamp(1, isFinalBoss ? 4 : 3);
    final speedBoost = isBoss ? 1.0 + (bossPhase - 1) * 0.16 : 1.0;
    for (int i = 0; i < count; i++) {
      final offsetY = (i - (count - 1) / 2) * 18;
      game.world.add(
        MicrowaveFireball(
          position: body.position.clone()
            ..add(Vector2(directionX * 24, -12 + offsetY)),
          velocity: Vector2(
            directionX *
                300 *
                game.aiDirector.microwaveFireballSpeed *
                speedBoost,
            0,
          ),
          damage: 25 * game.aiDirector.enemyDamageMultiplier,
        )..priority = 4,
      );
    }
  }

  void _enterCooldown() {
    animGroup.current = EnemyState.cooldown;
    final phaseReduction = isBoss ? (bossPhase - 1) * 0.28 : 0.0;
    _phaseTimer =
        (game.aiDirector.microwaveCooldownSeconds - phaseReduction).clamp(
      isFinalBoss ? 1.2 : 1.6,
      4.2,
    );
    _attackTimer = 0;
    _hasFired = false;
  }

  void _updateBossPhase() {
    if (!isBoss) return;
    final ratio = health / maxHealth;
    final nextPhase = ratio < 0.25
        ? 4
        : ratio < 0.5
            ? 3
            : ratio < 0.75
                ? 2
                : 1;
    if (nextPhase != bossPhase) {
      bossPhase = nextPhase;
      game.aiDirector.reasoningLog.add('[BOSS] Microwave phase $bossPhase.');
    }
  }
}

class MicrowaveFireball extends SpriteAnimationComponent
    with HasGameReference<DarkAlleyGame> {
  MicrowaveFireball({
    required Vector2 position,
    required this.velocity,
    required this.damage,
  }) : super(position: position, size: Vector2(32, 32), anchor: Anchor.center);

  final Vector2 velocity;
  final double damage;
  SpriteAnimation? _explosion;
  bool _exploding = false;
  double _life = 2.2;
  double _explosionTimer = 0;

  @override
  Future<void> onLoad() async {
    final loopSheet =
        await game.images.load('Enemy Sprites/Microwave/Fireball loop.png');
    final explosionSheet = await game.images
        .load('Enemy Sprites/Microwave/Fireball Explosion.png');

    animation = SpriteAnimation.fromFrameData(
      loopSheet,
      SpriteAnimationData.sequenced(
        amount: 5,
        stepTime: 0.06,
        textureSize: Vector2(loopSheet.width / 5, loopSheet.height.toDouble()),
      ),
    );
    scale.x = velocity.x >= 0 ? 1 : -1;
    _explosion = SpriteAnimation.fromFrameData(
      explosionSheet,
      SpriteAnimationData.sequenced(
        amount: 7,
        stepTime: 0.05,
        textureSize:
            Vector2(explosionSheet.width / 7, explosionSheet.height.toDouble()),
        loop: false,
      ),
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_exploding) {
      _explosionTimer -= dt;
      if ((animationTicker?.done() ?? false) || _explosionTimer <= 0) {
        removeFromParent();
      }
      return;
    }

    position += velocity * dt;
    _life -= dt;

    final player = game.player;
    if (player.isMounted && player.isBodyInitialized) {
      final target = player.body.position.clone()..add(Vector2(0, -8));
      if (position.distanceTo(target) < 24) {
        player.takeDamage(damage);
        game.triggerHitStop();
        _explode();
        return;
      }
    }

    if (_life <= 0) {
      _explode();
    }
  }

  void _explode() {
    if (_exploding) return;
    _exploding = true;
    velocity.setZero();
    size = Vector2(48, 48);
    _explosionTimer = 0.42;
    if (_explosion == null) {
      removeFromParent();
      return;
    }
    animation = _explosion;
    animationTicker?.reset();
  }
}
