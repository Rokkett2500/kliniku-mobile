import 'dart:async';
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

import '../../theme.dart';

const String kRecaptchaSiteKey = '6LfEiisuAAAAAM1dgo05Kv4IqPwYUF5NTWbDUN9V';

/// Menampilkan widget reCAPTCHA v2 "Saya bukan robot" bawaan Google.
/// Token dibaca dari textarea tersembunyi yang diisi widget tersebut.
class RecaptchaBox extends StatefulWidget {
  final ValueChanged<String> onToken;
  final String siteKey;

  const RecaptchaBox({super.key, required this.onToken, this.siteKey = kRecaptchaSiteKey});

  @override
  State<RecaptchaBox> createState() => _RecaptchaBoxState();
}

class _RecaptchaBoxState extends State<RecaptchaBox> {
  static int _counter = 0;

  late final String _containerId;
  late final String _viewType;
  late final html.DivElement _container;
  Timer? _pollTimer;
  String _lastToken = '';

  @override
  void initState() {
    super.initState();
    _counter++;
    _containerId = 'kliniku-recaptcha-container-$_counter';
    _viewType = 'kliniku-recaptcha-view-$_counter';

    _container = html.DivElement()
      ..id = _containerId
      ..style.width = '304px'
      ..style.height = '78px';

    try {
      ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) => _container);
    } catch (_) {
      // Sudah terdaftar (mis. setelah hot restart).
    }

    _bootstrapWidget();
    _pollTimer = Timer.periodic(const Duration(milliseconds: 500), (_) => _pollToken());
  }

  void _bootstrapWidget() {
    final String selector = 'script[src*="google.com/recaptcha/api.js"]';
    if (html.document.querySelector(selector) == null) {
      final html.ScriptElement script = html.ScriptElement()
        ..src = 'https://www.google.com/recaptcha/api.js?render=explicit'
        ..async = true
        ..defer = true;
      html.document.head?.append(script);
    }

    // Skrip inline: tunggu container & grecaptcha siap, lalu render widget.
    final html.ScriptElement bootstrap = html.ScriptElement()
      ..text = '''
(function() {
  function tryRender() {
    var container = document.getElementById('$_containerId');
    if (!container) { setTimeout(tryRender, 250); return; }
    if (!window.grecaptcha || typeof window.grecaptcha.render !== 'function') {
      setTimeout(tryRender, 250); return;
    }
    var widget = container.querySelector('.g-recaptcha');
    if (!widget) {
      widget = document.createElement('div');
      widget.className = 'g-recaptcha';
      container.appendChild(widget);
    }
    if (widget.dataset.rendered === '1') return;
    try {
      window.grecaptcha.render(widget, { sitekey: '${widget.siteKey}' });
      widget.dataset.rendered = '1';
    } catch (e) {
      setTimeout(tryRender, 500);
    }
  }
  tryRender();
})();
''';
    html.document.body?.append(bootstrap);
  }

  void _pollToken() {
    final html.TextAreaElement? element =
        html.document.querySelector('textarea#g-recaptcha-response') as html.TextAreaElement?;
    final String token = element?.value ?? '';
    if (token.isNotEmpty && token != _lastToken) {
      _lastToken = token;
      widget.onToken(token);
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _container.remove();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: 304,
        height: 78,
        child: HtmlElementView(viewType: _viewType),
      ),
    );
  }
}

/// Kotak informasi bila reCAPTCHA tidak dapat dimuat.
class RecaptchaUnavailableNotice extends StatelessWidget {
  const RecaptchaUnavailableNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: KColors.inputFill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Text(
        'Widget reCAPTCHA akan tampil di sini saat aplikasi dijalankan di browser (Edge/Chrome).',
        style: TextStyle(fontSize: 12, color: KColors.primary, height: 1.4),
      ),
    );
  }
}
