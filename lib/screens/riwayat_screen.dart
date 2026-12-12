import 'dart:convert';

import 'package:flutter/material.dart';

import '../api/api_exception.dart';
import '../app_scope.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';

class RiwayatScreen extends StatefulWidget {
  const RiwayatScreen({super.key});

  @override
  State<RiwayatScreen> createState() => _RiwayatScreenState();
}

class _RiwayatScreenState extends State<RiwayatScreen> {
  bool _loading = true;
  String _error = '';
  List<MedicalRecord> _records = <MedicalRecord>[];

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
      final Map<String, dynamic> payload = await session.api.getMedicalHistory();
      final Map<String, dynamic> data = responseData(payload);
      final List<dynamic> list = asList(data['riwayat']);
      _records = list.map((dynamic e) => MedicalRecord.fromJson(asMap(e))).toList();
    } on ApiException catch (error) {
      _error = error.message;
      _records = <MedicalRecord>[];
    } catch (error) {
      _error = 'Gagal memuat riwayat rekam medis: $error';
      _records = <MedicalRecord>[];
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: KColors.primary,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
        children: <Widget>[
          const Text(
            'Riwayat Kunjungan',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -0.2),
          ),
          const SizedBox(height: 14),
          if (_error.isNotEmpty) ErrorBanner(_error),
          if (_loading)
            const LoadingBlock(message: 'Memuat riwayat kunjungan & rekam medis...')
          else if (_records.isEmpty)
            const EmptyStateCard(
              icon: Icons.folder_open_outlined,
              title: 'Belum Ada Riwayat Medis',
              message: 'Riwayat pemeriksaan dan rekam medis Anda akan tampil di sini setelah kunjungan selesai.',
            )
          else
            ..._records.map((MedicalRecord record) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _RecordCard(
                    record: record,
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => RiwayatDetailScreen(recordId: record.id, summary: record),
                        ),
                      );
                    },
                  ),
                )),
        ],
      ),
    );
  }
}

class _RecordCard extends StatelessWidget {
  final MedicalRecord record;
  final VoidCallback onTap;

  const _RecordCard({required this.record, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final diagnosa = MedicalParsers.diagnosaSummary(record.diagnosa);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF4E2EB)),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x080D0307), blurRadius: 12, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.calendar_month_outlined, size: 16, color: Color(0xFF4A3B42)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  record.tanggalFormatted,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Selesai',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF16A34A)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFDEBF3),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.medical_services_outlined, color: KColors.primary, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        record.poliNama,
                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, height: 1.3),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        record.dokterNama,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Color(0xFF65585E)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'DIAGNOSA RINGKAS',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: KColors.muted, letterSpacing: 0.5),
          ),
          const SizedBox(height: 3),
          Text(
            diagnosa.isEmpty ? '-' : diagnosa,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.35),
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          TextButton(
            onPressed: onTap,
            style: TextButton.styleFrom(
              foregroundColor: KColors.primary,
              padding: const EdgeInsets.only(top: 8),
              alignment: Alignment.centerLeft,
            ),
            child: const Row(
              children: <Widget>[
                Icon(Icons.lock_outline, size: 14),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Lihat Rincian Rekam Medis',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                  ),
                ),
                Icon(Icons.chevron_right, size: 18),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Helper parsing konten rekam medis (JSON terstruktur atau teks bebas).
class MedicalParsers {
  static dynamic _tryParseJson(String raw) {
    final String trimmed = raw.trim();
    if ((trimmed.startsWith('{') && trimmed.endsWith('}')) ||
        (trimmed.startsWith('[') && trimmed.endsWith(']'))) {
      try {
        return jsonDecode(trimmed);
      } catch (_) {
        return raw;
      }
    }
    return raw;
  }

  static Map<String, String>? tandaVital(String raw) {
    if (raw.trim().isEmpty) return null;
    final dynamic parsed = _tryParseJson(raw);
    if (parsed is Map) {
      final Map<String, dynamic> map = asMap(parsed);
      return <String, String>{
        'Tekanan Darah': asString(map['tekanan_darah'] ?? map['td'], '-'),
        'Detak Nadi': asString(map['nadi'] ?? map['detak_nadi'], '-'),
        'Suhu Tubuh': asString(map['suhu'] ?? map['suhu_tubuh'], '-'),
        'Berat Badan': asString(map['berat_badan'] ?? map['bb'], '-'),
      };
    }

    final String text = raw;
    final RegExpMatch? td = RegExp(r'(?:TD|Tekanan\s*Darah)\s*[:=]?\s*([0-9]+\/[0-9]+\s*(?:mmHg)?)', caseSensitive: false).firstMatch(text);
    final RegExpMatch? nadi = RegExp(r'(?:Nadi|HR)\s*[:=]?\s*([0-9]+\s*(?:x\/menit|x\/mnt|bpm)?)', caseSensitive: false).firstMatch(text);
    final RegExpMatch? suhu = RegExp(r'(?:Suhu|Temp)\s*[:=]?\s*([0-9]+(?:[.,][0-9]+)?\s*(?:°?C)?)', caseSensitive: false).firstMatch(text);
    final RegExpMatch? bb = RegExp(r'(?:BB|Berat\s*Badan)\s*[:=]?\s*([0-9]+(?:[.,][0-9]+)?\s*(?:kg)?)', caseSensitive: false).firstMatch(text);

    if (td == null && nadi == null && suhu == null && bb == null) return null;
    return <String, String>{
      'Tekanan Darah': td?.group(1)?.trim() ?? '-',
      'Detak Nadi': nadi?.group(1)?.trim() ?? '-',
      'Suhu Tubuh': suhu?.group(1)?.trim() ?? '-',
      'Berat Badan': bb?.group(1)?.trim() ?? '-',
    };
  }

  static List<MapEntry<String, String>> diagnosaList(String raw) {
    if (raw.trim().isEmpty) return <MapEntry<String, String>>[];
    final dynamic parsed = _tryParseJson(raw);
    final List<MapEntry<String, String>> result = <MapEntry<String, String>>[];

    if (parsed is List) {
      for (final dynamic item in parsed) {
        if (item is Map) {
          final Map<String, dynamic> map = asMap(item);
          result.add(MapEntry(
            asString(map['kode'] ?? map['kode_icd10'] ?? map['icd10'], 'ICD-10'),
            asString(map['nama'] ?? map['deskripsi'] ?? map['diagnosa'], '-'),
          ));
        } else {
          result.add(_parseDiagnosaLine(asString(item)));
        }
      }
      return result;
    }

    for (final String line in raw.split(RegExp(r'\r?\n|;'))) {
      final String value = line.trim();
      if (value.isNotEmpty) result.add(_parseDiagnosaLine(value));
    }
    return result;
  }

  static MapEntry<String, String> _parseDiagnosaLine(String line) {
    final RegExpMatch? match = RegExp(r'^([A-Z]\d{2}(?:\.\d+)?)\s*[-:–]\s*(.+)$', caseSensitive: false).firstMatch(line);
    if (match != null) {
      return MapEntry(match.group(1)!.toUpperCase(), match.group(2)!.trim());
    }
    return MapEntry('ICD-10', line);
  }

  static String diagnosaSummary(String raw) =>
      diagnosaList(raw).map((MapEntry<String, String> e) => e.value).join(', ');

  static List<String> tindakanList(String raw) {
    if (raw.trim().isEmpty) return <String>[];
    final dynamic parsed = _tryParseJson(raw);
    if (parsed is List) {
      return parsed
          .map((dynamic item) => item is Map
              ? asString(asMap(item)['nama'] ?? asMap(item)['tindakan'])
              : asString(item))
          .where((String value) => value.isNotEmpty)
          .toList();
    }
    return raw
        .split(RegExp(r'\r?\n|;'))
        .map((String e) => e.trim())
        .where((String e) => e.isNotEmpty)
        .toList();
  }

  static List<MapEntry<String, String>> resepList(String raw) {
    if (raw.trim().isEmpty) return <MapEntry<String, String>>[];
    final dynamic parsed = _tryParseJson(raw);
    if (parsed is List) {
      return parsed.map((dynamic item) {
        if (item is Map) {
          final Map<String, dynamic> map = asMap(item);
          return MapEntry(
            asString(map['nama'] ?? map['obat'], '-'),
            asString(map['aturan'] ?? map['dosis'] ?? map['aturan_pakai'], '-'),
          );
        }
        return _parseResepLine(asString(item));
      }).toList();
    }
    return raw
        .split(RegExp(r'\r?\n|;'))
        .map((String e) => e.trim())
        .where((String e) => e.isNotEmpty)
        .map(_parseResepLine)
        .toList();
  }

  static MapEntry<String, String> _parseResepLine(String line) {
    final RegExpMatch? match = RegExp(r'^(.+?)\s*(?:-|\(|:)\s*(.+?)\)?$').firstMatch(line);
    if (match != null) {
      return MapEntry(match.group(1)!.trim(), match.group(2)!.trim());
    }
    return MapEntry(line, 'Sesuai petunjuk dokter');
  }
}

class RiwayatDetailScreen extends StatefulWidget {
  final int? recordId;
  final MedicalRecord summary;

  const RiwayatDetailScreen({super.key, required this.recordId, required this.summary});

  @override
  State<RiwayatDetailScreen> createState() => _RiwayatDetailScreenState();
}

class _RiwayatDetailScreenState extends State<RiwayatDetailScreen> {
  late MedicalRecord _record = widget.summary;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDetail());
  }

  Future<void> _loadDetail() async {
    if (widget.recordId == null) return;
    setState(() => _loading = true);
    try {
      final Map<String, dynamic> payload =
          await AppScope.read(context).api.getMedicalHistoryDetail(widget.recordId!);
      final Map<String, dynamic> data = responseData(payload);
      if (data.isNotEmpty && mounted) {
        setState(() => _record = MedicalRecord.fromJson(data));
      }
    } catch (_) {
      // Tetap tampilkan ringkasan yang sudah dimuat.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, String>? vital = MedicalParsers.tandaVital(_record.tandaVital);
    final List<MapEntry<String, String>> diagnosa = MedicalParsers.diagnosaList(_record.diagnosa);
    final List<String> tindakan = MedicalParsers.tindakanList(_record.tindakan);
    final List<MapEntry<String, String>> resep = MedicalParsers.resepList(_record.resepObat);

    return Scaffold(
      backgroundColor: KColors.background,
      appBar: AppBar(
        title: const Text('Rincian Rekam Medis', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
        children: <Widget>[
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFDEBF3),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'PEMERIKSAAN SELESAI',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: KColors.primary),
                      ),
                      const SizedBox(height: 2),
                      Text(_record.poliNama,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(_record.dokterNama,
                          style: const TextStyle(fontSize: 12, color: Color(0xFF55464D))),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'Terverifikasi',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF16A34A)),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(_record.tanggalFormatted,
                        style: const TextStyle(fontSize: 11, color: KColors.muted)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (vital != null)
            _DetailSection(
              title: 'Tanda-tanda Vital',
              child: GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.6,
                children: vital.entries
                    .map((MapEntry<String, String> e) => Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: KColors.background,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Text(e.key,
                                  style: const TextStyle(fontSize: 10.5, color: KColors.muted),
                                  overflow: TextOverflow.ellipsis),
                              const SizedBox(height: 2),
                              Text(e.value,
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                                  overflow: TextOverflow.ellipsis),
                            ],
                          ),
                        ))
                    .toList(),
              ),
            ),
          _DetailSection(
            title: 'Keluhan Utama (Anamnesis)',
            child: Text(
              _record.keluhan.isEmpty ? '-' : _record.keluhan,
              style: const TextStyle(fontSize: 12.5, height: 1.5),
            ),
          ),
          _DetailSection(
            title: 'Diagnosa Medis',
            child: diagnosa.isEmpty
                ? const Text('-', style: TextStyle(fontSize: 12.5))
                : Column(
                    children: diagnosa
                        .map((MapEntry<String, String> e) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: KColors.primary,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      e.key,
                                      style: const TextStyle(
                                          fontSize: 10.5,
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                          fontFamily: 'monospace'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(e.value,
                                        style: const TextStyle(
                                            fontSize: 12.5, fontWeight: FontWeight.w500)),
                                  ),
                                ],
                              ),
                            ))
                        .toList(),
                  ),
          ),
          if (tindakan.isNotEmpty)
            _DetailSection(
              title: 'Tindakan Medis',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: tindakan
                    .map((String item) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text('• ', style: TextStyle(fontSize: 12.5)),
                              Expanded(child: Text(item, style: const TextStyle(fontSize: 12.5, height: 1.4))),
                            ],
                          ),
                        ))
                    .toList(),
              ),
            ),
          if (resep.isNotEmpty)
            _DetailSection(
              title: 'Resep Obat & Terapi',
              child: Column(
                children: resep
                    .map((MapEntry<String, String> e) => Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: KColors.background,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(e.key,
                                  style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: KColors.primary)),
                              const SizedBox(height: 2),
                              Text(e.value,
                                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF55464D))),
                            ],
                          ),
                        ))
                    .toList(),
              ),
            ),
          if (_record.catatanDokter.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: KColors.background,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: KColors.accentSoft),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    'CATATAN & EDUKASI DOKTER',
                    style: TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w800, color: KColors.primary, letterSpacing: 0.5),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '"${_record.catatanDokter}"',
                    style: const TextStyle(
                        fontSize: 12, fontStyle: FontStyle.italic, height: 1.5, color: Color(0xFF4A3B42)),
                  ),
                ],
              ),
            ),
          TextButton.icon(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back, size: 16),
            label: const Text('Kembali ke Riwayat'),
            style: TextButton.styleFrom(foregroundColor: KColors.primary),
          ),
        ],
      ),
    );
  }
}

class _DetailSection extends StatelessWidget {
  final String title;
  final Widget child;

  const _DetailSection({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF4E2EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title.toUpperCase(),
            style: const TextStyle(
                fontSize: 11, fontWeight: FontWeight.w800, color: KColors.muted, letterSpacing: 0.5),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}
