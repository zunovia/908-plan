// The adaptive icon foreground must be transparent (Android 12+ splash shows
// it on the background colour) and padded to the 66/108 safe zone; it is the
// padded copy of the transparent logo, not the opaque logo.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pubspec uses the padded transparent foreground', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('adaptive_icon_foreground: "assets/images/voxna_logo_foreground.png"'));
    expect(pubspec, contains('image_path: "assets/images/voxna_logo.png"'));
    expect(pubspec, contains('adaptive_icon_background: "#FFFFFF"'));
  });

  test('the foreground png is 1024x1024 RGBA (has an alpha channel)', () {
    final bytes = File('assets/images/voxna_logo_foreground.png').readAsBytesSync();
    // PNG signature, then IHDR: width, height (big endian), bit depth, colour type.
    expect(bytes.sublist(1, 4), [0x50, 0x4E, 0x47]);
    int be32(int o) => (bytes[o] << 24) | (bytes[o + 1] << 16) | (bytes[o + 2] << 8) | bytes[o + 3];
    expect(be32(16), 1024);
    expect(be32(20), 1024);
    expect(bytes[25], 6, reason: 'colour type 6 = RGBA');
  });
}
