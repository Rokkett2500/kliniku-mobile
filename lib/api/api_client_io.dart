import 'dart:convert';
import 'dart:io';

class RawResponse {
  final int statusCode;
  final String body;

  const RawResponse(this.statusCode, this.body);
}

/// Implementasi HTTP untuk platform non-web (Android, Windows, Linux, macOS, iOS).
class ApiClient {
  ApiClient() : _client = HttpClient()..connectionTimeout = const Duration(seconds: 20);

  final HttpClient _client;

  Future<RawResponse> send(
    String method,
    Uri uri, {
    Map<String, String> headers = const <String, String>{},
    String? body,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final HttpClientRequest request = await _client.openUrl(method, uri);
    headers.forEach((String key, String value) => request.headers.set(key, value));
    request.headers.set('Accept', 'application/json');
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.add(utf8.encode(body));
    }

    final HttpClientResponse response = await request.close().timeout(timeout);
    final String text = await response.transform(utf8.decoder).join().timeout(timeout);
    return RawResponse(response.statusCode, text);
  }

  void close() => _client.close(force: true);
}
