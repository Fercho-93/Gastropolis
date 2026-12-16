# Iluminación

Análisis de los conceptos de iluminación para Gastrópolis (Godot 4.5, *GL Compatibility*,
navegador del móvil, estilo low-poly pastel con cámara isométrica).

## Lo que ya hay (punto de partida)

- **Ciclo día-noche completo**: `scenes/world3d/light_cycle.gd` (lógica pura, probada) lee las
  claves horarias de `data/iluminacion.json` y las mezcla con una curva suave;
  `scenes/world3d/day_light.gd` las aplica cada vez que cambia la hora: rumbo, altura, color y
  fuerza del **sol** (de noche hace de luna), una **luz de relleno** direccional fría que
  viene siempre del lado contrario, color del fondo («cielo»), color y fuerza de la **luz
  ambiente**, exposición, saturación, contraste y resplandor (*glow*). También pone de noche
  los cristales del local (`room_finishes.gd → set_night`) y las ventanas del barrio
  (`restaurant_world.gd → set_windows_lit`).
- **Lámparas**: cada lámpara se apunta sola al grupo `luz_ambiente` (`OmniLight3D` o
  `SpotLight3D`, con metadatos `base` y `dia`) o al grupo `brillo` (mallas emisivas: bombillas,
  pantallas, neón). Al anochecer se encienden **una a una** según la casilla
  (`LightCycle.switch_at`). Hay luces en lámparas (`furniture_models.gd → _light`), chimenea
  (`decor_models.gd`), fachada (`facade_view.gd`), farolas y una **rejilla de focos de techo
  invisibles**, uno cada 3 casillas (`restaurant_world.gd → _build_ceiling_lights`).
- **Escena** (`scenes/main/main.tscn`): fondo de color plano (sin cielo), luz ambiente de
  color, mapeo de tonos ACES, glow con umbral HDR, MSAA 2x, sombras del sol (mapa de 2048 en
  móvil, filtro suave). Límites: 64 luces dibujables, 12 por objeto. Sombras de contacto
  falsas (manchas bajo cada mueble) y *rim* (brillo de borde) en los muñecos (`bot.gd`).
- **Diseño pendiente** (`docs/MOBILIARIO.md` §4.9 y fase 5): estadística **Luz** por mueble
  que importa de noche en cada mesa, temperatura de color cálida/neutra, y un **presupuesto de
  luces** («por encima de 8 luces encendidas, las de menos peso se hornean»). Todavía **no**
  hay presupuesto ni desvanecimiento por distancia de las luces.

---

## Global Illumination (GI)
**Qué es**: la luz que rebota en paredes, suelo y muebles e ilumina otras cosas, no solo la
que llega directa de la bombilla o del sol.
**Veredicto**: 🔧 Adaptado.
**En Gastrópolis**: no hay GI de verdad en Compatibility. Se imita con lo que ya existe (luz
ambiente teñida por hora + relleno del lado contrario) y con trucos baratos de los conceptos
siguientes (manchas de luz, tinte por habitación). Es el «paraguas» de casi toda la lista.
**Coste**: bajo si se imita. **Prioridad**: media (vía sus trucos concretos).

## Real-time GI
**Qué es**: rebotes de luz calculados en cada fotograma, que reaccionan al mover luces u objetos.
**Veredicto**: ❌ No.
**En Gastrópolis**: SDFGI, VoxelGI y SSIL no existen en Compatibility y serían inasumibles en
un navegador móvil. Lo «dinámico» que necesitamos (la hora y las lámparas) ya lo da
`DayLight` cambiando colores y energías.
**Coste**: alto.

## Baked GI
**Qué es**: calcular los rebotes una sola vez, antes de jugar, y guardarlos.
**Veredicto**: ❌ No.
**En Gastrópolis**: el local lo construye el jugador en tiempo de juego (paredes, habitaciones,
muebles) y la luz cambia con la hora: no hay nada fijo que hornear. Lo único estático (calle,
edificios del fondo) también se genera por código y ocupa poca pantalla.
**Coste**: alto (de trabajo y de memoria).

## Lightmaps
**Qué es**: texturas con la luz ya «pintada» sobre cada superficie (`LightmapGI` en Godot).
**Veredicto**: ❌ No (para el local). 🔧 la idea, sí, como textura pintada a mano.
**En Gastrópolis**: `LightmapGI` existe en Compatibility, pero hornear exige geometría fija
(y, que yo sepa, el horneado se hace en el editor; no estoy seguro de que funcione desde el
renderizador Compatibility en 4.5). Lo aprovechable es la idea: **texturas de degradado
pintadas** (oscurecer rincones y bases de pared), que ya se hace en `room_finishes.gd` y
`finish_textures.gd` con el sombreado de la base de las paredes.
**Coste**: alto con `LightmapGI`; bajo con texturas pintadas (ya hecho).

## Light Probes
**Qué es**: puntos de muestra repartidos por la escena que guardan «cuánta luz y de qué color
hay aquí», para iluminar objetos que se mueven (personajes).
**Veredicto**: 🔧 Adaptado.
**En Gastrópolis**: no hay sondas de luz en Compatibility, pero la idea sirve a lo barato: la
simulación ya va a calcular **Luz por casilla** (MOBILIARIO fase 5). Ese mismo mapa puede
oscurecer o aclarar un poco el color de los muñecos según la casilla que pisan (un
multiplicador en su material), para que un cliente en una mesa sin lámpara se vea en penumbra.
**Coste**: medio. **Prioridad**: baja.

## Irradiance Volumes
**Qué es**: una cuadrícula 3D de sondas de luz (como lo anterior, pero en volumen).
**Veredicto**: ❌ No.
**En Gastrópolis**: igual que *Light Probes*; con una cuadrícula 2D por casilla basta (el
juego es una planta, todo pasa a ras de suelo). Remite al anterior.
**Coste**: alto.

## DDGI (Dynamic Diffuse Global Illumination)
**Qué es**: sondas de luz que se actualizan en tiempo real lanzando rayos.
**Veredicto**: ❌ No.
**En Gastrópolis**: necesita trazado de rayos o cómputo en la GPU; no existe en Compatibility.
**Coste**: alto.

## Radiance Cache
**Qué es**: una memoria de la luz que llega a cada zona, que se reaprovecha entre fotogramas
para no recalcularla.
**Veredicto**: ❌ No.
**En Gastrópolis**: es una pieza interna de sistemas de GI en tiempo real (Lumen, DDGI) que no
tenemos. Nuestro equivalente ya es barato: `DayLight` solo recalcula cuando la hora cambia.
**Coste**: alto.

## Surfel GI
**Qué es**: GI que reparte «pegatinas» de muestra (surfels) sobre las superficies y les
calcula los rebotes.
**Veredicto**: ❌ No.
**En Gastrópolis**: técnica de motores de gama alta con trazado de rayos. Remite a DDGI.
**Coste**: alto.

## Voxel GI (VXGI)
**Qué es**: convertir la escena en cubitos (vóxeles) para calcular rebotes de luz.
**Veredicto**: ❌ No.
**En Gastrópolis**: `VoxelGI` no está en Compatibility y la escena cambia al construir.
**Coste**: alto.

## Screen-Space GI (SSGI)
**Qué es**: rebotes de luz calculados solo con lo que se ve en pantalla.
**Veredicto**: ❌ No.
**En Gastrópolis**: SSIL/SSGI no existen en Compatibility y serían caros en el móvil.
**Coste**: alto.

## Lumen-style Hybrid GI
**Qué es**: la mezcla de técnicas de Unreal (pantalla + campos de distancia + trazado) para
GI dinámico completo.
**Veredicto**: ❌ No.
**En Gastrópolis**: pensado para consolas y PC potentes. Fuera de alcance.
**Coste**: alto.

## Multi-Bounce Indirect Light
**Qué es**: que la luz rebote varias veces (pared → suelo → techo), no una sola.
**Veredicto**: 🔧 Adaptado.
**En Gastrópolis**: el efecto que se nota es que un local con paredes y suelo claros parece
más luminoso. Se imita subiendo un poco la luz ambiente **dentro** del local según lo claros
que sean el suelo y la pared elegidos (`suelos.json`/`paredes.json` ya tienen color). De noche
haría que un local de cal y madera clara «abra» más que uno de piedra oscura.
**Coste**: bajo-medio. **Prioridad**: baja.

## Color Bleeding
**Qué es**: el color de una superficie «mancha» lo que tiene cerca (una alfombra roja tiñe de
rojizo la pata de la silla).
**Veredicto**: 🔧 Adaptado.
**En Gastrópolis**: se puede imitar tiñendo las **sombras de contacto** (las manchas bajo los
muebles, `furniture_models.gd → _contact_shadow`) y el sombreado de la base de las paredes
con el color del suelo de esa habitación, en lugar de gris neutro. Detalle sutil, muy barato.
**Coste**: bajo. **Prioridad**: baja.

## Sky Light
**Qué es**: la luz que llega del cielo entero (azulada desde arriba), además de la del sol.
**Veredicto**: ✅ Sí (ya hecho, en versión simple).
**En Gastrópolis**: es la **luz ambiente** de `main.tscn`, cuyo color y fuerza cambian por
hora (`ambiente_color`, `ambiente_energia` en `iluminacion.json`). Mejora posible: que la luz
ambiente sea distinta arriba y abajo (cielo azulado por encima, suelo cálido por debajo), ver
*Spherical Harmonics*.
**Coste**: bajo. **Prioridad**: baja (ya cumple).

## Skylight Occlusion
**Qué es**: que la luz del cielo no entre igual en sitios tapados (bajo una mesa, en un rincón).
**Veredicto**: 🔧 Adaptado (en parte ya hecho).
**En Gastrópolis**: no hay SSAO en Compatibility. Ya se imita con las **sombras de contacto**
bajo cada mueble y el oscurecido de la base de las paredes. Falta lo mismo en los
**rincones** (esquinas entre dos paredes) y bajo la barra: otra textura de degradado.
**Coste**: bajo. **Prioridad**: media.

## Bent Normals
**Qué es**: normales «dobladas» hacia la dirección por donde de verdad llega la luz, para que
los huecos se iluminen mejor.
**Veredicto**: ❌ No.
**En Gastrópolis**: es un refinamiento de texturas detalladas; nuestros modelos son lisos y
low-poly, sin mapas de normales. No se notaría.
**Coste**: medio.

## Spherical Harmonics (SH) Lighting
**Qué es**: una forma matemática compacta de guardar «de qué color llega la luz desde cada
dirección» (por ejemplo, azul arriba y cálida abajo).
**Veredicto**: 🔧 Adaptado.
**En Gastrópolis**: sin SH de verdad, se consigue lo mismo con una luz **hemisférica**: en
vez de un único color ambiente, mezclar un color de cielo (arriba) y uno de suelo (abajo)
según hacia dónde mira cada cara. Se haría con un cielo sencillo como fuente de luz ambiente
(ver *IBL*) o, más barato y seguro, con la luz de relleno ya existente más una segunda luz
direccional muy suave desde abajo sin sombras. Daría más volumen a los muñecos.
**Coste**: bajo. **Prioridad**: baja.

## Image-Based Lighting (IBL)
**Qué es**: iluminar la escena con una imagen del entorno (un panorama) en vez de con luces.
**Veredicto**: 🔧 Adaptado.
**En Gastrópolis**: ahora el fondo es un color plano (`background_mode = 1`) y la luz ambiente
un color. Se podría usar un `ProceduralSkyMaterial` (colores de cielo, horizonte y suelo) como
fuente de luz ambiente y de reflejos suaves en el latón, el acero de la cocina y los cristales.
Ojo: si sus colores cambian cada minuto de juego, Godot recalcula la iluminación del cielo,
lo que en el móvil puede costar; habría que actualizarlo solo cada cierto tiempo o en baja
calidad. A probar antes de decidir.
**Coste**: medio. **Prioridad**: baja.

## HDRI Environment Lighting
**Qué es**: IBL con una foto real de 360° de alto rango (un HDRI).
**Veredicto**: ❌ No.
**En Gastrópolis**: una foto realista choca con el estilo pastel, pesa varios MB en la web y
no cambia con la hora. Mejor el cielo procedural de *IBL* o seguir con colores del JSON.
**Coste**: medio.

## Physical Sun & Sky
**Qué es**: un sol y un cielo calculados con física de la atmósfera (el cielo se pone naranja
solo al bajar el sol).
**Veredicto**: ❌ No (en su forma física). Ya está resuelto «a mano».
**En Gastrópolis**: existe `PhysicalSkyMaterial`, pero el ciclo ya se controla con colores
elegidos por diseño en `iluminacion.json`, que dan el tono pastel deseado y se ajustan sin
programar. Un cielo físico daría colores realistas menos «cuquis» y cuesta más.
**Coste**: medio.

## Directional Light
**Qué es**: luz que llega en rayos paralelos desde muy lejos, como el sol.
**Veredicto**: ✅ Sí (ya hecho).
**En Gastrópolis**: `Sun` (con sombras) y `Fill` (relleno sin sombras ni brillo especular) en
`main.tscn`, movidas por `DayLight.apply`. Lo único a vigilar: solo el sol debe proyectar
sombras (ya es así).
**Coste**: bajo.

## Point / Spot / Rect / Area Lights
**Qué es**: bombillas que alumbran en todas direcciones (*point*/omni), focos con cono
(*spot*) y luces con forma de rectángulo o superficie (*rect/area*, como una ventana o un
panel).
**Veredicto**: ✅ Sí (omni y spot, ya hechos). ❌ las de área.
**En Gastrópolis**: omni en lámparas, chimenea, fachada y farolas; spot en los focos de techo.
Godot no tiene luces de área: una ventana luminosa o una caja de luz se imita con una malla
emisiva (ya se hace) más, si hace falta, una omni o spot suave detrás. Pendiente importante:
**presupuesto de luces** (ver *Many-Light Sampling*).
**Coste**: bajo-medio por luz en el móvil. **Prioridad**: alta (el presupuesto).

## LTC Area Lights
**Qué es**: una técnica matemática (*Linearly Transformed Cosines*) para dibujar luces de
área con buen aspecto en tiempo real.
**Veredicto**: ❌ No.
**En Gastrópolis**: Godot no la trae y habría que reescribir el sombreado de todos los
materiales. Las mallas emisivas bastan para este estilo.
**Coste**: alto.

## IES Light Profiles
**Qué es**: archivos de fabricantes que describen la forma exacta del haz de una lámpara real.
**Veredicto**: ❌ No.
**En Gastrópolis**: Godot no los admite directamente y, a vista isométrica y en una pantalla
pequeña, nadie distinguiría el perfil de un foco. La forma del haz se controla bien con el
ángulo y la atenuación del `SpotLight3D`.
**Coste**: medio.

## Light Functions / Gobos / Cookies
**Qué es**: una plantilla delante de la luz que la recorta con un dibujo (la sombra de una
persiana, hojas, una celosía).
**Veredicto**: 🔧 Adaptado.
**En Gastrópolis**: Godot tiene `light_projector` (textura proyectada) en omni y spot, pero
en Compatibility no estoy seguro de que funcione. La alternativa segura y más barata es un
**plano transparente pintado** sobre el suelo: franjas de sol de las cristaleras por la
tarde, dibujo de una lámpara de mimbre o de una araña en el suelo, manchas de las hojas de
la terraza. Se encienden y apagan con el grupo `brillo` de `DayLight`.
**Coste**: bajo. **Prioridad**: media.

## Emissive Lighting
**Qué es**: superficies que brillan por sí mismas (bombillas, neón, pantallas).
**Veredicto**: ✅ Sí (ya hecho).
**En Gastrópolis**: grupo `brillo` (`FurnitureModels._glow`, neón y brasas en
`decor_models.gd`, letreros de la fachada), con el *glow* del `Environment` para el halo. Su
brillo sube de noche. Ojo: en Godot la emisión **no ilumina** lo de alrededor; por eso las
lámparas llevan además una luz real o, mejor en el móvil, una mancha de luz falsa (ver
propuesta).
**Coste**: bajo.

## Practical Lights
**Qué es**: (término de cine) luces que se ven dentro de la escena y que «justifican» la
iluminación: la lámpara de la mesa, la farola, el letrero.
**Veredicto**: ✅ Sí (ya hecho en gran parte).
**En Gastrópolis**: las lámparas, apliques, neón, chimenea, farolas y fachada son luces
prácticas reales. Son además **muebles con efecto en el juego** (Luz y Ambiente en
MOBILIARIO), así que lo que se ve y lo que se simula coinciden. Falta el catálogo pendiente
(velas, guirnalda, globo, Edison, araña).
**Coste**: bajo-medio por mueble. **Prioridad**: media.

## Motivated Lighting
**Qué es**: que toda luz de la escena tenga una fuente creíble (si hay luz, se ve de dónde viene).
**Veredicto**: 🔧 Adaptado.
**En Gastrópolis**: lo que hoy **no** está motivado es la rejilla de **focos de techo
invisibles** (`_build_ceiling_lights`): iluminan la sala de noche aunque el jugador no haya
puesto ninguna lámpara. Encaja con el diseño de la fase 5 bajar esos focos a una luz de
«servicio» tenue y que la luz bonita de las mesas venga de las lámparas compradas; así el
jugador **ve** que una mesa sin lámpara queda apagada, y el efecto de juego (Luz < 30 resta
ánimo) se entiende a simple vista. Decisión de diseño para el dueño.
**Coste**: bajo (de código), medio (de equilibrio). **Prioridad**: alta (con la fase 5).

## Three-Point Lighting
**Qué es**: el esquema clásico de foto y cine: luz principal, luz de relleno que suaviza
sombras y luz trasera que recorta la silueta.
**Veredicto**: ✅ Sí (ya hecho a escala de escena).
**En Gastrópolis**: sol = principal, `Fill` desde el lado opuesto = relleno, y el *rim* de
los materiales de los muñecos = contraluz. No hace falta más luces.
**Coste**: bajo.

## Rim Light
**Qué es**: un filo de luz en el borde de los objetos que los separa del fondo.
**Veredicto**: ✅ Sí (ya hecho) con mejora 🔧.
**En Gastrópolis**: `bot.gd → material()` activa `rim_enabled` (0,25) en los muñecos. En
Godot el *rim* depende de las luces que les llegan, así que **de noche casi desaparece** y
los clientes se confunden con el suelo oscuro. Mejora barata: subir un poco el *rim* o la
emisión mínima de los muñecos de noche (con el valor `noche` del ciclo), para que la gente
siempre **se lea**.
**Coste**: bajo. **Prioridad**: media.

## Bounce Card / Fill Light
**Qué es**: un panel o luz suave que «rellena» las sombras para que no queden negras.
**Veredicto**: ✅ Sí (ya hecho).
**En Gastrópolis**: la luz `Fill` siempre del lado contrario al sol (`relleno_color`,
`relleno_energia`), sin brillo especular. Bien resuelto y ajustable desde el JSON.
**Coste**: bajo.

## Light Portals
**Qué es**: marcar las ventanas para que el motor sepa por dónde entra la luz del cielo a un
interior y la calcule mejor.
**Veredicto**: ❌ No.
**En Gastrópolis**: solo sirve en trazado de rayos. Además el local se ve **sin techo**, así
que el sol entra desde arriba igualmente. Lo que sí luce son las franjas de luz de las
cristaleras (ya salen por las sombras del sol) y los *gobos* pintados de arriba.
**Coste**: —

## Clustered Forward / Deferred Lighting
**Qué es**: formas de organizar el dibujado para poder tener muchas luces sin que el coste
se dispare.
**Veredicto**: ❌ No (no se elige: lo decide el renderizador).
**En Gastrópolis**: Compatibility dibuja en *forward* sencillo, con un número máximo de luces
por objeto (aquí 12, `project.godot`). No se puede cambiar; lo que toca es **gastar pocas
luces** (ver *Many-Light Sampling*).
**Coste**: —

## Tiled Lighting
**Qué es**: dividir la pantalla en baldosas y calcular solo las luces que afectan a cada una.
**Veredicto**: ❌ No.
**En Gastrópolis**: igual que el anterior: interno del motor, no existe en Compatibility.
**Coste**: —

## Many-Light Sampling
**Qué es**: técnicas para escoger, entre muchas luces, cuáles calcular en cada momento.
**Veredicto**: 🔧 Adaptado (es la mejora más necesaria de la lista).
**En Gastrópolis**: un local grande lleva focos de techo cada 3 casillas, más lámparas,
chimenea, fachada y farolas; con 64 luces como máximo y 12 por objeto, en el móvil puede ir
lento o **dejar luces sin pintar** al azar. La versión barata es un **presupuesto de luces**
(ya previsto en MOBILIARIO §4.9): un script que cada poco elige las N luces más importantes
(cerca del centro de la cámara, más energía, encendidas) y apaga el resto dejando su brillo
emisivo, más `distance_fade_enabled` en las luces para que las lejanas se desvanezcan solas.
N y los pesos, en un JSON.
**Coste**: medio de trabajo, ahorra mucho en el móvil. **Prioridad**: alta.

## ReSTIR
**Qué es**: un algoritmo avanzado de muestreo aleatorio para iluminar con miles de luces y
trazado de rayos.
**Veredicto**: ❌ No.
**En Gastrópolis**: requiere trazado de rayos. Su idea útil ya está en el presupuesto de luces
de arriba.
**Coste**: alto.

## MegaLights-style Stochastic Lighting
**Qué es**: el sistema de Unreal 5 para miles de luces con sombras, eligiendo al azar unas
pocas por píxel y limpiando el ruido.
**Veredicto**: ❌ No.
**En Gastrópolis**: igual que ReSTIR; remite a *Many-Light Sampling*.
**Coste**: alto.

## Light Leaking Prevention
**Qué es**: evitar que la luz o la sombra «se cuele» a través de paredes donde no debería.
**Veredicto**: 🔧 Adaptado.
**En Gastrópolis**: las omni/spot de las lámparas **no tienen sombras** (bien, por coste), así
que una lámpara junto a un tabique ilumina también la habitación de al lado (comedor ↔
cocina, baño). Arreglos baratos: radios de luz cortos (ya son de 3-5 m) y que la luz de una
lámpara solo afecte a su habitación con **capas de luz** (`light_cull_mask` / `layers`: los
muebles de cada habitación en una capa). El cálculo de Luz de la simulación ya trata la
jardinera como pared (MOBILIARIO); lo visual debería coincidir. Ajustar también
`shadow_bias`/`normal_bias` del sol si aparecen rayas de luz bajo las paredes.
**Coste**: medio. **Prioridad**: baja.

## Physically Based Light Units (Lux, Lumens, Candela)
**Qué es**: medir las luces en unidades reales (lux para el sol, lúmenes para una bombilla).
**Veredicto**: ❌ No.
**En Gastrópolis**: Godot puede usarlas (ajuste del proyecto de unidades físicas), pero
obligaría a recalibrar todo el ciclo y la exposición, y no aporta nada a un estilo pastel
ajustado a ojo. Las energías relativas del JSON son más fáciles de equilibrar.
**Coste**: medio.

## Kelvin Color Temperature
**Qué es**: describir el color de una luz por su temperatura (2.700 K cálida, 4.000 K neutra,
6.500 K fría de día).
**Veredicto**: 🔧 Adaptado.
**En Gastrópolis**: ya se usan colores cálidos y fríos elegidos a mano. MOBILIARIO quiere que
la **temperatura de las lámparas** (cálida/neutra) cambie el aire del local. Propuesta: en
`muebles.json`, un campo `kelvin` por lámpara (o variante de bombilla) que se convierte a
color con una función pequeña; así «bombilla cálida/neutra/fría» es un dato y no un color
suelto en el código. Sin activar las unidades físicas de Godot.
**Coste**: bajo. **Prioridad**: media (cuando llegue la fase de luz).

## Time-of-Day Lighting
**Qué es**: que la luz cambie con la hora del día.
**Veredicto**: ✅ Sí (ya hecho, y bien).
**En Gastrópolis**: `light_cycle.gd` + `day_light.gd` + `iluminacion.json`, con validación
de datos, encendido escalonado de lámparas y atajos en el menú de pruebas (**Hora dorada**,
**Anochecer**, **Noche**). Ampliaciones posibles, todas en el JSON: claves distintas por
**estación** o por **tiempo** (día nublado: sol más débil y ambiente gris) y por **barrio**.
**Coste**: bajo. **Prioridad**: baja.

---

## Propuesta para la categoría

1. **Presupuesto de luces** (*Many-Light Sampling*, ya previsto en MOBILIARIO §4.9).
   *Qué gana el jugador*: el juego va fluido de noche en un local grande y no se «apagan»
   luces al azar por pasarse del límite del motor. Un script en `scenes/world3d/` que
   mantenga encendidas solo las N luces reales más importantes (cerca de la cámara, más
   fuertes) y deje a las demás con su brillo; desvanecimiento por distancia; N en un JSON.
   *Coste*: medio. *Menú de pruebas*: situación «Noche en local lleno de lámparas» y un
   contador de luces reales activas / FPS.
2. **Manchas de luz falsas bajo las lámparas** (*Emissive* + *Gobos* + GI imitada).
   *Qué gana*: cada lámpara deja en el suelo o la mesa un círculo cálido suave (con dibujo en
   las de mimbre o araña), así de noche se ve **qué mesas están bien iluminadas**, con un
   coste casi nulo (un plano transparente, sin luz real). Combina con el punto 1: la lámpara
   que pierde su luz real conserva la mancha y apenas se nota. *Coste*: bajo. *Menú*: botón
   **Noche** (ya existe).
3. **Luz motivada en la sala** (*Motivated / Practical Lights*, fase 5 de MOBILIARIO).
   *Qué gana*: la iluminación tiene sentido de juego: los focos de techo invisibles pasan a
   luz de servicio tenue y la luz cálida de las mesas la pone el jugador con lámparas, de
   modo que se **ve** el efecto «mesa oscura = clientes menos contentos». Es una decisión de
   diseño: la propongo, decide el dueño. *Coste*: bajo de código, medio de equilibrio.
   *Menú*: situación «Restaurante montado» a las 22:00, con y sin lámparas.
4. **Gente legible de noche** (*Rim Light*). *Qué gana*: clientes y personal siempre se
   distinguen del suelo oscuro. Subir el borde luminoso o una emisión mínima de los muñecos
   según el valor `noche` del ciclo (número en `iluminacion.json`). *Coste*: bajo. *Menú*:
   **Noche** + **Hora punta de cena**.
5. **Rincones y tinte de suelo** (*Skylight Occlusion* + *Color Bleeding*). *Qué gana*: el
   local parece más «acabado» y con volumen: esquinas y bajo la barra un poco más oscuros, y
   sombras de contacto teñidas del color del suelo. Texturas de degradado como las que ya
   existen. *Coste*: bajo. *Menú*: «Restaurante montado» (no necesita nada nuevo).
6. **Temperatura de color de las bombillas** (*Kelvin*). *Qué gana*: elegir bombilla cálida o
   neutra cambia el aire del local, como dice MOBILIARIO. Un campo `kelvin` en `muebles.json`
   convertido a color. *Coste*: bajo. *Menú*: **Noche** con dos lámparas de distinta
   temperatura en «Restaurante montado».
