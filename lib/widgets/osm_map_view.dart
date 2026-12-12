import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Peta OpenStreetMap sederhana tanpa package eksternal:
/// menyusun tile gambar OSM (https://tile.openstreetmap.org/{z}/{x}/{y}.png)
/// dengan dukungan geser (pan) dan tombol zoom.
class OsmMapView extends StatefulWidget {
  final double latitude;
  final double longitude;
  final double height;
  final bool interactive;
  final int initialZoom;
  final bool showAttribution;

  const OsmMapView({
    super.key,
    required this.latitude,
    required this.longitude,
    this.height = 160,
    this.interactive = true,
    this.initialZoom = 16,
    this.showAttribution = true,
  });

  @override
  State<OsmMapView> createState() => _OsmMapViewState();
}

class _OsmMapViewState extends State<OsmMapView> {
  static const double _tileSize = 256;

  late double _latitude;
  late double _longitude;
  late int _zoom;
  late double _centerX;
  late double _centerY;

  @override
  void initState() {
    super.initState();
    _latitude = widget.latitude;
    _longitude = widget.longitude;
    _zoom = widget.initialZoom.clamp(2, 19);
    _syncCenter();
  }

  @override
  void didUpdateWidget(covariant OsmMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.latitude != widget.latitude || oldWidget.longitude != widget.longitude) {
      _latitude = widget.latitude;
      _longitude = widget.longitude;
      _syncCenter();
    }
  }

  double get _scale => math.pow(2, _zoom).toDouble();

  void _syncCenter() {
    _centerX = (_longitude + 180) / 360 * _scale;
    final double rad = _latitude * math.pi / 180;
    _centerY = (1 - math.log(math.tan(rad) + 1 / math.cos(rad)) / math.pi) / 2 * _scale;
  }

  void _updateFromCenter() {
    _longitude = _centerX / _scale * 360 - 180;
    final double n = math.pi - 2 * math.pi * _centerY / _scale;
    _latitude = 180 / math.pi * math.atan(0.5 * (math.exp(n) - math.exp(-n)));
  }

  void _onPanUpdate(DragUpdateDetails details) {
    setState(() {
      _centerX = (_centerX - details.delta.dx / _tileSize).clamp(0.0, _scale);
      _centerY = (_centerY - details.delta.dy / _tileSize).clamp(0.0, _scale);
      _updateFromCenter();
    });
  }

  void _changeZoom(int delta) {
    final int next = (_zoom + delta).clamp(2, 19);
    if (next == _zoom) return;
    setState(() {
      _zoom = next;
      _syncCenter();
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: ClipRect(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double width = constraints.maxWidth;
            final double height = constraints.maxHeight;
            final List<Widget> layers = <Widget>[];

            final int minTileX = (_centerX - width / 2 / _tileSize).floor();
            final int maxTileX = (_centerX + width / 2 / _tileSize).ceil();
            final int minTileY = (_centerY - height / 2 / _tileSize).floor();
            final int maxTileY = (_centerY + height / 2 / _tileSize).ceil();
            final int maxIndex = (1 << _zoom) - 1;

            for (int ty = minTileY; ty <= maxTileY; ty++) {
              if (ty < 0 || ty > maxIndex) continue;
              for (int tx = minTileX; tx <= maxTileX; tx++) {
                final int wrappedX = tx % (maxIndex + 1) < 0 ? tx % (maxIndex + 1) + maxIndex + 1 : tx % (maxIndex + 1);
                layers.add(Positioned(
                  left: (tx - _centerX) * _tileSize + width / 2,
                  top: (ty - _centerY) * _tileSize + height / 2,
                  width: _tileSize,
                  height: _tileSize,
                  child: Image.network(
                    'https://tile.openstreetmap.org/$_zoom/$wrappedX/$ty.png',
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (BuildContext context, Object error, StackTrace? stackTrace) =>
                        Container(color: const Color(0xFFEDE4E9)),
                  ),
                ));
              }
            }

            // Penanda lokasi di tengah peta.
            layers.add(Center(
              child: Transform.translate(
                offset: const Offset(0, -22),
                child: const Icon(Icons.location_on, size: 44, color: KColors.primary),
              ),
            ));

            if (widget.showAttribution) {
              layers.add(Positioned(
                right: 4,
                bottom: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  color: Colors.white70,
                  child: const Text(
                    '© OpenStreetMap',
                    style: TextStyle(fontSize: 9, color: KColors.muted),
                  ),
                ),
              ));
            }

            if (widget.interactive) {
              layers.add(Positioned(
                right: 8,
                top: 8,
                child: Column(
                  children: <Widget>[
                    _ZoomButton(icon: Icons.add, onTap: () => _changeZoom(1)),
                    const SizedBox(height: 6),
                    _ZoomButton(icon: Icons.remove, onTap: () => _changeZoom(-1)),
                  ],
                ),
              ));
            }

            final Widget stack = Stack(clipBehavior: Clip.hardEdge, children: layers);

            return widget.interactive
                ? GestureDetector(onPanUpdate: _onPanUpdate, child: stack)
                : IgnorePointer(child: stack);
          },
        ),
      ),
    );
  }
}

class _ZoomButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _ZoomButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      elevation: 1,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: SizedBox(
          width: 30,
          height: 30,
          child: Icon(icon, size: 18, color: KColors.primary),
        ),
      ),
    );
  }
}
