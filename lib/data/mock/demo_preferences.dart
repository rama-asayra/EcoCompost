import 'package:shared_preferences/shared_preferences.dart';

abstract interface class DemoPreferences {
  Future<String?> read(String key);
  Future<void> write(String key, String? value);
}

class LocalDemoPreferences implements DemoPreferences {
  final _store = SharedPreferencesAsync();

  @override
  Future<String?> read(String key) => _store.getString(key);

  @override
  Future<void> write(String key, String? value) =>
      value == null ? _store.remove(key) : _store.setString(key, value);
}
