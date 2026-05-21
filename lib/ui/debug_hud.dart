import 'dart:async';
import 'package:flutter/material.dart';
import '../game/dark_alley_game.dart';

/// Cyberpunk-style debug HUD overlay showing real-time game metrics.
class DebugHUD extends StatefulWidget {
  const DebugHUD({super.key, required this.game});
  final DarkAlleyGame game;

  @override
  State<DebugHUD> createState() => _DebugHUDState();
}

class _DebugHUDState extends State<DebugHUD> {
  late Timer _refreshTimer;
  int _fps = 0;
  int _frameCount = 0;
  late DateTime _lastFpsTime;

  @override
  void initState() {
    super.initState();
    _lastFpsTime = DateTime.now();
    _refreshTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _refreshTimer.cancel();
    super.dispose();
  }

  void _updateFps() {
    _frameCount++;
    final now = DateTime.now();
    final elapsed = now.difference(_lastFpsTime).inMilliseconds;
    if (elapsed >= 1000) {
      _fps = (_frameCount * 1000 / elapsed).round();
      _frameCount = 0;
      _lastFpsTime = now;
    }
  }

  @override
  Widget build(BuildContext context) {
    _updateFps();
    final game = widget.game;
    final ai = game.aiDirector;
    final player = game.player;

    return Positioned(
      top: 48,
      left: 10,
      right: 10,
      child: Container(
        constraints: const BoxConstraints(maxHeight: 190),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xDD0A0A1A),
          border: Border.all(color: const Color(0xFF00FF88), width: 1),
          borderRadius: BorderRadius.circular(4),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00FF88).withValues(alpha: 0.15),
              blurRadius: 12,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: const Color(0xFF00FF88),
                    borderRadius: BorderRadius.circular(3),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF00FF88).withValues(alpha: 0.5),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'DEBUG_PANEL',
                  style: TextStyle(
                    color: Color(0xFF00FF88),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                    letterSpacing: 2,
                  ),
                ),
                const Spacer(),
                Text(
                  'FPS: $_fps',
                  style: TextStyle(
                    color: _fps > 50
                        ? const Color(0xFF00FF88)
                        : (_fps > 30
                            ? const Color(0xFFFFAA00)
                            : const Color(0xFFFF2222)),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: () {
                    game.debugEnabled = false;
                    game.overlays.remove('DebugHUD');
                  },
                  child: Container(
                    width: 28,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.4),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: const Text(
                      'X',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              height: 1,
              color: const Color(0xFF00FF88).withValues(alpha: 0.2),
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _DebugSection(
                    title: 'SYSTEM',
                    rows: [
                      _RowData(
                        'API',
                        ai.apiWorking ? 'CONNECTED' : 'LOCAL',
                        ai.apiWorking
                            ? const Color(0xFF00FF88)
                            : const Color(0xFFFFAA00),
                      ),
                      _RowData(
                        'RESP',
                        ai.lastResponseTime != null
                            ? '${DateTime.now().difference(ai.lastResponseTime!).inSeconds}s'
                            : 'N/A',
                        Colors.white54,
                      ),
                      _RowData('BG', game.currentBiome, Colors.white54),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _DebugSection(
                    title: 'PLAYER',
                    rows: [
                      _RowData('STATE', player.currentState.name.toUpperCase(),
                          const Color(0xFF00CCFF)),
                      _RowData(
                        'POS',
                        'X:${player.isBodyInitialized ? player.body.position.x.toStringAsFixed(0) : "?"} Y:${player.isBodyInitialized ? player.body.position.y.toStringAsFixed(0) : "?"}',
                        Colors.white54,
                      ),
                      _RowData(
                        'VEL',
                        '${player.velocity.x.toStringAsFixed(0)},${player.velocity.y.toStringAsFixed(0)}',
                        player.velocity.length > 10
                            ? const Color(0xFF00FF88)
                            : Colors.white54,
                      ),
                      _RowData(
                        'GROUND',
                        player.isGrounded ? 'YES' : 'NO',
                        player.isGrounded
                            ? const Color(0xFF00FF88)
                            : const Color(0xFFFF6644),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _DebugSection(
                    title: 'DIRECTOR',
                    rows: [
                      _RowData('ACT', game.currentAct.title,
                          const Color(0xFF00CCFF)),
                      _RowData(
                        'DIST',
                        game.runDistance.toStringAsFixed(0),
                        Colors.white54,
                      ),
                      _RowData(
                        'TENSION',
                        '${ai.tension.toStringAsFixed(0)} ${ai.pacingPhase}',
                        const Color(0xFFFFAA00),
                      ),
                      _RowData(
                        'DIFF',
                        ai.difficulty.toUpperCase(),
                        ai.difficulty == 'easy'
                            ? const Color(0xFF00FF88)
                            : ai.difficulty == 'hard'
                                ? const Color(0xFFFF6644)
                                : ai.difficulty == 'extreme'
                                    ? const Color(0xFFFF2222)
                                    : const Color(0xFFFFAA00),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _DebugSection(
                    title: 'COMBAT',
                    rows: [
                      _RowData('SKILL', ai.playerSkill.toUpperCase(),
                          const Color(0xFF00CCFF)),
                      _RowData('ENEMY', '${game.enemyCount}',
                          const Color(0xFFFF6644)),
                      _RowData(
                          'HPx',
                          '${(ai.enemyHealthMultiplier * 100).toStringAsFixed(0)}%',
                          Colors.white54),
                      _RowData('MICRO', game.microwavePhase.toUpperCase(),
                          const Color(0xFFFFAA00)),
                      _RowData(
                          'SWARM', '${ai.zombieSwarmSize}', Colors.white54),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _DebugSection(
                    title: 'SCORE',
                    rows: [
                      _RowData('KILLS', '${player.killCount}', Colors.white54),
                      _RowData('SCORE', '${ai.score}', const Color(0xFF00FF88)),
                      _RowData(
                        'COMBO',
                        '${ai.maxCombo} x${ai.comboMultiplier.toStringAsFixed(1)}',
                        Colors.white54,
                      ),
                      _RowData(
                        'DMG',
                        player.damageDealt.toStringAsFixed(0),
                        Colors.white54,
                      ),
                      _RowData('CHK', game.lastCheckpointX.toStringAsFixed(0),
                          const Color(0xFF00FF88)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: _AiLogPanel(logs: ai.reasoningLog),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DebugSection extends StatelessWidget {
  const _DebugSection({required this.title, required this.rows});

  final String title;
  final List<_RowData> rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFF00FF88),
            fontSize: 8,
            fontFamily: 'monospace',
            letterSpacing: 1.5,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 3),
        ...rows.map((row) => _Row(row.label, row.value, row.color)),
      ],
    );
  }
}

class _AiLogPanel extends StatelessWidget {
  const _AiLogPanel({required this.logs});

  final List<String> logs;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'AI_LOG',
          style: TextStyle(
            color: Color(0xFF00FF88),
            fontSize: 8,
            fontFamily: 'monospace',
            letterSpacing: 1.5,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 3),
        Container(
          height: 104,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.25),
            border: Border.all(color: Colors.white10),
          ),
          child: logs.isEmpty
              ? const Text(
                  '> NO LOGS',
                  style: TextStyle(
                    color: Colors.white38,
                    fontSize: 8,
                    fontFamily: 'monospace',
                  ),
                )
              : ListView(
                  padding: EdgeInsets.zero,
                  children: logs.reversed.take(6).map((log) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        '> $log',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 8,
                          fontFamily: 'monospace',
                          height: 1.1,
                        ),
                      ),
                    );
                  }).toList(),
                ),
        ),
      ],
    );
  }
}

class _RowData {
  const _RowData(this.label, this.value, this.color);

  final String label;
  final String value;
  final Color color;
}

class _Row extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  const _Row(this.label, this.value, this.valueColor);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            flex: 4,
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white38,
                fontSize: 8,
                fontFamily: 'monospace',
                letterSpacing: 1,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: TextStyle(
                color: valueColor,
                fontSize: 9,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
