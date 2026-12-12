import 'package:flutter/material.dart';

import '../api/api_exception.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'login_screen.dart';

/// Layar membuat kata sandi baru setelah OTP reset berhasil diverifikasi.
class ResetPasswordScreen extends StatefulWidget {
  final String resetSessionId;
  final String resetToken;
  final String maskedEmail;

  const ResetPasswordScreen({
    super.key,
    required this.resetSessionId,
    required this.resetToken,
    this.maskedEmail = '',
  });

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirm = TextEditingController();

  bool _show = false;
  bool _saving = false;
  bool _success = false;
  String _error = '';

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_password.text.length < 8) {
      setState(() => _error = 'Kata sandi baru minimal 8 karakter.');
      return;
    }
    if (_password.text != _confirm.text) {
      setState(() => _error = 'Konfirmasi kata sandi tidak cocok.');
      return;
    }

    setState(() {
      _saving = true;
      _error = '';
    });
    try {
      await AppScope.read(context).api.resetPassword(
            resetSessionId: widget.resetSessionId,
            resetToken: widget.resetToken,
            password: _password.text,
            confirmation: _confirm.text,
          );
      if (!mounted) return;
      setState(() => _success = true);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = 'Gagal menyimpan kata sandi: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _passwordField(String label, TextEditingController controller) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FieldLabel(text: label, icon: Icons.lock_outline),
        TextField(
          controller: controller,
          obscureText: !_show,
          decoration: InputDecoration(
            hintText: label,
            suffixIcon: IconButton(
              onPressed: () => setState(() => _show = !_show),
              icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 19),
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_success) {
      return Scaffold(
        backgroundColor: KColors.background,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 72,
                    height: 72,
                    decoration: const BoxDecoration(color: Color(0xFFDCFCE7), shape: BoxShape.circle),
                    child: const Icon(Icons.check, color: Color(0xFF16A34A), size: 40),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Kata Sandi Berhasil Direset!',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Silakan masuk kembali menggunakan kata sandi baru Anda.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13.5, color: KColors.textSoft, height: 1.5),
                  ),
                  const SizedBox(height: 20),
                  PrimaryButton(
                    label: 'Masuk ke Halaman Login',
                    onPressed: () {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
                        (Route<dynamic> route) => false,
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: KColors.background,
      appBar: AppBar(
        title: const Text('Buat Kata Sandi Baru', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
          children: <Widget>[
            const KlinikuLogo(height: 64),
            const SizedBox(height: 12),
            const Text(
              'OTP terverifikasi. Silakan buat kata sandi baru untuk akun Anda.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: KColors.textSoft, height: 1.5),
            ),
            if (widget.maskedEmail.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                widget.maskedEmail,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: KColors.primary),
              ),
            ],
            const SizedBox(height: 18),
            ErrorBanner(_error),
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _passwordField('Kata Sandi Baru', _password),
                  _passwordField('Konfirmasi Kata Sandi Baru', _confirm),
                ],
              ),
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: _saving ? 'Menyimpan...' : 'Simpan Kata Sandi',
              loading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
