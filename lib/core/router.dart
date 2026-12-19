import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../design_system/catalogo_screen.dart';
import '../design_system/widgets.dart';
import '../features/ajustes/ajustes_screen.dart' deferred as ajustes;
import '../features/auth/auth_screen.dart' deferred as auth;
import '../features/busqueda/busqueda_screen.dart';
import '../features/credencializacion/credencializacion_screen.dart'
    deferred as credencial;
import '../features/docente/docente_screen.dart' deferred as docente;
import '../features/espacio/espacio_screen.dart';
import '../features/explorar/explorar_screen.dart';
import '../features/home/mapa_home_screen.dart';
import '../features/notificaciones/notificaciones_ajustes_screen.dart'
    deferred as notifajustes;
import '../features/notificaciones/notificaciones_screen.dart';
import '../features/perfil/perfil_screen.dart';
import '../features/ruta/ruta_screen.dart';
import 'barra_navegacion.dart';
import 'carga_diferida.dart';

final _raiz = GlobalKey<NavigatorState>(debugLabel: 'raiz');

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _raiz,
    initialLocation: '/',
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('UES Rutas')),
      body: EstadoVacio(
        icono: Icons.explore_off_outlined,
        titulo: 'No encontramos esa página',
        descripcion: 'El enlace puede estar mal escrito o ya no existe.',
        accion: FilledButton(
          onPressed: () => context.go('/'),
          child: const Text('Ir al inicio'),
        ),
      ),
    ),
    routes: [
      // Las cuatro pestañas de la barra inferior. Todo lo demás se abre
      // encima, a pantalla completa (navegador raíz).
      StatefulShellRoute.indexedStack(
        builder: (c, s, shell) => EstructuraPestanas(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/', builder: (c, s) => const MapaHomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/explorar',
              builder: (c, s) => const ExplorarScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/notificaciones',
              builder: (c, s) => const NotificacionesScreen(),
              routes: [
                GoRoute(
                  path: 'ajustes',
                  parentNavigatorKey: _raiz,
                  builder: (c, s) => CargaDiferida(
                      cargar: notifajustes.loadLibrary,
                      construir: () =>
                          notifajustes.NotificacionesAjustesScreen()),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/perfil',
              builder: (c, s) => const PerfilScreen(),
            ),
          ]),
        ],
      ),
      GoRoute(
        path: '/credencializacion',
        builder: (c, s) => CargaDiferida(
            cargar: credencial.loadLibrary,
            construir: () => credencial.CredencializacionScreen()),
      ),
      GoRoute(
        path: '/ajustes',
        builder: (c, s) => CargaDiferida(
            cargar: ajustes.loadLibrary,
            construir: () => ajustes.AjustesScreen()),
      ),
      GoRoute(
        path: '/auth',
        builder: (c, s) => CargaDiferida(
            cargar: auth.loadLibrary, construir: () => auth.AuthScreen()),
      ),
      GoRoute(
        path: '/buscar',
        builder: (c, s) =>
            BusquedaScreen(consultaInicial: s.uri.queryParameters['q']),
      ),
      GoRoute(
        path: '/espacio/:id',
        builder: (c, s) => EspacioScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/docente/:id',
        builder: (c, s) => CargaDiferida(
          cargar: docente.loadLibrary,
          construir: () => docente.DocenteScreen(id: s.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/ruta',
        builder: (c, s) {
          final q = s.uri.queryParameters;
          return RutaScreen(
            destinoId: q['destino'] ?? 'lug_acceso_principal',
            origenId: q['origen'] ?? 'lug_acceso_principal',
            accesibleInicial: q['accesible'] == '1',
          );
        },
      ),
      GoRoute(
        path: '/catalogo',
        builder: (c, s) => const CatalogoScreen(),
      ),
    ],
  );
});
