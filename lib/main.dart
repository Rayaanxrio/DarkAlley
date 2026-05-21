import 'package:flame/game.dart';
import 'package:flame_forge2d/flame_forge2d.dart' as forge2d;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'game/dark_alley_game.dart';
import 'ui/hud.dart';
import 'ui/main_menu.dart';
import 'ui/debug_hud.dart';
import 'ui/level_select.dart';
import 'ui/pause_menu.dart';
import 'ui/run_summary.dart';
import 'ui/boss_hud.dart';
import 'ui/boss_narrative.dart';
import 'ui/story_overlay.dart';
import 'ui/death_menu.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _configureForge2DForPixelWorld();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  runApp(const App());
}

void _configureForge2DForPixelWorld() {
  const maxPixelTranslationPerStep = 80.0;
  forge2d.maxTranslation = maxPixelTranslationPerStep;
  forge2d.maxTranslationSquared =
      maxPixelTranslationPerStep * maxPixelTranslationPerStep;
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DARKALLEY',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(brightness: Brightness.dark),
      home: Scaffold(
        body: GameWidget<DarkAlleyGame>(
          game: DarkAlleyGame(),
          loadingBuilder: (context) => _LoadingScreen(),
          overlayBuilderMap: {
            'MainMenu': (context, game) => MainMenu(game: game),
            'LevelSelect': (context, game) => LevelSelect(game: game),
            'HUD': (context, game) => HUD(game: game),
            'DebugHUD': (context, game) => DebugHUD(game: game),
            'PauseMenu': (context, game) => PauseMenu(game: game),
            'RunSummary': (context, game) => RunSummary(game: game),
            'BossHUD': (context, game) => BossHUD(game: game),
            'BossNarrative': (context, game) => BossNarrative(game: game),
            'StoryOverlay': (context, game) => StoryOverlay(game: game),
            'DeathMenu': (context, game) => DeathMenu(game: game),
          },
          initialActiveOverlays: const ['MainMenu'],
        ),
      ),
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'INITIALIZING...',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontFamily: 'monospace',
                letterSpacing: 4,
              ),
            ),
            SizedBox(height: 24),
            SizedBox(
              width: 180,
              child: LinearProgressIndicator(
                color: Colors.white,
                backgroundColor: Colors.white10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
