import 'dart:convert';

import '../config.dart';
import 'api_client.dart';
import 'api_exception.dart';

/// Pembungkus seluruh endpoint REST API BackEnd KLINIKU.
class KlinikuApi {
  static const String baseUrl = AppConfig.apiBaseUrl;

  /// Endpoint yang memicu pengiriman email OTP (SMTP) bisa lebih lambat.
  static const Duration _slowTimeout = Duration(seconds: 120);

  KlinikuApi({ApiClient? client}) : _client = client ?? ApiClient();

  final ApiClient _client;
  String? token;

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final Uri base = Uri.parse('$baseUrl$path');
    if (query == null || query.isEmpty) return base;
    final Map<String, String> params = <String, String>{};
    query.forEach((String key, dynamic value) {
      if (value != null && '$value'.isNotEmpty) params[key] = '$value';
    });
    if (params.isEmpty) return base;
    return base.replace(queryParameters: params);
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final Map<String, String> headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (token != null && token!.isNotEmpty) 'Authorization': 'Bearer $token',
    };

    final RawResponse response = await _client.send(
      method,
      _uri(path, query),
      headers: headers,
      body: body == null ? null : jsonEncode(body),
      timeout: timeout,
    );

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      decoded = <String, dynamic>{'message': response.body};
    }
    final Map<String, dynamic> payload = decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{'data': decoded};

    if (response.statusCode >= 400) {
      throw ApiException.fromResponse(response.statusCode, payload);
    }
    return payload;
  }

  // ---------------------------------------------------------------------------
  // Autentikasi publik
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>> checkNik(String nik) =>
      _request('POST', '/check-nik', body: <String, dynamic>{'nik': nik});

  Future<Map<String, dynamic>> register(Map<String, dynamic> payload) =>
      _request('POST', '/register', body: payload, timeout: _slowTimeout);

  Future<Map<String, dynamic>> login({
    required String nik,
    required String password,
    required String recaptchaToken,
    String? otpCode,
  }) =>
      _request('POST', '/login', body: <String, dynamic>{
        'nik': nik,
        'password': password,
        'recaptcha_token': recaptchaToken,
        if (otpCode != null && otpCode.isNotEmpty) 'otp_code': otpCode,
      }, timeout: _slowTimeout);

  Future<Map<String, dynamic>> forgotPassword({
    required String nik,
    required String email,
    required String recaptchaToken,
    String? otpCode,
  }) =>
      _request('POST', '/forgot-password', body: <String, dynamic>{
        'nik': nik,
        'email': email,
        'recaptcha_token': recaptchaToken,
        if (otpCode != null && otpCode.isNotEmpty) 'otp_code': otpCode,
      }, timeout: _slowTimeout);

  Future<Map<String, dynamic>> verifyOtp({
    required String otpSessionId,
    required String otpCode,
  }) =>
      _request('POST', '/verify-otp', body: <String, dynamic>{
        'otp_session_id': otpSessionId,
        'otp_code': otpCode,
      }, timeout: _slowTimeout);

  Future<Map<String, dynamic>> resendOtp({
    required String otpSessionId,
    required String otpCode,
  }) =>
      _request('POST', '/resend-otp', body: <String, dynamic>{
        'otp_session_id': otpSessionId,
        'otp_code': otpCode,
      }, timeout: _slowTimeout);

  Future<Map<String, dynamic>> resetPassword({
    required String resetSessionId,
    required String resetToken,
    required String password,
    required String confirmation,
  }) =>
      _request('POST', '/reset-password', body: <String, dynamic>{
        'reset_session_id': resetSessionId,
        'reset_token': resetToken,
        'password': password,
        'password_confirmation': confirmation,
      }, timeout: _slowTimeout);

  // ---------------------------------------------------------------------------
  // Data publik
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>> getPolis() => _request('GET', '/polis');

  // ---------------------------------------------------------------------------
  // Profil pasien
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>> getMe() => _request('GET', '/me');

  Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> payload) =>
      _request('PUT', '/me', body: payload);

  Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmation,
  }) =>
      _request('PUT', '/me/password', body: <String, dynamic>{
        'current_password': currentPassword,
        'password': newPassword,
        'password_confirmation': confirmation,
      });

  Future<Map<String, dynamic>> logout() => _request('POST', '/logout');

  // ---------------------------------------------------------------------------
  // Booking
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>> getBookingDoctors({int? poliId}) =>
      _request('GET', '/booking/dokter', query: <String, dynamic>{'poli_id': poliId});

  Future<Map<String, dynamic>> checkQuota({
    required String dokterUserId,
    required String tanggal,
  }) =>
      _request('POST', '/booking/cek-kuota', body: <String, dynamic>{
        'dokter_user_id': dokterUserId,
        'tanggal': tanggal,
      });

  Future<Map<String, dynamic>> createBooking({
    required String dokterUserId,
    required String tanggal,
    required String keluhan,
  }) =>
      _request('POST', '/booking', body: <String, dynamic>{
        'dokter_user_id': dokterUserId,
        'tanggal': tanggal,
        'keluhan': keluhan,
      });

  Future<Map<String, dynamic>> rescheduleBooking(
    int antreanId, {
    required String dokterUserId,
    required String tanggal,
    String? keluhan,
  }) =>
      _request('PUT', '/booking/$antreanId/ubah-jadwal', body: <String, dynamic>{
        'dokter_user_id': dokterUserId,
        'tanggal': tanggal,
        if (keluhan != null && keluhan.isNotEmpty) 'keluhan': keluhan,
      });

  Future<Map<String, dynamic>> cancelBooking(int antreanId, {String? alasan}) =>
      _request('POST', '/booking/$antreanId/batal', body: <String, dynamic>{
        if (alasan != null && alasan.isNotEmpty) 'alasan': alasan,
      });

  Future<Map<String, dynamic>> getTicket(int antreanId) =>
      _request('GET', '/booking/$antreanId/tiket');

  // ---------------------------------------------------------------------------
  // Antrean
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>> getMyQueue() => _request('GET', '/antrean/saya');

  Future<Map<String, dynamic>> getLiveQueue(int antreanId) =>
      _request('GET', '/antrean/live/$antreanId');

  // ---------------------------------------------------------------------------
  // Riwayat medis
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>> getMedicalHistory() => _request('GET', '/pasien/riwayat-medis');

  Future<Map<String, dynamic>> getMedicalHistoryDetail(int recordId) =>
      _request('GET', '/pasien/riwayat-medis/$recordId');

  void close() => _client.close();
}
