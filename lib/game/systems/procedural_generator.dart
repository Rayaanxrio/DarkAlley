import 'dart:math';
import 'package:flame/components.dart';
import '../dark_alley_game.dart';
import '../components/cinematic_boss.dart';
import '../components/checkpoint_flag.dart';
import '../components/enemy.dart';
import '../components/floor_tile.dart';
import '../components/gangster_enemy.dart';
import '../components/microwave_enemy.dart';
import '../components/npc.dart';
import '../components/zombie_enemy.dart';
import 'ai_director.dart';

class ProceduralGenerator {
  ProceduralGenerator({required this.game});

  final DarkAlleyGame game;
  final Random _rng = Random();

  static const double floorY = 176.0;
  static const double chunkWidth = 640.0;
  static const double tileSize = 32.0;
  static const double enemySpawnY = 140.0;

  double _lastChunkX = 0;
  double _nextCheckpointX = 960;
  final List<Component> _tracked = [];

  double groundYAt(double x) {
    FloorTile? nearest;
    var nearestDistance = double.infinity;
    for (final c in _tracked) {
      if (c is FloorTile && c.isMounted && c.isBodyInitialized) {
        final distance = (c.body.position.x - x).abs();
        if (distance < nearestDistance) {
          nearestDistance = distance;
          nearest = c;
        }
      }
    }
    return nearest?.body.position.y ?? floorY;
  }

  double spawnYForBoss(String bossType, double x) {
    // Boss bodies use center anchors. These offsets are based on their precise
    // physics hitboxes, not their full sprite art.
    return groundYAt(x) - (bossType == 'mino' ? 54 : 58);
  }

  int get activeSupportEnemyCount {
    int count = 0;
    for (final c in _tracked) {
      if (c is Enemy && c.isMounted && !c.isDead && c is! CinematicBoss) {
        count++;
      }
    }
    return count;
  }

  void generateInitialChunks() {
    _lastChunkX = -640;
    _nextCheckpointX =
        max(960, game.lastCheckpointX + game.aiDirector.checkpointSpacing);
    for (int i = 0; i < 6; i++) {
      _spawnChunk(_lastChunkX);
      _lastChunkX += chunkWidth;
    }
  }

  void update(double dt) {
    if (!game.player.isMounted || !game.player.isBodyInitialized) return;

    final px = game.player.body.position.x;

    if (px + 480 > _lastChunkX) {
      _spawnChunk(_lastChunkX);
      _lastChunkX += chunkWidth;
    }

    _tracked.removeWhere((c) {
      if (!c.isMounted) return true;
      double cx = 0;
      if (c is FloorTile && c.isBodyInitialized) {
        cx = c.body.position.x;
      } else if (c is Enemy && c.isBodyInitialized && c is! CinematicBoss) {
        cx = c.body.position.x;
      } else if (c is AmbientNPC || c is CheckpointFlag) {
        cx = (c as PositionComponent).position.x;
      }
      if (cx != 0 && cx < px - 1200) {
        c.removeFromParent();
        return true;
      }
      return false;
    });
  }

  void _spawnChunk(double startX, {bool spawnEncounters = true}) {
    double x = startX;
    final ai = game.aiDirector;
    final gapChance = 0.1 * (ai.platformGapMultiplier - 0.5).clamp(0.0, 2.0);
    int gapLength = 0;

    while (x < startX + chunkWidth) {
      if (gapLength > 0) {
        gapLength--;
        x += tileSize;
        continue;
      }

      if (startX > chunkWidth &&
          x < startX + chunkWidth - tileSize * 3 &&
          x < game.actEndX - 800 && // Ensure no gaps generate in the boss approach and fight arena
          _rng.nextDouble() < gapChance) {
        gapLength = _rng.nextInt(3) + 1;
        continue;
      }

      final tex = [
        'texture_16px 6.png',
        'texture_16px 7.png',
        'texture_16px 36.png',
      ][_rng.nextInt(3)];

      final tile = FloorTile(position: Vector2(x, floorY), texturePath: tex)
        ..priority = 1;
      game.world.add(tile);
      _tracked.add(tile);
      x += tileSize;
    }

    _spawnCheckpoints(startX);
    if (spawnEncounters) {
      _spawnAiEncounter(startX);
    }
  }

  void _spawnCheckpoints(double startX) {
    if (game.isBossActive || game.aiDirector.tension > 78) {
      _nextCheckpointX = max(_nextCheckpointX, startX + chunkWidth);
      return;
    }
    while (
        _nextCheckpointX >= startX && _nextCheckpointX < startX + chunkWidth) {
      if ((_nextCheckpointX - game.lastCheckpointX).abs() < 300) {
        _nextCheckpointX = game.lastCheckpointX + 300;
        continue;
      }
      final groundY = groundYAt(_nextCheckpointX) - 16.0;
      final checkpoint = CheckpointFlag(
        position: Vector2(_nextCheckpointX, groundY),
      )..priority = 3;
      game.world.add(checkpoint);
      _tracked.add(checkpoint);
      _nextCheckpointX += game.aiDirector.checkpointSpacing.clamp(300, 900);
    }
  }

  void _spawnAiEncounter(double startX) {
    if (startX <= chunkWidth * 2) return;

    final ai = game.aiDirector;
    final plan = ai.buildEncounter(_rng);
    final maxEnemies = plan.count;

    for (int i = 0; i < maxEnemies; i++) {
      if (_rng.nextDouble() < ai.spawnChance) {
        _spawnEnemy(startX, plan, index: i, total: maxEnemies);
      }
    }

    if (_rng.nextDouble() < ai.npcChaosLevel) {
      final pose = _rng.nextDouble() < ai.npcChaosLevel * 0.45
          ? AmbientNpcPose.lying
          : AmbientNpcPose.idle;
      final npc = AmbientNPC(
        position: Vector2(startX + 120 + _rng.nextDouble() * 420, floorY - 16),
        npcType: ai.chooseHomelessVariant(_rng),
        pose: pose,
      )..priority = 2;
      game.world.add(npc);
      _tracked.add(npc);
    }
  }

  void _spawnEnemy(
    double startX,
    AiEncounterPlan plan, {
    int index = 0,
    int total = 1,
  }) {
    if (plan.enemies.isEmpty) return;
    final spread = _formationOffset(plan.formation, index, total);
    final pos = Vector2(
      startX + 320 + spread + _rng.nextDouble() * 50 - 25,
      enemySpawnY,
    );

    final type = plan.generatedByGemini
        ? plan.enemies[index.clamp(0, plan.enemies.length - 1)]
        : plan.enemies[_rng.nextInt(plan.enemies.length)];
    Component entity = switch (type) {
      'gangster' => GangsterEnemy(position: pos),
      'microwave' => MicrowaveEnemy(position: pos),
      _ => ZombieEnemy(
          position: pos,
          variant: game.aiDirector.chooseZombieVariant(_rng),
        ),
    };

    entity.priority = 2;
    game.world.add(entity);
    _tracked.add(entity);
  }

  double _formationOffset(String formation, int index, int total) {
    if (total <= 1) return 0;
    final normalized = index / (total - 1);
    return switch (formation) {
      'pincer' => index.isEven ? -260 + normalized * 90 : 260 - normalized * 90,
      'frontload' => -170 + index * 55,
      'backload' => 80 + index * 70,
      'line' => (normalized - 0.5) * 280,
      _ => (normalized - 0.5) * 220 + (index.isOdd ? 28 : -28),
    };
  }

  void resetAroundCheckpoint(double checkpointX) {
    _tracked.removeWhere((c) {
      if (c.isMounted) {
        c.removeFromParent();
      }
      return true;
    });

    _lastChunkX = checkpointX - chunkWidth * 2;
    _nextCheckpointX =
        checkpointX + game.aiDirector.checkpointSpacing.clamp(300, 900);

    for (int i = 0; i < 6; i++) {
      _spawnChunk(_lastChunkX, spawnEncounters: false);
      _lastChunkX += chunkWidth;
    }
  }

  void clearNormalEnemies() {
    _tracked.removeWhere((c) {
      if (c is Enemy && c is! CinematicBoss && c.isMounted) {
        c.removeFromParent();
        return true;
      }
      return false;
    });
  }

  void spawnBossSupport(String type, double bossX) {
    if (activeSupportEnemyCount >= 2) return;
    final x = bossX - 220 + _rng.nextDouble() * 440;
    final pos = Vector2(x, groundYAt(x) - 36);
    final Component entity = switch (type) {
      'gangster' => GangsterEnemy(position: pos),
      _ => ZombieEnemy(
          position: pos,
          variant: game.aiDirector.chooseZombieVariant(_rng),
        ),
    };
    entity.priority = 2;
    game.world.add(entity);
    _tracked.add(entity);
  }

  Enemy spawnLevelBoss(double x, {bool isFinalBoss = false}) {
    final decision = game.aiDirector.bossDecision;
    final bossY = spawnYForBoss(decision.bossType, x);
    final boss = switch (decision.bossType) {
      'mino' => MinoBoss(
          position: Vector2(x, bossY),
          aggressionMultiplier: decision.phaseAggressionMultiplier,
        ),
      _ => DaemonBoss(
          position: Vector2(x, bossY),
          aggressionMultiplier: decision.phaseAggressionMultiplier,
        ),
    }
      ..priority = 3;
    game.world.add(boss);
    _tracked.add(boss);
    return boss;
  }
}
