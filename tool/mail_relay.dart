// Relay email HTTP -> SMTP untuk pengujian aplikasi web di Edge.
//
// Browser tidak dapat membuka koneksi SMTP langsung, sehingga aplikasi web
// mengirim email lewat relay lokal ini bila EMAIL_RELAY_URL diatur.
//
// Menerima JSON: {"to": "...", "subject": "...", "html": "..."} atau "text".
//
// Jalankan dari root proyek (kredensial tidak disimpan di kode):
//   PowerShell:
//     $env:SMTP_USERNAME="akun@gmail.com"
//     $env:SMTP_PASSWORD="app-password"
//     $env:SMTP_FROM_EMAIL="akun@gmail.com"
//     dart run tool/mail_relay.dart
//
// Lalu jalankan aplikasi dengan:
//   flutter run -d edge --dart-define=EMAIL_RELAY_URL=http://127.0.0.1:2525/send
//
// Environment opsional: SMTP_HOST (default smtp.gmail.com), SMTP_PORT (465),
// SMTP_STARTTLS (false), SMTP_FROM_NAME, RELAY_PORT (2525).

import 'dart:convert';
import 'dart:io';

import 'package:kliniku_flutter/services/smtp_client.dart';

Future<void> main() async {
  final Map<String, String> env = Platform.environment;

  final String username = env['SMTP_USERNAME'] ?? '';
  final String password = env['SMTP_PASSWORD'] ?? '';
  final String fromEmail = env['SMTP_FROM_EMAIL'] ?? username;

  if (username.isEmpty || password.isEmpty || fromEmail.isEmpty) {
    stderr.writeln('Isi environment SMTP_USERNAME, SMTP_PASSWORD, dan SMTP_FROM_EMAIL terlebih dahulu.');
    exitCode = 2;
    return;
  }

  final SmtpConfig config = SmtpConfig(
    host: env['SMTP_HOST'] ?? 'smtp.gmail.com',
    port: int.tryParse(env['SMTP_PORT'] ?? '') ?? 465,
    username: username,
    password: password,
    fromEmail: fromEmail,
    fromName: env['SMTP_FROM_NAME'] ?? 'KLINIKU',
    startTls: (env['SMTP_STARTTLS'] ?? 'false').toLowerCase() == 'true',
  );
  final int relayPort = int.tryParse(env['RELAY_PORT'] ?? '') ?? 2525;

  final HttpServer server = await HttpServer.bind(InternetAddress.loopbackIPv4, relayPort);
  stdout.writeln('Mail relay KLINIKU aktif di http://127.0.0.1:$relayPort/send');
  stdout.writeln('Jalankan app dengan: --dart-define=EMAIL_RELAY_URL=http://127.0.0.1:$relayPort/send');

  await for (final HttpRequest request in server) {
    final HttpResponse response = request.response;
    response.headers.set('Access-Control-Allow-Origin', '*');
    response.headers.set('Access-Control-Allow-Methods', 'POST, OPTIONS');
    response.headers.set('Access-Control-Allow-Headers', 'Content-Type');

    if (request.method == 'OPTIONS') {
      response.statusCode = HttpStatus.noContent;
      await response.close();
      continue;
    }

    if (request.method != 'POST' || request.uri.path != '/send') {
      response.statusCode = HttpStatus.notFound;
      response.write('Gunakan POST /send dengan JSON {"to","subject","text"}');
      await response.close();
      continue;
    }

    try {
      final dynamic decoded = jsonDecode(await utf8.decoder.bind(request).join());
      final Map<String, dynamic> body = decoded is Map ? Map<String, dynamic>.from(decoded) : <String, dynamic>{};
      final String to = '${body['to'] ?? ''}'.trim();
      if (to.isEmpty) {
        throw const SmtpException('Field "to" wajib diisi.');
      }

      await SmtpClient().send(
        config: config,
        to: to,
        subject: '${body['subject'] ?? 'Kode OTP KLINIKU'}',
        body: '${body['html'] ?? body['text'] ?? ''}',
        isHtml: body['html'] != null,
      );

      response.headers.contentType = ContentType.json;
      response.write(jsonEncode(<String, dynamic>{'success': true, 'message': 'Email terkirim ke $to.'}));
      stdout.writeln('Email terkirim ke $to.');
    } catch (error) {
      response.statusCode = HttpStatus.internalServerError;
      response.headers.contentType = ContentType.json;
      response.write(jsonEncode(<String, dynamic>{'success': false, 'message': '$error'}));
      stderr.writeln('Gagal mengirim email: $error');
    }
    await response.close();
  }
}
