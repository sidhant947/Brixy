import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static SharedPreferences? _prefs;
  static final Map<String, dynamic> _fallback = {};
  static const String keyHighLevel = 'high_level';
  static const String keyHaptic = 'haptic_enabled';
  static const String keySoundEnabled = 'sound_enabled';
  static const String keyTimerEnabled = 'timer_enabled';
  static const String keyTheme = 'theme_id';

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  static int getHighestLevel() {
    return _prefs?.getInt(keyHighLevel) ?? (_fallback[keyHighLevel] as int?) ?? 1;
  }

  static Future<void> setHighestLevel(int level) async {
    if (level > getHighestLevel()) {
      _fallback[keyHighLevel] = level;
      await _prefs?.setInt(keyHighLevel, level);
    }
  }

  static bool getHapticEnabled() {
    return _prefs?.getBool(keyHaptic) ?? (_fallback[keyHaptic] as bool?) ?? true;
  }

  static Future<void> setHapticEnabled(bool value) async {
    _fallback[keyHaptic] = value;
    await _prefs?.setBool(keyHaptic, value);
  }

  static bool getSoundEnabled() {
    return _prefs?.getBool(keySoundEnabled) ??
        (_fallback[keySoundEnabled] as bool?) ??
        true;
  }

  static Future<void> setSoundEnabled(bool value) async {
    _fallback[keySoundEnabled] = value;
    await _prefs?.setBool(keySoundEnabled, value);
  }

  static bool getTimerEnabled() {
    return _prefs?.getBool(keyTimerEnabled) ??
        (_fallback[keyTimerEnabled] as bool?) ??
        true;
  }

  static Future<void> setTimerEnabled(bool value) async {
    _fallback[keyTimerEnabled] = value;
    await _prefs?.setBool(keyTimerEnabled, value);
  }

  static String getThemeId() {
    return _prefs?.getString(keyTheme) ?? (_fallback[keyTheme] as String?) ?? 'system';
  }

  static Future<void> setThemeId(String themeId) async {
    _fallback[keyTheme] = themeId;
    await _prefs?.setString(keyTheme, themeId);
  }
}
