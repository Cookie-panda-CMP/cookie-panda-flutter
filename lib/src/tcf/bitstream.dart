/// Minimal bit-stream writer for TCF v2.2 string encoding.
///
/// Fields are packed big-endian, no byte alignment between fields; the whole
/// stream is base64url-encoded at the end. This is a 1:1 Dart port of
/// `sdks/web/src/tcf/bitstream.ts`, which is verified field-by-field against
/// the official `@iabtcf/core` decoder. Keep the two in lock-step.
library;

import 'dart:convert';
import 'dart:typed_data';

class BitWriter {
  final List<int> _bits = <int>[];

  void writeBool(bool v) => _bits.add(v ? 1 : 0);

  /// Write an unsigned integer in [width] bits, big-endian (MSB first).
  ///
  /// Dart ints are 64-bit on the platforms this SDK targets (iOS/Android/CTV),
  /// so widths up to 53 — including TCF's 36-bit Created / LastUpdated
  /// deciseconds fields — are exact with plain shifts.
  void writeInt(int value, int width) {
    if (value < 0) throw ArgumentError('BitWriter: negative value');
    if (width < 1 || width > 53) throw ArgumentError('BitWriter: bad width');
    if (value > (1 << width) - 1) throw ArgumentError('BitWriter: value exceeds width');
    for (var i = width - 1; i >= 0; i--) {
      _bits.add((value >> i) & 1);
    }
  }

  /// Write a 2-letter ISO language/country code as two 6-bit indices into A–Z.
  void writeAlpha2(String code) {
    final s = (code.isEmpty ? '  ' : code).toUpperCase().padRight(2, ' ').substring(0, 2);
    for (var i = 0; i < 2; i++) {
      final c = s.codeUnitAt(i) - 65;
      writeInt(c < 0 || c > 25 ? 0 : c, 6);
    }
  }

  /// Write a bitfield from a set of 1-indexed ids (e.g. purposes 1..N).
  void writeBitfield(Set<int> set, int length) {
    for (var i = 1; i <= length; i++) {
      _bits.add(set.contains(i) ? 1 : 0);
    }
  }

  /// Number of bits written so far.
  int get length => _bits.length;

  /// Materialize as bytes, padding the last byte with zero bits.
  Uint8List toBytes() {
    final out = Uint8List((_bits.length + 7) ~/ 8);
    for (var i = 0; i < _bits.length; i++) {
      if (_bits[i] != 0) out[i >> 3] |= 1 << (7 - (i & 7));
    }
    return out;
  }
}

/// Base64URL — RFC 4648, no padding. Matches the web SDK's `base64UrlEncode`.
String base64UrlEncode(Uint8List bytes) {
  return base64Url.encode(bytes).replaceAll('=', '');
}
