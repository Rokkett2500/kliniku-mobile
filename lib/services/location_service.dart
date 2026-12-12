/// Layanan lokasi GPS native (tanpa package `geolocator`):
/// Geolocation API browser di web; fallback aman di platform native.
library;

export 'location_service_io.dart' if (dart.library.html) 'location_service_web.dart';
