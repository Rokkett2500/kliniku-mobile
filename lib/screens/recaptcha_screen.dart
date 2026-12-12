import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/recaptcha/recaptcha_challenge.dart';

/// Halaman redirect verifikasi reCAPTCHA.
/// Setelah widget reCAPTCHA diselesaikan, token dikembalikan ke pemanggil
/// melalui `Navigator.pop(context, token)`.
class RecaptchaScreen extends StatefulWidget {
  const RecaptchaScreen({super.key});

  @override
  State<RecaptchaScreen> createState() => _RecaptchaScreenState();
}

class _RecaptchaScreenState extends State<RecaptchaScreen> {
  String _token = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KColors.background,
      appBar: AppBar(
        title: const Text('Verifikasi Keamanan', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Center(
                      child: Container(
                        width: 58,
                        height: 58,
                        decoration: const BoxDecoration(color: Color(0xFFFCE4EC), shape: BoxShape.circle),
                        child: const Icon(Icons.shield_outlined, color: KColors.primary, size: 30),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Verifikasi reCAPTCHA',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Selesaikan verifikasi "Saya bukan robot" untuk melanjutkan proses masuk ke akun Anda.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: KColors.textSoft, height: 1.5),
                    ),
                    const SizedBox(height: 18),
                    RecaptchaChallenge(
                      onToken: (String token) => setState(() => _token = token),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (_token.isNotEmpty)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          const Icon(Icons.check_circle, size: 15, color: KColors.success),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Verifikasi berhasil, token diterima.',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: KColors.success),
                            ),
                          ),
                        ],
                      ),
                    ),
                  PrimaryButton(
                    label: _token.isEmpty ? 'Menunggu verifikasi...' : 'Lanjutkan',
                    onPressed: _token.isEmpty ? null : () => Navigator.of(context).pop(_token),
                    trailingIcon: Icons.arrow_forward,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
