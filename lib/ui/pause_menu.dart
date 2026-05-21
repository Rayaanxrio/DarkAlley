import 'dart:ui';
import 'package:flutter/material.dart';
import '../game/dark_alley_game.dart';

class PauseMenu extends StatelessWidget {
  const PauseMenu({super.key, required this.game});

  final DarkAlleyGame game;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Glassmorphic backdrop blur
        BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 6.0, sigmaY: 6.0),
          child: Container(
            color: Colors.black.withValues(alpha: 0.7),
          ),
        ),
        Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 250),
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
              width: 320,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
              decoration: BoxDecoration(
                color: const Color(0xFF0A080C).withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF00FFCC),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF00FFCC).withValues(alpha: 0.25),
                    blurRadius: 18,
                    spreadRadius: 1,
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
                        'SYSTEM // PAUSED',
                        style: TextStyle(
                          color: Color(0xFF00FFCC),
                          fontFamily: 'monospace',
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 2,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        color: const Color(0xFF00FFCC),
                        child: const Text(
                          'HOLD',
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
                  const SizedBox(height: 14),
                  const Text(
                    'SIMULATION PAUSED',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontFamily: 'monospace',
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3,
                      shadows: [
                        Shadow(
                          color: Color(0xFF00FFCC),
                          offset: Offset(0, 0),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Divider(color: Colors.white12, height: 1),
                  const SizedBox(height: 16),
                  // Buttons
                  _PauseMenuButton(
                    label: 'RESUME SIMULATION',
                    color: const Color(0xFF00FFCC),
                    onTap: game.resumeFromPause,
                  ),
                  const SizedBox(height: 10),
                  _PauseMenuButton(
                    label: 'ABORT TO TERMINAL',
                    color: const Color(0xFFFF2A5F),
                    secondary: true,
                    onTap: game.exitToHome,
                  ),
                  const SizedBox(height: 10),
                  _PauseMenuButton(
                    label: 'TERMINATE PROCESS',
                    color: Colors.white30,
                    secondary: true,
                    onTap: game.closeGame,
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

class _PauseMenuButton extends StatefulWidget {
  const _PauseMenuButton({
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
  State<_PauseMenuButton> createState() => _PauseMenuButtonState();
}

class _PauseMenuButtonState extends State<_PauseMenuButton> {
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
        height: 42,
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
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 2,
          ),
        ),
      ),
    );
  }
}
