import 'package:flutter/material.dart';

import '../api/api_exception.dart';
import '../app_scope.dart';
import '../formatters.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/login_location_card.dart';
import 'login_screen.dart';

class ProfilScreen extends StatefulWidget {
  const ProfilScreen({super.key});

  @override
  State<ProfilScreen> createState() => _ProfilScreenState();
}

class _ProfilScreenState extends State<ProfilScreen> {
  bool _loading = true;
  String _error = '';
  Map<String, dynamic> _me = <String, dynamic>{};
  Map<String, dynamic> _profile = <String, dynamic>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = '';
    });
    final session = AppScope.read(context);
    try {
      final Map<String, dynamic> payload = await session.api.getMe();
      final Map<String, dynamic> data = responseData(payload);
      if (!mounted) return;
      setState(() {
        _me = data;
        _profile = asMap(data['profile']);
      });
      if (data.isNotEmpty) await session.updateUser(data);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = 'Gagal memuat profil: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String get _nama => asString(_me['user_nama'], AppScope.of(context).userName);

  String _inisial(String nama) {
    final List<String> parts = nama.trim().split(RegExp(r'\s+')).where((String e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'P';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
  }

  String _usia() {
    final String raw = asString(_profile['tgllahir'] ?? _profile['tanggal_lahir']);
    final DateTime? birth = DateTime.tryParse(raw.length >= 10 ? raw.substring(0, 10) : raw);
    if (birth == null) return '';
    final DateTime now = DateTime.now();
    int age = now.year - birth.year;
    if (now.month < birth.month || (now.month == birth.month && now.day < birth.day)) age--;
    return age < 0 ? '' : '$age Tahun';
  }

  Future<void> _openEdit() async {
    final Map<String, dynamic>? updated = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute<Map<String, dynamic>>(
        builder: (_) => EditProfileScreen(me: _me, profile: _profile),
      ),
    );
    if (updated != null && mounted) {
      setState(() {
        _me = updated;
        _profile = asMap(updated['profile']);
      });
      await AppScope.read(context).updateUser(updated);
      if (mounted) showAppToast(context, 'Data profil berhasil diperbarui.');
    }
  }

  Future<void> _openChangePassword() async {
    final bool? changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const ChangePasswordScreen()),
    );
    if (changed == true && mounted) {
      showAppToast(context, 'Kata sandi berhasil diperbarui.');
    }
  }

  Future<void> _logout() async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Keluar dari Akun?',
      message: 'Apakah Anda yakin ingin keluar dari akun KLINIKU? Anda perlu masuk kembali untuk '
          'mengakses tiket antrean dan rekam medis.',
      confirmLabel: 'Ya',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await AppScope.read(context).logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (Route<dynamic> route) => false,
    );
  }

  void _showHelp() {
    showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Bantuan & Hubungi Klinik', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        content: const Text(
          'Layanan bantuan KLINIKU tersedia 24 jam di 0800-1-KLINIK.\n\n'
          'Anda juga dapat mendatangi loket pendaftaran klinik untuk bantuan akun, '
          'janji temu, maupun rekam medis.',
          style: TextStyle(fontSize: 13, height: 1.5),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Tutup', style: TextStyle(color: KColors.primary, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String nik = asString(_me['user_nik'], '-');
    final String nowa = asString(_me['user_nowa'], '-');
    final String email = asString(_me['user_email'], '-');
    final String tgllahirRaw = asString(_profile['tgllahir'] ?? _profile['tanggal_lahir']);
    final String tgllahir = tgllahirRaw.isEmpty ? '-' : formatDateLong(tgllahirRaw);
    final String usia = _usia();
    final String alamat = asString(_profile['alamat'], '-');
    final String norm = asString(_profile['norm'], '-');
    final String goldarah = asString(_profile['goldarah'] ?? _profile['gol_darah'], '-');
    final String alergi = asString(_profile['alergiobat'] ?? _profile['alergi_obat'], '-');
    final String bpjs = asString(_profile['nobpjs'] ?? _profile['no_bpjs'], '-');

    return RefreshIndicator(
      color: KColors.primary,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 28),
        children: <Widget>[
          Center(
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: KColors.accent,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: const <BoxShadow>[
                  BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 3)),
                ],
              ),
              alignment: Alignment.center,
              child: Text(
                _inisial(_nama),
                style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: KColors.primary),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _nama,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -0.2),
          ),
          if (norm != '-')
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                decoration: BoxDecoration(
                  color: KColors.accentSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'No. RM: $norm',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: KColors.primary),
                ),
              ),
            ),
          const SizedBox(height: 18),
          if (_error.isNotEmpty) ErrorBanner(_error),
          if (_loading)
            const LoadingBlock(message: 'Memuat profil pasien...')
          else
            SectionCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(Icons.person_outline, size: 18),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text('Data Pribadi',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                      ),
                      TextButton.icon(
                        onPressed: _openEdit,
                        icon: const Icon(Icons.edit_outlined, size: 14),
                        label: const Text('Ubah Data', style: TextStyle(fontSize: 11.5)),
                        style: TextButton.styleFrom(
                          foregroundColor: KColors.primary,
                          backgroundColor: const Color(0xFFFDEBF3),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  InfoRowTile(icon: Icons.badge_outlined, label: 'Nomor Induk Kependudukan (NIK)', value: nik),
                  InfoRowTile(icon: Icons.chat_outlined, label: 'Nomor WhatsApp Aktif', value: nowa),
                  InfoRowTile(icon: Icons.mail_outline, label: 'Email Aktif', value: email),
                  InfoRowTile(
                    icon: Icons.cake_outlined,
                    label: 'Tanggal Lahir & Usia',
                    value: usia.isEmpty ? tgllahir : '$tgllahir ($usia)',
                  ),
                  InfoRowTile(icon: Icons.location_on_outlined, label: 'Alamat Domisili', value: alamat),
                  InfoRowTile(icon: Icons.bloodtype_outlined, label: 'Golongan Darah', value: goldarah),
                  InfoRowTile(icon: Icons.warning_amber_outlined, label: 'Riwayat Alergi Obat', value: alergi),
                  InfoRowTile(icon: Icons.health_and_safety_outlined, label: 'Nomor BPJS', value: bpjs),
                ],
              ),
            ),
          const SizedBox(height: 16),
          SectionCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Row(
                  children: <Widget>[
                    Icon(Icons.tune, size: 18),
                    SizedBox(width: 8),
                    Text('Pengaturan & Bantuan',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  ],
                ),
                const SizedBox(height: 12),
                _MenuItemTile(
                  icon: Icons.lock_outline,
                  title: 'Keamanan Akun & Sandi',
                  subtitle: 'Ubah kata sandi akun Anda',
                  onTap: _openChangePassword,
                ),
                const SizedBox(height: 10),
                _MenuItemTile(
                  icon: Icons.headset_mic_outlined,
                  title: 'Bantuan & Hubungi Klinik',
                  subtitle: '0800-1-KLINIK (24 Jam)',
                  onTap: _showHelp,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const LoginLocationCard(),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('Keluar dari Akun'),
              style: ElevatedButton.styleFrom(
                backgroundColor: KColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuItemTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MenuItemTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFDEEF4),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFE59ABF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF55464D))),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, size: 18, color: KColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class EditProfileScreen extends StatefulWidget {
  final Map<String, dynamic> me;
  final Map<String, dynamic> profile;

  const EditProfileScreen({super.key, required this.me, required this.profile});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final TextEditingController _nama;
  late final TextEditingController _nowa;
  late final TextEditingController _email;
  late final TextEditingController _tanggalLahir;
  late final TextEditingController _alamat;
  late final TextEditingController _alergi;
  late final TextEditingController _bpjs;
  String? _golDarah;

  bool _saving = false;
  String _error = '';

  static const List<String> _golonganDarah = <String>['A', 'B', 'AB', 'O'];

  @override
  void initState() {
    super.initState();
    _nama = TextEditingController(text: asString(widget.me['user_nama']));
    _nowa = TextEditingController(text: asString(widget.me['user_nowa']));
    _email = TextEditingController(text: asString(widget.me['user_email']));
    _tanggalLahir = TextEditingController(
      text: asString(widget.profile['tgllahir'] ?? widget.profile['tanggal_lahir']),
    );
    _alamat = TextEditingController(text: asString(widget.profile['alamat']));
    _alergi = TextEditingController(
      text: asString(widget.profile['alergiobat'] ?? widget.profile['alergi_obat']),
    );
    _bpjs = TextEditingController(
      text: asString(widget.profile['nobpjs'] ?? widget.profile['no_bpjs']),
    );
    final String gol = asString(widget.profile['goldarah'] ?? widget.profile['gol_darah']);
    _golDarah = _golonganDarah.contains(gol) ? gol : null;
  }

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _nama, _nowa, _email, _tanggalLahir, _alamat, _alergi, _bpjs,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickTanggalLahir() async {
    final DateTime now = DateTime.now();
    final DateTime initial =
        DateTime.tryParse(_tanggalLahir.text) ?? DateTime(now.year - 20, now.month, now.day);
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'Pilih tanggal lahir',
    );
    if (picked != null) _tanggalLahir.text = todayDateString(picked);
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = '';
    });
    try {
      final Map<String, dynamic> payload = <String, dynamic>{};
      void addIfFilled(String key, String value) {
        if (value.trim().isNotEmpty) payload[key] = value.trim();
      }

      addIfFilled('nama', _nama.text);
      addIfFilled('nowa', _nowa.text);
      addIfFilled('email', _email.text);
      addIfFilled('alamat', _alamat.text);
      if (_tanggalLahir.text.trim().isNotEmpty) payload['tgllahir'] = _tanggalLahir.text.trim();
      if (_golDarah != null) payload['goldarah'] = _golDarah;
      addIfFilled('alergiobat', _alergi.text);
      addIfFilled('nobpjs', _bpjs.text);

      final Map<String, dynamic> response = await AppScope.read(context).api.updateProfile(payload);
      if (!mounted) return;
      Navigator.of(context).pop(responseData(response));
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = 'Gagal menyimpan: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KColors.background,
      appBar: AppBar(
        title: const Text('Ubah Data Pribadi', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
        children: <Widget>[
          ErrorBanner(_error),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _field('Nama Lengkap', _nama),
                _field('Nomor WhatsApp', _nowa, keyboardType: TextInputType.phone),
                _field('Email', _email, keyboardType: TextInputType.emailAddress),
                const FieldLabel(text: 'Tanggal Lahir', icon: Icons.cake_outlined),
                TextField(
                  controller: _tanggalLahir,
                  readOnly: true,
                  onTap: _pickTanggalLahir,
                  decoration: const InputDecoration(
                    hintText: 'Pilih tanggal lahir',
                    suffixIcon: Icon(Icons.calendar_month_outlined, size: 19),
                  ),
                ),
                const SizedBox(height: 16),
                _field('Alamat Domisili', _alamat, maxLines: 2),
                const FieldLabel(text: 'Golongan Darah', icon: Icons.bloodtype_outlined),
                DropdownButtonFormField<String>(
                  initialValue: _golDarah,
                  decoration: const InputDecoration(hintText: 'Pilih golongan darah'),
                  items: _golonganDarah
                      .map((String e) => DropdownMenuItem<String>(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (String? value) => setState(() => _golDarah = value),
                ),
                const SizedBox(height: 16),
                _field('Riwayat Alergi Obat', _alergi, hint: 'Contoh: Amoxicillin'),
                _field('Nomor BPJS', _bpjs, keyboardType: TextInputType.number, hint: 'Opsional'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: _saving ? 'Menyimpan...' : 'Simpan Perubahan',
            loading: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    TextInputType? keyboardType,
    int maxLines = 1,
    String? hint,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          FieldLabel(text: label),
          TextField(
            controller: controller,
            keyboardType: keyboardType,
            maxLines: maxLines,
            decoration: InputDecoration(hintText: hint ?? label),
          ),
        ],
      ),
    );
  }
}

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final TextEditingController _current = TextEditingController();
  final TextEditingController _next = TextEditingController();
  final TextEditingController _confirm = TextEditingController();

  bool _show = false;
  bool _saving = false;
  String _error = '';

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_current.text.isEmpty || _next.text.isEmpty) {
      setState(() => _error = 'Harap isi kata sandi dengan lengkap!');
      return;
    }
    if (_next.text.length < 8) {
      setState(() => _error = 'Kata sandi baru minimal 8 karakter!');
      return;
    }
    if (_next.text != _confirm.text) {
      setState(() => _error = 'Konfirmasi kata sandi tidak cocok!');
      return;
    }

    setState(() {
      _saving = true;
      _error = '';
    });
    try {
      await AppScope.read(context).api.changePassword(
            currentPassword: _current.text,
            newPassword: _next.text,
            confirmation: _confirm.text,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = 'Gagal mengubah kata sandi: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _passwordField(String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          FieldLabel(text: label),
          TextField(
            controller: controller,
            obscureText: !_show,
            decoration: InputDecoration(
              hintText: label,
              suffixIcon: IconButton(
                onPressed: () => setState(() => _show = !_show),
                icon: Icon(
                  _show ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  size: 19,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KColors.background,
      appBar: AppBar(
        title: const Text('Keamanan Akun & Sandi', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
        children: <Widget>[
          ErrorBanner(_error),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _passwordField('Kata Sandi Saat Ini', _current),
                _passwordField('Kata Sandi Baru', _next),
                _passwordField('Konfirmasi Kata Sandi Baru', _confirm),
              ],
            ),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: _saving ? 'Menyimpan...' : 'Ubah Kata Sandi',
            loading: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
