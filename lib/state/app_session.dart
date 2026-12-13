import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../api/kliniku_api.dart';
import '../services/location_service.dart';
import '../services/otp_mailer.dart';
import '../storage/local_store.dart';

/// Key penyimpanan internal sesuai SRS (SharedPreferences / localStorage / file JSON).
class StoreKeys {
  static const String authToken = 'auth_token';
  static const String userProfile = 'user_profile';
  static const String loginLatitude = 'login_latitude';
  static const String loginLongitude = 'login_longitude';
  static const String loginLocationTime = 'login_location_time';
  static const String loginLocationStatus = 'login_location_status';
}

class SavedLoginLocation {
  final double? latitude;
  final double? longitude;
  final DateTime? time;
  final String status;

  const SavedLoginLocation({
    required this.latitude,
    required this.longitude,
    required this.time,
    required this.status,
  });

  bool get hasCoordinates => latitude != null && longitude != null;

  static const SavedLoginLocation empty =
      SavedLoginLocation(latitude: null, longitude: null, time: null, status: 'Belum ada data lokasi login');
}

/// State sesi global: token JWT, profil user, dan lokasi login terakhir.
class AppSession extends ChangeNotifier {
  AppSession({LocalStore? store, KlinikuApi? api, OtpMailer? mailer, Future<LocationResult> Function()? locationProvider})
      : _store = store ?? LocalStore(),
        api = api ?? KlinikuApi(),
        mailer = mailer ?? createOtpMailer(),
        locationProvider = locationProvider ?? determinePosition;

  final LocalStore _store;
  final KlinikuApi api;
  final OtpMailer mailer;

  /// Sumber koordinat GPS (dapat diganti pada pengujian).
  final Future<LocationResult> Function() locationProvider;

  String? _token;
  Map<String, dynamic>? _user;
  SavedLoginLocation _location = SavedLoginLocation.empty;
  bool _initialized = false;

  bool get initialized => _initialized;
  bool get isLoggedIn => _token != null && _token!.isNotEmpty;
  String get token => _token ?? '';
  Map<String, dynamic>? get user => _user;
  SavedLoginLocation get loginLocation => _location;

  String get userName {
    final Map<String, dynamic>? data = _user;
    if (data == null) return 'Pasien';
    return (data['namaLengkap'] ?? data['user_nama'] ?? 'Pasien').toString();
  }

  String get userNik => (_user?['user_nik'] ?? _user?['nik'] ?? '-').toString();

  String get userEmail => (_user?['user_email'] ?? _user?['email'] ?? '-').toString();

  /// Baca sesi & lokasi dari penyimpanan internal saat aplikasi dibuka kembali.
  Future<void> restore() async {
    try {
      final String? savedToken = await _store.getString(StoreKeys.authToken);
      _token = (savedToken == null || savedToken.isEmpty) ? null : savedToken;
      api.token = _token;

      final String? savedUser = await _store.getString(StoreKeys.userProfile);
      if (savedUser != null && savedUser.isNotEmpty) {
        final dynamic decoded = jsonDecode(savedUser);
        if (decoded is Map) {
          _user = decoded.map((dynamic key, dynamic value) => MapEntry(key.toString(), value));
        }
      }

      final double? lat = double.tryParse(await _store.getString(StoreKeys.loginLatitude) ?? '');
      final double? lng = double.tryParse(await _store.getString(StoreKeys.loginLongitude) ?? '');
      final String? timeRaw = await _store.getString(StoreKeys.loginLocationTime);
      final String? status = await _store.getString(StoreKeys.loginLocationStatus);

      if (lat != null || lng != null || (status != null && status.isNotEmpty)) {
        _location = SavedLoginLocation(
          latitude: lat,
          longitude: lng,
          time: timeRaw == null ? null : DateTime.tryParse(timeRaw),
          status: (status == null || status.isEmpty) ? 'Tersimpan' : status,
        );
      }
    } catch (_) {
      // Abaikan data rusak; sesi dimulai dari awal.
    }
    _initialized = true;
    notifyListeners();
  }

  /// Simpan token JWT + profil user (dipanggil setelah login/OTP berhasil).
  Future<void> saveSession({required String token, Map<String, dynamic>? user}) async {
    _token = token;
    api.token = token;
    await _store.setString(StoreKeys.authToken, token);

    if (user != null) {
      _user = user;
      await _store.setString(StoreKeys.userProfile, jsonEncode(user));
    }
    notifyListeners();
  }

  Future<void> updateUser(Map<String, dynamic> user) async {
    _user = user;
    await _store.setString(StoreKeys.userProfile, jsonEncode(user));
    notifyListeners();
  }

  /// Ambil koordinat GPS lalu simpan permanen ke penyimpanan internal.
  /// Jika izin ditolak / GPS mati, status fallback tetap disimpan (tanpa crash).
  Future<SavedLoginLocation> captureAndSaveLocation() async {
    final LocationResult result = await locationProvider();
    await _store.setString(
      StoreKeys.loginLatitude,
      result.latitude == null ? '' : result.latitude.toString(),
    );
    await _store.setString(
      StoreKeys.loginLongitude,
      result.longitude == null ? '' : result.longitude.toString(),
    );
    await _store.setString(StoreKeys.loginLocationTime, result.time.toIso8601String());
    await _store.setString(StoreKeys.loginLocationStatus, result.status);

    _location = SavedLoginLocation(
      latitude: result.latitude,
      longitude: result.longitude,
      time: result.time,
      status: result.status,
    );
    notifyListeners();
    return _location;
  }

  /// Logout: panggil API (opsional) lalu hapus seluruh data sesi lokal.
  Future<void> logout({bool callApi = true}) async {
    if (callApi && isLoggedIn) {
      try {
        await api.logout();
      } catch (_) {
        // Token mungkin sudah kedaluwarsa; sesi lokal tetap dibersihkan.
      }
    }
    for (final String key in <String>[
      StoreKeys.authToken,
      StoreKeys.userProfile,
      StoreKeys.loginLatitude,
      StoreKeys.loginLongitude,
      StoreKeys.loginLocationTime,
      StoreKeys.loginLocationStatus,
    ]) {
      await _store.remove(key);
    }
    _token = null;
    _user = null;
    _location = SavedLoginLocation.empty;
    api.token = null;
    notifyListeners();
  }
}
