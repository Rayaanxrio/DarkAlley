import 'dart:async';
import 'package:flutter/material.dart';
import '../game/dark_alley_game.dart';

/// On-screen controls HUD with player health bar
/// Left side: D-pad (LEFT, RIGHT) + CROUCH
/// Right side: JUMP, ATTACK, DASH
class HUD extends StatefulWidget {
  const HUD({super.key, required this.game});
  final DarkAlleyGame game;

  @override
  State<HUD> createState() => _HUDState();
}

class _HUDState extends State<HUD> {
  late Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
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
    final game = widget.game;
    final player = game.player;

    return Stack(
      children: [
        // ── TOP-LEFT: PLAYER HEALTH BAR ─────────────────────────────────
        Positioned(
          top: 12,
          left: 12,
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.7),
              border: Border.all(color: Colors.white24, width: 1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Name label
                const Text(
                  'PLAYER',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 8,
                    fontFamily: 'monospace',
                    letterSpacing: 2,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
                // Health bar
                SizedBox(
                  width: 120,
                  height: 10,
                  child: CustomPaint(
                    painter: _HealthBarPainter(
                      ratio: player.isMounted
                          ? (player.health / player.maxHealth).clamp(0.0, 1.0)
                          : 1.0,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                // HP text
                Text(
                  '${player.health.toInt()} / ${player.maxHealth.toInt()}',
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 8,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
          ),
        ),

        // ── TOP-CENTER: Kill counter ────────────────────────────────────
        Positioned(
          top: 12,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                border: Border.all(color: const Color(0xFFFF4444), width: 1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cancel, color: Color(0xFFFF4444), size: 12),
                  const SizedBox(width: 4),
                  Text(
                    '${player.killCount}  x${game.aiDirector.comboMultiplier.toStringAsFixed(1)}  ${game.aiDirector.score}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        Positioned(
          top: 52,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                border: Border.all(color: Colors.white24),
              ),
              child: Text(
                '${game.currentAct.title}  |  ${game.aiDirector.pacingPhase} ${game.aiDirector.tension.toStringAsFixed(0)}',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 9,
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),

        // ── LEFT: MOVEMENT CONTROLS ─────────────────────────────────────
        Positioned(
          left: 16,
          bottom: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Crouch button above D-pad
              _ControlBtn(
                label: 'CRC',
                color: const Color(0xFF00CCFF),
                size: 48,
                fontSize: 9,
                onDown: () => game.playerCrouch(true),
                onUp: () => game.playerCrouch(false),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  _ControlBtn(
                    icon: Icons.arrow_left_rounded,
                    onDown: () => game.setInput(left: true),
                    onUp: () => game.setInput(left: false),
                  ),
                  const SizedBox(width: 6),
                  _ControlBtn(
                    icon: Icons.arrow_right_rounded,
                    onDown: () => game.setInput(right: true),
                    onUp: () => game.setInput(right: false),
                  ),
                ],
              ),
            ],
          ),
        ),

        // ── RIGHT: ACTION CONTROLS ──────────────────────────────────────
        Positioned(
          right: 16,
          bottom: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // DASH button above the main actions
              _ControlBtn(
                label: 'DSH',
                color: const Color(0xFFFF6600),
                size: 48,
                fontSize: 9,
                onDown: () => game.playerDash(),
                onUp: () {},
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  _ControlBtn(
                    label: 'ATK',
                    color: const Color(0xFFFF2222),
                    onDown: () => game.playerAttack(),
                    onUp: () {},
                  ),
                  const SizedBox(width: 8),
                  _ControlBtn(
                    label: 'JMP',
                    color: Colors.white,
                    labelColor: Colors.black,
                    onDown: () => game.playerJump(true),
                    onUp: () => game.playerJump(false),
                  ),
                ],
              ),
            ],
          ),
        ),

        // ── TOP-RIGHT: Pause + Debug toggle ─────────────────────────────
        Positioned(
          top: 12,
          right: 12,
          child: Row(
            children: [
              // Debug toggle
              GestureDetector(
                onTap: () {
                  game.debugEnabled = !game.debugEnabled;
                  if (game.debugEnabled) {
                    game.overlays.add('DebugHUD');
                  } else {
                    game.overlays.remove('DebugHUD');
                  }
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    border:
                        Border.all(color: const Color(0xFF00FF88), width: 1),
                  ),
                  child: const Text(
                    'DBG',
                    style: TextStyle(
                      color: Color(0xFF00FF88),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Pause
              GestureDetector(
                onTap: game.openPauseMenu,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    border: Border.all(color: Colors.white38),
                  ),
                  child: const Text(
                    '❚❚',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontFamily: 'monospace'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Custom painted health bar with gradient and glow
class _HealthBarPainter extends CustomPainter {
  final double ratio;
  _HealthBarPainter({required this.ratio});

  @override
  void paint(Canvas canvas, Size size) {
    // Background
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width, size.height),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFF1A0000),
    );

    // Health fill
    if (ratio > 0) {
      final Color barColor;
      if (ratio > 0.5) {
        barColor = const Color(0xFF00FF44);
      } else if (ratio > 0.25) {
        barColor = const Color(0xFFFFAA00);
      } else {
        barColor = const Color(0xFFFF2222);
      }

      final gradient = LinearGradient(
        colors: [barColor, barColor.withValues(alpha: 0.7)],
      );

      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width * ratio, size.height),
        const Radius.circular(2),
      );

      canvas.drawRRect(
        rect,
        Paint()..shader = gradient.createShader(rect.outerRect),
      );
    }

    // Border
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width, size.height),
        const Radius.circular(2),
      ),
      Paint()
        ..color = const Color(0x44FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5,
    );
  }

  @override
  bool shouldRepaint(covariant _HealthBarPainter old) => old.ratio != ratio;
}

class _ControlBtn extends StatefulWidget {
  final IconData? icon;
  final String? label;
  final Color color;
  final Color labelColor;
  final double size;
  final double fontSize;
  final VoidCallback onDown;
  final VoidCallback onUp;

  const _ControlBtn({
    this.icon,
    this.label,
    this.color = Colors.white,
    this.labelColor = Colors.white,
    this.size = 56,
    this.fontSize = 11,
    required this.onDown,
    required this.onUp,
  });

  @override
  State<_ControlBtn> createState() => _ControlBtnState();
}

class _ControlBtnState extends State<_ControlBtn> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) {
        setState(() => _pressed = true);
        widget.onDown();
      },
      onPointerUp: (_) {
        setState(() => _pressed = false);
        widget.onUp();
      },
      onPointerCancel: (_) {
        setState(() => _pressed = false);
        widget.onUp();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 50),
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: _pressed
              ? widget.color.withValues(alpha: 0.85)
              : Colors.black.withValues(alpha: 0.5),
          border: Border.all(
            color: widget.color.withValues(alpha: _pressed ? 1.0 : 0.45),
            width: _pressed ? 2.5 : 1.5,
          ),
          borderRadius: BorderRadius.circular(8),
          boxShadow: _pressed
              ? [
                  BoxShadow(
                    color: widget.color.withValues(alpha: 0.3),
                    blurRadius: 8,
                    spreadRadius: 1,
                  )
                ]
              : null,
        ),
        child: Center(
          child: widget.icon != null
              ? Icon(widget.icon,
                  color: _pressed ? Colors.black : widget.color, size: 28)
              : Text(
                  widget.label!,
                  style: TextStyle(
                    color: _pressed ? Colors.black : widget.labelColor,
                    fontWeight: FontWeight.bold,
                    fontSize: widget.fontSize,
                    fontFamily: 'monospace',
                    letterSpacing: 1,
                  ),
                ),
        ),
      ),
    );
  }
}
