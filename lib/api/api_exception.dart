import '../models.dart';

/// Exception yang dilempar saat API mengembalikan status HTTP >= 400.
class ApiException implements Exception {
  final int? statusCode;
  final String message;
  final Map<String, dynamic> errors;
  final Map<String, dynamic> body;

  const ApiException(this.message, {this.statusCode, this.errors = const {}, this.body = const {}});

  factory ApiException.fromResponse(int statusCode, Map<String, dynamic> body) {
    final Map<String, dynamic> errors = asMap(body['errors']);
    String message = asString(body['message'], 'Terjadi kesalahan pada server.');

    // Prioritaskan pesan validasi pertama agar sama dengan perilaku aplikasi web.
    for (final dynamic value in errors.values) {
      final List<dynamic> list = asList(value);
      final String first = list.isNotEmpty ? asString(list.first) : asString(value);
      if (first.isNotEmpty) {
        message = first;
        break;
      }
    }

    return ApiException(message, statusCode: statusCode, errors: errors, body: body);
  }

  /// Status logika dari backend (mis. `invalid_code`, `locked`, `expired`).
  String get status => asString(body['status'] ?? asMap(body['data'])['status']);

  /// Sisa percobaan OTP (jika dikirim backend).
  int? get attemptsLeft => asInt(body['attempts_left'] ?? asMap(body['data'])['attempts_left']);

  @override
  String toString() => message;
}
