import 'dart:ui';
import 'package:flutter/material.dart';
import '../game/dark_alley_game.dart';

class LevelSelect extends StatefulWidget {
  const LevelSelect({super.key, required this.game});

  final DarkAlleyGame game;

  @override
  State<LevelSelect> createState() => _LevelSelectState();
}

class _LevelSelectState extends State<LevelSelect> {
  @override
  void initState() {
    super.initState();
    widget.game.playMenuMusic();
  }

  @override
  Widget build(BuildContext context) {
    final themes = widget.game.levelThemes;
    return Scaffold(
      backgroundColor: const Color(0xFF030204),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ── Cyber Background Visual Grid ──
          Positioned.fill(
            child: CustomPaint(
              painter: _GridBackgroundPainter(),
            ),
          ),
          // Top-Right Glow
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
                  color: const Color(0xFF00FFCC).withValues(alpha: 0.1),
                ),
              ),
            ),
          ),
          // Bottom-Left Glow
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
                  color: const Color(0xFFFF2A5F).withValues(alpha: 0.1),
                ),
              ),
            ),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  const Hero(
                    tag: 'level_select_title',
                    child: Material(
                      color: Colors.transparent,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'CHOOSE SECTOR',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              fontFamily: 'monospace',
                              letterSpacing: 6,
                              shadows: [
                                Shadow(
                                  color: Color(0xFF00FFCC),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'SELECT AN ACTIVE BIOME TO LOAD SIMULATION CHUNK',
                            style: TextStyle(
                              color: Colors.white38,
                              fontSize: 8,
                              fontFamily: 'monospace',
                              letterSpacing: 2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Horizontal List of Levels
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        const gap = 16.0;
                        final cardWidth = (constraints.maxWidth - gap * 2) / 3;
                        final listHeight =
                            constraints.maxHeight.clamp(140.0, 200.0).toDouble();
                        return Center(
                          child: SizedBox(
                            height: listHeight,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: themes.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: gap),
                              itemBuilder: (context, index) {
                                final theme = themes[index];
                                final locked =
                                    index >= widget.game.unlockedActCount;
                                return SizedBox(
                                  width: cardWidth.clamp(180.0, 280.0),
                                  child: _LevelButton(
                                    label: theme.toUpperCase(),
                                    locked: locked,
                                    previewAssets: _previewAssets(theme),
                                    onTap: locked
                                        ? null
                                        : () {
                                            widget.game.startGame(
                                              theme: theme,
                                              levelIndex: index,
                                            );
                                          },
                                  ),
                                );
                              },
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Back Button
                  Center(
                    child: GestureDetector(
                      onTap: () {
                        widget.game.overlays.remove('LevelSelect');
                        widget.game.overlays.add('MainMenu');
                      },
                      child: Container(
                        width: 160,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF2A5F).withValues(alpha: 0.1),
                          border: Border.all(
                            color: const Color(0xFFFF2A5F).withValues(alpha: 0.8),
                            width: 1.2,
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'RETURN TO CORE',
                          style: TextStyle(
                            color: Colors.white,
                            fontFamily: 'monospace',
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LevelButton extends StatefulWidget {
  const _LevelButton({
    required this.label,
    required this.locked,
    required this.previewAssets,
    required this.onTap,
  });

  final String label;
  final bool locked;
  final List<String> previewAssets;
  final VoidCallback? onTap;

  @override
  State<_LevelButton> createState() => _LevelButtonState();
}

class _LevelButtonState extends State<_LevelButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _hovered = true),
      onTapUp: (_) {
        setState(() => _hovered = false);
        if (widget.onTap != null) widget.onTap!();
      },
      onTapCancel: () => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: widget.locked
                ? Colors.white12
                : (_hovered
                    ? const Color(0xFF00FFCC)
                    : const Color(0xFF00FFCC).withValues(alpha: 0.45)),
            width: _hovered ? 2.0 : 1.2,
          ),
          boxShadow: _hovered && !widget.locked
              ? [
                  BoxShadow(
                    color: const Color(0xFF00FFCC).withValues(alpha: 0.25),
                    blurRadius: 10,
                    spreadRadius: 1,
                  )
                ]
              : null,
        ),
        clipBehavior: Clip.hardEdge,
        child: Stack(
          fit: StackFit.expand,
          children: [
            for (final asset in widget.previewAssets)
              Image.asset(
                asset,
                fit: BoxFit.cover,
                color: widget.locked
                    ? Colors.black.withValues(alpha: 0.8)
                    : (_hovered
                        ? Colors.black.withValues(alpha: 0.25)
                        : Colors.black.withValues(alpha: 0.45)),
                colorBlendMode: BlendMode.darken,
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.85),
                  ],
                ),
              ),
            ),
            if (widget.locked)
              Center(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.85),
                    border: Border.all(color: Colors.white24),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_outline, color: Color(0xFFFF2A5F), size: 24),
                      SizedBox(height: 6),
                      Text(
                        'SECTOR LOCKED',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFFFF2A5F),
                          fontWeight: FontWeight.bold,
                          fontFamily: 'monospace',
                          fontSize: 10,
                          letterSpacing: 1.5,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'PURGE THE PRIOR BOSS',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white38,
                          fontFamily: 'monospace',
                          fontSize: 7,
                          letterSpacing: 1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: widget.locked ? Colors.white30 : Colors.white,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                      fontSize: 11,
                      letterSpacing: 2,
                    ),
                  ),
                  if (!widget.locked) ...[
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          width: 4,
                          height: 4,
                          decoration: const BoxDecoration(
                            color: Color(0xFF00FFCC),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'LINK STABLE',
                          style: TextStyle(
                            color: Color(0xFF00FFCC),
                            fontFamily: 'monospace',
                            fontSize: 7,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

List<String> _previewAssets(String theme) {
  const indBase =
      'assets/images/parallax-industrial-web/parallax-industrial-web/Assets/Layers/';

  if (theme == 'Industrial') {
    return [
      '${indBase}bg.png',
      '${indBase}far-buildings.png',
      '${indBase}buildings.png',
      '${indBase}skill-foreground.png',
    ];
  }
  if (theme == 'The Dawn') {
    return [
      'assets/images/The Dawn/Layers/1.png',
      'assets/images/The Dawn/Layers/2.png',
      'assets/images/The Dawn/Layers/3.png',
      'assets/images/The Dawn/Layers/4.png',
    ];
  }
  if (theme == 'Blue Version') {
    return [
      'assets/images/Blue Version/layered/blue-back.png',
      'assets/images/Blue Version/layered/blue-stars.png',
    ];
  }
  if (theme == 'Old Version') {
    return [
      'assets/images/Old Version/layers/parallax-space-backgound.png',
      'assets/images/Old Version/layers/parallax-space-stars.png',
      'assets/images/Old Version/layers/parallax-space-far-planets.png',
    ];
  }

  final cityNumber = theme.replaceFirst('City ', '');
  final layers = switch (cityNumber) {
    '2' => [1, 2, 3, 4, 5, 6],
    '4' => [1, 2, 3, 4, 5, 7],
    '6' => [1, 2, 3, 4, 5, 6],
    _ => [1, 2, 3, 4, 5],
  };

  return layers
      .map((l) =>
          'assets/images/free-city-backgrounds-pixel-art/city $cityNumber/$l.png')
      .toList();
}

class _GridBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF1E1428).withValues(alpha: 0.08)
      ..strokeWidth = 1.0;

    const spacingY = 24.0;
    for (double y = 0; y < size.height; y += spacingY) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }

    const spacingX = 24.0;
    for (double x = 0; x < size.width; x += spacingX) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
