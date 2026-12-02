import 'package:flutter/material.dart';
import '../services/storage_service.dart';
import '../services/window_material.dart';

class ThemeProvider extends ChangeNotifier {
  final StorageService _storage;
  ThemeMode _themeMode = ThemeMode.system;

  WindowMaterial material = WindowMaterial.solid;
  double opacity = .82;
  bool translucent = false;
  bool materialUnavailable = false;
  final _controller = WindowMaterialController();

  ThemeProvider(this._storage);

  void applyMaterial(Brightness brightness) {
    _controller.apply(material, brightness, (enabled, fallback) {
      if (translucent == enabled && materialUnavailable == fallback) return;
      translucent = enabled;
      materialUnavailable = fallback;
      notifyListeners();
    });
  }

  Future<void> setMaterial(WindowMaterial value) async {
    material = value;
    materialUnavailable = false;
    notifyListeners();
    await _storage.prefs.setString('window_material', value.name);
  }

  void previewOpacity(double value) {
    opacity = value.clamp(.35, 1.0);
    notifyListeners();
  }

  Future<void> saveOpacity(double value) async {
    previewOpacity(value);
    await _storage.prefs.setDouble('window_opacity', opacity);
  }

  ThemeMode get themeMode => _themeMode;

  Future<void> init() async {
    material = WindowMaterial.values.firstWhere(
        (v) => v.name == _storage.prefs.getString('window_material'),
        orElse: () => WindowMaterial.solid);
    opacity =
        (_storage.prefs.getDouble('window_opacity') ?? .82).clamp(.35, 1.0);
    final saved = await _storage.getThemeMode();
    _themeMode = ThemeMode.values
        .byName(saved == 'light' || saved == 'dark' ? saved : 'system');
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await _storage.saveThemeMode(mode.name);
    notifyListeners();
  }
}
