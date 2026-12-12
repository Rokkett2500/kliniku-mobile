/// Site key reCAPTCHA v2 resmi frontend KLINIKU.
/// Dapat diganti saat build dengan --dart-define=RECAPTCHA_SITE_KEY=...
const String kRecaptchaSiteKey = String.fromEnvironment(
  'RECAPTCHA_SITE_KEY',
  defaultValue: '6LfEiisuAAAAAM1dgo05Kv4IqPwYUF5NTWbDUN9V',
);
