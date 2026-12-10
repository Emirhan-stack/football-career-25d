import 'dart:convert';

/// Storage abstraction with atomic backup & schema migration support (Section 9.3).
abstract class StorageService {
  Future<void> saveJson(String key, Map<String, dynamic> data);
  Future<Map<String, dynamic>?> loadJson(String key);
  Future<void> delete(String key);
}

/// In-memory atomic slot storage keeping primary + `.bak` backup copy and schema validation.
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
    // Verify JSON round-trip before promoting .tmp -> primary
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
