import 'dart:async';

import 'package:flutter/material.dart';

import '../api/api_exception.dart';
import '../app_scope.dart';
import '../formatters.dart';
import '../models.dart';
import '../services/otp_mailer.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/qr/qr_view.dart';

/// Alur pemesanan janji temu 3 tahap: Formulir -> Konfirmasi -> E-Tiket.
/// Juga dipakai untuk mengubah jadwal booking yang sudah ada (rescheduleId).
class BookingScreen extends StatefulWidget {
  final int? rescheduleId;
  final int? initialPoliId;
  final String? initialDoctorId;
  final String? initialTanggal;
  final String? initialKeluhan;

  const BookingScreen({
    super.key,
    this.rescheduleId,
    this.initialPoliId,
    this.initialDoctorId,
    this.initialTanggal,
    this.initialKeluhan,
  });

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final TextEditingController _keluhanController = TextEditingController();

  int _step = 1;
  bool _loadingOptions = true;
  String _optionsError = '';

  List<Poli> _polis = <Poli>[];
  List<Doctor> _doctors = <Doctor>[];

  int? _selectedPoliId;
  String? _selectedDoctorId;
  String? _selectedDate;

  QuotaInfo? _quota;
  bool _checkingQuota = false;
  bool _submitting = false;
  String _formError = '';

  Map<String, dynamic> _bookingResult = <String, dynamic>{};

  // Status pengiriman email e-tiket (booking tetap sukses walau email gagal).
  _EmailStatus _emailStatus = _EmailStatus.none;
  String _emailError = '';
  String _emailTo = '';
  String _emailSubject = '';
  String _emailHtml = '';

  bool get _isReschedule => widget.rescheduleId != null;

  DateTime get _minDate {
    final DateTime now = DateTime.now();
    final DateTime d = now.add(const Duration(days: 1));
    return DateTime(d.year, d.month, d.day);
  }

  DateTime get _maxDate {
    final DateTime now = DateTime.now();
    final DateTime d = now.add(const Duration(days: 7));
    return DateTime(d.year, d.month, d.day);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOptions());
  }

  @override
  void dispose() {
    _keluhanController.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    setState(() {
      _loadingOptions = true;
      _optionsError = '';
    });
    final api = AppScope.read(context).api;
    try {
      final List<Map<String, dynamic>> results = await Future.wait(<Future<Map<String, dynamic>>>[
        api.getPolis(),
        api.getBookingDoctors(),
      ]);
      if (!mounted) return;
      setState(() {
        _polis = asList(results[0]['data']).map((dynamic e) => Poli.fromJson(asMap(e))).toList();
        _doctors = asList(results[1]['data']).map((dynamic e) => Doctor.fromJson(asMap(e))).toList();
        _selectedPoliId ??= widget.initialPoliId;
        if (widget.initialDoctorId != null && widget.initialDoctorId!.isNotEmpty) {
          _selectedDoctorId = widget.initialDoctorId;
        }
        if (widget.initialTanggal != null && widget.initialTanggal!.length >= 10) {
          _selectedDate = widget.initialTanggal!.substring(0, 10);
        }
        if (widget.initialKeluhan != null && widget.initialKeluhan!.isNotEmpty) {
          _keluhanController.text = widget.initialKeluhan!;
        }
      });
      if (_selectedDoctorId != null && _selectedDate != null) {
        await _checkQuota();
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _optionsError = error.message);
    } catch (error) {
      if (mounted) setState(() => _optionsError = 'Gagal memuat data booking: $error');
    } finally {
      if (mounted) setState(() => _loadingOptions = false);
    }
  }

  List<Doctor> get _availableDoctors {
    if (_selectedPoliId == null) return <Doctor>[];
    return _doctors.where((Doctor d) => d.poliId == _selectedPoliId).toList();
  }

  Poli? get _selectedPoli {
    for (final Poli poli in _polis) {
      if (poli.id == _selectedPoliId) return poli;
    }
    return null;
  }

  Doctor? get _selectedDoctor {
    for (final Doctor doctor in _availableDoctors) {
      if (doctor.id == _selectedDoctorId) return doctor;
    }
    return null;
  }

  String _doctorJam(Doctor doctor) {
    if (_selectedDate == null) return doctor.firstActiveSchedule?.jamRange ?? 'Sesuai jadwal poli';
    return doctor.jamForDate(_selectedDate!);
  }

  Future<void> _checkQuota() async {
    if (_selectedDoctorId == null || _selectedDate == null) {
      setState(() => _quota = null);
      return;
    }
    setState(() => _checkingQuota = true);
    try {
      final Map<String, dynamic> payload = await AppScope.read(context).api.checkQuota(
            dokterUserId: _selectedDoctorId!,
            tanggal: _selectedDate!,
          );
      if (!mounted) return;
      setState(() {
        _quota = QuotaInfo.fromData(
          responseData(payload),
          dokterUserId: _selectedDoctorId!,
          tanggal: _selectedDate!,
        );
      });
    } catch (_) {
      if (mounted) setState(() => _quota = null);
    } finally {
      if (mounted) setState(() => _checkingQuota = false);
    }
  }

  Future<void> _pickDate() async {
    final DateTime initial = _selectedDate == null ? _minDate : DateTime.parse(_selectedDate!);
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(_minDate) ? _minDate : initial,
      firstDate: _minDate,
      lastDate: _maxDate,
      helpText: 'Pilih tanggal kunjungan',
    );
    if (picked != null) {
      setState(() => _selectedDate = todayDateString(picked));
      await _checkQuota();
    }
  }

  Future<void> _showQuotaFullDialog(String message) async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        icon: const Icon(Icons.event_busy, color: KColors.warning, size: 42),
        title: const Text('Kuota Dokter Penuh', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
        content: Text(
          message.isEmpty
              ? 'Mohon maaf, kuota dokter pada tanggal tersebut sudah penuh. Silakan pilih tanggal lain atau dokter lain.'
              : message,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, height: 1.55),
        ),
        actions: <Widget>[
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: KColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Buat Janji Ulang'),
            ),
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() {
      _step = 1;
      _selectedDoctorId = null;
      _selectedDate = null;
      _quota = null;
    });
  }

  Future<void> _goToStep2() async {
    if (_checkingQuota) return;

    if (_selectedPoliId == null || _selectedDoctorId == null || _selectedDate == null ||
        _keluhanController.text.trim().isEmpty) {
      setState(() => _formError = 'Data Belum Lengkap! Mohon isi poli, dokter, tanggal, dan keluhan awal.');
      return;
    }
    if (DateTime.parse(_selectedDate!).isBefore(_minDate)) {
      setState(() => _formError = 'Pemesanan janji temu online minimal untuk esok hari.');
      return;
    }

    setState(() => _formError = '');
    await _checkQuota();
    final QuotaInfo? quota = _quota;
    if (quota != null && (!quota.available || quota.remaining <= 0)) {
      await _showQuotaFullDialog(quota.message);
      return;
    }
    if (!mounted) return;
    setState(() => _step = 2);
  }

  Future<void> _save() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _formError = '';
    });
    final api = AppScope.read(context).api;
    try {
      final Map<String, dynamic> payload;
      if (_isReschedule) {
        payload = await api.rescheduleBooking(
          widget.rescheduleId!,
          dokterUserId: _selectedDoctorId!,
          tanggal: _selectedDate!,
          keluhan: _keluhanController.text.trim(),
        );
      } else {
        payload = await api.createBooking(
          dokterUserId: _selectedDoctorId!,
          tanggal: _selectedDate!,
          keluhan: _keluhanController.text.trim(),
        );
      }
      if (!mounted) return;
      setState(() {
        _bookingResult = responseData(payload);
        _step = 3;
      });
      _prepareAndSendEmailNotification();
    } on ApiException catch (error) {
      if (!mounted) return;
      final String message = error.message;
      if (RegExp(r'penuh|kuota|cuti|tidak praktik|tidak tersedia', caseSensitive: false).hasMatch(message)) {
        await _showQuotaFullDialog(message);
      } else {
        setState(() {
          _formError = message;
          _step = 1;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _formError = 'Terjadi kesalahan: $error';
          _step = 1;
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _prepareAndSendEmailNotification() {
    final Map<String, dynamic> notification = asMap(_bookingResult['email_notification']);
    _emailTo = asString(notification['to']);
    _emailSubject = asString(notification['subject'], 'Konfirmasi E-Tiket Janji Temu KLINIKU');
    _emailHtml = asString(notification['html']);
    if (_emailHtml.isEmpty) {
      setState(() => _emailStatus = _EmailStatus.none);
      return;
    }
    unawaited(_sendBookingEmail());
  }

  /// Kirim email e-tiket lewat layanan SMTP. Kegagalan tidak membatalkan booking.
  Future<void> _sendBookingEmail() async {
    if (_emailHtml.isEmpty) return;
    setState(() {
      _emailStatus = _EmailStatus.sending;
      _emailError = '';
    });
    try {
      await AppScope.read(context).mailer.sendEmail(
            EmailMessage(to: _emailTo, subject: _emailSubject, body: _emailHtml),
          );
      if (!mounted) return;
      setState(() => _emailStatus = _EmailStatus.sent);
    } on OtpMailException catch (error) {
      if (!mounted) return;
      setState(() {
        _emailStatus = _EmailStatus.failed;
        _emailError = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _emailStatus = _EmailStatus.failed;
        _emailError = 'Gagal mengirim email: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KColors.background,
      appBar: AppBar(
        title: Text(
          _isReschedule ? 'Ubah Jadwal Janji Temu' : 'Booking Janji Temu',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildStepper(),
                  const SizedBox(height: 14),
                  if (_step == 1) _buildStepOne(),
                  if (_step == 2) _buildStepTwo(),
                  if (_step == 3) _buildStepThree(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepper() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: KColors.border),
      ),
      child: Row(
        children: <Widget>[
          _stepDot(index: 1, label: 'Formulir'),
          Expanded(child: _stepLine(active: _step >= 2)),
          _stepDot(index: 2, label: 'Konfirmasi'),
          Expanded(child: _stepLine(active: _step >= 3)),
          _stepDot(index: 3, label: 'E-Tiket'),
        ],
      ),
    );
  }

  Widget _stepDot({required int index, required String label}) {
    final bool done = _step > index;
    final bool active = _step == index;
    final Color color = done
        ? const Color(0xFF16A34A)
        : active
            ? KColors.primary
            : const Color(0xFFA68E9A);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: done
              ? const Icon(Icons.check, color: Colors.white, size: 17)
              : Text(
                  '$index',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
                ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: done || active ? FontWeight.w700 : FontWeight.w500,
            color: done
                ? const Color(0xFF15803D)
                : active
                    ? KColors.text
                    : KColors.muted,
          ),
        ),
      ],
    );
  }

  Widget _stepLine({required bool active}) {
    return Container(
      height: 2,
      margin: const EdgeInsets.only(bottom: 18, left: 8, right: 8),
      color: active ? const Color(0xFF16A34A) : const Color(0xFFE5D2DC),
    );
  }

  Widget _buildStepOne() {
    final List<Doctor> doctors = _availableDoctors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          _isReschedule ? 'Ubah Jadwal Kunjungan' : 'Pesan Janji Temu',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -0.2),
        ),
        const SizedBox(height: 2),
        const Text(
          'Pilih poli, dokter dan waktu kunjungan Anda',
          style: TextStyle(fontSize: 13, color: Color(0xFF4A3B42)),
        ),
        const SizedBox(height: 12),
        if (_optionsError.isNotEmpty) ErrorBanner(_optionsError),
        ErrorBanner(_formError),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const FieldLabel(text: 'Pilih Poli', icon: Icons.local_hospital_outlined, requiredMark: true),
              DropdownButtonFormField<int>(
                initialValue: _selectedPoliId,
                isExpanded: true,
                decoration: const InputDecoration(hintText: 'Pilih poli tujuan'),
                items: _polis
                    .map((Poli poli) => DropdownMenuItem<int>(
                          value: poli.id,
                          child: Text(poli.nama, style: const TextStyle(fontSize: 13.5)),
                        ))
                    .toList(),
                onChanged: (int? value) {
                  setState(() {
                    _selectedPoliId = value;
                    _selectedDoctorId = null;
                    _quota = null;
                    _formError = '';
                  });
                },
              ),
              const SizedBox(height: 16),
              const FieldLabel(text: 'Pilih Dokter', icon: Icons.medical_services_outlined, requiredMark: true),
              DropdownButtonFormField<String>(
                initialValue: _selectedDoctorId,
                isExpanded: true,
                decoration: InputDecoration(
                  hintText: _selectedPoliId == null ? 'Pilih poli terlebih dahulu' : 'Pilih dokter tujuan',
                ),
                items: doctors
                    .map((Doctor doctor) => DropdownMenuItem<String>(
                          value: doctor.id,
                          child: Text(
                            '${doctor.nama} (${_doctorJam(doctor)})',
                            style: const TextStyle(fontSize: 12.5),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ))
                    .toList(),
                onChanged: _selectedPoliId == null
                    ? null
                    : (String? value) async {
                        setState(() {
                          _selectedDoctorId = value;
                          _formError = '';
                        });
                        await _checkQuota();
                      },
              ),
              const SizedBox(height: 16),
              const FieldLabel(text: 'Pilih Tanggal Kunjungan', icon: Icons.calendar_month_outlined, requiredMark: true),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
                  decoration: BoxDecoration(
                    color: KColors.inputFill,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          _selectedDate == null ? 'Pilih tanggal kunjungan' : formatDateIndo(_selectedDate),
                          style: TextStyle(
                            fontSize: 13.5,
                            color: _selectedDate == null ? const Color(0xFFA89DA4) : KColors.text,
                          ),
                        ),
                      ),
                      const Icon(Icons.calendar_month_outlined, size: 19, color: KColors.primary),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Minimal esok hari, maksimal 7 hari ke depan',
                style: TextStyle(fontSize: 11.5, color: KColors.muted),
              ),
              if (_checkingQuota)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text('Memeriksa kuota dokter...',
                      style: TextStyle(fontSize: 11.5, color: KColors.muted)),
                )
              else if (_quota != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        _quota!.available && _quota!.remaining > 0
                            ? Icons.check_circle_outline
                            : Icons.error_outline,
                        size: 14,
                        color: _quota!.available && _quota!.remaining > 0
                            ? KColors.success
                            : KColors.danger,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          _quota!.available && _quota!.remaining > 0
                              ? 'Kuota tersedia • Sisa ${_quota!.remaining} pasien'
                              : (_quota!.message.isEmpty ? 'Kuota dokter penuh' : _quota!.message),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: _quota!.available && _quota!.remaining > 0
                                ? KColors.success
                                : KColors.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              const FieldLabel(text: 'Keluhan Awal Pasien', icon: Icons.description_outlined, requiredMark: true),
              TextField(
                controller: _keluhanController,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Tuliskan keluhan atau gejala yang Anda rasakan secara singkat...',
                ),
                style: const TextStyle(fontSize: 13.5, height: 1.45),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        PrimaryButton(
          label: _checkingQuota ? 'Memeriksa Kuota...' : 'Konfirmasi Booking',
          loading: _checkingQuota || _loadingOptions,
          onPressed: _loadingOptions ? null : _goToStep2,
          trailingIcon: Icons.arrow_forward,
        ),
      ],
    );
  }

  Widget _buildStepTwo() {
    final Poli? poli = _selectedPoli;
    final Doctor? doctor = _selectedDoctor;
    final String jam = _quota != null && _quota!.jamRange != '-'
        ? _quota!.jamRange
        : (doctor == null ? '-' : _doctorJam(doctor));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Text(
          'Konfirmasi Janji Temu',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -0.2),
        ),
        const SizedBox(height: 2),
        const Text(
          'Periksa kembali detail kunjungan Anda sebelum disimpan.',
          style: TextStyle(fontSize: 13, color: Color(0xFF4A3B42)),
        ),
        const SizedBox(height: 12),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: KColors.inputFill,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.medical_services_outlined, color: KColors.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          (poli?.nama ?? '-').toUpperCase(),
                          style: const TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w800, color: KColors.primary),
                        ),
                        Text(
                          doctor?.nama ?? '-',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.3),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: <Widget>[
                            const Icon(Icons.check, size: 13, color: KColors.success),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                _quota == null
                                    ? 'SIP Terverifikasi • Kuota Tersedia'
                                    : 'SIP Terverifikasi • Sisa Kuota: ${_quota!.remaining}',
                                style: const TextStyle(
                                    fontSize: 11.5, color: Color(0xFF15803D), fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 24),
              Row(
                children: <Widget>[
                  Expanded(child: _SummaryBox(label: 'Poli Tujuan', value: poli?.nama ?? '-')),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _SummaryBox(
                          label: 'Tanggal Kunjungan', value: formatDateIndo(_selectedDate, includeDayName: false))),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(child: _SummaryBox(label: 'Estimasi Waktu', value: jam)),
                  const SizedBox(width: 10),
                  Expanded(child: _SummaryBox(label: 'Lokasi Ruang', value: poli?.nama ?? '-')),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF2F7),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFADCEB)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'KELUHAN AWAL PASIEN',
                      style: TextStyle(
                          fontSize: 10, fontWeight: FontWeight.w800, color: KColors.primary, letterSpacing: 0.5),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '"${_keluhanController.text.trim()}"',
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600, fontStyle: FontStyle.italic, height: 1.45),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        PrimaryButton(
          label: _submitting
              ? 'Menyimpan...'
              : _isReschedule
                  ? 'Simpan Perubahan'
                  : 'Simpan',
          loading: _submitting,
          onPressed: _save,
        ),
        const SizedBox(height: 8),
        SecondaryButton(
          label: '← Edit Form',
          onPressed: () => setState(() => _step = 1),
        ),
      ],
    );
  }

  Widget _buildStepThree() {
    final Map<String, dynamic> data = _bookingResult;
    final Map<String, dynamic> poli = asMap(data['poli']);
    final Map<String, dynamic> dokter = asMap(data['dokter']);
    final Map<String, dynamic> jadwal = asMap(data['jadwal']);

    final String qr = asString(data['antrean_qr_code'], '-');
    final String nomor = asString(data['antrean_nomor'], '-');
    final String tanggal = asString(data['antrean_tanggal'], _selectedDate ?? '');
    final String jam = formatJamRange(
      asString(jadwal['jam_mulai']),
      asString(jadwal['jam_selesai']),
    );
    final String poliNama = asString(poli['poli_nama'], _selectedPoli?.nama ?? '-');
    final String dokterNama = asString(dokter['nama'], _selectedDoctor?.nama ?? '-');
    final String sessionName = AppScope.of(context).userName;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 4),
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFDCFCE7),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(Icons.verified_outlined, color: Color(0xFF16A34A), size: 34),
        ),
        const SizedBox(height: 10),
        Text(
          _isReschedule ? 'Jadwal Berhasil Diubah!' : 'Booking Berhasil!',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: KColors.primary),
        ),
        const SizedBox(height: 4),
        const Text(
          'E-Tiket resmi Anda telah diterbitkan dan tersimpan dalam sistem KLINIKU.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Color(0xFF4A3B42), height: 1.5),
        ),
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5D2DC)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                color: const Color(0xFF8C4B6A),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.verified, size: 15, color: Color(0xFFA7F3D0)),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'E-TIKET RESMI TERDAFTAR',
                        style: TextStyle(
                            color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.4),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        qr,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 10, fontFamily: 'monospace'),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: Color(0xFFF0D9E5))),
                ),
                child: Column(
                  children: <Widget>[
                    const Text(
                      'NOMOR ANTREAN & KODE BOOKING',
                      style: TextStyle(
                          fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF8E8489), letterSpacing: 0.6),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                      decoration: BoxDecoration(
                        color: KColors.inputFill,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE8C5D6)),
                      ),
                      child: Text(
                        nomor,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w900, color: KColors.primary),
                      ),
                    ),
                    const SizedBox(height: 12),
                    QrView(value: qr, size: 150),
                    const SizedBox(height: 10),
                    Text(
                      qr,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 10.5, fontFamily: 'monospace', color: KColors.muted),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'SCAN KODE INI DI LOKET',
                      style: TextStyle(
                          fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF8E8489), letterSpacing: 0.6),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: <Widget>[
                    _TicketRow(icon: Icons.person_outline, label: 'Pasien', value: sessionName),
                    _TicketRow(icon: Icons.local_hospital_outlined, label: 'Poli', value: poliNama),
                    _TicketRow(icon: Icons.medical_services_outlined, label: 'Dokter', value: dokterNama),
                    _TicketRow(
                        icon: Icons.calendar_month_outlined,
                        label: 'Tanggal',
                        value: formatDateIndo(tanggal)),
                    _TicketRow(icon: Icons.schedule, label: 'Jam Praktek', value: jam),
                    _TicketRow(icon: Icons.location_on_outlined, label: 'Lokasi Ruang', value: poliNama),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _buildEmailStatusCard(),
        PrimaryButton(
          label: 'Kembali ke Beranda',
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }

  Widget _buildEmailStatusCard() {
    switch (_emailStatus) {
      case _EmailStatus.none:
        return const SizedBox.shrink();
      case _EmailStatus.sending:
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFF4E2EB)),
          ),
          child: const Row(
            children: <Widget>[
              SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Mengirim email e-tiket...',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        );
      case _EmailStatus.sent:
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: KColors.successBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: KColors.successBorder),
          ),
          child: Row(
            children: <Widget>[
              const Icon(Icons.mark_email_read_outlined, size: 18, color: KColors.success),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Email e-tiket terkirim ke ${_emailTo.isEmpty ? 'email Anda' : _emailTo}.',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: KColors.success),
                ),
              ),
            ],
          ),
        );
      case _EmailStatus.failed:
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFEFEF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFF87171)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Row(
                children: <Widget>[
                  Icon(Icons.mark_email_unread_outlined, size: 18, color: KColors.danger),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Gagal kirim email e-tiket.',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: KColors.danger),
                    ),
                  ),
                ],
              ),
              if (_emailError.isNotEmpty) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  _emailError,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF7F1D1D), height: 1.35),
                ),
              ],
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _sendBookingEmail,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('Coba lagi'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: KColors.danger,
                  side: const BorderSide(color: Color(0xFFF87171)),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
        );
    }
  }
}

enum _EmailStatus { none, sending, sent, failed }

class _SummaryBox extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryBox({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: KColors.inputFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD8B4C6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label.toUpperCase(),
            style: const TextStyle(
                fontSize: 9.5, fontWeight: FontWeight.w800, color: KColors.primary, letterSpacing: 0.4),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, height: 1.3),
          ),
        ],
      ),
    );
  }
}

class _TicketRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _TicketRow({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 14, color: KColors.primary),
          const SizedBox(width: 6),
          SizedBox(
            width: 84,
            child: Text(label, style: const TextStyle(fontSize: 12, color: KColors.muted)),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '-' : value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
