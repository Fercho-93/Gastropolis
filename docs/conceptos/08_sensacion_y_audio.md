# Sensación de juego («game feel») y audio

Gastrópolis es un juego de gestión táctil, no de acción: no hay golpes, saltos ni enemigos.
Aquí la «sensación de juego» es **que cada toque tenga respuesta clara y agradable** (comprar,
colocar un mueble, cobrar, subir de reputación) sin estorbar la lectura del local en una
pantalla pequeña.

**Qué hay ya (revisado en el código):**

- **Cámara** (`scenes/world3d/iso_camera.gd`): el suelo se queda pegado al dedo, deslizamiento
  con inercia al soltar (`GLIDE_FRICTION`), giro con inercia que se asienta en múltiplos de 45°
  (`_settle`, `SETTLE_SPEED`), margen de toque (`TAP_SLOP`) para no mover la cámara con el
  temblor del dedo, umbrales para que un pellizco no gire sin querer (`ROTATE_UNLOCK`,
  `CATCH_UP`). Es la parte más trabajada en sensación.
- **Listas** (`ui/swipe_scroll.gd`): arrastre con inercia y «si has arrastrado, no pulsas».
- **Botones**: rebote con `TRANS_BACK` en el dock del HUD (`hud.gd`, `_bounce`) y en el menú
  principal (`main_menu.gd`); logo con entrada elástica y «respiración» (`game_logo.gd`);
  bocadillos de los personajes con un «pop» (`characters/bot.gd`); avisos que se desvanecen
  (`toasts.gd`); texto que se escribe letra a letra (`dialogue_box.gd`).
- **Personajes** (`bot.gd`): andar con balanceo, delantales que se mecen, respiración en
  reposo, giro suave hacia donde van (`lerp_angle`).
- **Modo construir** (`scenes/build/build_mode.gd`): fantasma del mueble y casillas en verde o
  rojo con el motivo. Pero el fantasma **salta de casilla en casilla** y se **vuelve a crear
  entero** en cada cambio (`_refresh`), y al aceptar el mueble aparece sin más.
- **Dinero y reputación** (`hud.gd`): el número cambia de golpe; no hay «+12 €» flotante, ni
  partículas, ni celebración al subir de estrellas.
- **Audio: no hay nada.** Ni un `AudioStreamPlayer`, ni un `.ogg`/`.wav`/`.mp3` en el
  repositorio. El GDD (apartado 6) pide «música ambiente distinta para planificación y servicio;
  efectos de cocina y sala», y el hito 2 «sonido básico». Tampoco hay vibración.

**Límites del móvil y del navegador que condicionan todo el audio:**

- **Hace falta un toque para que suene.** Los navegadores no dejan sonar nada hasta que el
  jugador toca la pantalla. Godot reanuda el audio solo con el primer toque; como el juego
  empieza en el menú y se toca para entrar, en la práctica no molesta, pero no puede sonar
  nada en la pantalla de carga.
- **Modo silencio del iPhone.** En Safari, con el interruptor de silencio puesto, el audio web
  normalmente **no suena** (se trata como sonido de «timbre»). Hay trucos (la API
  `navigator.audioSession` de Safari reciente, o un `<audio>` HTML en bucle) pero no son fiables
  en todas las versiones: hay que asumir que mucha gente juega sin sonido, así que **nada
  importante debe depender solo del sonido**.
- **Godot 4.5 en web** reproduce por defecto en modo «muestras» (`Sample`), que usa el audio
  del navegador directamente: va bien y gasta poco, pero **los efectos de bus (reverb,
  filtros, compresor…) no se aplican** en ese modo y `AudioStreamGenerator` (sonido generado
  por código) no funciona. Para tenerlos habría que pasar a modo «stream», que en la versión
  web sin hilos (la nuestra: `variant/thread_support=false`) es más propenso a cortes. Conviene
  comprobarlo en el móvil antes de diseñar nada que dependa de efectos.
- **Al salir de la app** (cambiar de pestaña, bloquear el móvil) el sonido debe pararse; Godot
  lo hace en parte, pero hay que probarlo en iPhone y Android.
- **Peso de la descarga**: cada minuto de música en `.ogg` son ~0,5-1 MB; todo el audio debería
  caber en unos pocos MB.
- **Vibración**: `Input.vibrate_handheld()` en el navegador usa la API de vibración, que
  **funciona en Android (Chrome)** pero **no en iPhone (Safari no la tiene)**. Si algún día hay
  APK de Android, funciona también; en una app nativa de iOS habría que usar otro mecanismo.

---

## Hit Stop

- **Qué es**: congelar la imagen una fracción de segundo cuando algo golpea, para que el golpe
  «pese».
- **Veredicto**: 🔧 *Adaptado*.
- **En Gastrópolis**: no hay golpes, pero sí momentos que merecen una «micro-pausa»: al soltar
  un mueble caro en su sitio o al cobrar una cuenta grande, el número del dinero se queda
  quieto y grande 0,1 s antes de sumar. Nunca se congela la simulación: solo el efecto de la
  interfaz (un `Tween` con `tween_interval`).
- **Coste**: bajo. **Prioridad**: baja.

## Screen Shake

- **Qué es**: hacer temblar la cámara para transmitir un impacto o una explosión.
- **Veredicto**: 🔧 *Adaptado* (muy contenido).
- **En Gastrópolis**: mover la cámara del local marea y estropea la lectura en una pantalla
  pequeña, así que **no** se sacude el mundo. Sí vale un temblor **de un elemento de la
  interfaz**: el botón de aceptar que «dice que no» (se agita a los lados) cuando el mueble no
  cabe o no llega el dinero, o la píldora del dinero cuando se queda en negativo. Es el gesto
  universal de «no» en los móviles.
- **Coste**: bajo (un `Tween` sobre `position.x` en `build_panel.gd` / `hud.gd`).
  **Prioridad**: media.

## Camera Lag / Smoothing

- **Qué es**: la cámara sigue a su objetivo con un poco de retraso suave, en vez de clavarse.
- **Veredicto**: ✅ *Sí* (ya está en gran parte).
- **En Gastrópolis**: el arrastre va pegado al dedo (correcto: con el dedo, el retraso se nota
  como lentitud), y al soltar hay inercia y asentado suave del giro (`iso_camera.gd`). Falta
  suavizar los **saltos de encuadre**: `focus()` y `frame_area()` (al abrir el despacho, al
  tocar un aviso, al entrar en construir) teletransportan la cámara; un viaje de 0,3-0,4 s con
  curva suave orientaría mejor al jugador.
- **Coste**: bajo. **Prioridad**: media.

## Camera Look-Ahead

- **Qué es**: la cámara se adelanta hacia donde va el personaje para que veas lo que viene.
- **Veredicto**: 🔧 *Adaptado*.
- **En Gastrópolis**: la cámara no sigue a nadie, la mueve el jugador. La idea útil es en
  **construir**: al arrastrar un mueble o una pared hacia el borde de la pantalla, la cámara
  avanza sola poco a poco en esa dirección («desplazamiento por el borde»), para no tener que
  soltar, mover la cámara y volver a cogerlo. Se haría en `build_mode.gd` (`drag_update`) con
  una zona de un 8 % del borde.
- **Coste**: bajo-medio. **Prioridad**: media.

## Coyote Time

- **Qué es**: en plataformas, dejar saltar unos milisegundos después de haber salido del
  borde, porque el jugador cree que aún estaba encima.
- **Veredicto**: 🔧 *Adaptado* (como «tolerancia»).
- **En Gastrópolis**: la idea es **perdonar la imprecisión del dedo**. Ya se hace con
  `TAP_SLOP` y `SwipeScroll.SLOP`. Se puede ampliar: que un toque cerca de un personaje o
  mueble pequeño lo coja aunque no le dé de lleno (zona de toque mayor que el dibujo), y que al
  soltar un mueble en una casilla imposible, si la de al lado sí vale, se encaje ahí.
- **Coste**: bajo-medio. **Prioridad**: media.

## Input Buffering

- **Qué es**: recordar una orden que llega antes de tiempo y ejecutarla en cuanto se pueda.
- **Veredicto**: ✅ *Sí* (en parte hecho).
- **En Gastrópolis**: ya existe en un caso: pedir una sección del ordenador hace que el
  gestor vaya al despacho y la abra al llegar (`hud.gd`, `_pending_module`). La misma idea
  sirve para tocar botones durante una animación (abrir un panel mientras otro se cierra): la
  pulsación no se pierde, se hace al terminar. Revisar que ningún `Tween` bloquee toques.
- **Coste**: bajo. **Prioridad**: baja.

## Animation Canceling

- **Qué es**: poder interrumpir una animación con una acción nueva sin esperar a que acabe.
- **Veredicto**: ✅ *Sí* (como regla).
- **En Gastrópolis**: ninguna animación de interfaz debe obligar a esperar: tocar durante la
  escritura letra a letra del diálogo debería mostrar el texto entero (comprobar en
  `dialogue_box.gd`); tocar la pantalla ya para la inercia de la cámara (hecho); un panel que se
  abre debe poder cerrarse a medio abrir. Las animaciones de celebración, cortas (< 0,6 s) y
  sin bloquear.
- **Coste**: bajo. **Prioridad**: media.

## Juice

- **Qué es**: «zumo»: el conjunto de pequeños efectos (rebotes, destellos, partículas,
  sonidos) que hacen que cada acción se sienta gratificante.
- **Veredicto**: ✅ *Sí*.
- **En Gastrópolis**: es lo que más se nota que falta. Momentos clave: **cobrar** (un «+23 €»
  que sube desde la mesa y vuela a la píldora del dinero, que da un saltito), **colocar un
  mueble** (cae con un pequeño rebote y una nubecita de polvo), **subir de reputación**
  (estrella que brilla y gira en el HUD), **cliente muy contento** (corazoncitos con
  `CPUParticles3D`, pocos), **comprar** (sonido de caja). Medido: si todo brilla, nada destaca.
- **Coste**: medio (muchas piezas pequeñas). **Prioridad**: alta.

## Haptics / Rumble

- **Qué es**: vibraciones del móvil o del mando como respuesta a lo que pasa.
- **Veredicto**: 🔧 *Adaptado* (solo Android).
- **En Gastrópolis**: `Input.vibrate_handheld(10-20 ms)` al encajar un mueble en una casilla
  nueva mientras se arrastra, al aceptar una obra y al «no» de una acción imposible. **En
  iPhone (Safari) no funciona**: la web no tiene vibración allí, así que es un extra para
  Android y nunca la única señal. Con una opción para apagarla.
- **Coste**: bajo. **Prioridad**: baja.

## Responsive Controls

- **Qué es**: que los controles respondan al instante y hagan exactamente lo que el jugador
  espera.
- **Veredicto**: ✅ *Sí* (en buena parte hecho).
- **En Gastrópolis**: la cámara y las listas ya están muy cuidadas. Puntos a mejorar: (1) que
  **todos** los botones reaccionen al apoyar el dedo (hoy solo el dock y el menú encogen al
  pulsar; los de `build_panel.gd` y el ordenador no); (2) el fantasma del mueble se reconstruye
  entero en cada casilla (`_refresh` crea el modelo de nuevo), lo que en un móvil lento puede
  dar tirones al arrastrar: mejor moverlo y solo recrearlo al cambiar de mueble o giro.
- **Coste**: bajo. **Prioridad**: alta.

## Easing Curves

- **Qué es**: curvas de aceleración: que un movimiento empiece o acabe suave en vez de ir a
  velocidad constante.
- **Veredicto**: ✅ *Sí* (ya se usa).
- **En Gastrópolis**: ya se usan `TRANS_BACK`, `TRANS_CUBIC`, `TRANS_SINE` y frenados
  exponenciales en la cámara. Falta aplicarlo donde hoy hay saltos: fantasma del mueble entre
  casillas (deslizar 0,06-0,08 s), encuadres de cámara, números del HUD (contar hasta el nuevo
  valor) y paneles. Convendría reunir tiempos y curvas en `ui_style.gd` para que todo el juego
  «se mueva igual».
- **Coste**: bajo. **Prioridad**: alta.

## Squash & Stretch

- **Qué es**: aplastar y estirar un objeto al moverse o chocar para que parezca elástico y vivo.
- **Veredicto**: ✅ *Sí*.
- **En Gastrópolis**: encaja con el estilo «cuqui» de vinilo. Mueble que se coloca: cae, se
  aplasta un 10 % y recupera. Personajes: al sentarse o levantarse, un pequeño aplastado del
  torso (`bot.gd`, ya tiene `_torso` y respiración por escala). Botones: ya encogen al pulsar
  en el dock. Barato: solo escalas con `Tween`.
- **Coste**: bajo. **Prioridad**: media.

## Anticipation

- **Qué es**: un pequeño movimiento previo que anuncia la acción (agacharse antes de saltar).
- **Veredicto**: 🔧 *Adaptado*.
- **En Gastrópolis**: al levantar un mueble para moverlo, sube un poco y «flota» (deja claro
  que está cogido); un camarero da un mini-impulso antes de echar a andar; el botón se hunde al
  apoyar el dedo antes de actuar al soltar (ya en el dock). Debe ser muy corto: en gestión, la
  espera molesta.
- **Coste**: bajo. **Prioridad**: baja.

## Follow-Through

- **Qué es**: lo que sigue moviéndose después de parar (la ropa, el pelo, un rebote final).
- **Veredicto**: ✅ *Sí* (en parte hecho).
- **En Gastrópolis**: los delantales ya se mecen al andar (`bot.gd`, `_hanging`) y el giro de
  la cámara se asienta con suavidad. Más ideas: el mueble colocado se balancea un instante; la
  bandeja del camarero se inclina al frenar; el letrero de la fachada oscila al abrir. Todo con
  senos cortos, sin física.
- **Coste**: bajo. **Prioridad**: baja.

---

## Spatial Audio

- **Qué es**: que cada sonido salga del sitio donde ocurre (a la izquierda, lejos, cerca).
- **Veredicto**: 🔧 *Adaptado*.
- **En Gastrópolis**: con `AudioStreamPlayer3D` el chisporroteo de la cocina sonaría por el
  lado donde está la cocina y más fuerte al hacer zoom. Ojo: la cámara es ortográfica y está a
  40 m (`DISTANCE`), así que **no sirve como oído**: hay que poner un `AudioListener3D` en el
  punto del suelo que se mira (`target`) y ajustar la atenuación con el zoom (`size`). Panorama
  izquierda-derecha y volumen, nada más. Comprobar en el móvil que el modo «muestras» de la web
  lo respeta.
- **Coste**: medio. **Prioridad**: baja (primero tener sonidos).

## HRTF

- **Qué es**: un filtrado que imita cómo la cabeza y las orejas modifican el sonido, para oír
  en 3D (arriba, detrás) con auriculares.
- **Veredicto**: ❌ *No*.
- **En Gastrópolis**: vista desde arriba, la mayoría juega con el altavoz del móvil y Godot no
  trae HRTF de serie. No aportaría nada.

## Occlusion / Obstruction

- **Qué es**: los sonidos se oyen apagados si hay una pared o un objeto entre ellos y el oyente.
- **Veredicto**: 🔧 *Adaptado* (muy simplificado).
- **En Gastrópolis**: nada de calcular rayos. Basta una regla: la cocina se oye más apagada
  (menos volumen) si la cámara mira al comedor y hay pared entre medias, usando las
  habitaciones que ya conoce `restaurant_layout.gd`. Sin filtros (en modo «muestras» no hay
  efectos de bus), solo volumen por zona.
- **Coste**: medio. **Prioridad**: baja.

## Reverb Zones

- **Qué es**: eco distinto según la sala (un baño alicatado resuena, un salón con cortinas no).
- **Veredicto**: ❌ *No* (de momento).
- **En Gastrópolis**: el `Area3D` con reverb de Godot funciona en escritorio, pero en la web
  en modo «muestras» los efectos de bus no se aplican, y en un altavoz de móvil apenas se
  notaría. Si se quiere «sala grande vacía» vs «sala llena», mejor grabarlo en el propio
  sonido de ambiente.

## Convolution Reverb

- **Qué es**: reverb muy realista que usa la «huella» grabada de una sala real.
- **Veredicto**: ❌ *No*.
- **En Gastrópolis**: Godot no la trae, es cara de calcular y no se oiría en el altavoz de un
  móvil. Lo mismo que en el punto anterior.

## Ambisonics

- **Qué es**: grabar o mezclar el sonido en una esfera completa alrededor del oyente (para
  realidad virtual, vídeo 360°).
- **Veredicto**: ❌ *No*.
- **En Gastrópolis**: no tiene sentido en una vista isométrica en el móvil y Godot no lo
  soporta.

## Procedural Audio

- **Qué es**: sonido generado por código en tiempo real en vez de grabaciones.
- **Veredicto**: 🔧 *Adaptado* (variación, no síntesis).
- **En Gastrópolis**: generar el sonido con `AudioStreamGenerator` no va en el modo web por
  defecto y gasta CPU. La parte útil es **variar grabaciones**: `AudioStreamRandomizer` (de
  Godot) elige entre 3-4 versiones de «plato en la mesa» y cambia un poco el tono y el volumen,
  para que cien platos no suenen iguales. Y el murmullo de la sala se arma mezclando capas
  según cuántos clientes hay.
- **Coste**: bajo. **Prioridad**: media.

## Adaptive Music

- **Qué es**: música que cambia según lo que pasa en el juego.
- **Veredicto**: ✅ *Sí*.
- **En Gastrópolis**: lo pide el GDD: una música tranquila para **planificar/construir** y
  otra más animada para el **servicio**, con fundido entre ellas. Variante barata: una misma
  pieza en dos capas (base y percusión) que suben o bajan con la ocupación (hora punta). Por
  día y noche, versión más suave a partir de las 21:00 (`light_cycle.gd` ya sabe la hora). Una
  o dos pistas `.ogg` en bucle, en un autoload `Audio` que escucha señales, sin tocar
  `simulation/`.
- **Coste**: medio (sobre todo conseguir la música). **Prioridad**: alta.

## Dynamic Mixing

- **Qué es**: ajustar el volumen de cada grupo de sonidos según la situación (bajar la música
  cuando habla alguien, etc.).
- **Veredicto**: ✅ *Sí* (versión sencilla).
- **En Gastrópolis**: buses `Música`, `Ambiente` y `Efectos` (y opción de volumen de cada uno
  en el menú). Reglas simples: al abrir el ordenador o un diálogo baja el ambiente; a x8/x16
  se silencian los efectos repetitivos (si no, sería una ametralladora de platos) y queda solo
  música; en construir, menos murmullo. Sin compresores: volúmenes con `Tween`, que funcionan en
  el modo web.
- **Coste**: bajo. **Prioridad**: alta.

## Footstep Surface Detection

- **Qué es**: los pasos suenan distinto según el suelo (madera, baldosa, moqueta).
- **Veredicto**: 🔧 *Adaptado* (más adelante).
- **En Gastrópolis**: el local tiene suelos distintos por casilla (`suelos.json`,
  `room_finishes.gd`), así que se podría. Pero con 20 personajes andando a la vez y en el
  altavoz del móvil serían ruido. Tendría sentido solo para el **gestor** y solo con zoom
  cercano, o como mucho «tacón en baldosa» frente a «moqueta» en la sala.
- **Coste**: medio. **Prioridad**: baja.

## Doppler Effect

- **Qué es**: el tono de un sonido sube al acercarse y baja al alejarse (la sirena que pasa).
- **Veredicto**: ❌ *No*.
- **En Gastrópolis**: la cámara está quieta y los únicos objetos rápidos serían coches de la
  calle (`street_life.gd`). No se notaría y la cámara ortográfica complica el cálculo. Si pasa
  una moto, se graba ya con el efecto.

## Ambient Soundscapes

- **Qué es**: el «fondo sonoro» de un lugar: murmullo, tráfico, pájaros, lluvia.
- **Veredicto**: ✅ *Sí*.
- **En Gastrópolis**: es lo que más vida da por menos: **calle** según el barrio
  (`barrios.json`: tráfico en el centro, pájaros en el barrio residencial), **sala** (murmullo
  y cubiertos que crecen con los clientes) y **cocina** (fogones, campana extractora). Cambia
  con el día: de noche más silencio fuera. Bucles cortos en `.ogg` mezclados por volumen; el
  ruido del local (MOBILIARIO 3.4, ruidosos y música) puede subir el murmullo y así el jugador
  «oye» el problema del ruido.
- **Coste**: medio (conseguir y ajustar los bucles). **Prioridad**: alta.

---

## Propuesta para la categoría

Recuento: ✅ 11 · 🔧 10 · ❌ 5.

1. **Base de audio: un autoload `Audio` con música adaptativa y ambiente** (Adaptive Music,
   Ambient Soundscapes, Dynamic Mixing). El juego hoy es mudo; con dos músicas (planificar /
   servicio) y tres bucles de ambiente (calle, sala, cocina) el local «respira». Buses
   Música/Ambiente/Efectos con volúmenes en el menú, silencio de efectos a x8/x16, pausa al
   salir de la app. Todo funciona en el modo web por defecto (solo volúmenes, sin efectos de
   bus). Recordar que en iPhone con el interruptor de silencio no sonará: nada importante solo
   por sonido. **Coste**: medio (lo caro es la música y los bucles, con licencia libre).
   **Menú de pruebas**: botón «Audio» que muestre qué capa suena y su volumen, y que fuerce
   «servicio»/«planificar»; la situación «hora punta» ya sirve para oír la sala llena.
2. **«Zumo» del dinero y la reputación** (Juice, Hit Stop, Easing). «+23 €» que sale de la mesa
   y vuela a la píldora del dinero, número que cuenta hasta el nuevo valor, saltito de la
   píldora, estrella que brilla al subir de reputación, y su sonido de caja / campanilla. Es la
   recompensa principal del juego y hoy pasa desapercibida. **Coste**: bajo-medio. **Menú de
   pruebas**: ya hay «dinero» y «reputación»; añadir «simular cobro» (un «+€» desde una mesa).
3. **Construir con tacto** (Responsive Controls, Easing, Squash & Stretch, Camera Look-Ahead,
   Haptics). El fantasma se desliza entre casillas en vez de saltar (y deja de recrearse en
   cada casilla, que además evita tirones), el mueble cae con un pequeño rebote y polvo al
   aceptarlo, la cámara avanza sola al llevar un mueble al borde, el botón dice «no» con un
   temblor si no cabe, y en Android una vibración corta al encajar. **Coste**: bajo-medio.
   **Menú de pruebas**: la situación «local vacío» y «restaurante montado» ya llevan a ello.
4. **Todos los botones responden al apoyar el dedo** (Responsive Controls, Anticipation,
   Animation Canceling). Llevar el encogido y rebote del dock a `build_panel.gd`, el ordenador
   y los diálogos con una función común en `ui_style.gd`, junto con tiempos y curvas
   compartidos; y que tocar siempre adelante (texto completo, panel cerrado) sin esperar
   animaciones. **Coste**: bajo. **Menú de pruebas**: no necesita nada.
5. **Encuadres de cámara suaves** (Camera Smoothing). `focus()` y `frame_area()` viajan en
   0,3-0,4 s en vez de teletransportar: al tocar un aviso se ve el camino hasta el sitio.
   **Coste**: bajo. **Menú de pruebas**: no necesita nada (se ve tocando un aviso).
