import 'dart:async';
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

import 'recaptcha_config.dart';

/// Menampilkan widget reCAPTCHA v2 "Saya bukan robot" bawaan Google.
/// Token dibaca dari textarea tersembunyi yang diisi widget tersebut.
class RecaptchaBox extends StatefulWidget {
  final ValueChanged<String> onToken;
  final String siteKey;

  /// Tinggi area tampilan widget. Saat tantangan gambar reCAPTCHA terbuka,
  /// iframe membesar (±500 px) sehingga area harus cukup tinggi agar tombol
  /// verifikasi tidak terpotong.
  final double height;

  const RecaptchaBox({
    super.key,
    required this.onToken,
    this.siteKey = kRecaptchaSiteKey,
    this.height = 78,
  });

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
  bool _loadError = false;

  @override
  void initState() {
    super.initState();
    _counter++;
    _containerId = 'kliniku-recaptcha-container-$_counter';
    _viewType = 'kliniku-recaptcha-view-$_counter';

    _container = html.DivElement()
      ..id = _containerId
      ..style.width = '100%'
      ..style.height = '${widget.height}px';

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
      script.onError.listen((_) {
        if (mounted) setState(() => _loadError = true);
      });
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
      widget.style.margin = '0 auto';
      widget.style.width = '304px';
      container.appendChild(widget);
    }
    if (widget.dataset.rendered === '1') return;
    try {
      window.klinikuRecaptchaWidgetId = window.grecaptcha.render(widget, { sitekey: '${widget.siteKey}' });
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
    if (token == _lastToken) return;
    _lastToken = token;
    // Token kosong = widget kedaluwarsa / error: bersihkan token di pemanggil.
    widget.onToken(token);
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _container.remove();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Center(
          child: SizedBox(
            width: double.infinity,
            height: widget.height,
            child: HtmlElementView(viewType: _viewType),
          ),
        ),
        if (_loadError)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'Gagal memuat widget reCAPTCHA. Periksa koneksi internet Anda.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: Color(0xFFDC2626)),
            ),
          ),
      ],
    );
  }
}
