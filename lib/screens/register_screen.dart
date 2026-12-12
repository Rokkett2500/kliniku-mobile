import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_exception.dart';
import '../app_scope.dart';
import '../formatters.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nik = TextEditingController();
  final TextEditingController _nama = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _nowa = TextEditingController();
  final TextEditingController _tanggalLahir = TextEditingController();
  final TextEditingController _alamat = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _passwordConfirm = TextEditingController();

  bool _showPassword = false;
  bool _submitting = false;
  String _error = '';

  String? _nikStatus;
  bool _nikStatusOk = false;
  bool _checkingNik = false;
  String _lastCheckedNik = '';

  @override
  void dispose() {
    for (final TextEditingController controller in <TextEditingController>[
      _nik, _nama, _email, _nowa, _tanggalLahir, _alamat, _password, _passwordConfirm,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickTanggalLahir() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 20, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'Pilih tanggal lahir',
    );
    if (picked != null) {
      _tanggalLahir.text = todayDateString(picked);
    }
  }

  Future<void> _checkNik(String value) async {
    if (value.length != 16 || value == _lastCheckedNik) return;
    _lastCheckedNik = value;
    setState(() {
      _checkingNik = true;
      _nikStatus = null;
    });
    try {
      final Map<String, dynamic> payload = await AppScope.read(context).api.checkNik(value);
      final Map<String, dynamic> data = asMap(payload['data']).isNotEmpty ? asMap(payload['data']) : payload;
      final bool available = asBool(data['available']);
      if (!mounted) return;
      setState(() {
        _nikStatusOk = available;
        _nikStatus = available
            ? 'NIK tersedia untuk didaftarkan'
            : asString(data['message'], 'NIK sudah terdaftar. Silakan masuk.');
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _nikStatusOk = false;
        _nikStatus = error.message;
      });
    } finally {
      if (mounted) setState(() => _checkingNik = false);
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_password.text != _passwordConfirm.text) {
      setState(() => _error = 'Konfirmasi kata sandi tidak cocok.');
      return;
    }
    if (_tanggalLahir.text.isEmpty) {
      setState(() => _error = 'Tanggal lahir wajib diisi.');
      return;
    }

    setState(() {
      _error = '';
      _submitting = true;
    });

    try {
      await AppScope.read(context).api.register(<String, dynamic>{
        'nik': _nik.text.trim(),
        'nama': _nama.text.trim(),
        'email': _email.text.trim(),
        'nowa': _nowa.text.trim(),
        'tgllahir': _tanggalLahir.text,
        'alamat': _alamat.text.trim(),
        'password': _password.text,
        'password_confirmation': _passwordConfirm.text,
      });
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = 'Terjadi kesalahan: $error');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KColors.background,
      appBar: AppBar(
        title: const Text('Daftar Akun Pasien', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const KlinikuLogo(height: 72),
                    const SizedBox(height: 12),
                    const Text(
                      'Lengkapi data diri Anda untuk membuat akun pasien KLINIKU.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: KColors.textSoft, height: 1.5),
                    ),
                    const SizedBox(height: 18),
                    ErrorBanner(_error),
                    SectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          const FieldLabel(text: 'NIK', icon: Icons.badge_outlined, requiredMark: true),
                          TextFormField(
                            controller: _nik,
                            keyboardType: TextInputType.number,
                            inputFormatters: <TextInputFormatter>[
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(16),
                            ],
                            onChanged: _checkNik,
                            decoration: const InputDecoration(hintText: '16 digit NIK sesuai KTP'),
                            validator: (String? value) {
                              final String v = (value ?? '').trim();
                              if (v.isEmpty) return 'NIK wajib diisi';
                              if (v.length != 16) return 'NIK harus 16 digit';
                              return null;
                            },
                          ),
                          if (_checkingNik)
                            const Padding(
                              padding: EdgeInsets.only(top: 6),
                              child: Text('Memeriksa NIK...', style: TextStyle(fontSize: 11.5, color: KColors.muted)),
                            )
                          else if (_nikStatus != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Row(
                                children: <Widget>[
                                  Icon(
                                    _nikStatusOk ? Icons.check_circle : Icons.error_outline,
                                    size: 14,
                                    color: _nikStatusOk ? KColors.success : KColors.danger,
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      _nikStatus!,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: _nikStatusOk ? KColors.success : KColors.danger,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 16),
                          const FieldLabel(text: 'Nama Lengkap', icon: Icons.person_outline, requiredMark: true),
                          TextFormField(
                            controller: _nama,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(hintText: 'Nama lengkap sesuai KTP'),
                            validator: (String? value) =>
                                (value ?? '').trim().isEmpty ? 'Nama lengkap wajib diisi' : null,
                          ),
                          const SizedBox(height: 16),
                          const FieldLabel(text: 'Email', icon: Icons.mail_outline, requiredMark: true),
                          TextFormField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(hintText: 'Email aktif untuk menerima OTP'),
                            validator: (String? value) {
                              final String v = (value ?? '').trim();
                              if (v.isEmpty) return 'Email wajib diisi';
                              if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)) return 'Format email tidak valid';
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          const FieldLabel(text: 'Nomor WhatsApp', icon: Icons.chat_outlined, requiredMark: true),
                          TextFormField(
                            controller: _nowa,
                            keyboardType: TextInputType.phone,
                            inputFormatters: <TextInputFormatter>[
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(15),
                            ],
                            decoration: const InputDecoration(hintText: 'Contoh: 081234567890'),
                            validator: (String? value) =>
                                (value ?? '').trim().isEmpty ? 'Nomor WhatsApp wajib diisi' : null,
                          ),
                          const SizedBox(height: 16),
                          const FieldLabel(text: 'Tanggal Lahir', icon: Icons.cake_outlined, requiredMark: true),
                          TextFormField(
                            controller: _tanggalLahir,
                            readOnly: true,
                            onTap: _pickTanggalLahir,
                            decoration: const InputDecoration(
                              hintText: 'Pilih tanggal lahir',
                              suffixIcon: Icon(Icons.calendar_month_outlined, size: 19),
                            ),
                            validator: (String? value) =>
                                (value ?? '').isEmpty ? 'Tanggal lahir wajib diisi' : null,
                          ),
                          const SizedBox(height: 16),
                          const FieldLabel(text: 'Alamat Domisili', icon: Icons.location_on_outlined, requiredMark: true),
                          TextFormField(
                            controller: _alamat,
                            maxLines: 3,
                            decoration: const InputDecoration(hintText: 'Alamat tempat tinggal saat ini'),
                            validator: (String? value) =>
                                (value ?? '').trim().isEmpty ? 'Alamat wajib diisi' : null,
                          ),
                          const SizedBox(height: 16),
                          const FieldLabel(text: 'Kata Sandi', icon: Icons.lock_outline, requiredMark: true),
                          TextFormField(
                            controller: _password,
                            obscureText: !_showPassword,
                            decoration: InputDecoration(
                              hintText: 'Minimal 8 karakter',
                              suffixIcon: IconButton(
                                onPressed: () => setState(() => _showPassword = !_showPassword),
                                icon: Icon(
                                  _showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                  size: 19,
                                ),
                              ),
                            ),
                            validator: (String? value) {
                              final String v = value ?? '';
                              if (v.isEmpty) return 'Kata sandi wajib diisi';
                              if (v.length < 8) return 'Kata sandi minimal 8 karakter';
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          const FieldLabel(text: 'Konfirmasi Kata Sandi', icon: Icons.lock_reset, requiredMark: true),
                          TextFormField(
                            controller: _passwordConfirm,
                            obscureText: !_showPassword,
                            decoration: const InputDecoration(hintText: 'Ulangi kata sandi'),
                            validator: (String? value) =>
                                (value ?? '').isEmpty ? 'Konfirmasi kata sandi wajib diisi' : null,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Dengan mendaftar, data pribadi Anda dikelola sesuai UU PDP No. 27/2022 dan hanya '
                      'digunakan untuk layanan klinik.',
                      style: TextStyle(fontSize: 11, color: KColors.muted, height: 1.45),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),
                    PrimaryButton(
                      label: _submitting ? 'Mendaftar...' : 'Daftar Sekarang',
                      loading: _submitting,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text(
                        'Sudah punya akun? Masuk',
                        style: TextStyle(color: KColors.primary, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
