import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../config.dart';
import '../../theme.dart';
import 'recaptcha_config.dart';

/// Tantangan reCAPTCHA versi native.
/// Di Android/iOS dimuat halaman WebView berisi widget reCAPTCHA dan token
/// ditangkap lewat JavaScript channel. Platform lain memakai input manual.
class RecaptchaChallenge extends StatefulWidget {
  final ValueChanged<String> onToken;

  const RecaptchaChallenge({super.key, required this.onToken});

  @override
  State<RecaptchaChallenge> createState() => _RecaptchaChallengeState();
}

class _RecaptchaChallengeState extends State<RecaptchaChallenge> {
  WebViewController? _controller;

  static bool get _supportsWebView =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  void initState() {
    super.initState();
    if (_supportsWebView) {
      _controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(const Color(0xFFFFF7FA))
        ..addJavaScriptChannel(
          'KlinikuRecaptcha',
          onMessageReceived: (JavaScriptMessage message) {
            final String token = message.message.trim();
            if (token.isNotEmpty) widget.onToken(token);
          },
        )
        ..loadHtmlString(_htmlPage(), baseUrl: AppConfig.recaptchaBaseUrl);
    }
  }

  String _htmlPage() {
    return '''
<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Verifikasi reCAPTCHA KLINIKU</title>
  <style>
    body { margin: 0; min-height: 100vh; background: #FFF7FA; font-family: sans-serif; overflow-y: auto; }
    .box { text-align: center; padding: 24px 16px; display: flex; flex-direction: column; align-items: center; }
    .title { color: #6D314F; font-weight: 800; font-size: 16px; margin-bottom: 14px; }
    .hint { color: #7E7379; font-size: 12px; margin-top: 12px; }
  </style>
  <script src="https://www.google.com/recaptcha/api.js" async defer></script>
</head>
<body>
  <div class="box">
    <div class="title">Verifikasi Keamanan</div>
    <div class="g-recaptcha" data-sitekey="$kRecaptchaSiteKey"></div>
    <div class="hint">Centang "Saya bukan robot" untuk melanjutkan.</div>
  </div>
  <script>
    function notify(token) {
      if (window.KlinikuRecaptcha && window.KlinikuRecaptcha.postMessage) {
        window.KlinikuRecaptcha.postMessage(token);
      }
    }
    setInterval(function () {
      var el = document.querySelector('#g-recaptcha-response') ||
               document.querySelector('textarea[name="g-recaptcha-response"]');
      if (el && el.value) notify(el.value);
    }, 750);
  </script>
</body>
</html>
''';
  }

  @override
  Widget build(BuildContext context) {
    final WebViewController? controller = _controller;
    if (controller != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(height: 480, child: WebViewWidget(controller: controller)),
      );
    }

    // Fallback platform tanpa WebView: tempel token secara manual.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: KColors.inputFill,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Text(
            'WebView reCAPTCHA tersedia di Android/iOS. Tempelkan token reCAPTCHA '
            'secara manual untuk pengujian di platform ini.',
            style: TextStyle(fontSize: 11.5, color: KColors.primary, height: 1.4),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          onChanged: widget.onToken,
          decoration: const InputDecoration(
            hintText: 'Token reCAPTCHA (manual)',
            isDense: true,
          ),
          style: const TextStyle(fontSize: 12.5),
        ),
      ],
    );
  }
}
