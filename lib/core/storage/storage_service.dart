/// Lightweight abstraction for persisting career & settings JSON locally.
abstract class StorageService {
  Future<void> saveJson(String key, Map<String, dynamic> data);
  Future<Map<String, dynamic>?> loadJson(String key);
  Future<void> delete(String key);
}

/// In-memory implementation used until platform storage is wired in Stage 5/6.
class InMemoryStorageService implements StorageService {
  final Map<String, Map<String, dynamic>> _store = {};

  @override
  Future<void> saveJson(String key, Map<String, dynamic> data) async {
    _store[key] = Map<String, dynamic>.from(data);
  }

  @override
  Future<Map<String, dynamic>?> loadJson(String key) async {
    final entry = _store[key];
    return entry == null ? null : Map<String, dynamic>.from(entry);
  }

  @override
  Future<void> delete(String key) async {
    _store.remove(key);
  }
}
