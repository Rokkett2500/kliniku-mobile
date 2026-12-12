/// Penyimpanan internal perangkat (pengganti `shared_preferences`):
/// `localStorage` di web, file JSON di direktori sementara aplikasi pada platform native.
library;

export 'local_store_io.dart' if (dart.library.html) 'local_store_web.dart';
