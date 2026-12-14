# Guía de diseño de UES Rutas

Dirección visual de la app desde el rediseño de diciembre de 2026. Complementa
`docs/IDENTIDAD-UES.md` (colores, tipografía y logo institucionales). Todo cambio de
interfaz, de personas o de agentes, debe respetar esta guía.

## Idea central

UES Rutas es una herramienta **del campus**, no una app de transporte. Debe sentirse
institucional, cálida y tranquila: el mapa es el protagonista, la interfaz se aparta y el
color vino da identidad. Nadie debería confundirla con otras apps de rutas de la ciudad.

## Estructura

- Cuatro pestañas en la **barra inferior**: **Mapa · Explorar · Avisos · Perfil**
  (`lib/core/barra_navegacion.dart`, `StatefulShellRoute` en `lib/core/router.dart`).
- Cada pestaña conserva su estado. Las pantallas de detalle (ruta, ficha de espacio,
  docente, credencial, ajustes, inicio de sesión) se abren **encima**, a pantalla
  completa, sin la barra.
- **Mapa:** sello "UES Rutas" arriba a la izquierda, aviso destacado como chip compacto
  debajo y controles agrupados en una cápsula arriba a la derecha
  (`GrupoControlesMapa`). Abajo, la hoja con el buscador "¿A dónde vas?" y los chips de
  categorías.
- **Explorar:** categorías en tarjetas con su conteo y la lista de lugares; búsqueda
  completa (lugares y docentes).
- **Avisos:** lista de avisos con insignia de no leídos en la pestaña.
- **Perfil:** sesión, credencialización, atención (WhatsApp y teléfono), ajustes y la
  versión con el aviso de prototipo.

## Color

| Uso | Color |
|---|---|
| Navegación activa, botones principales, enlaces, íconos de opciones | Vino (`cs.primary`) |
| Ruta, ubicación del usuario, destino, botón "Cómo llegar" | Naranja (`UesBrand.naranja`) |
| Fondos y tarjetas | Neutros cálidos (`UesBrand.neutro*` / `oscuro*`) |
| Categorías del mapa | `CategoriaMapa.color` (solo en íconos, puntos y chips) |

- En modo oscuro el primario es un rosa vino claro (`#F2A7BA`) para mantener contraste.
- Las barras superiores son **claras** (mismo fondo que la pantalla) con título grande.
  El color va en el contenido, no en franjas.

## Forma

- Esquinas: 20–24 px en hojas, tarjetas destacadas y cápsulas; 14 px en campos y botones;
  píldora (999) en chips.
- Sombras suaves y cortas (`elevation` 3–4, `Colors.black38`) solo en lo que flota sobre
  el mapa. El resto usa borde `outlineVariant`, sin sombra.
- Íconos de opciones dentro de un cuadro redondeado con el color al 10–14 %.

## Movimiento

Ligero y con propósito. Tokens en `lib/core/movimiento.dart`; componentes en
`lib/core/animaciones.dart`.

| Momento | Cómo | Duración |
|---|---|---|
| Cambio de pestaña | `TransicionPestanas`: fundido desde 40 % y 1 % de desplazamiento | 200 ms |
| Listas y chips al aparecer | `AparicionEscalonada`: fundido + 8 px hacia arriba, 35 ms entre elementos, máximo 8 escalonados | 220–500 ms |
| Contenido de la hoja | `TransicionesUes.fadeThrough` | 300 ms |
| Pin seleccionado | crece con `Movimiento.rebote` | 300 ms |
| Insignia de avisos | `InsigniaLatido`: late una vez si sube el número | 300 ms |
| Presionar | `Presionable` (escala 0.96) | 100 ms |

Reglas:
- **Todo** respeta "reducir movimiento" (`Movimiento.reducido` / `Movimiento.de`): sin
  animación, el cambio es inmediato.
- Nada en bucle salvo indicadores de carga, y solo si `Movimiento.buclesPermitidos`.
- Nada que mueva el texto que alguien está leyendo ni que retrase una acción.

## No hacer

- Menú lateral (☰) o una pastilla de acción centrada arriba del mapa.
- Barras superiores o encabezados de color sólido, o bloques de color pegados a los
  campos de formulario.
- Botones redondos sueltos y dispersos sobre el mapa: van en la cápsula.
- Naranja como fondo de barras, tarjetas o pantallas.
- Animaciones de más de 500 ms en la interfaz (las del mapa y la ruta tienen sus propios
  tokens) o que ignoren "reducir movimiento".

## Verificación

- Pruebas de accesibilidad (`test/a11y_test.dart`): tamaño de toque, etiquetas y
  contraste, en claro y oscuro, para cada pantalla nueva.
- Revisar en tamaño de teléfono (390 × 844) en claro y oscuro antes de integrar.

## Íconos (tarea 48, parte 1)

- Set único: **Lucide** (`lucide_icons_flutter`, licencia ISC/MIT), trazo uniforme. Phosphor se
  descartó porque su paquete no compila con Flutter 3.47 (`IconData` es `final`).
- Ya migrados: categorías del mapa (`CategoriaMapa`), barra inferior y categorías de avisos.
- Pendiente: íconos sueltos de `Icons.*` en pantallas (búsqueda, cerrar, pasos de ruta, perfil) y
  fondo circular suave por categoría. Detalles de plantilla por revisar: sombras genéricas.
