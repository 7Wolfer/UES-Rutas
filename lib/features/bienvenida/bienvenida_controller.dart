import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ajustes/settings_controller.dart';

/// Si la persona ya vio la pantalla de bienvenida (persistido).
const claveBienvenidaVista = 'bienvenida.vista';

bool bienvenidaVista(Ref ref) =>
    ref.read(sharedPrefsProvider).getBool(claveBienvenidaVista) ?? false;

Future<void> marcarBienvenidaVista(WidgetRef ref) =>
    ref.read(sharedPrefsProvider).setBool(claveBienvenidaVista, true);
