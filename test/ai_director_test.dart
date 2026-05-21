import 'dart:math';

import 'package:dark_alley/game/systems/ai_director.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('act 2 fallback encounters can select gangsters', () {
    final director = AIDirector()
      ..currentActIndex = 1
      ..pacingPhase = 'TENSION'
      ..preferredEnemies = ['zombie', 'gangster'];

    final seen = <String>{};
    for (var i = 0; i < 40; i++) {
      final plan = director.buildEncounter(Random(i));
      seen.addAll(plan.enemies);
    }

    expect(seen, contains('gangster'));
    expect(seen, isNot(contains('microwave')));
  });

  test('act 3 fallback encounters can select microwaves', () {
    final director = AIDirector()
      ..currentActIndex = 2
      ..pacingPhase = 'TENSION'
      ..preferredEnemies = ['zombie', 'gangster', 'microwave']
      ..maxCombo = 6;

    final seen = <String>{};
    for (var i = 0; i < 50; i++) {
      final plan = director.buildEncounter(Random(i + 100));
      seen.addAll(plan.enemies);
    }

    expect(seen, contains('gangster'));
    expect(seen, contains('microwave'));
  });

  test('zombie-only streak forces a legal non-zombie wave', () {
    final director = AIDirector()
      ..currentActIndex = 2
      ..pacingPhase = 'TENSION'
      ..preferredEnemies = ['zombie', 'gangster', 'microwave'];
    director.recentEncounters.addAll(['zombie_swarm', 'zombie_swarm']);

    final plan = director.buildEncounter(Random(7));

    expect(plan.enemies, isNot(equals(['zombie'])));
    expect(plan.enemies.any((e) => e == 'gangster' || e == 'microwave'), true);
  });
}
