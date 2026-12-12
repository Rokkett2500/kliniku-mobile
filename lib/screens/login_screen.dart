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
import 'forgot_password_screen.dart';
import 'home_shell.dart';
import 'otp_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _nikController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _showPassword = false;
  bool _submitting = false;
  String _error = '';
  String _recaptchaToken = '';
  int _recaptchaEpoch = 0;

  @override
  void dispose() {
    _nikController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String _extractToken(Map<String, dynamic> resData, Map<String, dynamic> payload) {
    final List<dynamic> candidates = <dynamic>[
      asMap(resData['authorization'])['token'],
      resData['token'],
      payload['token'],
      asMap(payload['authorization'])['token'],
    ];
    for (final dynamic candidate in candidates) {
      final String value = asString(candidate);
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  Future<void> _submit() async {
    if (_submitting) return;

    final String nik = _nikController.text.trim();
    final String password = _passwordController.text;

    if (nik.isEmpty || password.isEmpty) {
      setState(() => _error = 'NIK dan kata sandi wajib diisi!');
      return;
    }
    if (nik.length != 16) {
      setState(() => _error = 'NIK harus terdiri dari 16 digit angka.');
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
      final Map<String, dynamic> payload = await session.api.login(
        nik: nik,
        password: password,
        recaptchaToken: _recaptchaToken,
        otpCode: otpCode,
      );
      if (!mounted) return;

      final Map<String, dynamic> resData = responseData(payload);
      final String token = _extractToken(resData, payload);
      final Map<String, dynamic> user = asMap(resData['user']).isNotEmpty
          ? asMap(resData['user'])
          : asMap(payload['user']);
      final String role = asString(user['user_role'] ?? user['role'] ?? resData['role'] ?? payload['role'])
          .toLowerCase();

      if (token.isNotEmpty) {
        if (role.isNotEmpty && role != 'pasien') {
          setState(() => _error = 'Akun ini bukan akun pasien. Aplikasi mobile KLINIKU hanya untuk pasien.');
          return;
        }
        await session.saveSession(token: token, user: user);
        await session.captureAndSaveLocation();
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(builder: (_) => const HomeShell()),
          (Route<dynamic> route) => false,
        );
        return;
      }

      final String otpSessionId = asString(resData['otp_session_id'] ?? resData['request_id']);
      final bool needsOtp = payload['step'] == 'otp_verification' || otpSessionId.isNotEmpty;
      if (needsOtp) {
        final String recipient = asString(resData['email']);
        final String masked = asString(resData['masked_email']);
        final int expiresIn = asInt(resData['expires_in']) ?? 300;

        String warning = '';
        try {
          await session.mailer.sendOtp(
            OtpMail(to: recipient, code: otpCode, purpose: OtpPurpose.login),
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
              purpose: OtpPurpose.login,
              otpSessionId: otpSessionId,
              maskedEmail: masked,
              recipientEmail: recipient,
              expiresInSeconds: expiresIn,
              initialNotice: warning,
            ),
          ),
        );
        return;
      }

      setState(() => _error = asString(payload['message'], 'Respon server tidak dikenali.'));
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.statusCode == 429
            ? '${error.message} (terlalu banyak percobaan - tunggu ±1 menit lalu coba lagi)'
            : error.message;
        _recaptchaToken = '';
        _recaptchaEpoch++;
      });
    } catch (error) {
      if (!mounted) return;
      final String raw = '$error'.toLowerCase();
      final bool isTimeout = raw.contains('timeout') || raw.contains('habis waktu');
      setState(() {
        _error = isTimeout
            ? 'Koneksi ke server habis waktu. Server mungkin masih memproses login dan mengirim '
                'kode OTP ke email Anda - periksa email terlebih dahulu sebelum mencoba lagi.'
            : 'Terjadi kesalahan: $error';
        _recaptchaToken = '';
        _recaptchaEpoch++;
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _openRegister() async {
    final bool? registered = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const RegisterScreen()),
    );
    if (registered == true && mounted) {
      showAppToast(context, 'Registrasi berhasil! Silakan masuk dengan NIK dan kata sandi Anda.');
    }
  }

  void _openForgotPassword() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ForgotPasswordScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const SizedBox(height: 8),
                  const Center(child: KlinikuLogo(height: 96)),
                  const SizedBox(height: 20),
                  const Center(
                    child: PillBadge(
                      text: 'Layanan Pasien Terpadu',
                      icon: Icons.verified_user_outlined,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Selamat Datang Kembali',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: KColors.primary,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Masuk dengan NIK dan kata sandi untuk mengakses antrean & rekam medis Anda.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13.5, color: KColors.textSoft, height: 1.5),
                  ),
                  const SizedBox(height: 22),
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
                        const FieldLabel(text: 'NIK', icon: Icons.badge_outlined),
                        TextField(
                          controller: _nikController,
                          keyboardType: TextInputType.number,
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(16),
                          ],
                          decoration: const InputDecoration(hintText: 'Masukkan 16 digit NIK Anda'),
                          style: const TextStyle(fontSize: 13.5),
                        ),
                        const SizedBox(height: 18),
                        FieldLabel(
                          text: 'Kata Sandi',
                          icon: Icons.lock_outline,
                          trailing: GestureDetector(
                            onTap: _openForgotPassword,
                            child: const Text(
                              'Lupa Kata Sandi?',
                              style: TextStyle(fontSize: 12, color: KColors.muted, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                        TextField(
                          controller: _passwordController,
                          obscureText: !_showPassword,
                          decoration: InputDecoration(
                            hintText: 'Masukkan kata sandi Anda',
                            suffixIcon: IconButton(
                              onPressed: () => setState(() => _showPassword = !_showPassword),
                              icon: Icon(
                                _showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                size: 19,
                                color: const Color(0xFF8E8489),
                              ),
                            ),
                          ),
                          style: const TextStyle(fontSize: 13.5),
                        ),
                        const SizedBox(height: 16),
                        RecaptchaBox(
                          key: ValueKey<int>(_recaptchaEpoch),
                          onToken: (String token) => setState(() => _recaptchaToken = token),
                        ),
                        const SizedBox(height: 18),
                        PrimaryButton(
                          label: _submitting ? 'Memproses...' : 'Masuk',
                          loading: _submitting,
                          onPressed: _submit,
                          trailingIcon: Icons.arrow_forward,
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            const Text('Belum punya akun? ',
                                style: TextStyle(fontSize: 13, color: KColors.textSoft)),
                            GestureDetector(
                              onTap: _openRegister,
                              child: const Text(
                                'Daftar Akun',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: KColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                    decoration: BoxDecoration(
                      color: KColors.accentSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 42,
                          height: 42,
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                          child: const Icon(Icons.headset_mic_outlined, color: KColors.primary, size: 21),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Butuh Bantuan Masuk?',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                              SizedBox(height: 2),
                              Text(
                                '0800-1-KLINIK',
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w900,
                                  color: KColors.primary,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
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
