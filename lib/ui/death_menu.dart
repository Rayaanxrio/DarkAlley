import 'dart:ui';
import 'package:flutter/material.dart';
import '../game/dark_alley_game.dart';

class DeathMenu extends StatelessWidget {
  const DeathMenu({super.key, required this.game});

  final DarkAlleyGame game;

  @override
  Widget build(BuildContext context) {
    final player = game.player;
    final pacing = game.aiDirector;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Glassmorphic backdrop blur
        BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
          child: Container(
            color: Colors.black.withValues(alpha: 0.75),
          ),
        ),
        // Cyberpunk terminal scanlines or grid effect (conceptual via visual layout)
        Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutBack,
            builder: (context, val, child) {
              return Transform.scale(
                scale: val,
                child: Opacity(
                  opacity: val.clamp(0.0, 1.0),
                  child: child,
                ),
              );
            },
            child: Container(
              width: 380,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              decoration: BoxDecoration(
                color: const Color(0xFF0F0708).withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFFF2A5F),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF2A5F).withValues(alpha: 0.25),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Cyber Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'SYS_ALERT // EXPIRED',
                        style: TextStyle(
                          color: Color(0xFFFF2A5F),
                          fontFamily: 'monospace',
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 2,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        color: const Color(0xFFFF2A5F),
                        child: const Text(
                          'OFFLINE',
                          style: TextStyle(
                            color: Colors.black,
                            fontFamily: 'monospace',
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'NEURAL CONNECTION LOST',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontFamily: 'monospace',
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3,
                      shadows: [
                        Shadow(
                          color: Color(0xFFFF2A5F),
                          offset: Offset(0, 0),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Divider(color: Colors.white12, height: 1),
                  const SizedBox(height: 14),
                  // Run Stats
                  _StatRow(
                    label: 'ACT COMPLETED',
                    value: game.currentAct.title.toUpperCase(),
                  ),
                  _StatRow(
                    label: 'TOTAL RUN DISTANCE',
                    value: '${game.runDistance.toInt()} METERS',
                  ),
                  _StatRow(
                    label: 'HOSTILE ENTITIES PURGED',
                    value: '${player.killCount}',
                  ),
                  _StatRow(
                    label: 'CURRENT TENSION INDEX',
                    value: '${pacing.tension.toInt()}%',
                  ),
                  _StatRow(
                    label: 'ESTIMATED SKILL LEVEL',
                    value: pacing.playerSkill.toUpperCase(),
                    valueColor: const Color(0xFF00FF88),
                  ),
                  const SizedBox(height: 20),
                  // Buttons
                  _CyberMenuButton(
                    label: 'RE-LINK SYSTEM',
                    color: const Color(0xFF00FF88),
                    onTap: game.resumeFromDeath,
                  ),
                  const SizedBox(height: 10),
                  _CyberMenuButton(
                    label: 'ABORT TO TERMINAL',
                    color: const Color(0xFFFFAA00),
                    secondary: true,
                    onTap: game.exitToHome,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({
    required this.label,
    required this.value,
    this.valueColor = Colors.white,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.white38,
              fontFamily: 'monospace',
              fontSize: 9,
              letterSpacing: 1.5,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: valueColor,
              fontFamily: 'monospace',
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _CyberMenuButton extends StatefulWidget {
  const _CyberMenuButton({
    required this.label,
    required this.color,
    required this.onTap,
    this.secondary = false,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool secondary;

  @override
  State<_CyberMenuButton> createState() => _CyberMenuButtonState();
}

class _CyberMenuButtonState extends State<_CyberMenuButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final activeColor = widget.color;
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 60),
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _pressed
              ? activeColor.withValues(alpha: 0.9)
              : (widget.secondary
                  ? Colors.transparent
                  : activeColor.withValues(alpha: 0.15)),
          border: Border.all(
            color: activeColor.withValues(alpha: _pressed ? 1.0 : 0.8),
            width: _pressed ? 2.0 : 1.2,
          ),
          borderRadius: BorderRadius.circular(6),
          boxShadow: !_pressed && !widget.secondary
              ? [
                  BoxShadow(
                    color: activeColor.withValues(alpha: 0.15),
                    blurRadius: 6,
                    spreadRadius: 1,
                  )
                ]
              : null,
        ),
        child: Text(
          widget.label,
          style: TextStyle(
            color: _pressed && !widget.secondary ? Colors.black : Colors.white,
            fontFamily: 'monospace',
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 2,
          ),
        ),
      ),
    );
  }
}
