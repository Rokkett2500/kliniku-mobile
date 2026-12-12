/// Widget reCAPTCHA v2 tanpa package eksternal.
/// Di web memakai widget Google asli melalui HtmlElementView;
/// di platform native menampilkan input token manual (untuk pengujian).
library;

export 'recaptcha_box_io.dart' if (dart.library.html) 'recaptcha_box_web.dart';
