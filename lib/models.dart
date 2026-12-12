import 'formatters.dart';

Map<String, dynamic> asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.map((key, val) => MapEntry(key.toString(), val));
  return <String, dynamic>{};
}

List<dynamic> asList(dynamic value) => value is List ? value : const <dynamic>[];

String asString(dynamic value, [String fallback = '']) {
  if (value == null) return fallback;
  final String text = value.toString();
  return text.isEmpty ? fallback : text;
}

int? asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

double? asDouble(dynamic value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

bool asBool(dynamic value, [bool fallback = false]) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final String v = value.toLowerCase();
    if (v == 'true' || v == '1') return true;
    if (v == 'false' || v == '0') return false;
  }
  return fallback;
}

/// Ambil objek `data` dari respons API (Map/List) dengan fallback ke root.
Map<String, dynamic> responseData(Map<String, dynamic> payload) {
  final dynamic data = payload['data'];
  if (data is Map) return asMap(data);
  return payload;
}

class Poli {
  final int id;
  final String nama;
  final String keterangan;

  const Poli({required this.id, required this.nama, this.keterangan = ''});

  factory Poli.fromJson(Map<String, dynamic> json) => Poli(
        id: asInt(json['poli_id']) ?? 0,
        nama: asString(json['poli_nama'], '-'),
        keterangan: asString(json['poli_keterangan']),
      );
}

class DoctorSchedule {
  final int id;
  final int hariAngka;
  final String hariNama;
  final String jamMulai;
  final String jamSelesai;
  final int kuota;
  final String status;

  const DoctorSchedule({
    required this.id,
    required this.hariAngka,
    required this.hariNama,
    required this.jamMulai,
    required this.jamSelesai,
    required this.kuota,
    required this.status,
  });

  bool get isActive => status.toLowerCase() == 'aktif';
  String get jamRange => formatJamRange(jamMulai, jamSelesai);

  factory DoctorSchedule.fromJson(Map<String, dynamic> json) => DoctorSchedule(
        id: asInt(json['jadwal_id']) ?? 0,
        hariAngka: asInt(json['hari_angka']) ?? 0,
        hariNama: asString(json['hari_nama']),
        jamMulai: asString(json['jam_mulai']),
        jamSelesai: asString(json['jam_selesai']),
        kuota: asInt(json['kuota']) ?? 0,
        status: asString(json['status'], 'aktif'),
      );
}

class Doctor {
  final String id;
  final String nama;
  final String spesialisasi;
  final String sip;
  final int kuotaHarian;
  final int? poliId;
  final String poliNama;
  final List<DoctorSchedule> jadwal;

  const Doctor({
    required this.id,
    required this.nama,
    required this.spesialisasi,
    required this.sip,
    required this.kuotaHarian,
    required this.poliId,
    required this.poliNama,
    required this.jadwal,
  });

  DoctorSchedule? scheduleForDay(String dayName) {
    if (dayName.isEmpty) return null;
    for (final DoctorSchedule jadwalItem in jadwal) {
      if (jadwalItem.hariNama.toLowerCase() == dayName.toLowerCase()) return jadwalItem;
    }
    return null;
  }

  DoctorSchedule? get firstActiveSchedule {
    for (final DoctorSchedule jadwalItem in jadwal) {
      if (jadwalItem.isActive) return jadwalItem;
    }
    return jadwal.isEmpty ? null : jadwal.first;
  }

  /// Jam praktik yang ditampilkan untuk tanggal tertentu (bila ada jadwal di hari itu).
  String jamForDate(String ymd) {
    final DoctorSchedule? schedule = scheduleForDay(dayNameIndo(ymd));
    if (schedule != null) return schedule.jamRange;
    return firstActiveSchedule?.jamRange ?? 'Sesuai jadwal poli';
  }

  factory Doctor.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> poli = asMap(json['poli']);
    return Doctor(
      id: asString(json['dokter_user_id']),
      nama: asString(json['nama'], '-'),
      spesialisasi: asString(json['spesialisasi']),
      sip: asString(json['sip']),
      kuotaHarian: asInt(json['kuota_harian']) ?? 25,
      poliId: asInt(poli['poli_id']),
      poliNama: asString(poli['poli_nama'], '-'),
      jadwal: asList(json['jadwal']).map((e) => DoctorSchedule.fromJson(asMap(e))).toList(),
    );
  }
}

class QueueEntry {
  final Map<String, dynamic> raw;
  final int? id;
  final String nomor;
  final String status;
  final String tanggal;
  final String catatan;
  final String qrCode;
  final String dokterNama;
  final String dokterUserId;
  final int? poliId;
  final String poliNama;
  final String jamMulai;
  final String jamSelesai;
  final String waktuSelesai;

  const QueueEntry({
    required this.raw,
    required this.id,
    required this.nomor,
    required this.status,
    required this.tanggal,
    required this.catatan,
    required this.qrCode,
    required this.dokterNama,
    required this.dokterUserId,
    required this.poliId,
    required this.poliNama,
    required this.jamMulai,
    required this.jamSelesai,
    required this.waktuSelesai,
  });

  bool get isActiveStatus =>
      const ['menunggu_checkin', 'menunggu', 'dipanggil', 'sedang_diperiksa'].contains(status);

  String get jamPraktek => formatJamRange(jamMulai, jamSelesai);

  factory QueueEntry.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> dokter = asMap(json['dokter']);
    final Map<String, dynamic> poli = asMap(json['poli']);
    final Map<String, dynamic> jadwal = asMap(json['jadwal']);
    final String rawTanggal = asString(json['antrean_tanggal']);
    return QueueEntry(
      raw: json,
      id: asInt(json['antrean_id']),
      nomor: asString(json['antrean_nomor'], '-'),
      status: asString(json['antrean_status']),
      tanggal: rawTanggal.length >= 10 ? rawTanggal.substring(0, 10) : rawTanggal,
      catatan: asString(json['catatan']),
      qrCode: asString(json['antrean_qr_code'], '-'),
      dokterNama: asString(dokter['nama'], '-'),
      dokterUserId: asString(dokter['dokter_user_id']),
      poliId: asInt(poli['poli_id']),
      poliNama: asString(poli['poli_nama'], '-'),
      jamMulai: asString(jadwal['jam_mulai']),
      jamSelesai: asString(jadwal['jam_selesai']),
      waktuSelesai: asString(json['waktu_selesai']),
    );
  }
}

class LiveStatus {
  final String? currentNumber;
  final int sisaDiDepan;
  final int totalMenunggu;
  final int totalSelesai;
  final int estimasiMenit;
  final String pesan;

  const LiveStatus({
    required this.currentNumber,
    required this.sisaDiDepan,
    required this.totalMenunggu,
    required this.totalSelesai,
    required this.estimasiMenit,
    required this.pesan,
  });

  factory LiveStatus.fromData(Map<String, dynamic> data) {
    final Map<String, dynamic> live = asMap(data['live_status']);
    final Map<String, dynamic> sedang = asMap(live['sedang_dilayani']);
    return LiveStatus(
      currentNumber: sedang.isEmpty ? null : asString(sedang['antrean_nomor']),
      sisaDiDepan: asInt(live['sisa_antrean_di_depan']) ?? 0,
      totalMenunggu: asInt(live['total_menunggu_poli']) ?? 0,
      totalSelesai: asInt(live['total_selesai_poli']) ?? 0,
      estimasiMenit: asInt(live['estimasi_waktu_tunggu_menit']) ?? 0,
      pesan: asString(live['pesan']),
    );
  }
}

class QuotaInfo {
  final bool available;
  final int remaining;
  final String message;
  final String jamMulai;
  final String jamSelesai;
  final String dokterUserId;
  final String tanggal;

  const QuotaInfo({
    required this.available,
    required this.remaining,
    required this.message,
    required this.jamMulai,
    required this.jamSelesai,
    required this.dokterUserId,
    required this.tanggal,
  });

  String get jamRange => formatJamRange(jamMulai, jamSelesai);

  factory QuotaInfo.fromData(
    Map<String, dynamic> data, {
    String dokterUserId = '',
    String tanggal = '',
  }) {
    final Map<String, dynamic> jadwal = asMap(data['jadwal']);
    return QuotaInfo(
      available: asBool(data['available'] ?? data['tersedia']),
      remaining: asInt(data['remaining'] ?? data['sisa_kuota']) ?? 0,
      message: asString(data['message']),
      jamMulai: asString(jadwal['jam_mulai']),
      jamSelesai: asString(jadwal['jam_selesai']),
      dokterUserId: asString(data['dokter_user_id'], dokterUserId),
      tanggal: asString(data['tanggal'], tanggal),
    );
  }
}

class MedicalRecord {
  final Map<String, dynamic> raw;
  final int? id;
  final String tanggal;
  final String waktuPemeriksaan;
  final String poliNama;
  final String dokterNama;
  final String keluhan;
  final String diagnosa;
  final String tandaVital;
  final String tindakan;
  final String resepObat;
  final String catatanDokter;
  final String norm;

  const MedicalRecord({
    required this.raw,
    required this.id,
    required this.tanggal,
    required this.waktuPemeriksaan,
    required this.poliNama,
    required this.dokterNama,
    required this.keluhan,
    required this.diagnosa,
    required this.tandaVital,
    required this.tindakan,
    required this.resepObat,
    required this.catatanDokter,
    required this.norm,
  });

  String get tanggalFormatted => formatVisitDateTime(tanggal, waktuPemeriksaan);

  factory MedicalRecord.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> poli = asMap(json['poli']);
    final Map<String, dynamic> dokter = asMap(json['dokter']);
    final Map<String, dynamic> pasien = asMap(json['pasien']);
    return MedicalRecord(
      raw: json,
      id: asInt(json['rekam_medis_id']),
      tanggal: asString(json['tanggal']),
      waktuPemeriksaan: asString(json['waktu_pemeriksaan']),
      poliNama: asString(poli['poli_nama'], '-'),
      dokterNama: asString(dokter['nama'], '-'),
      keluhan: asString(json['keluhan']),
      diagnosa: asString(json['diagnosa']),
      tandaVital: asString(json['tanda_vital']),
      tindakan: asString(json['tindakan']),
      resepObat: asString(json['resep_obat']),
      catatanDokter: asString(json['catatan_dokter']),
      norm: asString(pasien['norm']),
    );
  }
}
