import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kliniku_flutter/api/kliniku_api.dart';
import 'package:kliniku_flutter/app_scope.dart';
import 'package:kliniku_flutter/screens/login_screen.dart';
import 'package:kliniku_flutter/screens/otp_screen.dart';
import 'package:kliniku_flutter/screens/recaptcha_screen.dart';
import 'package:kliniku_flutter/services/otp_mailer.dart';
import 'package:kliniku_flutter/state/app_session.dart';
import 'package:kliniku_flutter/theme.dart';

import 'fakes.dart';

Widget _wrap(AppSession session, Widget child) {
  return AppScope(
    session: session,
    child: MaterialApp(theme: buildKlinikuTheme(), home: child),
  );
}

AppSession _session(FakeApiClient client, {FakeMailer? mailer, FakeStore? store}) {
  return AppSession(
    api: KlinikuApi(client: client),
    store: store ?? FakeStore(),
    mailer: mailer ?? FakeMailer(),
    locationProvider: fakeLocationProvider,
  );
}

void _useTallPhoneSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(430, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('Halaman login menampilkan form dan validasi NIK', (WidgetTester tester) async {
    _useTallPhoneSurface(tester);
    final AppSession session = _session(FakeApiClient());
    await tester.pumpWidget(_wrap(session, const LoginScreen()));

    expect(find.text('Selamat Datang Kembali'), findsOneWidget);
    expect(find.text('Masukkan 16 digit NIK Anda'), findsOneWidget);
    expect(find.text('Masukkan kata sandi Anda'), findsOneWidget);

    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    expect(find.textContaining('NIK dan kata sandi wajib diisi'), findsOneWidget);
  });

  testWidgets('Login membuat OTP, mengirim email, dan membuka halaman OTP',
      (WidgetTester tester) async {
    _useTallPhoneSurface(tester);
    final FakeApiClient client = FakeApiClient()
      ..on('POST', '/login', <String, dynamic>{
        'success': true,
        'step': 'otp_verification',
        'data': <String, dynamic>{
          'otp_session_id': 'SESS-123',
          'masked_email': 'budi****@gmail.com',
          'email': 'budi.santoso@gmail.com',
          'expires_in': 300,
        },
      });
    final FakeMailer mailer = FakeMailer();
    final AppSession session = _session(client, mailer: mailer);

    await tester.pumpWidget(_wrap(session, const LoginScreen()));

    await tester.enterText(find.byType(TextField).at(0), '1234567890123456');
    await tester.enterText(find.byType(TextField).at(1), 'password123');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    // Halaman redirect verifikasi reCAPTCHA (fallback native: input token manual).
    expect(find.byType(RecaptchaScreen), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'dummy-recaptcha-token');
    await tester.pump();
    await tester.tap(find.text('Lanjutkan'));
    await tester.pumpAndSettle();

    expect(find.byType(OtpScreen), findsOneWidget);
    expect(find.textContaining('budi****@gmail.com'), findsOneWidget);

    // OTP dikirim ke backend dan ke email pengguna.
    final Map<String, dynamic> loginBody = jsonDecode(client.requestBodies.last) as Map<String, dynamic>;
    expect(loginBody['otp_code'], matches(RegExp(r'^\d{6}$')));
    expect(mailer.sent, hasLength(1));
    expect(mailer.sent.first.to, 'budi.santoso@gmail.com');
    expect(mailer.sent.first.code, loginBody['otp_code']);
  });

  testWidgets('Verifikasi OTP login menyimpan token & lokasi lalu masuk Beranda',
      (WidgetTester tester) async {
    _useTallPhoneSurface(tester);
    final FakeApiClient client = FakeApiClient()
      ..on('POST', '/verify-otp', <String, dynamic>{
        'success': true,
        'data': <String, dynamic>{
          'status': 'verified',
          'authorization': <String, dynamic>{'token': 'jwt-token-abc'},
          'user': <String, dynamic>{
            'user_id': 'USR-PAS-001',
            'user_nama': 'Budi Santoso',
            'user_nik': '1234567890123456',
            'user_role': 'pasien',
          },
        },
      })
      ..on('GET', '/me', <String, dynamic>{
        'success': true,
        'data': <String, dynamic>{
          'user_id': 'USR-PAS-001',
          'user_nama': 'Budi Santoso',
          'user_nik': '1234567890123456',
          'user_role': 'pasien',
          'profile': <String, dynamic>{'norm': 'RM-001'},
        },
      })
      ..on('GET', '/antrean/saya', <String, dynamic>{'success': true, 'data': <dynamic>[]});

    final FakeStore store = FakeStore();
    final AppSession session = _session(client, store: store);

    await tester.pumpWidget(_wrap(
      session,
      const OtpScreen(
        purpose: OtpPurpose.login,
        otpSessionId: 'SESS-123',
        maskedEmail: 'budi****@gmail.com',
        recipientEmail: 'budi.santoso@gmail.com',
      ),
    ));
    await tester.pumpAndSettle();

    final Finder boxes = find.byType(TextField);
    expect(boxes, findsNWidgets(6));
    for (int i = 0; i < 6; i++) {
      await tester.enterText(boxes.at(i), '${i + 1}');
    }
    await tester.tap(find.text('Verifikasi Sekarang'));
    await tester.pumpAndSettle();

    // Sesi tersimpan lengkap dengan data lokasi login di penyimpanan internal.
    expect(store.data[StoreKeys.authToken], 'jwt-token-abc');
    expect(store.data.containsKey(StoreKeys.loginLocationStatus), isTrue);
    expect(store.data.containsKey(StoreKeys.loginLocationTime), isTrue);

    // Berhasil masuk ke Beranda.
    expect(find.text('Jadwal Hari Ini'), findsOneWidget);
    expect(find.textContaining('Halo, Budi Santoso'), findsOneWidget);
  });
}
