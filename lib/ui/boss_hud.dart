import 'dart:async';

import 'package:flutter/material.dart';

import '../game/components/cinematic_boss.dart';
import '../game/dark_alley_game.dart';

class BossHUD extends StatefulWidget {
  const BossHUD({super.key, required this.game});

  final DarkAlleyGame game;

  @override
  State<BossHUD> createState() => _BossHUDState();
}

class _BossHUDState extends State<BossHUD> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 80), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final boss = widget.game.currentCinematicBoss;
    if (boss == null || !boss.showBossHealth) return const SizedBox.shrink();
    final ratio = boss.healthRatio;
    final shake = boss.healthShake > 0 ? 3.0 : 0.0;
    return Positioned(
      top: 18,
      left: 0,
      right: 0,
      child: Transform.translate(
        offset: Offset(shake, 0),
        child: Center(
          child: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${boss.bossName}  PHASE ${boss.bossPhase}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'monospace',
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 3,
                  ),
                ),
                const SizedBox(height: 4),
                boss is MinoBoss
                    ? _MinoHealthBar(ratio: ratio)
                    : _DaemonHealthBar(ratio: ratio),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MinoHealthBar extends StatelessWidget {
  const _MinoHealthBar({required this.ratio});

  final double ratio;

  @override
  Widget build(BuildContext context) {
    const under =
        'assets/images/Bosses/mino_boss/bonus_mino_healthbar_UI/mino_health_under.png';
    const progress =
        'assets/images/Bosses/mino_boss/bonus_mino_healthbar_UI/mino_health_progress.png';
    const over =
        'assets/images/Bosses/mino_boss/bonus_mino_healthbar_UI/mino_health_over.png';
    return SizedBox(
      height: 32,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: ratio),
        duration: const Duration(milliseconds: 140),
        builder: (context, animatedRatio, _) {
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(under, fit: BoxFit.fill),
              Align(
                alignment: Alignment.centerLeft,
                child: ClipRect(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    widthFactor: animatedRatio.clamp(0.0, 1.0),
                    child: SizedBox(
                      width: 360,
                      height: 32,
                      child: Image.asset(progress, fit: BoxFit.fill),
                    ),
                  ),
                ),
              ),
              Image.asset(over, fit: BoxFit.fill),
            ],
          );
        },
      ),
    );
  }
}

class _DaemonHealthBar extends StatelessWidget {
  const _DaemonHealthBar({required this.ratio});

  final double ratio;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 18,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.72),
        border: Border.all(color: const Color(0xFFFF3333), width: 1.2),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: ratio,
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFFFD166), Color(0xFFFF3333)],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
