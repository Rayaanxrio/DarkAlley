import 'package:flame/components.dart';
import 'package:flame/parallax.dart';
import 'package:flutter/material.dart';

/// Dynamic parallax background that supports multiple themes.
/// Added to camera.backdrop so it fills the screen behind the world.
class ParallaxBackgroundComponent extends ParallaxComponent {
  String _currentTheme = 'The Dawn';

  String get currentTheme => _currentTheme;

  @override
  Future<void> onLoad() async {
    await _loadTheme('The Dawn');
    size = game.camera.viewport.virtualSize;
  }

  Future<void> switchTheme(String theme) async {
    if (theme == _currentTheme) return;
    _currentTheme = theme;
    await _loadTheme(theme);
  }

  Future<void> _loadTheme(String theme) async {
    try {
      final layers = _getLayersForTheme(theme);
      parallax = await game.loadParallax(
        layers,
        baseVelocity: Vector2.zero(),
        velocityMultiplierDelta: Vector2(1.8, 1.0),
        repeat: ImageRepeat.repeatX,
        fill: LayerFill.height,
      );
      _currentTheme = theme;
    } catch (e) {
      // Fallback to industrial if theme loading fails
      if (theme != 'Industrial') {
        debugPrint('Failed to load theme $theme, falling back: $e');
        await _loadTheme('Industrial');
      }
    }
  }

  List<ParallaxImageData> _getLayersForTheme(String theme) {
    const indBase =
        'parallax-industrial-web/parallax-industrial-web/Assets/Layers/';

    switch (theme) {
      case 'Industrial':
        return [
          ParallaxImageData('${indBase}bg.png'),
          ParallaxImageData('${indBase}far-buildings.png'),
          ParallaxImageData('${indBase}buildings.png'),
          ParallaxImageData('${indBase}skill-foreground.png'),
        ];
      case 'The Dawn':
        return [
          ParallaxImageData('The Dawn/Layers/1.png'),
          ParallaxImageData('The Dawn/Layers/2.png'),
          ParallaxImageData('The Dawn/Layers/3.png'),
          ParallaxImageData('The Dawn/Layers/4.png'),
        ];
      case 'Blue Version':
        return [
          ParallaxImageData('Blue Version/layered/blue-back.png'),
          ParallaxImageData('Blue Version/layered/blue-stars.png'),
        ];
      case 'Old Version':
        return [
          ParallaxImageData('Old Version/layers/parallax-space-backgound.png'),
          ParallaxImageData('Old Version/layers/parallax-space-stars.png'),
          ParallaxImageData(
              'Old Version/layers/parallax-space-far-planets.png'),
        ];
      case 'City':
      case 'City 1':
        return [
          ParallaxImageData('free-city-backgrounds-pixel-art/city 1/1.png'),
          ParallaxImageData('free-city-backgrounds-pixel-art/city 1/2.png'),
          ParallaxImageData('free-city-backgrounds-pixel-art/city 1/3.png'),
          ParallaxImageData('free-city-backgrounds-pixel-art/city 1/4.png'),
          ParallaxImageData('free-city-backgrounds-pixel-art/city 1/5.png'),
        ];
      case 'City 2':
        return _cityLayers(2, [1, 2, 3, 4, 5, 6]);
      case 'City 3':
        return _cityLayers(3, [1, 2, 3, 4, 5]);
      case 'City 4':
        return _cityLayers(4, [1, 2, 3, 4, 5, 7]);
      case 'City 5':
        return _cityLayers(5, [1, 2, 3, 4, 5]);
      case 'City 6':
        return _cityLayers(6, [1, 2, 3, 4, 5, 6]);
      case 'City 7':
        return _cityLayers(7, [1, 2, 3, 4, 5]);
      case 'City 8':
        return _cityLayers(8, [1, 2, 3, 4, 5]);
      default:
        return [
          ParallaxImageData('${indBase}bg.png'),
          ParallaxImageData('${indBase}far-buildings.png'),
          ParallaxImageData('${indBase}buildings.png'),
          ParallaxImageData('${indBase}skill-foreground.png'),
        ];
    }
  }

  List<ParallaxImageData> _cityLayers(int cityNumber, List<int> layers) {
    return [
      for (final layer in layers)
        ParallaxImageData(
          'free-city-backgrounds-pixel-art/city $cityNumber/$layer.png',
        ),
    ];
  }
}
