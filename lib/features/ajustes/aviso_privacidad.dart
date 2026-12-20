/// Texto del aviso de privacidad (BORRADOR). Se muestra en la app y se
/// publica como `web/privacidad.html`; ambos deben decir lo mismo.
/// Pendiente de revisión jurídica de la UES antes de publicarse en tiendas.
class SeccionAviso {
  const SeccionAviso(this.titulo, this.texto);
  final String titulo;
  final String texto;
}

const String avisoBorrador =
    'Borrador pendiente de revisión jurídica. Aún no es el aviso oficial.';

const List<SeccionAviso> avisoPrivacidad = [
  SeccionAviso(
    'Quién es responsable',
    'UES Rutas es un prototipo de orientación en el campus Hermosillo de la '
        'Universidad Estatal de Sonora, desarrollado como proyecto de '
        'prácticas profesionales. La UES definirá a la persona o área '
        'responsable cuando el aviso sea oficial.',
  ),
  SeccionAviso(
    'Qué datos usa la app',
    'La app funciona sin cuenta y sin pedirte datos personales. Solo si tú lo '
        'permites usa tu ubicación aproximada o precisa para mostrar tu punto '
        'en el mapa y trazar rutas desde donde estás.',
  ),
  SeccionAviso(
    'Qué no hacemos',
    'La ubicación se usa únicamente mientras la app está abierta y se procesa '
        'en tu dispositivo. No se guarda en servidores, no se comparte con '
        'terceros y no se usa con fines publicitarios.',
  ),
  SeccionAviso(
    'Avisos y notificaciones',
    'Si los activas, la app muestra avisos del campus como notificaciones '
        'locales en tu dispositivo. No se necesita enviar tu identidad para '
        'recibirlos.',
  ),
  SeccionAviso(
    'Datos guardados en tu dispositivo',
    'La app guarda en tu dispositivo tus preferencias (tema, tamaño de texto, '
        'vibración, categorías ocultas y si ya viste la bienvenida). Puedes '
        'borrarlas desinstalando la app o limpiando sus datos.',
  ),
  SeccionAviso(
    'Mapas de terceros',
    'El mapa descarga teselas de OpenStreetMap, que puede registrar la '
        'dirección IP de tu conexión según su propia política.',
  ),
  SeccionAviso(
    'Tus derechos y cómo cambiar permisos',
    'Puedes activar o retirar los permisos en cualquier momento desde Ajustes '
        '→ Permisos y privacidad, o desde los ajustes del sistema. Los medios '
        'de contacto para ejercer tus derechos se publicarán en el aviso '
        'oficial.',
  ),
];
