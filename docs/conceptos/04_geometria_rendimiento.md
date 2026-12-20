# Geometría, detalle, antialiasing y rendimiento

En esta categoría lo que más importa es que el juego **vaya fluido en el navegador de un móvil
normal** (WebGL 2, renderizador *GL Compatibility*) sin perder lo que hace que el restaurante se
lea bien. Casi todo lo «de última generación» de la lista (Nanite, DLSS, renderizado dirigido por
la GPU...) no existe en WebGL o no tiene sentido en un juego así; lo que sí vale la pena es
**dibujar menos piezas, con menos triángulos y menos sombras**.

## Cómo está hoy (medido)

Medido con un script en la situación preparada «hora punta de comida» (restaurante de serie,
12 personajes en pantalla), en un PC sin tarjeta gráfica: los **recuentos** son fiables; los
fotogramas por segundo de esa máquina no dicen nada del móvil.

| Qué | Cuánto | Comentario |
|---|---|---|
| Llamadas de dibujo por fotograma (*draw calls*) | **~2.190** | Incluye la pasada de sombras. En un móvil con WebGL conviene estar en unos pocos cientos. |
| Piezas 3D sueltas (`MeshInstance3D`) | **~1.920** | Una mesa con 4 sillas son **60 piezas**; árboles, farolas, ventanas y rayas de la calle, otras ~520. |
| Piezas que proyectan sombra | **~1.830** (el 95 %) | Hasta las flores del florero, los libros y los peces del acuario. |
| Materiales distintos | **~1.010** | `FurnitureModels._material` crea uno nuevo **por pieza**; `restaurant_world.gd` y `bot.gd` sí los comparten por color. |
| Mallas distintas | **~1.710** | Cada `_box`/`_cyl`/`_sphere` crea su `BoxMesh`/`CylinderMesh` nuevo. |
| Triángulos en escena | **~282.000** | **Los personajes son la mayoría**: 10.000-22.000 triángulos cada uno (ver *Mesh Simplification*). |
| Luces | 12 focos del techo + 5 omni (farolas, lámparas, chimenea) | Solo el sol hace sombras. `max_lights_per_object=12`. |

Lo que ya está bien: el **suelo** es un `MultiMeshInstance3D` por estilo y por trozo
(`room_finishes.gd`); los personajes **comparten mallas y materiales** (`Bot.resources()`,
`Bot.material()`); las texturas se generan **una vez y con mipmaps** (`finish_textures.gd`); las
miniaturas del catálogo se pintan **una sola vez** (`SubViewport.UPDATE_ONCE`); hay **sombras de
contacto falsas** (manchas) bajo los muebles; los cristales y el césped no proyectan sombra.

Configuración (`project.godot`): MSAA 2x, mapa de sombras del sol 4096 (2048 en `.mobile`),
filtro de sombra suave calidad 3 (2 en `.mobile`), anisotrópico 2x. **Ojo:** las variantes
`.mobile` dependen de la etiqueta `mobile`, que en Godot es de Android/iOS nativos; en el
navegador del móvil **probablemente no se activa** (la web lleva `web`, y en versiones recientes
`web_android`/`web_ios`). Es decir, es probable que el móvil esté usando el mapa de sombras de
4096 y la calidad de escritorio. Hay que comprobarlo en el móvil (ver propuesta).

---

## Geometría y detalle

## Level of Detail (LOD)
- **Qué es:** usar una versión más simple de un objeto cuando se ve pequeño en pantalla.
- **Veredicto:** 🔧 Adaptado.
- **En Gastrópolis:** el LOD automático de Godot solo se genera para mallas **importadas**; aquí
  todo se construye por código con primitivas, así que no se aplica solo. Además la cámara es
  ortográfica a distancia fija (`iso_camera.gd`, `DISTANCE = 40`): lo que cambia al pellizcar es
  el `size`, no la distancia. Se haría un «detalle por zoom»: con la cámara alejada, los
  personajes usan esferas de menos segmentos y se esconden los adornos diminutos.
- **Coste:** bajo para el móvil, medio de trabajo. **Prioridad:** media.

## HLOD (LOD jerárquico)
- **Qué es:** juntar muchos objetos cercanos en uno solo simplificado para dibujarlos de una vez.
- **Veredicto:** 🔧 Adaptado.
- **En Gastrópolis:** el entorno (`_build_surroundings`: césped en trozos, calzada, rayas,
  árboles de 6 piezas, farolas de 4, edificios del fondo con ~116 ventanas) son ~520 piezas que
  nunca cambian. Se fusionarían en **una malla por trozo y material** (respetando los trozos de
  `CHUNK`, que existen para el límite de luces por objeto). Lo mismo para la barra y la cocina.
- **Coste:** bajo para el móvil (mejora), bajo-medio de trabajo. **Prioridad:** alta.

## Virtual Geometry (estilo Nanite)
- **Qué es:** sistema de Unreal que dibuja millones de triángulos eligiendo al vuelo el detalle justo.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** no existe en Godot ni en WebGL, y un juego low-poly no lo necesita.

## Meshlets / Cluster Culling
- **Qué es:** partir las mallas en grupitos de triángulos y descartar en la GPU los que no se ven.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** necesita *mesh shaders* o *compute*, que WebGL 2 no tiene. Nuestras mallas
  son tan pequeñas que no habría nada que descartar.

## GPU-Driven Rendering
- **Qué es:** que la tarjeta gráfica decida por sí sola qué dibujar, sin que el procesador se lo diga objeto a objeto.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** requiere *compute shaders*; no hay en Compatibility/WebGL. El equivalente
  barato es **dibujar menos objetos** (fusionar e instanciar, ver más abajo).

## Indirect Draw
- **Qué es:** órdenes de dibujo cuyos datos prepara la propia GPU.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** WebGL 2 no tiene dibujo indirecto. Ver *GPU-Driven Rendering*.

## Instancing
- **Qué es:** dibujar muchas copias del mismo objeto en una sola orden (en Godot, `MultiMeshInstance3D`).
- **Veredicto:** ✅ Sí.
- **En Gastrópolis:** ya se usa en el suelo (`room_finishes.gd`). Valdría para lo muy repetido e
  igual: sillas y mesas del mismo tipo y variante, árboles de la calle, ventanas del fondo, platos
  sucios. Con el mueble «horneado» en una malla (ver *Draw Call Batching*), un `MultiMesh` por
  tipo+variante dibuja todas las sillas iguales de golpe.
- **Coste:** bajo para el móvil, medio de trabajo (hay que rehacerlo al reformar y esconder el
  mueble levantado en construcción). **Prioridad:** media.

## Hierarchical Instanced Meshes
- **Qué es:** instancias agrupadas por zonas, para poder descartar las zonas que no se ven.
- **Veredicto:** 🔧 Adaptado.
- **En Gastrópolis:** es lo que ya hace el suelo (un `MultiMesh` por trozo de `FLOOR_CHUNK`).
  Si se instancian muebles o árboles, se hace igual: por trozos, para que el recorte por cámara y
  el límite de luces por objeto sigan funcionando.
- **Coste:** bajo. **Prioridad:** baja (va con *Instancing*).

## Impostors
- **Qué es:** sustituir un objeto lejano por una imagen plana suya.
- **Veredicto:** 🔧 Adaptado.
- **En Gastrópolis:** solo tendría sentido en lo de fuera (edificios del fondo, árboles) y ya son
  cajas y bolas baratas; fusionarlos (*HLOD*) gana más. Se podría pintar la fachada de cada
  edificio del fondo con sus ventanas en una textura en vez de 1 pieza por ventana.
- **Coste:** bajo. **Prioridad:** baja.

## Octahedral Impostors
- **Qué es:** impostores con fotos desde muchos ángulos, para objetos que se ven girando.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** demasiado complejo para lo que hay lejos (cajas y bolas); no compensa.

## Billboards
- **Qué es:** imágenes planas que siempre miran a la cámara.
- **Veredicto:** ✅ Sí (ya hecho).
- **En Gastrópolis:** los bocadillos de pensamiento de los personajes son `Sprite3D`/`Label3D`
  con `BILLBOARD_ENABLED` (`bot.gd`), y los rótulos del modo construcción también. Es el uso
  correcto; no hace falta más.

## Mesh Simplification
- **Qué es:** quitar triángulos a una malla sin que cambie su forma a simple vista.
- **Veredicto:** ✅ Sí.
- **En Gastrópolis:** es la mejora más barata. Los personajes usan `TorusMesh` con los valores
  por defecto (64×32 → **~4.000 triángulos** por cuello o cinturón), `CapsuleMesh` por defecto
  (64 lados) y esferas de 24×12: por eso cada muñeco tiene 10.000-22.000 triángulos. A su tamaño
  en pantalla, 12-16 lados bastan (y quedan más «low-poly»). En muebles, esferas de 16×8 →
  10×5 y cilindros de 16 → 10 en piezas pequeñas.
- **Coste:** bajo de trabajo, gran ahorro en el móvil. **Prioridad:** alta.

## Bevel / Chamfer Edges
- **Qué es:** biselar o redondear un poco las aristas para que atrapen la luz y no parezcan de papel.
- **Veredicto:** 🔧 Adaptado.
- **En Gastrópolis:** encaja con el estilo «cuqui»: mesas, barra y sillas con cantos suaves se
  ven más de juguete. Se haría una «caja redondeada» generada una vez por tamaño
  (`SurfaceTool`) en vez de `BoxMesh`. Sube los triángulos (12 → ~44 por caja), así que solo
  tiene sentido **después** de fusionar los muebles, y solo en las piezas grandes.
- **Coste:** bajo-medio para el móvil, medio de trabajo. **Prioridad:** baja.

## Weighted Normals
- **Qué es:** orientar el sombreado de una malla biselada para que las caras planas se vean planas y los cantos suaves.
- **Veredicto:** 🔧 Adaptado.
- **En Gastrópolis:** solo si se hace el bisel anterior; se calculan las normales al generar la
  caja redondeada (las caras grandes mandan). Sin bisel no aporta nada.
- **Coste:** bajo. **Prioridad:** baja.

## Smoothing Groups
- **Qué es:** decidir qué aristas se ven suaves y cuáles marcadas.
- **Veredicto:** ❌ No hace falta.
- **En Gastrópolis:** las primitivas de Godot ya lo resuelven (cajas con caras planas, cilindros
  y esferas suaves), que es justo el aspecto buscado. Es una herramienta de programas de
  modelado, y aquí no se importan modelos.

## Silhouette Detail
- **Qué es:** gastar los triángulos donde se nota, en el contorno del objeto, y no en el interior.
- **Veredicto:** 🔧 Adaptado.
- **En Gastrópolis:** en vista isométrica y pantalla pequeña, lo que se lee es la silueta: al
  simplificar (ver *Mesh Simplification*) no bajar de ~10-12 lados en lo redondo grande y visible
  (cabezas, mesas redondas, copas de árboles); recortar sin miedo en lo pequeño o tapado (patas,
  piezas debajo de la mesa, ojos de cerca).
- **Coste:** bajo. **Prioridad:** media (es el criterio de la simplificación).

## Kitbashing
- **Qué es:** montar objetos combinando piezas ya hechas.
- **Veredicto:** ✅ Sí (ya hecho).
- **En Gastrópolis:** es exactamente cómo se hacen los muebles: `furniture_models.gd` y
  `decor_models.gd` combinan ayudantes (`_pot`, `_bush`, `_canopy`, `_vase`, `_box`, `_cyl`).
  Es barato de mantener y encaja con el estilo.

## Modular Assets
- **Qué es:** piezas que encajan en una rejilla para construir escenarios.
- **Veredicto:** ✅ Sí (ya hecho).
- **En Gastrópolis:** el local va en una rejilla de 1 m: baldosas de suelo, tramos de pared por
  arista (`EdgeGrid`, `room_finishes.gd`) y muebles por huella de casillas (`muebles.json`).

## Frustum Culling
- **Qué es:** no dibujar lo que queda fuera del encuadre de la cámara.
- **Veredicto:** ✅ Sí (ya lo hace Godot).
- **En Gastrópolis:** automático por objeto. La única precaución: al **fusionar** piezas, hacerlo
  por trozos (por mueble, por trozo de calle), no todo el mundo en una malla, para no perder este
  recorte al hacer zoom.

## Occlusion Culling
- **Qué es:** no dibujar lo que está tapado por otra cosa.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** desde arriba casi nada tapa a nada (las paredes de delante ya se esconden
  o se recortan, `room_finishes.gd`). Los oclusores de Godot gastan procesador y en la web sin
  hilos no compensan.

## Hi-Z Occlusion
- **Qué es:** oclusión calculada en la GPU con una pirámide de profundidades.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** necesita *compute shaders*; ver *Occlusion Culling*.

## Distance Culling
- **Qué es:** dejar de dibujar los objetos que están lejos.
- **Veredicto:** 🔧 Adaptado.
- **En Gastrópolis:** el `visibility_range` de Godot mide la distancia a la cámara, que aquí es
  fija (cámara ortográfica a 40 m): **no reacciona al zoom**. La versión útil es «por zoom»: con
  el `size` de la cámara por encima de un umbral, se esconden los detalles diminutos (flores,
  libros, peces, cubiertos, rayas de la calzada), que a esa escala ocupan menos de un píxel.
  Un grupo `detalle_fino` y una comprobación en `iso_camera.gd` al cambiar el zoom.
- **Coste:** bajo. **Prioridad:** media.

## Streaming
- **Qué es:** cargar y descargar partes del mundo mientras se juega.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** el mundo es un solar y su calle; cabe entero en memoria (~64 MB de vídeo
  medidos).

## Virtual Texturing
- **Qué es:** texturas gigantes de las que solo se carga el trozo que se ve.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** las texturas son de 128×128 y se generan por código. No existe en Compatibility.

## Runtime Virtual Texturing
- **Qué es:** pintar en tiempo real una textura grande del suelo (caminos, manchas...) para usarla después.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** las manchas del suelo son unas pocas piezas (`_sync_dirt`); no hay
  terreno grande que lo justifique.

## Mipmapping
- **Qué es:** versiones reducidas de cada textura para que de lejos no «parpadeen».
- **Veredicto:** ✅ Sí (ya hecho).
- **En Gastrópolis:** `FinishTextures._cached` llama a `generate_mipmaps()` en todas las texturas
  de suelos, paredes y cuadros, y hay filtrado anisotrópico 2x. Nada que cambiar.

## Texture Streaming
- **Qué es:** cargar las texturas a más o menos resolución según haga falta.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** muy pocas texturas y pequeñas; no hay nada que «trocear».

---

## Antialiasing y escalado

## TAA (Temporal Anti-Aliasing)
- **Qué es:** suavizar los bordes mezclando varios fotogramas seguidos.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** no existe en Compatibility. Además deja estelas en objetos que se mueven,
  y aquí todo son muñecos andando.

## TSR
- **Qué es:** el escalado temporal de Unreal (dibuja a menos resolución y reconstruye con varios fotogramas).
- **Veredicto:** ❌ No.
- **En Gastrópolis:** es de Unreal; no hay equivalente en Godot Compatibility.

## DLSS
- **Qué es:** escalado con inteligencia artificial de las tarjetas NVIDIA.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** no existe en móviles ni en el navegador.

## FSR
- **Qué es:** el escalado de AMD (FSR 1 de una imagen; FSR 2 temporal).
- **Veredicto:** ❌ No.
- **En Gastrópolis:** FSR 2 no está en Compatibility, y FSR 1, que yo sepa, tampoco (en
  Compatibility el escalado de la resolución 3D es solo bilineal). Ver *Dynamic Resolution*.

## XeSS
- **Qué es:** el escalado con IA de Intel.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** ver *DLSS*.

## MSAA
- **Qué es:** suavizar los bordes de los objetos calculando varias muestras por píxel en el borde.
- **Veredicto:** ✅ Sí (ya hecho).
- **En Gastrópolis:** `msaa_3d=2` en `project.godot`. Es el mejor encaje para un juego low-poly
  de aristas limpias, y en las GPU de móvil (por teselas) es relativamente barato. Mantenerlo en
  2x; ofrecer «sin MSAA» en un ajuste de calidad baja para móviles flojos (ver propuesta).
- **Coste:** bajo-medio (sube con la resolución). **Prioridad:** —

## FXAA
- **Qué es:** suavizado rápido que difumina los bordes sobre la imagen ya terminada.
- **Veredicto:** 🔧 Adaptado.
- **En Gastrópolis:** está disponible en Compatibility (`screen_space_aa`), es casi gratis, pero
  emborrona un poco los detalles pequeños y los iconos 3D. Solo como alternativa a MSAA en el
  modo de calidad baja. La interfaz (2D) no se ve afectada.
- **Coste:** bajo. **Prioridad:** baja.

## SMAA
- **Qué es:** suavizado sobre la imagen terminada, más fino que FXAA.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** Godot 4.5 lo añadió, pero (que yo sepa) solo para Forward+ y Mobile, no para
  Compatibility. Habría que comprobarlo; si apareciera, sería la alternativa a FXAA.

## Temporal Reprojection
- **Qué es:** reutilizar lo calculado en el fotograma anterior moviéndolo a su sitio nuevo.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** es la base de TAA/TSR; no la hay en Compatibility.

## Jitter
- **Qué es:** mover la cámara una fracción de píxel en cada fotograma para que el suavizado temporal tenga muestras distintas.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** solo sirve con TAA; ver arriba.

## Motion Vectors
- **Qué es:** una imagen que guarda cuánto se ha movido cada píxel (para TAA, desenfoque de movimiento...).
- **Veredicto:** ❌ No.
- **En Gastrópolis:** Compatibility no los genera y no hay ningún efecto aquí que los necesite.

## Dynamic Resolution
- **Qué es:** bajar o subir la resolución a la que se dibuja el 3D según vaya el juego, sin tocar la interfaz.
- **Veredicto:** 🔧 Adaptado.
- **En Gastrópolis:** en la web, Godot dibuja a la resolución real de la pantalla del móvil (con
  su densidad de píxeles), es decir, a menudo ~2.400×1.080 con MSAA: muchísimos píxeles para
  muñecos de colores lisos. Se puede bajar solo el 3D con `scaling_3d_scale` (en Compatibility,
  con filtro bilineal; llegó a Compatibility en 4.4, a comprobar en el móvil) y dejar la interfaz
  nítida. Primero un ajuste fijo según el aparato (p. ej. 0,75 en móvil) y, si hace falta,
  automático según el tiempo por fotograma.
- **Coste:** bajo-medio de trabajo; gran ahorro en móviles con pantalla densa. **Prioridad:** alta.

## Frame Generation
- **Qué es:** inventar fotogramas intermedios para que parezca que va más fluido.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** no existe en el navegador y añade retraso al tacto.

---

## Rendimiento

## Frame Budget
- **Qué es:** el tiempo máximo que puede tardar cada fotograma (16,6 ms para 60 fps; 33 ms para 30 fps), repartido entre las partes del juego.
- **Veredicto:** ✅ Sí.
- **En Gastrópolis:** un juego de gestión se juega bien a **30 fps estables**, y gasta la mitad de
  batería y calienta menos el móvil. Propuesta: objetivo de 30 fps en móvil (tope con
  `Engine.max_fps` en un ajuste «ahorro de batería») y 60 en ordenador; y
  `OS.low_processor_usage_mode` en los menús, donde no hay nada en movimiento. Hoy no se limita
  nada (no hay `max_fps` en el código).
- **Coste:** bajo. **Prioridad:** alta.

## GPU Profiling
- **Qué es:** medir qué parte del dibujo se come el tiempo.
- **Veredicto:** 🔧 Adaptado.
- **En Gastrópolis:** en el navegador del móvil no hay perfilador de Godot, pero sí los monitores
  de `Performance` (fps, tiempo por fotograma, llamadas de dibujo, objetos, triángulos, memoria
  de vídeo). Propuesta: un **medidor en el menú de pruebas** (`debug_tools.gd`) que los muestre
  en una esquina; y para casos finos, la depuración remota de Chrome (Android) o Safari (iPhone).
  Los números de arriba salen de ahí.
- **Coste:** bajo. **Prioridad:** alta (sin medir en el móvil, todo lo demás es a ciegas).

## Draw Call Batching
- **Qué es:** juntar muchos objetos en pocas órdenes de dibujo; cada orden tiene un coste fijo, y en el móvil es lo que más pesa.
- **Veredicto:** 🔧 Adaptado.
- **En Gastrópolis:** Godot Compatibility **no junta solo** los objetos 3D, así que cada pieza
  es una orden (x2 con la pasada de sombras): ~2.190 por fotograma. La solución es **«hornear»
  cada mueble**: construirlo con las piezas de siempre y luego fusionarlas con `SurfaceTool`/
  `ArrayMesh` en una malla con el color en los vértices (una superficie opaca, otra transparente
  y otra con brillo), guardada en caché por tipo+variante. Una mesa con 4 sillas pasa de 60
  órdenes a 2-3. Y **compartir materiales** en `FurnitureModels._material` (hoy ~1.010
  distintos) como ya hace `restaurant_world.gd`. El fantasma de construcción y las miniaturas
  pueden usar la misma malla horneada.
- **Coste:** gran ahorro en el móvil; medio de trabajo (hay que conservar lo que se anima o se
  enciende: luces, brillos de noche, el mueble levantado). **Prioridad:** alta.

## Async Compute
- **Qué es:** hacer cálculos en la GPU en paralelo con el dibujo.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** WebGL 2 no tiene *compute shaders* ni colas paralelas.

## Shader Caching
- **Qué es:** guardar los programas de la GPU (shaders) ya compilados para no compilarlos en plena partida, que da tirones.
- **Veredicto:** 🔧 Adaptado.
- **En Gastrópolis:** en WebGL cada combinación nueva de material se compila la primera vez que
  aparece, y puede dar un tirón. Un caso concreto: `set_windows_lit` (`restaurant_world.gd`)
  activa y desactiva `emission_enabled` al anochecer, lo que cambia el shader de las ventanas;
  igual pasa la primera vez que se ve un fantasma transparente en el modo construcción. Arreglo
  barato: dejar la emisión siempre activada y mover solo su intensidad (0 de día).
- **Coste:** bajo. **Prioridad:** media.

## PSO Precaching
- **Qué es:** preparar de antemano todas las combinaciones de shader y estado que se van a usar.
- **Veredicto:** 🔧 Adaptado.
- **En Gastrópolis:** la versión barata es un «calentamiento»: durante la pantalla de carga,
  dibujar un fotograma con un ejemplar de cada tipo de material (opaco, transparente, con brillo,
  con textura, de personaje), fuera de la vista. Junto con *Shader Caching*, quita los tirones
  de la primera noche y de la primera vez en construcción.
- **Coste:** bajo-medio. **Prioridad:** baja (si el medidor muestra tirones).

## Variable Rate Shading
- **Qué es:** calcular el color con menos detalle en zonas de la pantalla que no lo necesitan.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** no existe en WebGL ni en Compatibility. *Dynamic Resolution* consigue algo
  parecido para toda la imagen.

## Overdraw Reduction
- **Qué es:** evitar pintar el mismo píxel varias veces (cosas transparentes o superpuestas).
- **Veredicto:** 🔧 Adaptado.
- **En Gastrópolis:** desde arriba hay poco solape, pero sí detalles: el césped grande de
  120×120 m está **debajo** de los trozos de césped y de la calzada (esos píxeles se pintan dos
  o tres veces), y el resplandor (*glow*) es una pasada a pantalla completa. Recortar el césped
  grande a lo que no cubren los trozos, y mantener pocas piezas transparentes (cristales, agua).
- **Coste:** bajo. **Prioridad:** baja.

## Memory Streaming
- **Qué es:** cargar y liberar datos de la memoria según se necesiten.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** todo cabe en memoria de sobra; ver *Streaming*. Lo único parecido que
  conviene es **reutilizar** los peatones de `street_life.gd` (hoy se crean y destruyen con
  `Bot.new()`/`queue_free()`) en vez de crearlos cada vez: es menor, solo si el medidor lo pide.

## Bindless Rendering
- **Qué es:** que los shaders accedan a todas las texturas sin tener que «enchufarlas» una a una.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** no existe en WebGL 2. El equivalente barato es tener **pocos materiales**
  (ver *Draw Call Batching*).

## Render Graph
- **Qué es:** organizar automáticamente las pasadas de dibujo del motor y sus dependencias.
- **Veredicto:** ❌ No.
- **En Gastrópolis:** es la «fontanería» interna del motor; en Godot no se toca desde el juego.

---

## Propuesta para la categoría

Ordenadas por lo que ganaría el jugador (un juego más fluido, que no calienta el móvil ni se come
la batería) frente a lo que cuestan.

1. **Medidor de rendimiento en el menú de pruebas** (coste bajo). Una casilla «Ver rendimiento»
   que muestre fps, milisegundos por fotograma, llamadas de dibujo, triángulos y memoria, y
   también qué etiquetas ve Godot (`mobile`, `web_android`, `web_ios`) para saber qué ajustes se
   aplican en el móvil. Es lo primero: sin números del móvil real, lo demás es a ciegas. Se prueba
   con «hora punta de comida» y «cena».
2. **Personajes más ligeros** (coste bajo). Bajar segmentos de toros, cápsulas y esferas de
   `Bot.resources()` y de las esferas y cilindros pequeños de los muebles: de ~280.000 a
   menos de 80.000 triángulos en hora punta, sin cambio visible a la distancia de juego (incluso
   más «low-poly»). Se compara con capturas antes/después en «hora punta de comida».
3. **Muebles horneados y materiales compartidos** (coste medio). Cada mueble pasa de decenas de
   piezas a 2-3 mallas guardadas en caché, y el entorno de la calle y los edificios se fusiona
   por trozos. Las llamadas de dibujo bajarían de ~2.200 a unas pocas cientos: es la mejora más
   grande para la fluidez. Se prueba con «restaurante montado» y reformando en construcción
   (que el fantasma, levantar y girar muebles sigan igual).
4. **Sombras con cabeza** (coste bajo). Que solo proyecten sombra los muebles grandes, las
   paredes y las personas; los adornos pequeños y lo lejano no (ya tienen la mancha de contacto).
   Y aplicar por código, en el navegador del móvil, el mapa de sombras de 2048 y el filtro más
   barato, porque las variantes `.mobile` probablemente no se activan en la web. Se ve con la
   situación de tarde (sombras largas) y el medidor.
5. **Calidad y resolución adaptables** (coste bajo-medio). Bajar la resolución del 3D en móvil
   (p. ej. al 75 %) con la interfaz nítida, tope de 30 fps opcional («ahorro de batería») y una
   calidad «baja» (sin MSAA o con FXAA, sombras más simples) para móviles flojos. Al menú de
   pruebas: selector de escala 3D (100/75/50 %), MSAA/FXAA y tope de fps para comparar en el móvil.
6. **Sin tirones al anochecer** (coste bajo). Dejar la emisión de ventanas y brillos siempre
   activada y cambiar solo su intensidad, y precalentar los materiales en la carga. Se prueba con
   «Adelantar el tiempo» hasta el anochecer y entrando por primera vez en construcción.
