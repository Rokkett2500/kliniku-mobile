import 'dart:convert';
import 'dart:io';

/// Penyimpanan key-value persisten sederhana untuk platform non-web.
/// Data ditulis ke file JSON di direktori sementara aplikasi.
class LocalStore {
  static const String _fileName = 'kliniku_internal_storage.json';

  final Map<String, String> _memory = <String, String>{};
  File? _file;
  bool _initialized = false;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final Directory dir = Directory.systemTemp;
      final File file = File('${dir.path}${Platform.pathSeparator}$_fileName');
      _file = file;
      if (await file.exists()) {
        final dynamic decoded = jsonDecode(await file.readAsString());
        if (decoded is Map) {
          decoded.forEach((dynamic key, dynamic value) {
            _memory['$key'] = '$value';
          });
        }
      }
    } catch (_) {
      // Jika penyimpanan file tidak tersedia, gunakan memori saja agar tidak crash.
      _file = null;
    }
  }

  Future<void> _persist() async {
    final File? file = _file;
    if (file == null) return;
    try {
      await file.writeAsString(jsonEncode(_memory));
    } catch (_) {
      // Abaikan kegagalan tulis; sesi tetap berjalan di memori.
    }
  }

  Future<String?> getString(String key) async {
    await _ensureInitialized();
    return _memory[key];
  }

  Future<void> setString(String key, String value) async {
    await _ensureInitialized();
    _memory[key] = value;
    await _persist();
  }

  Future<void> remove(String key) async {
    await _ensureInitialized();
    _memory.remove(key);
    await _persist();
  }

  Future<void> clear() async {
    await _ensureInitialized();
    _memory.clear();
    await _persist();
  }
}
