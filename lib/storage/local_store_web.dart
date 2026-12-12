import 'dart:html' as html;

/// Penyimpanan internal perangkat di Flutter Web memakai `window.localStorage`.
class LocalStore {
  Future<String?> getString(String key) async => html.window.localStorage[key];

  Future<void> setString(String key, String value) async {
    html.window.localStorage[key] = value;
  }

  Future<void> remove(String key) async {
    html.window.localStorage.remove(key);
  }

  Future<void> clear() async {
    html.window.localStorage.clear();
  }
}
