import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kliniku_flutter/api/kliniku_api.dart';
import 'package:kliniku_flutter/app_scope.dart';
import 'package:kliniku_flutter/screens/booking_screen.dart';
import 'package:kliniku_flutter/state/app_session.dart';
import 'package:kliniku_flutter/theme.dart';

import 'fakes.dart';

void main() {
  testWidgets('Alur booking: pilih poli/dokter/tanggal lalu simpan dan tampilkan E-Tiket',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final FakeApiClient client = FakeApiClient()
      ..on('GET', '/me', <String, dynamic>{
        'success': true,
        'data': <String, dynamic>{'user_nama': 'Budi Santoso', 'user_role': 'pasien'},
      })
      ..on('GET', '/polis', <String, dynamic>{
        'success': true,
        'data': <dynamic>[
          <String, dynamic>{'poli_id': 1, 'poli_nama': 'Poli Umum'},
          <String, dynamic>{'poli_id': 4, 'poli_nama': 'Poli Gigi & Mulut'},
        ],
      })
      ..on('GET', '/booking/dokter', <String, dynamic>{
        'status': 'success',
        'data': <dynamic>[
          <String, dynamic>{
            'dokter_user_id': 'USR-DOC-001',
            'nama': 'dr. Andi Pratama, Sp.PD',
            'spesialisasi': 'Penyakit Dalam',
            'sip': '503/SIP.01/DKS/2023',
            'kuota_harian': 25,
            'poli': <String, dynamic>{'poli_id': 1, 'poli_nama': 'Poli Umum'},
            'jadwal': <dynamic>[
              <String, dynamic>{
                'jadwal_id': 2,
                'hari_angka': 2,
                'hari_nama': 'Selasa',
                'jam_mulai': '08:00:00',
                'jam_selesai': '12:00:00',
                'kuota': 25,
                'status': 'aktif',
              },
            ],
          },
        ],
      })
      ..on('POST', '/booking/cek-kuota', <String, dynamic>{
        'success': true,
        'data': <String, dynamic>{
          'available': true,
          'remaining': 3,
          'jadwal': <String, dynamic>{'jam_mulai': '08:00:00', 'jam_selesai': '12:00:00'},
        },
      })
      ..on('POST', '/booking', <String, dynamic>{
        'success': true,
        'data': <String, dynamic>{
          'antrean_id': 10,
          'antrean_nomor': 'UM-010',
          'antrean_qr_code': 'KLN-QR-ABC123',
          'antrean_tanggal': '2026-12-15',
          'catatan': 'Nyeri lambung',
          'poli': <String, dynamic>{'poli_id': 1, 'poli_nama': 'Poli Umum'},
          'dokter': <String, dynamic>{'nama': 'dr. Andi Pratama, Sp.PD'},
          'jadwal': <String, dynamic>{'jam_mulai': '08:00:00', 'jam_selesai': '12:00:00'},
        },
      });

    final AppSession session = AppSession(api: KlinikuApi(client: client), store: FakeStore());

    await tester.pumpWidget(AppScope(
      session: session,
      child: MaterialApp(theme: buildKlinikuTheme(), home: const BookingScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Pesan Janji Temu'), findsOneWidget);

    // Pilih poli.
    await tester.tap(find.text('Pilih poli tujuan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Poli Umum').last);
    await tester.pumpAndSettle();

    // Pilih dokter.
    await tester.tap(find.text('Pilih dokter tujuan'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('dr. Andi Pratama').last);
    await tester.pumpAndSettle();

    // Pilih tanggal (default tanggal minimum yang diizinkan).
    await tester.tap(find.text('Pilih tanggal kunjungan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    // Isi keluhan.
    await tester.enterText(find.byType(TextField).first, 'Nyeri lambung sejak 3 hari');
    await tester.pump();

    await tester.tap(find.text('Konfirmasi Booking'));
    await tester.pumpAndSettle();

    expect(find.text('Konfirmasi Janji Temu'), findsOneWidget);

    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(find.text('Booking Berhasil!'), findsOneWidget);
    expect(find.text('UM-010'), findsWidgets);
  });
}
