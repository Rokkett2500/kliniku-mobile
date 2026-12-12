import 'package:flutter/material.dart';

import 'recaptcha_box.dart';

/// Tantangan reCAPTCHA versi web (widget Google asli di halaman).
class RecaptchaChallenge extends StatelessWidget {
  final ValueChanged<String> onToken;

  const RecaptchaChallenge({super.key, required this.onToken});

  @override
  Widget build(BuildContext context) {
    return RecaptchaBox(onToken: onToken);
  }
}
