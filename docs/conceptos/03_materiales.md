# Materiales y superficies

Qué hay hoy (para entender los veredictos):

- **Suelos** (`scenes/world3d/room_finishes.gd`, `_build_floors` y `_floor_material`): cada
  estilo de suelo es un `StandardMaterial3D` con una textura **dibujada por código**
  (`finish_textures.gd`, 128 × 128 px, sin ficheros de imagen), proyectada en coordenadas
  del mundo (`uv1_world_triplanar`) para que el suelo sea continuo, sin cuadrícula. Las
  casillas son un `MultiMesh` en trozos de 4 × 4 con **color por instancia** (ya se usa para
  teñir las zonas sin suelo). El brillo sale de `brillo` en `data/suelos.json`, que se
  convierte en rugosidad.
- **Paredes** (`data/paredes.json`): pintura lisa por color o textura por código (ladrillo,
  azulejo, madera, bloque de obra).
- **Muebles** (`furniture_models.gd`): piezas sencillas (cajas, cilindros, esferas) con un
  material liso por pieza (`roughness = 0.7`, nunca metálico, ni siquiera el latón o el acero),
  y **se crea un material nuevo por pieza**, sin reutilizarlo. Los personajes (`bot.gd`) sí
  reutilizan los materiales por color y usan *rim* (un borde iluminado) para el aspecto de
  vinilo.
- **Suciedad que ya simula el juego**: manchas en el suelo (`sim.stains`, por casilla), mesas
  sin recoger (`table.dirty`), barra sucia (`bar_dirty`, 0-12) y baños sucios (`wc_dirt` por
  sala). Se ven: las manchas (un disco marrón semitransparente, `restaurant_world.gd`,
  `_sync_dirt`) y los platos sucios. **La barra sucia no se ve en 3D**, y los baños sucios
  solo se leen en el letrero del suelo. `MOBILIARIO.md` §3.5 ya diseña el **desgaste de
  muebles** («< 50 %: el color se apaga un 15 % y aparece una mancha»), sin programar aún.

Leyenda: ✅ *Sí* · 🔧 *Adaptado* · ❌ *No*.

## PBR (Physically Based Rendering)

- **Qué es**: forma de describir los materiales con unos pocos números «físicos» (color,
  cuánto brilla, si es metal) para que reaccionen bien a cualquier luz.
- **Veredicto**: ✅ *Sí*, **ya está hecho**: `StandardMaterial3D` de Godot es PBR y funciona en
  Compatibility. Gracias a ello las luces del ciclo de día (`light_cycle.gd`, `day_light.gd`)
  sientan bien a todo sin ajustar cada material.
- **Coste**: ninguno (ya está). **Prioridad**: —.

## Metallic / Roughness Workflow

- **Qué es**: los dos mandos principales del PBR: *metálico* (¿es metal?) y *rugosidad* (¿mate
  o pulido?).
- **Veredicto**: ✅ *Sí*, a medias: los suelos usan la rugosidad (sale de `brillo`), pero los
  muebles tienen todos `roughness = 0.7` y ninguno es metálico. El acero de la cocina, el latón
  de las lámparas y el hierro de los pies de mesa parecen plástico.
- **En Gastrópolis**: dar a cada **ranura** de color de los muebles («metal», «madera», «tela»…)
  su metálico y rugosidad en un JSON (p. ej. metal 0,8/0,35; tela 0/0,9; madera 0/0,6) y
  aplicarlo en `_material`. Cocina de acero más «de cocina», sillas de tela más suaves.
- **Coste**: bajo. **Prioridad**: media.

## Albedo / Base Color

- **Qué es**: el color «puro» de la superficie, sin luces ni sombras pintadas.
- **Veredicto**: ✅ *Sí*, **ya está hecho**: colores de los muebles y variantes, y texturas de
  suelos y paredes. Ojo: las texturas de `finish_textures.gd` pintan juntas oscuras; es
  correcto mientras sean juntas y no sombras fingidas, que se verían igual de día y de noche.
- **Coste**: ninguno. **Prioridad**: —.

## Normal Maps

- **Qué es**: una imagen que engaña a la luz para que una superficie plana parezca tener
  relieve (juntas, vetas, ladrillos).
- **Veredicto**: 🔧 *Adaptado*. Como las texturas ya se generan por código, se puede sacar
  el mapa de normales del mismo dibujo con `Image.bump_map_to_normal_map()` (función de Godot)
  y activar `normal_enabled`. Funciona en Compatibility.
- **En Gastrópolis**: juntas del ladrillo, del azulejo y de las tablas que «pillan» la luz de
  las lámparas por la noche. Con la cámara isométrica alejada el efecto es sutil: vale para
  paredes de ladrillo y madera; en suelos, poco.
- **Coste**: bajo (una textura más por estilo, en caché). **Prioridad**: baja.

## Detail Normal Maps

- **Qué es**: un segundo mapa de normales muy fino que se repite muchas veces para dar poro o
  grano visto de cerca.
- **Veredicto**: ❌ *No*. La cámara nunca se acerca tanto; en una pantalla de móvil no se vería
  y costaría una textura y un cálculo más por píxel.

## Roughness Maps

- **Qué es**: una imagen que dice qué partes de la superficie brillan más y cuáles menos.
- **Veredicto**: 🔧 *Adaptado*. Hoy cada suelo tiene un brillo único. Con un mapa generado igual
  que la textura, las **juntas quedarían mates y las baldosas brillantes** (gres, cocina), y
  serviría de base para el suelo mojado (ver «Wetness»).
- **Coste**: bajo. **Prioridad**: baja.

## Height Maps

- **Qué es**: imagen en grises que guarda la altura de cada punto (blanco alto, negro bajo).
- **Veredicto**: 🔧 *Adaptado* solo como **paso intermedio**: el ruido de `finish_textures.gd`
  ya es un mapa de alturas que se puede convertir en normales (ver arriba) o usar para que la
  suciedad se meta primero en las juntas (ver «Height-Based Blending»). No para deformar nada.
- **Coste**: bajo. **Prioridad**: baja.

## Parallax Occlusion Mapping (POM)

- **Qué es**: truco que desplaza la textura según el ángulo de la cámara para fingir hondura
  (baldosas que parecen hundidas).
- **Veredicto**: ❌ *No*. Con cámara ortográfica y casi siempre el mismo ángulo apenas se nota,
  y es caro en el móvil (muchas lecturas de textura por píxel). `StandardMaterial3D` tiene
  `heightmap_enabled`, pero no compensa.

## Displacement

- **Qué es**: mover de verdad los vértices de la malla según un mapa de alturas.
- **Veredicto**: ❌ *No*. Los suelos son cajas de 1 × 1 sin vértices interiores; las juntas y
  el relieve ya se leen bien pintados. Lo que necesita volumen (molduras, rodapiés) ya es
  geometría en `room_finishes.gd` (`_trim`).

## Tessellation

- **Qué es**: subdividir la malla en la tarjeta gráfica para poder desplazarla con detalle.
- **Veredicto**: ❌ *No*. Godot 4 no tiene teselado, ni en Compatibility ni en los otros
  renderizadores, y va contra el estilo low-poly.

## Micro-Displacement

- **Qué es**: desplazamiento adaptado al tamaño del píxel (típico de cine y renderizado offline).
- **Veredicto**: ❌ *No*. Mismo motivo que los dos anteriores; no existe en tiempo real en Godot.

## Triplanar Mapping

- **Qué es**: proyectar la textura desde los tres ejes según la posición en el mundo, sin
  necesidad de «desplegar» la malla.
- **Veredicto**: ✅ *Sí*, **ya está hecho** en los suelos (`uv1_triplanar` +
  `uv1_world_triplanar`, en `_floor_material`): por eso el suelo es continuo entre casillas y
  trozos. Se podría usar igual en los tableros de las mesas si algún día llevan textura de
  madera, sin tocar las mallas.
- **Coste**: ya está. **Prioridad**: —.

## Layered Materials

- **Qué es**: un material hecho de capas (base, suciedad encima, barniz encima…), cada una
  con su máscara.
- **Veredicto**: 🔧 *Adaptado*. Un material de verdad por capas es un shader propio; aquí basta
  con **dos capas**: el suelo y una capa de **suciedad** que se mezcla según un valor por
  casilla (ver «Vertex Color Blending» y «Grime»).
- **Coste**: medio si se hace con shader propio; bajo con el truco del color por instancia.
  **Prioridad**: media.

## Material Blending

- **Qué es**: fundir suavemente dos materiales donde se tocan (p. ej. tarima que pasa a
  baldosa con un borde suave).
- **Veredicto**: ❌ *No* para los suelos: en un restaurante el cambio de suelo es una línea
  recta y limpia (así son los suelos reales, y así se lee mejor qué casilla tiene qué). Sí como
  idea para la suciedad, que se trata en los conceptos siguientes.

## Vertex Color Blending

- **Qué es**: usar el color guardado en cada vértice (o en cada instancia) para mezclar o
  teñir materiales, sin texturas extra.
- **Veredicto**: 🔧 *Adaptado*, y es **la pieza más barata para enlazar con la simulación**.
  El suelo ya es un `MultiMesh` con `set_instance_color` y `vertex_color_use_as_albedo`: basta
  con **oscurecer un poco el color de cada casilla** según su suciedad.
- **En Gastrópolis**: las casillas con mancha, las de alrededor de la barra o la puerta, o
  todas cuando la limpieza del local baja (`sim.cleanliness()`), se ven algo más grises y
  apagadas; al fregar vuelven a su color. Hace falta un `update` en `RoomFinishes` que cambie
  colores sin rehacer el suelo.
- **Coste**: bajo (no añade texturas ni llamadas de dibujo). **Prioridad**: alta.

## Height-Based Blending

- **Qué es**: mezclar dos capas mirando las alturas, para que la segunda (agua, suciedad,
  arena) entre primero por las partes bajas.
- **Veredicto**: 🔧 *Adaptado*, como mejora del anterior: con un shader de suelo sencillo,
  la suciedad aparecería **primero en las juntas** de baldosas y tablas y después en el resto.
  Muy creíble, pero exige pasar los suelos de `StandardMaterial3D` a `ShaderMaterial`.
- **Coste**: medio. **Prioridad**: baja.

## Clear Coat

- **Qué es**: una capa de barniz transparente encima del material (madera lacada, coche).
- **Veredicto**: 🔧 *Adaptado*. `StandardMaterial3D` tiene `clearcoat_enabled`; creo que
  funciona en Compatibility, pero **hay que comprobarlo**. Con el mismo resultado visual en el
  móvil basta con bajar la rugosidad de los tableros premium (lacados) y de la barra.
- **En Gastrópolis**: muebles de gama premium con un brillo de laca que los distingue de los
  básicos; encaja con las gamas de `MOBILIARIO.md`.
- **Coste**: bajo. **Prioridad**: baja.

## Anisotropy

- **Qué es**: brillo estirado en una dirección, como en el acero cepillado o el pelo.
- **Veredicto**: ❌ *No*. Las piezas de acero son pequeñas en pantalla y no se apreciaría. Además
  no tengo claro que la anisotropía de `StandardMaterial3D` funcione en Compatibility.

## Sheen

- **Qué es**: el brillo suave en los bordes de las telas (terciopelo, sofás).
- **Veredicto**: 🔧 *Adaptado* con lo que ya se usa en los personajes: `rim_enabled` (`bot.gd`,
  `material`). Ponerlo en la ranura «tela» de sofás, bancos tapizados y cortinas.
- **Coste**: bajo. **Prioridad**: baja.

## Thin-Film Iridescence

- **Qué es**: los colores de arcoíris de una pompa de jabón o una mancha de aceite.
- **Veredicto**: ❌ *No*. No hay en `StandardMaterial3D` y no aporta nada a la lectura del
  local. Como mucho, unas pompas pintadas al fregar los platos, que es un efecto de partículas,
  no un material.

## Subsurface Scattering (SSS)

- **Qué es**: la luz que entra en un material y sale por otro punto (piel, cera, leche, hojas).
- **Veredicto**: ❌ *No*. No existe en Compatibility y los personajes son de «vinilo mate»
  por diseño (GDD 6); no tienen piel que lo necesite.

## Screen-Space Subsurface Scattering

- **Qué es**: versión barata del anterior hecha como un desenfoque sobre la imagen.
- **Veredicto**: ❌ *No*. Tampoco está en Compatibility (es un efecto de pantalla de
  Forward+), por el mismo motivo.

## Translucency

- **Qué es**: materiales que dejan pasar algo de luz, como una pantalla de lámpara de tela.
- **Veredicto**: 🔧 *Adaptado*, **ya está imitado**: las pantallas de lámpara y las velas brillan
  con emisión (`_glow` en `furniture_models.gd`) y se encienden con la noche. Es el truco
  correcto; no hace falta más.
- **Coste**: ya está. **Prioridad**: —.

## Two-Sided Foliage Shading

- **Qué es**: hojas que se iluminan por las dos caras y se ven verdes al trasluz.
- **Veredicto**: ❌ *No*. Las plantas son bolas de colores (`_bush`, `_canopy`), no hojas
  planas, y es lo que pide el estilo cuqui. Si algún día hay hojas planas, bastaría con
  `cull_mode = CULL_DISABLED`, como la ropa de `bot.gd`.

## Transmission

- **Qué es**: luz que atraviesa un material transparente y se tiñe o se refracta (vidrio, agua).
- **Veredicto**: ❌ *No* como tal (no hay refracción barata en Compatibility). El cristal de
  ventanas, puertas y vitrinas ya se resuelve con transparencia alfa (`_glass_mat`), que es
  suficiente.

## Multi-Scatter Energy Compensation

- **Qué es**: corrección para que los materiales muy rugosos no se vean más oscuros de la
  cuenta.
- **Veredicto**: ❌ *No*. Es un detalle interno del motor, no algo que se elija; no cambia nada
  visible en el estilo pastel del juego.

## GGX / Microfacet BRDF

- **Qué es**: la fórmula matemática que calcula cómo brilla una superficie según su rugosidad.
- **Veredicto**: ✅ *Sí*, **ya está**: es la que usa Godot por defecto (`specular_mode` Schlick-GGX).
  No hay nada que hacer.

## Detail Textures

- **Qué es**: una textura pequeña de detalle superpuesta a la principal para que de cerca no se
  vea borrosa.
- **Veredicto**: ❌ *No*. Mismo motivo que los «Detail Normal Maps»: la cámara no se acerca
  tanto. Para romper la repetición se usa otra técnica (ver «Texture Bombing»).

## Texture Atlases

- **Qué es**: juntar muchas texturas pequeñas en una sola imagen para que la tarjeta dibuje más
  cosas de golpe.
- **Veredicto**: 🔧 *Adaptado*: el problema real del juego no son las texturas (hay pocas y en
  caché) sino que **cada pieza de mueble estrena su propio material** (`_material` en
  `furniture_models.gd`). Reutilizar los materiales por color, como ya hace `Bot.material`, da
  el mismo beneficio que un atlas: menos cambios de estado al dibujar en el móvil.
- **Coste**: bajo. **Prioridad**: media (rendimiento con locales grandes).

## Trim Sheets

- **Qué es**: una textura con tiras de detalle (molduras, bordes, remaches) que se reutiliza en
  muchas piezas.
- **Veredicto**: 🔧 *Adaptado*, para el futuro: cuando los muebles pasen a modelos de Blender
  (pendiente en GDD 6), conviene que todos compartan **una sola textura de paleta** (cuadritos
  de color) y una tira de detalles. Hoy, con piezas de colores lisos, no aplica.
- **Coste**: bajo (es una forma de trabajar). **Prioridad**: baja.

## Tileable Textures

- **Qué es**: texturas que se pueden repetir sin que se note el corte.
- **Veredicto**: ✅ *Sí*, **ya está hecho**: `FinishTextures._noise` usa
  `get_seamless_image` y los dibujos de tablas, baldosas y ladrillos cierran en el borde.

## Texture Bombing / Anti-Tiling

- **Qué es**: trucos para que no se note que una textura se repite (variar tono o posición a
  gran escala).
- **Veredicto**: 🔧 *Adaptado*. Cada textura de suelo cubre 2 × 2 casillas: en un comedor grande
  de madera o gres el patrón se repite a la vista. Dos trucos baratos: generar la textura
  cubriendo 4 × 4 casillas (más píxeles, sin coste por fotograma) y **variar un poco el tono por
  casilla** con el color de instancia (el mismo canal que la suciedad).
- **Coste**: bajo. **Prioridad**: media.

## Stochastic Texturing

- **Qué es**: versión matemática del anterior que mezcla trozos de la textura al azar en el
  shader.
- **Veredicto**: ❌ *No*. Pide un shader propio con varias lecturas por píxel; el truco anterior
  basta para este estilo.

## Decals

- **Qué es**: pegatinas proyectadas sobre las superficies (manchas, carteles, marcas).
- **Veredicto**: 🔧 *Adaptado*. El nodo `Decal` de Godot **no funciona en Compatibility** (al
  menos hasta 4.4; habría que confirmarlo en 4.5), así que se imitan con mallas planas (ver
  «Mesh Decals»), que es lo que ya hace el juego.

## Deferred Decals

- **Qué es**: pegatinas que se aplican en una fase intermedia del renderizado diferido.
- **Veredicto**: ❌ *No*. Godot no usa renderizado diferido, y menos en Compatibility.

## Mesh Decals

- **Qué es**: una malla plana con textura pegada justo encima de la superficie.
- **Veredicto**: ✅ *Sí*, **ya se usa**: las manchas del suelo (disco marrón,
  `_sync_dirt` en `restaurant_world.gd`), las sombras de contacto bajo los muebles
  (`_contact_shadow`) y la sombra al pie de las paredes (`_wall_shade`).
- **Mejora**: la mancha es un óvalo marrón liso. Una textura de **salpicadura** dibujada por
  código (como `blob_texture`), con dos o tres formas y colores según lo que se cayó (salsa,
  bebida), se leería mucho mejor como «suciedad» y no como «alfombrilla».
- **Coste**: bajo. **Prioridad**: alta.

## Wear & Tear / Edge Wear

- **Qué es**: desgaste visible: bordes pelados, pintura gastada, arañazos donde más se toca.
- **Veredicto**: 🔧 *Adaptado*, ya **diseñado** en `MOBILIARIO.md` §3.5 pero sin programar:
  cada mueble con un estado del 100 % al 0 %; por debajo del 50 % se ve gastado.
- **En Gastrópolis**: con piezas low-poly no hay bordes que pelar; el truco es **apagar el color
  un 15 %** (ya está escrito así) y añadir una pequeña malla-pegatina de arañazo o mancha en
  el tablero o el asiento. Para el suelo, oscurecer las casillas de más paso (puerta, barra,
  pase de cocina) con el color de instancia. El estado vive en la simulación; la escena solo
  lo lee.
- **Coste**: medio (el grueso es la simulación del desgaste, que es otra tarea). **Prioridad**:
  media (cuando se haga el mantenimiento).

## Weathering

- **Qué es**: el envejecimiento por el tiempo y la intemperie (sol que destiñe, óxido, lluvia).
- **Veredicto**: 🔧 *Adaptado*, solo en la **fachada**: un toldo o un rótulo que se destiñe con
  los meses y recupera el color al cambiarlo o repararlo (`facade_view.gd`). Dentro del local
  no tiene sentido.
- **Coste**: bajo en lo visual (aclarar el color). **Prioridad**: baja.

## Grime / Dirt Masks

- **Qué es**: máscaras que dicen dónde se acumula la mugre (rincones, bajo las mesas, zonas de
  paso).
- **Veredicto**: 🔧 *Adaptado*, y es la idea que **mejor enlaza con la simulación**: el juego ya
  calcula suciedad, pero solo la enseña a medias.
- **En Gastrópolis**:
  - **Barra sucia** (`bar_dirty`): hoy no se ve. Mostrar cercos de vasos y alguna copa vacía
    sobre la barra (mallas-pegatina como los platos sucios), más cuantos más puntos.
  - **Baños sucios** (`wc_dirt`): además del letrero, unas manchas en el suelo del aseo y el
    suelo algo más gris; «fuera de servicio», más marcado.
  - **Limpieza general** baja: suelo algo más apagado en las zonas de paso (con el color por
    instancia, ver «Vertex Color Blending»).
  Así el jugador **ve** por qué los clientes se quejan de la limpieza sin abrir el ordenador.
- **Coste**: bajo-medio. **Prioridad**: alta.

## Curvature Maps

- **Qué es**: imagen precalculada que marca bordes y huecos de un modelo, para colocar el
  desgaste o la mugre.
- **Veredicto**: ❌ *No*. Se sacan de modelos detallados en programas de arte; los muebles son
  cajas y cilindros. Si llegan modelos de Blender, el desgaste ya se pinta en su textura.

## Wetness / Rain Puddles

- **Qué es**: superficies mojadas: más oscuras y brillantes, con charcos.
- **Veredicto**: 🔧 *Adaptado*, en dos casos:
  - **Suelo recién fregado**: al limpiar una mancha (tarea `fregar` de `staff_ai.gd`), la casilla
    queda un rato **más oscura y brillante** (una malla-pegatina con rugosidad baja que se
    desvanece) y, si se quiere, un cartelito amarillo de «suelo mojado». Da vida y enseña que el
    personal trabaja. Es solo visual: no hace falta guardarlo en la partida.
  - **Lluvia en la calle**: acera oscura y brillante. Hoy el juego no tiene tiempo atmosférico;
    tendría sentido si llega (afecta a la terraza y a la clientela).
- **Coste**: bajo (fregado); medio (lluvia, depende de otra función). **Prioridad**: media
  (fregado), baja (lluvia).

## Snow Accumulation

- **Qué es**: nieve que se va acumulando encima de las superficies.
- **Veredicto**: ❌ *No* por ahora: no hay clima, todo pasa dentro del local y en España nieva
  poco en ciudad. Como mucho, un adorno de Navidad en la fachada, que es decoración, no
  material.

## Moss / Age Layers

- **Qué es**: capas de musgo, óxido o envejecimiento que se añaden con los años.
- **Veredicto**: ❌ *No*. Un restaurante en marcha no cría musgo. El aspecto de «abandonado» ya
  lo tienen los locales en bruto (suelo y paredes de `obra`, con manchas y poros en la textura).

## Procedural Materials

- **Qué es**: materiales generados por código a partir de ruido y reglas, en vez de con fotos.
- **Veredicto**: ✅ *Sí*, **ya es la base del juego**: `finish_textures.gd` dibuja todos los
  suelos, paredes y cuadros con `FastNoiseLite` y fórmulas, en caché y sin ficheros (ideal para
  la descarga en el móvil). Es el mejor sitio para añadir lo de este documento: mapas de
  normales y de rugosidad del mismo dibujo, salpicaduras para las manchas y cercos para la
  barra.
- **Coste**: ya está. **Prioridad**: —.

---

## Resumen de veredictos

| Veredicto | Cuántos | Conceptos |
|---|---|---|
| ✅ Sí | 8 | PBR, Metallic/Roughness, Albedo, Triplanar, GGX, Tileable, Mesh Decals, Procedural (casi todos ya hechos) |
| 🔧 Adaptado | 17 | Normal Maps, Roughness Maps, Height Maps, Layered, Vertex Color, Height-Based Blending, Clear Coat, Sheen, Translucency, Texture Atlases, Trim Sheets, Anti-Tiling, Decals, Wear & Tear, Weathering, Grime, Wetness |
| ❌ No | 19 | Detail Normal Maps, POM, Displacement, Tessellation, Micro-Displacement, Material Blending, Anisotropy, Thin-Film, SSS, Screen-Space SSS, Two-Sided Foliage, Transmission, Multi-Scatter, Detail Textures, Stochastic, Deferred Decals, Curvature, Snow, Moss |

(Algunos 🔧 son «ya imitado»; Material Blending es ❌ para los suelos y su idea pasa a la
suciedad.)

## Propuesta para la categoría

1. **Que la suciedad se vea donde está** (Grime + Mesh Decals). Hoy la barra sucia no se ve y
   los baños solo avisan con un letrero. Añadir cercos y copas en la barra según `bar_dirty`,
   manchas en el suelo de los aseos según `wc_dirt`, y cambiar el óvalo marrón de las manchas
   por una salpicadura dibujada. *Lo que gana el jugador*: entiende de un vistazo por qué baja
   la limpieza y a quién mandar a limpiar. *Coste*: bajo-medio, solo en `restaurant_world.gd`,
   `room_finishes.gd` y `finish_textures.gd` (la simulación no cambia). *Menú de pruebas*:
   botones «Ensuciar barra», «Ensuciar baños» y «Añadir 5 manchas» (en
   `debug_actions.gd`, con su prueba).
2. **Suelo que se apaga con la suciedad** (Vertex Color Blending). Oscurecer un poco el color
   de cada casilla del `MultiMesh` según las manchas cercanas y la limpieza general, y devolverle
   el color al limpiar. *Gana*: el local «limpio» y el «dejado» se distinguen sin números.
   *Coste*: bajo (ni texturas ni dibujos de más). *Menú*: un control de «limpieza del local»
   (0 %, 50 %, 100 %) para comparar.
3. **Suelo recién fregado** (Wetness). Brillo mojado que se desvanece en la casilla fregada, con
   cartel amarillo opcional. *Gana*: se ve trabajar al personal de limpieza; detalle simpático y
   muy «Sims». *Coste*: bajo y solo visual. *Menú*: usar «Añadir 5 manchas» y una velocidad
   normal para verlas fregar.
4. **Metales que parecen metal y telas que parecen tela** (Metallic/Roughness + Sheen). Metálico
   y rugosidad por ranura de color en un JSON, y *rim* en las telas. Aprovechar para **reutilizar
   los materiales por color** en `furniture_models.gd` (Texture Atlases), que ayuda al
   rendimiento en locales grandes. *Gana*: la cocina de acero y las lámparas de latón se
   reconocen; los muebles premium lucen más. *Coste*: bajo. *Menú*: la situación preparada
   «restaurante montado» y comparar capturas antes/después.
5. **Menos repetición en suelos grandes** (Anti-Tiling). Textura que cubra 4 × 4 casillas y una
   leve variación de tono por casilla. *Gana*: los comedores grandes de madera o gres parecen un
   suelo real y no un estampado. *Coste*: bajo. *Menú*: «restaurante montado» o «local vacío»
   pintando todo de madera.
6. **Desgaste de muebles visible** (Wear & Tear), cuando se programe el mantenimiento de
   `MOBILIARIO.md` §3.5: color apagado y pegatina de arañazo por debajo del 50 %. *Gana*: ve qué
   reparar sin abrir menús. *Coste*: medio (sobre todo la simulación). *Menú*: «Desgastar todos
   los muebles al 30 %».
