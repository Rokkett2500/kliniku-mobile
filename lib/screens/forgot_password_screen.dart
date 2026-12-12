import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_exception.dart';
import '../app_scope.dart';
import '../models.dart';
import '../services/otp_generator.dart';
import '../services/otp_mailer.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/recaptcha/recaptcha_box.dart';
import 'otp_screen.dart';

/// Langkah 1 reset kata sandi: verifikasi identitas (NIK + email + reCAPTCHA),
/// lalu OTP dibuat di aplikasi dan dikirim ke email pengguna.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final TextEditingController _nik = TextEditingController();
  final TextEditingController _email = TextEditingController();

  bool _submitting = false;
  String _error = '';
  String _recaptchaToken = '';
  int _recaptchaEpoch = 0;

  @override
  void dispose() {
    _nik.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;

    final String nik = _nik.text.trim();
    final String email = _email.text.trim();
    if (nik.length != 16) {
      setState(() => _error = 'NIK harus terdiri dari 16 digit angka.');
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Alamat email terdaftar wajib diisi dengan benar.');
      return;
    }
    if (_recaptchaToken.isEmpty) {
      setState(() => _error = 'Silakan centang verifikasi "Saya bukan robot" (reCAPTCHA) terlebih dahulu.');
      return;
    }

    setState(() {
      _error = '';
      _submitting = true;
    });

    final session = AppScope.read(context);
    final String otpCode = generateOtpCode();
    try {
      final Map<String, dynamic> payload = await session.api.forgotPassword(
        nik: nik,
        email: email,
        recaptchaToken: _recaptchaToken,
        otpCode: otpCode,
      );
      if (!mounted) return;

      final Map<String, dynamic> data = responseData(payload);
      final String otpSessionId = asString(data['otp_session_id']);
      if (otpSessionId.isEmpty) {
        setState(() => _error = asString(payload['message'], 'Sesi OTP tidak diterima dari server.'));
        return;
      }

      final String recipient = asString(data['email'], email);
      final String masked = asString(data['masked_email']);
      final int expiresIn = asInt(data['expires_in']) ?? 300;

      String warning = '';
      try {
        await session.mailer.sendOtp(
          OtpMail(to: recipient, code: otpCode, purpose: OtpPurpose.passwordReset),
        );
      } on OtpMailException catch (error) {
        warning = 'Kode OTP tersimpan, tetapi email gagal dikirim: ${error.message}';
      } catch (error) {
        warning = 'Kode OTP tersimpan, tetapi email gagal dikirim: $error';
      }

      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => OtpScreen(
            purpose: OtpPurpose.passwordReset,
            otpSessionId: otpSessionId,
            maskedEmail: masked,
            recipientEmail: recipient,
            expiresInSeconds: expiresIn,
            initialNotice: warning,
          ),
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _recaptchaToken = '';
        _recaptchaEpoch++;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Terjadi kesalahan: $error';
        _recaptchaToken = '';
        _recaptchaEpoch++;
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KColors.background,
      appBar: AppBar(
        title: const Text('Lupa Kata Sandi', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Center(child: KlinikuLogo(height: 72)),
                  const SizedBox(height: 12),
                  const Text(
                    'Pemulihan Akun',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: KColors.primary),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Masukkan NIK dan email terdaftar Anda. Kami akan mengirim kode OTP ke email tersebut.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13.5, color: KColors.textSoft, height: 1.5),
                  ),
                  const SizedBox(height: 18),
                  ErrorBanner(_error),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(color: Color(0x0D6D314F), blurRadius: 20, offset: Offset(0, 4)),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const FieldLabel(text: 'NIK', icon: Icons.badge_outlined, requiredMark: true),
                        TextField(
                          controller: _nik,
                          keyboardType: TextInputType.number,
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(16),
                          ],
                          decoration: const InputDecoration(hintText: '16 digit NIK Anda'),
                          style: const TextStyle(fontSize: 13.5),
                        ),
                        const SizedBox(height: 16),
                        const FieldLabel(text: 'Email Terdaftar', icon: Icons.mail_outline, requiredMark: true),
                        TextField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(hintText: 'Email yang terdaftar pada akun'),
                          style: const TextStyle(fontSize: 13.5),
                        ),
                        const SizedBox(height: 16),
                        RecaptchaBox(
                          key: ValueKey<int>(_recaptchaEpoch),
                          onToken: (String token) => setState(() => _recaptchaToken = token),
                        ),
                        const SizedBox(height: 18),
                        PrimaryButton(
                          label: _submitting ? 'Memproses...' : 'Kirim Kode OTP',
                          loading: _submitting,
                          onPressed: _submit,
                          trailingIcon: Icons.send_outlined,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Kembali ke halaman masuk',
                      style: TextStyle(color: KColors.primary, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
