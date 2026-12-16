import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppState extends ChangeNotifier {
  static const freeDailyLimit = 3;
  static const _keyDailyOps   = 'daily_ops';
  static const _keyLastReset  = 'last_reset';
  static const _keyOnboarding = 'onboarding_done';
  static const _keyTheme      = 'theme_mode';

  int _dailyOps = 0;
  bool _onboardingDone = false;
  ThemeMode _themeMode = ThemeMode.system;
  late SharedPreferences _prefs;

  int get dailyOps => _dailyOps;
  bool get onboardingDone => _onboardingDone;
  ThemeMode get themeMode => _themeMode;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _resetIfNewDay();
    _dailyOps = _prefs.getInt(_keyDailyOps) ?? 0;
    _onboardingDone = _prefs.getBool(_keyOnboarding) ?? false;
    _themeMode = ThemeMode.values[_prefs.getInt(_keyTheme) ?? 0];
    notifyListeners();
  }

  void _resetIfNewDay() {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final last  = _prefs.getString(_keyLastReset) ?? '';
    if (last != today) {
      _prefs.setString(_keyLastReset, today);
      _prefs.setInt(_keyDailyOps, 0);
      _dailyOps = 0;
    }
  }

  bool get canExport => _dailyOps < freeDailyLimit;

  Future<void> incrementOps() async {
    _dailyOps++;
    await _prefs.setInt(_keyDailyOps, _dailyOps);
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    _onboardingDone = true;
    await _prefs.setBool(_keyOnboarding, true);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await _prefs.setInt(_keyTheme, mode.index);
    notifyListeners();
  }
}
