import 'dart:convert';

import 'demo_preferences.dart';

/// A versioned local record. Unknown versions are ignored without migration.
class DemoStore {
  const DemoStore(this.preferences);
  final DemoPreferences preferences;

  Future<Map<String, dynamic>?> read(String key, {int limit = 240000}) async {
    final raw = await preferences.read(key);
    if (raw == null || raw.length > limit) return null;
    try {
      final envelope = jsonDecode(raw);
      if (envelope is Map<String, dynamic> && envelope['version'] == 1) {
        return envelope['data'] as Map<String, dynamic>?;
      }
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
    return null;
  }

  Future<void> write(
    String key,
    Map<String, dynamic> data, {
    int limit = 240000,
  }) async {
    final raw = jsonEncode({'version': 1, 'data': data});
    if (raw.length > limit) {
      throw StateError('Local demo record exceeds its limit');
    }
    await preferences.write(key, raw);
  }
}
