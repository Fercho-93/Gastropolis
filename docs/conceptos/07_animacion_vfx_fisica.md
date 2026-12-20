# Animación, personajes, efectos y física

Repaso, concepto a concepto, de qué técnicas de animación de personajes, efectos visuales y
física tienen sentido en Gastrópolis (Godot 4.5, *GL Compatibility*, navegador del móvil).

## Punto de partida: qué hay hoy

- **Personajes** (`game/scenes/characters/bot.gd`): cada muñeco se monta con formas básicas
  (cápsula, esferas, conos) colgadas de unos pocos nodos: `_rig` (todo el cuerpo), `_torso`,
  dos pivotes de mano y dos pies. **No hay esqueleto ni `AnimationPlayer`**: todo se anima por
  código en `_animate()` con senos y cosenos, en cada fotograma.
- **Poses** (`Pose`: de pie, andando, sentado, trabajando) y, **encima**, el **gesto** de la
  actividad de la IA (`activity`): de clientes (`_animate_customer_activity`: beber, móvil,
  foto, reloj, charlar, carta, mirar, asomarse, mano, brindar, aplaudir, llorar, quejarse) y de
  personal (`_animate_staff_activity`: bostezar, estirarse, servilletas, cubiertos, sillas,
  móvil, charlar, discutir, café, comer, remover, cortar, nevera, pase). Los gestos vienen de
  `data/acciones_clientes.json` y de la vida del personal (`docs/IA_PERSONAJES.md`).
- **Cara**: el visor lleva una textura de ojos dibujada por código (feliz, normal, enfadado,
  cerrados) y **parpadeo** al azar. No hay boca (decisión de diseño, GDD 6).
- **Detalles que ya dan vida**: respiración (el torso se estira un 1 %), delantales y tabardos
  que **cuelgan de la cintura y se balancean** al andar (`_hanging`), giro suave al cambiar de
  dirección, bocadillo de pensamiento que aparece con un «pop» y flota.
- **Velocidad de juego**: andar usa el tiempo de juego (a ×8 se anda más deprisa) y los gestos
  del personal usan el tiempo real, para que a ×16 no se conviertan en un temblor.
- **Efectos y física**: ✅ **ya hay una primera biblioteca de partículas** (`scenes/fx/`,
  datos en `data/efectos.json`: humo, vapor, migas, chispas y confeti; ver el GDD, apartado
  10, y `docs/captura_efectos.png`). Lo que sigue sin existir es la física y las sacudidas de
  cámara. *Descripción de antes de la biblioteca:* **no había ninguno**. No hay partículas (`CPUParticles3D`,
  `GPUParticles3D`), ni cuerpos físicos, ni sacudidas de cámara. Los fogones son placas
  rojas con brillo fijo (`restaurant_world.gd`, `_build_furniture`), los platos sucios y las
  manchas del suelo son mallas que se muestran u ocultan (`_sync_dirt`).
- **Momentos que ya existen en la simulación y no se ven**: plato que se le cae al camarero
  (`staff_ai.gd` `finish`, deja mancha y un aviso), plato quemado (`kitchen.gd` `burn_dish`),
  cumpleaños (aviso y tarta de la casa), plato frío si espera más de 10 min en el pase, niño
  que llora. Hoy solo se comunican con un texto (`announcement`).

---

# Animación y personajes

## Skeletal Animation (animación por esqueleto)

**Qué es:** el personaje tiene un «esqueleto» de huesos invisibles y la malla se deforma al
moverlos; las animaciones se hacen en un programa como Blender.
**Veredicto:** ❌ *No* (por ahora).
**En Gastrópolis:** los muñecos son piezas rígidas sin brazos ni piernas que doblar: la
jerarquía de nodos (`_rig` → `_torso` → manos) ya hace de esqueleto sin coste de deformar la
malla. Solo tendría sentido si se cumple el pendiente del GDD 6 de sustituirlos por modelos de
Blender; `Skeleton3D` funciona en Compatibility, pero cada personaje deformado cuesta más en
el móvil y habría que rehacer todos los gestos.
**Coste:** alto.

## Control Rig

**Qué es:** herramienta de Unreal para mover un esqueleto con controles y reglas dentro del
motor, sin pasar por Blender.
**Veredicto:** ❌ *No*.
**En Gastrópolis:** no existe en Godot y no hay esqueleto. Lo equivalente ya es el propio
`bot.gd`: cada gesto son unas pocas líneas que giran manos y torso.
**Coste:** —.

## IK (Inverse Kinematics, cinemática inversa)

**Qué es:** en vez de decir cuánto gira cada articulación, se dice «la mano tiene que tocar
este vaso» y el motor calcula cómo doblar el brazo.
**Veredicto:** 🔧 *Adaptado*.
**En Gastrópolis:** las manos son esferas que giran en un pivote del hombro, no hay codo. Se
puede imitar la idea con una función pequeña que oriente el pivote hacia un punto (el vaso,
el plato, el hombro del compañero en el brindis) en vez de usar ángulos fijos. Los nodos de IK
de Godot (`SkeletonIK3D` está en desuso y los modificadores nuevos necesitan esqueleto; no
está claro qué trae exactamente la 4.5) no sirven sin esqueleto.
**Coste:** bajo. **Prioridad:** baja.

## Full-Body IK (IK de cuerpo entero)

**Qué es:** IK que mueve todo el cuerpo a la vez (cadera, columna, brazos) para alcanzar algo
manteniendo el equilibrio.
**Veredicto:** ❌ *No*.
**En Gastrópolis:** un muñeco tipo «judía» no tiene columna ni caderas; no se notaría.
**Coste:** —.

## Foot IK / Foot Placement (pies bien apoyados)

**Qué es:** ajustar los pies para que pisen bien el suelo (escaleras, cuestas) y no
«patinen» al andar.
**Veredicto:** 🔧 *Adaptado* (solo la parte de no patinar).
**En Gastrópolis:** el suelo es plano y no hay escaleras, así que el ajuste a la altura sobra.
Pero el paso tiene una frecuencia fija (`sin(t * 9.0)`) mientras que la velocidad real cambia
(rapidez del empleado, cansancio, bloqueos): hay pies que patinan. Basta con avanzar la fase
del paso según la distancia recorrida en el fotograma (y no según el tiempo), en `_animate`.
**Coste:** bajo. **Prioridad:** media.

## Motion Matching

**Qué es:** el motor busca en una base de miles de animaciones capturadas el trocito que mejor
encaja con el movimiento que pide el juego. Se usa en juegos de acción realistas.
**Veredicto:** ❌ *No*.
**En Gastrópolis:** no hay capturas de movimiento ni un personaje que controle el jugador
con precisión; el coste de memoria y de cálculo no cabe en un navegador móvil.
**Coste:** —.

## Animation Blending (fundido entre animaciones)

**Qué es:** pasar de una animación a otra mezclándolas poco a poco, en vez de saltar.
**Veredicto:** 🔧 *Adaptado*.
**En Gastrópolis:** hoy el cambio es instantáneo: al sentarse, levantarse o pasar de andar a
trabajar, las manos y el cuerpo saltan de golpe a la nueva postura. Se arregla guardando los
valores del fotograma anterior (ángulos de manos, altura del `_rig`, inclinación) y
acercándolos al nuevo objetivo con `lerp` en unas décimas de segundo. Es la mejora de
animación más visible por su coste.
**Coste:** bajo. **Prioridad:** alta.

## Blend Spaces (espacios de mezcla)

**Qué es:** mezclar varias animaciones según un valor (por ejemplo, andar ↔ correr según la
velocidad).
**Veredicto:** 🔧 *Adaptado*.
**En Gastrópolis:** no hay animaciones que mezclar, pero la idea se aplica a los parámetros:
la amplitud del balanceo y de los brazos puede crecer con la velocidad (el camarero con prisa
en hora punta, el niño que corretea, el cansado que arrastra los pies). Va junto con el
arreglo del patinaje.
**Coste:** bajo. **Prioridad:** media.

## State Machines (máquinas de estados de animación)

**Qué es:** un esquema que dice en qué animación está el personaje y a cuál puede pasar
(de pie → andar → sentarse…).
**Veredicto:** ✅ *Sí* (ya está hecho).
**En Gastrópolis:** `Bot.Pose` más `activity` ya es una máquina de estados sencilla; la decide
la simulación (`restaurant_world.gd`, `_sync_customer` y `_sync_staff`). No hace falta
`AnimationTree`. Solo faltaría el fundido al cambiar de estado (ver *Animation Blending*).
**Coste:** —. **Prioridad:** —.

## Root Motion

**Qué es:** la propia animación decide cuánto avanza el personaje (los pasos mueven el cuerpo).
**Veredicto:** ❌ *No*.
**En Gastrópolis:** quien mueve a la gente es la simulación (`Mover`, casilla a casilla) y
debe seguir así (la simulación no conoce lo visual). La animación se adapta al movimiento, no
al revés.
**Coste:** —.

## Motion Warping

**Qué es:** estirar o encoger un poco una animación para que acabe justo donde toca (sentarse
en la silla exacta, coger el pomo de la puerta).
**Veredicto:** 🔧 *Adaptado*.
**En Gastrópolis:** al sentarse el cliente salta al centro de la silla (se le quita el
`jitter` de golpe) y sube `SEAT_HEIGHT` en un fotograma. Un pequeño desplazamiento suave de
0,2–0,3 s hacia el asiento, con un ligero agachado, haría que «se siente» de verdad. Lo mismo
al dejar el plato en la mesa o recoger en el pase.
**Coste:** bajo. **Prioridad:** media.

## Procedural Animation (animación por código)

**Qué es:** animar con fórmulas en vez de con animaciones grabadas.
**Veredicto:** ✅ *Sí* (es la base de todo).
**En Gastrópolis:** todos los movimientos de `bot.gd` son procedurales, y encaja con el
estilo, con el tamaño del proyecto y con el móvil. Conviene seguir así y ampliar el
repertorio (ver la propuesta). Una mejora barata: sacar las amplitudes y ritmos de cada gesto
a un JSON, como pide la regla 2 del proyecto, para ajustarlos sin tocar código.
**Coste:** —. **Prioridad:** —.

## Additive Animation (animación aditiva)

**Qué es:** sumar un movimiento encima de otro (respirar mientras se anda, saludar sentado).
**Veredicto:** ✅ *Sí* (ya está hecho).
**En Gastrópolis:** los gestos se pintan **encima** de la pose: un cliente puede beber
sentado o de pie, y la respiración va siempre debajo. Se puede llevar más lejos: el
cansancio del personal como capa que baja un poco los hombros y frena el paso.
**Coste:** bajo. **Prioridad:** baja.

## Ragdoll

**Qué es:** cuando un personaje cae, el motor lo convierte en un muñeco de trapo que se
desploma con física.
**Veredicto:** ❌ *No*.
**En Gastrópolis:** no encaja con el tono cuqui ni con lo que pasa en un restaurante, y la
física de varios cuerpos encadenados es cara en el navegador. Para un tropiezo cómico (el
camarero al que se le cae el plato) basta un «trompicón» animado por código.
**Coste:** —.

## Physical Animation (animación física)

**Qué es:** mezclar animación y física para que el cuerpo reaccione a golpes o empujones.
**Veredicto:** ❌ *No*.
**En Gastrópolis:** nadie se empuja ni recibe golpes. La sensación de «peso» se consigue
mejor con muelles sencillos (ver *Secondary Motion*).
**Coste:** —.

## Cloth Simulation (simulación de tela)

**Qué es:** la ropa, manteles o cortinas se mueven como tela de verdad.
**Veredicto:** 🔧 *Adaptado* (ya hay una versión barata).
**En Gastrópolis:** los delantales y tabardos ya cuelgan de un pivote y se balancean al andar.
Se puede aplicar lo mismo a manteles largos, cortinas de la puerta o toldos de la fachada que
se mueven con la brisa (un giro con seno). `SoftBody3D` sería tela de verdad, pero es caro y
no tiene sentido en piezas tan pequeñas.
**Coste:** bajo. **Prioridad:** baja.

## Hair / Groom y Strand Hair (pelo)

**Qué es:** pelo hecho con tarjetas de textura (*groom*) o con miles de hebras sueltas
(*strand hair*), con su física.
**Veredicto:** ❌ *No*.
**En Gastrópolis:** los muñecos no tienen pelo; el GDD apunta «peinados» como pendiente, y si
llegan serán piezas rígidas (un moño, una coleta) con, como mucho, un pequeño balanceo como
el de los delantales. Las hebras son imposibles en un navegador móvil.
**Coste:** —.

## Facial Animation (animación de la cara)

**Qué es:** expresiones y movimientos de la cara: hablar, sonreír, sorprenderse.
**Veredicto:** 🔧 *Adaptado*.
**En Gastrópolis:** la cara son solo los ojos del visor (texturas dibujadas por código) y es
lo que más se lee de lejos. Merece la pena añadir expresiones: sorpresa (al ver la tarta o al
romperse un plato), ojos de corazón (plato buenísimo, momento muy bueno), lágrimas (el niño
que llora), espirales o «x» (agotado), mirada de reojo hacia quien habla. Son texturas nuevas
en `_eye_texture` y casos en `_sync_customer`/`_sync_staff`.
**Coste:** bajo. **Prioridad:** alta.

## Blend Shapes / Morph Targets (formas de mezcla)

**Qué es:** versiones deformadas de una misma malla (boca abierta, mejillas hinchadas) que se
mezclan para animar caras o cuerpos.
**Veredicto:** ❌ *No*.
**En Gastrópolis:** las mallas son primitivas de Godot sin formas alternativas. El efecto de
«aplastar y estirar» (al sentarse, al saltar de alegría) se consigue cambiando la escala del
torso, como ya hace la respiración.
**Coste:** —.

## Eye Shading (sombreado de ojos)

**Qué es:** materiales especiales para que los ojos tengan brillo, profundidad y reflejos.
**Veredicto:** 🔧 *Adaptado*.
**En Gastrópolis:** los ojos ya son luz sobre un visor oscuro y algo metálico. Un brillo
blanco pequeño fijo en el visor (una esfera o un punto en la textura) y que los ojos se
enciendan un poco más de noche (el glow del `Environment` ya existe) los haría más vivos.
**Coste:** bajo. **Prioridad:** baja.

## Skin Shading (sombreado de piel)

**Qué es:** materiales que imitan cómo la luz atraviesa la piel (dispersión subsuperficial).
**Veredicto:** ❌ *No*.
**En Gastrópolis:** los muñecos son de «vinilo mate», no de piel, y la dispersión
subsuperficial no está en Compatibility. El material actual ya usa borde iluminado (`rim`),
que es el truco barato adecuado.
**Coste:** —.

## Secondary Motion (movimiento secundario)

**Qué es:** las partes que siguen al cuerpo con retraso: un gorro que bota, una coleta, la
bandeja que se balancea.
**Veredicto:** ✅ *Sí* (ya hay algo; ampliar).
**En Gastrópolis:** ya se balancean los delantales y flota el bocadillo. Faltan: el gorro de
cocinero que se inclina al girar y bota al andar, el lazo y la bufanda de los clientes, el
plato en la mano del camarero que se inclina un poco al frenar y un pequeño rebote al
sentarse. Se hace con un muelle sencillo (posición que persigue a la del cuerpo con retraso)
en `bot.gd`.
**Coste:** bajo. **Prioridad:** media.

## Retargeting (reaprovechar animaciones)

**Qué es:** usar la animación hecha para un personaje en otro con otras proporciones.
**Veredicto:** ❌ *No* (no hace falta).
**En Gastrópolis:** como todo es código sobre la misma estructura de nodos, cualquier gesto
ya vale para todos los roles y tamaños (niños, gestor, personal más grande). Es justo la
ventaja del sistema actual.
**Coste:** —.

---

# Efectos y física

## Particle Systems (sistemas de partículas)

**Qué es:** muchos puntitos o dibujos pequeños que nacen, se mueven y desaparecen: humo,
chispas, confeti, burbujas.
**Veredicto:** 🔧 *Adaptado* (con `CPUParticles3D`, pocos y pequeños).
**En Gastrópolis:** hoy no hay ninguno y es lo que más vida daría a la cocina y la sala:
vapor de los platos, humo de las ollas, chispas al flambear, confeti, migas de un plato roto,
burbujas en la barra. Se haría en una carpeta nueva `scenes/fx/` con un efecto por archivo,
siempre `CPUParticles3D`, con 4–20 partículas, materiales compartidos y apagados cuando no
se ven. Deben usar el tiempo real, no el del juego, para que a ×16 no sea una nube.
**Coste:** medio (bajo por efecto). **Prioridad:** alta.

## GPU Particles (partículas en la tarjeta gráfica)

**Qué es:** partículas que calcula la tarjeta gráfica, para tener miles a la vez.
**Veredicto:** ❌ *No*.
**En Gastrópolis:** `GPUParticles3D` funciona en Compatibility con limitaciones y su
comportamiento en navegadores móviles es menos fiable. No necesitamos miles de partículas:
`CPUParticles3D` con pocas es más seguro y suficiente.
**Coste:** —.

## Niagara-style VFX (efectos modulares tipo Niagara)

**Qué es:** el editor de efectos de Unreal: cada efecto se monta con piezas reutilizables
(emisor, fuerzas, color a lo largo de la vida…).
**Veredicto:** 🔧 *Adaptado* (solo la idea de piezas y datos).
**En Gastrópolis:** no existe en Godot, pero sí se puede aplicar el principio: una pequeña
biblioteca (`scenes/fx/fx_library.gd`) que crea los efectos a partir de recetas en
`data/efectos.json` (color, cantidad, duración, tamaño, textura), para que «vapor»,
«humo negro» o «confeti» se ajusten sin tocar código y se reutilicen.
**Coste:** bajo. **Prioridad:** media.

## Flipbook Textures (texturas de animación por fotogramas)

**Qué es:** una imagen con varios dibujos en fila que se pasan rápido, como un folioscopio,
para animar una llama o una voluta de humo en un cuadrado plano.
**Veredicto:** 🔧 *Adaptado*.
**En Gastrópolis:** ideal para el estilo: 4–6 fotogramas de voluta, llamita o «puf» dibujados
por código como ya se hacen los iconos de los bocadillos (`_icon_texture`) o pintados a mano
en `docs/arte`, y usados en las partículas (el material de partículas de Godot admite hojas
de fotogramas). Muy barato y muy legible.
**Coste:** bajo. **Prioridad:** alta.

## Soft Particles (partículas suaves)

**Qué es:** las partículas se desvanecen al tocar una superficie para que no se vea el corte
recto del cuadrado contra la mesa o la pared.
**Veredicto:** ❌ *No*.
**En Gastrópolis:** necesita leer la profundidad de la escena (`proximity_fade`), y no está
claro que funcione bien en Compatibility en el navegador. Se evita el problema haciendo nacer
el vapor y el humo un poco por encima del plato o de la olla y con bordes difuminados en la
textura.
**Coste:** —.

## Fluid Simulation (simulación de líquidos)

**Qué es:** agua, sopa o cerveza que se mueven como líquido real.
**Veredicto:** ❌ *No* (con un truco barato para la barra).
**En Gastrópolis:** carísimo y no se apreciaría a ese tamaño. Lo que sí se puede imitar: una
caña que se llena (un cilindro ámbar que crece y una «tapa» de espuma) cuando el de barra
sirve, y burbujas de 3–4 puntitos que suben en la cerveza (partículas). A la distancia de la
cámara solo se verán al acercar el zoom, así que la prioridad es baja.
**Coste:** bajo.

## Smoke / Fire Simulation (simulación de humo y fuego)

**Qué es:** humo y fuego calculados como un gas que se mueve y se mezcla.
**Veredicto:** 🔧 *Adaptado* (con partículas y luces, sin simulación).
**En Gastrópolis:** la cocina hoy está quieta: placas rojas con brillo fijo. Se puede hacer
que «funcione»: llamita azul-naranja y brillo que parpadea en el fogón que está cocinando
(paso «fuego» de `kitchen.gd`), volutas de vapor blanco en las ollas, alguna llamarada al
saltear, y **humo negro** cuando un plato se quema (`burn_dish`). Cuantos más fuegos
encendidos, más se nota que la cocina va a tope. Sin luces nuevas: brillo del material
(emisión), para no pasarse del límite de luces por objeto.
**Coste:** medio. **Prioridad:** alta.

## Destruction y Fracture (destrucción y fractura)

**Qué es:** objetos que se rompen en trozos, calculados al momento o preparados de antemano.
**Veredicto:** 🔧 *Adaptado* (trozos preparados, sin física).
**En Gastrópolis:** el plato que se le cae al camarero ya existe en la simulación, pero solo
aparece un aviso y una mancha. Un plato que cae, rebota y se parte en 3–4 trozos (cuñas de
cilindro hechas de antemano) que salen despedidos con una trayectoria sencilla y se quedan en
el suelo junto a la mancha hasta que se limpia, contaría la historia sin texto. Nada más se
rompe en el juego, así que no hace falta un sistema general.
**Coste:** bajo-medio. **Prioridad:** alta.

## Rigid Body Physics (física de sólidos)

**Qué es:** objetos que caen, chocan y ruedan según la física (`RigidBody3D`).
**Veredicto:** ❌ *No*.
**En Gastrópolis:** el motor de física funciona en el navegador, pero para unos trozos de
plato o unas migas basta una parábola calculada a mano (posición = velocidad × tiempo +
gravedad) y un rebote. Sin colisiones que mantener ni cuerpos que dormir; además, la
simulación no debe depender de la física visual.
**Coste:** —.

## Vehicle Physics (física de vehículos)

**Qué es:** coches con ruedas, suspensión y derrapes.
**Veredicto:** ❌ *No*.
**En Gastrópolis:** no hay vehículos. Si algún día pasan coches por la calle o llega la
furgoneta del proveedor o una moto de reparto, irán por un carril fijo con un leve balanceo,
como la gente de `street_life.gd`.
**Coste:** —.

## Soft Body (cuerpos blandos)

**Qué es:** objetos que se deforman y tiemblan, como gelatina o un cojín.
**Veredicto:** ❌ *No*.
**En Gastrópolis:** `SoftBody3D` es caro y no aporta. Si se quisiera un guiño (el flan que
tiembla al dejarlo en la mesa, el cojín que se hunde al sentarse), se haría cambiando la
escala unas décimas de segundo, igual que el «pop» del bocadillo.
**Coste:** —.

## Debris (restos)

**Qué es:** trocitos que quedan tras un golpe o una rotura: astillas, migas, polvo.
**Veredicto:** 🔧 *Adaptado* (junto con la fractura).
**En Gastrópolis:** los trozos del plato roto y algunas migas se quedan en el suelo hasta que
el de limpieza pasa por esa mancha (la simulación ya guarda las manchas en `sim.stains`); el
confeti del cumpleaños se queda alrededor de la mesa hasta que se recoge. Así el jugador ve de
un vistazo qué hay que limpiar. Pocas mallas, compartidas.
**Coste:** bajo. **Prioridad:** media.

## Impact Effects (efectos de impacto)

**Qué es:** el «¡pum!» visual de un golpe: destello, nubecilla, estrellitas, temblor.
**Veredicto:** 🔧 *Adaptado*.
**En Gastrópolis:** un «puf» de polvo con flipbook y unas estrellitas al caer el plato, un
pequeño destello al chocar las copas en el brindis, chispitas al pagar una cuenta grande. Un
temblor de cámara muy corto solo para lo grave (plato roto, inspección), y desactivable,
porque en el móvil marea.
**Coste:** bajo. **Prioridad:** media.

## Screen-Space Effects (efectos de pantalla completa)

**Qué es:** efectos que se aplican a toda la imagen ya dibujada: oclusión ambiental,
reflejos, desenfoque, viñeta, destellos.
**Veredicto:** 🔧 *Adaptado* (solo los baratos).
**En Gastrópolis:** SSAO, SSR y desenfoques de profundidad no existen en Compatibility. Sí
caben: el glow y el ajuste de color del `Environment` (ya los usa `day_light.gd`), una viñeta
suave por la noche y un destello o borde de color en momentos clave (cumpleaños, quiebra
cerca) con una capa de interfaz (`CanvasLayer`) semitransparente, sin coste de 3D.
**Coste:** bajo. **Prioridad:** baja.

---

# Propuesta para la categoría

Para que la simulación pueda «avisar» a la parte visual sin conocerla (regla 1), la base de
casi todo es **una señal nueva en la simulación**, por ejemplo `visual_event(kind, cell)`,
emitida donde hoy ya se emite el aviso de texto (plato caído, plato quemado, cumpleaños,
cuenta pagada). `restaurant_world.gd` la escucha y lanza el efecto. Orden recomendado:

1. **Cocina viva: fuego, vapor y humo** (coste medio). Llamitas y brillo que parpadea en los
   fogones que están cocinando, vapor en las ollas y humo negro cuando se quema un plato.
   El jugador ve sin abrir ningún panel si la cocina está parada, a tope o con un problema.
   *Menú de pruebas:* usar la situación «hora punta de cena» ya existente y añadir un botón
   «Quemar un plato» para ver el humo.
2. **Vapor de los platos recién hechos** (coste bajo). Los platos humean al salir y en el
   pase, y dejan de humear con el tiempo: hace visible el «plato frío» que ya existe en la
   simulación (más de 10 min en el pase). Es un efecto que además informa.
   *Menú de pruebas:* «Dejar un plato en el pase» y adelantar el tiempo para verlo enfriarse.
3. **Movimientos que no saltan** (coste bajo). Fundido entre posturas, pasos al ritmo de la
   velocidad real (sin patinar), sentarse acercándose a la silla y movimiento secundario (el
   gorro del cocinero que bota, la bandeja que se inclina). Toda la gente parece más viva sin
   añadir nada nuevo. *Menú de pruebas:* nada nuevo; se ve en cualquier partida, mejor a ×1.
4. **Momentos que se ven** (coste bajo-medio). Plato que se rompe en trozos con un «puf» y
   restos en el suelo hasta que se limpian; confeti y aplausos cuando llega la tarta de
   cumpleaños; destello al brindar. Hoy estas cosas pasan y solo se leen en un aviso.
   *Menú de pruebas:* botones «Romper un plato aquí» y «Lanzar confeti», además del
   «cumpleaños» que ya hay.
5. **Más caras** (coste bajo). Ojos de sorpresa, de corazón, con lágrimas y de agotado, para
   que el ánimo de cada uno se entienda de un vistazo en la pantalla pequeña.
   *Menú de pruebas:* un selector «forzar expresión» sobre la persona tocada, o reutilizar
   «Clientes» y «Críticos» para ver caras en situaciones reales.

**Cuidado con el rendimiento:** un ajuste «Efectos: todos / pocos / ninguno» en el menú de
pruebas (y más adelante en opciones) para medir en el móvil cuánto cuesta cada cosa, un
máximo de efectos a la vez en todo el local y siempre `CPUParticles3D` con pocas partículas.
