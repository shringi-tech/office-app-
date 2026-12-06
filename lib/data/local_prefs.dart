import 'package:shared_preferences/shared_preferences.dart';

import 'repositories/repositories.dart';

/// SharedPreferences-backed device preferences. Falls back to memory when
/// storage is unavailable (for example in tests).
class SharedLocalPrefs implements LocalPrefs {
  SharedPreferences? _sp;
  final Map<String, Object> _mem = {};

  Future<void> init() async {
    try {
      _sp = await SharedPreferences.getInstance();
    } catch (_) {
      _sp = null;
    }
  }

  @override
  String? getString(String key) => _sp?.getString(key) ?? _mem[key] as String?;

  @override
  Future<void> setString(String key, String value) async {
    _mem[key] = value;
    await _sp?.setString(key, value);
  }

  @override
  bool getBool(String key, {bool fallback = false}) => _sp?.getBool(key) ?? _mem[key] as bool? ?? fallback;

  @override
  Future<void> setBool(String key, bool value) async {
    _mem[key] = value;
    await _sp?.setBool(key, value);
  }
}
