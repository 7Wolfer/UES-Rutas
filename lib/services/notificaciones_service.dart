import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Envoltura sobre `flutter_local_notifications`. Solo notificaciones **locales**
/// del dispositivo; el envío push remoto (FCM) es una fase posterior.
class NotificacionesService {
  NotificacionesService._();
  static final NotificacionesService instance = NotificacionesService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _listo = false;

  /// Se llama con la ruta guardada en la notificación cuando la persona la toca
  /// con la app abierta o en segundo plano.
  void Function(String ruta)? alTocar;

  static const _canal = AndroidNotificationChannel(
    'avisos_ues',
    'Avisos UES',
    description: 'Avisos importantes, eventos y cambios de accesos del campus.',
    importance: Importance.high,
  );

  Future<void> init() async {
    if (_listo || kIsWeb) return;
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('ic_stat_ues'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );
    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (r) {
        final ruta = r.payload;
        if (ruta != null && ruta.isNotEmpty) alTocar?.call(ruta);
      },
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_canal);
    _listo = true;
  }

  /// Ruta de la notificación que abrió la app desde cero (si la hubo).
  Future<String?> rutaDeLanzamiento() async {
    if (kIsWeb) return null;
    try {
      await init();
      final d = await _plugin.getNotificationAppLaunchDetails();
      if (d?.didNotificationLaunchApp ?? false) {
        return d?.notificationResponse?.payload;
      }
    } catch (_) {}
    return null;
  }

  /// Si las notificaciones están permitidas, sin abrir ningún diálogo.
  /// `null` cuando no se puede saber (web u otras plataformas).
  Future<bool?> permitidas() async {
    if (kIsWeb) return null;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) return await android.areNotificationsEnabled();
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) return (await ios.checkPermissions())?.isEnabled;
    } catch (_) {}
    return null;
  }

  /// Pide permiso de notificaciones (iOS y Android 13+).
  Future<bool> pedirPermiso() async {
    if (kIsWeb) return false;
    final ios = await _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    final android = await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    return ios ?? android ?? false;
  }

  Future<void> mostrar({
    required int id,
    required String titulo,
    required String cuerpo,
    String? payload,
  }) async {
    if (kIsWeb) return;
    await init();
    await _plugin.show(
      id,
      titulo,
      cuerpo,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _canal.id,
          _canal.name,
          channelDescription: _canal.description,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      payload: payload,
    );
  }
}
