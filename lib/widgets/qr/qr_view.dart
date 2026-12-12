import 'package:flutter/material.dart';

import '../../theme.dart';
import 'qr_encoder.dart';

/// Menampilkan QR Code dari sebuah teks. Jika data terlalu panjang,
/// ditampilkan kotak fallback berisi kode teks.
class QrView extends StatelessWidget {
  final String value;
  final double size;

  const QrView({super.key, required this.value, this.size = 136});

  @override
  Widget build(BuildContext context) {
    final String text = value.trim();
    if (text.isEmpty || text == '-') {
      return _fallback('QR belum tersedia');
    }

    try {
      final QrCode qr = encodeQr(text);
      return Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE8D5DF)),
        ),
        child: CustomPaint(
          painter: _QrPainter(qr),
          size: Size.square(size),
        ),
      );
    } catch (_) {
      return _fallback('Kode terlalu panjang');
    }
  }

  Widget _fallback(String message) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE8D5DF), style: BorderStyle.solid),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: KColors.muted),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  final QrCode qr;

  _QrPainter(this.qr);

  @override
  void paint(Canvas canvas, Size size) {
    const int margin = 2;
    final int totalModules = qr.size + margin * 2;
    final double moduleSize = size.shortestSide / totalModules;

    final Paint white = Paint()..color = Colors.white;
    canvas.drawRect(Offset.zero & size, white);

    final Paint dark = Paint()..color = const Color(0xFF1F1A1D);
    for (int row = 0; row < qr.size; row++) {
      for (int col = 0; col < qr.size; col++) {
        if (!qr.modules[row][col]) continue;
        canvas.drawRect(
          Rect.fromLTWH(
            (col + margin) * moduleSize,
            (row + margin) * moduleSize,
            moduleSize + 0.05,
            moduleSize + 0.05,
          ),
          dark,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrPainter oldDelegate) => oldDelegate.qr != qr;
}
