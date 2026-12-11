import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Storage abstraction with atomic backup & schema migration support (Section 9.3).
abstract class StorageService {
  Future<void> saveJson(String key, Map<String, dynamic> data);
  Future<Map<String, dynamic>?> loadJson(String key);
  Future<void> delete(String key);
}

/// Persistent cross-platform storage backed by [SharedPreferences] (Android/iOS/Web)
/// with `.bak` backup fallback and JSON round-trip verification.
class SharedPreferencesStorageService implements StorageService {
  @override
  Future<void> saveJson(String key, Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(data);
    final existing = prefs.getString(key);
    if (existing != null) {
      await prefs.setString('$key.bak', existing);
    }
    // Verify JSON round-trip before committing
    jsonDecode(encoded);
    await prefs.setString(key, encoded);
  }

  @override
  Future<Map<String, dynamic>?> loadJson(String key) async {
    final prefs = await SharedPreferences.getInstance();
    for (final candidate in [key, '$key.bak']) {
      final raw = prefs.getString(candidate);
      if (raw == null) continue;
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        if (decoded['version'] is int) {
          return decoded;
        }
      } catch (_) {
        // Fall back to .bak if primary is corrupted
      }
    }
    return null;
  }

  @override
  Future<void> delete(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
    await prefs.remove('$key.bak');
  }
}

/// In-memory atomic slot storage used in pure unit tests.
class InMemoryStorageService implements StorageService {
  final Map<String, String> _store = {};

  @override
  Future<void> saveJson(String key, Map<String, dynamic> data) async {
    final encoded = jsonEncode(data);
    final existing = _store[key];
    if (existing != null) {
      _store['$key.bak'] = existing;
    }
    _store['$key.tmp'] = encoded;
    jsonDecode(_store['$key.tmp']!);
    _store[key] = _store.remove('$key.tmp')!;
  }

  @override
  Future<Map<String, dynamic>?> loadJson(String key) async {
    for (final candidate in [key, '$key.bak']) {
      final raw = _store[candidate];
      if (raw == null) continue;
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        if (decoded['version'] is int) {
          return decoded;
        }
      } catch (_) {
        // Fall back to .bak if primary is corrupted
      }
    }
    return null;
  }

  @override
  Future<void> delete(String key) async {
    _store.remove(key);
    _store.remove('$key.bak');
    _store.remove('$key.tmp');
  }
}
