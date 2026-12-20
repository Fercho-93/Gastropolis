# Postproceso y cámara

**Postproceso** son los retoques que se le dan a la imagen ya dibujada, como los filtros de
una foto (brillo, color, resplandor...). **Cámara** es desde dónde y cómo se mira el mundo.

## Punto de partida: lo que ya hay

- **Environment de la escena principal** (`game/scenes/main/main.tscn`, recurso
  `Environment_main`): mapeo de tonos **ACES** (`tonemap_mode = 3`, `tonemap_white = 6`),
  **resplandor** activado (`glow_enabled`, umbral `glow_hdr_threshold = 1.15`, mezcla suave
  `glow_blend_mode = 2`, sin `glow_bloom`) y **ajustes de color** (`adjustment_enabled`).
- **Ciclo de luz** (`scenes/world3d/light_cycle.gd` + `day_light.gd` con
  `data/iluminacion.json`): cada hora clave fija `exposicion`, `saturacion` (1,05 de noche a
  1,24 en la hora dorada), `contraste` (1,06–1,15) y `resplandor` (0,35–0,6), y se mezclan
  con suavidad. Es, en la práctica, una **gradación de color por hora del día** hecha a mano.
- **Cámara** (`scenes/world3d/iso_camera.gd`): **ortográfica** (sin perspectiva), inclinada
  35,264° (isométrica clásica), zoom por `size` entre 4 y 20, arrastre con inercia, pellizco,
  giro con dos dedos que se asienta cada 45°. Al tocar un aviso, `main.gd` llama a
  `camera.focus()`, que **salta de golpe** al sitio (sin viaje).
- **Miniaturas 3D**: el retrato del cuadro de diálogo (`ui/dialogue_box.gd`, cámara en
  perspectiva con `fov = 38`) y las tarjetas de muebles (`ui/build_panel.gd`, ortográfica) usan
  su propio `Environment` sencillo, sin tonemap ni resplandor.
- **Antidentado**: MSAA 2x (`project.godot`). En el menú principal hay un shader de luces
  flotantes (`scenes/start/main_menu.gd`) que ya imita un «bokeh» suave.

Idea de fondo para toda la categoría: Gastrópolis es una **vista isométrica de gestión** en
una pantalla pequeña. Lo que manda es que se lea bien quién es quién y qué pasa en cada mesa.
Casi todos los efectos «de cine» (desenfoques, aberraciones, distorsiones) están pensados para
cámaras en perspectiva que imitan un objetivo real, y aquí **estorban**. Donde sí tienen
sentido es en momentos puntuales: un primer plano, una foto del restaurante, una ficha.

---

## HDR Rendering

- **Qué es**: dibujar la escena con luces «más fuertes que el blanco» (una bombilla puede
  valer 3 veces el blanco) y decidir al final cómo se ven en pantalla.
- **Veredicto**: ✅ *Sí* (ya está).
- **En Gastrópolis**: se usa ya: el resplandor solo sale de lo que supera 1,15 (bombillas,
  neones, ojos de los personajes) y el tonemap comprime hasta un blanco de 6. En
  Compatibility el rango HDR es más corto que en Forward+ (búfer intermedio de menos
  precisión; no lo tengo confirmado al detalle para 4.5), así que no conviene fiarlo todo a
  valores muy altos.
- **Coste**: bajo (ya pagado). **Prioridad**: — (mantener).

## Tone Mapping

- **Qué es**: la «traducción» de esas luces fuertes a los colores que el móvil sabe mostrar,
  sin que todo lo brillante se quede en blanco quemado.
- **Veredicto**: ✅ *Sí* (ya está).
- **En Gastrópolis**: `tonemap_mode = 3` (ACES) en `main.tscn`, con `tonemap_exposure`
  movido por la hora. Las miniaturas (retrato y tarjetas) **no** tienen tonemap: sus colores
  pueden verse algo distintos que en el mundo; si molesta, basta con copiar los mismos ajustes
  en sus `Environment`.
- **Coste**: bajo. **Prioridad**: baja (solo igualar las miniaturas).

## ACES

- **Qué es**: una curva de tonemap de origen cinematográfico: da contraste y aspecto «de
  película», y los brillos se desaturan hacia el blanco.
- **Veredicto**: ✅ *Sí* (es la que se usa).
- **En Gastrópolis**: da ese tono cálido y con sombras marcadas que pide el GDD (apartado 10,
  ciclo de luz). Su pega con los pastel: apaga un poco los colores y oscurece, por eso
  `iluminacion.json` sube la saturación a 1,2 y baja la exposición de día a 0,86. Está bien
  compensado; no hace falta cambiar nada.
- **Coste**: bajo. **Prioridad**: — (mantener).

## Filmic Tone Curve

- **Qué es**: otra curva de tonemap «de película», más suave y menos contrastada que ACES.
- **Veredicto**: ❌ *No*.
- **En Gastrópolis**: Godot la ofrece (`TONE_MAPPER_FILMIC`), pero hace lo mismo que ACES con
  menos carácter y obligaría a reajustar todo el JSON de luz. No aporta nada nuevo.
- **Coste**: bajo.

## AgX

- **Qué es**: una curva de tonemap moderna (la de Blender) que mantiene mejor el tono de las
  luces muy saturadas: un neón rosa sigue siendo rosa en vez de volverse amarillento o blanco.
- **Veredicto**: ✅ *Sí*, como experimento.
- **En Gastrópolis**: existe en Godot desde la 4.4 (`TONE_MAPPER_AGX`) y es un cálculo en el
  shader final, así que debería ir en Compatibility (conviene comprobarlo en el móvil). Podría
  favorecer los neones y las lámparas de noche, pero es más apagada que ACES y pediría subir
  saturación. Propuesta: un interruptor ACES/AgX en el menú de pruebas y decidir mirando capturas.
- **Coste**: bajo. **Prioridad**: baja.

## Color Grading

- **Qué es**: la «gradación de color»: teñir y ajustar la imagen entera para darle un ambiente
  (más cálida, más fría, más contrastada).
- **Veredicto**: ✅ *Sí* (ya está la base).
- **En Gastrópolis**: `day_light.gd` ya mueve saturación, contraste, exposición y resplandor por
  hora. Se podría ampliar con un ajuste por **barrio** (más gris y frío en el polígono, más
  cálido en el casco antiguo) sumado al de la hora, leído de `barrios.json`. Cuidado con no
  usar la gradación para avisar de cosas (quiebra, inspección): eso lo hace mejor la interfaz.
- **Coste**: bajo. **Prioridad**: media.

## LUTs

- **Qué es**: una «tabla de colores» (una imagen pequeña) que dice a qué color se convierte
  cada color; así se aplica de golpe un filtro complejo hecho con un programa de fotos.
- **Veredicto**: 🔧 *Adaptado*.
- **En Gastrópolis**: Godot lo trae en `Environment.adjustment_color_correction` (degradado o
  textura 3D). Creo que en Compatibility funciona desde la 4.3 junto con los demás ajustes,
  pero hay que confirmarlo en el navegador. Sirve para los **filtros del modo foto** («sepia»,
  «vintage», «polaroid») o un tono propio por barrio sin tocar más números. Las LUT son
  imágenes, no código, y caben en `data/` como contenido.
- **Coste**: bajo en el móvil, medio de trabajo (hacer las tablas). **Prioridad**: baja.

## Auto-Exposure / Eye Adaptation

- **Qué es**: la cámara se aclara u oscurece sola según lo que ve, como el ojo al salir de un
  túnel.
- **Veredicto**: ❌ *No*.
- **En Gastrópolis**: no existe en Compatibility, y además estorbaría: con una cámara fija y
  alejada, la imagen cambiaría de brillo al hacer zoom sobre la cocina o la calle, y el jugador
  lo leería como un fallo. La exposición ya va **a mano por hora** en `iluminacion.json`, que
  es justo lo que se quiere (predecible y diseñado).
- **Coste**: —.

## EV100 Exposure

- **Qué es**: medir la exposición como un fotógrafo (valor EV a sensibilidad 100), para usar
  luces con valores físicos reales (lux, lúmenes).
- **Veredicto**: ❌ *No*.
- **En Gastrópolis**: Godot lo permite con `CameraAttributesPhysical`, pero el juego no usa
  luces físicas sino luces «bonitas» ajustadas a ojo. El número `exposicion` del JSON es la
  versión simple y suficiente.
- **Coste**: —.

## Local Exposure

- **Qué es**: aclarar las zonas oscuras y oscurecer las claras de la misma imagen por separado,
  para ver a la vez el interior y la calle soleada.
- **Veredicto**: ❌ *No*.
- **En Gastrópolis**: no existe en Godot como efecto. El problema que resuelve (interior oscuro
  frente a exterior brillante) ya se evita diseñando la luz: las lámparas del local tienen
  energía de día (`DEFAULT_DAY = 0.35` en `day_light.gd`) y la luz ambiente es generosa.
- **Coste**: —.

## Bloom

- **Qué es**: el «resplandor»: las luces fuertes desprenden un halo suave alrededor.
- **Veredicto**: ✅ *Sí* (ya está, como *glow* de Godot).
- **En Gastrópolis**: activo en `main.tscn` y movido por la hora (`resplandor`), da el halo de
  bombillas, neón y ventanas por la noche. Mejora pendiente: es probablemente el efecto más caro
  de toda la imagen en un móvil (varias pasadas a pantalla completa), así que debería poder
  **apagarse en una opción de calidad «baja»** y medirse con y sin él en el móvil.
- **Coste**: medio para el móvil. **Prioridad**: media (la opción de calidad).

## Lens Flare

- **Qué es**: los destellos y círculos de colores que aparecen cuando el sol entra en el
  objetivo de una cámara.
- **Veredicto**: ❌ *No*.
- **En Gastrópolis**: la cámara mira hacia abajo y el sol nunca sale en pantalla; además Godot
  no lo trae. Un destello sería un adorno sin motivo que taparía personajes.
- **Coste**: —.

## Anamorphic Flare

- **Qué es**: un destello en forma de raya horizontal (azulada) típico de las lentes de cine
  panorámico.
- **Veredicto**: ❌ *No*.
- **En Gastrópolis**: igual que el anterior; además es un estilo «de película de acción» que no
  pega con lo cuqui. Si se quisiera un brillo especial en un plato estrella, mejor un
  destellito dibujado (sprite) sobre el plato.
- **Coste**: —.

## Depth of Field (DoF)

- **Qué es**: la «profundidad de campo»: lo enfocado se ve nítido y lo que está más cerca o
  más lejos sale borroso, como en una foto con el fondo desenfocado.
- **Veredicto**: 🔧 *Adaptado* (solo en momentos puntuales).
- **En Gastrópolis**: en el juego normal, ❌: con cámara ortográfica todo está «a la misma
  distancia» y desenfocar partes del local impediría leerlo. Además el DoF de Godot
  (`CameraAttributesPractical`) **no existe en Compatibility**. Usos puntuales con trucos:
  - **Modo foto**: efecto «maqueta» (*tilt-shift*): bandas de arriba y abajo de la pantalla
    borrosas con un shader de pantalla, sin necesidad de profundidad. Queda muy bien con el
    estilo de juguete.
  - **Primer plano de un plato o retrato de la ficha**: el fondo no es el mundo, sino una
    imagen ya desenfocada (o un degradado) detrás del `SubViewport`, como en el retrato actual.
- **Coste**: medio (shader de pantalla, solo activo en el modo foto). **Prioridad**: baja.

## Bokeh

- **Qué es**: la forma de las luces desenfocadas: círculos suaves de luz en el fondo de una foto.
- **Veredicto**: 🔧 *Adaptado*.
- **En Gastrópolis**: el bokeh real va con el DoF, que no hay. Se imita con círculos suaves
  dibujados: el menú principal ya lo hace (`GLOW_SHADER` de `main_menu.gd`). Se podría reutilizar
  ese shader como fondo del retrato de la ficha o de una foto nocturna del local («luces de la
  ciudad desenfocadas»).
- **Coste**: bajo. **Prioridad**: baja.

## Motion Blur

- **Qué es**: el «desenfoque de movimiento»: lo que se mueve rápido (o la cámara al girar) deja
  una estela borrosa.
- **Veredicto**: ❌ *No*.
- **En Gastrópolis**: no existe en Compatibility y estorbaría justo cuando más falta hace ver:
  al arrastrar la cámara, al girar o con el tiempo a x8/x16, todo el local se emborronaría.
  Además costaría rendimiento.
- **Coste**: —.

## Per-Object Motion Blur

- **Qué es**: lo mismo, pero solo en los objetos que se mueven (un coche), no en toda la imagen.
- **Veredicto**: ❌ *No*.
- **En Gastrópolis**: no está en Godot (ni en Forward+). Para un camarero corriendo, lo que
  encaja con el estilo es la animación de dibujos animados (inclinarse, polvillo en los pies),
  que es tema de animación, no de postproceso.
- **Coste**: —.

## Chromatic Aberration

- **Qué es**: los bordes de colores (rojo y azul separados) que deja una lente barata; en los
  juegos se usa para dar sensación de «cámara real» o de mareo.
- **Veredicto**: ❌ *No*.
- **En Gastrópolis**: ensucia los bordes de figuras pequeñas en una pantalla pequeña y choca con
  lo limpio y pastel. Como mucho, un destello de 0,2 s en un evento muy gordo (apagón,
  explosión del horno), pero una sacudida (ver *Camera Shake*) comunica lo mismo sin borronear.
- **Coste**: —.

## Vignette

- **Qué es**: el oscurecimiento suave de las esquinas de la imagen, que lleva la mirada al centro.
- **Veredicto**: 🔧 *Adaptado* (no viene en Godot, pero es muy barato).
- **En Gastrópolis**: un `ColorRect` a pantalla completa con un shader de degradado radial en
  una `CanvasLayer` por debajo del HUD. Usos: **muy suave de noche** (el local iluminado
  destaca sobre una calle que se oscurece), y más marcada en el **modo foto**. Muy sutil para no
  tapar avisos ni botones de las esquinas; intensidad por hora en `iluminacion.json`.
- **Coste**: bajo. **Prioridad**: media.

## Film Grain

- **Qué es**: un ruido fino y movedizo que imita el grano de la película de cine.
- **Veredicto**: ❌ *No*.
- **En Gastrópolis**: en un móvil parece suciedad o compresión de vídeo, cansa la vista y
  choca con los colores lisos. Solo tendría sentido como filtro «retro» opcional del modo foto
  (con la LUT correspondiente), nunca en el juego.
- **Coste**: —.

## Lens Distortion

- **Qué es**: curvar la imagen como un objetivo gran angular u ojo de pez.
- **Veredicto**: ❌ *No*.
- **En Gastrópolis**: rompe la rejilla isométrica (las paredes dejarían de ser rectas) y
  descuadra los toques: lo que se ve dejaría de estar donde el dedo cree que está
  (`screen_to_ground` en `iso_camera.gd`).
- **Coste**: —.

## Sharpening

- **Qué es**: realzar los bordes para que la imagen parezca más nítida.
- **Veredicto**: ❌ *No* (por ahora).
- **En Gastrópolis**: se usa sobre todo para compensar el TAA o el reescalado, que aquí no hay:
  el juego se dibuja a resolución nativa con MSAA 2x. Si en el futuro se baja la resolución 3D
  en móviles lentos (`scaling_3d_scale`), habría que reconsiderarlo; no tengo claro que el
  nítido de FSR 1 esté disponible en Compatibility.
- **Coste**: —.

## Physical Camera (Aperture, Shutter, ISO)

- **Qué es**: ajustar la cámara como una de verdad: apertura del diafragma, velocidad de
  obturación y sensibilidad, que cambian el brillo y el desenfoque.
- **Veredicto**: ❌ *No*.
- **En Gastrópolis**: la cámara es ortográfica (no tiene objetivo ni «distancia de enfoque») y
  todo lo que esos números controlan (exposición, DoF, desenfoque de movimiento) o ya se hace a
  mano, o no conviene. Es una herramienta para juegos realistas.
- **Coste**: —.

## Cine Camera

- **Qué es**: manejar la cámara como en una película: viajes suaves, planos preparados, seguir
  a un personaje, transiciones entre encuadres.
- **Veredicto**: 🔧 *Adaptado* (la idea de «cámara con intención», no una cámara de cine real).
- **En Gastrópolis**: es lo que **más ganaría el jugador** de esta lista. Hoy, al tocar un
  aviso, la cámara salta al sitio de golpe (`camera.focus` desde `main.gd`). Propuesta, todo en
  `iso_camera.gd` sin cambiar la proyección:
  - **Viajar** al aviso con una curva suave (0,4–0,6 s, sin pasar por zoom extremo), que el
    jugador vea dónde está respecto a lo que miraba.
  - **Seguir** a un personaje mientras su ficha está abierta (que no se salga de pantalla).
  - **Plano de entrada** al abrir el local: empezar algo más cerca y alejarse hasta el encuadre.
  Cualquier toque del jugador cancela el viaje, igual que ya cancela la inercia.
- **Coste**: bajo-medio. **Prioridad**: alta.

## Focal Length / Sensor Size

- **Qué es**: lo «tele» o «gran angular» que es el objetivo: con focal larga los objetos se ven
  planos y sin deformar; con focal corta, mucha perspectiva.
- **Veredicto**: 🔧 *Adaptado*.
- **En Gastrópolis**: en la vista principal no existe (ortográfica = focal infinita); su papel
  lo hace el zoom (`size` entre 4 y 20). Donde sí cuenta es en los **primeros planos en
  perspectiva**: el retrato usa `fov = 38` (ya es una focal larga, bien: no deforma la cara).
  Para un futuro primer plano de un plato o foto del local, usar también ángulos estrechos
  (25–40°) para mantener el aspecto de maqueta.
- **Coste**: bajo. **Prioridad**: baja.

## Camera Shake

- **Qué es**: hacer temblar la cámara un instante para dar fuerza a un golpe o un susto.
- **Veredicto**: 🔧 *Adaptado* (puntual y pequeño).
- **En Gastrópolis**: un temblor corto (0,2–0,3 s, muy suave) con `h_offset`/`v_offset` de la
  cámara en eventos de verdad llamativos: se cae una bandeja, se avería el horno, llega el
  inspector. Nunca continuo. Debe poder **desactivarse** (accesibilidad, mareo) y no aplicarse
  con el tiempo acelerado. Ojo: mientras tiembla, `screen_to_ground` también se mueve; como
  dura tan poco, basta con no temblar si hay un dedo apoyado.
- **Coste**: bajo. **Prioridad**: media.

## White Balance

- **Qué es**: el «balance de blancos»: corregir si la imagen tira a naranja (bombillas) o a
  azul (sombra), o exagerarlo para dar ambiente.
- **Veredicto**: 🔧 *Adaptado* (ya se hace a su manera).
- **En Gastrópolis**: Godot no tiene un control de balance de blancos en el `Environment`, pero
  el juego ya lo resuelve con los **colores de las luces** de `iluminacion.json`: sol dorado,
  relleno azulado, cielo y ambiente teñidos por hora. Si algún día se quiere un giro general
  (todo más frío en un barrio), se hace con la gradación o una LUT (ver arriba), no con un
  efecto nuevo.
- **Coste**: bajo. **Prioridad**: baja.

---

## Propuesta para la categoría

Lo básico del postproceso (tonemap ACES, resplandor y gradación por hora) **ya está hecho y
bien ajustado**. Lo que más vale ahora no son efectos nuevos, sino que la cámara acompañe al
jugador y que el juego vaya fluido en móviles flojos. Por orden:

1. **Cámara que viaja en vez de saltar** (*Cine Camera*). Al tocar un aviso, la cámara se
   desliza hasta el sitio en medio segundo; con la ficha de un cliente abierta, lo sigue; al
   abrir el local, un pequeño plano de entrada. El jugador no se pierde: ve de dónde viene y
   adónde va. Coste bajo-medio, todo en `iso_camera.gd`. Menú de pruebas: los avisos ya se
   provocan con críticos o inspecciones; añadir **«Viajar a un sitio al azar»** y **«Seguir al
   gestor»**.
2. **Opción de calidad gráfica** (*Bloom*). Una opción «calidad baja» que apague el
   resplandor y el MSAA para móviles lentos, y un contador de imágenes por segundo para medir.
   El jugador con un móvil modesto gana fluidez. Coste bajo. Menú de pruebas: interruptores
   **Resplandor sí/no**, **MSAA sí/no** y **Mostrar FPS**.
3. **Sacudida de cámara en los sustos** (*Camera Shake*). Un temblor cortito cuando se cae una
   bandeja o se estropea el horno: el evento «se siente» aunque no se esté mirando el aviso.
   Desactivable. Coste bajo. Menú de pruebas: **«Probar sacudida»** (y los eventos ya
   existentes).
4. **Viñeta suave de noche** (*Vignette*). Las esquinas se oscurecen un poco al anochecer y el
   local iluminado destaca como un escaparate. Coste bajo (un shader de 10 líneas, intensidad
   en `iluminacion.json`). Menú de pruebas: los atajos **Anochecer** y **Noche** que ya hay.
5. **Modo foto del restaurante** (*DoF*, *LUTs*, *Vignette*). Ocultar la interfaz, efecto
   maqueta (bordes borrosos), un par de filtros de color y guardar la imagen. Para presumir del
   local y compartirlo; además viene bien para las capturas de los PR. Coste medio. Menú de
   pruebas: **«Modo foto»** (en el juego, iría en el menú de partida).
6. **Probar AgX frente a ACES** (*AgX*). Interruptor en el menú de pruebas para comparar en el
   móvil cómo quedan neones y lámparas de noche. Coste muy bajo; se decide mirando.

Lo que **no** conviene meter en la vista de juego: desenfoque de movimiento, aberración
cromática, grano, distorsión de lente, destellos de lente y exposición automática. Restan
claridad en una pantalla pequeña, varios no existen en Compatibility y no encajan con el estilo
limpio y pastel.
