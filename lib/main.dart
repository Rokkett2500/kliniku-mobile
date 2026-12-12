import 'package:flutter/material.dart';

import 'app_scope.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'state/app_session.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final AppSession session = AppSession();
  await session.restore();
  runApp(KlinikuApp(session: session));
}

class KlinikuApp extends StatelessWidget {
  const KlinikuApp({super.key, required this.session});

  final AppSession session;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      session: session,
      child: MaterialApp(
        title: 'KLINIKU Mobile',
        debugShowCheckedModeBanner: false,
        theme: buildKlinikuTheme(),
        home: session.isLoggedIn ? const HomeShell() : const LoginScreen(),
      ),
    );
  }
}
