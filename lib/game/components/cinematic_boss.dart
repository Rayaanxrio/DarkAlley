import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame_forge2d/flame_forge2d.dart';

import 'enemy.dart';

abstract class CinematicBoss extends Enemy {
  CinematicBoss({
    required super.position,
    required this.bossType,
    required this.bossName,
    required this.aggressionMultiplier,
  });

  final String bossType;
  final String bossName;
  final double aggressionMultiplier;
  int bossPhase = 1;
  double fightTime = 0;
  bool introLocked = true;
  bool phaseTransitionLocked = false;
  double _introTimer = 1.8;
  double _attackTimer = 0;
  bool _damageApplied = false;
  double _phaseLockTimer = 0;
  double _healthShakeTimer = 0;

  double get healthRatio => (health / maxHealth).clamp(0.0, 1.0);
  bool get showBossHealth => isMounted && !isDead;
  double get healthShake => _healthShakeTimer;
  EnemyState get attackState;
  double get baseCooldown;
  double get damageFrameTime;
  double get attackReach;
  double get knockbackPower;

  @override
  void faceTowardPlayer(double dirX) {
    if (dirX < -5) {
      facingRight = false;
      animGroup.scale.x = 1;
    } else if (dirX > 5) {
      facingRight = true;
      animGroup.scale.x = -1;
    }
  }

  @override
  void updateBehavior(double dt) {
    fightTime += dt;
    if (_healthShakeTimer > 0) _healthShakeTimer -= dt;
    _updatePhase();
    if (game.player.isMounted && game.player.isBodyInitialized) {
      final dirX = game.player.body.position.x - body.position.x;
      faceTowardPlayer(dirX);
    }

    if (introLocked) {
      _introTimer -= dt;
      body.linearVelocity = Vector2.zero();
      animGroup.current = EnemyState.idle;
      if (_introTimer <= 0) {
        introLocked = false;
        game.endBossIntro();
      }
      return;
    }

    if (phaseTransitionLocked) {
      _phaseLockTimer -= dt;
      body.linearVelocity = Vector2.zero();
      if (_phaseLockTimer <= 0) phaseTransitionLocked = false;
      return;
    }

    if (animGroup.current == attackState) {
      _attackTimer += dt;
      if (!_damageApplied && _attackTimer >= damageFrameTime) {
        _damageApplied = true;
        applyBossDamage();
      }
      if (animGroup.animationTicker?.done() ?? false) {
        animGroup.current = EnemyState.idle;
        attackCooldown = currentCooldown;
        _attackTimer = 0;
        _damageApplied = false;
      }
      return;
    }

    final playerPos = game.player.body.position;
    final toPlayer = playerPos - body.position;
    final dist = toPlayer.length;
    final dirX = toPlayer.x;

    if (attackCooldown > 0) {
      if (dist > attackRange * 0.85) {
        final moveDir = dirX > 0 ? 1.0 : -1.0;
        body.linearVelocity =
            Vector2(moveDir * speed * 0.72, body.linearVelocity.y);
        animGroup.current = EnemyState.walk;
      } else {
        body.linearVelocity = Vector2.zero();
        animGroup.current = EnemyState.idle;
      }
      return;
    }

    if (dist <= attackRange) {
      startBossAttack();
      return;
    }

    final moveDir = dirX > 0 ? 1.0 : -1.0;
    body.linearVelocity = Vector2(moveDir * speed, body.linearVelocity.y);
    animGroup.current = EnemyState.walk;
  }

  double get currentCooldown {
    final phaseReduction = (bossPhase - 1) * 0.34 * aggressionMultiplier;
    return (baseCooldown - phaseReduction).clamp(1.15, 4.0).toDouble();
  }

  void startBossAttack() {
    body.linearVelocity = Vector2.zero();
    animGroup.current = attackState;
    animGroup.animationTicker?.reset();
    _attackTimer = 0;
    _damageApplied = false;
  }

  void applyBossDamage() {
    final player = game.player;
    if (!player.isMounted || !player.isBodyInitialized) return;
    final toPlayer = player.body.position - body.position;
    final inFront = facingRight ? toPlayer.x > -12 : toPlayer.x < 12;
    final phaseReach = attackReach + (bossPhase - 1) * 16;
    if (inFront && toPlayer.length < phaseReach) {
      player.takeDamage(attackDamage);
      final dir = toPlayer.x >= 0 ? 1.0 : -1.0;
      player.body.applyLinearImpulse(Vector2(dir * knockbackPower, -28000));
      game.triggerBossImpact();
    }
  }

  void _updatePhase() {
    final nextPhase = healthRatio < 0.25
        ? 4
        : healthRatio < 0.5
            ? 3
            : healthRatio < 0.75
                ? 2
                : 1;
    if (nextPhase != bossPhase) {
      bossPhase = nextPhase;
      speed *= 1.08;
      phaseTransitionLocked = true;
      _phaseLockTimer = 0.65;
      game.onBossPhaseChanged(this);
    }
  }

  @override
  void takeDamage(double amount) {
    final before = health;
    super.takeDamage(amount);
    if (health < before) {
      _healthShakeTimer = 0.28;
      if (!isDead && animGroup.current != attackState) {
        animGroup.current = EnemyState.hurt;
        animGroup.animationTicker?.reset();
      }
    }
  }

  Future<SpriteAnimation> loadFolderAnimation({
    required String folder,
    required String prefix,
    required int count,
    required double stepTime,
    required bool loop,
  }) async {
    final frames = <Sprite>[];
    for (int i = 1; i <= count; i++) {
      frames.add(await Sprite.load('$folder/${prefix}_$i.png'));
    }
    return SpriteAnimation.spriteList(frames, stepTime: stepTime, loop: loop);
  }
}

class DaemonBoss extends CinematicBoss {
  DaemonBoss({
    required super.position,
    required super.aggressionMultiplier,
  }) : super(bossType: 'daemon', bossName: 'DAEMON');

  @override
  Vector2 get renderSize => Vector2(210, 170);

  @override
  EnemyState get attackState => EnemyState.cleave;

  @override
  double get baseCooldown => 3.4;

  @override
  double get damageFrameTime => 0.42;

  @override
  double get attackReach => 138;

  @override
  double get knockbackPower => 52000;

  @override
  Body createBody() {
    final shape = PolygonShape()..setAsBox(30, 58, Vector2(0, -8), 0);
    final fixtureDef = FixtureDef(shape, density: 1, friction: 0.4);
    final bodyDef = BodyDef(
      position: position,
      type: BodyType.dynamic,
      fixedRotation: true,
    );
    return world.createBody(bodyDef)..createFixture(fixtureDef);
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    health = 520 * game.aiDirector.enemyHealthMultiplier;
    maxHealth = health;
    speed = 44 * aggressionMultiplier;
    attackRange = 118;
    chaseRange = 520;
    attackDamage = 27 * game.aiDirector.enemyDamageMultiplier;
    final base = 'Bosses/Deamon_bose';
    setupAnimGroup({
      EnemyState.idle: await loadFolderAnimation(
        folder: '$base/01_demon_idle',
        prefix: 'demon_idle',
        count: 6,
        stepTime: 0.11,
        loop: true,
      ),
      EnemyState.walk: await loadFolderAnimation(
        folder: '$base/02_demon_walk',
        prefix: 'demon_walk',
        count: 12,
        stepTime: 0.07,
        loop: true,
      ),
      EnemyState.cleave: await loadFolderAnimation(
        folder: '$base/03_demon_cleave',
        prefix: 'demon_cleave',
        count: 15,
        stepTime: 0.055,
        loop: false,
      ),
      EnemyState.hurt: await loadFolderAnimation(
        folder: '$base/04_demon_take_hit',
        prefix: 'demon_take_hit',
        count: 5,
        stepTime: 0.07,
        loop: false,
      ),
      EnemyState.death: await loadFolderAnimation(
        folder: '$base/05_demon_death',
        prefix: 'demon_death',
        count: 22,
        stepTime: 0.07,
        loop: false,
      ),
    });
    animGroup.position = Vector2(0, 50);
  }
}

class MinoBoss extends CinematicBoss {
  MinoBoss({
    required super.position,
    required super.aggressionMultiplier,
  }) : super(bossType: 'mino', bossName: 'MINO');

  final Random _rng = Random();

  @override
  Vector2 get renderSize => Vector2(190, 155);

  @override
  EnemyState get attackState => EnemyState.attack;

  @override
  double get baseCooldown => 2.8;

  @override
  double get damageFrameTime => 0.34;

  @override
  double get attackReach => 118;

  @override
  double get knockbackPower => 64000;

  @override
  Body createBody() {
    final shape = PolygonShape()..setAsBox(28, 54, Vector2(0, -6), 0);
    final fixtureDef = FixtureDef(shape, density: 1, friction: 0.45);
    final bodyDef = BodyDef(
      position: position,
      type: BodyType.dynamic,
      fixedRotation: true,
    );
    return world.createBody(bodyDef)..createFixture(fixtureDef);
  }

  @override
  void startBossAttack() {
    final chargeUnlocked = bossPhase >= 3;
    if (chargeUnlocked && _rng.nextDouble() < 0.32 * aggressionMultiplier) {
      final dir = facingRight ? 1.0 : -1.0;
      body.linearVelocity = Vector2(dir * speed * 2.8, body.linearVelocity.y);
    }
    super.startBossAttack();
  }

  @override
  void applyBossDamage() {
    super.applyBossDamage();
    if (bossPhase >= 2 && _rng.nextDouble() < 0.22 * aggressionMultiplier) {
      attackCooldown = 0.25;
    }
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    health = 470 * game.aiDirector.enemyHealthMultiplier;
    maxHealth = health;
    speed = 52 * aggressionMultiplier;
    attackRange = 104;
    chaseRange = 500;
    attackDamage = 31 * game.aiDirector.enemyDamageMultiplier;
    const base = 'Bosses/mino_boss/animations';
    setupAnimGroup({
      EnemyState.idle: await loadFolderAnimation(
        folder: '$base/idle',
        prefix: 'idle',
        count: 16,
        stepTime: 0.07,
        loop: true,
      ),
      EnemyState.walk: await loadFolderAnimation(
        folder: '$base/walk',
        prefix: 'walk',
        count: 12,
        stepTime: 0.065,
        loop: true,
      ),
      EnemyState.attack: await loadFolderAnimation(
        folder: '$base/atk_1',
        prefix: 'atk_1',
        count: 16,
        stepTime: 0.05,
        loop: false,
      ),
      EnemyState.hurt: await loadFolderAnimation(
        folder: '$base/idle',
        prefix: 'idle',
        count: 4,
        stepTime: 0.05,
        loop: false,
      ),
      EnemyState.death: await loadFolderAnimation(
        folder: '$base/idle',
        prefix: 'idle',
        count: 8,
        stepTime: 0.08,
        loop: false,
      ),
    });
    animGroup.position = Vector2(0, 48);
  }
}
