import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame_audio/flame_audio.dart';
import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'components/checkpoint_flag.dart';
import 'components/cinematic_boss.dart';
import 'components/zombie_enemy.dart';
import 'components/player.dart';
import 'components/parallax_background.dart';
import 'components/enemy.dart';
import 'components/microwave_enemy.dart';
import 'models/game_act.dart';
import 'systems/ai_director.dart';
import 'systems/procedural_generator.dart';
import 'systems/challenge_manager.dart';

/// zoom = 1.0: 1 world unit = 1 pixel.
class DarkAlleyGame extends Forge2DGame
    with HasKeyboardHandlerComponents, HasCollisionDetection {
  DarkAlleyGame() : super(gravity: Vector2.zero(), zoom: 1.0);

  late final Player player;
  late final AIDirector aiDirector;
  late final ProceduralGenerator generator;
  late final ChallengeManager challengeManager;
  late final ParallaxBackgroundComponent backgroundComponent;
  late RectangleComponent _biomeOverlay;
  final List<GameAct> acts = const [
    GameAct(
      index: 0,
      title: 'ACT 1 - The Dawn',
      theme: 'The Dawn',
      startDistance: 0,
      baseDifficulty: 0.82,
      enemyPool: ['zombie'],
      pacing: 'Intro / Easy',
    ),
    GameAct(
      index: 1,
      title: 'ACT 2 - Industrial District',
      theme: 'Industrial',
      startDistance: 1500,
      baseDifficulty: 1.0,
      enemyPool: ['zombie', 'gangster'],
      pacing: 'Normal',
    ),
    GameAct(
      index: 2,
      title: 'ACT 3 - Chaos City',
      theme: 'City 6',
      startDistance: 3000,
      baseDifficulty: 1.22,
      enemyPool: ['zombie', 'gangster', 'gangster'],
      pacing: 'Hard',
    ),
    GameAct(
      index: 3,
      title: 'ACT 4 - Blue Simulation',
      theme: 'Blue Version',
      startDistance: 5000,
      baseDifficulty: 1.45,
      enemyPool: ['gangster', 'microwave', 'zombie'],
      pacing: 'Very Hard',
    ),
    GameAct(
      index: 4,
      title: 'ACT 5 - Corrupted Old World',
      theme: 'Old Version',
      startDistance: 6500,
      baseDifficulty: 1.68,
      enemyPool: ['microwave', 'gangster', 'zombie'],
      pacing: 'Final Phase',
      isFinal: true,
    ),
  ];
  late final List<String> levelThemes = acts.map((act) => act.theme).toList();

  // ── Input state exposed for HUD buttons ──────────────────────────────────
  bool _leftHeld = false;
  bool _rightHeld = false;
  double _directorTrackTimer = 0;
  double lastCheckpointX = 100;
  double _savedCheckpointHealth = 100;
  int currentLevelIndex = 0;
  int currentActIndex = 0;
  int unlockedActCount = 1;
  double _runStartX = 100;
  double _levelStartX = 100;
  double _currentActElapsedSeconds = 0;
  int _lastBossHoldLogSecond = -1;
  bool _bossSpawned = false;
  bool _bossSelectionRequested = false;
  bool _bossIntroActive = false;
  bool _bossDefeatStarted = false;
  double _bossDefeatTimer = 0;
  bool _runCompleted = false;
  Enemy? _levelBoss;
  double _supportSpawnTimer = 4;
  final List<_BossArenaWall> _bossArenaWalls = [];
  double? _bossArenaLeft;
  double? _bossArenaRight;
  final Map<String, AudioPool> _soundPools = {};
  int _actStartKills = 0;
  int _actZombieKills = 0;
  int _actDashCueCount = 0;
  bool _lowHealthCuePlayed = false;
  bool _menuMusicPlaying = false;
  double _musicVolumeTimer = 0;

  void setInput({bool? left, bool? right}) {
    if (left != null) _leftHeld = left;
    if (right != null) _rightHeld = right;
    final h = (_rightHeld ? 1 : 0) - (_leftHeld ? 1 : 0);
    player.setHorizontalInput(h);
  }

  void playerJump(bool held) {
    if (held) player.requestJump();
    player.setJumpHeld(held);
  }

  void playerAttack() => player.requestAttack();
  void playerCrouch(bool down) => player.setCrouch(down);
  void playerDash() => player.requestDash();

  // ── Debug state ──────────────────────────────────────────────────────────
  bool debugEnabled = false;
  String currentBiome = 'The Dawn';
  double get runDistance => player.isBodyInitialized
      ? (player.body.position.x - _runStartX).clamp(0, double.infinity)
      : 0;
  GameAct get currentAct => acts[currentActIndex];
  double get currentActElapsedSeconds => _currentActElapsedSeconds;
  double get actEndX => _levelStartX + aiDirector.levelLength;
  bool get isBossActive =>
      _levelBoss != null && _levelBoss!.isMounted && !_levelBoss!.isDead;
  CinematicBoss? get currentCinematicBoss =>
      _levelBoss is CinematicBoss ? _levelBoss as CinematicBoss : null;
  String bossNarrativeTitle = '';
  String bossNarrativeLine = '';
  String storyTitle = '';
  String storyLine = '';
  int get enemyCount {
    int count = 0;
    for (final c in world.children) {
      if (c is Enemy && c.isMounted && !c.isDead) count++;
    }
    return count;
  }

  String get microwavePhase {
    for (final c in world.children) {
      if (c is MicrowaveEnemy && c.isMounted && !c.isDead) {
        return c.phaseLabel;
      }
    }
    return 'None';
  }

  // ─────────────────────────────────────────────────────────────────────────
  @override
  Color backgroundColor() => const Color(0xFF050505);

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    aiDirector = AIDirector();
    await aiDirector.loadCachedDecision();
    generator = ProceduralGenerator(game: this);
    await FlameAudio.bgm.initialize();
    await FlameAudio.audioCache.loadAll([
      'industrial.ogg',
      'after3dash.wav',
      'After3zombieskill.wav',
      'after6enemies.wav',
      'Afterdeath.wav',
      'atstart.wav',
      'beforeboss.wav',
      'Gameover.wav',
      'lowhealth.wav',
    ]);
    await _loadSoundPools();

    // Pre-load heavy image assets to prevent frame drops when spawning dynamically
    await images.loadAll([
      'texture_16px 6.png',
      'texture_16px 7.png',
      'texture_16px 36.png',
      'Player Sprite/spritesheets/crouch-attack.png',
      'Enemy Sprites/Zombie/spritesheets/idle.png',
      'Enemy Sprites/Zombie/spritesheets/walk.png',
      'Enemy Sprites/Zombie/spritesheets/attack.png',
      'Enemy Sprites/Zombie/spritesheets/hurt.png',
      'Enemy Sprites/Zombie/spritesheets/death.png',
      'Enemy Sprites/Gangsters/spritesheets/idle.png',
      'Enemy Sprites/Gangsters/spritesheets/walk.png',
      'Enemy Sprites/Gangsters/spritesheets/attack.png',
      'Enemy Sprites/Gangsters/spritesheets/shot.png',
      'Enemy Sprites/Gangsters/spritesheets/recharge.png',
      'Enemy Sprites/Gangsters/spritesheets/hurt.png',
      'Enemy Sprites/Gangsters/spritesheets/death.png',
      'Enemy Sprites/Microwave/spritesheets/idle.png',
      'Enemy Sprites/Microwave/spritesheets/walk.png',
      'Enemy Sprites/Microwave/spritesheets/attack.png',
      'Enemy Sprites/Microwave/spritesheets/hurt.png',
      'Enemy Sprites/Microwave/spritesheets/death.png',
      'Enemy Sprites/Microwave/Fireball loop.png',
      'Enemy Sprites/Microwave/Fireball Explosion.png',
      'The Dawn/Layers/1.png',
      'The Dawn/Layers/2.png',
      'The Dawn/Layers/3.png',
      'The Dawn/Layers/4.png',
      'parallax-industrial-web/parallax-industrial-web/Assets/Layers/bg.png',
      'parallax-industrial-web/parallax-industrial-web/Assets/Layers/far-buildings.png',
      'parallax-industrial-web/parallax-industrial-web/Assets/Layers/buildings.png',
      'parallax-industrial-web/parallax-industrial-web/Assets/Layers/skill-foreground.png',
      'free-city-backgrounds-pixel-art/city 6/1.png',
      'free-city-backgrounds-pixel-art/city 6/2.png',
      'free-city-backgrounds-pixel-art/city 6/3.png',
      'free-city-backgrounds-pixel-art/city 6/4.png',
      'free-city-backgrounds-pixel-art/city 6/5.png',
      'free-city-backgrounds-pixel-art/city 6/6.png',
      'Blue Version/layered/blue-back.png',
      'Blue Version/layered/blue-stars.png',
      'Old Version/layers/parallax-space-backgound.png',
      'Old Version/layers/parallax-space-stars.png',
      'Old Version/layers/parallax-space-far-planets.png',
      for (var i = 1; i <= 6; i++)
        'Bosses/Deamon_bose/01_demon_idle/demon_idle_$i.png',
      for (var i = 1; i <= 12; i++)
        'Bosses/Deamon_bose/02_demon_walk/demon_walk_$i.png',
      for (var i = 1; i <= 15; i++)
        'Bosses/Deamon_bose/03_demon_cleave/demon_cleave_$i.png',
      for (var i = 1; i <= 5; i++)
        'Bosses/Deamon_bose/04_demon_take_hit/demon_take_hit_$i.png',
      for (var i = 1; i <= 22; i++)
        'Bosses/Deamon_bose/05_demon_death/demon_death_$i.png',
      for (var i = 1; i <= 16; i++)
        'Bosses/mino_boss/animations/idle/idle_$i.png',
      for (var i = 1; i <= 12; i++)
        'Bosses/mino_boss/animations/walk/walk_$i.png',
      for (var i = 1; i <= 16; i++)
        'Bosses/mino_boss/animations/atk_1/atk_1_$i.png',
    ]);

    // Background in backdrop so it renders behind the world
    backgroundComponent = ParallaxBackgroundComponent();
    backgroundComponent.priority = 0;
    camera.backdrop.add(backgroundComponent);

    camera.viewfinder.zoom = aiDirector.cameraZoom;

    // Player starts at safe coordinates above the floor
    player = Player(position: Vector2(100, _playerStandingY));
    player.priority = 3;
    world.add(player);

    // Camera anchor = bottom-center so player is low on screen
    camera.viewfinder.anchor = const Anchor(0.5, 0.75);

    // Biome color overlay above everything in viewport
    _biomeOverlay = RectangleComponent(
      size: camera.viewport.virtualSize,
      paint: Paint()..color = Colors.transparent,
      priority: 100,
    );
    camera.viewport.add(_biomeOverlay);

    // Generate floor starting from x=0
    await _loadCheckpointState();
    generator.generateInitialChunks();

    challengeManager = ChallengeManager(game: this);
    challengeManager.init();

    // Start paused — MainMenu overlay is active
    paused = true;
    playMenuMusic();
  }

  Future<void> _loadCheckpointState() async {
    final prefs = await SharedPreferences.getInstance();
    unlockedActCount = prefs.getInt('unlockedActCount') ?? 1;
    lastCheckpointX = prefs.getDouble('lastCheckpointX') ?? 100;
    _savedCheckpointHealth =
        prefs.getDouble('playerHealth') ?? player.maxHealth;
    if (lastCheckpointX > 100 && player.isBodyInitialized) {
      player.body.setTransform(Vector2(lastCheckpointX, _playerStandingY), 0);
      player.health = _savedCheckpointHealth.clamp(35, player.maxHealth);
    }
  }

  Future<void> _loadSoundPools() async {
    for (final file in const [
      'after3dash.wav',
      'After3zombieskill.wav',
      'after6enemies.wav',
      'Afterdeath.wav',
      'atstart.wav',
      'beforeboss.wav',
      'Gameover.wav',
      'lowhealth.wav',
    ]) {
      _soundPools[file] = await FlameAudio.createPool(
        file,
        minPlayers: 1,
        maxPlayers: 2,
      );
    }
  }

  void playCue(String file, {double volume = 0.8}) {
    _soundPools[file]?.start(volume: volume);
  }

  Future<void> activateCheckpoint(CheckpointFlag checkpoint) async {
    lastCheckpointX = checkpoint.position.x;
    _savedCheckpointHealth = player.health.clamp(35, player.maxHealth);
    aiDirector.reasoningLog.add(
      '[CHECKPOINT] Flag secured at ${lastCheckpointX.toStringAsFixed(0)}.',
    );
    aiDirector.onCheckpointReached();
    aiDirector.triggerMajorEvent(this, 'Checkpoint Reached');
    await _saveGameState();
  }

  Future<void> _saveGameState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('lastCheckpointX', lastCheckpointX);
    await prefs.setDouble('playerHealth', _savedCheckpointHealth);
    await prefs.setString(
      'difficultyState',
      '${aiDirector.difficultyMultiplier},${aiDirector.enemyHealthMultiplier}',
    );
    final active = challengeManager.activeChallenge;
    await prefs.setString('activeChallenge', active?.id ?? '');
  }

  void respawnPlayerFromCheckpoint() {
    final respawnX =
        lastCheckpointX >= _levelStartX ? lastCheckpointX : _levelStartX;
    player.body.setTransform(Vector2(respawnX, _playerStandingY), 0);
    player.health = (_savedCheckpointHealth * 0.75).clamp(35, player.maxHealth);
    player.body.linearVelocity = Vector2.zero();
    player.resetAfterDeath();
    generator.resetAroundCheckpoint(respawnX);

    // Reset boss states and clear arena walls so player isn't trapped or blocked
    _bossSpawned = false;
    _bossSelectionRequested = false;
    _bossIntroActive = false;
    _bossDefeatStarted = false;
    _bossDefeatTimer = 0;
    _levelBoss = null;
    _clearBossArena();
    overlays.remove('BossHUD');
    overlays.remove('BossNarrative');

    aiDirector.reasoningLog.add(
      '[RESPAWN] Restored checkpoint ${respawnX.toStringAsFixed(0)}.',
    );
  }

  void playMenuMusic() {
    if (_menuMusicPlaying) return;
    _menuMusicPlaying = true;
    FlameAudio.bgm.play('industrial.ogg', volume: 0.25);
  }

  void stopMenuMusic() {
    if (!_menuMusicPlaying) return;
    _menuMusicPlaying = false;
    FlameAudio.bgm.stop();
  }

  void openLevelSelect() {
    overlays.remove('MainMenu');
    overlays.add('LevelSelect');
    playMenuMusic();
  }

  void openPauseMenu() {
    pauseEngine();
    overlays.add('PauseMenu');
  }

  void resumeFromPause() {
    overlays.remove('PauseMenu');
    resumeEngine();
  }

  void showDeathMenu() {
    pauseEngine();
    overlays.add('DeathMenu');
  }

  void resumeFromDeath() {
    overlays.remove('DeathMenu');
    respawnPlayerFromCheckpoint();
    resumeEngine();
  }

  void exitToHome() {
    overlays.remove('PauseMenu');
    overlays.remove('DeathMenu');
    overlays.remove('HUD');
    overlays.remove('DebugHUD');
    overlays.remove('LevelSelect');
    overlays.remove('StoryOverlay');
    overlays.remove('BossHUD');
    overlays.remove('BossNarrative');
    _clearBossArena();
    overlays.add('MainMenu');
    debugEnabled = false;
    pauseEngine();
    playMenuMusic();
  }

  Future<void> closeGame() async {
    await SystemNavigator.pop();
  }

  Future<void> startGame(
      {required String theme, required int levelIndex}) async {
    if (levelIndex >= unlockedActCount) return;
    overlays.remove('LevelSelect');
    overlays.remove('MainMenu');
    overlays.remove('PauseMenu');
    overlays.remove('DeathMenu');
    overlays.add('HUD');
    stopMenuMusic();
    currentLevelIndex = levelIndex.clamp(0, acts.length - 1);
    currentActIndex = currentLevelIndex;
    _levelStartX = 100;
    _runStartX = _levelStartX - acts[currentActIndex].startDistance;
    lastCheckpointX = _levelStartX;
    _savedCheckpointHealth = player.maxHealth;
    if (player.isBodyInitialized) {
      player.body.setTransform(Vector2(_levelStartX, _playerStandingY), 0);
      player.body.linearVelocity = Vector2.zero();
      player.health = player.maxHealth;
      generator.resetAroundCheckpoint(_levelStartX);
    }
    _bossSpawned = false;
    _bossSelectionRequested = false;
    _bossIntroActive = false;
    _bossDefeatStarted = false;
    _bossDefeatTimer = 0;
    _runCompleted = false;
    _levelBoss = null;
    _clearBossArena();
    _currentActElapsedSeconds = 0;
    _lastBossHoldLogSecond = -1;
    _biomeOverlay.paint.color = Colors.transparent;
    final act = acts[currentActIndex];
    aiDirector.beginRun(
      actIndex: act.index,
      actName: act.title,
      background: act.theme,
      baseDifficulty: act.baseDifficulty,
      enemyPool: act.enemyPool,
    );
    await changeBiome(act.theme);
    _resetActCounters();
    showActStory(act);
    resumeEngine();
  }

  Future<void> _enterAct(int index) async {
    if (index == currentActIndex || index < 0 || index >= acts.length) return;
    currentActIndex = index;
    currentLevelIndex = index;
    final act = acts[index];
    _levelStartX = player.body.position.x;
    lastCheckpointX = _levelStartX;
    _savedCheckpointHealth = player.maxHealth;
    _bossSpawned = false;
    _bossSelectionRequested = false;
    _bossIntroActive = false;
    _bossDefeatStarted = false;
    _levelBoss = null;
    _clearBossArena();
    _currentActElapsedSeconds = 0;
    _lastBossHoldLogSecond = -1;
    _biomeOverlay.paint.color = Colors.transparent;
    overlays.remove('DeathMenu');
    await changeBiome(act.theme);
    aiDirector.applyAct(
      actIndex: act.index,
      actName: act.title,
      background: act.theme,
      baseDifficulty: act.baseDifficulty,
      enemyPool: act.enemyPool,
      distance: runDistance,
    );
    aiDirector.triggerMajorEvent(this, 'Act Transition');
    _resetActCounters();
    showActStory(act);
    _saveGameState();
  }

  Future<void> _unlockAct(int index) async {
    if (index + 1 <= unlockedActCount) return;
    unlockedActCount = (index + 1).clamp(1, acts.length);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('unlockedActCount', unlockedActCount);
  }

  void _resetActCounters() {
    _actStartKills = player.killCount;
    _actZombieKills = 0;
    _actDashCueCount = player.dashUsage ~/ 3;
    _lowHealthCuePlayed = false;
  }

  void showActStory(GameAct act) {
    storyTitle = act.title;
    storyLine = aiDirector.narrativeLine.isNotEmpty
        ? aiDirector.narrativeLine
        : switch (act.index) {
            0 => 'You wake inside a city that keeps rewriting its streets.',
            1 => 'The factories arm the first guards. Break the control line.',
            2 => 'Chaos City marks your rhythm and sends hunters to match it.',
            3 =>
              'The blue layer fails. The simulation knows you escaped a loop.',
            _ =>
              'The old world is corrupted, but its last gate can still fall.',
          };
    overlays.add('StoryOverlay');
    playCue('atstart.wav', volume: 0.7);
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (isMounted) overlays.remove('StoryOverlay');
    });
  }

  // ── Biome coloring + background switching ─────────────────────────────────
  Future<void> changeBiome(String name) async {
    if (name == currentBiome) return;
    currentBiome = name;
    _biomeOverlay.paint.color = switch (name) {
      'The Dawn' => const Color(0x18FF6600),
      'Blue Version' => const Color(0x180055FF),
      'Old Version' => const Color(0x18AA00FF),
      'City' => const Color(0x10FFAA00),
      _ => Colors.transparent,
    };
    // Switch actual parallax background layers
    await backgroundComponent.switchTheme(name);
  }

  // ── Hit-stop (60 ms freeze on hit) ───────────────────────────────────────
  bool _hitStopActive = false;
  double _shakeTimer = 0;
  double _shakeMagnitude = 0;
  final Random _shakeRandom = Random();
  void triggerHitStop() {
    if (_hitStopActive) return;
    _hitStopActive = true;
    _shakeTimer = 0.12;
    _shakeMagnitude = 2.5;
    paused = true;
    Future.delayed(const Duration(milliseconds: 60), () {
      paused = false;
      _hitStopActive = false;
    });
  }

  void triggerNearDeathMoment() {
    if (_hitStopActive) return;
    if (!_lowHealthCuePlayed) {
      _lowHealthCuePlayed = true;
      playCue('lowhealth.wav', volume: 0.8);
    }
    _hitStopActive = true;
    _shakeTimer = 0.22;
    _shakeMagnitude = 5.0;
    final previous = _biomeOverlay.paint.color;
    _biomeOverlay.paint.color = const Color(0x22FF0000);
    paused = true;
    Future.delayed(const Duration(milliseconds: 120), () {
      if (isMounted) {
        paused = false;
        _biomeOverlay.paint.color = previous;
      }
      _hitStopActive = false;
    });
    aiDirector.reasoningLog.add('[AI] Near death - dramatic slow motion.');
  }

  // ── Game loop ─────────────────────────────────────────────────────────────
  @override
  void update(double dt) {
    super.update(dt);

    // Explicitly sync camera to player position (Locked Y to prevent jumping bob)
    if (player.isMounted && player.isBodyInitialized) {
      final boss = currentCinematicBoss;
      final bossCameraActive =
          _bossIntroActive || (boss != null && boss.isMounted && !boss.isDead);
      camera.viewfinder.zoom = bossCameraActive ? 1.18 : aiDirector.cameraZoom;
      final shake = _cameraShake(dt);
      final target = bossCameraActive && boss != null && boss.isBodyInitialized
          ? Vector2(
              (player.body.position.x + boss.body.position.x) * 0.5,
              112,
            )
          : Vector2(player.body.position.x, aiDirector.cameraFocusY);
      camera.viewfinder.position = target..add(shake);
    }

    generator.update(dt);
    challengeManager.update(dt);
    if (!_runCompleted && !_bossDefeatStarted) {
      _currentActElapsedSeconds += dt;
    }
    aiDirector.updateLiveDirector(this, dt);
    _updateMusicIntensity(dt);
    _updateLevelBoss();
    _updateBossArena();
    _updateBossDefeatSequence(dt);
    _updateBossSupport(dt);

    _directorTrackTimer -= dt;
    if (_directorTrackTimer <= 0) {
      _directorTrackTimer = 0.25;
      aiDirector.track(player, this);
    }
  }

  Vector2 _cameraShake(double dt) {
    if (_shakeTimer <= 0) return Vector2.zero();
    _shakeTimer -= dt;
    final power = _shakeMagnitude * (_shakeTimer / 0.22).clamp(0.0, 1.0);
    return Vector2(
      (_shakeRandom.nextDouble() - 0.5) * power,
      (_shakeRandom.nextDouble() - 0.5) * power,
    );
  }

  void _updateMusicIntensity(double dt) {
    if (!_menuMusicPlaying) return;
    if (overlays.isActive('HUD')) {
      stopMenuMusic();
      return;
    }
    if (paused) return;
    _musicVolumeTimer -= dt;
    if (_musicVolumeTimer > 0) return;
    _musicVolumeTimer = 0.5;
    FlameAudio.bgm.audioPlayer.setVolume(aiDirector.musicIntensity);
  }

  void _updateLevelBoss() {
    if (!player.isBodyInitialized || _runCompleted) return;
    final actReadyForBoss = _currentActElapsedSeconds >= 90;
    final actEndX = _levelStartX + aiDirector.levelLength;
    if (player.body.position.x + 1000 >= actEndX && !actReadyForBoss) {
      final elapsedSecond = _currentActElapsedSeconds.floor();
      if (elapsedSecond % 10 == 0 && elapsedSecond != _lastBossHoldLogSecond) {
        _lastBossHoldLogSecond = elapsedSecond;
        aiDirector.reasoningLog.add(
          '[ACT] Holding boss until 90s. ${_currentActElapsedSeconds.toStringAsFixed(0)}s elapsed.',
        );
      }
    }
    if (!_bossSelectionRequested &&
        actReadyForBoss &&
        player.body.position.x + 1000 >= actEndX) {
      _bossSelectionRequested = true;
      aiDirector.triggerMajorEvent(this, 'Boss Approach');
      aiDirector.requestBossSelection(this);
    }
    if (!_bossSpawned &&
        actReadyForBoss &&
        player.body.position.x + 520 >= actEndX) {
      generator.clearNormalEnemies();
      // Spawn boss dynamically in front of the player if they ran past actEndX
      final spawnX = max(actEndX, player.body.position.x + 420);
      _levelBoss = generator.spawnLevelBoss(
        spawnX,
        isFinalBoss: currentAct.isFinal,
      );
      _bossSpawned = true;
      aiDirector.finalBossUnlocked = true;
      final boss = currentCinematicBoss;
      if (boss != null) {
        _createBossArena(boss);
        startBossIntro(boss);
      }
    }
    final boss = _levelBoss;
    if (boss != null && boss.isDead && !_bossDefeatStarted) {
      aiDirector.triggerMajorEvent(this, 'Boss Defeated');
      if (boss is CinematicBoss) {
        aiDirector.evaluateBossOutcome(
          bossType: boss.bossType,
          phaseReached: boss.bossPhase,
          timeToDefeat: boss.fightTime,
          healthRemaining: player.health,
        );
      }
      _bossDefeatStarted = true;
      _bossDefeatTimer = 1.35;
      _clearBossArena();
      _biomeOverlay.paint.color = const Color(0x66000000);
      aiDirector.reasoningLog.add('[BOSS] Defeated. Fading to dark.');
    }
  }

  void _updateBossDefeatSequence(double dt) {
    if (!_bossDefeatStarted || _runCompleted) return;
    _bossDefeatTimer -= dt;
    if (_bossDefeatTimer <= 0) {
      if (currentActIndex >= acts.length - 1) {
        completeRun();
      } else {
        _biomeOverlay.paint.color = Colors.transparent;
        overlays.remove('BossHUD');
        overlays.remove('BossNarrative');
        _clearBossArena();
        final nextAct = currentActIndex + 1;
        _unlockAct(nextAct);
        _enterAct(nextAct);
      }
    }
  }

  void startBossIntro(CinematicBoss boss) {
    _bossIntroActive = true;
    bossNarrativeTitle = boss.bossName;
    bossNarrativeLine = switch (currentActIndex) {
      0 => 'The first gate locks behind you. Prove the city can bleed.',
      1 => 'The control line has a warden, and it has your name.',
      2 => 'The city stops running and turns its whole weight toward you.',
      3 => 'Simulation walls seal shut. The guardian has admin rights.',
      _ => 'The final lock wakes. Kill it, or stay inside the loop.',
    };
    overlays.add('BossHUD');
    overlays.add('BossNarrative');
    playCue('beforeboss.wav', volume: 0.85);
    aiDirector.reasoningLog.add(
      '[BOSS] ${boss.bossName} deployed by AI: ${aiDirector.bossDecision.reason}',
    );
  }

  void endBossIntro() {
    _bossIntroActive = false;
    overlays.remove('BossNarrative');
    _supportSpawnTimer = 3.5;
  }

  void onBossPhaseChanged(CinematicBoss boss) {
    _supportSpawnTimer = 2.5;
    triggerBossImpact();
    aiDirector.reasoningLog.add(
      '[BOSS] ${boss.bossName} phase ${boss.bossPhase}.',
    );
  }

  void triggerBossImpact() {
    _shakeTimer = 0.28;
    _shakeMagnitude = 7.0;
  }

  void onPlayerDashCount(int dashUsage) {
    final cueCount = dashUsage ~/ 3;
    if (cueCount > _actDashCueCount) {
      _actDashCueCount = cueCount;
      playCue('after3dash.wav', volume: 0.75);
    }
  }

  void onPlayerKilledEnemy(Enemy enemy) {
    final actKills = player.killCount - _actStartKills;
    if (enemy is ZombieEnemy) {
      _actZombieKills++;
      if (_actZombieKills == 3) {
        playCue('After3zombieskill.wav', volume: 0.78);
      }
    }
    if (actKills == 6) {
      playCue('after6enemies.wav', volume: 0.78);
    }
  }

  void onPlayerDeathCue() {
    playCue('Afterdeath.wav', volume: 0.82);
  }

  void _updateBossSupport(double dt) {
    final boss = currentCinematicBoss;
    if (boss == null || boss.introLocked || boss.phaseTransitionLocked) return;
    final decision = aiDirector.bossDecision;
    if (!decision.spawnSupportEnemies || aiDirector.pacingPhase != 'TENSION') {
      return;
    }
    if (player.health / player.maxHealth < 0.3) return;
    _supportSpawnTimer -= dt;
    if (_supportSpawnTimer > 0) return;
    _supportSpawnTimer = 7.0;
    generator.spawnBossSupport(decision.supportEnemyType, boss.body.position.x);
    aiDirector.reasoningLog.add(
      '[AI] Boss support spawned: ${decision.supportEnemyType}.',
    );
  }

  void completeRun() {
    if (_runCompleted) return;
    _runCompleted = true;
    pauseEngine();
    overlays.remove('HUD');
    overlays.remove('DebugHUD');
    overlays.remove('BossHUD');
    overlays.remove('BossNarrative');
    _clearBossArena();
    playCue('Gameover.wav', volume: 0.8);
    overlays.add('RunSummary');
    aiDirector.reasoningLog.add('[RUN] Final boss defeated. Run complete.');
  }

  double get _playerStandingY => ProceduralGenerator.floorY - 60;

  void _createBossArena(CinematicBoss boss) {
    _clearBossArena();
    if (!player.isBodyInitialized) return;
    final bossX =
        boss.isBodyInitialized ? boss.body.position.x : boss.position.x;
    final left = min(player.body.position.x, bossX) - 140;
    final right = max(player.body.position.x, bossX) + 190;
    _bossArenaLeft = left;
    _bossArenaRight = right;
    for (final wallX in [left, right]) {
      final wall = _BossArenaWall(position: Vector2(wallX, 70))..priority = 5;
      world.add(wall);
      _bossArenaWalls.add(wall);
    }
    aiDirector.reasoningLog.add(
      '[BOSS] Arena sealed ${left.toStringAsFixed(0)}-${right.toStringAsFixed(0)}.',
    );
  }

  void _clearBossArena() {
    for (final wall in _bossArenaWalls) {
      if (wall.isMounted) wall.removeFromParent();
    }
    _bossArenaWalls.clear();
    _bossArenaLeft = null;
    _bossArenaRight = null;
  }

  void _updateBossArena() {
    final left = _bossArenaLeft;
    final right = _bossArenaRight;
    if (left == null || right == null || !player.isBodyInitialized) return;
    _clampBodyToArena(player.body, left + 34, right - 34);
    final boss = currentCinematicBoss;
    if (boss != null && boss.isBodyInitialized && !boss.isDead) {
      _clampBodyToArena(boss.body, left + 42, right - 42);
    }
  }

  void _clampBodyToArena(Body body, double left, double right) {
    final x = body.position.x.clamp(left, right).toDouble();
    if (x == body.position.x) return;
    body.setTransform(Vector2(x, body.position.y), body.angle);
    body.linearVelocity = Vector2(0, body.linearVelocity.y);
  }
}

class _BossArenaWall extends BodyComponent<DarkAlleyGame> {
  _BossArenaWall({required this.position});

  @override
  final Vector2 position;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    renderBody = false;
    add(
      RectangleComponent(
        size: Vector2(24, 260),
        anchor: Anchor.center,
        paint: Paint()..color = const Color(0xAA1B1B1B),
      ),
    );
  }

  @override
  Body createBody() {
    final shape = PolygonShape()..setAsBox(12, 130, Vector2.zero(), 0);
    final fixture = FixtureDef(shape, friction: 0.8);
    final bodyDef = BodyDef(type: BodyType.static, position: position);
    return world.createBody(bodyDef)..createFixture(fixture);
  }
}
