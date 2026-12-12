import 'package:flutter/material.dart';

import 'state/app_session.dart';

/// Membuat AppSession tersedia untuk seluruh widget di bawah MaterialApp.
class AppScope extends InheritedNotifier<AppSession> {
  const AppScope({super.key, required AppSession session, required super.child})
      : super(notifier: session);

  static AppSession of(BuildContext context) {
    final AppScope? scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope tidak ditemukan pada widget tree.');
    return scope!.notifier!;
  }

  /// Akses tanpa ikut rebuild ketika sesi berubah.
  static AppSession read(BuildContext context) {
    final AppScope? scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope tidak ditemukan pada widget tree.');
    return scope!.notifier!;
  }
}
