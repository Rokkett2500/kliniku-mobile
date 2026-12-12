import 'package:flutter/material.dart';

import '../../theme.dart';
import 'recaptcha_config.dart';

/// Fallback non-web: reCAPTCHA tidak dapat dirender tanpa browser,
/// sehingga pengguna dapat menempelkan token secara manual (untuk pengujian).
class RecaptchaBox extends StatelessWidget {
  final ValueChanged<String> onToken;
  final String siteKey;
  final double height;

  const RecaptchaBox({
    super.key,
    required this.onToken,
    this.siteKey = kRecaptchaSiteKey,
    this.height = 78,
  });

  @override
  Widget build(BuildContext context) {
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
            'Verifikasi reCAPTCHA hanya dapat ditampilkan pada versi web. '
            'Tempelkan token reCAPTCHA secara manual untuk pengujian di perangkat.',
            style: TextStyle(fontSize: 11.5, color: KColors.primary, height: 1.4),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          onChanged: onToken,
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
