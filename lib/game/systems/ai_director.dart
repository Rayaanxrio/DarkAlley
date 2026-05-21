import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../components/player.dart';
import '../dark_alley_game.dart';
import '../../core/config.dart';

/// AI Director — observes player metrics and makes high-level gameplay decisions.
class AIDirector {
  AIDirector() {
    if (Config.useAgenticMode) {
      reasoningLog.add('[SYSTEM] Agentic Mode active.');
    } else {
      reasoningLog.add('[SYSTEM] Fixed Mode active.');
    }
  }

  // ── Analytics ─────────────────────────────────────────────────────────────
  int deaths = 0;
  int enemiesKilled = 0;
  double totalDistance = 0;
  DateTime sessionStart = DateTime.now();

  int jumpAttempts = 0;
  int failedJumps = 0;
  int dashUsage = 0;
  int crouchUsage = 0;
  int attackAttempts = 0;
  double damageDealt = 0;
  double damageTaken = 0;
  double accuracy = 0;
  double skillScore = 0;
  String playerSkill = 'Beginner';
  int retryCount = 0;
  double _lastDistance = 0;
  int _successStreak = 0;
  int maxCombo = 0;
  int score = 0;
  int upgradeTier = 0;
  double comboMultiplier = 1.0;

  // ── AI Decision State (Actions) ───────────────────────────────────────────
  int currentActIndex = 0;
  String currentActName = 'ACT 1 - The Dawn';
  String pacingPhase = 'RELIEF';
  double tension = 0;
  double actBaseDifficulty = 0.85;
  double runDistance = 0;
  double musicIntensity = 0.25;
  double difficultyMultiplier = 1.0;
  double enemySpawnRate = 0.5;
  double enemyAggression = 0.5;
  double enemyHealthMultiplier = 1.0;
  double enemyDamageMultiplier = 1.0;
  double enemySpeedMultiplier = 1.0;
  double enemyAggressionMultiplier = 1.0;
  double enemyCooldownReduction = 1.0;
  int enemyBulletCount = 1;
  double gangsterAccuracy = 0.65;
  double gangsterBulletRange = 420.0;
  double gangsterBulletSpeed = 360.0;
  double gangsterBulletLifetime = 1.4;
  double bulletSpread = 0.0;
  int zombieSwarmSize = 2;
  double zombieAttackSpeed = 1.0;
  double microwaveFireballSpeed = 1.0;
  int microwaveFireballCount = 1;
  double microwaveCooldownSeconds = 3.0;
  double microwaveTelegraphSeconds = 0.45;
  double checkpointSpacing = 900.0;
  double checkpointSpacingAdjustment = 1.0;
  double cameraZoom = 0.92;
  double cameraFocusY = 85.0;
  double flagGroundOffset = -16.0;
  double zombieAttackRange = 54.0;
  double zombieDamageFrameTime = 0.18;
  double levelLength = 4400.0;
  double platformGapMultiplier = 1.0;
  double healthDropChance = 0.1;
  double staminaDropChance = 0.1;
  String nextEncounterType = 'patrol';
  List<String> preferredEnemies = ['zombie', 'gangster'];
  List<String> zombieVariants = ['Zombie_2', 'Zombie_3', 'Zombie_4'];
  List<String> homelessVariants = ['Homeless_1', 'Homeless_2', 'Homeless_3'];
  List<String> startBackgroundThemes = [
    'Industrial',
    'City 1',
    'City 2',
    'City 3',
    'City 4',
    'City 5',
    'City 6',
    'City 7',
    'City 8',
    'The Dawn',
  ];
  String backgroundMood = 'City';
  double npcChaosLevel = 0.5;
  bool finalBossUnlocked = false;
  String lastDecisionSummary = 'No prior decision.';
  String narrativeLine = '';
  String pacingMode = 'stable';
  String encounterStrategy = 'mixed_patrol';
  AiEncounterPlan? geminiEncounterPlan;
  BossDecision bossDecision = const BossDecision(
    bossType: 'daemon',
    spawnSupportEnemies: false,
    supportEnemyType: 'zombie',
    phaseAggressionMultiplier: 1.0,
  );
  String lastBossType = 'daemon';

  Map<String, dynamic>? lastDecisionJson;

  // ── API Status & Cooldown ─────────────────────────────────────────────────
  bool apiWorking = false;
  DateTime? lastApiCallTime;
  DateTime? lastResponseTime;
  DateTime? _apiBlockedUntil;
  int _apiBackoffSeconds = 60;
  DateTime? _lastStrategicCallTime;
  double _lastStrategicCallDistance = 0;
  final List<DateTime> _apiCallHistory = [];
  int _actApiCallCount = 0;
  int _nextActStrategyPulseIndex = 0;
  final List<String> recentEncounters = [];
  List<String> reasoningLog = [];

  static const int maxGeminiCallsPerAct = 5;
  static const List<double> _actStrategyPulseSeconds = [
    8,
    26,
    44,
    62,
    80,
  ];

  int get remainingGeminiCallsThisAct =>
      max(0, maxGeminiCallsPerAct - _actApiCallCount);

  // Getters for DebugHUD compatibility
  String get difficulty {
    if (difficultyMultiplier < 0.8) return 'easy';
    if (difficultyMultiplier < 1.3) return 'normal';
    if (difficultyMultiplier < 1.8) return 'hard';
    return 'extreme';
  }

  double get spawnRate => enemySpawnRate;
  double get intensity => difficultyMultiplier;
  int get maxEncounterEnemies {
    final base = switch (playerSkill) {
      'Pro' => (4 + difficultyMultiplier).round().clamp(4, 7),
      'Advanced' => (3 + difficultyMultiplier).round().clamp(3, 6),
      'Intermediate' => (2 + difficultyMultiplier).round().clamp(2, 4),
      _ => 1,
    };
    if (pacingPhase == 'RELIEF') return max(1, base - 1);
    return (base + (tension > 70 ? 1 : 0)).clamp(1, 8);
  }

  // ── Kill Thresholds ───────────────────────────────────────────────────────
  int _lastCheckpointKillThreshold = 0;
  int _lastLoggedAct = -1;
  int _lastLoggedTensionBand = -1;
  double _phaseTimer = 0;
  String _lastEncounterSignature = '';
  double _deathSectionX = -1;
  int _sectionDeathCount = 0;
  int _actStartKills = 0;
  double _actStartDamage = 0;
  int _actStartDash = 0;
  int _actStartJump = 0;
  Map<String, dynamic> previousActData = {};



  Future<void> loadCachedDecision() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString('ai_decision_state');
      if (jsonStr == null) return;
      final data = jsonDecode(jsonStr);
      if (data is Map<String, dynamic>) {
        _applyAiDecision(data, null, save: false);
        reasoningLog.add('[AI CACHE] Restored adaptive difficulty.');
      }
    } catch (e) {
      reasoningLog.add('[AI CACHE] Restore failed.');
    }
  }

  Future<void> _cacheDecision(Map<String, dynamic> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ai_decision_state', jsonEncode(data));
    } catch (_) {}
  }

  void beginRun({
    required int actIndex,
    required String actName,
    required String background,
    required double baseDifficulty,
    required List<String> enemyPool,
  }) {
    sessionStart = DateTime.now();
    currentActIndex = actIndex;
    currentActName = actName;
    backgroundMood = background;
    actBaseDifficulty = baseDifficulty;
    preferredEnemies = List<String>.from(enemyPool);
    runDistance = 0;
    tension = 20;
    pacingPhase = 'RELIEF';
    _phaseTimer = 10;
    finalBossUnlocked = false;
    score = 0;
    maxCombo = 0;
    comboMultiplier = 1.0;
    upgradeTier = 0;
    _lastDistance = 0;
    _lastEncounterSignature = '';
    _resetActApiBudget();
    recentEncounters.clear();
    _actStartKills = enemiesKilled;
    _actStartDamage = damageTaken;
    _actStartDash = dashUsage;
    _actStartJump = jumpAttempts;
    reasoningLog.add('[AI] Run initialized: $actName.');
    _recalculateLocalDirector(null);
  }

  void applyAct({
    required int actIndex,
    required String actName,
    required String background,
    required double baseDifficulty,
    required List<String> enemyPool,
    required double distance,
  }) {
    currentActIndex = actIndex;
    currentActName = actName;
    backgroundMood = background;
    actBaseDifficulty = baseDifficulty;
    preferredEnemies = List<String>.from(enemyPool);
    runDistance = distance;
    if (_lastLoggedAct != actIndex) {
      previousActData = {
        'act': currentActName,
        'kills': max(0, enemiesKilled - _actStartKills),
        'damageTaken': (damageTaken - _actStartDamage).toStringAsFixed(1),
        'dashUsage': max(0, dashUsage - _actStartDash),
        'jumpAttempts': max(0, jumpAttempts - _actStartJump),
        'skill': playerSkill,
      };
      _actStartKills = enemiesKilled;
      _actStartDamage = damageTaken;
      _actStartDash = dashUsage;
      _actStartJump = jumpAttempts;
      _lastLoggedAct = actIndex;
      _resetActApiBudget();
      recentEncounters.clear();
      reasoningLog.add('[AI] $actName reached. Enemy plan updated.');
    }
    _recalculateLocalDirector(null);
  }

  void recordKillReward(Player player) {
    maxCombo = max(maxCombo, player.comboCount);
    comboMultiplier = (1.0 + player.comboCount * 0.12).clamp(1.0, 3.0);
    final earned = (100 * comboMultiplier * difficultyMultiplier).round();
    score += earned;
    if (player.comboCount >= 5) {
      tension = (tension + 8).clamp(0, 100);
      reasoningLog.add('[AI] High combo streak - preparing elite pressure.');
    }
    final nextTier = score ~/ 1500;
    if (nextTier > upgradeTier) {
      upgradeTier = nextTier;
      if (upgradeTier.isOdd) {
        player.applyDamageMultiplier(1.18, 18);
        reasoningLog.add('[REWARD] Score upgrade: temporary damage boost.');
      } else {
        player.applySpeedMultiplier(1.08, 16);
        reasoningLog.add('[REWARD] Score upgrade: temporary speed boost.');
      }
    }
    _trimLog();
  }

  void breakCombo() {
    comboMultiplier = 1.0;
    tension = (tension - 12).clamp(0, 100);
    reasoningLog.add('[AI] Player hit - combo broken, opening relief window.');
    _trimLog();
  }

  void onPlayerDeath() {
    tension = 8;
    pacingPhase = 'RELIEF';
    _phaseTimer = 18;
    enemySpawnRate = min(enemySpawnRate, 0.25);
    reasoningLog
        .add('[AI] Death detected - reducing pressure and rebuilding rhythm.');
    _trimLog();
  }

  void onCheckpointReached() {
    tension = (tension - 25).clamp(0, 100);
    pacingPhase = 'RELIEF';
    _phaseTimer = 10;
    reasoningLog.add('[AI] Checkpoint secured - relief wave created.');
    _trimLog();
  }

  void updateLiveDirector(DarkAlleyGame game, double dt) {
    if (!game.player.isBodyInitialized) return;
    runDistance = max(0, game.runDistance);
    _updateTension(game, dt);
    _recalculateLocalDirector(game);
    _maybeRequestActStrategyPulse(game);
  }

  void _resetActApiBudget() {
    _actApiCallCount = 0;
    _nextActStrategyPulseIndex = 0;
    _lastStrategicCallTime = null;
    _lastStrategicCallDistance = runDistance;
  }

  void _maybeRequestActStrategyPulse(DarkAlleyGame game) {
    if (!Config.useAgenticMode ||
        _nextActStrategyPulseIndex >= _actStrategyPulseSeconds.length ||
        remainingGeminiCallsThisAct <= 0) {
      return;
    }
    final nextPulse = _actStrategyPulseSeconds[_nextActStrategyPulseIndex];
    if (game.currentActElapsedSeconds < nextPulse) return;
    _nextActStrategyPulseIndex++;
    _tryApiCall(game, 'Act Strategy Pulse');
  }

  void _updateTension(DarkAlleyGame game, double dt) {
    _phaseTimer -= dt;
    final player = game.player;
    final healthRatio = player.health / player.maxHealth;
    final bossPressure = game.isBossActive ? 20.0 : 0.0;
    final target = (game.enemyCount * 7) +
        ((1 - healthRatio) * 24) +
        min(player.comboCount * 3.0, 24) +
        bossPressure +
        (pacingPhase == 'TENSION' ? 14 : -12);
    tension += (target.clamp(0, 100) - tension) * min(1, dt * 1.8);

    if (healthRatio < 0.28) {
      pacingPhase = 'RELIEF';
      _phaseTimer = max(_phaseTimer, 8);
    } else if (pacingPhase == 'TENSION' && tension > 78) {
      pacingPhase = 'RELIEF';
      _phaseTimer = (10 + deaths.clamp(0, 5)).toDouble();
      reasoningLog.add('[AI] Tension peaked - creating a relief pocket.');
    } else if (pacingPhase == 'RELIEF' && _phaseTimer <= 0 && tension < 55) {
      pacingPhase = 'TENSION';
      _phaseTimer = 16;
      reasoningLog.add('[AI] Relief complete - escalating next wave.');
    }

    final band = tension ~/ 25;
    if (band != _lastLoggedTensionBand) {
      _lastLoggedTensionBand = band;
      reasoningLog
          .add('[AI] Tension ${tension.toStringAsFixed(0)} - $pacingPhase.');
    }
  }

  void _recalculateLocalDirector(DarkAlleyGame? game) {
    final distanceCurve = (1.0 + (runDistance / 5000) * 0.5).clamp(1.0, 1.9);
    final skillAdjust = switch (playerSkill) {
      'Pro' => 1.18,
      'Advanced' => 1.08,
      'Intermediate' => 1.0,
      _ => 0.86,
    };
    final phaseAdjust = pacingPhase == 'TENSION' ? 1.12 : 0.88;
    difficultyMultiplier =
        (actBaseDifficulty * distanceCurve * skillAdjust * phaseAdjust)
            .clamp(0.65, 2.35)
            .toDouble();
    enemyHealthMultiplier =
        (0.75 + difficultyMultiplier * 0.34).clamp(0.75, 1.65).toDouble();
    enemyAggression =
        (0.25 + difficultyMultiplier * 0.32 + tension / 260).clamp(0.2, 0.95);
    enemySpawnRate = (pacingPhase == 'RELIEF'
            ? 0.18 + difficultyMultiplier * 0.11
            : 0.34 + difficultyMultiplier * 0.15)
        .clamp(0.16, 0.78)
        .toDouble();
    enemyBulletCount = difficultyMultiplier < 1.0
        ? 1
        : difficultyMultiplier < 1.55
            ? 2
            : 3;
    enemyCooldownReduction =
        (1.15 - difficultyMultiplier * 0.18).clamp(0.68, 1.25).toDouble();
    enemyDamageMultiplier =
        (0.82 + difficultyMultiplier * 0.22).clamp(0.75, 1.35).toDouble();
    enemySpeedMultiplier =
        (0.92 + difficultyMultiplier * 0.10).clamp(0.88, 1.24).toDouble();
    enemyAggressionMultiplier =
        (0.8 + enemyAggression * 0.62).clamp(0.75, 1.42).toDouble();
    gangsterAccuracy =
        (0.42 + enemyAggression * 0.46).clamp(0.38, 0.94).toDouble();
    gangsterBulletRange =
        (300 + difficultyMultiplier * 120 + tension * 1.4).clamp(300, 680);
    gangsterBulletSpeed =
        (300 + difficultyMultiplier * 90 + tension * 0.9).clamp(280, 560);
    gangsterBulletLifetime =
        (gangsterBulletRange / gangsterBulletSpeed).clamp(0.8, 2.4);
    bulletSpread = (1.0 - gangsterAccuracy) * (playerSkill == 'Pro' ? 18 : 30);
    zombieSwarmSize =
        (1 + difficultyMultiplier * 2 + (pacingPhase == 'TENSION' ? 1 : 0))
            .round()
            .clamp(1, 8);
    zombieAttackSpeed = (0.82 + difficultyMultiplier * 0.22).clamp(0.75, 1.35);
    microwaveFireballSpeed =
        (0.82 + difficultyMultiplier * 0.22).clamp(0.75, 1.45);
    microwaveFireballCount = enemyBulletCount.clamp(1, 3);
    microwaveCooldownSeconds =
        (3.5 - difficultyMultiplier * 0.55).clamp(1.6, 4.2).toDouble();
    microwaveTelegraphSeconds =
        (0.72 - difficultyMultiplier * 0.12).clamp(0.34, 0.8).toDouble();
    final phaseSpacingBias = pacingPhase == 'RELIEF' ? 0.92 : 1.08;
    checkpointSpacing = (450 * checkpointSpacingAdjustment * phaseSpacingBias)
        .clamp(300.0, 900.0)
        .toDouble();
    levelLength = (3600 + currentActIndex * 520) *
        (playerSkill == 'Pro'
            ? 1.16
            : playerSkill == 'Beginner'
                ? 0.92
                : 1.0);
    cameraZoom = (0.94 - difficultyMultiplier * 0.025).clamp(0.86, 0.94);
    npcChaosLevel = (0.2 + tension / 140).clamp(0.15, 0.85);
    musicIntensity = (0.22 + tension / 180).clamp(0.22, 0.75);
    finalBossUnlocked = currentActIndex >= 4 && runDistance >= 8000;
    _trimLog();
  }

  AiEncounterPlan buildEncounter(Random random) {
    final generated = geminiEncounterPlan;
    if (generated != null && _isEncounterLegal(generated)) {
      geminiEncounterPlan = null;
      _registerEncounter(generated.signature);
      reasoningLog
          .add('[AI] Executing Gemini encounter: ${generated.signature}.');
      _trimLog();
      return generated;
    }

    final needsRelief = nextEncounterType == 'recovery_wave' ||
        (pacingPhase == 'RELIEF' &&
            tension < 45 &&
            (recentEncounters.isEmpty ||
                recentEncounters.last != 'recovery_wave') &&
            random.nextDouble() < 0.24);
    if (needsRelief) {
      nextEncounterType = 'recovery_wave';
      _registerEncounter('recovery_wave');
      return const AiEncounterPlan(
        signature: 'recovery_wave',
        type: 'recovery_wave',
        enemies: [],
        count: 0,
        formation: 'line',
        pressureStyle: 'recovery',
      );
    }

    final legalEnemies = _legalEnemyTypesForAct();
    final zombieOnlyStreak = recentEncounters.reversed
        .take(3)
        .where((name) => name == 'zombie_swarm' || name == 'recovery_wave')
        .length;
    final forceNonZombie = currentActIndex >= 1 && zombieOnlyStreak >= 2;
    final dashHeavy = dashUsage > jumpAttempts * 0.6;
    final dominant = maxCombo >= 6 || playerSkill == 'Pro';

    final candidates = <AiEncounterPlan>[
      AiEncounterPlan(
        signature: 'zombie_swarm',
        type: 'swarm',
        enemies: ['zombie'],
        count: zombieSwarmSize,
        formation: 'staggered',
        pressureStyle: 'rush',
      ),
      if (legalEnemies.contains('gangster'))
        AiEncounterPlan(
          signature: 'gangster_ambush',
          type: 'ambush',
          enemies: const ['gangster', 'gangster', 'zombie'],
          count: max(2, maxEncounterEnemies),
          formation: 'pincer',
          pressureStyle: 'ranged_counter',
        ),
      if (legalEnemies.contains('microwave'))
        AiEncounterPlan(
          signature: 'microwave_rush',
          type: 'elite',
          enemies: const ['microwave', 'gangster', 'zombie'],
          count: max(2, maxEncounterEnemies),
          formation: 'frontload',
          pressureStyle: 'elite_pressure',
        ),
      AiEncounterPlan(
        signature: 'mixed_patrol',
        type: 'patrol',
        enemies: _sanitizeEnemySequence(
          preferredEnemies.isEmpty ? ['zombie'] : preferredEnemies,
        ),
        count: maxEncounterEnemies,
        formation: 'line',
        pressureStyle: 'balanced',
      ),
    ].where((plan) {
      if (!_isEncounterLegal(plan)) return false;
      if (forceNonZombie && plan.signature == 'zombie_swarm') return false;
      return plan.signature != _lastEncounterSignature ||
          recentEncounters.length < 2;
    }).toList();

    final weighted = <AiEncounterPlan>[];
    for (final plan in candidates) {
      final weight = switch (plan.signature) {
        'zombie_swarm' => currentActIndex == 0 ? 6 : 2,
        'gangster_ambush' => dashHeavy ? 6 : (currentActIndex >= 1 ? 4 : 1),
        'microwave_rush' => dominant || currentActIndex >= 3 ? 5 : 3,
        _ => 3,
      };
      for (int i = 0; i < weight; i++) {
        weighted.add(plan);
      }
    }
    final chosen = weighted.isEmpty
        ? AiEncounterPlan(
            signature: 'zombie_swarm',
            type: 'swarm',
            enemies: const ['zombie'],
            count: max(1, zombieSwarmSize),
            formation: 'staggered',
            pressureStyle: 'rush',
          )
        : weighted[random.nextInt(weighted.length)];
    final directed = candidates.where((p) => p.signature == nextEncounterType);
    final selected = directed.isNotEmpty ? directed.first : chosen;
    _registerEncounter(selected.signature);
    reasoningLog.add('[AI] Encounter: ${selected.signature}.');
    if (selected.enemies.contains('gangster') ||
        selected.enemies.contains('microwave')) {
      reasoningLog.add(
        '[AI] Elite mix: ${selected.enemies.take(selected.count).join(",")}.',
      );
    }
    _trimLog();
    return selected;
  }

  void _registerEncounter(String signature) {
    _lastEncounterSignature = signature;
    nextEncounterType = signature;
    recentEncounters.add(signature);
    if (recentEncounters.length > 6) {
      recentEncounters.removeRange(0, recentEncounters.length - 6);
    }
  }

  Set<String> _legalEnemyTypesForAct() {
    return switch (currentActIndex) {
      0 => {'zombie'},
      1 => {'zombie', 'gangster'},
      _ => {'zombie', 'gangster', 'microwave'},
    };
  }

  List<String> _sanitizeEnemySequence(List<String> requested) {
    final legal = _legalEnemyTypesForAct();
    final sanitized = <String>[];
    for (final enemy in requested) {
      final valid = _validateEnemyType(enemy);
      if (valid.isNotEmpty && legal.contains(valid)) {
        sanitized.add(valid);
      }
    }
    return sanitized.isEmpty ? ['zombie'] : sanitized;
  }

  bool _isEncounterLegal(AiEncounterPlan plan) {
    if (plan.signature == 'recovery_wave') return true;
    if (plan.signature == 'microwave_rush' && currentActIndex < 2) {
      return false;
    }
    final enemies = _sanitizeEnemySequence(plan.enemies);
    return enemies.isNotEmpty && plan.count > 0;
  }

  // ── Challenge Logic ──────────────────────────────────────────────────────
  DateTime _lastChallengeTime = DateTime.now();

  void _checkChallengeActivation(DarkAlleyGame game, Player player) {
    if (game.challengeManager.activeChallenge != null) return;
    if (game.paused || player.health <= 0) return;

    final now = DateTime.now();
    if (now.difference(_lastChallengeTime).inSeconds < 20) return;

    // Intensity check (optional, let's say if spawnRate is very high don't spam)
    if (enemySpawnRate > 0.8) return;

    // Determine difficulty based on player performance
    // Kill ratio: kills / (deaths + 1)
    final killRatio = enemiesKilled / (deaths + 1);
    String difficulty = 'medium';
    if (killRatio < 2.0 || damageTaken > damageDealt) {
      difficulty = 'easy';
    } else if (killRatio > 5.0) {
      difficulty = 'hard';
    }

    final challenge = game.challengeManager.getNextChallenge(difficulty);
    if (challenge != null) {
      game.challengeManager.activateChallenge(challenge);
      _lastChallengeTime = now;
    }
  }

  void track(Player player, DarkAlleyGame game) {
    if (!player.isBodyInitialized) return;

    _checkChallengeActivation(game, player);

    // Track metrics
    totalDistance = player.body.position.x;
    damageDealt = player.damageDealt;
    damageTaken = player.damageTaken;
    attackAttempts = player.attackAttempts;
    jumpAttempts = player.jumpAttempts;
    failedJumps = player.failedJumps;
    dashUsage = player.dashUsage;
    crouchUsage = player.crouchUsage;
    accuracy = attackAttempts == 0
        ? 0
        : (enemiesKilled / attackAttempts).clamp(0.0, 1.0).toDouble();

    bool playerDiedNow = player.deathCount > deaths;
    deaths = player.deathCount;
    retryCount = deaths;
    if (playerDiedNow) onPlayerDeath();

    final currentKills = player.killCount;
    bool newKills = currentKills > enemiesKilled;
    if (newKills) _successStreak++;
    enemiesKilled = currentKills;
    _classifySkill(player);

    // Trigger after major encounter completion.
    if (newKills && enemiesKilled >= _lastCheckpointKillThreshold + 8) {
      _lastCheckpointKillThreshold = (enemiesKilled ~/ 8) * 8;
      if (Config.useAgenticMode) {
        _tryApiCall(game, "Major Encounter Complete");
      }
    }

    // Trigger: Player Death
    if (playerDiedNow) {
      _successStreak = 0;
      if ((game.lastCheckpointX - _deathSectionX).abs() < 8) {
        _sectionDeathCount++;
      } else {
        _deathSectionX = game.lastCheckpointX;
        _sectionDeathCount = 1;
      }
      if (Config.useAgenticMode) {
        _tryApiCall(
          game,
          _sectionDeathCount >= 3 ? "Repeated Failure" : "Player Death",
        );
      }
    }

    if (_successStreak >= 6 || (player.comboCount >= 8 && damageTaken < 20)) {
      _successStreak = 0;
      if (Config.useAgenticMode) {
        _tryApiCall(game, "High Dominance Streak");
      }
    }
  }

  void _classifySkill(Player player) {
    final seconds =
        DateTime.now().difference(sessionStart).inSeconds.clamp(1, 999999);
    final minutes = seconds / 60.0;
    final killRate = (enemiesKilled / minutes).clamp(0.0, 10.0) / 10.0;
    final lowDamageTaken =
        (1.0 - (damageTaken / 220.0)).clamp(0.0, 1.0).toDouble();
    final highCombo = (player.comboCount / 10.0).clamp(0.0, 1.0).toDouble();
    final progressDelta =
        (totalDistance - _lastDistance).clamp(0.0, 800.0) / 800.0;
    final jumpPrecision = jumpAttempts == 0
        ? 0.7
        : (1.0 - (failedJumps / jumpAttempts)).clamp(0.0, 1.0).toDouble();

    skillScore = (killRate * 0.3) +
        (accuracy * 0.2) +
        (lowDamageTaken * 0.2) +
        (highCombo * 0.1) +
        (progressDelta * 0.12) +
        (jumpPrecision * 0.08);
    _lastDistance = totalDistance;

    if (skillScore >= 0.78) {
      playerSkill = 'Pro';
    } else if (skillScore >= 0.55) {
      playerSkill = 'Advanced';
    } else if (skillScore >= 0.32) {
      playerSkill = 'Intermediate';
    } else {
      playerSkill = 'Beginner';
    }
  }

  bool get _canCallApi {
    final now = DateTime.now();
    if (_apiBlockedUntil != null && now.isBefore(_apiBlockedUntil!)) {
      return false;
    }
    if (_actApiCallCount >= maxGeminiCallsPerAct) return false;
    _apiCallHistory.removeWhere(
      (time) => now.difference(time).inSeconds >= 60,
    );
    if (_apiCallHistory.length >= 5) return false;
    if (lastApiCallTime == null) return true;
    return now.difference(lastApiCallTime!).inSeconds >= 15;
  }

  bool _shouldCallStrategicAi(DarkAlleyGame game, String triggerReason) {
    const strategicTriggers = {
      'Run Start',
      'Act Transition',
      'Checkpoint Reached',
      'Boss Approach',
      'Boss Defeated',
      'Act Strategy Pulse',
      'Repeated Failure',
      'High Dominance Streak',
      'Major Encounter Complete',
    };
    if (!strategicTriggers.contains(triggerReason)) return false;
    if (triggerReason == 'Act Strategy Pulse') return true;
    final now = DateTime.now();
    final enoughTime = _lastStrategicCallTime == null ||
        now.difference(_lastStrategicCallTime!).inSeconds >= 120;
    final enoughDistance =
        (game.runDistance - _lastStrategicCallDistance).abs() >= 650;
    final urgent = triggerReason == 'Repeated Failure' ||
        triggerReason == 'Boss Approach' ||
        triggerReason == 'Boss Defeated';
    return urgent || enoughTime || enoughDistance;
  }

  void _markApiSuccess() {
    apiWorking = true;
    lastResponseTime = DateTime.now();
    _apiBackoffSeconds = 60;
    _apiBlockedUntil = null;
  }

  void _markApiFailure(Object error) {
    apiWorking = false;
    final errMsg = error.toString();
    final shortErr = errMsg.length > 80 ? errMsg.substring(0, 80) : errMsg;
    reasoningLog.add('[API ERROR] $shortErr');
    if (errMsg.contains('429') || errMsg.contains('RESOURCE_EXHAUSTED')) {
      _apiBlockedUntil =
          DateTime.now().add(Duration(seconds: _apiBackoffSeconds));
      reasoningLog.add(
        '[AI FALLBACK MODE] Gemini rate limited. Cooling down ${_apiBackoffSeconds}s.',
      );
      _apiBackoffSeconds = min(_apiBackoffSeconds * 2, 600);
    } else {
      reasoningLog.add('[AI FALLBACK MODE] Using local event response.');
    }
  }

  void _recordApiCall() {
    lastApiCallTime = DateTime.now();
    _apiCallHistory.add(lastApiCallTime!);
    _actApiCallCount++;
    reasoningLog.add(
      '[AI] Gemini act call $_actApiCallCount/$maxGeminiCallsPerAct.',
    );
  }

  Future<void> _tryApiCall(DarkAlleyGame game, String triggerReason) async {
    if (!_canCallApi ||
        !_shouldCallStrategicAi(game, triggerReason) ||
        game.player.health <= 0) {
      return;
    }
    if (Config.backendUrl.isEmpty) {
      reasoningLog.add('[AI FALLBACK MODE] Backend URL unavailable.');
      _localAdaptation(game);
      return;
    }

    _recordApiCall();
    _lastStrategicCallTime = lastApiCallTime;
    _lastStrategicCallDistance = game.runDistance;
    final metrics = _collectMetrics(game, triggerReason);

    try {
      final response = await http.post(
        Uri.parse('${Config.backendUrl}/api/director'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'type': 'director',
          'metrics': metrics,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic>) {
          _applyAiDecision(data, game);
          _markApiSuccess();
        } else {
          throw FormatException('Invalid root JSON type');
        }
      } else {
        throw Exception('Backend returned status ${response.statusCode}');
      }
    } catch (e) {
      _markApiFailure(e);
      _localAdaptation(game);
    }
  }

  Map<String, dynamic> _collectMetrics(DarkAlleyGame game, String trigger) {
    final player = game.player;
    final seconds =
        DateTime.now().difference(sessionStart).inSeconds.clamp(1, 999999);
    final killRate = enemiesKilled / max(1, seconds / 30);
    final jumpAccuracy = jumpAttempts == 0
        ? 0.75
        : (1 - failedJumps / jumpAttempts).clamp(0.0, 1.0);
    return {
      'trigger': trigger,
      'combo': player.comboCount,
      'damageTakenLastSection': damageTaken.toStringAsFixed(1),
      'killRate': killRate.clamp(0.0, 1.0).toStringAsFixed(2),
      'retryCount': retryCount,
      'sectionDeaths': _sectionDeathCount,
      'dashUsage': dashUsage,
      'jumpAccuracy': jumpAccuracy.toStringAsFixed(2),
      'currentAct': currentActIndex + 1,
      'tension': tension.toStringAsFixed(0),
      'distanceTravelled': game.runDistance.toStringAsFixed(0),
      'checkpointSpacing': checkpointSpacing.toStringAsFixed(0),
      'playerSkill': playerSkill,
      'lastDecision': lastDecisionSummary,
      'previousActData': previousActData,
      'legalEnemies': _legalEnemyTypesForAct().toList(),
      'recentEncounters': List<String>.from(recentEncounters),
      'pacingPhase': pacingPhase,
      'preferredEnemies': List<String>.from(preferredEnemies),
      'remainingGeminiCallsThisAct': remainingGeminiCallsThisAct,
    };
  }

  void _applyAiDecision(
    Map<String, dynamic> data,
    DarkAlleyGame? game, {
    bool save = true,
  }) {
    lastDecisionJson = data;

    final actions = data['actions'] ?? {};

    final difficultyAction =
        ((actions['difficultyMultiplier'] as num?)?.toDouble() ?? 1.0)
            .clamp(0.8, 1.3)
            .toDouble();
    final healthAction =
        ((actions['enemyHealthMultiplier'] as num?)?.toDouble() ?? 1.0)
            .clamp(0.8, 1.3)
            .toDouble();
    final aggressionAction =
        ((actions['enemyAggression'] as num?)?.toDouble() ?? 1.0)
            .clamp(0.8, 1.3)
            .toDouble();
    final spawnAction =
        ((actions['spawnRateMultiplier'] as num?)?.toDouble() ?? 1.0)
            .clamp(0.8, 1.3)
            .toDouble();
    pacingMode = _validatePacingMode(data['pacingMode'] as String? ?? 'stable');
    encounterStrategy =
        _validateEncounter(data['encounterStrategy'] as String? ?? '');
    narrativeLine = _sanitizeNarrative(data['narrativeLine'] as String? ?? '');
    checkpointSpacingAdjustment =
        ((data['checkpointSpacingAdjustment'] as num?)?.toDouble() ??
                (actions['checkpointSpacingAdjustment'] as num?)?.toDouble() ??
                1.0)
            .clamp(0.85, 1.25)
            .toDouble();
    final bossAggression =
        ((data['bossAggressionMultiplier'] as num?)?.toDouble() ?? 1.0)
            .clamp(0.85, 1.25)
            .toDouble();
    bossDecision = BossDecision(
      bossType: bossDecision.bossType,
      spawnSupportEnemies: playerSkill != 'Beginner' &&
          (data['spawnSupportEnemies'] as bool? ??
              bossDecision.spawnSupportEnemies),
      supportEnemyType: bossDecision.supportEnemyType,
      phaseAggressionMultiplier: bossAggression,
      reason: narrativeLine.isEmpty ? bossDecision.reason : narrativeLine,
    );
    final tensionAdjustment =
        ((actions['tensionAdjustment'] as num?)?.toDouble() ?? 0.0)
            .clamp(-18.0, 18.0)
            .toDouble();

    difficultyMultiplier =
        (difficultyMultiplier * difficultyAction).clamp(0.7, 2.35).toDouble();
    enemyHealthMultiplier =
        (enemyHealthMultiplier * healthAction).clamp(0.75, 1.7).toDouble();
    enemyAggression =
        (enemyAggression * aggressionAction).clamp(0.2, 0.98).toDouble();
    enemySpawnRate =
        (enemySpawnRate * spawnAction).clamp(0.14, 0.82).toDouble();
    tension = (tension + tensionAdjustment).clamp(0.0, 100.0).toDouble();
    checkpointSpacing =
        (450 * checkpointSpacingAdjustment).clamp(300.0, 900.0).toDouble();

    final encounter = _validateEncounter(
      actions['encounterType'] as String? ?? encounterStrategy,
    );
    nextEncounterType = encounter;
    final counterEnemy =
        _validateEnemyType(actions['counterEnemyType'] as String? ?? '');
    if (counterEnemy.isNotEmpty && !preferredEnemies.contains(counterEnemy)) {
      preferredEnemies = [counterEnemy, ...preferredEnemies].take(4).toList();
    }
    geminiEncounterPlan = _buildGeminiEncounterPlan(actions, encounter);

    enemyBulletCount = difficultyMultiplier < 1.05
        ? 1
        : difficultyMultiplier < 1.55
            ? 2
            : 3;
    enemyCooldownReduction =
        (1.12 - enemyAggression * 0.28).clamp(0.7, 1.2).toDouble();
    gangsterAccuracy =
        (0.44 + enemyAggression * 0.46).clamp(0.38, 0.94).toDouble();
    gangsterBulletRange =
        (300 + difficultyMultiplier * 120 + tension * 1.3).clamp(300, 680);
    gangsterBulletSpeed =
        (300 + difficultyMultiplier * 90 + tension * 0.8).clamp(280, 560);
    gangsterBulletLifetime =
        (gangsterBulletRange / gangsterBulletSpeed).clamp(0.8, 2.4);
    bulletSpread = (1.0 - gangsterAccuracy) * 24;
    zombieAttackSpeed = (0.82 + difficultyMultiplier * 0.22).clamp(0.75, 1.35);
    microwaveFireballSpeed =
        (0.82 + difficultyMultiplier * 0.22).clamp(0.75, 1.45);
    microwaveFireballCount = enemyBulletCount.clamp(1, 3);

    final observed = data['observed'] as String? ?? 'No observation.';
    final inferred = data['inferredSkill'] as String? ?? playerSkill;
    final rawReason = data['reason'] as String? ?? '';
    final decision = rawReason.isNotEmpty
        ? rawReason
        : data['decision'] as String? ?? 'Adjusted safely.';
    lastDecisionSummary = decision;
    reasoningLog.add('[AI] Observed: $observed');
    reasoningLog.add('[AI] Inferred: $inferred.');
    reasoningLog.add('[AI] Decision: $decision');
    if (geminiEncounterPlan != null) {
      reasoningLog.add(
        '[AI] Generated encounter: ${geminiEncounterPlan!.signature} '
        '${geminiEncounterPlan!.formation} ${geminiEncounterPlan!.enemies.join(",")}.',
      );
    }
    if (save) _cacheDecision(data);
    _trimLog();
  }

  String _validateEncounter(String value) {
    const allowed = {
      'zombie_swarm',
      'gangster_ambush',
      'microwave_rush',
      'mixed_patrol',
      'recovery_wave',
    };
    return allowed.contains(value) ? value : 'mixed_patrol';
  }

  String _validateEnemyType(String value) {
    const allowed = {'zombie', 'gangster', 'microwave'};
    return allowed.contains(value) ? value : '';
  }

  String _validatePacingMode(String value) {
    const allowed = {'aggressive', 'relief', 'escalate', 'stable'};
    return allowed.contains(value) ? value : 'stable';
  }

  String _sanitizeNarrative(String value) {
    final clean = value.replaceAll('\n', ' ').trim();
    if (clean.length <= 90) return clean;
    return clean.substring(0, 90);
  }

  AiEncounterPlan? _buildGeminiEncounterPlan(
    dynamic actions,
    String encounter,
  ) {
    final rawSequence = actions['enemySequence'];
    final sequence = <String>[];
    if (rawSequence is List) {
      for (final item in rawSequence.take(6)) {
        final enemy = _validateEnemyType(item.toString());
        if (enemy.isNotEmpty && _legalEnemyTypesForAct().contains(enemy)) {
          sequence.add(enemy);
        }
      }
    }

    final fallbackSequence = switch (encounter) {
      'zombie_swarm' => ['zombie', 'zombie', 'zombie'],
      'gangster_ambush' => currentActIndex >= 1
          ? ['gangster', 'zombie', 'gangster']
          : ['zombie', 'zombie'],
      'microwave_rush' => currentActIndex >= 2
          ? ['microwave', 'gangster', 'zombie']
          : currentActIndex >= 1
              ? ['gangster', 'zombie']
              : ['zombie', 'zombie'],
      'recovery_wave' => <String>[],
      _ => _sanitizeEnemySequence(
          preferredEnemies.isEmpty
              ? ['zombie']
              : preferredEnemies.take(3).toList(),
        ),
    };
    final enemies = sequence.isEmpty && encounter != 'recovery_wave'
        ? fallbackSequence
        : sequence;
    final spawnCount = ((actions['spawnCount'] as num?)?.toInt() ??
            (enemies.isEmpty ? 0 : enemies.length))
        .clamp(0, 6);
    final formation = _validateFormation(actions['formation'] as String? ?? '');
    final pressureStyle =
        _validatePressureStyle(actions['pressureStyle'] as String? ?? '');
    if (encounter == 'recovery_wave') {
      return AiEncounterPlan(
        signature: encounter,
        type: encounter,
        enemies: const [],
        count: 0,
        formation: formation,
        pressureStyle: 'recovery',
        generatedByGemini: true,
      );
    }
    if (enemies.isEmpty || spawnCount <= 0) return null;
    return AiEncounterPlan(
      signature: encounter == 'microwave_rush' && currentActIndex < 2
          ? 'mixed_patrol'
          : encounter,
      type: encounter,
      enemies: enemies.take(spawnCount).toList(),
      count: spawnCount,
      formation: formation,
      pressureStyle: pressureStyle,
      generatedByGemini: true,
    );
  }

  String _validateFormation(String value) {
    const allowed = {'line', 'staggered', 'pincer', 'frontload', 'backload'};
    return allowed.contains(value) ? value : 'staggered';
  }

  String _validatePressureStyle(String value) {
    const allowed = {
      'rush',
      'ranged_counter',
      'elite_pressure',
      'recovery',
      'balanced',
    };
    return allowed.contains(value) ? value : 'balanced';
  }

  /// Local fallback AI when Gemini is unavailable
  void _localAdaptation(DarkAlleyGame game) {
    final killRatio = enemiesKilled > 0 ? enemiesKilled / (deaths + 1) : 0.0;
    _recalculateLocalDirector(game);
    pacingMode = pacingPhase == 'RELIEF' ? 'relief' : 'escalate';
    if (_sectionDeathCount >= 2 ||
        game.player.health / game.player.maxHealth < 0.32) {
      encounterStrategy = 'recovery_wave';
    } else if (currentActIndex >= 2 && (maxCombo >= 5 || tension > 58)) {
      encounterStrategy = 'microwave_rush';
    } else if (currentActIndex >= 1 && dashUsage > jumpAttempts * 0.5) {
      encounterStrategy = 'gangster_ambush';
    } else {
      encounterStrategy = nextEncounterType;
    }
    nextEncounterType = encounterStrategy;
    narrativeLine = '[AI FALLBACK MODE] The city shifts its pressure.';
    reasoningLog.add(
        '[LOCAL] Adapted locally (ratio: ${killRatio.toStringAsFixed(1)})');
    _trimLog();
  }

  void triggerMajorEvent(DarkAlleyGame game, String reason) {
    _tryApiCall(game, reason);
  }

  Future<void> requestBossSelection(DarkAlleyGame game) async {
    final fallback = _fallbackBossDecision();
    if (Config.backendUrl.isEmpty || !_canCallApi) {
      bossDecision = fallback;
      reasoningLog
          .add('[AI FALLBACK MODE] Boss selected: ${fallback.bossType}.');
      return;
    }
    _recordApiCall();
    final dominantStrategy = dashUsage > jumpAttempts * 0.6
        ? 'dash-heavy'
        : game.player.comboCount >= 6
            ? 'aggressive'
            : damageTaken > damageDealt * 0.5
                ? 'defensive'
                : 'balanced';
    final metrics = {
      'currentAct': currentActIndex + 1,
      'playerSkill': playerSkill.toLowerCase(),
      'recentDeaths': _sectionDeathCount,
      'dominantStrategy': dominantStrategy,
      'difficultyMultiplier': difficultyMultiplier.toStringAsFixed(2),
      'lastBossType': lastBossType,
    };
    try {
      final response = await http.post(
        Uri.parse('${Config.backendUrl}/api/director'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'type': 'boss',
          'metrics': metrics,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is! Map<String, dynamic>) {
          throw FormatException('Invalid boss response');
        }
        bossDecision = _validateBossDecision(data);
        _markApiSuccess();
        lastBossType = bossDecision.bossType;
        reasoningLog.add(
          '[AI] Boss selected: ${bossDecision.bossType} - ${bossDecision.reason}',
        );
      } else {
        throw Exception('Backend status ${response.statusCode}');
      }
    } catch (e) {
      bossDecision = fallback;
      _markApiFailure(e);
      reasoningLog.add('[AI] Boss selected: ${fallback.bossType}.');
    }
    _trimLog();
  }

  Future<void> evaluateBossOutcome({
    required String bossType,
    required int phaseReached,
    required double timeToDefeat,
    required double healthRemaining,
  }) async {
    final outcome = {
      'bossType': bossType,
      'playerDeaths': deaths,
      'timeToDefeat': timeToDefeat.toStringAsFixed(0),
      'healthRemaining': healthRemaining.toStringAsFixed(0),
      'phaseReached': phaseReached,
    };
    if (Config.backendUrl.isEmpty || !_canCallApi) {
      reasoningLog.add('[AI FALLBACK MODE] Boss outcome cached locally.');
      return;
    }
    _recordApiCall();
    try {
      final response = await http.post(
        Uri.parse('${Config.backendUrl}/api/director'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'type': 'verdict',
          'metrics': outcome,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic>) {
          final verdict = data['verdict'] as String? ?? 'Boss evaluated.';
          final future =
              ((data['futureAggressionMultiplier'] as num?)?.toDouble() ?? 1.0)
                  .clamp(0.85, 1.2)
                  .toDouble();
          bossDecision = BossDecision(
            bossType: bossDecision.bossType,
            spawnSupportEnemies: bossDecision.spawnSupportEnemies,
            supportEnemyType: bossDecision.supportEnemyType,
            phaseAggressionMultiplier: future,
            reason: verdict,
          );
          reasoningLog.add('[AI] Boss verdict: $verdict');
          _markApiSuccess();
        }
      } else {
        throw Exception('Backend status ${response.statusCode}');
      }
    } catch (e) {
      _markApiFailure(e);
    }
    _trimLog();
  }

  BossDecision _fallbackBossDecision() {
    final struggling = playerSkill == 'Beginner' || _sectionDeathCount >= 2;
    final bossType =
        struggling ? 'daemon' : (lastBossType == 'daemon' ? 'mino' : 'daemon');
    return BossDecision(
      bossType: bossType,
      spawnSupportEnemies: !struggling && playerSkill == 'Pro',
      supportEnemyType: dashUsage > jumpAttempts * 0.6 ? 'gangster' : 'zombie',
      phaseAggressionMultiplier: struggling ? 0.9 : 1.08,
      reason: struggling
          ? 'Player needs a solo duel.'
          : 'Player can handle pressure.',
    );
  }

  BossDecision _validateBossDecision(Map<String, dynamic> data) {
    final rawBoss = data['bossType'] as String? ?? 'daemon';
    final bossType = rawBoss == 'mino' || rawBoss == 'daemon'
        ? rawBoss
        : _fallbackBossDecision().bossType;
    final rawSupport = data['supportEnemyType'] as String? ?? 'zombie';
    final supportEnemyType = rawSupport == 'gangster' || rawSupport == 'zombie'
        ? rawSupport
        : 'zombie';
    final allowSupport = playerSkill != 'Beginner' &&
        (data['spawnSupportEnemies'] as bool? ?? false);
    return BossDecision(
      bossType: bossType,
      spawnSupportEnemies: allowSupport,
      supportEnemyType: supportEnemyType,
      phaseAggressionMultiplier:
          ((data['phaseAggressionMultiplier'] as num?)?.toDouble() ?? 1.0)
              .clamp(0.85, 1.25)
              .toDouble(),
      reason: data['reason'] as String? ?? 'Validated boss decision.',
    );
  }

  /// Returns the spawn probability
  double get spawnChance {
    return enemySpawnRate;
  }

  /// Returns which enemy types the AI wants to spawn
  List<String> get activeEnemyTypes {
    return preferredEnemies;
  }

  String chooseZombieVariant(Random random) {
    final pool = playerSkill == 'Beginner'
        ? ['Zombie_2']
        : playerSkill == 'Pro'
            ? zombieVariants
            : ['Zombie_2', 'Zombie_3'];
    return pool[random.nextInt(pool.length)];
  }

  String chooseHomelessVariant(Random random) {
    return homelessVariants[random.nextInt(homelessVariants.length)];
  }

  String chooseStartBackground(Random random) {
    final cityBias = playerSkill == 'Beginner'
        ? ['City 1', 'City 2', 'City 3', 'The Dawn']
        : startBackgroundThemes;
    return cityBias[random.nextInt(cityBias.length)];
  }

  Map<String, String> performanceSummary() {
    return {
      'Skill': playerSkill,
      'Score': '$score',
      'Deaths': '$deaths',
      'Kills': '$enemiesKilled',
      'Max Combo': '$maxCombo',
      'Final Difficulty': difficultyMultiplier.toStringAsFixed(2),
      'Final Act': currentActName,
      'AI Verdict': _verdict,
    };
  }

  String get _verdict {
    if (playerSkill == 'Pro' && deaths <= 1) {
      return 'Dominating. AI escalated aggression and elite waves.';
    }
    if (deaths >= 4) {
      return 'Struggling. AI created relief windows and safer checkpoints.';
    }
    if (maxCombo >= 8) {
      return 'Aggressive. AI rewarded combos and raised combat pressure.';
    }
    return 'Adaptive. AI alternated pressure and recovery based on survival.';
  }

  void _trimLog() {
    if (reasoningLog.length > 28) {
      reasoningLog.removeRange(0, reasoningLog.length - 28);
    }
  }
}

class AiEncounterPlan {
  const AiEncounterPlan({
    required this.signature,
    required this.type,
    required this.enemies,
    required this.count,
    required this.formation,
    required this.pressureStyle,
    this.generatedByGemini = false,
  });

  final String signature;
  final String type;
  final List<String> enemies;
  final int count;
  final String formation;
  final String pressureStyle;
  final bool generatedByGemini;
}

class BossDecision {
  const BossDecision({
    required this.bossType,
    required this.spawnSupportEnemies,
    required this.supportEnemyType,
    required this.phaseAggressionMultiplier,
    this.reason = 'Fallback decision.',
  });

  final String bossType;
  final bool spawnSupportEnemies;
  final String supportEnemyType;
  final double phaseAggressionMultiplier;
  final String reason;
}
