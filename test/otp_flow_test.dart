import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kliniku_flutter/api/kliniku_api.dart';
import 'package:kliniku_flutter/app_scope.dart';
import 'package:kliniku_flutter/screens/login_screen.dart';
import 'package:kliniku_flutter/screens/otp_screen.dart';
import 'package:kliniku_flutter/screens/reset_password_screen.dart';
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

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(430, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Widget _otpScreen({OtpPurpose purpose = OtpPurpose.login, String notice = ''}) {
  return OtpScreen(
    purpose: purpose,
    otpSessionId: 'SESS-1',
    maskedEmail: 'budi****@gmail.com',
    recipientEmail: 'budi.santoso@gmail.com',
    initialNotice: notice,
  );
}

Future<void> _enterCode(WidgetTester tester, String code) async {
  final Finder boxes = find.byType(TextField);
  for (int i = 0; i < code.length; i++) {
    await tester.enterText(boxes.at(i), code[i]);
  }
}

void main() {
  testWidgets('Kode OTP salah menampilkan pesan dan sisa percobaan', (WidgetTester tester) async {
    _tall(tester);
    final FakeApiClient client = FakeApiClient()
      ..on('POST', '/verify-otp', <String, dynamic>{
        'success': false,
        'status': 'invalid_code',
        'attempts_left': 4,
        'message': 'Kode OTP salah.',
      }, status: 422);
    final AppSession session = AppSession(api: KlinikuApi(client: client), store: FakeStore(), mailer: FakeMailer());

    await tester.pumpWidget(_wrap(session, _otpScreen()));
    await tester.pumpAndSettle();
    await _enterCode(tester, '123456');
    await tester.tap(find.text('Verifikasi Sekarang'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Kode OTP salah.'), findsOneWidget);
    expect(find.textContaining('Sisa percobaan: 4'), findsOneWidget);
  });

  testWidgets('Kode OTP kedaluwarsa (410) menampilkan pesan kedaluwarsa', (WidgetTester tester) async {
    _tall(tester);
    final FakeApiClient client = FakeApiClient()
      ..on('POST', '/verify-otp', <String, dynamic>{
        'success': false,
        'status': 'expired',
        'message': 'Sesi OTP telah kedaluwarsa.',
      }, status: 410);
    final AppSession session = AppSession(api: KlinikuApi(client: client), store: FakeStore(), mailer: FakeMailer());

    await tester.pumpWidget(_wrap(session, _otpScreen()));
    await tester.pumpAndSettle();
    await _enterCode(tester, '123456');
    await tester.tap(find.text('Verifikasi Sekarang'));
    await tester.pumpAndSettle();

    expect(find.textContaining('kedaluwarsa'), findsWidgets);
  });

  testWidgets('Sesi OTP terkunci setelah 5x salah', (WidgetTester tester) async {
    _tall(tester);
    final FakeApiClient client = FakeApiClient()
      ..on('POST', '/verify-otp', <String, dynamic>{
        'success': false,
        'status': 'locked',
        'message': 'Terlalu banyak percobaan.',
      }, status: 422);
    final AppSession session = AppSession(api: KlinikuApi(client: client), store: FakeStore(), mailer: FakeMailer());

    await tester.pumpWidget(_wrap(session, _otpScreen()));
    await tester.pumpAndSettle();
    await _enterCode(tester, '123456');
    await tester.tap(find.text('Verifikasi Sekarang'));
    await tester.pumpAndSettle();

    expect(find.textContaining('dikunci'), findsOneWidget);
  });

  testWidgets('Kirim ulang membuat kode baru, menyimpannya ke backend, dan mengirim email',
      (WidgetTester tester) async {
    _tall(tester);
    final FakeApiClient client = FakeApiClient()
      ..on('POST', '/resend-otp', <String, dynamic>{
        'success': true,
        'message': 'Kode OTP baru tersimpan.',
        'data': <String, dynamic>{
          'otp_session_id': 'SESS-1',
          'masked_email': 'budi****@gmail.com',
          'expires_in': 300,
        },
      });
    final FakeMailer mailer = FakeMailer();
    final AppSession session = AppSession(api: KlinikuApi(client: client), store: FakeStore(), mailer: mailer);

    await tester.pumpWidget(_wrap(session, _otpScreen()));
    await tester.pumpAndSettle();

    // Tunggu cooldown kirim ulang (45 detik).
    await tester.pump(const Duration(seconds: 46));
    expect(find.text('Kirim Ulang'), findsOneWidget);

    await tester.tap(find.text('Kirim Ulang'));
    await tester.pumpAndSettle();

    expect(mailer.sent, hasLength(1));
    expect(mailer.sent.first.code, matches(RegExp(r'^\d{6}$')));
    expect(client.calls, contains('POST /resend-otp'));
  });

  testWidgets('Reset sandi: verifikasi OTP lalu simpan kata sandi baru', (WidgetTester tester) async {
    _tall(tester);
    final FakeApiClient client = FakeApiClient()
      ..on('POST', '/verify-otp', <String, dynamic>{
        'success': true,
        'message': 'Verifikasi OTP berhasil.',
        'data': <String, dynamic>{
          'status': 'verified',
          'reset_session_id': 'rst_123',
          'reset_token': 'token-abc',
          'expires_in': 600,
        },
      })
      ..on('POST', '/reset-password', <String, dynamic>{
        'success': true,
        'message': 'Kata sandi berhasil direset.',
      });
    final AppSession session = AppSession(api: KlinikuApi(client: client), store: FakeStore(), mailer: FakeMailer());

    await tester.pumpWidget(_wrap(session, _otpScreen(purpose: OtpPurpose.passwordReset)));
    await tester.pumpAndSettle();
    await _enterCode(tester, '654321');
    await tester.tap(find.text('Verifikasi Sekarang'));
    await tester.pumpAndSettle();

    expect(find.byType(ResetPasswordScreen), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'PasswordBaru123!');
    await tester.enterText(find.byType(TextField).at(1), 'PasswordBaru123!');
    await tester.tap(find.text('Simpan Kata Sandi'));
    await tester.pumpAndSettle();

    expect(find.text('Kata Sandi Berhasil Direset!'), findsOneWidget);

    await tester.tap(find.text('Masuk ke Halaman Login'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
