# Sombras, oclusión, reflejos y trazado de rayos

Análisis concepto a concepto para Gastrópolis (Godot 4.5, *GL Compatibility*, navegador del
móvil, vista isométrica con cámara ortográfica, estilo low-poly pastel).

**Lo que ya hay** (revisado en el código y con capturas a las 14:37 y a las 22:38 del
escenario «comida»):

- **Un solo sol con sombras** (`scenes/main/main.tscn`, nodo `Sun`): mapa de sombras de
  2048 px en móvil (4096 en escritorio), modo ortogonal (sin cascadas), alcance de 40 m,
  `shadow_bias` 0,04 y `shadow_normal_bias` 1,2, filtro suave de calidad 2 en móvil
  (`project.godot`). El sol gira y baja con la hora (`day_light.gd` + `data/iluminacion.json`);
  por debajo de 4° se aplana para que la sombra no se estire sin fin.
- **Luz de relleno** (`Fill`) sin sombras y sin brillo especular (`light_specular = 0`).
- **Lámparas, focos de techo y farolas** (`OmniLight3D`/`SpotLight3D` en
  `restaurant_world.gd`) **sin sombras**: bien para el rendimiento.
- **Sombras de contacto falsas**: una mancha redonda difuminada bajo cada mueble
  (`furniture_models.gd::_contact_shadow`, textura `finish_textures.gd::blob_texture`) y un
  degradado oscuro al pie de las paredes (`edge_texture`, en `room_finishes.gd`).
- **Brillos**: el suelo tiene «brillo» por tipo en `suelos.json` (rugosidad y
  `metallic_specular` en `room_finishes.gd`); cristales y algunos objetos con rugosidad baja
  o algo metálicos. El fondo del `Environment` es un color liso, así que los objetos
  «metálicos» solo reflejan ese color.
- **Lo que falta y se nota**: de noche (la «luna» da 0,15 de energía) los **personajes no
  tienen ninguna sombra bajo los pies** y parecen flotar, y los de colores oscuros se
  convierten en siluetas que se confunden con el suelo.

Leyenda: ✅ *Sí* · 🔧 *Adaptado* (truco barato) · ❌ *No*.

---

## Sombras y oclusión

### Shadow Maps (mapas de sombras)
- **Qué es**: la luz «fotografía» la escena desde su punto de vista y así sabe qué queda tapado; lo tapado sale en sombra.
- **Veredicto**: ✅ *Sí* — **ya está hecho** (sol del `main.tscn`, 2048 px en móvil).
- **En Gastrópolis**: es lo que da las sombras de árboles, mesas y personas que giran con el día. Mejora barata posible: ajustar `directional_shadow_max_distance` al zoom de la cámara (de cerca, menos alcance = sombras más nítidas con el mismo mapa).
- **Coste**: bajo (ya pagado). **Prioridad**: baja (ajuste fino).

### Cascaded Shadow Maps (CSM) y Cascade Blending
- **Qué es**: partir el mapa de sombras en «tramos» (cerca nítido, lejos borroso) para cámaras en perspectiva que ven muy lejos; el *blending* mezcla los tramos para que no se note el corte.
- **Veredicto**: ❌ *No*.
- **En Gastrópolis**: con cámara ortográfica todo está «a la misma distancia» y la escena es pequeña: un solo tramo (modo ortogonal, como ahora) basta y cuesta menos. Las capturas muestran sombras correctas en toda la pantalla incluso con el zoom más alejado.
- **Coste**: medio en el móvil, sin ganancia.

### Virtual Shadow Maps
- **Qué es**: mapas de sombras gigantes troceados que solo calculan las partes que se ven (Unreal 5).
- **Veredicto**: ❌ *No*. No existe en Godot, y menos en Compatibility; pensado para mundos enormes.

### PCF Soft Shadows (filtrado PCF)
- **Qué es**: suavizar el borde de la sombra mirando varios puntos del mapa y promediando, para que no salga en escalera.
- **Veredicto**: ✅ *Sí* — **ya está** (`soft_shadow_filter_quality` 2 en móvil, 3 en escritorio; `shadow_blur` 1,0).
- **En Gastrópolis**: bordes de sombra suaves, en línea con el estilo «cuqui». Si algún móvil va justo, bajar a calidad 1 es la primera palanca.
- **Coste**: bajo. **Prioridad**: baja (ya hecho).

### PCSS (Percentage-Closer Soft Shadows)
- **Qué es**: sombras que se difuminan más cuanto más lejos está el objeto que las proyecta (nítida al pie de la silla, borrosa en la punta).
- **Veredicto**: ❌ *No*.
- **En Gastrópolis**: en Godot se activa con el «tamaño» de la luz (`light_angular_distance`), que creo que **no funciona en Compatibility** (solo Forward+/Mobile; conviene confirmarlo). Además sale caro en el móvil y el estilo pastel no lo pide. Las manchas de contacto ya dan el efecto «más oscuro al pie».

### Contact Shadows y Screen-Space Shadows
- **Qué es**: sombritas finas en los puntos donde un objeto toca a otro, calculadas sobre la imagen ya dibujada.
- **Veredicto**: 🔧 *Adaptado*.
- **En Gastrópolis**: la versión de pantalla no existe en Compatibility, pero **la idea ya está imitada** con la mancha bajo los muebles y el degradado al pie de las paredes. Falta lo mismo **bajo los personajes** (ver *Capsule Shadows*).
- **Coste**: bajo. **Prioridad**: alta (para personajes).

### Distance Field Shadows
- **Qué es**: sombras lejanas calculadas con una versión «en volumen» simplificada de la escena (Unreal).
- **Veredicto**: ❌ *No*. No hay campos de distancia en Compatibility y la escena es pequeña.

### Capsule Shadows (sombras de cápsula)
- **Qué es**: los personajes se aproximan con cápsulas y se dibuja una sombra blanda bajo ellos, barata y siempre presente.
- **Veredicto**: 🔧 *Adaptado* — **la mejora más rentable de la categoría**.
- **En Gastrópolis**: una mancha ovalada (la misma `blob_texture`, material sin luz) a los pies de cada personaje en `scenes/characters/bot.gd`, que se encoge un poco cuando salta o se sienta. De día refuerza el apoyo; **de noche** es la única sombra que tendrán (hoy flotan). Con `MultiMesh` o un plano por personaje sin sombra proyectada es casi gratis.
- **Coste**: bajo. **Prioridad**: alta.

### Ray-Traced Shadows
- **Qué es**: sombras exactas lanzando rayos hacia la luz.
- **Veredicto**: ❌ *No* (ver *Trazado de rayos*).

### Cloud Shadows (sombras de nubes)
- **Qué es**: manchas de sombra de nubes que pasan por el suelo.
- **Veredicto**: 🔧 *Adaptado*.
- **En Gastrópolis**: el local no tiene techo, así que se verían cruzar la calle, el césped y la sala; daría vida a los días nublados si algún día hay clima. Truco: un plano grande sobre el exterior con ruido suave que se desplaza (shader propio, mezcla multiplicativa), en vez de una textura proyectada por el sol (dudo que el «proyector» de luz funcione en Compatibility). Ojo: que no oscurezca a los clientes que el jugador tiene que leer.
- **Coste**: bajo-medio. **Prioridad**: baja (depende de que exista el clima).

### Shadow Bias / Slope Bias
- **Qué es**: un pequeño margen para que las superficies no se hagan sombra a sí mismas (rayas, «acné»), sin pasarse para que la sombra no se despegue del objeto (efecto *Peter Pan*).
- **Veredicto**: ✅ *Sí* — **ya ajustado** (`shadow_bias` 0,04 y `shadow_normal_bias` 1,2 en `main.tscn`).
- **En Gastrópolis**: en las capturas no hay rayas. Si se ajusta el alcance según el zoom, revisar estos valores (dependen del tamaño del mapa); los pies de los personajes son lo primero que «flotaría».
- **Coste**: bajo. **Prioridad**: baja.

### Ambient Occlusion (AO, oclusión ambiental)
- **Qué es**: oscurecer rincones, juntas y bajos donde llega menos luz «del ambiente»; da sensación de volumen y de que las cosas pesan.
- **Veredicto**: 🔧 *Adaptado*.
- **En Gastrópolis**: la AO calculada en tiempo real no existe en Compatibility, pero se imita bien: ya se hace con las manchas y el degradado de pared; faltan personajes y el pie de barras y encimeras largas (degradado como el de las paredes). Detalle en *Baked AO*.
- **Coste**: bajo. **Prioridad**: media.

### SSAO, HBAO+, GTAO y Horizon-Based Occlusion
- **Qué es**: distintas recetas para calcular la AO sobre la imagen ya dibujada (de la más simple, SSAO, a las más precisas, HBAO+/GTAO, que miran el «horizonte» alrededor de cada punto).
- **Veredicto**: ❌ *No*. SSAO no existe en Compatibility (Godot solo lo tiene en Forward+) y las otras tampoco; hacerlo a mano con un shader necesitaría el búfer de profundidad y normales, caro en el móvil. Sustituto: *Baked AO* y manchas.

### Ray-Traced AO (RTAO) y Distance Field AO
- **Qué es**: AO calculada con rayos o con campos de distancia.
- **Veredicto**: ❌ *No* (ver *Trazado de rayos* y *Distance Field Shadows*).

### Baked AO (AO precalculada)
- **Qué es**: la oscuridad de los rincones se calcula una vez y se guarda en el modelo (en sus colores o en una textura).
- **Veredicto**: ✅ *Sí*, a la manera del juego.
- **En Gastrópolis**: `LightmapGI` no sirve porque el jugador mueve los muebles. Pero los muebles se construyen por código con piezas sencillas (`furniture_models.gd`, `decor_models.gd`): se puede oscurecer un poco (10-15 %) la parte baja de cada pieza con color por vértice o un degradado vertical, y poner mancha bajo barras, estanterías y fogones. Mismo coste en pantalla que ahora.
- **Coste**: bajo en el móvil, medio de trabajo (repasar modelos). **Prioridad**: media.

### Specular Occlusion
- **Qué es**: apagar los reflejos en rincones donde no debería verse el «cielo» reflejado.
- **Veredicto**: ❌ *No*. Casi no hay reflejos que tapar; no aporta nada al estilo.

### Micro-Shadowing
- **Qué es**: sombritas de detalle dentro de una textura (poros, juntas) según la luz.
- **Veredicto**: ❌ *No*. Las texturas del juego son lisas o casi (suelos, azulejos pintados en `finish_textures.gd`); las juntas ya están pintadas más oscuras.

---

## Reflejos

### Screen-Space Reflections (SSR), Hi-Z SSR y Stochastic SSR
- **Qué es**: reflejar en suelos brillantes lo que ya se ve en pantalla (Hi-Z lo acelera y la variante estocástica lo hace borroso para superficies mates).
- **Veredicto**: ❌ *No*. SSR no existe en Compatibility y sería caro en el móvil. Si se quiere un suelo «de bar pulido», ver el truco de *Planar Reflections*.

### Reflection Probes y Reflection Captures
- **Qué es**: una «foto 360°» de la sala que los objetos brillantes usan como reflejo.
- **Veredicto**: 🔧 *Adaptado*.
- **En Gastrópolis**: hoy los metálicos (cafetera, grifos, sillas de acero) solo reflejan el color liso del fondo y se ven grises. `ReflectionProbe` en Compatibility es limitado (no estoy seguro de su calidad en 4.5, hay que probarlo). Lo más seguro y barato: un **cielo pintado solo para reflejos** (un `Sky` de degradado cálido arriba/suelo abajo como fuente de reflejo del `Environment`, sin mostrarlo de fondo) que dé a los metales un brillo creíble, y que se oscurezca de noche con `iluminacion.json`.
- **Coste**: bajo. **Prioridad**: baja-media.

### Box-Projected / Parallax-Corrected Cubemaps
- **Qué es**: corregir la foto 360° para que el reflejo encaje con las paredes de una habitación cerrada.
- **Veredicto**: ❌ *No*. Depende de las sondas (arriba) y en objetos pequeños y pastel no se notaría.

### Planar Reflections (reflejos planos)
- **Qué es**: dibujar la escena otra vez dada la vuelta para reflejarla en un suelo o espejo.
- **Veredicto**: 🔧 *Adaptado* (solo como truco).
- **En Gastrópolis**: dibujar dos veces es demasiado para el móvil. Truco: de noche, un **reflejo pintado** bajo lámparas y focos en suelos con mucho «brillo» (una mancha clara alargada, sin luz, que crece con el `brillo` de `suelos.json`), y en los cristales de la fachada un degradado pintado que sugiera reflejo de la calle. Así un suelo de mármol se distingue de uno de baldosa.
- **Coste**: bajo. **Prioridad**: baja.

### Ray-Traced Reflections y Hybrid Reflections (SSR + RT)
- **Qué es**: reflejos con rayos, o SSR con rayos de reserva.
- **Veredicto**: ❌ *No* (ver *Trazado de rayos*).

### Glossy Reflections (reflejos satinados)
- **Qué es**: reflejos borrosos de superficies semibrillantes (madera barnizada, metal cepillado).
- **Veredicto**: ✅ *Sí*, con lo que ya hay.
- **En Gastrópolis**: es la rugosidad del material estándar; ya se usa (suelos según `brillo`, cristales a 0,1). Sirve con el cielo de reflejos propuesto arriba; sin él, solo cambia el brillo de las luces.
- **Coste**: bajo. **Prioridad**: baja.

### Fresnel
- **Qué es**: las superficies reflejan más y brillan más en el borde, cuando se miran de lado.
- **Veredicto**: 🔧 *Adaptado* — muy útil para **leer a los personajes**.
- **En Gastrópolis**: el material estándar ya aplica algo de Fresnel. La idea aprovechable es un **borde de luz (*rim light*)** en los personajes: un contorno claro sutil (`rim_enabled` del material o un shader de 3-4 líneas) que los separe del suelo, sobre todo **de noche**, cuando los de color oscuro se pierden (se ve en la captura de las 22:38). También vale para resaltar el personaje o mueble seleccionado.
- **Coste**: bajo. **Prioridad**: alta.

### Specular Highlights (brillos especulares)
- **Qué es**: el puntito o mancha de luz que se ve en una superficie brillante.
- **Veredicto**: ✅ *Sí* — **ya está**: el sol los da, el relleno los tiene apagados a propósito (`light_specular = 0`) para que no salgan dobles, y el visor de los robots (`bot.gd`, rugosidad 0,2) brilla.
- **En Gastrópolis**: posible detalle: un brillo «pintado» fijo en los ojos de los personajes (estilo dibujo animado) para que se vean vivos con cualquier luz.
- **Coste**: bajo. **Prioridad**: baja.

### Specular Anti-Aliasing
- **Qué es**: evitar que los brillos finos parpadeen o «chisporroteen» al moverse la cámara (se suaviza el material según lo pequeño que se vea).
- **Veredicto**: ❌ *No* (no hace falta).
- **En Gastrópolis**: los materiales son mates y lisos, y ya hay MSAA 2x. El ajuste de Godot para esto (limitador de rugosidad) creo que solo existe en Forward+. Si algún objeto pequeño muy brillante parpadea al alejar el zoom, basta con subirle la rugosidad.

---

## Trazado de rayos

### Hardware Ray Tracing, Ray Queries / Inline Ray Tracing, BVH, TLAS / BLAS
- **Qué es**: hacer que la tarjeta gráfica lance rayos de luz de verdad; las *ray queries* lanzan rayos desde cualquier shader; el BVH (y sus niveles TLAS/BLAS) es el «índice» de la escena para encontrar rápido qué toca cada rayo.
- **Veredicto**: ❌ *No*. WebGL 2 no tiene trazado de rayos, Godot 4.5 tampoco lo ofrece en ningún renderizador, y los móviles normales no lo soportan en el navegador. (El juego ya tiene su propio «rayo» de CPU para saber qué toca el dedo, que no tiene nada que ver con gráficos.)

### RT Global Illumination, RT Reflections, RT Shadows, RT Translucency, RT Caustics
- **Qué es**: luz rebotada, reflejos, sombras, materiales translúcidos y destellos de luz a través de cristal o agua, todo calculado con rayos.
- **Veredicto**: ❌ *No*, por lo mismo. Las alternativas baratas están arriba: relleno + luz ambiente teñidos por hora (`iluminacion.json`) en lugar de luz rebotada; mancha y *rim light* en lugar de sombras y reflejos exactos. Las cáusticas (manchas de luz que hace un vaso al sol) se podrían pintar como pegatina si algún día hay acuarios o copas en primer plano; no ahora.

### Path Tracing
- **Qué es**: trazado de rayos completo que simula toda la luz, como en el cine de animación.
- **Veredicto**: ❌ *No*. Imposible en tiempo real en un móvil. Idea aprovechable: se podría usar fuera del juego (Blender) para **pintar texturas o fondos** con luz ya calculada (por ejemplo la mancha de sombra o el cielo de reflejos), pero hoy todo se genera por código y no compensa.

### Denoising, SVGF / Temporal Denoiser, NRD-style Denoising
- **Qué es**: limpiar el «grano» que dejan los pocos rayos por píxel, mezclando con píxeles vecinos y con los fotogramas anteriores.
- **Veredicto**: ❌ *No*. Sin rayos no hay grano que limpiar; además el juego no tiene TAA ni vectores de movimiento en Compatibility.

### Importance Sampling
- **Qué es**: lanzar más muestras hacia donde más importa (la luz, el brillo) para gastar menos.
- **Veredicto**: ❌ *No* en el juego. Solo tendría sentido dentro de un shader que hiciera muchas muestras, y no hay ninguno así.

### Blue Noise Sampling (muestreo con ruido azul)
- **Qué es**: un ruido «bien repartido», sin grumos, para variar las muestras de un efecto; el error se nota como un grano fino y uniforme en vez de manchas o bandas.
- **Veredicto**: 🔧 *Adaptado* — **la única idea aprovechable** del bloque.
- **En Gastrópolis**: una textura pequeña de ruido azul (64×64, generada una vez) sirve para: (1) **quitar bandas de color** en los degradados grandes (cielo, fondos del menú en `start_screen.gd`, manchas de sombra muy suaves, niebla) añadiendo un tramado casi invisible; (2) hacer **apariciones/desapariciones con tramado** (*dither fade*) de edificios y muebles «fantasma» sin usar transparencia, que en el móvil es más barato y no da problemas de orden. Se puede crear en `finish_textures.gd` como las demás.
- **Coste**: bajo. **Prioridad**: baja-media.

---

## Propuesta para la categoría

1. **Sombra bajo los pies de los personajes** (*Capsule/Contact Shadows*). Una mancha ovalada suave bajo cada cliente, camarero, cocinero y el gestor, que se achica si se sientan o saltan. **Gana el jugador**: los personajes dejan de flotar, sobre todo de noche, cuando hoy no tienen ninguna sombra; se ve mejor dónde está cada uno en la sala. **Coste**: bajo (reutiliza `blob_texture`, sin sombra proyectada). **Menú de pruebas**: basta con la situación «hora punta de cena» y el atajo **Noche** que ya existen; explicar en el PR que se mire a los clientes sentados.
2. **Borde de luz en los personajes** (*Fresnel / rim light*). Contorno claro sutil que separa a cada personaje del fondo, algo más fuerte de noche (valor por hora en `iluminacion.json`). **Gana el jugador**: se lee de un vistazo quién está en la sala aunque sea de color oscuro o esté en una zona sin lámpara; sirve también para resaltar lo seleccionado. **Coste**: bajo. **Menú de pruebas**: **Noche** + «hora punta de cena».
3. **Oclusión pintada en muebles grandes** (*Baked AO*). Bajos ligeramente más oscuros y mancha al pie de barras, estanterías, fogones y encimeras largas. **Gana el jugador**: el local se ve más «macizo» y menos de maqueta, sin gastar nada más en el móvil. **Coste**: bajo para el móvil, medio de trabajo. **Menú de pruebas**: «restaurante montado».
4. **Reflejos baratos para metales y suelos** (*Reflection Probe adaptado + Planar falso*). Un cielo de degradado solo para reflejos que dé brillo a cafeteras, grifos y sillas metálicas, y de noche un reflejo pintado de las lámparas en los suelos con más «brillo». **Gana el jugador**: los materiales caros (mármol, acero) se distinguen de los baratos y la noche se ve más acogedora. **Coste**: bajo. **Menú de pruebas**: «restaurante montado» + **Noche**; convendría un atajo para cambiar el suelo de la sala por uno brillante sin construir.
5. **Sombras más nítidas según el zoom** (*Shadow Maps*). Ajustar el alcance de la sombra del sol al zoom de la cámara (menos alcance al acercar) y revisar el *bias*. **Gana el jugador**: sombras más definidas al hacer zoom sobre una mesa, con el mismo coste. **Coste**: bajo. **Menú de pruebas**: **Hora dorada** (sombras largas) y acercar con pellizco.
6. **Ruido azul contra bandas y para fundidos** (*Blue Noise*). Tramado casi invisible en degradados grandes y fundidos de edificios/muebles sin transparencia. **Gana el jugador**: cielos y fondos sin escalones de color en pantallas de móvil, y apariciones más limpias. **Coste**: bajo. **Menú de pruebas**: **Anochecer** (cielo en degradado) y volver al menú principal.

Todo lo de trazado de rayos, SSR, SSAO y sus variantes queda descartado: no existe en
*GL Compatibility* ni en WebGL 2, y sus versiones «pintadas» de arriba dan el 90 % del efecto
que importa en una vista isométrica pequeña.
