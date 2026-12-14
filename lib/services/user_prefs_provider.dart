import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UserPrefsProvider extends ChangeNotifier {
  static const String _timezoneKey = 'user_timezone';
  static const String _geminiApiKey = 'gemini_api_key';
  static const String _dismissedBroadcastKey = 'dismissed_broadcast_msg';
  static const String _dismissedUpdateVersionKey = 'dismissed_update_version';
  static const String _textScaleKey = 'text_scale_factor';
  static const String _layoutModeKey = 'layout_mode';
  static const String _pinnedContactsKey = 'pinned_contact_ids';
  static const String _appThemeKey = 'app_theme_color';
  static const String _customThemeHexKey = 'custom_theme_hex';
  static const String _customSecondaryHexKey = 'custom_secondary_hex';
  static const String _appBarTextHexKey = 'custom_appbar_text_hex';
  static const String _cardTextHexKey = 'custom_card_text_hex';
  static const String _cardStyleKey = 'custom_card_style';
  static const String _borderRadiusKey = 'custom_border_radius';
  static const String _cachedIsPremiumKey = 'cached_is_premium';

  String _timezone = 'Asia/Kolkata';
  String _apiKey = '';
  String _dismissedBroadcast = '';
  String _dismissedUpdateVersion = '';
  double _textScaleFactor = 1.0;
  String _layoutMode = 'auto'; // 'auto', 'mobile', 'desktop'
  String _appTheme = 'teal'; // 'teal', 'blue', 'purple', 'dark_slate', 'orange', 'green'
  int? _customThemeHex;
  int? _customSecondaryHex;
  int? _customAppBarTextHex;
  int? _customCardTextHex;
  String _cardStyle = 'gradient';
  double _borderRadius = 16.0;
  bool _cachedIsPremium = false;

  List<String> _pinnedContactIds = [];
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
  String get appTheme => _appTheme;
  String get cardStyle => _cardStyle;
  double get borderRadius => _borderRadius;
  BorderRadius get cardRadius => BorderRadius.circular(_borderRadius);
  bool get cachedIsPremium => _cachedIsPremium;
  List<String> get pinnedContactIds => List.unmodifiable(_pinnedContactIds);
  bool get isLoaded => _isLoaded;

  Future<void> setCachedIsPremium(bool isPremium) async {
    if (_cachedIsPremium == isPremium) return;
    _cachedIsPremium = isPremium;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_cachedIsPremiumKey, isPremium);
  }

  Color get primaryColor {
    if (_customThemeHex != null && _appTheme.startsWith('custom_')) {
      return Color(_customThemeHex!);
    }
    switch (_appTheme) {
      case 'blue':
        return const Color(0xFF1E3A8A);
      case 'purple':
        return const Color(0xFF5B21B6);
      case 'dark_slate':
        return const Color(0xFF1F2937);
      case 'orange':
        return const Color(0xFFC2410C);
      case 'green':
        return const Color(0xFF15803D);
      case 'teal':
      default:
        return const Color(0xFF0F5257);
    }
  }

  Color get secondaryColor {
    if (_customSecondaryHex != null) {
      return Color(_customSecondaryHex!);
    }
    final primary = primaryColor;
    return HSLColor.fromColor(primary).withLightness((HSLColor.fromColor(primary).lightness - 0.15).clamp(0.0, 1.0)).toColor();
  }

  Color get appBarTextColor {
    if (_customAppBarTextHex != null && _appTheme.startsWith('custom_')) {
      return Color(_customAppBarTextHex!);
    }
    return Colors.white;
  }

  Color get cardTextColor {
    if (_customCardTextHex != null && _appTheme.startsWith('custom_')) {
      return Color(_customCardTextHex!);
    }
    return Colors.white;
  }

  LinearGradient get heroGradient {
    return LinearGradient(
      colors: [primaryColor, secondaryColor],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
  }

  bool isContactPinned(String contactId) {
    return _pinnedContactIds.contains(contactId);
  }

  Future<bool> togglePinContact(String contactId) async {
    final prefs = await SharedPreferences.getInstance();
    if (_pinnedContactIds.contains(contactId)) {
      _pinnedContactIds.remove(contactId);
      await prefs.setStringList(_pinnedContactsKey, _pinnedContactIds);
      notifyListeners();
      return true; // Successfully unpinned
    } else {
      if (_pinnedContactIds.length >= 3) {
        return false; // Limit of 3 reached!
      }
      _pinnedContactIds.add(contactId);
      await prefs.setStringList(_pinnedContactsKey, _pinnedContactIds);
      notifyListeners();
      return true; // Successfully pinned
    }
  }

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

  Future<void> setAppTheme(
    String themeName, {
    int? customHex,
    int? secondaryHex,
    int? appBarTextHex,
    int? cardTextHex,
    String? cardStyle,
    double? borderRadius,
  }) async {
    _appTheme = themeName;
    final prefs = await SharedPreferences.getInstance();

    if (customHex != null) {
      _customThemeHex = customHex;
      await prefs.setInt(_customThemeHexKey, customHex);
    }
    if (secondaryHex != null) {
      _customSecondaryHex = secondaryHex;
      await prefs.setInt(_customSecondaryHexKey, secondaryHex);
    }
    if (appBarTextHex != null) {
      _customAppBarTextHex = appBarTextHex;
      await prefs.setInt(_appBarTextHexKey, appBarTextHex);
    }
    if (cardTextHex != null) {
      _customCardTextHex = cardTextHex;
      await prefs.setInt(_cardTextHexKey, cardTextHex);
    }
    if (cardStyle != null) {
      _cardStyle = cardStyle;
      await prefs.setString(_cardStyleKey, cardStyle);
    }
    if (borderRadius != null) {
      _borderRadius = borderRadius;
      await prefs.setDouble(_borderRadiusKey, borderRadius);
    }

    notifyListeners();
    await prefs.setString(_appThemeKey, themeName);
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    _timezone = prefs.getString(_timezoneKey) ?? 'Asia/Kolkata';
    _apiKey = prefs.getString(_geminiApiKey) ?? '';
    _dismissedBroadcast = prefs.getString(_dismissedBroadcastKey) ?? '';
    _dismissedUpdateVersion = prefs.getString(_dismissedUpdateVersionKey) ?? '';
    _textScaleFactor = prefs.getDouble(_textScaleKey) ?? 1.0;
    _layoutMode = prefs.getString(_layoutModeKey) ?? 'auto';
    _appTheme = prefs.getString(_appThemeKey) ?? 'teal';
    _customThemeHex = prefs.getInt(_customThemeHexKey);
    _customSecondaryHex = prefs.getInt(_customSecondaryHexKey);
    _customAppBarTextHex = prefs.getInt(_appBarTextHexKey);
    _customCardTextHex = prefs.getInt(_cardTextHexKey);
    _cardStyle = prefs.getString(_cardStyleKey) ?? 'gradient';
    _borderRadius = prefs.getDouble(_borderRadiusKey) ?? 16.0;
    _cachedIsPremium = prefs.getBool(_cachedIsPremiumKey) ?? false;
    _pinnedContactIds = prefs.getStringList(_pinnedContactsKey) ?? [];
    _isLoaded = true;
    notifyListeners();
  }
}
