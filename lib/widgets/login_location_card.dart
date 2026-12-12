import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../formatters.dart';
import '../theme.dart';
import 'common.dart';
import 'osm_map_view.dart';

/// Kartu "Lokasi Login Terakhir": menampilkan koordinat & waktu yang tersimpan
/// di penyimpanan internal perangkat, lengkap dengan pratinjau peta.
class LoginLocationCard extends StatefulWidget {
  final bool showMap;

  const LoginLocationCard({super.key, this.showMap = true});

  @override
  State<LoginLocationCard> createState() => _LoginLocationCardState();
}

class _LoginLocationCardState extends State<LoginLocationCard> {
  bool _refreshing = false;

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      final location = await AppScope.read(context).captureAndSaveLocation();
      if (!mounted) return;
      showAppToast(
        context,
        location.hasCoordinates ? 'Lokasi login berhasil diperbarui.' : 'Lokasi tidak dapat diambil: ${location.status}',
        success: location.hasCoordinates,
      );
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final location = session.loginLocation;
    final bool saved = location.hasCoordinates;

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: KColors.accent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.my_location, color: KColors.primary, size: 21),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Lokasi Login Terakhir',
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Tersimpan di penyimpanan internal perangkat',
                      style: TextStyle(fontSize: 11, color: KColors.muted, height: 1.3),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: saved ? KColors.successBg : const Color(0xFFFFF3E0),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: saved ? KColors.successBorder : const Color(0xFFFFCC80),
                  ),
                ),
                child: Text(
                  saved ? 'Tersimpan' : 'Fallback',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: saved ? KColors.success : const Color(0xFFB26A00),
                  ),
                ),
              ),
            ],
          ),
          if (widget.showMap) ...<Widget>[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: saved
                  ? OsmMapView(
                      latitude: location.latitude!,
                      longitude: location.longitude!,
                      height: 140,
                      interactive: false,
                    )
                  : Container(
                      height: 120,
                      alignment: Alignment.center,
                      color: const Color(0xFFF6EBF0),
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(Icons.location_off_outlined, color: KColors.muted, size: 26),
                          SizedBox(height: 6),
                          Text(
                            'Koordinat lokasi belum tersedia',
                            style: TextStyle(fontSize: 11.5, color: KColors.muted),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: _CoordinateBox(
                  label: 'Latitude',
                  value: formatCoordinate(location.latitude),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _CoordinateBox(
                  label: 'Longitude',
                  value: formatCoordinate(location.longitude),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _MetaRow(
            icon: Icons.schedule,
            label: 'Waktu login',
            value: formatIsoDateTimeIndo(location.time?.toIso8601String()),
          ),
          const SizedBox(height: 4),
          _MetaRow(
            icon: saved ? Icons.check_circle_outline : Icons.warning_amber_outlined,
            label: 'Status izin',
            value: location.status,
            valueColor: saved ? KColors.success : const Color(0xFFB26A00),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: SecondaryButton(
                  label: _refreshing ? 'Mengambil...' : 'Perbarui Lokasi',
                  icon: Icons.refresh,
                  onPressed: _refreshing ? null : _refresh,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SecondaryButton(
                  label: 'Lihat Peta',
                  icon: Icons.map_outlined,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const _LocationMapPage()),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CoordinateBox extends StatelessWidget {
  final String label;
  final String value;

  const _CoordinateBox({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFDEEF4),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: KColors.muted)),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, fontFamily: 'monospace'),
          ),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _MetaRow({required this.icon, required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 13, color: KColors.muted),
        const SizedBox(width: 5),
        SizedBox(
          width: 78,
          child: Text(label, style: const TextStyle(fontSize: 11.5, color: KColors.muted)),
        ),
        Expanded(
          child: Text(
            value.isEmpty ? '-' : value,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: valueColor ?? KColors.text,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}

/// Halaman peta penuh lokasi login tersimpan.
class _LocationMapPage extends StatelessWidget {
  const _LocationMapPage();

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final location = session.loginLocation;
    final double lat = location.latitude ?? -7.559482;
    final double lng = location.longitude ?? 110.838421;

    return Scaffold(
      backgroundColor: KColors.background,
      appBar: AppBar(
        title: const Text('Lokasi Login', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: OsmMapView(latitude: lat, longitude: lng, height: 320),
          ),
          const SizedBox(height: 16),
          const LoginLocationCard(showMap: false),
        ],
      ),
    );
  }
}
