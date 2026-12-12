import 'package:flutter/material.dart';

import '../theme.dart';
import 'common.dart';

/// Header atas KLINIKU (logo + avatar) yang dipakai di semua halaman pasien.
class PatientHeader extends StatelessWidget {
  final VoidCallback? onAvatarTap;

  const PatientHeader({super.key, this.onAvatarTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: KColors.border)),
      ),
      child: Row(
        children: <Widget>[
          const KlinikuLogo(height: 26),
          const SizedBox(width: 8),
          const Text(
            'KLINIKU',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 0.5),
          ),
          const Spacer(),
          InkWell(
            onTap: onAvatarTap,
            customBorder: const CircleBorder(),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: const Color(0xFFD9D9D9),
                shape: BoxShape.circle,
                border: Border.all(color: KColors.border),
              ),
              child: const Icon(Icons.person, size: 20, color: Color(0xFF9E9E9E)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Navigasi bawah 3 tab (Beranda, Riwayat, Profil) mengikuti aplikasi web.
class PatientBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const PatientBottomNav({super.key, required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final List<_NavItemData> items = <_NavItemData>[
      const _NavItemData(icon: Icons.home, label: 'Beranda'),
      const _NavItemData(icon: Icons.history, label: 'Riwayat'),
      const _NavItemData(icon: Icons.person_outline, label: 'Profil'),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFF0D9E5))),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: List<Widget>.generate(items.length, (int index) {
              final _NavItemData item = items[index];
              final bool active = index == currentIndex;
              return Expanded(
                child: InkWell(
                  onTap: () => onTap(index),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        item.icon,
                        size: 22,
                        color: active ? KColors.primary : KColors.muted,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 11,
                          color: active ? KColors.primary : KColors.muted,
                          fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _NavItemData {
  final IconData icon;
  final String label;

  const _NavItemData({required this.icon, required this.label});
}
