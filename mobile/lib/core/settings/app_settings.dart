import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User preferences, persisted on the device.
class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final AppSettings instance = AppSettings._();

  /// Backend used until the user sets another one in Settings. Override it at
  /// build time with --dart-define=API_BASE_URL=https://your-server.
  /// 10.0.2.2 is how the Android emulator reaches the host computer.
  static const defaultServerUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  late SharedPreferences _prefs;

  Future<void> load() async => _prefs = await SharedPreferences.getInstance();

  String get userName => _prefs.getString('userName') ?? 'Patient';
  bool get isDarkMode => _prefs.getBool('darkMode') ?? false;
  bool get saveHistory => _prefs.getBool('saveHistory') ?? true;
  String get serverUrl => _prefs.getString('serverUrl') ?? normalizeUrl(defaultServerUrl);

  Future<void> setUserName(String value) => _update(_prefs.setString('userName', value));
  Future<void> setDarkMode(bool value) => _update(_prefs.setBool('darkMode', value));
  Future<void> setSaveHistory(bool value) => _update(_prefs.setBool('saveHistory', value));

  /// An empty value restores the default server.
  Future<void> setServerUrl(String value) => _update(
        value.trim().isEmpty ? _prefs.remove('serverUrl') : _prefs.setString('serverUrl', normalizeUrl(value)),
      );

  Future<void> _update(Future<bool> write) async {
    await write;
    notifyListeners();
  }

  /// Accepts "192.168.1.5:8000", "http://host/" or ".../api/v1" and returns the origin.
  static String normalizeUrl(String value) {
    var url = value.trim();
    if (!url.contains('://')) url = 'http://$url';
    return url.replaceFirst(RegExp(r'/+$'), '').replaceFirst(RegExp(r'/api/v1$'), '');
  }
}
