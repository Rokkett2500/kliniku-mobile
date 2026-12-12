# KLINIKU Mobile (Flutter)

Aplikasi mobile pasien KLINIKU: reservasi janji temu, antrean realtime, riwayat rekam medis,
dan profil pasien, terhubung ke REST API BackEnd KLINIKU.

Proyek UAS Mata Kuliah Aplikasi Mobile - D3 Teknik Informatika, Sekolah Vokasi UNS.

## Base URL API

```
https://kliniku-production.up.railway.app/api
```

Diatur pada `lib/api/kliniku_api.dart` (`KlinikuApi.baseUrl`).

## Menjalankan

```bash
flutter pub get
flutter run -d edge        # target web (Microsoft Edge) - direkomendasikan untuk demo
flutter run -d <device>    # Android/desktop bila perangkat tersedia
```

> Catatan: aplikasi ini **tidak memakai package pihak ketiga** (tanpa `http`,
> `shared_preferences`, `geolocator`, `syncfusion_flutter_maps`, dll.). Semua kebutuhan
> diimplementasikan memakai SDK Flutter/Dart dan API bawaan platform.

## Fitur (sesuai SRS)

| Kode | Fitur | Implementasi |
| --- | --- | --- |
| RF-M01 | Registrasi & Login + OTP email + simpan lokasi login | `screens/login_screen.dart`, `otp_screen.dart`, `register_screen.dart`; kode OTP 6 digit dibuat aplikasi, dikirim via SMTP, lalu diverifikasi backend |
| RF-M02 | Tampilan lokasi login tersimpan + peta OpenStreetMap | `widgets/login_location_card.dart`, `widgets/osm_map_view.dart` |
| RF-M03 | Booking, reschedule, pembatalan, E-Tiket QR | `screens/booking_screen.dart`, `beranda_screen.dart`; QR asli digambar oleh encoder QR buatan sendiri (`widgets/qr/`) |
| RF-M04 | Live queue tracker | Kartu "Jadwal Hari Ini" di Beranda (auto-refresh 15 detik) |
| RF-M05 | Riwayat rekam medis (read-only) | `screens/riwayat_screen.dart` |
| RF-M06 | Profil & ganti kata sandi | `screens/profil_screen.dart` |
| RF-M07 | Logout & pembersihan sesi lokal | Tombol keluar di Profil |
| Tambahan | Reset kata sandi via OTP email | `screens/forgot_password_screen.dart`, `otp_screen.dart`, `reset_password_screen.dart` |

## Alur OTP (dibuat klien)

Backend tidak mengirim email, sehingga aplikasi yang mengirim OTP:

1. Login: NIK + sandi + reCAPTCHA -> aplikasi membuat kode OTP 6 digit -> `POST /login` dengan `otp_code` -> backend menyimpan OTP dan mengembalikan `otp_session_id` + alamat email.
2. Aplikasi mengirim kode OTP ke email pengguna (SMTP di perangkat native, relay/`mailto` di web).
3. Pengguna memasukkan kode -> `POST /verify-otp` -> token JWT disimpan di penyimpanan internal.
4. Reset sandi: NIK + email + reCAPTCHA -> `POST /forgot-password` dengan `otp_code` -> OTP dikirim -> `POST /verify-otp` -> `POST /reset-password`.
5. Kirim ulang dari layar OTP: kode baru dibuat -> `POST /resend-otp` -> email baru dikirim.

> Catatan: kode dibuat di perangkat sehingga ini OTP demo ("flawed OTP"), bukan jaminan keamanan sebenarnya.

### Konfigurasi email (build configuration, bukan hardcoded)

Native (Android/Windows/macOS/Linux/iOS) - SMTP langsung dari aplikasi:

```bash
flutter run -d windows \
  --dart-define=SMTP_HOST=smtp.gmail.com \
  --dart-define=SMTP_PORT=465 \
  --dart-define=SMTP_USERNAME=akun@gmail.com \
  --dart-define=SMTP_PASSWORD=app-password \
  --dart-define=SMTP_FROM_EMAIL=akun@gmail.com
```

Web (Edge) - browser tidak bisa membuka koneksi SMTP. Untuk pengiriman otomatis,
jalankan relay lokal `tool/mail_relay.dart` (HTTP -> SMTP) lalu arahkan app:

```bash
# Terminal 1 (kredensial hanya dari environment, tidak disimpan di kode)
$env:SMTP_USERNAME="akun@gmail.com"; $env:SMTP_PASSWORD="app-password"; $env:SMTP_FROM_EMAIL="akun@gmail.com"
dart run tool/mail_relay.dart

# Terminal 2
flutter run -d edge --dart-define=EMAIL_RELAY_URL=http://127.0.0.1:2525/send
```

Tanpa relay, aplikasi web membuka jendela tulis email (`mailto`) berisi kode OTP.

## Penyimpanan internal perangkat

Sesuai SRS, data sesi disimpan permanen di penyimpanan internal perangkat:

| Key | Isi |
| --- | --- |
| `auth_token` | Token JWT hasil verifikasi OTP |
| `user_profile` | Cache profil user (JSON) |
| `login_latitude` | Latitude GPS saat login berhasil |
| `login_longitude` | Longitude GPS saat login berhasil |
| `login_location_time` | Waktu pencatatan lokasi (ISO-8601) |
| `login_location_status` | `Tersimpan` atau status fallback (izin ditolak / GPS mati) |

Implementasi:
- **Web**: `window.localStorage` (`lib/storage/local_store_web.dart`).
- **Android/desktop**: file JSON di direktori sementara aplikasi (`lib/storage/local_store_io.dart`).

## Catatan teknologi tanpa dependency eksternal

- **HTTP**: `HttpClient` (`dart:io`) di perangkat; `XMLHttpRequest` (`dart:html`) di web.
- **GPS**: Geolocation API browser di web (`navigator.geolocation`). Di platform native
  tanpa plugin GPS, aplikasi menampilkan status fallback dengan tombol coba ulang
  (sesuai RNF-M03) alih-alih crash.
- **Peta**: tile OpenStreetMap (`https://tile.openstreetmap.org/{z}/{x}/{y}.png`) disusun
  manual dengan `Image.network` + gestur geser/zoom.
- **QR Code**: encoder QR murni Dart (byte mode, EC level M, versi 1-6) yang telah
  diverifikasi terhadap implementasi referensi.
- **reCAPTCHA**: di web memakai widget resmi Google melalui `HtmlElementView`;
  di platform native disediakan input token manual untuk pengujian.

## Struktur proyek

```
lib/
  main.dart                # entry point + AppScope
  theme.dart               # palet & tema Material 3
  models.dart              # model data API
  formatters.dart          # format tanggal/jam Indonesia
  api/                     # klien HTTP native + endpoint KlinikuApi
  storage/                 # penyimpanan internal perangkat
  services/                # layanan lokasi GPS
  state/app_session.dart   # sesi JWT + lokasi login
  screens/                 # halaman aplikasi
  widgets/                 # komponen bersama, peta OSM, QR, reCAPTCHA
```

## Troubleshooting

- **Login terasa lama / timeout**: endpoint `/login`, `/verify-otp`, dan `/resend-otp` memicu
  pengiriman email OTP melalui SMTP sehingga bisa lambat. Aplikasi memberi batas waktu
  120 detik untuk endpoint tersebut (30 detik untuk endpoint lain). Jika tetap timeout,
  periksa koneksi internet dan log server; kode OTP bisa saja sudah terkirim ke email.
- **reCAPTCHA "invalid site key"**: pastikan site key pada
  `lib/widgets/recaptcha/recaptcha_box_web.dart` sama dengan site key resmi frontend
  (`VITE_RECAPTCHA_SITE_KEY`), dan domain aplikasi terdaftar di konsol reCAPTCHA.
- **Lokasi tidak tersimpan**: izin lokasi browser harus diizinkan. Jika ditolak, aplikasi
  tetap login dan menyimpan status fallback (sesuai RNF-M03) beserta tombol coba ulang.

## Alur login + penyimpanan lokasi (UC-M01)

1. Pasien mengisi NIK (16 digit) + kata sandi, mencentang reCAPTCHA, lalu `POST /login`.
2. BackEnd mengirim OTP 6 digit ke email; aplikasi membuka halaman OTP.
3. `POST /verify-otp` mengembalikan token JWT + data user.
4. Aplikasi meminta izin lokasi, mengambil koordinat, lalu menyimpan token, profil, dan
   data lokasi ke penyimpanan internal perangkat.
5. Jika izin ditolak / GPS mati, login tetap berhasil dan status fallback yang disimpan.
