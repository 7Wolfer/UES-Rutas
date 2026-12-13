import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'brand.dart';

/// Tema de la app derivado de la identidad gráfica UES.
///
/// - `primary` = vino institucional → navegación activa, botones, enlaces.
/// - Naranja = acento de orientación: la ruta, tu ubicación, el destino y
///   "Cómo llegar". Nunca como fondo de barras (ver `docs/DISENO.md`).
/// - Tipografía: Montserrat (títulos) + Source Sans 3 (cuerpo), empaquetadas
///   como assets (ver `pubspec.yaml`) para no descargarlas en runtime.
abstract final class UesTheme {
  static const _titulos = 'Montserrat';
  static const _cuerpo = 'Source Sans 3';

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isLight = brightness == Brightness.light;
    final cs = isLight ? _lightScheme : _darkScheme;

    final typo = Typography.material2021(platform: TargetPlatform.iOS);
    final baseText = isLight ? typo.black : typo.white;
    final headings = baseText.apply(fontFamily: _titulos);
    final body = baseText.apply(fontFamily: _cuerpo);

    final textTheme = headings
        .copyWith(
          bodyLarge: body.bodyLarge,
          bodyMedium: body.bodyMedium,
          bodySmall: body.bodySmall,
          labelLarge: body.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
          labelMedium: body.labelMedium,
          labelSmall: body.labelSmall,
          titleMedium:
              headings.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          titleLarge:
              headings.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          headlineSmall:
              headings.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          headlineMedium:
              headings.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
        )
        .apply(bodyColor: cs.onSurface, displayColor: cs.onSurface);

    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      scaffoldBackgroundColor:
          isLight ? UesBrand.neutro0 : UesBrand.oscuroFondo,
      textTheme: textTheme,
      splashFactory: InkSparkle.splashFactory,
      // Transiciones nativas: "atrás predictivo" en Android y deslizar desde
      // el borde en iOS. En web, un fundido que no pelea con el gesto de
      // atrás del navegador.
      pageTransitionsTheme: kIsWeb
          ? PageTransitionsTheme(builders: {
              for (final p in TargetPlatform.values)
                p: const FadeForwardsPageTransitionsBuilder(),
            })
          : const PageTransitionsTheme(builders: {
              TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
              TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
              TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
              TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
              TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
              TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
            }),
      // Barras superiores claras (no bloques de color): las pestañas usan
      // el vino como acento.
      tabBarTheme: TabBarThemeData(
        labelColor: cs.primary,
        unselectedLabelColor: cs.onSurfaceVariant,
        indicatorColor: cs.primary,
        dividerColor: Colors.transparent,
        labelStyle: const TextStyle(
            fontFamily: _titulos, fontSize: 14, fontWeight: FontWeight.w700),
        unselectedLabelStyle: const TextStyle(
            fontFamily: _titulos, fontSize: 14, fontWeight: FontWeight.w600),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: isLight ? UesBrand.neutro0 : UesBrand.oscuroFondo,
        foregroundColor: cs.onSurface,
        surfaceTintColor: cs.primary,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: _titulos,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: cs.onSurface,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: UesBrand.vino,
          foregroundColor: Colors.white,
          disabledBackgroundColor: cs.onSurface.withValues(alpha: 0.12),
          minimumSize: const Size(0, 52),
          textStyle: const TextStyle(
            fontFamily: _titulos,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: cs.onSurface,
          side: BorderSide(color: cs.outline),
          minimumSize: const Size(0, 52),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: UesBrand.naranja,
        foregroundColor: Color(0xFF2A1200),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isLight ? Colors.white : UesBrand.oscuroSuperficie,
        indicatorColor: cs.primary.withValues(alpha: isLight ? 0.12 : 0.22),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: _cuerpo,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? cs.primary : cs.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? cs.primary : cs.onSurfaceVariant,
          );
        }),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: isLight ? Colors.white : UesBrand.oscuroSuperficie,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: cs.outlineVariant),
        ),
        margin: EdgeInsets.zero,
      ),
      chipTheme: ChipThemeData(
        showCheckmark: false,
        side: BorderSide(color: cs.outlineVariant),
        backgroundColor:
            isLight ? UesBrand.neutro50 : UesBrand.oscuroSuperficieAlta,
        selectedColor: cs.primary.withValues(alpha: 0.14),
        labelStyle:
            const TextStyle(fontFamily: _cuerpo, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isLight ? UesBrand.neutro50 : UesBrand.oscuroSuperficieAlta,
        hintStyle: TextStyle(color: cs.onSurfaceVariant),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: cs.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: cs.primary, width: 2),
        ),
      ),
      dividerTheme: DividerThemeData(color: cs.outlineVariant, thickness: 1),
      listTileTheme: const ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected)
                  ? cs.primary.withValues(alpha: isLight ? 0.12 : 0.24)
                  : null),
          foregroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected) ? cs.primary : cs.onSurface),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? Colors.white : null),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? cs.primary : null),
      ),
    );
  }

  static const ColorScheme _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: UesBrand.vino,
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFF7D9E1),
    onPrimaryContainer: UesBrand.vinoOscuro,
    secondary: UesBrand.naranjaOscuro,
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFFFE2CE),
    onSecondaryContainer: Color(0xFF5A2300),
    tertiary: Color(0xFF8A6A00),
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFFFE7A8),
    onTertiaryContainer: Color(0xFF3E2E00),
    error: UesBrand.error,
    onError: Colors.white,
    errorContainer: Color(0xFFF9DEDC),
    onErrorContainer: Color(0xFF410E0B),
    surface: UesBrand.neutro0,
    onSurface: UesBrand.neutro900,
    onSurfaceVariant: UesBrand.neutro700,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: UesBrand.neutro50,
    surfaceContainer: UesBrand.neutro50,
    surfaceContainerHigh: UesBrand.neutro100,
    surfaceContainerHighest: UesBrand.neutro100,
    outline: UesBrand.neutro300,
    outlineVariant: UesBrand.neutro200,
    shadow: Color(0x1A241F1B),
    scrim: Colors.black54,
    inverseSurface: UesBrand.neutro900,
    onInverseSurface: UesBrand.neutro50,
    inversePrimary: Color(0xFFFFB1C2),
  );

  static const ColorScheme _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFF2A7BA),
    onPrimary: Color(0xFF4A0A1E),
    primaryContainer: Color(0xFF6B1030),
    onPrimaryContainer: Color(0xFFFFD9E0),
    secondary: Color(0xFFFFB68C),
    onSecondary: Color(0xFF4A1C00),
    secondaryContainer: Color(0xFF7A3A06),
    onSecondaryContainer: Color(0xFFFFDCC6),
    tertiary: UesBrand.amarillo,
    onTertiary: Color(0xFF3A2A00),
    tertiaryContainer: Color(0xFF5E4600),
    onTertiaryContainer: Color(0xFFFFE7A8),
    error: Color(0xFFF2B8B5),
    onError: Color(0xFF601410),
    errorContainer: Color(0xFF8C1D18),
    onErrorContainer: Color(0xFFF9DEDC),
    surface: UesBrand.oscuroSuperficie,
    onSurface: UesBrand.oscuroTexto,
    onSurfaceVariant: UesBrand.oscuroTextoTenue,
    surfaceContainerLowest: UesBrand.oscuroFondo,
    surfaceContainerLow: UesBrand.oscuroSuperficie,
    surfaceContainer: UesBrand.oscuroSuperficieAlta,
    surfaceContainerHigh: Color(0xFF352E28),
    surfaceContainerHighest: Color(0xFF3F3830),
    outline: UesBrand.oscuroBorde,
    outlineVariant: Color(0xFF302A24),
    shadow: Colors.black,
    scrim: Colors.black87,
    inverseSurface: UesBrand.oscuroTexto,
    onInverseSurface: UesBrand.oscuroSuperficie,
    inversePrimary: UesBrand.vino,
  );
}
