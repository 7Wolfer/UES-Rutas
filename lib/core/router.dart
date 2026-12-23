import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../design_system/catalogo_screen.dart';
import '../design_system/widgets.dart';
import '../features/ajustes/ajustes_screen.dart';
import '../features/ajustes/permisos_privacidad_screen.dart';
import '../features/aqui/aqui_screen.dart';
import '../features/auth/auth_screen.dart';
import '../features/bienvenida/bienvenida_controller.dart';
import '../features/bienvenida/bienvenida_screen.dart';
import '../features/busqueda/busqueda_screen.dart';
import '../features/credencializacion/credencializacion_screen.dart';
import '../features/docente/docente_screen.dart';
import '../features/espacio/espacio_screen.dart';
import '../features/evento/evento_screen.dart';
import '../features/explorar/explorar_screen.dart';
import '../features/home/mapa_home_screen.dart';
import '../features/navegacion/navegacion_screen.dart';
import '../features/notificaciones/notificaciones_ajustes_screen.dart';
import '../features/notificaciones/notificaciones_screen.dart';
import '../features/perfil/perfil_screen.dart';
import '../features/ruta/ruta_screen.dart';
import 'barra_navegacion.dart';

final _raiz = GlobalKey<NavigatorState>(debugLabel: 'raiz');

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _raiz,
    initialLocation: '/',
    // La bienvenida solo intercepta la raíz: los enlaces compartidos
    // (/espacio/..., /ruta?...) nunca se bloquean.
    redirect: (context, state) {
      if (state.uri.path == '/' && !bienvenidaVista(ref)) return '/bienvenida';
      return null;
    },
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
                  builder: (c, s) => const NotificacionesAjustesScreen(),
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
        path: '/bienvenida',
        builder: (c, s) => const BienvenidaScreen(),
      ),
      GoRoute(
        path: '/credencializacion',
        builder: (c, s) => const CredencializacionScreen(),
      ),
      GoRoute(
        path: '/ajustes',
        builder: (c, s) => const AjustesScreen(),
        routes: [
          GoRoute(
            path: 'permisos',
            builder: (c, s) => const PermisosPrivacidadScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/auth',
        builder: (c, s) => const AuthScreen(),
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
        builder: (c, s) => DocenteScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/aqui/:id',
        builder: (c, s) => AquiScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/evento/:id',
        builder: (c, s) => EventoScreen(id: s.pathParameters['id']!),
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
        path: '/navegar',
        builder: (c, s) {
          final q = s.uri.queryParameters;
          return NavegacionScreen(
            destinoId: q['destino'] ?? 'lug_acceso_principal',
            origenId: q['origen'] ?? 'lug_acceso_principal',
            accesible: q['accesible'] == '1',
            simulada: q['sim'] == '1',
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
