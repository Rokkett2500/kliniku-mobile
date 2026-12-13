import 'dart:convert';

import 'package:kliniku_flutter/api/api_client.dart';
import 'package:kliniku_flutter/services/location_service.dart';
import 'package:kliniku_flutter/services/otp_mailer.dart';
import 'package:kliniku_flutter/storage/local_store.dart';

/// Klien HTTP palsu: mengembalikan respons sesuai route yang didaftarkan.
class FakeApiClient extends ApiClient {
  final List<String> calls = <String>[];
  final List<String> requestBodies = <String>[];
  final Map<String, RawResponse> routes = <String, RawResponse>{};

  void on(String method, String path, Object body, {int status = 200}) {
    routes['$method $path'] = RawResponse(status, jsonEncode(body));
  }

  @override
  Future<RawResponse> send(
    String method,
    Uri uri, {
    Map<String, String> headers = const <String, String>{},
    String? body,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final String path = uri.path.replaceFirst('/api', '');
    final String key = '$method $path';
    calls.add(key);
    if (body != null) requestBodies.add(body);
    final RawResponse? response = routes[key];
    if (response != null) return response;
    return RawResponse(404, jsonEncode(<String, dynamic>{'message': 'Route $key tidak ditemukan pada fake client'}));
  }
}

/// Penyimpanan internal palsu (in-memory).
class FakeStore extends LocalStore {
  FakeStore([Map<String, String>? initial]) : data = <String, String>{...?initial};

  final Map<String, String> data;

  @override
  Future<String?> getString(String key) async => data[key];

  @override
  Future<void> setString(String key, String value) async {
    data[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    data.remove(key);
  }

  @override
  Future<void> clear() async {
    data.clear();
  }
}

/// Layanan email OTP palsu: mencatat email yang "terkirim" tanpa jaringan.
class FakeMailer implements OtpMailer {
  final List<OtpMail> sent = <OtpMail>[];
  final List<EmailMessage> sentEmails = <EmailMessage>[];

  /// Bila diisi, sendOtp/sendEmail akan melempar error ini.
  Object? error;

  @override
  Future<void> sendOtp(OtpMail mail) async {
    final Object? failure = error;
    if (failure != null) throw failure;
    sent.add(mail);
  }

  @override
  Future<void> sendEmail(EmailMessage message) async {
    final Object? failure = error;
    if (failure != null) throw failure;
    sentEmails.add(message);
  }
}

/// Pengganti pengambilan GPS pada pengujian (tanpa platform channel).
Future<LocationResult> fakeLocationProvider() async => LocationResult(
      latitude: null,
      longitude: null,
      time: DateTime.now(),
      status: 'Fallback uji',
    );
