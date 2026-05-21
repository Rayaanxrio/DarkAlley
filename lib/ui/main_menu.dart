import 'dart:ui';
import 'package:flutter/material.dart';
import '../game/dark_alley_game.dart';

class MainMenu extends StatelessWidget {
  final DarkAlleyGame game;
  const MainMenu({super.key, required this.game});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF030204),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ── Cyber Background Visual Grid & Glows ──
          Positioned.fill(
            child: CustomPaint(
              painter: _GridBackgroundPainter(),
            ),
          ),
          // Top-Right Glowing Orb
          Positioned(
            top: -100,
            right: -100,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 80, sigmaY: 80),
              child: Container(
                width: 320,
                height: 320,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF00FFCC).withValues(alpha: 0.12),
                ),
              ),
            ),
          ),
          // Bottom-Left Glowing Orb
          Positioned(
            bottom: -80,
            left: -80,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 70, sigmaY: 70),
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFFF2A5F).withValues(alpha: 0.12),
                ),
              ),
            ),
          ),

          // Main Layout
          SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 3),
                // Cyberpunk Header Logo
                Hero(
                  tag: 'main_logo',
                  child: Material(
                    color: Colors.transparent,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Decorative Header Line
                        Container(
                          width: 240,
                          height: 1,
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.transparent,
                                Color(0xFFFF2A5F),
                                Color(0xFF00FFCC),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'DARK',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 54,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 16,
                            fontFamily: 'monospace',
                            height: 0.95,
                            shadows: [
                              Shadow(
                                color: Color(0xFFFF2A5F),
                                offset: Offset(0, 0),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                        ),
                        const Text(
                          'ALLEY',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 54,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 16,
                            fontFamily: 'monospace',
                            height: 0.95,
                            shadows: [
                              Shadow(
                                color: Color(0xFF00FFCC),
                                offset: Offset(0, 0),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        // Subtitle Box
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            border: Border.all(
                              color: const Color(0xFF00FFCC).withValues(alpha: 0.6),
                              width: 1,
                            ),
                          ),
                          child: const Text(
                            'AI · CYBERPUNK · PLATFORMER',
                            style: TextStyle(
                              color: Color(0xFF00FFCC),
                              fontSize: 9,
                              letterSpacing: 3,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // AI Status indicator
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: game.aiDirector.apiWorking
                            ? const Color(0xFF00FF88)
                            : const Color(0xFFFFAA00),
                        borderRadius: BorderRadius.circular(4),
                        boxShadow: [
                          BoxShadow(
                            color: (game.aiDirector.apiWorking
                                    ? const Color(0xFF00FF88)
                                    : const Color(0xFFFFAA00))
                                .withValues(alpha: 0.6),
                            blurRadius: 8,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      game.aiDirector.apiWorking
                          ? 'AI DIRECTOR: ONLINE'
                          : 'AI DIRECTOR: LOCAL MODE',
                      style: TextStyle(
                        color: game.aiDirector.apiWorking
                            ? const Color(0xFF00FF88)
                            : const Color(0xFFFFAA00),
                        fontSize: 8,
                        fontFamily: 'monospace',
                        letterSpacing: 2,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const Spacer(flex: 2),
                // Buttons Panel
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: Column(
                    children: [
                      _CyberButton(
                        label: 'START GAME',
                        color: const Color(0xFF00FFCC),
                        onTap: () {
                          game.openLevelSelect();
                        },
                      ),
                      const SizedBox(height: 14),
                      _CyberButton(
                        label: 'INTERFACE BINDINGS',
                        color: const Color(0xFFFF2A5F),
                        secondary: true,
                        onTap: () => _showControls(context),
                      ),
                    ],
                  ),
                ),
                const Spacer(flex: 3),
                // Version Info
                const Text(
                  'SYSTEM: V2.1 // COGNITIVE ENGINE ACTIVE // FREE RUNNING',
                  style: TextStyle(
                    color: Colors.white24,
                    fontSize: 8,
                    fontFamily: 'monospace',
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showControls(BuildContext context) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close Dialog',
      barrierColor: Colors.black87,
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, anim1, anim2) {
        return Center(
          child: ScaleTransition(
            scale: anim1,
            child: AlertDialog(
              backgroundColor: const Color(0xFF0C0A0E),
              shape: RoundedRectangleBorder(
                side: const BorderSide(color: Color(0xFFFF2A5F), width: 1.5),
                borderRadius: BorderRadius.circular(8),
              ),
              title: const Row(
                children: [
                  Icon(Icons.terminal, color: Color(0xFFFF2A5F), size: 18),
                  SizedBox(width: 8),
                  Text(
                    'INTERFACE BINDINGS',
                    style: TextStyle(
                      color: Colors.white,
                      fontFamily: 'monospace',
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 3,
                    ),
                  ),
                ],
              ),
              content: const SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ControlRow('A / D / ◀ ▶', 'MOVE HORIZONTAL'),
                    _ControlRow('W / SPACE / ▲', 'JUMP IMPULSE'),
                    _ControlRow('J', 'ATTACK MELEE'),
                    _ControlRow('S / ▼', 'CROUCH / STANCE'),
                    _ControlRow('SHIFT / L', 'TACTICAL DASH'),
                    _ControlRow('DBG', 'TOGGLE TELEMETRY PANEL'),
                  ],
                ),
              ),
              actions: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF2A5F).withValues(alpha: 0.1),
                      border: Border.all(color: const Color(0xFFFF2A5F)),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'CLOSE TERMINAL',
                      style: TextStyle(
                        color: Colors.white,
                        fontFamily: 'monospace',
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ControlRow extends StatelessWidget {
  final String keyLabel;
  final String action;
  const _ControlRow(this.keyLabel, this.action);
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 110,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white10,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              keyLabel,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF00FFCC),
                fontFamily: 'monospace',
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            action,
            style: const TextStyle(
              color: Colors.white70,
              fontFamily: 'monospace',
              fontSize: 10,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _CyberButton extends StatefulWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool secondary;
  const _CyberButton({
    required this.label,
    required this.color,
    required this.onTap,
    this.secondary = false,
  });

  @override
  State<_CyberButton> createState() => _CyberButtonState();
}

class _CyberButtonState extends State<_CyberButton> {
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
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _pressed
              ? activeColor.withValues(alpha: 0.9)
              : (widget.secondary
                  ? Colors.transparent
                  : activeColor.withValues(alpha: 0.15)),
          border: Border.all(
            color: activeColor.withValues(alpha: _pressed ? 1.0 : 0.8),
            width: _pressed ? 2.2 : 1.2,
          ),
          borderRadius: BorderRadius.circular(8),
          boxShadow: !_pressed && !widget.secondary
              ? [
                  BoxShadow(
                    color: activeColor.withValues(alpha: 0.15),
                    blurRadius: 8,
                    spreadRadius: 1,
                  )
                ]
              : null,
        ),
        child: Text(
          widget.label,
          style: TextStyle(
            color: _pressed && !widget.secondary ? Colors.black : Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.bold,
            letterSpacing: 3,
            fontFamily: 'monospace',
          ),
        ),
      ),
    );
  }
}

class _GridBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF1E1428).withValues(alpha: 0.08)
      ..strokeWidth = 1.0;

    // Draw horizontal grid lines
    const spacingY = 24.0;
    for (double y = 0; y < size.height; y += spacingY) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }

    // Draw vertical grid lines
    const spacingX = 24.0;
    for (double x = 0; x < size.width; x += spacingX) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    // Highlight horizontal scan lines at the bottom for cyberpunk look
    final accentPaint = Paint()
      ..color = const Color(0xFFFF2A5F).withValues(alpha: 0.025)
      ..strokeWidth = 1.5;
    for (double y = size.height * 0.6; y < size.height; y += 48.0) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), accentPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
