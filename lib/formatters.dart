/// Utilitas format tanggal/jam Indonesia tanpa package tambahan.
library;

const List<String> _bulanPendek = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
const List<String> _bulanPanjang = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];
const List<String> _hariPanjang = ['Minggu', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu'];

String _two(int value) => value.toString().padLeft(2, '0');

/// Tanggal hari ini dalam format YYYY-MM-DD (waktu lokal).
String todayDateString([DateTime? now]) {
  final DateTime d = now ?? DateTime.now();
  return '${d.year}-${_two(d.month)}-${_two(d.day)}';
}

/// Format YYYY-MM-DD menjadi "Senin, 15 Des 2026".
String formatDateIndo(String? ymd, {bool includeDayName = true}) {
  if (ymd == null || ymd.isEmpty) return '-';
  final String datePart = ymd.length >= 10 ? ymd.substring(0, 10) : ymd;
  final List<String> parts = datePart.split('-');
  if (parts.length != 3) return ymd;
  final int? y = int.tryParse(parts[0]);
  final int? m = int.tryParse(parts[1]);
  final int? d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null || m < 1 || m > 12) return ymd;
  final DateTime date = DateTime(y, m, d);
  final String month = _bulanPendek[m - 1];
  final String base = '${_two(d)} $month $y';
  return includeDayName ? '${_hariPanjang[date.weekday % 7]}, $base' : base;
}

/// Format tanggal panjang: "15 Desember 2026".
String formatDateLong(String? ymd) {
  if (ymd == null || ymd.isEmpty) return '-';
  final List<String> parts = (ymd.length >= 10 ? ymd.substring(0, 10) : ymd).split('-');
  if (parts.length != 3) return ymd;
  final int? m = int.tryParse(parts[1]);
  if (m == null || m < 1 || m > 12) return ymd;
  return '${int.tryParse(parts[2]) ?? parts[2]} ${_bulanPanjang[m - 1]} ${parts[0]}';
}

/// Nama hari Indonesia dari tanggal YYYY-MM-DD.
String dayNameIndo(String? ymd) {
  if (ymd == null || ymd.length < 10) return '';
  final DateTime? date = DateTime.tryParse(ymd.substring(0, 10));
  if (date == null) return '';
  return _hariPanjang[date.weekday % 7];
}

/// "08:00:00" -> "08:00".
String formatTimeHm(String? time) {
  if (time == null || time.isEmpty) return '-';
  final String value = time.contains(' ') ? time.split(' ').last : time;
  return value.length >= 5 ? value.substring(0, 5) : value;
}

/// Rentang jam praktik: "08:00 - 12:00 WIB".
String formatJamRange(String? mulai, String? selesai) {
  if (mulai == null || mulai.isEmpty) return '-';
  final String start = formatTimeHm(mulai);
  final String end = selesai == null || selesai.isEmpty ? '' : formatTimeHm(selesai);
  return end.isEmpty ? '$start WIB' : '$start - $end WIB';
}

/// Format ISO-8601 (dari penyimpanan lokal) menjadi "15 Des 2026, 09:15 WIB".
String formatIsoDateTimeIndo(String? iso) {
  if (iso == null || iso.isEmpty) return '-';
  final DateTime? parsed = DateTime.tryParse(iso);
  if (parsed == null) return iso;
  final DateTime local = parsed.toLocal();
  final String date = formatDateIndo(todayDateString(local));
  return '$date, ${_two(local.hour)}:${_two(local.minute)} WIB';
}

/// Format tanggal + jam pemeriksaan dari data backend.
String formatVisitDateTime(String? tanggal, String? waktu) {
  final String date = formatDateIndo(tanggal);
  if (waktu == null || waktu.length < 16) return date;
  return "$date, ${waktu.substring(11, 16)} WIB";
}

/// NIK dimasking untuk tampilan: 1234••••••••5678.
String maskNik(String? nik) {
  if (nik == null || nik.length < 8) return nik ?? '-';
  return '${nik.substring(0, 4)}••••••••${nik.substring(nik.length - 4)}';
}

/// Format angka desimal dengan jumlah digit tetap.
String formatCoordinate(double? value, {int digits = 6}) {
  if (value == null) return '-';
  return value.toStringAsFixed(digits);
}
