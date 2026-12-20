# Conceptos de gráficos y sensación de juego: qué aplicamos en Gastrópolis

Análisis de una lista de unos 350 conceptos («vocabulario para que los juegos parezcan
realistas»), repartidos en 9 categorías y estudiados uno a uno. Cada categoría tiene su
documento con qué es cada concepto, el veredicto, cómo se haría, el coste y la prioridad:

| # | Categoría | ✅ Sí | 🔧 Adaptado | ❌ No |
|---|---|---|---|---|
| 1 | [Iluminación](01_iluminacion.md) | 9 | 12 | 21 |
| 2 | [Sombras, reflejos y trazado de rayos](02_sombras_reflejos_rayos.md) | 6 | 10 | 35 |
| 3 | [Materiales y superficies](03_materiales.md) | 8 | 17 | 19 |
| 4 | [Geometría, antialiasing y rendimiento](04_geometria_rendimiento.md) | 9 | 15 | 27 |
| 5 | [Atmósfera, agua y vegetación](05_atmosfera_agua_vegetacion.md) | 6 | 21 | 21 |
| 6 | [Postproceso y cámara](06_postproceso_camara.md) | 6 | 8 | 13 |
| 7 | [Animación, efectos y física](07_animacion_vfx_fisica.md) | 4 | 17 | 18 |
| 8 | [Sensación de juego y audio](08_sensacion_y_audio.md) | 11 | 10 | 5 |
| 9 | [Construcción del mundo y composición](09_mundo_y_composicion.md) | 4 | 10 | 3 |
| | **Total** | **63** | **120** | **162** |

**Por qué hay tantos ❌.** El juego va en el navegador del móvil con el renderizador más
sencillo de Godot (*GL Compatibility*, WebGL 2): no hay trazado de rayos, luz global en tiempo
real, reflejos ni oclusión en pantalla, niebla volumétrica ni TAA. Además, muchas técnicas son
para mundos abiertos o cámaras de cine, y Gastrópolis es una vista isométrica de un local y su
calle. Casi todo lo que **sí** aporta se puede **imitar barato** (los 🔧).

**Lo que ya está bien hecho:** ciclo de luz del día con hora dorada y noche, tonemap ACES,
resplandor, sombras de los muebles, suelo con MultiMesh, cámara con inercia y giros de 45°,
gestos y movimiento secundario de los personajes, texturas dibujadas por código.
Después de este análisis se ha hecho ya (ver GDD, apartado 10): sonido, medidor de
rendimiento, efectos de partículas y, para suelos, paredes, muebles y el modo construir,
acabados por material (metal, tela, madera…), relieve en juntas y tablas, mallas y
materiales compartidos, miniaturas del catálogo dibujadas una sola vez y el fantasma que se
desliza y cae con polvo.

## Lo más importante que han encontrado

1. **El juego no tiene sonido.** Ni música ni efectos (el GDD los pide).
2. **Rendimiento:** en hora punta hay unas **2.200 llamadas de dibujo** por fotograma (en un
   móvil conviene estar en unos pocos cientos), ~1.000 materiales distintos (uno por pieza de
   mueble), sombras hasta en flores y libros, y personajes de 10.000-22.000 triángulos cada
   uno. Probablemente los ajustes «de móvil» de `project.godot` no se aplican en el navegador.
3. **Lo que la simulación ya calcula no se ve:** barra sucia, baños sucios, plato frío, plato
   quemado o caído, cumpleaños… solo salen como texto. Las manchas son un óvalo liso.
4. **De noche los personajes flotan** (sin sombra bajo los pies) y los oscuros se confunden con
   el suelo.
5. **Los cuatro barrios y los cinco locales se ven iguales** por fuera: `barrios.json` no tiene
   datos visuales y la calle (principal, esquina, plaza) no se nota aunque se paga en
   visibilidad. Los edificios del fondo son de escala pequeña y compiten en claridad con el
   restaurante.
6. **Nada se mueve en el entorno:** ni partículas, ni viento en los árboles, ni clima.
7. **Falta «respuesta»:** el dinero y la reputación cambian sin efecto, la cámara salta al
   tocar un aviso y al colocar muebles el fantasma va a saltos.

## Propuesta ordenada (valor para el jugador frente a coste)

Primero lo que hace que el juego vaya fluido y se lea bien; luego lo que le da vida.

| Orden | Mejora | Qué gana el jugador | Coste | Categorías |
|---|---|---|---|---|
| 1 | **Medidor de rendimiento** en el menú de pruebas (fps, llamadas, triángulos, ajustes aplicados) | Saber de verdad cómo va en tu móvil antes de añadir efectos | Bajo | 4, 6 |
| 2 | **Aligerar la escena**: personajes con menos segmentos, muebles con materiales compartidos y mallas en caché, sombras solo en lo grande, emisión siempre activa (sin tirón al anochecer) | Juego más fluido, menos batería, sin tirones | Medio | 4, 3, 2 |
| 3 | **Sonido**: gestor de audio con música de planificar y de servicio, ambiente de calle, sala y cocina que crece con la gente, efectos de cobrar, platos, puerta; volúmenes separados | El cambio más grande en sensación; hoy no hay nada | Medio | 8 |
| 4 | **Que se vea lo que pasa**: suciedad en barra, baños y suelo; manchas dibujadas; brillo de mojado al fregar; vapor de los platos que se apaga al enfriarse; fuego y humo en la cocina (humo negro si se quema) | Entender el restaurante mirándolo, sin leer avisos | Medio | 3, 7 |
| 5 | **Personajes legibles**: sombra bajo los pies, borde de luz de noche, fundido entre posturas, pasos al ritmo de la velocidad, sentarse suave | Personajes que no flotan ni saltan; se leen de noche | Bajo-medio | 2, 1, 7 |
| 6 | **Respuesta («juice»)**: «+€» que vuela al dinero, estrella que brilla, botones que reaccionan, mueble que se desliza y cae con un rebote, cámara que viaja al aviso en vez de saltar | El juego se siente vivo y responde al dedo | Bajo-medio | 8, 6 |
| 7 | **Presupuesto de luces** (solo las N lámparas más importantes son luces reales) y manchas de luz falsas bajo las lámparas | Noches bonitas sin hundir el rendimiento; se ve qué mesas están bien iluminadas | Bajo | 1 |
| 8 | **Entorno vivo**: viento en árboles y plantas; fondo más suave y a escala | El barrio deja de ser una maqueta quieta | Bajo | 5, 9 |
| 9 | **Cada barrio y cada local con su calle**: colores, siluetas y objetos en `barrios.json`; calle principal, esquina o plaza según el local; fachadas de los rivales | Elegir barrio y local se nota al jugar | Medio-alto | 9 |
| 10 | **Tiempo meteorológico con efecto en la partida**: lluvia (menos gente, más platos calientes, entrada sucia, terraza vacía), con partículas, suelo mojado y charcos | Días distintos y decisiones nuevas (enlaza con el paragüero y la terraza de MOBILIARIO) | Alto | 5 |
| 11 | **Temporadas y eventos**: Navidad, verano, otoño, obras en la calle | Sensación de paso del tiempo | Medio | 9, 5 |
| 12 | **Modo foto** con efecto maqueta y filtros | Compartir tu restaurante | Medio | 6 |

Del 1 al 8 son mejoras de gráficos, interfaz y audio que no cambian el diseño del juego. El 9,
el 10 y el 11 tocan el diseño (GDD) y piden decisión del dueño. Cada documento de categoría
dice qué atajo añadir al menú de pruebas para ver cada mejora.

## Dudas técnicas pendientes de comprobar en el móvil

Algunos agentes no pudieron confirmar si estas funciones existen o rinden en Godot 4.5
Compatibility en el navegador: horneado de `LightmapGI`, `light_projector`, nodo `Decal`,
`clearcoat` y anisotropía, LUT de color, textura de profundidad (para partículas suaves y
desenfoque), sombras suaves tipo PCSS, calidad de `ReflectionProbe`, fiabilidad de
`GPUParticles3D`, reverb y filtros de audio en la web, y si se aplican los ajustes `.mobile`
de `project.godot`. El medidor de rendimiento (punto 1) sirve para salir de dudas.
