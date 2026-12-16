# Construcción del mundo y composición visual

> Categoría 9 del análisis de conceptos (ver [`_encargo.md`](_encargo.md)).

**Lo que hay hoy.** Fuera del local, todo lo dibuja `restaurant_world.gd → _build_surroundings()`:
un césped de 120 × 120 m, una calzada recta a la izquierda (lado de la fachada) con bordillo,
línea discontinua, árboles y farolas cada 4 m; una acera detrás; y una hilera de edificios
de colores pastel al fondo (norte), de 3 a 5,4 m de alto, con ventanas que se encienden de
noche (`set_windows_lit`) y que se esconden si la cámara mira desde detrás. Por la acera pasa
gente (`street_life.gd`); la cantidad depende de la hora y de `ambiente_calle` del barrio.
La fachada la decora el jugador (`facade_view.gd`, `data/fachada.json`).

**Lo que falta.** El entorno es **idéntico en los cuatro barrios y en los cinco locales**:
`barrios.json` no tiene ningún dato visual, y la ubicación de `locales.json` (calle
secundaria, calle principal, esquina, plaza), que el jugador paga en visibilidad, no se ve.
El GDD lo tiene pendiente (5.3, punto 5: «fachada y calle según el barrio»). Los barrios solo
se distinguen por su color en el menú de inicio (`StartScreen.DISTRICT_COLORS`: universitario
azul, oficinas morado, alternativo rosa, acomodado naranja).

**Dos lecturas de «construir».** En cada concepto se distingue:
- 🏙️ **Barrio**: el mundo que rodea al restaurante (calle, edificios, gente). Lo hace el juego.
- 🔨 **Jugador**: herramientas o reglas del modo Construir (solar, paredes, habitaciones,
  muebles, fachada), o ideas de diseño para que lo que monta el jugador luzca.

La cámara es ortográfica, con zoom entre 4 y 20 m de alto de encuadre (`iso_camera.gd`): el
mundo visible es pequeño. Eso decide casi todo lo de esta categoría.

---

## World Partition / Streaming

- **Qué es**: partir un mundo enorme en trozos y cargar solo los que están cerca de la cámara.
- **Veredicto**: ❌ No.
- **En Gastrópolis**: el mundo es un local y su calle; con el zoom máximo se ven unos 35 × 20 m.
  No hay nada que trocear. Si algún día se pudiera mirar lejos, bastaría con
  `visibility_range_end` en los edificios del fondo (sí existe en Compatibility).
- **Coste**: —.

## Open World Streaming

- **Qué es**: lo anterior aplicado a un mundo abierto que se recorre sin pantallas de carga.
- **Veredicto**: ❌ No.
- **En Gastrópolis**: no hay mundo abierto. Cuando llegue «abrir un segundo local» (GDD 5.1)
  será otra escena con su propia simulación, no un mundo continuo. Cargar escenas enteras es
  más simple y más barato en el móvil.
- **Coste**: —.

## Procedural Content Generation (PCG)

- **Qué es**: que el ordenador genere el escenario (edificios, calles, objetos) siguiendo unas
  reglas, en vez de colocarlo todo a mano.
- **Veredicto**: 🔧 Adaptado (ya hay un esbozo).
- **En Gastrópolis**: 🏙️ los edificios del fondo ya salen de un bucle (anchos y alturas con
  `i2 % 3`, cinco colores). Propuesta: una **«receta de barrio»** en `barrios.json`
  (`"calle_visual"`: paleta, tipos de edificio, alturas, árboles, objetos de calle) y un
  `scenes/world3d/barrio_view.gd` que la lea con una **semilla fija por partida** (el barrio
  no cambia al cargar). Así el universitario saldría con bloques de ladrillo y una facultad,
  el acomodado con chalets y setos, etc. Añadir un barrio seguiría siendo «solo datos».
- **Coste**: medio (trabajo), bajo (móvil: se genera una vez). **Prioridad**: alta.

## Data Layers

- **Qué es**: capas de objetos que se encienden o se apagan todas a la vez según la situación
  (de noche, en Navidad, durante un evento).
- **Veredicto**: 🔧 Adaptado.
- **En Gastrópolis**: Godot no tiene «Data Layers», pero sí **grupos de nodos**, y ya se usan
  (`brillo`, `luz_ambiente` para la noche). 🏙️ Se ampliaría con capas `temporada_navidad`
  (guirnaldas en las farolas), `verano` (sombrillas, árboles más verdes), `otoño` (hojas en
  la acera) y `evento_obras` (vallas y conos para «obras en la calle», GDD 5.10). Las
  decidiría el calendario de la simulación (`Calendar`); la escena solo enciende el grupo.
- **Coste**: bajo. **Prioridad**: media.

## Level Instances

- **Qué es**: piezas de escenario prefabricadas (una manzana, una plaza) que se reutilizan
  muchas veces.
- **Veredicto**: 🔧 Adaptado (para el jugador ya existe).
- **En Gastrópolis**: 🔨 la idea ya está en el modo Construir: las **habitaciones hechas**
  (`habitaciones_hechas.json`) son prefabricados que el jugador coloca de un toque.
  🏙️ Para el barrio, los «módulos» serían funciones de modelo como las de `FurnitureModels`
  (chalet, bloque con balcones, torre de cristal, quiosco, parada de autobús) que usa la
  receta del apartado PCG. No hacen falta escenas `.tscn`: se construyen por código, como todo.
- **Coste**: bajo (va con PCG). **Prioridad**: media.

## Landscape Sculpting

- **Qué es**: modelar el terreno (colinas, valles) con pinceles.
- **Veredicto**: ❌ No.
- **En Gastrópolis**: es una ciudad llana vista desde arriba; el suelo son cajas planas y la
  rejilla de construcción supone suelo plano. Un desnivel no aportaría nada al restaurante y
  complicaría los caminos. Como mucho, unos escalones o un alcorque son decorado, no terreno.
- **Coste**: —.

## Spline Tools

- **Qué es**: dibujar una curva y que el juego coloque cosas a lo largo de ella (una valla, un
  camino, una guirnalda).
- **Veredicto**: 🔧 Adaptado.
- **En Gastrópolis**: `Path3D`/`Curve3D` existen y funcionan en Compatibility. 🏙️ Usos:
  paseantes que no van en línea recta por el carril fijo `LANE_X` (esquivan un árbol, cruzan
  por el paso de cebra) y la catenaria de las guirnaldas. 🔨 Más adelante, la **terraza**
  (MOBILIARIO 4.14) podría delimitarse arrastrando una línea de jardineras por la acera, igual
  que las paredes se arrastran de esquina a esquina.
- **Coste**: bajo-medio. **Prioridad**: baja.

## Road Generation

- **Qué es**: generar calles y cruces automáticamente a partir de reglas o de un trazado.
- **Veredicto**: 🔧 Adaptado.
- **En Gastrópolis**: 🏙️ no hace falta una red de calles, pero sí que **la calle cambie con el
  local**, porque el jugador paga por ello (`visibilidad` en `locales.json`): *calle
  secundaria* = calzada estrecha de un carril y coches aparcados; *calle principal* = dos
  carriles, paso de cebra y parada de autobús; *esquina* = cruce con una segunda calle por
  abajo (el local «amplio» dice tener dos fachadas); *plaza* = adoquines, fuente y bancos en vez
  de calzada. Cuatro plantillas en datos, no un generador general.
- **Coste**: medio. **Prioridad**: alta.

## Set Dressing

- **Qué es**: «vestir» el escenario con los objetos que lo hacen creíble (bancos, papeleras,
  buzones, macetas).
- **Veredicto**: ✅ Sí.
- **En Gastrópolis**: 🔨 dentro ya se hace bien (barra con caja, vitrina y grifo de cerveza,
  almacén con cajas, despacho con libros). 🏙️ Fuera solo hay árboles y farolas. Faltan
  papeleras, bancos, contenedores, bicis aparcadas, buzón, un quiosco o una parada de
  autobús, distintos por barrio (bicis y carteles en el universitario; jardineras y coches
  buenos en el acomodado). Va dentro de la receta de barrio.
- **Coste**: bajo-medio. **Prioridad**: alta.

## Environmental Storytelling

- **Qué es**: contar cosas con el escenario, sin texto: que el jugador entienda qué pasa
  mirando.
- **Veredicto**: ✅ Sí (el concepto que más encaja).
- **En Gastrópolis**: 🔨 ya existe dentro y es valioso: platos sucios en las mesas sin
  recoger y manchas en el suelo (`_sync_dirt`). Se ampliaría con el **desgaste** de muebles
  (MOBILIARIO 3.5), bolsas de basura junto a la puerta trasera si nadie limpia o una planta
  mustia. 🏙️ Fuera: los **rivales** de `competencia` (La Tasca del Campus, Le Jardin…) como
  fachadas con su rótulo al otro lado de la calle, con cola cuando están llenos; carteles de
  fiestas de facultad en exámenes o junio; la calle de oficinas desierta el domingo. Todo
  sale de datos que la simulación ya tiene.
- **Coste**: medio. **Prioridad**: alta.

## Composition

- **Qué es**: cómo se reparten las cosas dentro del encuadre para que la vista vaya a lo
  importante.
- **Veredicto**: 🔧 Adaptado.
- **En Gastrópolis**: la cámara ya encuadra el local (`fit_layout`, y al entrar en Construir
  lo encaja en el hueco libre del panel). Falta que el entorno **enmarque** sin competir:
  edificios del fondo más bajos y sencillos justo detrás del local y más altos hacia los
  lados (forma de «U»), árboles solo en los bordes del encuadre y nada alto entre la cámara
  y la sala. Es una regla de diseño para la receta de barrio, no código nuevo.
- **Coste**: bajo. **Prioridad**: media.

## Leading Lines

- **Qué es**: líneas del escenario (un bordillo, una fila de farolas) que llevan la mirada
  hacia un punto.
- **Veredicto**: 🔧 Adaptado.
- **En Gastrópolis**: 🏙️ hoy el bordillo y la fila de farolas corren paralelos a la fachada y
  no señalan nada. Se puede hacer que **apunten a la puerta**: un paso de cebra frente a la
  entrada, la junta del pavimento de la acera, un felpudo y la luz de los faroles. La cola de
  fuera ya forma una línea hacia la puerta. 🔨 Para el jugador: un toldo corrido o una
  guirnalda ya hacen de línea; se puede explicar en la tarjeta («lleva la vista a tu entrada»).
- **Coste**: bajo. **Prioridad**: baja.

## Value Hierarchy

- **Qué es**: ordenar lo claro y lo oscuro para que lo importante tenga más contraste que el
  fondo.
- **Veredicto**: 🔧 Adaptado.
- **En Gastrópolis**: ahora los edificios del fondo (`f1d9c4`, `dfe7ef`…) tienen casi la misma
  claridad que las paredes del local (`f3ece0`) y que los bots blancos: compiten con el
  restaurante. Regla: el fondo, **más plano y con menos contraste** (aclararlo y mezclarlo con
  el color del cielo, como hace la distancia en la vida real), el césped y la calzada un punto
  más apagados, y el máximo contraste dentro de la sala. Se hace mezclando los colores en
  `barrio_view.gd` según la distancia o con la niebla de profundidad sencilla del
  `Environment` (sí existe en Compatibility; conviene probarla en el móvil).
- **Coste**: bajo. **Prioridad**: alta.

## Color Scripting

- **Qué es**: planificar la paleta de colores de cada momento o lugar (como en las películas
  de Pixar, cada escena tiene sus colores).
- **Veredicto**: 🔧 Adaptado (por horas ya está hecho).
- **En Gastrópolis**: el guion de color **por horas** existe: `data/iluminacion.json` (hora
  dorada, anochecer azul, noche). Falta el guion **por barrio**: una `paleta` en `barrios.json`
  que siga su color del menú — universitario azul (ladrillo y azul), oficinas morado (gris
  azulado y cristal), alternativo rosa (colores vivos y grafiti), acomodado naranja (crema,
  terracota y verde de jardín) — y quizá un leve tinte propio de la luz. Y **por estación**
  (otoño ocre, Navidad), con las capas del apartado Data Layers.
- **Coste**: bajo. **Prioridad**: alta.

## Silhouette Readability

- **Qué es**: que cada cosa se reconozca solo por su contorno, aunque sea pequeña.
- **Veredicto**: ✅ Sí.
- **En Gastrópolis**: 🔨 los bots ya se distinguen por su contorno (gorro de cocinero,
  pajarita y delantal, niños más pequeños) y eso hay que mantenerlo al añadir ropa. 🏙️ Lo nuevo
  sería que **cada barrio tenga su silueta de fondo**: tejados a dos aguas y setos
  (acomodado), torres altas y lisas (oficinas), bloques con balcones y una facultad con
  frontón (universitario), casas estrechas con buhardillas, chimeneas y un depósito de agua
  (alternativo). Hoy todos son cajas iguales.
- **Coste**: medio (va con PCG). **Prioridad**: alta.

## Scale Reference

- **Qué es**: objetos de tamaño conocido (una puerta, una persona) que hacen que el jugador
  entienda el tamaño de todo lo demás.
- **Veredicto**: ✅ Sí (hay una incoherencia que corregir).
- **En Gastrópolis**: la escala es «cuqui» pero debe ser coherente: un bot mide unos 0,8 m, la
  puerta 1,32 m, las paredes del local 1,6 m y las farolas 2,1 m. Sin embargo, **las plantas
  de los edificios del fondo miden 1 m** (una fila de ventanas por metro), menos que la pared
  del restaurante: parecen casas de muñecas. Conviene que cada planta mida lo mismo que la
  pared del local (~1,6 m) y que el portal de cada edificio sea como la puerta del jugador.
- **Coste**: bajo. **Prioridad**: media.

## Clutter / Props

- **Qué es**: la cantidad de objetos pequeños sueltos; da vida, pero si sobra, la pantalla se
  vuelve ilegible y el juego va más lento.
- **Veredicto**: 🔧 Adaptado.
- **En Gastrópolis**: en una pantalla de móvil el desorden se paga doble. Reglas: 🏙️ objetos
  de calle **en los bordes** y lejos de la puerta y de la cola; muchas copias iguales con
  `MultiMeshInstance3D` (ya se usa en `room_finishes.gd`), sin sombra los pequeños.
  Hoy cada árbol son 6 mallas sueltas: con más árboles habría que juntarlos.
  🔨 Para el jugador, MOBILIARIO ya castiga repetir piezas; se podría añadir «vestir la mesa»
  automático (vela, servilletero, carta) según la colección, que da vida sin que el
  jugador tenga que colocar cosas diminutas.
- **Coste**: medio. **Prioridad**: media.

---

## Propuesta para la categoría

1. **Cada barrio con su propia calle** (PCG + Silhouette + Color Scripting + Set Dressing).
   Lo que gana el jugador: al elegir barrio, **se ve** dónde está; el universitario tiene
   ladrillo, bicis y una facultad, el acomodado chalets y setos, las oficinas torres de
   cristal, el alternativo casas viejas de colores y grafiti. Hoy los cuatro son iguales.
   Se hace con un bloque `calle_visual` en `barrios.json` y un `scenes/world3d/barrio_view.gd`
   nuevo (saca el entorno de `restaurant_world.gd`, que ya es grande). **Coste medio.**
   Menú de pruebas: **«Cambiar barrio de la vista»** (recorre los cuatro sin empezar partida).

2. **La calle según el local que compras** (Road Generation). Calle secundaria estrecha,
   calle principal con paso de cebra y autobús, esquina con cruce, plaza con fuente. Lo que
   gana: entiende **por qué** un local cuesta más y atrae más gente de paso.
   **Coste medio.** Menú de pruebas: **«Ver ubicación: secundaria / principal / esquina /
   plaza»** sobre el restaurante montado.

3. **El restaurante, lo que más destaca** (Value Hierarchy + Composition + Scale Reference).
   Fondo más suave y plano, edificios más bajos justo detrás del local, y plantas de edificio
   a la escala de la pared. Lo que gana: el local y su gente se leen mejor en una pantalla
   pequeña. **Coste bajo** (unos colores y medidas). Se comprueba con capturas en las
   situaciones ya existentes (restaurante montado, hora dorada, noche).

4. **Los rivales y el barrio cuentan cosas** (Environmental Storytelling). Fachadas de la
   competencia al otro lado de la calle, con su nombre y cola cuando les va bien; carteles y
   detalles según la semana y el mes; dentro, desgaste y basura cuando el local se descuida.
   Lo que gana: entiende la situación **mirando**, sin abrir el ordenador. **Coste medio.**
   Menú de pruebas: **«Rival lleno»** y **«Local descuidado»** como situaciones preparadas.

5. **Capas de temporada y eventos** (Data Layers). Navidad, verano, otoño y «obras en la
   calle», encendidas por el calendario. Lo que gana: el paso del tiempo se nota en la calle.
   **Coste bajo.** Menú de pruebas: **«Forzar temporada: navidad / verano / otoño / obras»**.

Orden recomendado: 3 (barato e inmediato), después 1 y 2 juntos (comparten
`barrio_view.gd`), y luego 4 y 5 sobre esa base.
