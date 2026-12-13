import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/models.dart';

/// ¿Conviene abrir Apple Maps (iPhone, iPad, Mac) en vez de Google Maps?
bool get preferirAppleMaps =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.macOS;

/// Enlace universal (https) con indicaciones hasta [destino] en la app de
/// mapas del teléfono. Si la app no está instalada, abre la versión web.
Uri urlIndicaciones(Punto destino, {required bool apple}) {
  final coords = '${destino.lat},${destino.lng}';
  return apple
      ? Uri.https('maps.apple.com', '/', {'daddr': coords})
      : Uri.https('www.google.com', '/maps/dir/', {
          'api': '1',
          'destination': coords,
        });
}

/// Abre la app de mapas con indicaciones hasta [destino]. Si no se puede,
/// avisa con un mensaje breve.
Future<void> abrirIndicaciones(BuildContext context, Punto destino) async {
  final uri = urlIndicaciones(destino, apple: preferirAppleMaps);
  bool ok;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    ok = false;
  }
  if (ok || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('No se pudo abrir la app de mapas.')),
  );
}
