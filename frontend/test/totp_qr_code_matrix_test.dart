import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kreavana/widgets/totp_qr_code_widget.dart';

void main() {
  group('ISO/IEC 18004 Offline TOTP QR Code Matrix Security & Accuracy', () {
    test('encodes standard otpauth:// URI with valid finder, timing, dark module, and round-trip payload', () {
      const uri =
          'otpauth://totp/Kreavana:user%40kreavana.id?secret=JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP&issuer=Kreavana&algorithm=SHA1&digits=6&period=30';

      final qr = QrCodeMatrix.encode(uri);

      // 132 UTF-8 bytes => Version 8 (ECC-M capacity = 152 bytes), size = 49x49
      expect(qr.version, 8);
      expect(qr.size, 49);
      expect(qr.mask, inInclusiveRange(0, 7));

      // Verify Top-Left 7x7 Finder center & corners are dark, and 8th separator row/col is light
      expect(qr.modules[0][0], isTrue);
      expect(qr.modules[3][3], isTrue);
      expect(qr.modules[6][6], isTrue);
      expect(qr.modules[7][0], isFalse);
      expect(qr.modules[0][7], isFalse);

      // Verify Fixed Dark Module at (size - 8, 8)
      expect(qr.modules[qr.size - 8][8], isTrue);

      // Full mathematical round-trip: unmask matrix, extract interleaved codewords,
      // verify Reed-Solomon syndromes == 0 on every block, and decode Byte-mode UTF-8 payload!
      final decoded = _decodeQrVersion8EccM(qr);
      expect(decoded, equals(uri));
    });

    testWidgets('TotpQrCodeWidget renders locally without network dependencies', (tester) async {
      const uri =
          'otpauth://totp/Kreavana:admin%40kreavana.id?secret=JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP&issuer=Kreavana&algorithm=SHA1&digits=6&period=30';

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: TotpQrCodeWidget(data: uri, size: 220),
            ),
          ),
        ),
      );

      expect(find.byType(TotpQrCodeWidget), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
    });
  });
}

/// Independent ISO/IEC 18004 Version 8 ECC-M decoder + Reed-Solomon syndrome verifier.
String _decodeQrVersion8EccM(QrCodeMatrix qr) {
  final size = qr.size;
  final isFn = List<List<bool>>.generate(
    size,
    (_) => List<bool>.filled(size, false),
  );

  // Mark function modules for Version 8 (alignment coords [6, 24, 42])
  for (int i = 0; i < size; i++) {
    isFn[6][i] = true;
    isFn[i][6] = true;
  }
  void markFinder(int cr, int cc) {
    for (int dy = -4; dy <= 4; dy++) {
      for (int dx = -4; dx <= 4; dx++) {
        final r = cr + dy;
        final c = cc + dx;
        if (r >= 0 && r < size && c >= 0 && c < size) {
          isFn[r][c] = true;
        }
      }
    }
  }

  markFinder(3, 3);
  markFinder(3, size - 4);
  markFinder(size - 4, 3);

  const align = [6, 24, 42];
  for (int i = 0; i < align.length; i++) {
    for (int j = 0; j < align.length; j++) {
      if ((i == 0 && j == 0) ||
          (i == 0 && j == align.length - 1) ||
          (i == align.length - 1 && j == 0)) {
        continue;
      }
      for (int dy = -2; dy <= 2; dy++) {
        for (int dx = -2; dx <= 2; dx++) {
          isFn[align[i] + dy][align[j] + dx] = true;
        }
      }
    }
  }

  // Format bits
  for (int i = 0; i <= 8; i++) {
    isFn[i][8] = true;
    isFn[8][i] = true;
  }
  for (int i = 0; i < 8; i++) {
    isFn[8][size - 1 - i] = true;
  }
  for (int i = 8; i < 15; i++) {
    isFn[size - 15 + i][8] = true;
  }
  isFn[size - 8][8] = true;

  // Version 8 bits
  for (int i = 0; i < 18; i++) {
    final a = size - 11 + (i % 3);
    final b = i ~/ 3;
    isFn[a][b] = true;
    isFn[b][a] = true;
  }

  // Unmask & read zigzag bits
  final bits = <int>[];
  for (int right = size - 1; right >= 1; right -= 2) {
    if (right == 6) right = 5;
    final upward = ((right + 1) & 2) == 0;
    for (int vert = 0; vert < size; vert++) {
      final r = upward ? (size - 1 - vert) : vert;
      for (int j = 0; j < 2; j++) {
        final c = right - j;
        if (!isFn[r][c]) {
          bool v = qr.modules[r][c];
          final inv = switch (qr.mask) {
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
          if (inv) v = !v;
          bits.add(v ? 1 : 0);
        }
      }
    }
  }

  final allCodewords = List<int>.filled(242, 0);
  for (int i = 0; i < 242 * 8; i++) {
    allCodewords[i >> 3] = (allCodewords[i >> 3] << 1) | bits[i];
  }

  // De-interleave Version 8 ECC-M: 2 blocks of 38 data + 2 blocks of 39 data, 22 EC each
  final blocks = [<int>[], <int>[], <int>[], <int>[]];
  int idx = 0;
  for (int col = 0; col < 39; col++) {
    for (int b = 0; b < 4; b++) {
      if (col == 38 && b < 2) continue;
      blocks[b].add(allCodewords[idx++]);
    }
  }
  final ecBlocks = [<int>[], <int>[], <int>[], <int>[]];
  for (int col = 0; col < 22; col++) {
    for (int b = 0; b < 4; b++) {
      ecBlocks[b].add(allCodewords[idx++]);
    }
  }

  // Verify Reed-Solomon syndromes == 0 at all 22 roots alpha^0 .. alpha^21 for every block!
  for (int b = 0; b < 4; b++) {
    final fullBlock = [...blocks[b], ...ecBlocks[b]];
    int root = 1;
    for (int k = 0; k < 22; k++) {
      int syndrome = 0;
      for (final coeff in fullBlock) {
        syndrome = QrCodeMatrix.gfMultiply(syndrome, root) ^ coeff;
      }
      expect(syndrome, equals(0), reason: 'Non-zero RS syndrome at block $b root $k');
      root = QrCodeMatrix.gfMultiply(root, 0x02);
    }
  }

  // Reassemble data stream & decode Byte-mode (0100 + 8-bit length)
  final dataBytes = [...blocks[0], ...blocks[1], ...blocks[2], ...blocks[3]];
  final dataBits = <int>[];
  for (final byte in dataBytes) {
    for (int shift = 7; shift >= 0; shift--) {
      dataBits.add((byte >> shift) & 1);
    }
  }

  int readBits(int start, int len) {
    int v = 0;
    for (int i = 0; i < len; i++) {
      v = (v << 1) | dataBits[start + i];
    }
    return v;
  }

  expect(readBits(0, 4), equals(0x4)); // Byte mode
  final payloadLen = readBits(4, 8);
  final out = <int>[];
  for (int i = 0; i < payloadLen; i++) {
    out.add(readBits(12 + i * 8, 8));
  }
  return utf8.decode(out);
}
