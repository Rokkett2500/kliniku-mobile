import 'dart:convert';
import 'dart:math' as math;

/// QR Code encoder minimal tanpa package eksternal.
/// Mendukung byte mode, EC level M, versi 1-6 (cukup untuk kode booking KLINIKU).
class QrCode {
  final int version;
  final int size;
  final int mask;
  final List<List<bool>> modules;

  const QrCode({required this.version, required this.size, required this.mask, required this.modules});
}

/// Kapasitas data codeword per versi untuk EC level M.
const Map<int, int> _dataCodewords = <int, int>{1: 16, 2: 28, 3: 44, 4: 64, 5: 86, 6: 108};
const Map<int, int> _ecPerBlock = <int, int>{1: 10, 2: 16, 3: 26, 4: 18, 5: 24, 6: 16};
const Map<int, List<int>> _blockDataLengths = <int, List<int>>{
  1: <int>[16],
  2: <int>[28],
  3: <int>[44],
  4: <int>[32, 32],
  5: <int>[43, 43],
  6: <int>[27, 27, 27, 27],
};
const Map<int, List<int>> _alignmentPositions = <int, List<int>>{
  1: <int>[],
  2: <int>[6, 18],
  3: <int>[6, 22],
  4: <int>[6, 26],
  5: <int>[6, 30],
  6: <int>[6, 34],
};

QrCode encodeQr(String text, {int? forceMask}) {
  final List<int> bytes = utf8.encode(text);
  int version = 0;
  for (int v = 1; v <= 6; v++) {
    final int capacityBits = _dataCodewords[v]! * 8 - 4 - 8;
    if (bytes.length * 8 <= capacityBits) {
      version = v;
      break;
    }
  }
  if (version == 0) {
    throw ArgumentError('Data terlalu panjang untuk QR yang didukung.');
  }

  final List<bool> bits = <bool>[];
  void addBits(int value, int length) {
    for (int i = length - 1; i >= 0; i--) {
      bits.add(((value >> i) & 1) == 1);
    }
  }

  addBits(0x4, 4); // byte mode
  addBits(bytes.length, 8); // character count indicator (versi 1-9)
  for (final int byte in bytes) {
    addBits(byte, 8);
  }

  final int capacityBits = _dataCodewords[version]! * 8;
  final int terminator = math.min(4, capacityBits - bits.length);
  addBits(0, terminator);
  while (bits.length % 8 != 0) {
    bits.add(false);
  }

  final List<int> dataBytes = <int>[];
  for (int i = 0; i < bits.length; i += 8) {
    int value = 0;
    for (int j = 0; j < 8; j++) {
      value = (value << 1) | (bits[i + j] ? 1 : 0);
    }
    dataBytes.add(value);
  }
  const List<int> padBytes = <int>[0xEC, 0x11];
  int padIndex = 0;
  while (dataBytes.length < _dataCodewords[version]!) {
    dataBytes.add(padBytes[padIndex++ % 2]);
  }

  final List<int> blockLengths = _blockDataLengths[version]!;
  final int ecLength = _ecPerBlock[version]!;
  final List<List<int>> dataBlocks = <List<int>>[];
  final List<List<int>> ecBlocks = <List<int>>[];
  int offset = 0;
  for (final int length in blockLengths) {
    final List<int> block = dataBytes.sublist(offset, offset + length);
    offset += length;
    dataBlocks.add(block);
    ecBlocks.add(_reedSolomon(block, ecLength));
  }

  final List<int> finalBytes = <int>[];
  final int maxBlockLength = blockLengths.reduce(math.max);
  for (int i = 0; i < maxBlockLength; i++) {
    for (final List<int> block in dataBlocks) {
      if (i < block.length) finalBytes.add(block[i]);
    }
  }
  for (int i = 0; i < ecLength; i++) {
    for (final List<int> block in ecBlocks) {
      finalBytes.add(block[i]);
    }
  }

  final _QrMatrix matrix = _QrMatrix(version);
  matrix.drawFunctionPatterns();
  matrix.drawCodewords(finalBytes);

  int bestMask = 0;
  int bestPenalty = -1;
  if (forceMask != null) {
    bestMask = forceMask;
  } else {
    for (int mask = 0; mask < 8; mask++) {
      matrix.applyMask(mask);
      matrix.drawFormatBits(mask);
      final int penalty = matrix.penaltyScore();
      if (bestPenalty == -1 || penalty < bestPenalty) {
        bestPenalty = penalty;
        bestMask = mask;
      }
      matrix.applyMask(mask); // XOR dua kali = kembali ke kondisi semula
    }
  }
  matrix.applyMask(bestMask);
  matrix.drawFormatBits(bestMask);

  return QrCode(version: version, size: matrix.size, mask: bestMask, modules: matrix.snapshot());
}

// ---------------------------------------------------------------------------
// Galois Field GF(256) & Reed-Solomon
// ---------------------------------------------------------------------------
final List<int> _gfExp = _buildGfExp();
final List<int> _gfLog = _buildGfLog();

List<int> _buildGfExp() {
  final List<int> exp = List<int>.filled(512, 0);
  int x = 1;
  for (int i = 0; i < 255; i++) {
    exp[i] = x;
    x <<= 1;
    if ((x & 0x100) != 0) x ^= 0x11D;
  }
  for (int i = 255; i < 512; i++) {
    exp[i] = exp[i - 255];
  }
  return exp;
}

List<int> _buildGfLog() {
  final List<int> log = List<int>.filled(256, 0);
  int x = 1;
  for (int i = 0; i < 255; i++) {
    log[x] = i;
    x <<= 1;
    if ((x & 0x100) != 0) x ^= 0x11D;
  }
  return log;
}

int _gfMul(int a, int b) => (a == 0 || b == 0) ? 0 : _gfExp[_gfLog[a] + _gfLog[b]];

List<int> _rsGenerator(int degree) {
  List<int> result = <int>[1];
  for (int i = 0; i < degree; i++) {
    final List<int> next = List<int>.filled(result.length + 1, 0);
    for (int j = 0; j < result.length; j++) {
      next[j] ^= result[j];
      next[j + 1] ^= _gfMul(result[j], _gfExp[i]);
    }
    result = next;
  }
  return result;
}

List<int> _reedSolomon(List<int> data, int degree) {
  final List<int> generator = _rsGenerator(degree);
  final List<int> remainder = List<int>.filled(degree, 0);
  for (final int byte in data) {
    final int factor = byte ^ remainder[0];
    for (int i = 0; i < degree - 1; i++) {
      remainder[i] = remainder[i + 1] ^ _gfMul(generator[i + 1], factor);
    }
    remainder[degree - 1] = _gfMul(generator[degree], factor);
  }
  return remainder;
}

// ---------------------------------------------------------------------------
// Matriks QR
// ---------------------------------------------------------------------------
class _QrMatrix {
  _QrMatrix(this.version) : size = version * 4 + 17 {
    _modules = List<List<bool?>>.generate(size, (_) => List<bool?>.filled(size, null));
    _isFunction = List<List<bool>>.generate(size, (_) => List<bool>.filled(size, false));
  }

  final int version;
  final int size;
  late final List<List<bool?>> _modules;
  late final List<List<bool>> _isFunction;

  void _setFunction(int row, int col, bool dark) {
    _modules[row][col] = dark;
    _isFunction[row][col] = true;
  }

  void drawFunctionPatterns() {
    // Timing patterns
    for (int i = 0; i < size; i++) {
      _setFunction(6, i, i % 2 == 0);
      _setFunction(i, 6, i % 2 == 0);
    }

    // Finder patterns + separator
    _drawFinder(0, 0);
    _drawFinder(0, size - 7);
    _drawFinder(size - 7, 0);

    // Alignment patterns
    final List<int> positions = _alignmentPositions[version]!;
    for (final int row in positions) {
      for (final int col in positions) {
        final bool overlapsFinder = (row == 6 && col == 6) ||
            (row == 6 && col == size - 7) ||
            (row == size - 7 && col == 6);
        if (overlapsFinder) continue;
        _drawAlignment(row, col);
      }
    }

    // Area format information (diisi kemudian) + dark module
    for (int i = 0; i < 9; i++) {
      if (i != 6) {
        _setFunction(8, i, false);
        _setFunction(i, 8, false);
      }
    }
    for (int i = 0; i < 8; i++) {
      _setFunction(8, size - 1 - i, false);
      _setFunction(size - 1 - i, 8, false);
    }
    _setFunction(size - 8, 8, true);
  }

  void _drawFinder(int row, int col) {
    for (int r = -1; r <= 7; r++) {
      for (int c = -1; c <= 7; c++) {
        final int rr = row + r;
        final int cc = col + c;
        if (rr < 0 || rr >= size || cc < 0 || cc >= size) continue;
        final bool dark = (r >= 0 && r <= 6 && (c == 0 || c == 6)) ||
            (c >= 0 && c <= 6 && (r == 0 || r == 6)) ||
            (r >= 2 && r <= 4 && c >= 2 && c <= 4);
        _setFunction(rr, cc, dark);
      }
    }
  }

  void _drawAlignment(int row, int col) {
    for (int dr = -2; dr <= 2; dr++) {
      for (int dc = -2; dc <= 2; dc++) {
        final int dist = math.max(dr.abs(), dc.abs());
        _setFunction(row + dr, col + dc, dist != 1);
      }
    }
  }

  void drawFormatBits(int mask) {
    const int eccBits = 0; // EC level M
    final int data = (eccBits << 3) | mask;
    int remainder = data;
    for (int i = 0; i < 10; i++) {
      remainder = (remainder << 1) ^ ((remainder >> 9) * 0x537);
    }
    final int bits = ((data << 10) | remainder) ^ 0x5412;

    bool bit(int index) => ((bits >> index) & 1) != 0;

    // Salinan pertama di sekitar finder kiri-atas (bit 14 di (8,0) turun ke bit 0).
    for (int i = 0; i <= 5; i++) {
      _setFunction(8, i, bit(14 - i));
    }
    _setFunction(8, 7, bit(8));
    _setFunction(8, 8, bit(7));
    _setFunction(7, 8, bit(6));
    for (int i = 9; i < 15; i++) {
      _setFunction(14 - i, 8, bit(14 - i));
    }

    // Salinan kedua: bawah-kiri dan kanan-atas.
    for (int i = 0; i < 7; i++) {
      _setFunction(size - 1 - i, 8, bit(14 - i));
    }
    for (int i = 7; i < 15; i++) {
      _setFunction(8, size - 15 + i, bit(14 - i));
    }
    _setFunction(size - 8, 8, true);
  }

  void drawCodewords(List<int> data) {
    int bitIndex = 0;
    for (int right = size - 1; right >= 1; right -= 2) {
      if (right == 6) right = 5;
      for (int vert = 0; vert < size; vert++) {
        for (int j = 0; j < 2; j++) {
          final int x = right - j;
          final bool upward = ((right + 1) & 2) == 0;
          final int y = upward ? size - 1 - vert : vert;
          if (_isFunction[y][x]) continue;
          bool dark = false;
          if (bitIndex < data.length * 8) {
            dark = ((data[bitIndex >> 3] >> (7 - (bitIndex & 7))) & 1) == 1;
            bitIndex++;
          }
          _modules[y][x] = dark;
        }
      }
    }
  }

  void applyMask(int mask) {
    for (int row = 0; row < size; row++) {
      for (int col = 0; col < size; col++) {
        if (_isFunction[row][col]) continue;
        final int i = row;
        final int j = col;
        final bool invert;
        switch (mask) {
          case 0:
            invert = (i + j) % 2 == 0;
            break;
          case 1:
            invert = i % 2 == 0;
            break;
          case 2:
            invert = j % 3 == 0;
            break;
          case 3:
            invert = (i + j) % 3 == 0;
            break;
          case 4:
            invert = ((i ~/ 2) + (j ~/ 3)) % 2 == 0;
            break;
          case 5:
            invert = (i * j) % 2 + (i * j) % 3 == 0;
            break;
          case 6:
            invert = ((i * j) % 2 + (i * j) % 3) % 2 == 0;
            break;
          default:
            invert = ((i + j) % 2 + (i * j) % 3) % 2 == 0;
        }
        if (invert) {
          _modules[row][col] = !(_modules[row][col] ?? false);
        }
      }
    }
  }

  int penaltyScore() {
    int score = 0;

    // Aturan 1: deretan 5+ modul sewarna
    for (int row = 0; row < size; row++) {
      int runColor = -1;
      int runLength = 0;
      for (int col = 0; col < size; col++) {
        final int color = (_modules[row][col] ?? false) ? 1 : 0;
        if (color == runColor) {
          runLength++;
          if (runLength == 5) {
            score += 3;
          } else if (runLength > 5) {
            score += 1;
          }
        } else {
          runColor = color;
          runLength = 1;
        }
      }
    }
    for (int col = 0; col < size; col++) {
      int runColor = -1;
      int runLength = 0;
      for (int row = 0; row < size; row++) {
        final int color = (_modules[row][col] ?? false) ? 1 : 0;
        if (color == runColor) {
          runLength++;
          if (runLength == 5) {
            score += 3;
          } else if (runLength > 5) {
            score += 1;
          }
        } else {
          runColor = color;
          runLength = 1;
        }
      }
    }

    // Aturan 2: blok 2x2 sewarna
    for (int row = 0; row < size - 1; row++) {
      for (int col = 0; col < size - 1; col++) {
        final bool color = _modules[row][col] ?? false;
        if (color == (_modules[row][col + 1] ?? false) &&
            color == (_modules[row + 1][col] ?? false) &&
            color == (_modules[row + 1][col + 1] ?? false)) {
          score += 3;
        }
      }
    }

    // Aturan 3: pola mirip finder 1:1:3:1:1
    const List<bool> patternA = <bool>[true, false, true, true, true, false, true, false, false, false, false];
    const List<bool> patternB = <bool>[false, false, false, false, true, false, true, true, true, false, true];
    bool matches(List<bool> values, int start, List<bool> pattern) {
      for (int k = 0; k < pattern.length; k++) {
        if (values[start + k] != pattern[k]) return false;
      }
      return true;
    }

    for (int row = 0; row < size; row++) {
      final List<bool> values = List<bool>.generate(size, (int col) => _modules[row][col] ?? false);
      for (int col = 0; col <= size - 11; col++) {
        if (matches(values, col, patternA) || matches(values, col, patternB)) score += 40;
      }
    }
    for (int col = 0; col < size; col++) {
      final List<bool> values = List<bool>.generate(size, (int row) => _modules[row][col] ?? false);
      for (int row = 0; row <= size - 11; row++) {
        if (matches(values, row, patternA) || matches(values, row, patternB)) score += 40;
      }
    }

    // Aturan 4: proporsi modul gelap
    int dark = 0;
    for (int row = 0; row < size; row++) {
      for (int col = 0; col < size; col++) {
        if (_modules[row][col] ?? false) dark++;
      }
    }
    final int percent = dark * 100 ~/ (size * size);
    score += 10 * ((percent - 50).abs() ~/ 5);

    return score;
  }

  List<List<bool>> snapshot() =>
      List<List<bool>>.generate(size, (int row) => List<bool>.generate(size, (int col) => _modules[row][col] ?? false));
}
