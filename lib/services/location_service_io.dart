/// Hasil pengambilan koordinat GPS saat login.
class LocationResult {
  final double? latitude;
  final double? longitude;
  final DateTime time;
  final String status;

  const LocationResult({
    required this.latitude,
    required this.longitude,
    required this.time,
    required this.status,
  });

  bool get hasCoordinates => latitude != null && longitude != null;

  static const String statusSaved = 'Tersimpan';
}

/// Pada platform non-web tanpa plugin GPS, aplikasi tetap berjalan dengan
/// status fallback (sesuai RNF-M03) alih-alih crash.
Future<LocationResult> determinePosition() async {
  return LocationResult(
    latitude: null,
    longitude: null,
    time: DateTime.now(),
    status: 'GPS tidak tersedia pada platform ini (jalankan di web/Edge untuk mengambil lokasi)',
  );
}
