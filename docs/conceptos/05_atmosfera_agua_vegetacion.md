# Atmósfera, cielo, clima, agua y vegetación

## Punto de partida: qué hay ya

Antes de repasar los conceptos, lo que ya existe en el juego (para no proponer lo que está
hecho):

- **Ciclo de luz del día** (`scenes/world3d/day_light.gd` + `light_cycle.gd` +
  `data/iluminacion.json`): doce claves horarias que mueven el sol (y de noche la luna, que
  es el mismo `DirectionalLight3D` con luz azulada), una luz de relleno opuesta, el color de
  fondo, la luz ambiente, exposición, saturación, contraste y resplandor (*glow*). Las
  farolas y las ventanas del barrio se encienden una a una al anochecer.
- **El cielo** es un **color plano** (`Environment.background_mode = 1` en
  `scenes/main/main.tscn`). Con la cámara ortográfica e isométrica (`iso_camera.gd`) casi
  nunca se ve el horizonte: el «cielo» es sobre todo el color que asoma por los bordes y el
  tono que tiñe la luz ambiente.
- **El barrio** (`restaurant_world.gd → _build_surroundings`): césped, calzada con líneas,
  acera, árboles de bolas (`_tree`, cinco esferas verdes sobre un cilindro), farolas con
  `OmniLight3D`, edificios de fondo con ventanas que se iluminan. Todo estático: nada se
  mueve con el viento.
- **Vida en la calle** (`street_life.gd`): peatones según la hora y el `ambiente_calle` del
  barrio; los decide la simulación (`StreetCrowd`).
- **Calendario y estaciones en la simulación** (`simulation/calendar.gd`, `semana` y
  `meses` en `data/barrios.json`): multiplicadores de demanda por día y por mes. **No hay
  clima** (ni lluvia, ni temperatura, ni viento) en ningún dato ni en el GDD 5.1.
- **Diseño ya previsto que enlaza con el clima** (`docs/MOBILIARIO.md`): `paraguero`
  («días de lluvia: −50 % de suciedad en la entrada»), climatización con estaciones
  (4.13), terraza «solo con licencia y buen tiempo», `sombrilla` y `estufa_terraza` (4.14).
  O sea: el diseño **ya da por hecho** que habrá un tiempo meteorológico; falta el sistema.
- **Agua**: el único elemento con agua es el `acuario` (`furniture_models.gd`), y alguna
  jarra en las mesas. No hay mar, ríos ni charcos.
- **Vegetación**: árboles del barrio y plantas de interior (`planta_pequena`, `monstera`,
  `bambu`, `ficus`, `olivo`, `bonsai`...), todas geometría estática y de bajo polígono.
- **Técnica disponible**: ya se usan `MultiMeshInstance3D` (`room_finishes.gd`) y shaders
  propios (solo de interfaz, `canvas_item`, en el menú de inicio). No hay partículas ni
  shaders 3D todavía.

---

## Parte 1 · Atmósfera y cielo

## Physical Sky Atmosphere (cielo físico)

- **Qué es**: un cielo calculado como el de verdad: el color sale de cómo la luz del sol
  atraviesa el aire, y cambia solo con la hora.
- **Veredicto**: ❌ No.
- **En Gastrópolis**: Godot tiene `PhysicalSkyMaterial`, pero con la cámara isométrica el
  cielo casi no se ve, y un cielo «realista» chocaría con la paleta pastel que ya está
  afinada a mano en `iluminacion.json`. El ciclo actual por claves hace lo mismo con más
  control artístico.
- **Coste**: medio (y peor resultado para el estilo).

## Rayleigh Scattering y Mie Scattering (dispersión de la luz)

- **Qué es**: las dos razones físicas de los colores del cielo: Rayleigh hace el cielo azul
  y los atardeceres rojos; Mie es el halo blanquecino alrededor del sol con aire cargado.
- **Veredicto**: ❌ No (como cálculo); su *efecto* ya está pintado.
- **En Gastrópolis**: son parámetros internos de un cielo físico (ver arriba). Lo que el
  jugador percibe (cielo azul de día, dorado al atardecer, morado al anochecer) ya lo dan las
  claves `cielo`, `sol_color` y `ambiente_color` de `iluminacion.json`.
- **Coste**: —.

## Aerial Perspective (perspectiva aérea)

- **Qué es**: lo lejano se ve más pálido y azulado porque hay más aire entre medias.
- **Veredicto**: 🔧 Adaptado.
- **En Gastrópolis**: los edificios del fondo (`_backdrop` en `restaurant_world.gd`) podrían
  mezclar su color un 15-25 % con el color del cielo de cada hora (se actualiza desde
  `DayLight.apply`). Así el local destaca más y el fondo «se aleja», lo que ayuda a leer la
  escena en pantalla pequeña. Alternativa: la niebla de profundidad del `Environment`
  (ver *Height Fog*), aunque con cámara ortográfica la distancia varía poco.
- **Coste**: bajo. **Prioridad**: media.

## Height Fog y Exponential Height Fog (niebla de altura)

- **Qué es**: una neblina que es más espesa cerca del suelo y se aclara al subir; la
  «exponencial» se difumina de forma suave.
- **Veredicto**: 🔧 Adaptado.
- **En Gastrópolis**: Compatibility tiene la niebla sencilla del `Environment`
  (`fog_enabled`, con densidad y `fog_height`). Uso realista: **bruma de madrugada o de
  invierno**, y en días de niebla del sistema de clima. Conviene probarla con la cámara
  ortográfica: si queda rara, se imita con un plano semitransparente con degradado sobre el
  césped y la calzada. Los valores irían en `iluminacion.json` (densidad por hora) o en el
  futuro `clima.json`.
- **Coste**: bajo. **Prioridad**: baja (media si llega el clima).

## Volumetric Fog y Froxel Fog (niebla volumétrica)

- **Qué es**: niebla con volumen real, que recibe luz y sombras (se ve el haz de una farola
  dentro de la niebla). «Froxel» es la técnica que la divide en cubitos en 3D.
- **Veredicto**: ❌ No.
- **En Gastrópolis**: no existe en GL Compatibility y sería carísima en el móvil. Si se
  quiere el halo de las farolas en noches de niebla, se imita con un cono o una tarjeta
  (plano) semitransparente y aditiva bajo cada farola (ver *God Rays*).
- **Coste**: alto (imposible en Compatibility).

## God Rays / Light Shafts y Crepuscular Rays (rayos de luz)

- **Qué es**: haces de luz visibles que entran por una ventana o salen entre las nubes al
  atardecer (los crepusculares son los del cielo).
- **Veredicto**: 🔧 Adaptado (solo los de interior y farolas).
- **En Gastrópolis**: el efecto de pantalla no existe en Compatibility, pero se imita bien
  con **mallas falsas**: un prisma o plano alargado, sin sombras, con material aditivo y un
  degradado, que sale de las ventanas de la fachada hacia el suelo de la sala por la mañana
  y al atardecer (la opacidad la da la hora: `sol_altura` baja = rayo largo y dorado). Lo
  mismo bajo las farolas de noche (cono de luz suave). Los crepusculares del cielo no se
  ven con esta cámara: ❌.
- **Coste**: bajo-medio. **Prioridad**: media (queda muy «acogedor» y es barato).

## Volumetric Clouds (nubes volumétricas)

- **Qué es**: nubes en 3D con volumen, que se iluminan por dentro.
- **Veredicto**: ❌ No.
- **En Gastrópolis**: no se ven con la cámara isométrica y son muy caras. Si alguna vez se
  quieren nubes (pantalla de inicio, vista lejana), basta con nubes low-poly de bolas, como
  los árboles.
- **Coste**: alto.

## Cloud Shadows (sombras de nubes)

- **Qué es**: manchas de sombra que pasan lentamente por el suelo cuando las nubes tapan
  el sol.
- **Veredicto**: 🔧 Adaptado.
- **En Gastrópolis**: es la forma más barata de **contar que el día está nublado sin
  enseñar el cielo**. Se hace con un plano grande sobre el barrio con una textura de manchas
  suaves que se desplaza (o un shader sencillo en el césped/calzada que oscurece según un
  ruido que se mueve). Encaja con el sistema de clima: día soleado = sin manchas; nubes
  sueltas = manchas que pasan; cubierto = sol bajado de energía y ambiente más gris.
- **Coste**: bajo. **Prioridad**: media (ligada al clima).

## Sky Dome (cúpula de cielo)

- **Qué es**: una media esfera gigante pintada con el cielo que rodea la escena.
- **Veredicto**: ❌ No.
- **En Gastrópolis**: con cámara ortográfica cenital la cúpula no se vería; el color de
  fondo actual cumple esa función. Solo tendría sentido si un día hay una vista a ras de
  calle (fachada en primer plano).
- **Coste**: bajo, pero sin beneficio.

## Star Field / Night Sky (cielo estrellado)

- **Qué es**: estrellas y cielo nocturno.
- **Veredicto**: ❌ No (en el juego); ✅ en menús.
- **En Gastrópolis**: en la vista de juego el cielo no se ve. Donde sí cabe es en la
  pantalla de inicio (`start_screen.gd`, la silueta `Skyline` ya es 2D): estrellitas
  parpadeando con un shader `canvas_item` de noche. Es un detalle de menú, no de juego.
- **Coste**: bajo. **Prioridad**: baja.

## Moonlight (luz de luna)

- **Qué es**: la luz fría y suave de la luna, que ilumina de noche.
- **Veredicto**: ✅ Ya está hecho.
- **En Gastrópolis**: `iluminacion.json` convierte el «sol» en luna de noche (color
  `8a98c8`, energía 0,15, altura alta), y el ambiente se vuelve azul. Mejora posible: que la
  luna cambie según la fase del mes (más o menos energía), un guiño barato con el
  `Calendar`.
- **Coste**: bajo. **Prioridad**: baja.

## Weather System (sistema de tiempo meteorológico)

- **Qué es**: el «motor» que decide qué tiempo hace cada día (sol, nubes, lluvia, frío,
  calor) y avisa a los gráficos y a la simulación.
- **Veredicto**: ✅ Sí, y es la pieza clave de esta categoría.
- **En Gastrópolis**: el diseño ya lo pide (paragüero, terraza con buen tiempo,
  climatización por estaciones) y no existe. Propuesta:
  - **Simulación**: `simulation/weather.gd` (lógica pura, `class_name Weather`), con datos en
    `data/clima.json`: para cada mes, probabilidad de sol, nubes, lluvia, (nieve opcional) y
    temperatura media. Cada barrio podría matizarlo, pero bastaría con una ciudad. El tiempo
    de cada día se decide al empezar el día con una semilla guardable (y la previsión de 7
    días del ordenador puede mostrarlo, como la del tiempo en la tele).
  - **Efectos en el juego** (números en JSON): la lluvia **baja la gente de paso** y el
    `ambiente_calle`, **sube los pedidos de comida caliente/sopa** y algo la demanda de los
    vecinos que viven cerca (más cena en casa vs. salir... a decidir), **vacía y cierra la
    terraza** (cuando exista), ensucia la entrada (el `paraguero` lo reduce), y retrasa a
    los proveedores; el calor llena la terraza y pide bebidas frías.
  - **Visual**: `scenes/world3d/weather_view.gd` escucha `Weather` y cambia luz (multiplica
    `sol_energia`, desatura y enfría el ambiente en días grises), partículas, charcos y la
    gente de la calle (paraguas en `Bot`, peatones que van más deprisa).
  - Se guarda en `SaveGame` (tiempo del día y semilla).
- **Coste**: medio (sistema + datos + pruebas). **Prioridad**: alta.

## Rain / Snow Particles (partículas de lluvia y nieve)

- **Qué es**: gotas o copos que caen por la pantalla.
- **Veredicto**: 🔧 Adaptado.
- **En Gastrópolis**: con `CPUParticles3D` (lo seguro en Compatibility) en una caja que
  sigue a la cámara, con **pocas partículas** (200-400) en forma de rayitas alargadas
  semitransparentes; con cámara ortográfica la densidad parece mayor de lo que es. La lluvia
  solo cae fuera: el local no tiene techo visible, así que hay que recortar la caja a la
  calle y el césped (o usar varias cajas pequeñas fuera de `layout.region`). Nieve: copos
  blancos lentos, opcional (Madrid casi no tiene). Alternativa aún más barata: un shader de
  pantalla con rayas que se desplazan, pero mojaría también el interior.
- **Coste**: medio (recortar el interior es lo delicado). **Prioridad**: alta (va con el
  clima).

## Wind System (sistema de viento)

- **Qué es**: un valor global de viento (fuerza y dirección) que mueven a la vez árboles,
  lluvia, toldos y banderolas.
- **Veredicto**: 🔧 Adaptado.
- **En Gastrópolis**: un simple «uniforme global» de shader (`RenderingServer.global_shader_parameter`,
  existe en Compatibility) con la fuerza del viento, que lo pone `Weather`: suave los días
  normales, fuerte en tormenta. Lo leen los árboles (*Vertex Wind*), la inclinación de la
  lluvia y los toldos de la fachada (`facade_view.gd`). No afecta a la simulación (como
  mucho, cierra la terraza con viento fuerte).
- **Coste**: bajo. **Prioridad**: media.

## Dust / Haze (polvo y calima)

- **Qué es**: aire cargado de polvo o bruma de calor que vuelve el ambiente amarillento y
  difuso.
- **Veredicto**: 🔧 Adaptado.
- **En Gastrópolis**: en España la calima existe y se reconoce. Bastaría con un estado de
  tiempo «calima» o «ola de calor» que tiña la luz (más saturación cálida, algo de niebla
  amarillenta con el `fog` del `Environment`). Opcional: motas de polvo flotando con pocas
  partículas en los rayos de luz de las ventanas. Es una variación del sistema de clima,
  no un sistema aparte.
- **Coste**: bajo. **Prioridad**: baja.

## Heat Shimmer (reverberación del calor)

- **Qué es**: el aire que «tiembla» encima del asfalto caliente o de un fogón.
- **Veredicto**: 🔧 Adaptado (solo en la cocina), ❌ en la calle.
- **En Gastrópolis**: en la calle a esta escala no se notaría. En la cocina sí tiene
  gracia: una distorsión leve sobre los fogones y planchas encendidos usando la textura de
  pantalla en un shader (`hint_screen_texture` funciona en Compatibility, con cuidado de
  rendimiento). Más barato y más legible: un poco de vapor/humo con 4-6 partículas sobre
  cada fuego. Enlaza con el «calor de cocina» de `MOBILIARIO.md` 4.4.1: cuanto más calor,
  más vapor, y así el jugador *ve* que le falta una campana.
- **Coste**: bajo (vapor) / medio (distorsión). **Prioridad**: media para el vapor.

---

## Parte 2 · Agua

## FFT Ocean (océano FFT)

- **Qué es**: simulación matemática de un mar abierto realista con millones de olas.
- **Veredicto**: ❌ No.
- **En Gastrópolis**: el juego pasa en un barrio de ciudad, sin mar a la vista. Además es
  muy caro. Si algún día hay un barrio de playa, se resolvería con un plano con un shader
  sencillo de ondas (ver *Gerstner*).
- **Coste**: alto.

## Gerstner Waves (olas de Gerstner)

- **Qué es**: una fórmula sencilla para mover vértices y hacer olas redondeadas.
- **Veredicto**: ❌ No (por ahora).
- **En Gastrópolis**: no hay mar ni lago. Solo tendría sentido en un futuro barrio costero
  («centro turístico», que el GDD cita como posible barrio de datos). Para una fuente de
  plaza bastan ondas de textura, sin mover vértices.
- **Coste**: medio.

## Water Caustics (cáusticas)

- **Qué es**: las redes de luz que dibuja el agua en el fondo de una piscina.
- **Veredicto**: 🔧 Adaptado.
- **En Gastrópolis**: en el **acuario** (`furniture_models.gd`, «acuario»): una textura de
  cáusticas animada en el fondo y, de noche, proyectada suavemente en la pared de detrás. Es
  un mueble premium (650 €) y este brillo lo haría sentir más especial. Se hace con un
  shader que desplaza dos copias de la textura en direcciones distintas.
- **Coste**: bajo. **Prioridad**: baja.

## Underwater Fog (niebla bajo el agua)

- **Qué es**: el tono azulado que hay cuando la cámara está debajo del agua.
- **Veredicto**: ❌ No.
- **En Gastrópolis**: la cámara nunca está bajo el agua.
- **Coste**: —.

## Refraction (refracción)

- **Qué es**: el agua o el cristal «doblan» lo que hay detrás.
- **Veredicto**: ❌ No.
- **En Gastrópolis**: no aporta legibilidad y obliga a leer la pantalla en el shader
  (caro en el móvil). Vasos, acuario y escaparates quedan bien con transparencia simple y
  un brillo.
- **Coste**: medio.

## Foam (espuma)

- **Qué es**: la espuma blanca donde el agua choca.
- **Veredicto**: ❌ No (en agua); idea aprovechable para la cerveza.
- **En Gastrópolis**: sin mar ni río, no hay dónde. Como guiño: la espuma de una caña en la
  barra ya es geometría blanca si se modela así; no necesita técnica.
- **Coste**: —.

## Shoreline Waves (olas de orilla)

- **Qué es**: olas que rompen en la arena siguiendo la costa.
- **Veredicto**: ❌ No.
- **En Gastrópolis**: no hay costa (igual que *FFT Ocean*).
- **Coste**: —.

## Flow Maps (mapas de flujo)

- **Qué es**: una textura que dice hacia dónde corre el agua en cada punto (para ríos,
  regueros).
- **Veredicto**: 🔧 Adaptado (muy limitado).
- **En Gastrópolis**: el único uso razonable es el **agua que corre junto al bordillo**
  cuando llueve (un reguero hacia la alcantarilla), con una textura que se desplaza en una
  dirección; no hace falta un mapa de flujo de verdad. Detalle menor.
- **Coste**: bajo. **Prioridad**: baja.

## Depth-Based Water Color (color según la profundidad)

- **Qué es**: el agua es más clara donde cubre poco y más oscura donde es honda.
- **Veredicto**: ❌ No.
- **En Gastrópolis**: no hay masas de agua. En el acuario se pinta con un degradado
  vertical fijo, sin leer profundidad.
- **Coste**: —.

## Water Reflections (reflejos en el agua)

- **Qué es**: el agua refleja el cielo, las luces y los edificios.
- **Veredicto**: 🔧 Adaptado (en charcos).
- **En Gastrópolis**: no hay SSR en Compatibility, y un `ReflectionProbe` por charco es
  excesivo. Truco: en noches de lluvia, los charcos y la calzada mojada tienen
  **manchas de color emisivas falsas** bajo cada farola y bajo los carteles luminosos de la
  fachada (un plano estirado y difuminado del color de la luz). Es lo que hace bonita una
  calle mojada de noche, y cuesta casi nada.
- **Coste**: bajo. **Prioridad**: media (con el clima).

## Wet Surfaces (superficies mojadas)

- **Qué es**: cuando llueve, el suelo se oscurece y brilla más.
- **Veredicto**: ✅ Sí.
- **En Gastrópolis**: es el efecto de lluvia que más «vende» y uno de los más baratos: al
  llover, `weather_view.gd` oscurece un 20-30 % y baja la rugosidad (`roughness`) del
  material de la calzada, la acera y el césped, y se secan poco a poco cuando para (un valor
  «humedad» 0-1). Con el sol de tarde da brillos. Además se puede reforzar dentro: una
  alfombrilla mojada o huellas en la entrada que conectan con la suciedad (el `paraguero`).
- **Coste**: bajo. **Prioridad**: alta (con el clima).

## Ripples (ondas en charcos)

- **Qué es**: los circulitos que hacen las gotas al caer en un charco.
- **Veredicto**: 🔧 Adaptado.
- **En Gastrópolis**: unos pocos charcos (planos) en la acera y la calzada, con un shader de
  anillos que se expanden o una textura animada por fotogramas. Solo existen cuando llueve.
  Con 4-6 charcos visibles basta para que se entienda.
- **Coste**: bajo. **Prioridad**: baja-media.

---

## Parte 3 · Vegetación y naturaleza

## Foliage Wind Animation y Vertex Wind (movimiento de las plantas con el viento)

- **Qué es**: las hojas y ramas se mecen; «vertex wind» es hacerlo moviendo los vértices
  de la malla en el shader, sin animación de huesos.
- **Veredicto**: ✅ Sí (versión sencilla).
- **En Gastrópolis**: hoy los árboles de la calle (`_tree`) y las plantas de interior están
  quietos. Un shader de vértices que balancea un poco la copa según la altura (más arriba,
  más movimiento) y el `Wind System` haría la escena mucho más viva, sobre todo con el juego
  en pausa o poco movimiento. Las copas son esferas sueltas: se puede mover cada esfera
  entera (desplazar el nodo con un seno, sin shader) o usar un shader que mueva más los
  vértices altos. Fuera, viento según el clima; dentro, casi nada (un leve vaivén cuando se
  abre la puerta o con un ventilador de techo).
- **Coste**: bajo. **Prioridad**: alta (lo nota todo el mundo y cuesta poco).

## Pivot Painter (pintor de pivotes)

- **Qué es**: una herramienta de Unreal que guarda en la malla el punto de giro de cada
  rama, para que cada una se doble desde su base.
- **Veredicto**: ❌ No.
- **En Gastrópolis**: es una herramienta de otro motor para árboles detallados. Nuestros
  árboles son cinco bolas: cada bola ya *es* su propia rama con su pivote (su nodo).
- **Coste**: —.

## Grass Instancing (hierba instanciada)

- **Qué es**: dibujar miles de briznas de hierba a la vez con una sola orden a la tarjeta
  gráfica.
- **Veredicto**: 🔧 Adaptado (con moderación).
- **En Gastrópolis**: el césped es un plano verde. Unas **matas sueltas** (no césped
  denso) con `MultiMeshInstance3D` (ya se usa en `room_finishes.gd`) en los bordes del
  césped, al pie de los árboles y junto a la acera darían textura sin coste real: unas
  pocas centenas de matas de 3-4 triángulos. Hierba densa en todo el suelo: no, ni falta
  que hace con este estilo.
- **Coste**: bajo. **Prioridad**: media.

## Grass Interaction (hierba que se aparta al pisarla)

- **Qué es**: la hierba se dobla cuando pasa un personaje.
- **Veredicto**: ❌ No.
- **En Gastrópolis**: los personajes no pisan el césped (van por la acera y el local) y a
  esta distancia no se apreciaría.
- **Coste**: medio, sin beneficio.

## Tree Impostors (impostores de árboles)

- **Qué es**: sustituir los árboles lejanos por una imagen plana del árbol que siempre mira
  a la cámara.
- **Veredicto**: ❌ No (no hace falta).
- **En Gastrópolis**: hay unas pocas decenas de árboles de 5 esferas; son baratos. Si algún
  día crece mucho el barrio visible, primero se bajaría el número de segmentos de las
  esferas o se unirían en una sola malla con `MultiMesh`.
- **Coste**: —.

## Foliage Translucency y Leaf Backlighting (hojas a contraluz)

- **Qué es**: la luz atraviesa las hojas y, a contraluz, brillan en verde amarillento.
- **Veredicto**: 🔧 Adaptado.
- **En Gastrópolis**: `StandardMaterial3D` tiene *backlight* (luz trasera) y funciona en
  Compatibility; activándolo en el material de las copas con un verde amarillo, al
  atardecer (sol bajo, `sol_altura` de `iluminacion.json`) los árboles de la calle
  brillarían a contraluz. Alternativa aún más barata: aclarar las hojas un poco con la hora
  desde `DayLight`. Detalle bonito y muy barato.
- **Coste**: bajo. **Prioridad**: baja.

## Alpha-to-Coverage (alfa a cobertura)

- **Qué es**: una forma de suavizar los bordes de hojas recortadas (texturas con huecos) usando
  el antidentado MSAA.
- **Veredicto**: ❌ No (por ahora).
- **En Gastrópolis**: nuestra vegetación es geometría maciza, sin texturas recortadas. Solo
  sería útil si se añaden matas o hojas con textura con huecos (*Grass Instancing*); el
  juego ya usa MSAA 2× (`project.godot`), así que llegado el caso se activaría en ese
  material (`alpha_antialiasing_mode`); conviene comprobar que va en WebGL 2.
- **Coste**: bajo.

## Dithered LOD Transition (transición de detalle con tramado)

- **Qué es**: al cambiar un objeto lejano por su versión simple, se funden con un patrón de
  puntitos en vez de saltar de golpe.
- **Veredicto**: ❌ No.
- **En Gastrópolis**: no hay versiones de detalle de la vegetación ni hace falta (la cámara
  ortográfica ve todo a una distancia parecida). El tramado sí puede servir para otra cosa:
  **desvanecer árboles o edificios que tapan el local** al girar la cámara (hoy el fondo se
  esconde de golpe). Eso es tema de la categoría de cámara.
- **Coste**: —.

## Procedural Scattering (reparto automático)

- **Qué es**: repartir plantas, piedras o detalles por el terreno con reglas y azar, en vez
  de colocarlos a mano.
- **Veredicto**: ✅ Sí (ya se hace en parte).
- **En Gastrópolis**: `_build_surroundings` ya reparte árboles y farolas con un patrón
  fijo. Mejora: un reparto con semilla fija por barrio y local (matas, flores en los
  alcorques, bancos, papeleras, bolardos), respetando la zona donde el local puede crecer.
  Los parámetros (densidad, tipos) en JSON por barrio. Va de la mano de *Biome Rules*.
- **Coste**: bajo-medio. **Prioridad**: media.

## Biome Rules (reglas de bioma)

- **Qué es**: cada zona tiene su propia vegetación y aspecto (desierto, bosque...).
- **Veredicto**: 🔧 Adaptado: **«biomas» = barrios**.
- **En Gastrópolis**: cada barrio podría tener su paisaje en `barrios.json` (`paisaje`):
  acomodado con plátanos de sombra grandes, setos y jardineras; universitario con césped
  descuidado, bicis y papeleras; alternativo con alcorques con flores y grafitis; oficinas
  con calle más gris, pocos árboles podados y bolardos. Da personalidad al barrio elegido
  sin código nuevo de render, solo datos y unos modelos low-poly. También las estaciones:
  copas naranjas en otoño, ramas casi peladas en invierno, flores en primavera (con el
  `Calendar` que ya existe).
- **Coste**: medio (sobre todo modelado). **Prioridad**: media-alta (las estaciones en los
  árboles son baratas y se ven mucho).

## Ground Cover (cubierta del suelo)

- **Qué es**: la capa de detalle sobre el suelo: matas, flores, hojas caídas, tréboles.
- **Veredicto**: 🔧 Adaptado.
- **En Gastrópolis**: igual que *Grass Instancing*: matas y florecillas con `MultiMesh` en
  los bordes del césped y los alcorques. Con las estaciones: **hojas caídas en otoño** en la
  acera (pocas instancias planas de colores cálidos). Además rompen el plano verde uniforme,
  que es lo que más «a maqueta vacía» suena del exterior actual.
- **Coste**: bajo. **Prioridad**: media.

## Rocks & Debris Scattering (piedras y desperdicios)

- **Qué es**: repartir piedras, ramas, basura u otros restos por el escenario.
- **Veredicto**: 🔧 Adaptado (en versión urbana).
- **En Gastrópolis**: en un barrio no hay rocas, pero sí «restos» urbanos: alguna hoja,
  un papel, colillas... Con cuidado: en un juego cuqui la basura debe ser un **aviso**, no
  decoración. Idea con sentido de juego: si la terraza o la entrada están sucias (la
  simulación ya tiene suciedad, `_sync_dirt`), aparecen papeles en la acera de delante; el
  universitario puede tener algo más de «vida» (bicis, contenedores).
- **Coste**: bajo. **Prioridad**: baja.

## Terrain Blending (fusión con el terreno)

- **Qué es**: suavizar la unión entre objetos y el suelo (por ejemplo, que una roca no parezca
  pegada encima de la hierba).
- **Veredicto**: 🔧 Adaptado (mínimo).
- **En Gastrópolis**: no hay terreno con relieve; las uniones son entre cajas planas
  (césped, acera, calzada). Basta con un bordillo o una franja de color intermedia y una
  sombra falsa (un disco oscuro semitransparente) al pie de árboles y farolas, que además
  ayuda a «asentarlos» cuando el sol está alto o de noche, sin sombra real.
- **Coste**: bajo. **Prioridad**: baja.

## Landscape Layers (capas de paisaje)

- **Qué es**: pintar el terreno con varias capas de material (hierba, tierra, camino)
  mezcladas con máscaras.
- **Veredicto**: ❌ No.
- **En Gastrópolis**: el suelo exterior son unas pocas cajas de colores planos, que es lo
  que pide el estilo low-poly pastel. Un sistema de capas es para terrenos grandes y
  naturales. Si se quiere un camino de tierra o un parterre, se añade otra caja de color.
- **Coste**: medio, sin beneficio.

---

## Propuesta para la categoría

Ordenadas por lo que ganaría el jugador frente a lo que cuestan:

1. **Tiempo meteorológico que se juega** (*Weather System*). Cada día amanece con un tiempo
   (sol, nubes, lluvia, calor, frío) según el mes, que el ordenador anuncia en la previsión
   de 7 días. Cambia la partida: con lluvia pasa menos gente, se piden más platos
   calientes, se ensucia la entrada (el paragüero por fin sirve) y la terraza se vacía; con
   calor la terraza se llena. Da un motivo para mirar la previsión y planificar compras y
   personal. Lógica en `simulation/weather.gd` + `data/clima.json`, guardado en la partida y
   con pruebas. **Coste: medio.** **Menú de pruebas**: botones «Hoy: sol / nubes / lluvia /
   calor / frío» y una situación preparada «Día de lluvia en hora punta».

2. **La lluvia se ve** (*Rain Particles*, *Wet Surfaces*, *Water Reflections* falsos,
   *Ripples*). Lluvia con pocas partículas solo fuera del local, calzada y acera que se
   oscurecen y brillan, manchas de luz de las farolas en el suelo mojado de noche, charcos
   con ondas y peatones más deprisa (con paraguas, si se añade a `Bot`). Hace el barrio
   mucho más vivo y bonito, sobre todo de noche. **Coste: medio.** **Menú de pruebas**: el
   mismo botón «lluvia» y uno «parar de llover» para ver cómo se seca.

3. **Árboles y plantas que se mueven** (*Foliage Wind*, *Wind System*). Un vaivén suave
   de las copas de la calle y de las plantas de interior, más fuerte en días de viento o
   tormenta. Es lo más barato de la lista y se nota siempre. **Coste: bajo.** **Menú de
   pruebas**: «Viento: calma / normal / fuerte».

4. **Las estaciones se ven en el barrio** (*Biome Rules* por estación, *Ground Cover*).
   Árboles verdes en verano, naranjas con hojas en la acera en otoño, casi pelados en
   invierno, con flores en primavera; matas y flores en alcorques y bordes del césped.
   Aprovecha el calendario que ya existe (la partida empieza en septiembre: el otoño llega
   pronto y se nota el paso del tiempo). **Coste: bajo-medio.** **Menú de pruebas**: «Saltar
   al mes…» (o «siguiente estación») para ver el cambio sin jugar meses.

5. **Barrios con paisaje propio** (*Biome Rules* por barrio, *Procedural Scattering*). Cada
   barrio con su calle: el acomodado con setos y árboles grandes, el universitario con bicis
   y césped descuidado, oficinas más gris... Refuerza la elección de barrio al empezar.
   **Coste: medio** (sobre todo modelos). **Menú de pruebas**: ya se puede empezar en cada
   barrio con las situaciones preparadas; bastaría con «Local vacío» en cada uno.

6. **Luz con más calidez** (*God Rays* falsos y vapor en la cocina por *Heat Shimmer*).
   Haces de luz dorada que entran por las ventanas por la mañana y al atardecer, y vapor
   sobre los fogones encendidos que crece con el calor de la cocina (así se *ve* que falta
   una campana). **Coste: bajo.** **Menú de pruebas**: el adelanto de horas que ya existe
   (ir a las 8:00 o a las 20:00) y «hora punta de comida» para ver la cocina a tope.

Todo lo anterior cabe en GL Compatibility sin niebla volumétrica, SSR ni nada de lo que
falta: son materiales que cambian de valor, `CPUParticles3D` con pocas partículas,
`MultiMesh` y mallas falsas con transparencia. Quedan descartados el mar, las nubes
volumétricas, el cielo físico y los sistemas de terreno, que no encajan con una ciudad vista
desde arriba ni con el estilo pastel.
