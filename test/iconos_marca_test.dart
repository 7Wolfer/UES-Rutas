import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// La llama del logo mide 197 × 596 (≈ 0.33 de ancho/alto); si los íconos
/// se ven aplastados o estirados, esta relación cambia.
const _relacionLlama = 0.33;

({int ancho, int alto, int lienzo}) _caja(String ruta) {
  final im = img.decodePng(File(ruta).readAsBytesSync())!;
  var minX = im.width, minY = im.height, maxX = -1, maxY = -1;
  for (final p in im) {
    final visible = p.a > 0 && !(p.r > 245 && p.g > 245 && p.b > 245);
    if (!visible) continue;
    if (p.x < minX) minX = p.x;
    if (p.x > maxX) maxX = p.x;
    if (p.y < minY) minY = p.y;
    if (p.y > maxY) maxY = p.y;
  }
  return (ancho: maxX - minX + 1, alto: maxY - minY + 1, lienzo: im.height);
}

void main() {
  const iconos = {
    'assets/brand/icono_app.png': (0.6, 0.8),
    'assets/brand/icono_adaptivo_fg.png': (0.5, 0.66),
    'assets/brand/icono_web.png': (0.8, 0.96),
    'web/icons/Icon-512.png': (0.8, 0.96),
    'web/icons/Icon-192.png': (0.8, 0.96),
    'web/icons/Icon-maskable-512.png': (0.5, 0.7),
    'web/icons/Icon-maskable-192.png': (0.5, 0.7),
  };
  iconos.forEach((ruta, rango) {
    test('$ruta conserva la proporción y el margen de la llama', () {
      final c = _caja(ruta);
      expect(c.ancho / c.alto, closeTo(_relacionLlama, 0.02));
      expect(c.alto / c.lienzo, inInclusiveRange(rango.$1, rango.$2));
    });
  });
}
