import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'audio_service.dart';

class AppState extends ChangeNotifier {
  String _lang = 'en';
  double _speed = 1.0;
  int _repeat = 1;
  ThemeMode _themeMode = ThemeMode.system;
  double _zoom = 1.0;
  bool _showEnglishTranslation = false;
  int _speakingSecondsToday = 0;
  int _speakingGoalMinutes = 10;
  String _speakingDate = '';
  String get lang => _lang;
  double get speed => _speed;
  int get repeat => _repeat;
  ThemeMode get themeMode => _themeMode;
  double get zoom => _zoom;
  int get speakingSecondsToday => _speakingSecondsToday;
  int get speakingGoalMinutes => _speakingGoalMinutes;

  /// Whether the English line is shown under every course sentence. Arabic is
  /// always shown and is not affected by this switch.
  bool get showEnglishTranslation => _showEnglishTranslation;

  AppState() {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    _lang = prefs.getString('ui_lang') ?? 'en';
    _speed = prefs.getDouble('ui_speed') ?? 1.0;
    _repeat = prefs.getInt('ui_repeat') ?? 1;
    _zoom = prefs.getDouble('ui_zoom') ?? 1.0;
    // The stored key keeps its original name so nobody's saved setting is lost
    // when the switch changed meaning from "all languages" to "English only".
    _showEnglishTranslation = prefs.getBool('ui_all_languages') ?? false;
    _speakingGoalMinutes = prefs.getInt('speaking_goal_minutes') ?? 10;
    _speakingDate = prefs.getString('speaking_date') ?? '';
    final today = _today();
    _speakingSecondsToday =
        _speakingDate == today
            ? (prefs.getInt('speaking_seconds_today') ?? 0)
            : 0;
    final theme = prefs.getString('ui_theme') ?? 'system';
    _themeMode =
        theme == 'dark'
            ? ThemeMode.dark
            : theme == 'light'
            ? ThemeMode.light
            : ThemeMode.system;
    notifyListeners();
  }

  String _today() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    final v =
        mode == ThemeMode.dark
            ? 'dark'
            : mode == ThemeMode.light
            ? 'light'
            : 'system';
    await prefs.setString('ui_theme', v);
  }

  Future<void> setLang(String lang) async {
    _lang = lang;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ui_lang', lang);
  }

  Future<void> setSpeed(double speed) async {
    _speed = speed;
    AudioService.instance.speed = speed;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('ui_speed', speed);
  }

  Future<void> setRepeat(int repeat) async {
    _repeat = repeat;
    AudioService.instance.repeat = repeat;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('ui_repeat', repeat);
  }

  Future<void> setZoom(double zoom) async {
    _zoom = zoom.clamp(0.8, 2.5);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('ui_zoom', _zoom);
  }

  Future<void> setShowEnglishTranslation(bool value) async {
    _showEnglishTranslation = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('ui_all_languages', value);
  }

  Future<void> setSpeakingGoalMinutes(int minutes) async {
    _speakingGoalMinutes = minutes.clamp(1, 60);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('speaking_goal_minutes', _speakingGoalMinutes);
  }

  Future<void> addSpeakingSeconds(int seconds) async {
    final today = _today();
    if (_speakingDate != today) {
      _speakingDate = today;
      _speakingSecondsToday = 0;
    }
    _speakingSecondsToday += seconds;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('speaking_date', _speakingDate);
    await prefs.setInt('speaking_seconds_today', _speakingSecondsToday);
  }

  bool get isRtl => _lang == 'ar';
}
