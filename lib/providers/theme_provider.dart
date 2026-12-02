import 'package:flutter/material.dart';
import '../services/storage_service.dart';

class ThemeProvider extends ChangeNotifier {
  final StorageService _storage;
  ThemeMode _themeMode = ThemeMode.system;

  ThemeProvider(this._storage);

  ThemeMode get themeMode => _themeMode;

  Future<void> init() async {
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
