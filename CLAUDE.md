# CLAUDE.md — Reglas del proyecto

**Gastrópolis**: juego de gestión de restaurantes para móvil (en horizontal), hecho con
**Godot 4.5** (GDScript, renderizador *GL Compatibility*). Repositorio
`Fercho-93/Gastropolis`. Se juega en el navegador gracias a GitHub Pages:

- Versión estable (rama `main`): https://fercho-93.github.io/Gastropolis/
- Versiones de prueba (una por rama): https://fercho-93.github.io/Gastropolis/pruebas/

**Idioma:** todo en **español de España**: textos del juego, comentarios, documentación,
mensajes de commit, issues y pull requests. Los identificadores de código (funciones,
variables de motor) pueden ir en inglés; los datos del juego (`nombre`, `rol`...) ya están
en español y se siguen así.

## Equipo y responsabilidades

| Rol | Quién | Qué hace |
|---|---|---|
| Dirección, diseño, producción y QA | El dueño del repo | Decide qué se hace y su prioridad, prueba en el móvil y aprueba |
| Programación, arte técnico y documentación | Claude | Diseña la solución, la programa, la prueba y la documenta |

Claude propone; el dueño decide. Si una petición choca con el diseño ya acordado
(`docs/GDD.md`, `docs/MOBILIARIO.md`), se avisa antes de cambiarlo.

## Flujo de trabajo

1. **Tarea → Issue.** Cada petición es un issue de GitHub con su **área**, su **tipo** y,
   si toca, su **hito**. Si llega una petición por chat sin issue, se trabaja igual, pero
   se resume en el PR qué se pidió y por qué.
2. **Rama.** Nunca se trabaja directamente sobre `main`: `main` debe ser **siempre
   jugable**, porque cada push a `main` se publica en la web. Una rama por tarea (o por
   grupo pequeño de tareas relacionadas).
3. **Pruebas.** Antes de subir: se ejecutan las pruebas (ver abajo) y se añaden pruebas
   nuevas para la lógica nueva. Un cambio visual se comprueba con capturas.
4. **Versión de prueba.** Cada push a una rama pasa las pruebas y publica esa rama en
   `…/Gastropolis/pruebas/<rama>/` (la `/` del nombre pasa a `-`). Si falla una prueba,
   no se publica.
5. **Pull Request** contra `main`, con la plantilla de `.github/pull_request_template.md`:
   qué cambia para el jugador, **qué probar en el móvil y cómo llegar a ello con el menú de
   pruebas**, capturas, issues que cierra (`Cierra #N`). El enlace a la versión de prueba lo
   deja solo un comentario automático en el PR.
6. **Aprobación.** El dueño juega la versión de prueba en el móvil y, si está bien,
   fusiona. Al fusionar se publica la versión estable y, al borrar la rama, su versión de
   prueba desaparece.
7. **Hito cerrado.** Cuando se terminan los issues de un hito: etiqueta de versión
   (`v0.N`), entrada en `CHANGELOG.md` y partida de prueba completa en el móvil.

## Organización de GitHub

- **Etiquetas de área** (`área: …`): clientes, personal, cocina, economía, construcción,
  barrio, gestor, gráficos, interfaz, técnico.
- **Etiquetas de tipo** (`tipo: …`): función, error, equilibrio, arte, deuda técnica,
  documentación.
- **Prioridad** (`prioridad: …`): alta, media, baja.
- **Hitos** = los hitos de la hoja de ruta del GDD (apartado 9).
- **Plantillas de issue** en `.github/ISSUE_TEMPLATE/`: función nueva, error, ajuste de
  equilibrio.
- **Publicación**: `.github/workflows/publicar.yml` con los scripts de `.github/scripts/`
  (`exportar.sh`, `desplegar.sh`, `comentar.sh`). GitHub Pages sirve la rama `gh-pages`,
  que se rehace en cada publicación (un solo commit): no se toca a mano.

## Cómo se prueba (QA)

- **Apps a pantalla completa:** la estable (`…/Gastropolis/`) y «Gastrópolis Prueba»
  (`…/Gastropolis/pruebas/ultima/`, copia fija de la última rama publicada) se instalan en el
  móvil desde Safari/Chrome («Añadir a pantalla de inicio»). El manifiesto de la app se
  corrige al exportar para que abra `./` (index.html), no el archivo del commit.
- **Versión visible:** abajo a la izquierda, siempre: canal (`estable`, `prueba`, `local`),
  rama, commit y fecha. Lo escribe la publicación en `game/build_info.gd`; el archivo del
  repositorio dice `local`.
- **Menú de pruebas** (`game/debug/debug_tools.gd`, autoload `DebugTools`): botón
  **Pruebas** en el borde izquierdo, en todas las versiones salvo la estable. Adelantar el
  tiempo, velocidades x8/x16, dinero, reputación, clientes, críticos, cumpleaños,
  inspecciones, guardar/cargar/borrar partidas, volver al menú y **situaciones preparadas** (restaurante montado, local vacío, hora punta de
  comida y cena, al borde de la quiebra). La lógica está en
  `game/simulation/debug_actions.gd` (probada en `game/tests`) y en `Game.fast_forward` /
  `Game.start_scenario`.
- **Regla:** cuando una función nueva tarde en verse jugando normalmente, se añade al menú
  el atajo o la situación preparada para llegar a ella, y se explica en el PR.
- **Capturas sin móvil** (sesiones en la nube): `xvfb-run -s "-screen 0 1280x720x24" godot
  --path game --rendering-driver opengl3 -s <script>` con un script que cambie de escena,
  use `DebugTools` y guarde `get_viewport().get_texture().get_image()` en PNG.

## Comandos

```bash
# Pruebas (desde la raíz del repo). Deben pasar siempre antes de un push.
godot --headless --path game -s res://tests/run_tests.gd

# Más rápido: en cuatro partes a la vez (hay que mirar el resultado de las cuatro)
for k in 1 2 3 4; do godot --headless --path game -s res://tests/run_tests.gd -- --parte=$k/4 & done; wait

# Primera vez en una máquina nueva: importar el proyecto
godot --headless --path game --import
```

Si `godot` no está instalado (sesiones en la nube), se descarga el binario de Linux de
`https://github.com/godotengine/godot/releases/download/4.5-stable/Godot_v4.5-stable_linux.x86_64.zip`,
igual que hace `.github/workflows/publicar.yml`.

## Estructura del código

```
game/
  simulation/  lógica pura, sin gráficos (reloj, clientes, personal, cocina, economía...)
  data/        contenido en JSON (recetas, ingredientes, muebles, barrios, perfiles...)
  scenes/      escenas visuales: inicio, mundo 3D, personajes, modo construcción
  ui/          interfaz: HUD, ordenador del despacho, panel de construcción, diálogos
  audio/       sonido: autoload Audio, reglas de mezcla (AudioMix) y los .ogg en audio/sonidos/
  debug/       menú de pruebas (solo en versiones de prueba) y medidor de rendimiento
  tests/       pruebas automáticas (run_tests.gd)
  build_info.gd  versión del juego (la reescribe la publicación)
tools/
  sonidos/       preparar_elevenlabs.py (bucles y niveles de los sonidos) y README con las descripciones usadas
  texturas/      pintar.py: pinceladas, adoquines, losas y manchas de `scenes/world3d/texturas/`
docs/
  GDD.md         documento de diseño: la "biblia" del juego
  MOBILIARIO.md  diseño detallado de muebles, colecciones y ambiente
```

### Áreas del juego y dónde viven

| Área | Código principal | Datos | Diseño |
|---|---|---|---|
| Clientes (IA) | `simulation/restaurant_sim.gd`, `population.gd`, `neighbor.gd`, `person_sheet.gd`, `satisfaction.gd` | `perfiles.json`, `rasgos.json`, `demand.json` | GDD 5.1.1, 5.7 |
| Personal (IA) | `simulation/staff_member.gd`, `schedule.gd`, `restaurant_sim.gd` | — | GDD 5.4 |
| Cocina e inventario | `simulation/kitchen.gd`, `recipe_steps.gd` (pasos de cada receta), `manager_cooking.gd` (el gestor cocinando), `inventory.gd`, `suppliers.gd` (a quién se compra), `pantry.gd` (lotes, sitio, cajas), `prepared_dishes.gd` (platos hechos), `recipe_costing.gd`; `scenes/characters/bot_cooking.gd` (gestos y utensilios), `scenes/world3d/dish_models.gd` (platos), `kitchen_view.gd` (lo que está al fuego y en el pase); `ui/pantry_section.gd`, `ui/kitchen_section.gd` | `recipes.json`, `cocina_pasos.json`, `ingredients.json`, `proveedores.json`, `despensa.json` | GDD 5.5, 5.6 |
| Economía y finanzas | `simulation/restaurant_sim.gd`, `ui/day_report.gd` | `restaurant_start.json`, `locales.json` | GDD 5.9 |
| Construcción y mobiliario | `simulation/restaurant_layout.gd`, `local_expansion.gd`, `room_presets.gd` (habitaciones hechas), `room_door.gd` (dónde va la puerta), `room_review.gd` (qué está mal y cómo se arregla), `scenes/build/`, `ui/build_panel.gd` | `muebles.json`, `colecciones.json`, `habitaciones.json`, `suelos.json`, `paredes.json` | GDD 5.3, MOBILIARIO.md |
| Baños | `simulation/bathrooms.gd`, `customers.gd`, `scenes/world3d/bathroom_models.gd`, `bathroom_view.gd` | `muebles.json`, `clientes_ia.json` | GDD 5.3 |
| Barrio | `simulation/population.gd`, `restaurant_sim.gd` | `barrios.json` | GDD 5.1 |
| Partidas y menús | `simulation/save_game.gd` (qué se guarda), `simulation/save_library.gd` (los guardados de cada partida en `user://partidas`), `simulation/game.gd` (cuándo se guarda), `scenes/start/` (menú principal, elegir barrio y local), `ui/save_browser.gd`, `ui/game_menu.gd` | — | GDD 10 |
| Gestor (avatar) | `simulation/manager.gd`, `mover.gd` | — | GDD 2, 5.4.1 |
| Gráficos y cámara | `scenes/world3d/` (muebles: `furniture_models.gd`, `table_models.gd`, `decor_models.gd`, `kitchen_models.gd`, `room_models.gd`, `fixture_models.gd`, `shapes.gd`, `mesh_merge.gd`; aspecto de cuadro: `paint_look.gd`; entorno: `meadow.gd` y sus `.gdshader`), `scenes/characters/` | `acabados.json`, `iluminacion.json` | GDD 6, MOBILIARIO 7 |
| Interfaz | `ui/` | `ui/theme/` | GDD 7 |
| Sonido | `audio/audio.gd`, `audio/audio_mix.gd` | `audio.json`, `audio/sonidos/` | GDD 6, 10 |

## Reglas de arquitectura

1. **La simulación no conoce la parte visual.** Nada en `simulation/` usa nodos de
   escena ni interfaz. Las escenas leen el estado y escuchan señales.
2. **Todo el contenido es dato.** Recetas, muebles, perfiles, precios y parámetros de
   equilibrio van en `game/data/*.json`, no escritos a mano en el código. Si se añade un
   número "de diseño" (paciencia, precios, probabilidades), mejor en un JSON.
3. **La simulación se prueba sin pantalla.** Toda lógica nueva lleva su prueba en
   `game/tests/`.
4. **Archivos pequeños y con un solo tema.** `restaurant_sim.gd` (~2.900 líneas) y
   `restaurant_layout.gd` (~1.400) ya son demasiado grandes: un sistema nuevo va en su
   propio archivo (por ejemplo `simulation/customers.gd`), no se añade a ellos. Cuando se
   toque mucho una parte suya, se aprovecha para extraerla, sin cambiar el comportamiento.
5. **Pensado para el móvil.** Pantalla horizontal, controles táctiles (un dedo, pellizco,
   dos dedos para girar), rendimiento de navegador móvil (*GL Compatibility*, poca
   geometría).

**Partidas guardadas:** si se añade estado que dura (un sistema nuevo, un dato del jugador),
se añade también a `SaveGame.serialize`/`restore` y a `test_save_and_load`. Si cambia el
formato, se sube `SaveGame.VERSION` y se adaptan las partidas antiguas al cargarlas.

## Estilo de código

- GDScript con tipos (`var x: int`, `-> void`), tabuladores, `class_name` en las clases.
- Comentarios de documentación con `##` en español, explicando el **porqué**.
- Constantes en MAYÚSCULAS; diccionarios de catálogo como `id -> [nombre, descripción]`.

## Commits y documentación

- Mensaje de commit en español, del tipo **`Área: qué cambia para el jugador`**
  (p. ej. `Mobiliario: ambiente por mesa, comodidad y colecciones`).
- Al terminar una función: actualizar `docs/GDD.md` → apartado **10. Estado actual**, y
  el documento de diseño del área si cambian reglas o fórmulas.
- Al cerrar un hito: entrada en `CHANGELOG.md`.
- El `README.md` se actualiza si cambian los controles o la forma de jugar.
