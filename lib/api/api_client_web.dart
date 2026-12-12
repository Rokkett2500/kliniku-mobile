import 'dart:async';
import 'dart:html' as html;

class RawResponse {
  final int statusCode;
  final String body;

  const RawResponse(this.statusCode, this.body);
}

/// Implementasi HTTP untuk Flutter Web memakai XMLHttpRequest bawaan browser.
class ApiClient {
  Future<RawResponse> send(
    String method,
    Uri uri, {
    Map<String, String> headers = const <String, String>{},
    String? body,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final Completer<RawResponse> completer = Completer<RawResponse>();
    final html.HttpRequest request = html.HttpRequest();

    request.open(method, uri.toString());
    headers.forEach((String key, String value) => request.setRequestHeader(key, value));
    request.setRequestHeader('Accept', 'application/json');

    request.onLoad.listen((_) {
      if (!completer.isCompleted) {
        completer.complete(RawResponse(request.status ?? 0, request.responseText ?? ''));
      }
    });
    request.onError.listen((_) {
      if (!completer.isCompleted) {
        completer.completeError(Exception('Tidak dapat terhubung ke server. Periksa koneksi internet Anda.'));
      }
    });
    request.onTimeout.listen((_) {
      if (!completer.isCompleted) {
        completer.completeError(Exception('Koneksi ke server habis waktu (timeout).'));
      }
    });

    request.timeout = timeout.inMilliseconds;
    if (body != null) {
      request.send(body);
    } else {
      request.send();
    }

    return completer.future;
  }

  void close() {}
}
