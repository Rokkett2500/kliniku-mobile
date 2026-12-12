import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_exception.dart';
import '../app_scope.dart';
import '../models.dart';
import '../services/otp_generator.dart';
import '../services/otp_mailer.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'home_shell.dart';
import 'reset_password_screen.dart';

/// Layar verifikasi OTP 6 digit (login maupun reset kata sandi).
class OtpScreen extends StatefulWidget {
  final OtpPurpose purpose;
  final String otpSessionId;
  final String maskedEmail;
  final String recipientEmail;
  final int expiresInSeconds;

  /// Pemberitahuan awal (mis. email OTP gagal dikirim).
  final String initialNotice;

  const OtpScreen({
    super.key,
    required this.purpose,
    required this.otpSessionId,
    this.maskedEmail = '',
    this.recipientEmail = '',
    this.expiresInSeconds = 300,
    this.initialNotice = '',
  });

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  static const int _otpLength = 6;
  static const int _resendCooldown = 45;

  final List<TextEditingController> _controllers =
      List<TextEditingController>.generate(_otpLength, (_) => TextEditingController());
  final List<FocusNode> _focusNodes = List<FocusNode>.generate(_otpLength, (_) => FocusNode());

  late String _otpSessionId = widget.otpSessionId;
  late String _maskedEmail = widget.maskedEmail;
  late int _secondsLeft = widget.expiresInSeconds > 0 ? widget.expiresInSeconds : 300;
  late int _cooldownLeft = _resendCooldown;

  Timer? _timer;
  bool _verifying = false;
  bool _resending = false;
  bool _expired = false;
  bool _locked = false;

  String _error = '';
  String _notice = '';
  int? _attemptsLeft;

  @override
  void initState() {
    super.initState();
    _notice = widget.initialNotice;
    _startTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNodes[0].requestFocus();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final TextEditingController controller in _controllers) {
      controller.dispose();
    }
    for (final FocusNode node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) return;
      setState(() {
        if (_secondsLeft > 0) _secondsLeft--;
        if (_secondsLeft == 0) _expired = true;
        if (_cooldownLeft > 0) _cooldownLeft--;
      });
    });
  }

  String get _timerLabel {
    final String minutes = (_secondsLeft ~/ 60).toString().padLeft(2, '0');
    final String seconds = (_secondsLeft % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  String get _code => _controllers.map((TextEditingController c) => c.text).join();

  void _onDigitChanged(int index, String value) {
    if (_error.isNotEmpty || _notice.isNotEmpty) {
      setState(() {
        _error = '';
        _notice = '';
      });
    }
    if (value.isNotEmpty && index < _otpLength - 1) {
      _focusNodes[index + 1].requestFocus();
    }
    if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
    setState(() {});
  }

  void _clearInputs() {
    for (final TextEditingController controller in _controllers) {
      controller.clear();
    }
    _focusNodes[0].requestFocus();
  }

  /// Kirim email berisi kode OTP. Mengembalikan pesan peringatan bila gagal.
  Future<String> _sendOtpEmail(String code) async {
    if (widget.recipientEmail.isEmpty) {
      return 'Email tujuan tidak diketahui, sehingga kode OTP tidak dapat dikirim.';
    }
    try {
      await AppScope.read(context).mailer.sendOtp(
            OtpMail(to: widget.recipientEmail, code: code, purpose: widget.purpose),
          );
      return '';
    } on OtpMailException catch (error) {
      return 'Kode OTP tersimpan, tetapi email gagal dikirim: ${error.message}';
    } catch (error) {
      return 'Kode OTP tersimpan, tetapi email gagal dikirim: $error';
    }
  }

  Future<void> _verify() async {
    if (_verifying || _locked) return;
    final String code = _code;
    if (code.length < _otpLength) {
      setState(() => _error = 'Kode OTP wajib diisi lengkap 6 digit.');
      return;
    }
    if (_expired) {
      setState(() => _error = 'Kode OTP sudah kedaluwarsa. Silakan kirim ulang kode.');
      return;
    }

    setState(() {
      _error = '';
      _notice = '';
      _verifying = true;
    });

    final session = AppScope.read(context);
    try {
      final Map<String, dynamic> payload = await session.api.verifyOtp(
        otpSessionId: _otpSessionId,
        otpCode: code,
      );
      if (!mounted) return;
      final Map<String, dynamic> data = responseData(payload);

      if (widget.purpose == OtpPurpose.login) {
        final String token = asString(asMap(data['authorization'])['token'], asString(data['token']));
        if (token.isEmpty) {
          setState(() => _error = 'Token sesi tidak diterima dari server. Silakan login ulang.');
          return;
        }
        await session.saveSession(token: token, user: asMap(data['user']));
        await session.captureAndSaveLocation();
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(builder: (_) => const HomeShell()),
          (Route<dynamic> route) => false,
        );
      } else {
        final String resetSessionId = asString(data['reset_session_id']);
        final String resetToken = asString(data['reset_token']);
        if (resetSessionId.isEmpty || resetToken.isEmpty) {
          setState(() => _error = 'Token reset tidak diterima dari server. Silakan ulangi proses.');
          return;
        }
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => ResetPasswordScreen(
              resetSessionId: resetSessionId,
              resetToken: resetToken,
              maskedEmail: _maskedEmail,
            ),
          ),
        );
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _attemptsLeft = error.attemptsLeft;
        if (error.statusCode == 410 || error.status == 'expired') {
          _expired = true;
          _error = 'Kode OTP sudah kedaluwarsa. Silakan kirim ulang kode.';
        } else if (error.status == 'locked') {
          _locked = true;
          _error = 'Terlalu banyak percobaan salah. Sesi OTP dikunci - silakan mulai dari halaman login.';
        } else if (error.status == 'invalid_code') {
          _error = 'Kode OTP salah.'
              '${_attemptsLeft != null ? ' Sisa percobaan: $_attemptsLeft.' : ''}';
        } else {
          _error = error.message;
        }
      });
    } catch (error) {
      if (mounted) setState(() => _error = 'Terjadi kesalahan: $error');
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resend() async {
    if (_cooldownLeft > 0 || _resending) return;
    setState(() {
      _resending = true;
      _error = '';
      _notice = '';
    });

    final String newCode = generateOtpCode();
    try {
      final Map<String, dynamic> payload = await AppScope.read(context).api.resendOtp(
            otpSessionId: _otpSessionId,
            otpCode: newCode,
          );
      if (!mounted) return;
      final Map<String, dynamic> data = responseData(payload);
      _otpSessionId = asString(data['otp_session_id'], _otpSessionId);
      _maskedEmail = asString(data['masked_email'], _maskedEmail);

      final String warning = await _sendOtpEmail(newCode);
      if (!mounted) return;
      setState(() {
        _secondsLeft = asInt(data['expires_in']) ?? 300;
        _cooldownLeft = _resendCooldown;
        _expired = false;
        _locked = false;
        _attemptsLeft = null;
        _notice = warning;
        _clearInputs();
      });
      if (warning.isEmpty) {
        showAppToast(context, 'Kode OTP baru telah dikirim ke email Anda.');
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        if (error.statusCode == 410 || error.statusCode == 404 || error.status == 'expired') {
          _expired = true;
          _error = 'Sesi OTP sudah kedaluwarsa. Silakan ulangi dari halaman login.';
        } else {
          _error = error.message;
        }
      });
    } catch (error) {
      if (mounted) setState(() => _error = 'Gagal mengirim ulang OTP: $error');
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isLogin = widget.purpose == OtpPurpose.login;

    return Scaffold(
      backgroundColor: KColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back, color: KColors.text),
                    ),
                  ),
                  const KlinikuLogo(height: 76),
                  const SizedBox(height: 12),
                  Text(
                    isLogin ? 'Verifikasi Kode OTP' : 'Verifikasi OTP Reset Sandi',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, height: 1.25),
                  ),
                  const SizedBox(height: 8),
                  Text.rich(
                    TextSpan(
                      text: 'Masukkan 6 digit kode yang kami kirim ke email ',
                      style: const TextStyle(fontSize: 13.5, color: KColors.textSoft, height: 1.5),
                      children: <InlineSpan>[
                        TextSpan(
                          text: _maskedEmail.isEmpty ? 'terdaftar Anda' : _maskedEmail,
                          style: const TextStyle(fontWeight: FontWeight.w800, color: KColors.text),
                        ),
                      ],
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ErrorBanner(_error),
                  if (_notice.isNotEmpty) NoticeBanner(_notice),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(color: Color(0x0F6D314F), blurRadius: 24, offset: Offset(0, 4)),
                      ],
                    ),
                    child: Column(
                      children: <Widget>[
                        Container(
                          width: 58,
                          height: 58,
                          decoration: const BoxDecoration(color: Color(0xFFFCE4EC), shape: BoxShape.circle),
                          child: const Icon(Icons.verified_user, color: KColors.primary, size: 30),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List<Widget>.generate(_otpLength, (int index) {
                            return Container(
                              width: 42,
                              height: 50,
                              margin: EdgeInsets.only(right: index == _otpLength - 1 ? 0 : 7),
                              child: TextField(
                                controller: _controllers[index],
                                focusNode: _focusNodes[index],
                                keyboardType: TextInputType.number,
                                textAlign: TextAlign.center,
                                maxLength: 1,
                                inputFormatters: <TextInputFormatter>[
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                                decoration: InputDecoration(
                                  counterText: '',
                                  filled: true,
                                  fillColor: _error.isNotEmpty ? const Color(0xFFFFEFEF) : const Color(0xFFFCEBF3),
                                  contentPadding: EdgeInsets.zero,
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide(
                                      color: _error.isNotEmpty ? KColors.danger : Colors.transparent,
                                      width: 1.6,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide(
                                      color: _error.isNotEmpty ? KColors.danger : KColors.primary,
                                      width: 1.6,
                                    ),
                                  ),
                                ),
                                onChanged: (String value) => _onDigitChanged(index, value),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(
                              Icons.schedule,
                              size: 14,
                              color: _expired ? KColors.danger : KColors.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _expired ? 'Kode OTP kedaluwarsa' : 'Kode berlaku $_timerLabel',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _expired ? KColors.danger : KColors.textSoft,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text.rich(
                          TextSpan(
                            text: 'Belum menerima kode? ',
                            style: const TextStyle(fontSize: 12.5, color: KColors.textSoft),
                            children: <InlineSpan>[
                              WidgetSpan(
                                alignment: PlaceholderAlignment.baseline,
                                baseline: TextBaseline.alphabetic,
                                child: GestureDetector(
                                  onTap: _cooldownLeft == 0 ? _resend : null,
                                  child: Text(
                                    _resending
                                        ? 'Mengirim...'
                                        : _cooldownLeft > 0
                                            ? 'Kirim Ulang ($_cooldownLeft dtk)'
                                            : 'Kirim Ulang',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: _cooldownLeft == 0 ? KColors.primary : KColors.muted,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        PrimaryButton(
                          label: _verifying ? 'Memverifikasi...' : 'Verifikasi Sekarang',
                          loading: _verifying,
                          onPressed: _locked ? null : _verify,
                          trailingIcon: Icons.arrow_forward,
                        ),
                        const SizedBox(height: 12),
                        GestureDetector(
                          onTap: () => Navigator.of(context).pop(),
                          child: const Text(
                            'Email salah? Ubah Email',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: KColors.primary),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFCE4EC),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 42,
                          height: 42,
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                          child: const Icon(Icons.headset_mic_outlined, color: KColors.primary, size: 22),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text('Butuh Bantuan Pendaftaran?',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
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
