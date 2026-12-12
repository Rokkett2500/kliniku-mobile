/// Konfigurasi aplikasi yang diisi saat build (--dart-define), bukan hardcoded.
///
/// Contoh menjalankan:
/// ```
/// flutter run -d edge ^
///   --dart-define=SMTP_HOST=smtp.gmail.com ^
///   --dart-define=SMTP_PORT=465 ^
///   --dart-define=SMTP_USERNAME=akun@gmail.com ^
///   --dart-define=SMTP_PASSWORD=app-password ^
///   --dart-define=SMTP_FROM_EMAIL=akun@gmail.com
/// ```
class AppConfig {
  AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://kliniku-lobotomy-production.up.railway.app/api',
  );

  // ---------------------------------------------------------------------------
  // SMTP (dipakai pada platform native; browser tidak bisa membuka koneksi SMTP)
  // ---------------------------------------------------------------------------
  static const String smtpHost = String.fromEnvironment('SMTP_HOST');
  static const int smtpPort = int.fromEnvironment('SMTP_PORT', defaultValue: 465);
  static const String smtpUsername = String.fromEnvironment('SMTP_USERNAME');
  static const String smtpPassword = String.fromEnvironment('SMTP_PASSWORD');
  static const String smtpFromEmail = String.fromEnvironment('SMTP_FROM_EMAIL');
  static const String smtpFromName = String.fromEnvironment('SMTP_FROM_NAME', defaultValue: 'KLINIKU');
  static const bool smtpStartTls = bool.fromEnvironment('SMTP_STARTTLS');

  /// URL relay HTTP untuk mengirim email dari web (mis. tool/mail_relay.dart).
  static const String emailRelayUrl = String.fromEnvironment('EMAIL_RELAY_URL');

  /// Origin halaman WebView reCAPTCHA. Disamakan dengan domain frontend KLINIKU
  /// yang terdaftar pada site key reCAPTCHA.
  static const String recaptchaBaseUrl = String.fromEnvironment(
    'RECAPTCHA_BASE_URL',
    defaultValue: 'https://kliniku-lobotomy.vercel.app',
  );

  static bool get hasSmtpConfig =>
      smtpHost.isNotEmpty &&
      smtpUsername.isNotEmpty &&
      smtpPassword.isNotEmpty &&
      smtpFromEmail.isNotEmpty;
}
