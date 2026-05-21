import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ai_challenge.dart';
import '../../core/config.dart';
import '../dark_alley_game.dart';

class ChallengeManager {
  ChallengeManager({required this.game});

  final DarkAlleyGame game;
  final List<AiChallenge> _pool = [];
  AiChallenge? activeChallenge;
  double progress = 0;

  double _challengeTimer = 0;
  int _startKills = 0;
  double _startDistance = 0;
  int _startDashUsage = 0;
  double _startDamageTaken = 0;

  bool _isInitialized = false;
  bool _isLoadingChallenges = false;
  DateTime? _generatedAt;

  Future<void> init() async {
    if (_isInitialized) return;
    await _loadLocalPool();

    final now = DateTime.now();
    bool shouldRefresh = _pool.isEmpty;

    if (_generatedAt != null) {
      final hoursAge = now.difference(_generatedAt!).inHours;
      if (hoursAge >= 24) {
        shouldRefresh = true;
        game.aiDirector.reasoningLog
            .add('[CHALLENGE] 24h pool expired. Refreshing...');
      } else {
        game.aiDirector.reasoningLog
            .add('[CHALLENGE] Pool fresh for ${24 - hoursAge}h.');
      }
    }

    if (shouldRefresh) {
      if (Config.useAgenticMode) {
        await fetchNewChallengePool();
      } else {
        _useFallbacks();
      }
    }
    _isInitialized = true;
  }

  Future<void> _loadLocalPool() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString('challenge_pool');
      if (jsonStr == null || jsonStr.isEmpty) return;

      final data = jsonDecode(jsonStr);
      if (data is! List) {
        game.aiDirector.reasoningLog
            .add('[AI CHALLENGE] Corrupted pool found, clearing.');
        await prefs.remove('challenge_pool');
        return;
      }

      _pool.clear();
      for (final item in data) {
        if (item is Map<String, dynamic>) {
          try {
            _pool.add(AiChallenge.fromJson(item));
          } catch (e) {
            // Skip malformed entries
          }
        }
      }

      final timeStr = prefs.getString('challenge_generated_at');
      if (timeStr != null) _generatedAt = DateTime.tryParse(timeStr);

      game.aiDirector.reasoningLog.add(
          '[AI CHALLENGE] Loaded ${_pool.length} challenges from storage.');
    } catch (e) {
      game.aiDirector.reasoningLog.add('[AI CHALLENGE] Storage failure: $e');
    }
  }

  Future<void> _saveLocalPool() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = jsonEncode(_pool.map((e) => e.toJson()).toList());
      await prefs.setString('challenge_pool', jsonStr);
      if (_generatedAt != null) {
        await prefs.setString(
            'challenge_generated_at', _generatedAt!.toIso8601String());
      }
    } catch (e) {
      game.aiDirector.reasoningLog.add('[AI CHALLENGE] Error saving pool: $e');
    }
  }

  Future<void> fetchNewChallengePool() async {
    if (_isLoadingChallenges) return;
    _isLoadingChallenges = true;

    game.aiDirector.reasoningLog
        .add('[AI CHALLENGE] Checking 24h refresh limit...');

    final now = DateTime.now();
    if (_generatedAt != null) {
      final hoursPassed = now.difference(_generatedAt!).inHours;
      if (hoursPassed < 24) {
        game.aiDirector.reasoningLog.add(
            '[AI CHALLENGE] Refresh blocked. Next allowed in ${24 - hoursPassed}h.');
        _isLoadingChallenges = false;
        return;
      }
    }

    game.aiDirector.reasoningLog
        .add('[AI CHALLENGE] Requesting backend proxy for new pool...');

    if (Config.backendUrl.isEmpty) {
      _useFallbacks();
      _isLoadingChallenges = false;
      return;
    }

    try {
      final response = await http.post(
        Uri.parse('${Config.backendUrl}/api/director'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'type': 'challenges',
          'metrics': {}, // Standard pool request doesn't need metrics
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List<dynamic> challengesJson = data['challenges'];

        _pool.clear();
        for (var cj in challengesJson) {
          if (cj is Map<String, dynamic>) {
            _pool.add(AiChallenge.fromJson(cj));
          }
        }

        _generatedAt = DateTime.now();
        await _saveLocalPool();
        game.aiDirector.reasoningLog.add(
            '[AI CHALLENGE] Successfully generated ${_pool.length} challenges.');
      } else {
        throw Exception('Backend returned status ${response.statusCode}');
      }
    } catch (e) {
      game.aiDirector.reasoningLog.add('[AI CHALLENGE] Backend failed: $e');
      _useFallbacks();
    } finally {
      _isLoadingChallenges = false;
    }
  }

  void _useFallbacks() {
    _generatedAt = DateTime
        .now(); // Set time even for fallbacks to prevent immediate retry
    game.aiDirector.reasoningLog
        .add('[AI CHALLENGE] Using fallback challenges.');
    _pool.clear();
    _pool.addAll([
      AiChallenge(
        id: 'fb1',
        title: 'Kill 5 enemies',
        type: 'kill',
        target: 5,
        timeLimit: 60,
        conditions: ChallengeConditions(),
        reward: ChallengeReward(type: 'damage_boost', value: 1.2, duration: 15),
        difficulty: 'easy',
        reason: 'Basic fallback.',
      ),
      AiChallenge(
        id: 'fb2',
        title: 'Run 500m without taking damage',
        type: 'distance',
        target: 500,
        timeLimit: 45,
        conditions: ChallengeConditions(maxDamageTaken: 0),
        reward: ChallengeReward(type: 'speed_boost', value: 1.1, duration: 10),
        difficulty: 'medium',
        reason: 'Evasion focus.',
      ),
      AiChallenge(
        id: 'fb3',
        title: 'Survive 30s',
        type: 'survive',
        target: 30,
        timeLimit: 30,
        conditions: ChallengeConditions(),
        reward: ChallengeReward(type: 'stamina_boost', value: 50, duration: 0),
        difficulty: 'easy',
        reason: 'Time-based fallback.',
      ),
      AiChallenge(
        id: 'fb4',
        title: 'Kill 5 enemies without damage',
        type: 'kill',
        target: 5,
        timeLimit: 40,
        conditions: ChallengeConditions(maxDamageTaken: 0),
        reward: ChallengeReward(
            type: 'score_multiplier', value: 1.35, duration: 18),
        difficulty: 'hard',
        reason: 'Risk reward fallback.',
      ),
    ]);
  }

  void update(double dt) {
    if (activeChallenge == null) return;

    _challengeTimer += dt;
    if (_challengeTimer > activeChallenge!.timeLimit) {
      failChallenge('Time limit exceeded');
      return;
    }

    final player = game.player;
    if (!player.isMounted || !player.isBodyInitialized) return;

    // Check conditions
    if (activeChallenge!.conditions.noDash &&
        player.dashUsage > _startDashUsage) {
      failChallenge('Player dashed');
      return;
    }

    if (activeChallenge!.conditions.maxDamageTaken != null) {
      final currentDamageTaken = player.damageTaken - _startDamageTaken;
      if (currentDamageTaken > activeChallenge!.conditions.maxDamageTaken!) {
        failChallenge('Too much damage taken');
        return;
      }
    }

    // Update Progress
    switch (activeChallenge!.type) {
      case 'kill':
        progress = (player.killCount - _startKills).toDouble();
        break;
      case 'distance':
        progress = player.body.position.x - _startDistance;
        break;
      case 'survive':
        progress = _challengeTimer;
        break;
      case 'combo':
        progress = player.comboCount.toDouble();
        break;
      case 'checkpoint':
        // Placeholder for checkpoint count if tracked
        break;
    }

    if (progress >= activeChallenge!.target) {
      completeChallenge();
    }
  }

  void activateChallenge(AiChallenge challenge) {
    activeChallenge = challenge;
    _challengeTimer = 0;

    final player = game.player;
    _startKills = player.killCount;
    _startDistance = player.isBodyInitialized ? player.body.position.x : 0;
    _startDashUsage = player.dashUsage;
    _startDamageTaken = player.damageTaken;

    game.aiDirector.reasoningLog
        .add('[AI CHALLENGE] Started: ${challenge.title}');
    game.aiDirector.reasoningLog.add(
        '[AI REASON] Difficulty: ${challenge.difficulty}. ${challenge.reason}');
  }

  void completeChallenge() {
    final challenge = activeChallenge!;
    game.aiDirector.reasoningLog.add('[CHALLENGE] Success: ${challenge.title}');

    _applyReward(challenge.reward);

    _pool.removeWhere((c) => c.id == challenge.id);
    activeChallenge = null;
    _saveLocalPool();

    if (_pool.isEmpty && Config.useAgenticMode) {
      fetchNewChallengePool();
    }
  }

  void failChallenge(String reason) {
    game.aiDirector.reasoningLog.add('[CHALLENGE] Failed: $reason');
    activeChallenge = null;
    // Challenge stays in pool to potentially retry?
    // Or remove it to keep pool fresh. User said "one by one during gameplay".
    // Let's keep it in pool but shuffle maybe.
  }

  void _applyReward(ChallengeReward reward) {
    game.aiDirector.reasoningLog.add('[REWARD] Applying ${reward.type}');
    final player = game.player;
    switch (reward.type) {
      case 'speed_boost':
        player.applySpeedMultiplier(reward.value, reward.duration.toDouble());
        break;
      case 'damage_boost':
        player.applyDamageMultiplier(reward.value, reward.duration.toDouble());
        break;
      case 'stamina_boost':
        player.restoreStamina(reward.value);
        break;
      case 'health_restore':
        player.restoreHealth(reward.value);
        break;
      case 'score_multiplier':
        player.applyDamageMultiplier(reward.value, reward.duration.toDouble());
        game.aiDirector.reasoningLog
            .add('[REWARD] Score pressure converted into damage boost.');
        break;
    }
  }

  AiChallenge? getNextChallenge(String difficulty) {
    if (_pool.isEmpty) return null;

    // Try to find matching difficulty
    final matches = _pool.where((c) => c.difficulty == difficulty).toList();
    if (matches.isNotEmpty) {
      return matches[Random().nextInt(matches.length)];
    }

    // Just return any
    return _pool[Random().nextInt(_pool.length)];
  }

  bool get hasChallenges => _pool.isNotEmpty;
}
