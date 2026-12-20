# Encargo común para cada categoría

Analizas una lista de conceptos de gráficos y desarrollo de videojuegos («vocabulario para que
los juegos parezcan realistas») y decides, **concepto a concepto**, si tiene sentido en
Gastrópolis y cómo se aplicaría.

## El juego

- Gastrópolis: juego de gestión de restaurantes para **móvil en horizontal**, hecho con
  **Godot 4.5** (GDScript), renderizador **GL Compatibility** (WebGL 2), jugado **en el
  navegador del móvil** (GitHub Pages). Repositorio en `/home/user/Gastropolis`.
- Estilo visual: **3D low-poly, cuquis, colores pastel, vista isométrica** (cámara orbital
  con pellizco y giro de dos dedos). Personajes simples tipo muñeco o robot (`scenes/characters/bot.gd`).
  Lo importante es que el restaurante y su gente **se lean bien** en una pantalla pequeña y
  que el juego vaya fluido en un móvil normal.
- Código visual: `game/scenes/world3d/` (`restaurant_world.gd`, `light_cycle.gd`,
  `day_light.gd` con `data/iluminacion.json`, `iso_camera.gd`, `furniture_models.gd`,
  `decor_models.gd`, `facade_view.gd`, `room_finishes.gd`, `finish_textures.gd`,
  `street_life.gd`), `game/scenes/characters/`, `game/ui/`. Diseño: `docs/GDD.md` (apartado
  6 gráficos, 7 interfaz, 10 estado actual) y `docs/MOBILIARIO.md`.
- Reglas del proyecto en `CLAUDE.md`: la simulación (`game/simulation/`) no conoce lo visual;
  los números de diseño van en JSON; todo pensado para el móvil.

## Límites técnicos que hay que respetar (GL Compatibility en navegador móvil)

No hay en Compatibility: SDFGI, VoxelGI, SSR, SSAO, SSIL, niebla volumétrica, trazado de rayos,
TAA ni FSR 2. `GPUParticles3D` funciona con limitaciones; `CPUParticles3D` es lo seguro. Sí hay:
luces direccionales, omni y spot (con un límite de luces por objeto), sombras con mapas de
sombras, `LightmapGI` (luz precalculada), `ReflectionProbe` limitado, niebla de profundidad o
altura sencilla, glow, tonemap y ajustes de color del `Environment`, MSAA, FXAA, shaders
propios, `MultiMeshInstance3D`, LOD y visibilidad por distancia. Muchos efectos «caros» se
pueden **imitar** con trucos baratos (texturas pintadas, sombras falsas, shaders sencillos).
Si dudas sobre si algo existe en Godot 4.5 Compatibility, dilo.

## Qué tienes que hacer

1. Lee lo que ya existe en el código y en el GDD para tu categoría (no supongas: mira si ya
   se hace algo parecido).
2. Recorre **todos** los conceptos de tu lista, **uno a uno**, en el orden dado. Para cada uno:
   - **Qué es**: una frase sencilla, para alguien que no es programador.
   - **Veredicto**: ✅ *Sí* (encaja tal cual), 🔧 *Adaptado* (la idea sí, con un truco barato
     que funciona en Compatibility y en el móvil), ❌ *No* (no tiene sentido o no se puede).
   - **En Gastrópolis**: qué se vería o cambiaría para el jugador, y cómo se haría (archivo,
     nodo o técnica), o por qué no. Si ya está hecho, dilo y di dónde.
   - **Coste** (para el móvil y de trabajo): bajo / medio / alto. **Prioridad**: alta / media
     / baja (solo para ✅ y 🔧).
   Sé breve: entre 2 y 5 líneas por concepto. Conceptos casi iguales se pueden tratar juntos
   remitiendo al anterior.
3. Al final, un apartado **«Propuesta para la categoría»** con las 3 a 6 mejoras que más
   valen la pena, ordenadas, explicadas para el dueño del juego (lo que ganaría el jugador),
   con el coste estimado y qué habría que añadir al menú de pruebas para verlas.

## Formato y reglas

- Todo en **español de España**, claro y sin jerga innecesaria (si usas un término técnico,
  explícalo).
- Escribe el resultado en el archivo que se te indica en `docs/conceptos/`, en Markdown, con
  título `# <Categoría>` y un `##` por concepto (o grupo de conceptos).
- **No modifiques nada más del repositorio**: ni código, ni datos, ni otros documentos. Ni
  commits ni pushes.
- Al terminar, responde con un resumen de 5 a 8 líneas: cuántos ✅/🔧/❌ y tu propuesta
  principal.
