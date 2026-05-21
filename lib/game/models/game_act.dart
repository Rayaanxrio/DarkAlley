class GameAct {
  const GameAct({
    required this.index,
    required this.title,
    required this.theme,
    required this.startDistance,
    required this.baseDifficulty,
    required this.enemyPool,
    required this.pacing,
    this.isFinal = false,
  });

  final int index;
  final String title;
  final String theme;
  final double startDistance;
  final double baseDifficulty;
  final List<String> enemyPool;
  final String pacing;
  final bool isFinal;
}
