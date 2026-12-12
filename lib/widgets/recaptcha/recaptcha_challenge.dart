/// Tantangan reCAPTCHA sesuai platform:
/// - Web: widget Google langsung di halaman (HtmlElementView).
/// - Android/iOS: halaman WebView berisi widget reCAPTCHA, token diambil via
///   JavaScript channel.
/// - Platform native lain: input token manual.
library;

export 'recaptcha_challenge_native.dart' if (dart.library.html) 'recaptcha_challenge_web.dart';
