import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/patient_scaffold.dart';
import 'beranda_screen.dart';
import 'profil_screen.dart';
import 'riwayat_screen.dart';

/// Kerangka utama setelah login: header + 3 tab (Beranda, Riwayat, Profil).
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  void _selectTab(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KColors.background,
      body: Column(
        children: <Widget>[
          SafeArea(
            bottom: false,
            child: PatientHeader(onAvatarTap: () => _selectTab(2)),
          ),
          Expanded(
            child: IndexedStack(
              index: _index,
              children: <Widget>[
                BerandaScreen(onOpenHistory: () => _selectTab(1)),
                const RiwayatScreen(),
                const ProfilScreen(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: PatientBottomNav(currentIndex: _index, onTap: _selectTab),
    );
  }
}
