import 'dart:async';

import 'package:flutter/material.dart';

import '../api/api_exception.dart';
import '../app_scope.dart';
import '../formatters.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/login_location_card.dart';
import '../widgets/qr/qr_view.dart';
import 'booking_screen.dart';

class BerandaScreen extends StatefulWidget {
  final VoidCallback? onOpenHistory;

  const BerandaScreen({super.key, this.onOpenHistory});

  @override
  State<BerandaScreen> createState() => _BerandaScreenState();
}

class _BerandaScreenState extends State<BerandaScreen> {
  bool _loading = true;
  bool _refreshing = false;
  String _error = '';

  QueueEntry? _todayActive;
  LiveStatus? _live;
  QueueEntry? _todayCompleted;
  QueueEntry? _upcoming;

  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    _refreshTimer = Timer.periodic(const Duration(seconds: 15), (_) => _refreshQueueSilently());
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final session = AppScope.read(context);
    try {
      final Map<String, dynamic> payload = await session.api.getMe();
      final Map<String, dynamic> me = responseData(payload);
      if (me.isNotEmpty) await session.updateUser(me);
    } catch (_) {
      // Profil gagal dimuat: tetap tampilkan data cache sesi.
    }
  }

  void _applyQueue(Map<String, dynamic> payload) {
    final dynamic raw = payload['data'];
    List<QueueEntry> items;
    if (raw is List) {
      items = raw.map((dynamic e) => QueueEntry.fromJson(asMap(e))).toList();
    } else if (raw is Map && raw.containsKey('antrean_id')) {
      items = <QueueEntry>[QueueEntry.fromJson(asMap(raw))];
    } else {
      items = <QueueEntry>[];
    }

    final String today = todayDateString();
    QueueEntry? todayActive;
    QueueEntry? todayCompleted;
    final List<QueueEntry> futureActive = <QueueEntry>[];

    for (final QueueEntry item in items) {
      if (item.tanggal == today && item.isActiveStatus) {
        todayActive ??= item;
      } else if (item.tanggal == today && item.status == 'selesai') {
        todayCompleted ??= item;
      } else if (item.tanggal.compareTo(today) > 0 && item.isActiveStatus) {
        futureActive.add(item);
      }
    }
    futureActive.sort((QueueEntry a, QueueEntry b) => a.tanggal.compareTo(b.tanggal));

    _todayActive = todayActive;
    _todayCompleted = todayActive == null ? todayCompleted : null;
    _upcoming = futureActive.isEmpty ? null : futureActive.first;
    _live = null;
  }

  Future<void> _loadLiveStatus() async {
    final QueueEntry? active = _todayActive;
    if (active?.id == null) return;
    try {
      final Map<String, dynamic> payload = await AppScope.read(context).api.getLiveQueue(active!.id!);
      _live = LiveStatus.fromData(responseData(payload));
    } catch (_) {
      _live = null;
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      await _loadProfile();
      final Map<String, dynamic> queuePayload = await AppScope.read(context).api.getMyQueue();
      _applyQueue(queuePayload);
      await _loadLiveStatus();
    } on ApiException catch (error) {
      _error = error.message;
    } catch (error) {
      _error = 'Gagal memuat data: $error';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshQueueSilently() async {
    if (_refreshing || !mounted || _loading) return;
    _refreshing = true;
    try {
      final Map<String, dynamic> queuePayload = await AppScope.read(context).api.getMyQueue();
      _applyQueue(queuePayload);
      await _loadLiveStatus();
      if (mounted) setState(() {});
    } catch (_) {
      // Diamkan kegagalan refresh otomatis.
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _openReschedule(QueueEntry entry) async {
    final bool? changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => BookingScreen(
          rescheduleId: entry.id,
          initialPoliId: entry.poliId,
          initialDoctorId: entry.dokterUserId,
          initialTanggal: entry.tanggal,
          initialKeluhan: entry.catatan,
        ),
      ),
    );
    if (changed == true) await _load();
  }

  Future<void> _openTicketDetails(QueueEntry entry) async {
    Map<String, dynamic>? detail;
    if (entry.id != null) {
      try {
        detail = responseData(await AppScope.read(context).api.getTicket(entry.id!));
      } catch (_) {
        detail = null;
      }
    }
    if (!mounted) return;

    final Map<String, dynamic> data = detail ?? entry.raw;
    final String qr = asString(data['antrean_qr_code'], entry.qrCode);
    final String nomor = asString(data['antrean_nomor'], entry.nomor);
    final String dokter = asString(asMap(data['dokter'])['nama'], entry.dokterNama);
    final String poli = asString(asMap(data['poli'])['poli_nama'], entry.poliNama);
    final String tanggal = asString(data['antrean_tanggal'], entry.tanggal);
    final Map<String, dynamic> jadwal = asMap(data['jadwal']);
    final String jam = formatJamRange(
      asString(jadwal['jam_mulai'], entry.jamMulai),
      asString(jadwal['jam_selesai'], entry.jamSelesai),
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5D7DF),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Rincian Tiket Antrean',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: KColors.accent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: <Widget>[
                      const Text(
                        'NOMOR TIKET',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        nomor,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: KColors.primary,
                          height: 1,
                        ),
                      ),
                      const SizedBox(height: 12),
                      QrView(value: qr, size: 140),
                      const SizedBox(height: 8),
                      Text(
                        qr,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          color: KColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _DetailRow(label: 'Tanggal', value: formatDateIndo(tanggal)),
                _DetailRow(label: 'Dokter', value: dokter),
                _DetailRow(label: 'Poli', value: poli),
                _DetailRow(label: 'Waktu Praktek', value: jam),
                _DetailRow(label: 'Status', value: entry.status.replaceAll('_', ' ').toUpperCase()),
                const SizedBox(height: 14),
                if (entry.isActiveStatus && entry.status == 'menunggu_checkin') ...<Widget>[
                  SecondaryButton(
                    label: 'Ubah Jadwal Kunjungan',
                    icon: Icons.edit_calendar_outlined,
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      _openReschedule(entry);
                    },
                  ),
                  const SizedBox(height: 8),
                ],
                if (entry.isActiveStatus)
                  SecondaryButton(
                    label: 'Batalkan Janji Temu',
                    icon: Icons.delete_outline,
                    onPressed: () async {
                      Navigator.of(sheetContext).pop();
                      await _cancelBooking(entry);
                    },
                  ),
                const SizedBox(height: 8),
                PrimaryButton(
                  label: 'Tutup',
                  onPressed: () => Navigator.of(sheetContext).pop(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _cancelBooking(QueueEntry entry) async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Batalkan Janji Temu?',
      message: 'Tiket antrean ${entry.nomor} pada ${formatDateIndo(entry.tanggal)} akan dibatalkan. '
          'Anda dapat membuat janji temu baru setelahnya.',
      confirmLabel: 'Ya, Batalkan',
      destructive: true,
    );
    if (!confirmed || entry.id == null || !mounted) return;
    try {
      await AppScope.read(context).api.cancelBooking(
            entry.id!,
            alasan: 'Dibatalkan pasien melalui aplikasi mobile',
          );
      if (!mounted) return;
      showAppToast(context, 'Janji temu berhasil dibatalkan.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppToast(context, error.message, success: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);

    return RefreshIndicator(
      color: KColors.primary,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
        children: <Widget>[
          _buildGreeting(session.userName),
          const SizedBox(height: 20),
          if (_error.isNotEmpty) ErrorBanner(_error),
          _buildTodaySection(),
          if (_upcoming != null) ...<Widget>[
            const SizedBox(height: 20),
            _buildUpcomingSection(_upcoming!),
          ],
          const SizedBox(height: 20),
          const LoginLocationCard(),
          const SizedBox(height: 20),
          _buildQuickActions(),
        ],
      ),
    );
  }

  Widget _buildGreeting(String name) {
    return Row(
      children: <Widget>[
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: const Color(0xFFD9D9D9),
            shape: BoxShape.circle,
            border: Border.all(color: KColors.border),
          ),
          child: const Icon(Icons.person, size: 40, color: Color(0xFFA89DA4)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Halo, $name',
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: -0.2),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              const Text(
                'Semoga lekas pulih dan sehat selalu!',
                style: TextStyle(fontSize: 13, color: KColors.textSoft),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTodaySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(
              child: Text(
                'Jadwal Hari Ini',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: -0.2),
              ),
            ),
            if (_todayCompleted != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: KColors.successBg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: KColors.successBorder),
                ),
                child: const Text(
                  'Pemeriksaan Selesai',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: KColors.success),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (_loading)
          const LoadingBlock(message: 'Memuat jadwal & antrean...')
        else if (_todayActive != null)
          _buildActiveQueueCard(_todayActive!)
        else if (_todayCompleted != null)
          _buildCompletedCard(_todayCompleted!)
        else
          _buildEmptyTodayCard(),
      ],
    );
  }

  Widget _buildActiveQueueCard(QueueEntry entry) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: KColors.accent,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: <Widget>[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
            child: Column(
              children: <Widget>[
                const Text(
                  'NOMOR ANTREAN ANDA',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                ),
                const SizedBox(height: 4),
                Text(
                  entry.nomor,
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: KColors.primary,
                    height: 1,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _MetricBox(
                  label: 'Sedang Dipanggil',
                  value: _live?.currentNumber ?? '-',
                  highlight: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricBox(
                  label: 'Sisa Antrean',
                  value: '${_live?.sisaDiDepan ?? 0}',
                  highlight: false,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_live != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.hourglass_bottom, size: 14, color: KColors.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Estimasi waktu tunggu: ${_live!.estimasiMenit} menit',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9D9D9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.medical_services_outlined, color: Color(0xFFA89DA4), size: 30),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        entry.dokterNama,
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, height: 1.3),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        entry.poliNama,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF8C4B6A),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          const Icon(Icons.schedule, size: 13),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(entry.jamPraktek,
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: <Widget>[
                          const Icon(Icons.local_hospital_outlined, size: 13),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(entry.poliNama,
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _SmallWhiteButton(
                  label: 'Rincian Tiket',
                  icon: Icons.confirmation_number_outlined,
                  onTap: () => _openTicketDetails(entry),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCompletedCard(QueueEntry entry) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: KColors.successBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: KColors.successBorder),
      ),
      child: Column(
        children: <Widget>[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFD1FAE5)),
            ),
            child: Column(
              children: <Widget>[
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: KColors.successBg,
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF10B981), width: 2),
                  ),
                  child: const Icon(Icons.check, color: Color(0xFF10B981), size: 26),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Pelayanan & Antrean Selesai',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 6),
                Text(
                  'Nomor antrean ${entry.nomor} telah dinyatakan selesai oleh loket pendaftaran & poliklinik.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12.5, color: KColors.textSoft, height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
            child: Row(
              children: <Widget>[
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: KColors.successBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.verified_outlined, color: Color(0xFF10B981)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(entry.dokterNama,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(entry.poliNama,
                          style: const TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w700, color: KColors.success)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: widget.onOpenHistory,
              style: ElevatedButton.styleFrom(
                backgroundColor: KColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
              child: const Text('Lihat Resume Medis di Riwayat →'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyTodayCard() {
    return EmptyStateCard(
      icon: Icons.calendar_today_outlined,
      title: 'Tidak Ada Antrean Hari Ini',
      message: 'Anda belum memiliki jadwal antrean aktif untuk hari ini.',
      action: SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () => _openBooking(),
          icon: const Icon(Icons.add, size: 15),
          label: const Text('Daftar / Buat Janji Temu'),
          style: ElevatedButton.styleFrom(
            backgroundColor: KColors.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }

  Widget _buildUpcomingSection(QueueEntry entry) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Text(
          'Jadwal Mendatang',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: -0.2),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: KColors.accent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.calendar_month, size: 14),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${formatDateIndo(entry.tanggal)} • ${formatTimeHm(entry.jamMulai)}',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      'Tiket: ${entry.nomor}',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD9D9D9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.medical_services_outlined, color: Color(0xFFA89DA4), size: 30),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(entry.dokterNama,
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text(entry.poliNama,
                              style: const TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF8C4B6A))),
                          const SizedBox(height: 8),
                          Text(entry.jamPraktek,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _SmallWhiteButton(
                      label: 'Ubah Jadwal',
                      icon: Icons.edit_calendar_outlined,
                      onTap: () => _openReschedule(entry),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SmallWhiteButton(
                      label: 'Rincian Tiket',
                      icon: Icons.confirmation_number_outlined,
                      onTap: () => _openTicketDetails(entry),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Text(
          'Aksi Cepat',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: -0.2),
        ),
        const SizedBox(height: 2),
        const Text(
          'Pilihan layanan utama untuk pasien',
          style: TextStyle(fontSize: 12, color: KColors.muted),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: _QuickActionCard(
                icon: Icons.calendar_month_outlined,
                title: 'Buat Janji Temu',
                subtitle: 'Pilih dokter & kuota',
                onTap: () => _openBooking(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _QuickActionCard(
                icon: Icons.description_outlined,
                title: 'Riwayat Medis',
                subtitle: 'Hasil periksa & resep',
                onTap: widget.onOpenHistory,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _openBooking() async {
    final bool? created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const BookingScreen()),
    );
    if (created == true) await _load();
  }
}

class _MetricBox extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _MetricBox({required this.label, required this.value, required this.highlight});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Column(
        children: <Widget>[
          Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              height: 1,
              color: highlight ? KColors.primary : KColors.text,
            ),
          ),
        ],
      ),
    );
  }
}

class _SmallWhiteButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _SmallWhiteButton({required this.label, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, size: 16),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: KColors.accent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 19, color: KColors.primary),
              ),
              const SizedBox(height: 10),
              Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: const TextStyle(fontSize: 11.5, color: KColors.muted, height: 1.3)),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(fontSize: 12, color: KColors.muted)),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '-' : value,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}


