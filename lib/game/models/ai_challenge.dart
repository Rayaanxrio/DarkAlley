class AiChallenge {
  final String id;
  final String title;
  final String type;
  final int target;
  final int timeLimit;
  final ChallengeConditions conditions;
  final ChallengeReward reward;
  final String difficulty;
  final String reason;

  AiChallenge({
    required this.id,
    required this.title,
    required this.type,
    required this.target,
    required this.timeLimit,
    required this.conditions,
    required this.reward,
    required this.difficulty,
    required this.reason,
  });

  factory AiChallenge.fromJson(Map<String, dynamic> json) {
    return AiChallenge(
      id: json['id'] as String,
      title: json['title'] as String,
      type: json['type'] as String,
      target: (json['target'] as num).toInt(),
      timeLimit: (json['timeLimit'] as num).toInt(),
      conditions: ChallengeConditions.fromJson(
          json['conditions'] as Map<String, dynamic>),
      reward: ChallengeReward.fromJson(json['reward'] as Map<String, dynamic>),
      difficulty: json['difficulty'] as String,
      reason: json['reason'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'type': type,
        'target': target,
        'timeLimit': timeLimit,
        'conditions': conditions.toJson(),
        'reward': reward.toJson(),
        'difficulty': difficulty,
        'reason': reason,
      };
}

class ChallengeConditions {
  final String? enemyType;
  final bool noDash;
  final int? maxDamageTaken;
  final int? minCombo;

  ChallengeConditions({
    this.enemyType,
    this.noDash = false,
    this.maxDamageTaken,
    this.minCombo,
  });

  factory ChallengeConditions.fromJson(Map<String, dynamic> json) {
    return ChallengeConditions(
      enemyType: json['enemyType'] as String?,
      noDash: json['noDash'] as bool? ?? false,
      maxDamageTaken: (json['maxDamageTaken'] as num?)?.toInt(),
      minCombo: (json['minCombo'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
        'enemyType': enemyType,
        'noDash': noDash,
        'maxDamageTaken': maxDamageTaken,
        'minCombo': minCombo,
      };
}

class ChallengeReward {
  final String type;
  final double value;
  final int duration;

  ChallengeReward({
    required this.type,
    required this.value,
    required this.duration,
  });

  factory ChallengeReward.fromJson(Map<String, dynamic> json) {
    return ChallengeReward(
      type: json['type'] as String,
      value: (json['value'] as num).toDouble(),
      duration: (json['duration'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type,
        'value': value,
        'duration': duration,
      };
}
