import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'notificaciones_service.dart';
import 'ubicacion_service.dart';

/// Resultado de pedir un permiso del sistema.
enum ResultadoPermiso { concedido, denegado, bloqueado, noDisponible }

/// Punto único para pedir permisos del sistema. Solo se llama a raíz de una
/// acción del usuario (nunca al arrancar ni en `build`), y siempre después de
/// mostrar la explicación previa.
class PermisosService {
  const PermisosService();

  Future<ResultadoPermiso> pedirUbicacion() async {
    final r = await UbicacionService.instance.localizar();
    return switch (r.estado) {
      EstadoUbicacion.ok => ResultadoPermiso.concedido,
      EstadoUbicacion.permisoDenegado => ResultadoPermiso.denegado,
      EstadoUbicacion.permisoBloqueado => ResultadoPermiso.bloqueado,
      EstadoUbicacion.servicioApagado ||
      EstadoUbicacion.error =>
        ResultadoPermiso.noDisponible,
    };
  }

  Future<ResultadoPermiso> pedirNotificaciones() async {
    final ok = await NotificacionesService.instance.pedirPermiso();
    return ok ? ResultadoPermiso.concedido : ResultadoPermiso.denegado;
  }
}

final permisosServiceProvider =
    Provider<PermisosService>((ref) => const PermisosService());
