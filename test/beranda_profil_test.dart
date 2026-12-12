import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kliniku_flutter/api/kliniku_api.dart';
import 'package:kliniku_flutter/app_scope.dart';
import 'package:kliniku_flutter/formatters.dart';
import 'package:kliniku_flutter/screens/home_shell.dart';
import 'package:kliniku_flutter/state/app_session.dart';
import 'package:kliniku_flutter/theme.dart';

import 'fakes.dart';

Map<String, dynamic> _user() => <String, dynamic>{
      'user_id': 'USR-PAT-001',
      'user_nama': 'Budi Santoso',
      'user_nik': '1234567890123456',
      'user_email': 'budi@example.com',
      'user_nowa': '081234567890',
      'user_role': 'pasien',
      'profile': <String, dynamic>{
        'norm': 'RM-001',
        'tgllahir': '1998-05-12',
        'alamat': 'Surakarta',
      },
    };

void _useTallPhoneSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(430, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('Beranda menampilkan antrean aktif, live status, dan lokasi login tersimpan',
      (WidgetTester tester) async {
    _useTallPhoneSurface(tester);
    final String today = todayDateString();
    final FakeApiClient client = FakeApiClient()
      ..on('GET', '/me', <String, dynamic>{'success': true, 'data': _user()})
      ..on('GET', '/antrean/saya', <String, dynamic>{
        'success': true,
        'data': <dynamic>[
          <String, dynamic>{
            'antrean_id': 12,
            'antrean_nomor': 'UM-012',
            'antrean_status': 'menunggu',
            'antrean_tanggal': today,
            'antrean_qr_code': 'KLN-QR-TEST',
            'catatan': 'Demam',
            'dokter': <String, dynamic>{'nama': 'dr. Andi', 'dokter_user_id': 'USR-DOC-001'},
            'poli': <String, dynamic>{'poli_id': 1, 'poli_nama': 'Poli Umum'},
            'jadwal': <String, dynamic>{'jam_mulai': '08:00:00', 'jam_selesai': '12:00:00'},
          },
        ],
      })
      ..on('GET', '/antrean/live/12', <String, dynamic>{
        'success': true,
        'data': <String, dynamic>{
          'live_status': <String, dynamic>{
            'sedang_dilayani': <String, dynamic>{'antrean_nomor': 'UM-009'},
            'sisa_antrean_di_depan': 3,
          },
        },
      });

    final FakeStore store = FakeStore(<String, String>{
      StoreKeys.authToken: 'jwt-token',
      StoreKeys.userProfile: jsonEncode(_user()),
      StoreKeys.loginLatitude: '-7.559482',
      StoreKeys.loginLongitude: '110.838421',
      StoreKeys.loginLocationTime: '2026-12-15T09:15:30',
      StoreKeys.loginLocationStatus: 'Tersimpan',
    });
    final AppSession session = AppSession(api: KlinikuApi(client: client), store: store);
    await session.restore();

    await tester.pumpWidget(AppScope(
      session: session,
      child: MaterialApp(theme: buildKlinikuTheme(), home: const HomeShell()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Jadwal Hari Ini'), findsOneWidget);
    expect(find.text('UM-012'), findsWidgets);
    expect(find.text('UM-009'), findsOneWidget); // sedang dipanggil
    expect(find.text('3'), findsOneWidget); // sisa antrean

    // Kartu lokasi login tersimpan (RF-M02).
    expect(find.text('Lokasi Login Terakhir'), findsOneWidget);
    expect(find.text('-7.559482'), findsOneWidget);
    expect(find.text('110.838421'), findsOneWidget);
    expect(find.text('Tersimpan'), findsWidgets);
  });

  testWidgets('Profil menampilkan data pasien dari GET /me', (WidgetTester tester) async {
    _useTallPhoneSurface(tester);
    final FakeApiClient client = FakeApiClient()
      ..on('GET', '/me', <String, dynamic>{'success': true, 'data': _user()})
      ..on('GET', '/antrean/saya', <String, dynamic>{'success': true, 'data': <dynamic>[]});

    final AppSession session = AppSession(
      api: KlinikuApi(client: client),
      store: FakeStore(<String, String>{
        StoreKeys.authToken: 'jwt-token',
        StoreKeys.userProfile: jsonEncode(_user()),
      }),
    );
    await session.restore();

    await tester.pumpWidget(AppScope(
      session: session,
      child: MaterialApp(theme: buildKlinikuTheme(), home: const HomeShell()),
    ));
    await tester.pumpAndSettle();

    // Buka tab Profil.
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();

    expect(find.text('Data Pribadi'), findsOneWidget);
    expect(find.text('1234567890123456'), findsOneWidget);
    expect(find.textContaining('RM-001'), findsWidgets);
    expect(find.text('Keluar dari Akun'), findsOneWidget);
  });
}
