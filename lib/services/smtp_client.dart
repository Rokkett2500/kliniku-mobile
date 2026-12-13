import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Konfigurasi koneksi SMTP.
class SmtpConfig {
  final String host;
  final int port;
  final String username;
  final String password;
  final String fromEmail;
  final String fromName;
  final bool startTls;

  const SmtpConfig({
    required this.host,
    required this.port,
    required this.username,
    required this.password,
    required this.fromEmail,
    required this.fromName,
    this.startTls = false,
  });

  /// Port 465 memakai TLS langsung (implicit TLS).
  bool get implicitTls => port == 465;
}

class SmtpException implements Exception {
  final String message;

  const SmtpException(this.message);

  @override
  String toString() => message;
}

/// Klien SMTP minimal memakai socket Dart (tanpa package eksternal).
/// Mendukung implicit TLS (port 465), STARTTLS opsional (port 587), dan AUTH LOGIN.
class SmtpClient {
  static const Duration _timeout = Duration(seconds: 25);

  Future<void> send({
    required SmtpConfig config,
    required String to,
    required String subject,
    required String body,
    bool isHtml = false,
  }) async {
    final Socket socket;
    try {
      socket = config.implicitTls
          ? await SecureSocket.connect(config.host, config.port, timeout: _timeout)
          : await Socket.connect(config.host, config.port, timeout: _timeout);
    } catch (error) {
      throw SmtpException('Tidak dapat terhubung ke server SMTP ${config.host}:${config.port} ($error)');
    }

    final _SmtpConnection connection = _SmtpConnection(socket);
    try {
      await connection.expect(<int>[220]);
      await connection.ehlo();

      if (!config.implicitTls && config.startTls) {
        if (!connection.supports('STARTTLS')) {
          throw const SmtpException('Server SMTP tidak mendukung STARTTLS. Gunakan port 465 (TLS langsung).');
        }
        await connection.command('STARTTLS', <int>[220]);
        final SecureSocket secure = await SecureSocket.secure(socket, host: config.host);
        connection.replaceSocket(secure);
        await connection.ehlo();
      }

      await connection.authLogin(config.username, config.password);
      await connection.command('MAIL FROM:<${config.fromEmail}>', <int>[250]);
      await connection.command('RCPT TO:<$to>', <int>[250, 251]);
      await connection.command('DATA', <int>[354]);
      connection.writeRaw(_buildMessage(config: config, to: to, subject: subject, body: body, isHtml: isHtml));
      await connection.expect(<int>[250]);
      await connection.command('QUIT', <int>[221], tolerateErrors: true);
    } finally {
      await connection.close();
    }
  }

  String _buildMessage({
    required SmtpConfig config,
    required String to,
    required String subject,
    required String body,
    bool isHtml = false,
  }) {
    final String fromName = config.fromName.isEmpty ? 'KLINIKU' : config.fromName;
    final String encodedName = '=?UTF-8?B?${base64.encode(utf8.encode(fromName))}?=';
    final String encodedSubject = '=?UTF-8?B?${base64.encode(utf8.encode(subject))}?=';
    final String encodedBody = _wrapBase64(base64.encode(utf8.encode(body)));

    return 'From: $encodedName <${config.fromEmail}>\r\n'
        'To: <$to>\r\n'
        'Subject: $encodedSubject\r\n'
        'Date: ${_rfc2822Date(DateTime.now())}\r\n'
        'MIME-Version: 1.0\r\n'
        'Content-Type: ${isHtml ? 'text/html' : 'text/plain'}; charset="UTF-8"\r\n'
        'Content-Transfer-Encoding: base64\r\n'
        '\r\n'
        '$encodedBody\r\n'
        '.\r\n';
  }

  static String _wrapBase64(String value) {
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < value.length; i += 76) {
      buffer.writeln(value.substring(i, i + 76 > value.length ? value.length : i + 76));
    }
    return buffer.toString().trimRight();
  }

  static String _rfc2822Date(DateTime date) {
    const List<String> days = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const List<String> months = <String>[
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final String offset = date.timeZoneOffset.isNegative
        ? '-${date.timeZoneOffset.inHours.abs().toString().padLeft(2, '0')}'
            '${(date.timeZoneOffset.inMinutes.abs() % 60).toString().padLeft(2, '0')}'
        : '+${date.timeZoneOffset.inHours.toString().padLeft(2, '0')}'
            '${(date.timeZoneOffset.inMinutes % 60).toString().padLeft(2, '0')}';
    final String day = days[date.weekday - 1];
    final String month = months[date.month - 1];
    return '$day, ${date.day} $month ${date.year} '
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}:'
        '${date.second.toString().padLeft(2, '0')} $offset';
  }
}

class _SmtpConnection {
  _SmtpConnection(Socket socket) {
    _attach(socket);
  }

  late Socket _socket;
  StreamSubscription<String>? _subscription;
  final List<String> _buffer = <String>[];
  final List<Completer<String>> _waiting = <Completer<String>>[];

  String lastResponse = '';

  void _attach(Socket socket) {
    _socket = socket;
    _subscription = socket
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
      (String line) {
        if (_waiting.isNotEmpty) {
          _waiting.removeAt(0).complete(line);
        } else {
          _buffer.add(line);
        }
      },
      onError: (Object error) {
        for (final Completer<String> completer in _waiting) {
          if (!completer.isCompleted) completer.completeError(error);
        }
        _waiting.clear();
      },
    );
  }

  Future<void> replaceSocket(Socket socket) async {
    await _subscription?.cancel();
    _subscription = null;
    _buffer.clear();
    _attach(socket);
  }

  Future<String> _nextLine() {
    if (_buffer.isNotEmpty) return Future<String>.value(_buffer.removeAt(0));
    final Completer<String> completer = Completer<String>();
    _waiting.add(completer);
    return completer.future.timeout(
      SmtpClient._timeout,
      onTimeout: () => throw const SmtpException('Server SMTP tidak merespons (timeout).'),
    );
  }

  Future<List<String>> expect(List<int> codes, {bool tolerateErrors = false}) async {
    final List<String> lines = <String>[];
    while (true) {
      final String line = await _nextLine();
      lines.add(line);
      if (line.length >= 4 && line[3] == '-') continue;
      lastResponse = lines.join('\n');
      final int? code = line.length >= 3 ? int.tryParse(line.substring(0, 3)) : null;
      if (code != null && !codes.contains(code) && !tolerateErrors) {
        throw SmtpException('SMTP menolak perintah: $lastResponse');
      }
      return lines;
    }
  }

  void writeRaw(String data) {
    _socket.write(data);
  }

  Future<void> command(String command, List<int> codes, {bool tolerateErrors = false}) async {
    writeRaw('$command\r\n');
    await expect(codes, tolerateErrors: tolerateErrors);
  }

  Future<void> ehlo() async {
    writeRaw('EHLO kliniku-app\r\n');
    await expect(<int>[250]);
  }

  bool supports(String capability) {
    return lastResponse.toUpperCase().split(RegExp(r'\r?\n')).any(
          (String line) => line.toUpperCase().contains(capability.toUpperCase()),
        );
  }

  Future<void> authLogin(String username, String password) async {
    writeRaw('AUTH LOGIN\r\n');
    await expect(<int>[334]);
    writeRaw('${base64.encode(utf8.encode(username))}\r\n');
    await expect(<int>[334]);
    writeRaw('${base64.encode(utf8.encode(password))}\r\n');
    await expect(<int>[235, 503]);
  }

  Future<void> close() async {
    await _subscription?.cancel();
    _socket.destroy();
  }
}
