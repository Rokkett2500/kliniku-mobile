import 'dart:async';

import 'package:geolocator/geolocator.dart';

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

/// Mengambil koordinat GPS perangkat memakai geolocator (Android/iOS/web).
///
/// Tidak pernah melempar exception: kegagalan (GPS mati, izin ditolak, timeout)
/// dikembalikan sebagai status fallback agar proses login tetap berjalan
/// (RNF-M03).
Future<LocationResult> determinePosition() async {
  final DateTime now = DateTime.now();

  try {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return LocationResult(
        latitude: null,
        longitude: null,
        time: now,
        status: 'GPS Nonaktif / Layanan lokasi dimatikan',
      );
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      return LocationResult(
        latitude: null,
        longitude: null,
        time: now,
        status: 'Izin lokasi ditolak pengguna',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      return LocationResult(
        latitude: null,
        longitude: null,
        time: now,
        status: 'Izin lokasi ditolak permanen - aktifkan dari pengaturan aplikasi',
      );
    }

    final Position position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 12),
      ),
    );

    return LocationResult(
      latitude: position.latitude,
      longitude: position.longitude,
      time: DateTime.now(),
      status: LocationResult.statusSaved,
    );
  } on TimeoutException {
    return LocationResult(
      latitude: null,
      longitude: null,
      time: now,
      status: 'Waktu pengambilan lokasi habis',
    );
  } catch (error) {
    return LocationResult(
      latitude: null,
      longitude: null,
      time: now,
      status: 'GPS tidak tersedia: $error',
    );
  }
}
