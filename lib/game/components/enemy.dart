import 'package:flame/components.dart';
import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter/material.dart';
import '../dark_alley_game.dart';

enum EnemyState {
  idle,
  walk,
  chase,
  attack,
  cleave,
  shoot,
  reload,
  open,
  close,
  cooldown,
  runAway,
  hurt,
  death,
}

abstract class Enemy extends BodyComponent<DarkAlleyGame>
    with ContactCallbacks {
  Enemy({required this.position});

  @override
  final Vector2 position;
  double health = 100;
  double maxHealth = 100;
  double speed = 20.0;
  double attackRange = 45.0;
  double chaseRange = 350.0;
  double attackDamage = 10.0;
  double attackCooldownBase = 2.0;
  bool isBodyInitialized = false;
  bool facingRight = false;
  bool _isDead = false;
  double _hurtTimer = 0.0;
  double attackCooldown = 0.0;

  bool get isDead => _isDead;

  late SpriteAnimationGroupComponent<EnemyState> animGroup;

  /// Render size for the sprite (visual only, does not affect hitbox)
  Vector2 get renderSize => Vector2(80, 80);

  void faceTowardPlayer(double dirX) {
    if (dirX > 5) {
      facingRight = true;
      animGroup.scale.x = 1;
    } else if (dirX < -5) {
      facingRight = false;
      animGroup.scale.x = -1;
    }
  }

  void applyAiScaling() {
    final ai = game.aiDirector;
    maxHealth *= ai.enemyHealthMultiplier;
    health *= ai.enemyHealthMultiplier;
    speed *= ai.enemySpeedMultiplier;
    attackDamage *= ai.enemyDamageMultiplier;
    attackCooldownBase *= ai.enemyCooldownReduction;
  }

  @override
  void onMount() {
    super.onMount();
    renderBody = false;
    isBodyInitialized = true;
  }

  @override
  Body createBody() {
    // Standard enemy hitbox: 20x40 (half-extents 10x20)
    final shape = PolygonShape()..setAsBox(10.0, 20.0, Vector2.zero(), 0);
    final fixtureDef = FixtureDef(shape, density: 1.0, friction: 0.3);
    final bodyDef = BodyDef(
      position: position,
      type: BodyType.dynamic,
      fixedRotation: true,
    );
    return world.createBody(bodyDef)..createFixture(fixtureDef);
  }

  /// Subclasses call this in onLoad after loading animations
  void setupAnimGroup(Map<EnemyState, SpriteAnimation> anims) {
    animGroup = SpriteAnimationGroupComponent<EnemyState>(
      animations: anims,
      current: EnemyState.idle,
      size: renderSize,
      anchor: Anchor.bottomCenter,
      position: Vector2(0, 20),
    );
    add(animGroup);

    // Add health bar above enemy
    add(_EnemyHealthBar(enemy: this));
  }

  void takeDamage(double amount) {
    if (_isDead) return;
    health -= amount;
    _hurtTimer = 0.3;
    if (health <= 0) {
      _isDead = true;
      health = 0;
      animGroup.current = EnemyState.death;
      animGroup.animationTicker?.reset();
      // Stop all movement
      body.linearVelocity = Vector2.zero();
      // Remove after death animation
      Future.delayed(const Duration(milliseconds: 900), () {
        if (isMounted) removeFromParent();
      });
    } else {
      animGroup.current = EnemyState.hurt;
      animGroup.animationTicker?.reset();
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!isBodyInitialized) return;

    // Apply manual gravity since world gravity is zero
    if (body.bodyType == BodyType.dynamic) {
      body.linearVelocity.y =
          (body.linearVelocity.y + 2400.0 * dt).clamp(-1000.0, 1000.0);
    }

    if (_isDead) {
      body.linearVelocity = Vector2(0, body.linearVelocity.y);
      return;
    }
    if (!game.player.isBodyInitialized) return;

    _hurtTimer -= dt;
    attackCooldown -= dt;

    // Don't act during hurt
    if (_hurtTimer > 0) {
      if (animGroup.current == EnemyState.hurt &&
          (animGroup.animationTicker?.done() ?? true)) {
        animGroup.current = EnemyState.idle;
      }
      return;
    }

    updateBehavior(dt);
  }

  void updateBehavior(double dt) {
    final playerPos = game.player.body.position;
    final toPlayer = playerPos - body.position;
    final dist = toPlayer.length;
    final dirX = toPlayer.x;

    // Always face toward player when in range
    if (dist < chaseRange) {
      faceTowardPlayer(dirX);

      if (dist < attackRange && attackCooldown <= 0) {
        // Attack the player
        animGroup.current = EnemyState.attack;
        animGroup.animationTicker?.reset();
        attackCooldown = attackCooldownBase;
        body.linearVelocity = Vector2(0, body.linearVelocity.y);
      } else if (dist >= attackRange * 0.7) {
        // Chase the player
        final moveDir = dirX > 0 ? 1.0 : -1.0;
        body.linearVelocity = Vector2(moveDir * speed, body.linearVelocity.y);
        // Only switch to walk if not playing attack
        if (animGroup.current != EnemyState.attack ||
            (animGroup.animationTicker?.done() ?? true)) {
          animGroup.current = EnemyState.walk;
        }
      } else {
        body.linearVelocity = Vector2(0, body.linearVelocity.y);
      }
    } else {
      // Idle when player is far
      body.linearVelocity = Vector2(0, body.linearVelocity.y);
      if (animGroup.current != EnemyState.attack ||
          (animGroup.animationTicker?.done() ?? true)) {
        animGroup.current = EnemyState.idle;
      }
    }
  }

  @override
  void beginContact(Object other, Contact contact) {}

  @override
  void endContact(Object other, Contact contact) {}
}

/// Small health bar rendered above enemy sprite
class _EnemyHealthBar extends PositionComponent
    with HasGameReference<DarkAlleyGame>, ParentIsA<Enemy> {
  _EnemyHealthBar({required this.enemy});
  final Enemy enemy;

  @override
  Future<void> onLoad() async {
    // Position above the enemy sprite
    position = Vector2(0, -(enemy.renderSize.y / 2) - 8);
    size = Vector2(40, 4);
    anchor = Anchor.center;
  }

  @override
  void render(Canvas canvas) {
    if (enemy.isDead) return;
    final ratio = (enemy.health / enemy.maxHealth).clamp(0.0, 1.0);
    if (ratio >= 1.0) return; // Don't show full health

    // Background
    canvas.drawRect(
      Rect.fromLTWH(-20, -2, 40, 4),
      Paint()..color = const Color(0x88000000),
    );
    // Health fill
    final color = ratio > 0.5
        ? const Color(0xFF00FF44)
        : ratio > 0.25
            ? const Color(0xFFFFAA00)
            : const Color(0xFFFF2222);
    canvas.drawRect(
      Rect.fromLTWH(-20, -2, 40 * ratio, 4),
      Paint()..color = color,
    );
    // Border
    canvas.drawRect(
      Rect.fromLTWH(-20, -2, 40, 4),
      Paint()
        ..color = const Color(0x44FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5,
    );
  }
}
