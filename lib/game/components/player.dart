import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flame/components.dart';
import 'package:flame/particles.dart';
import 'package:flame_forge2d/flame_forge2d.dart' hide Particle;
import 'package:flutter/services.dart';
import '../../core/config.dart';
import '../dark_alley_game.dart';
import 'floor_tile.dart';
import 'enemy.dart';

enum PlayerState {
  idle,
  run,
  jump,
  fall,
  attack,
  crouch,
  hurt,
  death,
  dash,
  crouchAttack
}

class Player extends BodyComponent<DarkAlleyGame>
    with KeyboardHandler, ContactCallbacks {
  Player({required this.position});

  @override
  final Vector2 position;

  late final SpriteAnimationGroupComponent<PlayerState> _anim;

  // ── Physics state variables ──────────────────────────────────────────────
  double _coyoteTimer = 0.0;
  double _jumpBuffer = 0.0;
  double _jumpReleaseTimer = 0.0;
  bool _jumpHeld = false;
  bool _grounded = false;
  bool _isTouchingFloorDirectly = false;
  bool isBodyInitialized = false;
  bool _isDead = false;
  bool _isJumping = false; // true from jump impulse until landing

  // ── Input variables ───────────────────────────────────────────────────────
  int _keyboardHInput = 0;
  int _mobileHInput = 0;
  int get _hInput => _keyboardHInput != 0 ? _keyboardHInput : _mobileHInput;

  bool _wantAttack = false;
  bool _wantCrouch = false;
  bool _wantDash = false;
  bool _facingRight = true;

  // ── Stats ──────────────────────────────────────────────────────────────────
  double health = 100.0;
  double maxHealth = 100.0;
  double _hurtTimer = 0.0;
  double _time = 0.0;
  double _dashTimer = 0.0;
  double _dashCooldownTimer = 0.0;
  bool _isDashing = false;
  int _groundContacts = 0;

  // ── Metrics for AI Director ───────────────────────────────────────────────
  int killCount = 0;
  int deathCount = 0;
  double damageDealt = 0;
  double damageTaken = 0;
  int attackAttempts = 0;
  int jumpAttempts = 0;
  int failedJumps = 0;
  int dashUsage = 0;
  int crouchUsage = 0;
  int comboCount = 0;

  // ── Reward State ──────────────────────────────────────────────────────────
  double _speedMultiplier = 1.0;
  double _damageMultiplier = 1.0;
  double _speedMultiplierTimer = 0.0;
  double _damageMultiplierTimer = 0.0;

  // ── Getters ───────────────────────────────────────────────────────────────
  bool get isGrounded => _grounded;
  bool get isTouchingFloorDirectly => _isTouchingFloorDirectly;
  Vector2 get velocity =>
      isBodyInitialized ? body.linearVelocity : Vector2.zero();
  PlayerState get currentState => _anim.current ?? PlayerState.idle;

  // ── Input API ─────────────────────────────────────────────────────────────
  void setHorizontalInput(int dir) => _mobileHInput = dir;
  void setJumpHeld(bool held) => _jumpHeld = held;

  void requestJump() {
    if (!_isDead) {
      _jumpBuffer = PlayerPhysicsConfig.jumpBufferTime;
      jumpAttempts++;
    }
  }

  void requestAttack() {
    if (!_isDead) {
      _wantAttack = true;
      attackAttempts++;
    }
  }

  void setCrouch(bool crouch) {
    if (!_isDead) {
      _wantCrouch = crouch;
      if (crouch) crouchUsage++;
    }
  }

  void requestDash() {
    if (!_isDead && !_isDashing && _dashCooldownTimer <= 0) {
      _wantDash = true;
      dashUsage++;
      game.onPlayerDashCount(dashUsage);
    }
  }

  void applySpeedMultiplier(double multiplier, double duration) {
    _speedMultiplier = multiplier;
    _speedMultiplierTimer = duration;
  }

  void applyDamageMultiplier(double multiplier, double duration) {
    _damageMultiplier = multiplier;
    _damageMultiplierTimer = duration;
  }

  void restoreHealth(double amount) {
    health = (health + amount).clamp(0, maxHealth);
  }

  void restoreStamina(double amount) {
    // Placeholder for future stamina logic
  }

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  @override
  void onMount() {
    super.onMount();
    renderBody = false;
    isBodyInitialized = true;
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    final idle = await _load('idle.png', 4);
    final run = await _load('run.png', 8);
    final jump = await _load('jump.png', 3);
    final fall = await _load('fall.png', 2);
    final attack = await _load('attack.png', 8, stepTime: 0.06, loop: false);
    final hurt = await _load('hurt.png', 1, stepTime: 0.3, loop: false);
    final death = await _load('death.png', 8, stepTime: 0.12, loop: false);
    final crouch = await _load('crouch.png', 3, loop: false);
    final crouchAttack =
        await _load('crouch-attack.png', 5, loop: false, stepTime: 0.08);
    final dash = await _load('run.png', 8, stepTime: 0.03);

    _anim = SpriteAnimationGroupComponent<PlayerState>(
      animations: {
        PlayerState.idle: idle,
        PlayerState.run: run,
        PlayerState.jump: jump,
        PlayerState.fall: fall,
        PlayerState.attack: attack,
        PlayerState.hurt: hurt,
        PlayerState.death: death,
        PlayerState.crouch: crouch,
        PlayerState.dash: dash,
        PlayerState.crouchAttack: crouchAttack,
      },
      current: PlayerState.idle,
      size: Vector2(128.0, 96.0),
      anchor: Anchor.center,
    );
    add(_anim);
  }

  Future<SpriteAnimation> _load(
    String file,
    int frames, {
    bool loop = true,
    double stepTime = 0.08,
  }) async {
    final sheet = await game.images.load('Player Sprite/spritesheets/$file');
    return SpriteAnimation.fromFrameData(
      sheet,
      SpriteAnimationData.sequenced(
        amount: frames,
        stepTime: stepTime,
        textureSize: Vector2(128, 96),
        loop: loop,
      ),
    );
  }

  @override
  Body createBody() {
    final box = PolygonShape()..setAsBox(14.0, 30.0, Vector2(0, 0.0), 0);
    final feet = CircleShape()
      ..radius = 16.0
      ..position.setValues(0, 28.0);

    final bd = BodyDef(
      type: BodyType.dynamic,
      position: position,
      fixedRotation: true,
      linearDamping: 0.0,
    );

    final body = world.createBody(bd);
    // Gravity is handled manually in update() — world gravity is set to zero

    body
        .createFixture(
            FixtureDef(box, density: 1.0, friction: 0.0, restitution: 0.0))
        .userData = 'body';
    body
        .createFixture(
            FixtureDef(feet, density: 1.0, friction: 0.2, restitution: 0.0))
        .userData = 'feet';

    return body;
  }

  @override
  bool onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    if (_isDead) {
      return super.onKeyEvent(event, keysPressed);
    }

    int h = 0;
    if (keysPressed.contains(LogicalKeyboardKey.keyA) ||
        keysPressed.contains(LogicalKeyboardKey.arrowLeft)) {
      h = -1;
    }
    if (keysPressed.contains(LogicalKeyboardKey.keyD) ||
        keysPressed.contains(LogicalKeyboardKey.arrowRight)) {
      h = 1;
    }
    _keyboardHInput = h;

    bool jumpPressed = keysPressed.contains(LogicalKeyboardKey.keyW) ||
        keysPressed.contains(LogicalKeyboardKey.space) ||
        keysPressed.contains(LogicalKeyboardKey.arrowUp);
    if (jumpPressed) {
      requestJump();
    }
    setJumpHeld(jumpPressed);

    if (keysPressed.contains(LogicalKeyboardKey.keyJ)) {
      _wantAttack = true;
    }
    _wantCrouch = keysPressed.contains(LogicalKeyboardKey.keyS) ||
        keysPressed.contains(LogicalKeyboardKey.arrowDown);

    if (keysPressed.contains(LogicalKeyboardKey.shiftLeft) ||
        keysPressed.contains(LogicalKeyboardKey.keyL)) {
      requestDash();
    }

    return super.onKeyEvent(event, keysPressed);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_isDead) return;
    _time += dt;

    // ── Timers ──────────────────────────────────────────────────────────
    if (_hurtTimer > 0) {
      _hurtTimer -= dt;
      _anim.opacity = (_time * 15).toInt() % 2 == 0 ? 0.3 : 1.0;
    } else {
      _anim.opacity = 1.0;
    }
    if (_dashCooldownTimer > 0) _dashCooldownTimer -= dt;
    if (_jumpReleaseTimer > 0) _jumpReleaseTimer -= dt;
    if (_speedMultiplierTimer > 0) {
      _speedMultiplierTimer -= dt;
      if (_speedMultiplierTimer <= 0) _speedMultiplier = 1.0;
    }
    if (_damageMultiplierTimer > 0) {
      _damageMultiplierTimer -= dt;
      if (_damageMultiplierTimer <= 0) _damageMultiplier = 1.0;
    }

    // ── Grounding ───────────────────────────────────────────────────────
    _isTouchingFloorDirectly = false;
    if (isBodyInitialized) {
      for (final contact in body.contacts) {
        if (contact.isTouching()) {
          if (contact.fixtureA.userData == 'feet' ||
              contact.fixtureB.userData == 'feet') {
            _isTouchingFloorDirectly = true;
            break;
          }
        }
      }
    }
    if (_isTouchingFloorDirectly && _jumpReleaseTimer <= 0) {
      _grounded = true;
      _coyoteTimer = PlayerPhysicsConfig.coyoteTime;
    } else {
      _grounded = false;
      if (_coyoteTimer > 0) _coyoteTimer -= dt;
    }
    if (body.position.y > PlayerPhysicsConfig.fallDeathY) _triggerFallDeath();

    bool effectiveGrounded =
        (_grounded || _coyoteTimer > 0) && body.linearVelocity.y >= -1.0;

    // ── Movement & Dash ─────────────────────────────────────────────────
    if (_isDashing) {
      _dashTimer -= dt;
      final dir = _facingRight ? 1.0 : -1.0;
      body.linearVelocity = Vector2(dir * PlayerPhysicsConfig.dashSpeed, 0);
      if (_dashTimer <= 0) {
        _isDashing = false;
        _dashCooldownTimer = PlayerPhysicsConfig.dashCooldown;
      }
    } else if (_wantDash && _dashCooldownTimer <= 0) {
      _isDashing = true;
      _dashTimer = PlayerPhysicsConfig.dashDuration;
      _wantDash = false;
    } else {
      double targetVX = _hInput *
          (_wantCrouch
              ? PlayerPhysicsConfig.maxRunSpeed * 0.5
              : PlayerPhysicsConfig.maxRunSpeed);
      targetVX *= _speedMultiplier;
      double currentVX = body.linearVelocity.x;
      double accel = effectiveGrounded
          ? PlayerPhysicsConfig.acceleration
          : PlayerPhysicsConfig.airAcceleration;
      double friction = effectiveGrounded
          ? PlayerPhysicsConfig.groundFriction
          : PlayerPhysicsConfig.airFriction;

      if (_hInput != 0) {
        currentVX += _hInput * accel * dt;
        if (_hInput > 0 && currentVX > targetVX) currentVX = targetVX;
        if (_hInput < 0 && currentVX < targetVX) currentVX = targetVX;
      } else {
        if (currentVX > 0) {
          currentVX -= friction * dt;
          if (currentVX < 0) currentVX = 0;
        } else if (currentVX < 0) {
          currentVX += friction * dt;
          if (currentVX > 0) currentVX = 0;
        }
      }
      body.linearVelocity = Vector2(currentVX, body.linearVelocity.y);
    }

    // ── Jump (BEFORE gravity so impulse isn't cancelled same frame) ─────
    if (_jumpBuffer > 0) {
      _jumpBuffer -= dt;
      if (effectiveGrounded) {
        body.linearVelocity =
            Vector2(body.linearVelocity.x, PlayerPhysicsConfig.jumpVelocity);
        _grounded = false;
        _isTouchingFloorDirectly = false;
        _jumpReleaseTimer = 0.08;
        _coyoteTimer = 0;
        _jumpBuffer = 0;
        _isJumping = true;
        _anim.current = PlayerState.jump;
        _anim.animationTicker?.reset();
        _spawnDust(body.position, isJump: true);
      }
    }
    // Clear jump flag when player lands
    if (_isJumping && _grounded && body.linearVelocity.y >= -1.0) {
      _isJumping = false;
    }

    // ── Gravity (skipped when grounded) ──────────────────────────────────
    if (!_isDashing && !_grounded) {
      double gravityToApply = PlayerPhysicsConfig.gravity;
      if (body.linearVelocity.y > 0) {
        gravityToApply *= 1.8; // Fall faster
      } else if (body.linearVelocity.y < 0 && !_jumpHeld) {
        gravityToApply *= 1.3; // Mild jump-cut (reduced from 1.8)
      }
      body.linearVelocity += Vector2(0, gravityToApply * dt);
      if (body.linearVelocity.y > PlayerPhysicsConfig.maxFallSpeed) {
        body.linearVelocity.y = PlayerPhysicsConfig.maxFallSpeed;
      }
    }

    // ── Attack ──────────────────────────────────────────────────────────
    if (_wantAttack) {
      _wantAttack = false;
      _triggerAttack();
    }

    // ── Facing direction ────────────────────────────────────────────────
    if (_hInput > 0 && !_facingRight) {
      _facingRight = true;
      _anim.scale.x = 1;
    }
    if (_hInput < 0 && _facingRight) {
      _facingRight = false;
      _anim.scale.x = -1;
    }

    _updateAnim();
  }

  void _updateAnim() {
    if ((_anim.current == PlayerState.attack ||
            _anim.current == PlayerState.crouchAttack ||
            _anim.current == PlayerState.hurt) &&
        (_anim.animationTicker?.done() == false)) {
      return;
    }
    if (_anim.current == PlayerState.death) return;

    bool effectiveGrounded =
        (_grounded || _coyoteTimer > 0) && body.linearVelocity.y >= -1.0;

    if (_isDashing) {
      _anim.current = PlayerState.dash;
    } else if (_wantCrouch && effectiveGrounded) {
      _anim.current = PlayerState.crouch;
    } else if (effectiveGrounded) {
      _isJumping = false;
      if (body.linearVelocity.x.abs() > 15.0) {
        _anim.current = PlayerState.run;
      } else {
        _anim.current = PlayerState.idle;
      }
    } else if (_isJumping) {
      // Hold jump animation for the entire upward arc — switch to fall only when descending
      if (body.linearVelocity.y > 50.0) {
        _isJumping = false;
        _anim.current = PlayerState.fall;
      } else {
        _anim.current = PlayerState.jump;
      }
    } else {
      _anim.current = PlayerState.fall;
    }
  }

  void _triggerAttack() {
    bool effectiveGrounded =
        (_grounded || _coyoteTimer > 0) && body.linearVelocity.y >= -1.0;
    _anim.current = (_wantCrouch && effectiveGrounded)
        ? PlayerState.crouchAttack
        : PlayerState.attack;
    _anim.animationTicker?.reset();
    final dir = _facingRight ? 1.0 : -1.0;
    final rng = Random();
    for (final c in game.world.children.toList()) {
      if (c is! Enemy || !c.isMounted || !c.isBodyInitialized || c.isDead) {
        continue;
      }
      final dx = c.body.position.x - body.position.x;
      final dy = (c.body.position.y - body.position.y).abs();
      if (dx * dir > 0 && dx.abs() < 50.0 && dy < 48.0) {
        final dmg = 50.0 * _damageMultiplier;
        final wasAlive = c.health > 0;
        c.takeDamage(dmg);
        damageDealt += dmg;
        if (wasAlive && c.health <= 0) {
          killCount++;
          comboCount++;
          game.aiDirector.recordKillReward(this);
          game.onPlayerKilledEnemy(c);
        }
        c.body.applyLinearImpulse(Vector2(dir * 120, -40));
        game.world.add(
          ParticleSystemComponent(
            position: c.body.position.clone(),
            particle: Particle.generate(
              count: 12,
              lifespan: 0.35,
              generator: (i) => AcceleratedParticle(
                acceleration: Vector2(0, 20),
                speed:
                    Vector2(rng.nextDouble() * 14 - 7, rng.nextDouble() * -14),
                child: CircleParticle(
                    radius: 0.3,
                    paint: Paint()..color = const Color(0xFFFF2222)),
              ),
            ),
          ),
        );
        game.triggerHitStop();
      }
    }
  }

  @override
  void beginContact(Object other, Contact contact) {
    if (other is FloorTile &&
        _jumpReleaseTimer <= 0 &&
        body.linearVelocity.y >= -10.0) {
      if (_groundContacts == 0) _spawnDust(body.position, isJump: false);
      _groundContacts++;
      _grounded = true;
    }
    if (other is Enemy && _hurtTimer <= 0 && !_isDashing && !other.isDead) {
      _hurtTimer = 1.5;
      takeDamage(20);
      _anim.animationTicker?.reset();
      body.applyLinearImpulse(Vector2(_facingRight ? -80000 : 80000, -40000));
      game.triggerHitStop();
    }
  }

  @override
  void endContact(Object other, Contact contact) {
    if (other is FloorTile) {
      _groundContacts--;
      if (_groundContacts <= 0) {
        _groundContacts = 0;
        _grounded = false;
      }
    }
  }

  void takeDamage(double amount) {
    if (_isDead) return;
    health -= amount;
    damageTaken += amount;
    comboCount = 0;
    game.aiDirector.breakCombo();
    if (health <= 0) {
      _die();
      return;
    }
    if (health / maxHealth < 0.25) {
      game.triggerNearDeathMoment();
    }
    _anim.current = PlayerState.hurt;
  }

  void _triggerFallDeath() {
    if (!_isDead) {
      game.aiDirector.reasoningLog.add('[PLAYER] Fell out of bounds.');
      _die();
    }
  }

  void _die() {
    if (_isDead) return;
    health = 0;
    deathCount++;
    game.onPlayerDeathCue();
    _isDead = true;
    _anim.current = PlayerState.death;
    body.linearVelocity = Vector2.zero();
    Future.delayed(const Duration(milliseconds: 1000), () {
      if (game.isMounted) {
        game.showDeathMenu();
      }
    });
  }

  void resetAfterDeath() {
    _isDead = false;
    _anim.current = PlayerState.idle;
    _anim.animationTicker?.reset();
    body.linearVelocity = Vector2.zero();
    _hurtTimer = 0.0;
  }

  void _spawnDust(Vector2 pos, {required bool isJump}) {
    final rng = Random();
    int count = isJump ? 5 : 8;
    double speedY = isJump ? 10 : -10;
    game.world.add(
      ParticleSystemComponent(
        position: pos.clone()..add(Vector2(0, 48)),
        particle: Particle.generate(
          count: count,
          lifespan: 0.25,
          generator: (i) => AcceleratedParticle(
            acceleration: Vector2(0, -20),
            speed:
                Vector2(rng.nextDouble() * 40 - 20, rng.nextDouble() * speedY),
            child: CircleParticle(
                radius: 1.5, paint: Paint()..color = const Color(0xAAFFFFFF)),
          ),
        ),
      ),
    );
  }
}
