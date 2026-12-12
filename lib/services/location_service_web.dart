import 'dart:async';
import 'dart:html' as html;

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

/// Mengambil koordinat memakai Geolocation API bawaan browser (Edge/Chrome).
Future<LocationResult> determinePosition() async {
  final DateTime now = DateTime.now();
  try {
    final html.Geoposition position = await html.window.navigator.geolocation
        .getCurrentPosition(
          enableHighAccuracy: true,
          timeout: const Duration(seconds: 10),
          maximumAge: const Duration(minutes: 1),
        )
        .timeout(const Duration(seconds: 12));

    final double? lat = position.coords?.latitude?.toDouble();
    final double? lng = position.coords?.longitude?.toDouble();
    if (lat == null || lng == null) {
      return LocationResult(
        latitude: null,
        longitude: null,
        time: now,
        status: 'Koordinat lokasi tidak tersedia',
      );
    }
    return LocationResult(
      latitude: lat,
      longitude: lng,
      time: DateTime.now(),
      status: LocationResult.statusSaved,
    );
  } on html.PositionError catch (error) {
    return LocationResult(
      latitude: null,
      longitude: null,
      time: now,
      status: _statusFromErrorCode(error.code),
    );
  } catch (_) {
    return LocationResult(
      latitude: null,
      longitude: null,
      time: now,
      status: 'GPS Nonaktif / Izin Ditolak',
    );
  }
}

String _statusFromErrorCode(int? code) {
  switch (code) {
    case html.PositionError.PERMISSION_DENIED:
      return 'Izin lokasi ditolak pengguna';
    case html.PositionError.POSITION_UNAVAILABLE:
      return 'GPS Nonaktif / Lokasi tidak tersedia';
    case html.PositionError.TIMEOUT:
      return 'Waktu pengambilan lokasi habis';
    default:
      return 'GPS Nonaktif / Izin Ditolak';
  }
}
