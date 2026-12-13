import '../config.dart';
import 'otp_mailer_base.dart';
import 'smtp_client.dart';

OtpMailer createPlatformOtpMailer() => SmtpOtpMailer();

/// Mengirim OTP lewat SMTP langsung dari aplikasi (dart:io).
/// Kredensial SMTP berasal dari konfigurasi build (--dart-define).
class SmtpOtpMailer implements OtpMailer {
  final SmtpClient _client;

  SmtpOtpMailer({SmtpClient? client}) : _client = client ?? SmtpClient();

  @override
  Future<void> sendOtp(OtpMail mail) async {
    await sendEmail(EmailMessage(
      to: mail.to,
      subject: mail.subject,
      body: mail.body,
      isHtml: false,
    ));
  }

  @override
  Future<void> sendEmail(EmailMessage message) async {
    if (!AppConfig.hasSmtpConfig) {
      throw const OtpMailException(
        'Konfigurasi SMTP belum diisi. Jalankan aplikasi dengan --dart-define SMTP_HOST, '
        'SMTP_USERNAME, SMTP_PASSWORD, dan SMTP_FROM_EMAIL.',
      );
    }

    try {
      await _client.send(
        config: SmtpConfig(
          host: AppConfig.smtpHost,
          port: AppConfig.smtpPort,
          username: AppConfig.smtpUsername,
          password: AppConfig.smtpPassword,
          fromEmail: AppConfig.smtpFromEmail,
          fromName: AppConfig.smtpFromName,
          startTls: AppConfig.smtpStartTls,
        ),
        to: message.to,
        subject: message.subject,
        body: message.body,
        isHtml: message.isHtml,
      );
    } on SmtpException catch (error) {
      throw OtpMailException('Gagal mengirim email: ${error.message}');
    }
  }
}
