import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kliniku_flutter/services/smtp_client.dart';

/// Server SMTP palsu untuk menguji protokol klien tanpa kredensial asli.
class FakeSmtpServer {
  FakeSmtpServer._(this._server) {
    _server.listen(_handle);
  }

  static Future<FakeSmtpServer> start() async {
    final ServerSocket socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    return FakeSmtpServer._(socket);
  }

  final ServerSocket _server;
  final List<String> commands = <String>[];
  final List<String> messageLines = <String>[];

  int get port => _server.port;

  void _handle(Socket socket) {
    socket.write('220 fake ESMTP\r\n');
    bool inData = false;

    socket.cast<List<int>>().transform(utf8.decoder).transform(const LineSplitter()).listen((String line) {
      if (inData) {
        if (line == '.') {
          inData = false;
          socket.write('250 2.0.0 queued\r\n');
        } else {
          messageLines.add(line);
        }
        return;
      }

      commands.add(line);
      final String upper = line.toUpperCase();

      if (upper.startsWith('EHLO')) {
        socket.write('250-fake\r\n250-AUTH LOGIN\r\n250 SIZE 1000000\r\n');
      } else if (upper.startsWith('AUTH LOGIN')) {
        socket.write('334 VXNlcm5hbWU6\r\n');
      } else if (line == base64.encode(utf8.encode('user@example.com'))) {
        socket.write('334 UGFzc3dvcmQ6\r\n');
      } else if (line == base64.encode(utf8.encode('secret'))) {
        socket.write('235 2.7.0 authenticated\r\n');
      } else if (upper.startsWith('MAIL FROM')) {
        socket.write('250 ok\r\n');
      } else if (upper.startsWith('RCPT TO')) {
        socket.write('250 ok\r\n');
      } else if (upper == 'DATA') {
        inData = true;
        socket.write('354 go ahead\r\n');
      } else if (upper == 'QUIT') {
        socket.write('221 bye\r\n');
        socket.close();
      } else {
        socket.write('250 ok\r\n');
      }
    });
  }

  Future<void> close() => _server.close();
}

void main() {
  test('SmtpClient mengirim email melalui protokol SMTP', () async {
    final FakeSmtpServer server = await FakeSmtpServer.start();

    await SmtpClient().send(
      config: SmtpConfig(
        host: '127.0.0.1',
        port: server.port,
        username: 'user@example.com',
        password: 'secret',
        fromEmail: 'user@example.com',
        fromName: 'KLINIKU',
      ),
      to: 'pasien@example.com',
      subject: 'Kode OTP KLINIKU',
      body: 'Kode OTP Anda: 123456',
    );

    await server.close();

    expect(server.commands.first.toUpperCase(), startsWith('EHLO'));
    expect(server.commands, contains('AUTH LOGIN'));
    expect(server.commands, contains('MAIL FROM:<user@example.com>'));
    expect(server.commands, contains('RCPT TO:<pasien@example.com>'));
    expect(server.commands, contains('DATA'));

    final int emptyIndex = server.messageLines.indexOf('');
    expect(emptyIndex, greaterThan(0));

    final String headers = server.messageLines.sublist(0, emptyIndex).join('\n');
    final String bodyBase64 = server.messageLines.sublist(emptyIndex + 1).join();

    expect(utf8.decode(base64.decode(bodyBase64)), 'Kode OTP Anda: 123456');

    final RegExpMatch? subject = RegExp(r'Subject: =\?UTF-8\?B\?(.+?)\?=').firstMatch(headers);
    expect(subject, isNotNull);
    expect(utf8.decode(base64.decode(subject!.group(1)!)), 'Kode OTP KLINIKU');
    expect(headers, contains('To: <pasien@example.com>'));
  });

  test('SmtpClient melaporkan penolakan autentikasi', () async {
    final FakeSmtpServer server = await FakeSmtpServer.start();

    await expectLater(
      SmtpClient().send(
        config: SmtpConfig(
          host: '127.0.0.1',
          port: server.port,
          username: 'user@example.com',
          password: 'salah',
          fromEmail: 'user@example.com',
          fromName: 'KLINIKU',
        ),
        to: 'pasien@example.com',
        subject: 'Tes',
        body: 'Tes',
      ),
      throwsA(isA<SmtpException>()),
    );

    await server.close();
  });
}
