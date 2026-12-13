/// Kontrak layanan email OTP yang dipakai bersama oleh implementasi web & native.
enum OtpPurpose { login, passwordReset }

extension OtpPurposeLabel on OtpPurpose {
  String get label => this == OtpPurpose.login ? 'masuk aplikasi' : 'reset kata sandi';
  String get storageValue => this == OtpPurpose.login ? 'login' : 'password_reset';
}

class OtpMail {
  final String to;
  final String code;
  final OtpPurpose purpose;
  final Duration validFor;

  const OtpMail({
    required this.to,
    required this.code,
    required this.purpose,
    this.validFor = const Duration(minutes: 5),
  });

  String get subject => 'Kode OTP KLINIKU (${purpose == OtpPurpose.login ? 'Login' : 'Reset Kata Sandi'})';

  String get body {
    final int minutes = validFor.inMinutes;
    return 'Halo,\n\n'
        'Kode OTP KLINIKU Anda untuk ${purpose.label} adalah:\n\n'
        '    $code\n\n'
        'Kode ini berlaku selama $minutes menit dan hanya dapat digunakan sekali.\n'
        'Jangan bagikan kode ini kepada siapa pun, termasuk petugas yang mengatasnamakan KLINIKU.\n\n'
        'Jika Anda tidak merasa melakukan permintaan ini, abaikan email ini.\n\n'
        'Salam,\n'
        'Aplikasi Mobile KLINIKU';
  }
}

class OtpMailException implements Exception {
  final String message;

  const OtpMailException(this.message);

  @override
  String toString() => message;
}

/// Email HTML/teks umum (mis. e-tiket booking yang dirender backend).
class EmailMessage {
  final String to;
  final String subject;
  final String body;
  final bool isHtml;

  const EmailMessage({
    required this.to,
    required this.subject,
    required this.body,
    this.isHtml = true,
  });
}

abstract class OtpMailer {
  /// Mengirim email berisi kode OTP ke [OtpMail.to].
  Future<void> sendOtp(OtpMail mail);

  /// Mengirim email umum (mis. e-tiket janji temu).
  Future<void> sendEmail(EmailMessage message);
}
