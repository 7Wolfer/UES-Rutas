# Reglas para los agentes que trabajan en UES Rutas

Este archivo lo lee cada agente al iniciar su turno. El trabajo se organiza en el
**centro de control de Notion** ("UES Rutas — Centro de control", workspace de Dilan).

## Bases de datos de Notion

| Base | Data source | Para qué |
|---|---|---|
| Roadmap | `collection://435b531f-3e8c-81bb-9035-000be00f7931` | Tareas. Fuente de verdad del trabajo. |
| Bitácora de turnos | `collection://435b531f-3e8c-81fd-98f1-000bee8ea3fc` | Una fila por turno. |
| Necesito de Dilan | `collection://435b531f-3e8c-8115-b7fb-000bdde5ac6c` | Lo que solo Dilan puede hacer o conseguir. |
| Novedades | `collection://435b531f-3e8c-8182-87e4-000bdc565a1a` | Cambios visibles, en lenguaje sencillo. |
| Decisiones | `collection://435b531f-3e8c-8133-ac83-000b1e4a7f60` | Decisiones técnicas o de producto. |

Página principal: `435b531f3e8c81b8b690d1fab8ce530c`. Tiene el cuadro verde "Estado actual",
el Historial de cambios, la base Métricas del proyecto (`collection://443b531f-3e8c-8181-ade3-000b12203ca9`)
y un panel de gráficas.

## Un turno, paso a paso

1. **Elegir tarea:** en el Roadmap, la de menor *Orden* con Estado = "Por hacer". Ignorar
   "Bloqueada", "En revisión" y "Hecha". Si hay una "En curso" de más de 12 h, retomarla.
   Marcarla "En curso" antes de empezar.
2. **Implementar** solo esa tarea, siguiendo su Descripción, Archivos y Criterio de aceptación,
   y las convenciones de `docs/DESARROLLO.md` (español en dominio y UI, Riverpod sin codegen,
   go_router, datos por repositorio). Si toca la interfaz, seguir `docs/DISENO.md`
   (estructura de pestañas, vino protagonista, movimiento ligero, lo que no se hace).
3. **Verificar:** `dart analyze` sin avisos y `flutter test` completo en verde. Si la tarea
   toca la web, `flutter build web --release` debe compilar.
4. **Integrar:**
   - Tipo `auto` + verificación en verde → commit a `main` y push; luego
     `bash scripts/publicar_web.sh`.
   - Tipo `revisión`, o verificación en rojo, o duda → rama `agente/<ID>-<slug>` y push de la
     rama; Estado "En revisión" (o "Por hacer" si falló sin avance útil) con una nota.
5. **Registrar en Notion:**
   - Roadmap: Estado "Hecha", *Commit* (URL del commit en GitHub) y *Cerrada el*.
   - Bitácora: nueva fila con Turno (título corto), Fecha y hora, Resultado, Tarea (relación),
     Resumen en lenguaje sencillo (2–4 líneas), Pruebas (p. ej. "61 en verde"), Commit o rama,
     Web publicada, Quién = "Agente en la nube".
   - Novedades: solo si el cambio se nota en la app.
   - Necesito de Dilan: si algo bloquea la tarea; enlazarla en *Necesita de Dilan* y poner la
     tarea en "Bloqueada". Explicar paso a paso qué debe hacer Dilan.
   - Decisiones: si se eligió entre alternativas relevantes.
   - Estado actual: editar **solo** el cuadro verde con `update_content` (buscar y reemplazar
     su texto). **Nunca** usar `replace_content` en la página principal: borra columnas, guías y
     gráficas y manda las bases a la papelera (pasó el 14 dic 2026). El cuadro tiene 4 líneas fijas
     (Avance, Pruebas, Web, Último turno) y se **reemplazan**; no se agrega historial.
   - Si la tarea quedó "Hecha": agregar una línea con fecha al final de la semana actual en
     "Historial de cambios" (`insert_content`) y una fila en Métricas del proyecto con Fecha,
     Pruebas en verde y Tareas hechas (total acumulado).
6. Si no hay tareas disponibles: fila en la Bitácora con Resultado "⏭️ Sin tareas" y terminar.
   No repetir tareas "En revisión" ni crear otra rama para una tarea que ya tiene rama.
7. Si una base de Notion no responde o está en la papelera: no rehacer trabajo; anotarlo en
   "Necesito de Dilan" una sola vez y terminar el turno.

## Reglas que nunca se rompen

- Nunca subir secretos (claves, `env.json`, `~/.config/...`), ni
  `scripts/datos/plano_campus_fuente.jpeg` (plano oficial a resolución completa).
- Nunca `git push --force`, reescribir historial, borrar ramas ajenas ni tocar `.github/`.
- Una sola tarea por turno. No cambiar el alcance de una tarea sin anotarlo.
- Commits en español, en presente o infinitivo, sin líneas `Co-Authored-By` ni menciones a
  herramientas de IA. Autor: el mismo de los commits anteriores (`git log -1 --format='%an <%ae>'`).
- No agregar dependencias nativas, permisos de plataforma, cambios de firma o de esquema de base
  de datos directo a `main`: siempre por rama.
- No escribir contraseñas en ningún sitio. Si una tarea necesita credenciales, pedirlas en
  "Necesito de Dilan".
- Si las pruebas existentes fallan antes de empezar, la tarea del turno es repararlas.
