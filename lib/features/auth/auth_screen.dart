import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/brand.dart';
import '../../core/config.dart';
import '../../core/movimiento.dart';

/// Stub de inicio de sesión. Detrás del feature flag `AUTH_ENABLED`.
///
/// Implementa el envío de código OTP por correo con Supabase. **Todavía NO**
/// restringe por dominio institucional ni por matrícula: eso depende de la API
/// que defina el área de TI de la UES.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  bool _enviando = false;
  String? _mensaje;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (!AppConfig.supabaseConfigurado) {
      setState(() => _mensaje =
          'Supabase no está configurado. Corre la app con --dart-define de '
              'SUPABASE_URL y SUPABASE_ANON_KEY.');
      return;
    }
    setState(() {
      _enviando = true;
      _mensaje = null;
    });
    try {
      await Supabase.instance.client.auth.signInWithOtp(
        email: _email.text.trim(),
        shouldCreateUser: true,
      );
      setState(() =>
          _mensaje = 'Te enviamos un enlace / código a ${_email.text.trim()}.');
    } on AuthException catch (e) {
      setState(() => _mensaje = e.message);
    } catch (e) {
      setState(() => _mensaje = 'No se pudo enviar: $e');
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        scrolledUnderElevation: 0,
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Encabezado vino con el logo: identidad sin bloques de color
          // pegados a los campos.
          Container(
            padding: EdgeInsets.fromLTRB(
                24, MediaQuery.paddingOf(context).top + 64, 24, 56),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: oscuro
                    ? const [Color(0xFF4A0C22), Color(0xFF2C0814)]
                    : const [UesBrand.vino, UesBrand.vinoOscuro],
              ),
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(32)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SvgPicture.asset(
                  'assets/brand/ues_horizontal_blanco.svg',
                  width: 180,
                  semanticsLabel: 'Universidad Estatal de Sonora',
                ),
                const SizedBox(height: 24),
                Text('Inicia sesión',
                    style: tt.headlineSmall?.copyWith(color: Colors.white)),
                const SizedBox(height: 6),
                Text(
                  'Sin contraseñas: te enviamos un código a tu correo.',
                  style: tt.bodyMedium
                      ?.copyWith(color: Colors.white.withValues(alpha: 0.88)),
                ),
              ],
            ),
          ),
          Transform.translate(
            offset: const Offset(0, -28),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Material(
                color: Theme.of(context).cardTheme.color ?? cs.surface,
                elevation: 3,
                shadowColor: Colors.black26,
                borderRadius: BorderRadius.circular(24),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Correo institucional', style: tt.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        'Usa tu correo @${AppConfig.dominioInstitucional}.',
                        style:
                            tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        decoration: const InputDecoration(
                          labelText: 'correo@ues.mx',
                          prefixIcon: Icon(Icons.mail_outline),
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _enviando ? null : _enviar,
                        child: _enviando
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Enviar código'),
                      ),
                      AnimatedSize(
                        duration: Movimiento.de(context, Movimiento.media),
                        curve: Movimiento.entrada,
                        child: _mensaje == null
                            ? const SizedBox(width: double.infinity)
                            : Container(
                                margin: const EdgeInsets.only(top: 16),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: cs.primaryContainer
                                      .withValues(alpha: 0.6),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(_mensaje!, style: tt.bodyMedium),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
            child: Text(
              'Nota: la validación de que el correo pertenezca a la UES (o el '
              'inicio de sesión por matrícula) se conectará cuando la '
              'Universidad proporcione el método oficial.',
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}
