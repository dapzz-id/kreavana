import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Pure-Dart ISO/IEC 18004 QR Code Matrix Generator & Renderer for TOTP 2FA.
///
/// Security Guarantee:
/// Renders `otpauth://totp/...` URIs 100% locally in client memory without
/// sending TOTP secrets to any external QR image API or third-party service.
class QrCodeMatrix {
  final int version;
  final int size;
  final int mask;
  final List<List<bool>> modules;

  const QrCodeMatrix._({
    required this.version,
    required this.size,
    required this.mask,
    required this.modules,
  });

  /// Encode UTF-8 string into an ISO/IEC 18004 QR Code matrix (ECC Level M, Byte mode).
  factory QrCodeMatrix.encode(String text) {
    final bytes = utf8.encode(text);
    if (bytes.isEmpty) {
      throw ArgumentError('QR payload tidak boleh kosong.');
    }

    _VersionEccSpec? selected;
    for (final spec in _eccLevelMSpecs) {
      final countBits = spec.version <= 9 ? 8 : 16;
      final availableBits = spec.totalDataCodewords * 8;
      if (4 + countBits + bytes.length * 8 <= availableBits) {
        selected = spec;
        break;
      }
    }

    if (selected == null) {
      throw ArgumentError(
        'Panjang payload QR (${bytes.length} byte) melebihi kapasitas maksimum.',
      );
    }

    final version = selected.version;
    final size = 17 + 4 * version;
    final dataCodewords = _buildDataCodewords(bytes, selected);
    final allCodewords = _addEccAndInterleave(dataCodewords, selected);

    // Prepare base template & function mask
    final baseModules = List<List<bool>>.generate(
      size,
      (_) => List<bool>.filled(size, false),
    );
    final isFunction = List<List<bool>>.generate(
      size,
      (_) => List<bool>.filled(size, false),
    );

    _drawFunctionPatterns(version, size, baseModules, isFunction);
    _drawCodewords(allCodewords, size, baseModules, isFunction);

    // Evaluate all 8 ISO/IEC 18004 mask patterns and select lowest penalty
    int bestMask = 0;
    int lowestPenalty = 0x7FFFFFFF;
    List<List<bool>>? bestModules;

    for (int mask = 0; mask < 8; mask++) {
      final candidate = List<List<bool>>.generate(
        size,
        (r) => List<bool>.from(baseModules[r]),
      );
      final fnCopy = List<List<bool>>.generate(
        size,
        (r) => List<bool>.from(isFunction[r]),
      );

      _applyMask(mask, size, candidate, fnCopy);
      _drawFormatBits(0, mask, size, candidate, fnCopy); // ECC Level M format bits = 00 (0)

      final penalty = _calculatePenalty(size, candidate);
      if (penalty < lowestPenalty) {
        lowestPenalty = penalty;
        bestMask = mask;
        bestModules = candidate;
      }
    }

    return QrCodeMatrix._(
      version: version,
      size: size,
      mask: bestMask,
      modules: bestModules!,
    );
  }

  static List<int> _buildDataCodewords(
    List<int> payload,
    _VersionEccSpec spec,
  ) {
    final capacityBits = spec.totalDataCodewords * 8;
    final bits = <int>[];

    void appendBits(int value, int length) {
      for (int i = length - 1; i >= 0; i--) {
        bits.add((value >> i) & 1);
      }
    }

    // Byte mode indicator = 0100 (4)
    appendBits(0x4, 4);
    appendBits(payload.length, spec.version <= 9 ? 8 : 16);
    for (final b in payload) {
      appendBits(b, 8);
    }

    // Terminator (up to 4 zero bits)
    final terminatorLen = math.min(4, capacityBits - bits.length);
    appendBits(0, terminatorLen);

    // Pad to byte boundary
    final rem = (8 - (bits.length % 8)) % 8;
    appendBits(0, rem);

    // Pad alternating 0xEC and 0x11 codewords
    int padIndex = 0;
    while (bits.length < capacityBits) {
      appendBits(padIndex.isEven ? 0xEC : 0x11, 8);
      padIndex++;
    }

    final codewords = List<int>.filled(bits.length ~/ 8, 0);
    for (int i = 0; i < bits.length; i++) {
      codewords[i >> 3] = (codewords[i >> 3] << 1) | bits[i];
    }
    return codewords;
  }

  static List<int> _addEccAndInterleave(
    List<int> data,
    _VersionEccSpec spec,
  ) {
    final divisor = _reedSolomonDivisor(spec.ecCodewordsPerBlock);
    final dataBlocks = <List<int>>[];
    final ecBlocks = <List<int>>[];

    int offset = 0;
    for (int i = 0; i < spec.group1Blocks; i++) {
      final block = data.sublist(offset, offset + spec.group1DataCodewords);
      offset += spec.group1DataCodewords;
      dataBlocks.add(block);
      ecBlocks.add(_reedSolomonRemainder(block, divisor));
    }
    for (int i = 0; i < spec.group2Blocks; i++) {
      final block = data.sublist(offset, offset + spec.group2DataCodewords);
      offset += spec.group2DataCodewords;
      dataBlocks.add(block);
      ecBlocks.add(_reedSolomonRemainder(block, divisor));
    }

    final maxDataLen = math.max(
      spec.group1DataCodewords,
      spec.group2DataCodewords,
    );
    final result = <int>[];

    for (int i = 0; i < maxDataLen; i++) {
      for (final block in dataBlocks) {
        if (i < block.length) {
          result.add(block[i]);
        }
      }
    }
    for (int i = 0; i < spec.ecCodewordsPerBlock; i++) {
      for (final block in ecBlocks) {
        result.add(block[i]);
      }
    }

    return result;
  }

  static void _drawFunctionPatterns(
    int version,
    int size,
    List<List<bool>> modules,
    List<List<bool>> isFunction,
  ) {
    void setFn(int row, int col, bool dark) {
      modules[row][col] = dark;
      isFunction[row][col] = true;
    }

    // Timing patterns
    for (int i = 0; i < size; i++) {
      setFn(6, i, i.isEven);
      setFn(i, 6, i.isEven);
    }

    // 3 Finder patterns + white separators
    void drawFinder(int centerRow, int centerCol) {
      for (int dy = -4; dy <= 4; dy++) {
        for (int dx = -4; dx <= 4; dx++) {
          final r = centerRow + dy;
          final c = centerCol + dx;
          if (r >= 0 && r < size && c >= 0 && c < size) {
            final dist = math.max(dy.abs(), dx.abs());
            setFn(r, c, dist != 2 && dist != 4);
          }
        }
      }
    }

    drawFinder(3, 3);
    drawFinder(3, size - 4);
    drawFinder(size - 4, 3);

    // Alignment patterns
    final alignCoords = _alignmentPatternPositions(version);
    for (int i = 0; i < alignCoords.length; i++) {
      for (int j = 0; j < alignCoords.length; j++) {
        if ((i == 0 && j == 0) ||
            (i == 0 && j == alignCoords.length - 1) ||
            (i == alignCoords.length - 1 && j == 0)) {
          continue;
        }
        final cr = alignCoords[i];
        final cc = alignCoords[j];
        for (int dy = -2; dy <= 2; dy++) {
          for (int dx = -2; dx <= 2; dx++) {
            setFn(cr + dy, cc + dx, math.max(dy.abs(), dx.abs()) != 1);
          }
        }
      }
    }

    // Reserve format information & dark module
    _drawFormatBits(0, 0, size, modules, isFunction);

    // Version information (Version >= 7)
    if (version >= 7) {
      int rem = version;
      for (int i = 0; i < 12; i++) {
        rem = (rem << 1) ^ ((rem >> 11) * 0x1F25);
      }
      final bits = (version << 12) | rem;
      for (int i = 0; i < 18; i++) {
        final dark = ((bits >> i) & 1) != 0;
        final a = size - 11 + (i % 3);
        final b = i ~/ 3;
        setFn(a, b, dark);
        setFn(b, a, dark);
      }
    }
  }

  static void _drawFormatBits(
    int eccFormatBits,
    int mask,
    int size,
    List<List<bool>> modules,
    List<List<bool>> isFunction,
  ) {
    void setFn(int row, int col, bool dark) {
      modules[row][col] = dark;
      isFunction[row][col] = true;
    }

    final data = (eccFormatBits << 3) | mask;
    int rem = data;
    for (int i = 0; i < 10; i++) {
      rem = (rem << 1) ^ ((rem >> 9) * 0x537);
    }
    final bits = ((data << 10) | rem) ^ 0x5412;
    bool bit(int idx) => ((bits >> idx) & 1) != 0;

    // First copy around top-left finder
    for (int i = 0; i <= 5; i++) {
      setFn(i, 8, bit(i));
    }
    setFn(7, 8, bit(6));
    setFn(8, 8, bit(7));
    setFn(8, 7, bit(8));
    for (int i = 9; i < 15; i++) {
      setFn(8, 14 - i, bit(i));
    }

    // Second copy split across top-right & bottom-left
    for (int i = 0; i < 8; i++) {
      setFn(8, size - 1 - i, bit(i));
    }
    for (int i = 8; i < 15; i++) {
      setFn(size - 15 + i, 8, bit(i));
    }

    // Fixed dark module
    setFn(size - 8, 8, true);
  }

  static void _drawCodewords(
    List<int> codewords,
    int size,
    List<List<bool>> modules,
    List<List<bool>> isFunction,
  ) {
    int bitIndex = 0;
    final totalBits = codewords.length * 8;

    for (int right = size - 1; right >= 1; right -= 2) {
      if (right == 6) {
        right = 5;
      }
      final upward = ((right + 1) & 2) == 0;
      for (int vert = 0; vert < size; vert++) {
        final row = upward ? (size - 1 - vert) : vert;
        for (int j = 0; j < 2; j++) {
          final col = right - j;
          if (!isFunction[row][col]) {
            bool dark = false;
            if (bitIndex < totalBits) {
              dark = ((codewords[bitIndex >> 3] >> (7 - (bitIndex & 7))) & 1) != 0;
              bitIndex++;
            }
            modules[row][col] = dark;
          }
        }
      }
    }
  }

  static void _applyMask(
    int mask,
    int size,
    List<List<bool>> modules,
    List<List<bool>> isFunction,
  ) {
    for (int r = 0; r < size; r++) {
      for (int c = 0; c < size; c++) {
        if (isFunction[r][c]) continue;
        final invert = switch (mask) {
          0 => (r + c) % 2 == 0,
          1 => r % 2 == 0,
          2 => c % 3 == 0,
          3 => (r + c) % 3 == 0,
          4 => ((r ~/ 2) + (c ~/ 3)) % 2 == 0,
          5 => ((r * c) % 2) + ((r * c) % 3) == 0,
          6 => (((r * c) % 2) + ((r * c) % 3)) % 2 == 0,
          7 => (((r + c) % 2) + ((r * c) % 3)) % 2 == 0,
          _ => false,
        };
        if (invert) {
          modules[r][c] = !modules[r][c];
        }
      }
    }
  }

  static int _calculatePenalty(int size, List<List<bool>> modules) {
    int penalty = 0;

    // Rule 1: 5+ consecutive modules in row/col
    for (int r = 0; r < size; r++) {
      int runLen = 1;
      for (int c = 1; c < size; c++) {
        if (modules[r][c] == modules[r][c - 1]) {
          runLen++;
          if (runLen == 5) {
            penalty += 3;
          } else if (runLen > 5) {
            penalty += 1;
          }
        } else {
          runLen = 1;
        }
      }
    }
    for (int c = 0; c < size; c++) {
      int runLen = 1;
      for (int r = 1; r < size; r++) {
        if (modules[r][c] == modules[r - 1][c]) {
          runLen++;
          if (runLen == 5) {
            penalty += 3;
          } else if (runLen > 5) {
            penalty += 1;
          }
        } else {
          runLen = 1;
        }
      }
    }

    // Rule 2: 2x2 blocks of same color
    for (int r = 0; r < size - 1; r++) {
      for (int c = 0; c < size - 1; c++) {
        final v = modules[r][c];
        if (v == modules[r][c + 1] &&
            v == modules[r + 1][c] &&
            v == modules[r + 1][c + 1]) {
          penalty += 3;
        }
      }
    }

    // Rule 3: Finder-like 1:1:3:1:1 patterns alongside 4 light modules
    bool isFinderLikeRow(int r, int start) {
      const pat = [true, false, true, true, true, false, true];
      for (int i = 0; i < 7; i++) {
        if (modules[r][start + i] != pat[i]) return false;
      }
      final leftLight = start >= 4 &&
          !modules[r][start - 1] &&
          !modules[r][start - 2] &&
          !modules[r][start - 3] &&
          !modules[r][start - 4];
      final rightLight = start + 10 < size &&
          !modules[r][start + 7] &&
          !modules[r][start + 8] &&
          !modules[r][start + 9] &&
          !modules[r][start + 10];
      return leftLight || rightLight;
    }

    bool isFinderLikeCol(int c, int start) {
      const pat = [true, false, true, true, true, false, true];
      for (int i = 0; i < 7; i++) {
        if (modules[start + i][c] != pat[i]) return false;
      }
      final topLight = start >= 4 &&
          !modules[start - 1][c] &&
          !modules[start - 2][c] &&
          !modules[start - 3][c] &&
          !modules[start - 4][c];
      final bottomLight = start + 10 < size &&
          !modules[start + 7][c] &&
          !modules[start + 8][c] &&
          !modules[start + 9][c] &&
          !modules[start + 10][c];
      return topLight || bottomLight;
    }

    for (int i = 0; i < size; i++) {
      for (int start = 0; start <= size - 7; start++) {
        if (isFinderLikeRow(i, start)) penalty += 40;
        if (isFinderLikeCol(i, start)) penalty += 40;
      }
    }

    // Rule 4: Dark/light module balance
    int darkCount = 0;
    for (int r = 0; r < size; r++) {
      for (int c = 0; c < size; c++) {
        if (modules[r][c]) darkCount++;
      }
    }
    final total = size * size;
    final k = ((darkCount * 20 - total * 10).abs() + total - 1) ~/ total - 1;
    if (k > 0) {
      penalty += k * 10;
    }

    return penalty;
  }

  static List<int> _alignmentPatternPositions(int version) {
    if (version == 1) return const [];
    final size = 17 + 4 * version;
    if (version <= 6) return [6, size - 7];
    return [6, 2 * version + 8, size - 7];
  }

  static int gfMultiply(int x, int y) {
    int z = 0;
    for (int i = 7; i >= 0; i--) {
      z = (z << 1) ^ ((z >> 7) * 0x11D);
      z ^= ((y >> i) & 1) * x;
    }
    return z;
  }

  static List<int> _reedSolomonDivisor(int degree) {
    final result = List<int>.filled(degree, 0);
    result[degree - 1] = 1;
    int root = 1;
    for (int i = 0; i < degree; i++) {
      for (int j = 0; j < degree; j++) {
        result[j] = gfMultiply(result[j], root);
        if (j + 1 < degree) {
          result[j] ^= result[j + 1];
        }
      }
      root = gfMultiply(root, 0x02);
    }
    return result;
  }

  static List<int> _reedSolomonRemainder(List<int> data, List<int> divisor) {
    final result = List<int>.filled(divisor.length, 0);
    for (final b in data) {
      final factor = b ^ result[0];
      for (int i = 0; i < result.length - 1; i++) {
        result[i] = result[i + 1] ^ gfMultiply(divisor[i], factor);
      }
      result[result.length - 1] = gfMultiply(divisor.last, factor);
    }
    return result;
  }

  // ISO/IEC 18004 Table 9 — ECC Level M (15% error correction) for Versions 1..12
  static const List<_VersionEccSpec> _eccLevelMSpecs = [
    _VersionEccSpec(1, 10, 1, 16, 0, 0),
    _VersionEccSpec(2, 16, 1, 28, 0, 0),
    _VersionEccSpec(3, 26, 1, 44, 0, 0),
    _VersionEccSpec(4, 18, 2, 32, 0, 0),
    _VersionEccSpec(5, 24, 2, 43, 0, 0),
    _VersionEccSpec(6, 16, 4, 27, 0, 0),
    _VersionEccSpec(7, 18, 4, 31, 0, 0),
    _VersionEccSpec(8, 22, 2, 38, 2, 39),
    _VersionEccSpec(9, 22, 3, 36, 2, 37),
    _VersionEccSpec(10, 26, 4, 43, 1, 44),
    _VersionEccSpec(11, 30, 1, 50, 4, 51),
    _VersionEccSpec(12, 22, 6, 36, 2, 37),
  ];
}

class _VersionEccSpec {
  final int version;
  final int ecCodewordsPerBlock;
  final int group1Blocks;
  final int group1DataCodewords;
  final int group2Blocks;
  final int group2DataCodewords;

  const _VersionEccSpec(
    this.version,
    this.ecCodewordsPerBlock,
    this.group1Blocks,
    this.group1DataCodewords,
    this.group2Blocks,
    this.group2DataCodewords,
  );

  int get totalDataCodewords =>
      group1Blocks * group1DataCodewords + group2Blocks * group2DataCodewords;
}

/// High-contrast offline QR widget with standard 4-module quiet zone for
/// instant camera recognition in Microsoft Authenticator & Google Authenticator.
class TotpQrCodeWidget extends StatelessWidget {
  final String data;
  final double size;

  const TotpQrCodeWidget({
    super.key,
    required this.data,
    this.size = 220,
  });

  @override
  Widget build(BuildContext context) {
    late final QrCodeMatrix matrix;
    try {
      matrix = QrCodeMatrix.encode(data);
    } catch (_) {
      return SizedBox(
        width: size,
        height: size,
        child: const Center(
          child: Text(
            'QR tidak dapat dibuat.\nGunakan kunci manual di bawah.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12),
          ),
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _QrMatrixPainter(matrix),
        size: Size.square(size - 24),
      ),
    );
  }
}

class _QrMatrixPainter extends CustomPainter {
  final QrCodeMatrix matrix;

  const _QrMatrixPainter(this.matrix);

  @override
  void paint(Canvas canvas, Size size) {
    const quietZone = 2; // Combined with 12px white container padding => >= 4-module quiet zone
    final totalModules = matrix.size + quietZone * 2;
    final modulePx = size.width / totalModules;

    final darkPaint = Paint()
      ..color = const Color(0xFF0F172A)
      ..style = PaintingStyle.fill
      ..isAntiAlias = false;

    for (int r = 0; r < matrix.size; r++) {
      for (int c = 0; c < matrix.size; c++) {
        if (matrix.modules[r][c]) {
          final left = (c + quietZone) * modulePx;
          final top = (r + quietZone) * modulePx;
          // Slight 0.25px overlap avoids sub-pixel hairline gaps on HiDPI/Web canvases
          canvas.drawRect(
            Rect.fromLTWH(left, top, modulePx + 0.25, modulePx + 0.25),
            darkPaint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrMatrixPainter oldDelegate) {
    return oldDelegate.matrix != matrix;
  }
}
