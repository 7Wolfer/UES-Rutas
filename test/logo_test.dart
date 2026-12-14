import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Lee ancho y alto de un PNG desde su cabecera IHDR.
(int, int) _dimensiones(String ruta) {
  final b = File(ruta).readAsBytesSync();
  int u32(int i) =>
      (b[i] << 24) | (b[i + 1] << 16) | (b[i + 2] << 8) | b[i + 3];
  return (u32(16), u32(20));
}

void main() {
  test('los íconos PNG del logo son cuadrados (no se deforman)', () {
    for (final r in [
      'assets/brand/icono_app.png',
      'assets/brand/icono_adaptivo_fg.png',
      'assets/brand/icono_web.png',
      'web/icons/Icon-192.png',
      'web/icons/Icon-512.png',
      'web/icons/Icon-maskable-192.png',
      'web/icons/Icon-maskable-512.png',
      'web/favicon.png',
    ]) {
      final (a, h) = _dimensiones(r);
      expect(a, h, reason: r);
    }
  });

  test('ninguna aparición del logo fuerza ancho y alto a la vez', () {
    final svg = RegExp(r"SvgPicture\.asset\(\s*'assets/brand/[^']+'[^;]*?\)",
        dotAll: true);
    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      for (final m in svg.allMatches(f.readAsStringSync())) {
        final t = m.group(0)!;
        expect(t.contains('width:') && t.contains('height:'), isFalse,
            reason: '${f.path}: $t');
      }
    }
  });
}
