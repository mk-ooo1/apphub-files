import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UserPrefsProvider extends ChangeNotifier {
  static const String _timezoneKey = 'user_timezone';
  static const String _geminiApiKey = 'gemini_api_key';
  static const String _dismissedBroadcastKey = 'dismissed_broadcast_msg';
  static const String _dismissedUpdateVersionKey = 'dismissed_update_version';
  static const String _textScaleKey = 'text_scale_factor';
  static const String _layoutModeKey = 'layout_mode';

  String _timezone = 'Asia/Kolkata';
  String _apiKey = '';
  String _dismissedBroadcast = '';
  String _dismissedUpdateVersion = '';
  double _textScaleFactor = 1.0;
  String _layoutMode = 'auto'; // 'auto', 'mobile', 'desktop'
  bool _isLoaded = false;

  UserPrefsProvider() {
    _loadPrefs();
  }

  String get timezone => _timezone;
  String get geminiApiKey => _apiKey;
  String get dismissedBroadcast => _dismissedBroadcast;
  String get dismissedUpdateVersion => _dismissedUpdateVersion;
  double get textScaleFactor => _textScaleFactor;
  String get layoutMode => _layoutMode;
  bool get isLoaded => _isLoaded;

  Future<void> setTimezone(String newTimezone) async {
    _timezone = newTimezone;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_timezoneKey, newTimezone);
  }

  Future<void> setGeminiApiKey(String key) async {
    _apiKey = key.trim();
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_geminiApiKey, _apiKey);
  }

  Future<void> setDismissedBroadcast(String msg) async {
    _dismissedBroadcast = msg;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_dismissedBroadcastKey, msg);
  }

  Future<void> setDismissedUpdateVersion(String version) async {
    _dismissedUpdateVersion = version;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_dismissedUpdateVersionKey, version);
  }

  Future<void> setTextScaleFactor(double scale) async {
    _textScaleFactor = scale;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_textScaleKey, scale);
  }

  Future<void> setLayoutMode(String mode) async {
    _layoutMode = mode;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_layoutModeKey, mode);
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    _timezone = prefs.getString(_timezoneKey) ?? 'Asia/Kolkata';
    _apiKey = prefs.getString(_geminiApiKey) ?? '';
    _dismissedBroadcast = prefs.getString(_dismissedBroadcastKey) ?? '';
    _dismissedUpdateVersion = prefs.getString(_dismissedUpdateVersionKey) ?? '';
    _textScaleFactor = prefs.getDouble(_textScaleKey) ?? 1.0;
    _layoutMode = prefs.getString(_layoutModeKey) ?? 'auto';
    _isLoaded = true;
    notifyListeners();
  }
}
