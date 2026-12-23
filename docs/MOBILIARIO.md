# Mobiliario: catálogo, familias y reglas

Documento de diseño del mobiliario del juego. Recoge qué hay hoy, qué hacen otros juegos de
simulación del género, las reglas que deben seguir todos los muebles y el catálogo completo
propuesto, familia por familia, con su función en la simulación, su forma, medidas y colores.
Complementa al GDD (§5.3 Distribución y decoración).

**Sala y terrazas**. Los veladores y mesas altas de dos y cuatro plazas incluyen sus asientos.
Ocupan 3×1 y 3×3 casillas respectivamente y necesitan paso hasta las sillas y el punto de
servicio. El giro se aplica a la mesa completa. En un bar se puede atender en mesas, en
taburetes junto al mostrador o en ambos. Los tramos consecutivos orientados igual reparten el tirador, la vajilla
y las tapas. La isla refrigerada de 2×1 combina encimera y nevera y aporta capacidad para
20 kg en frío y 12 platos preparados. [Distribuciones y guía de prueba](CONSTRUCCION.md).

> Solo se toman **mecánicas de género**. No se copian nombres, objetos concretos, modelos ni
> estética de ningún juego: todo el catálogo es propio.

---

## 0. Cómo leer este documento

- **Escala**: 1 casilla = 1 m de planta. En altura el juego usa una escala de ~0,6 de la real
  para que los personajes (cuerpo redondeado, ~0,9 m) se vean bien en isométrica: la pared mide
  1,6 m, una mesa 0,45 m, un asiento 0,16 m y una encimera de cocina 0,8 m. Todas las medidas
  de este documento están **en la escala del juego** (ancho × fondo × alto, en metros).
- **Orientación del modelo**: sin girar, el frente del mueble mira a +z (hacia la cámara); la
  casilla de uso, si la hay, está delante (`uso: [0, 1]`) salvo que se diga otra cosa.
- **Gamas**: B = básica, E = estándar, P = premium. Ver §3.2.
- **Estado**: ✅ ya existe en el juego · 🔁 existe pero cambia · 🆕 nuevo.
- **Efectos** (abreviaturas, definidas en §3.3): Amb ambiente, R radio en casillas, Com
  comodidad, Luz, Abs absorción de ruido, Lim limpieza, Vel velocidad, Cap capacidad, Cal/Frí
  temperatura, Kw consumo eléctrico al día (€).
- Los colores se dan en hexadecimal (sin `#`) para copiarlos tal cual a los JSON y al código.

---

## 1. Lo que hay hoy (diciembre 2026)

### 1.1 Inventario

Las siete familias de [muebles.json](../game/data/muebles.json) suman 81 artículos.
Los adornos de pared y los acabados tienen catálogo aparte.

| Bloque | Piezas | Notas |
|---|---|---|
| Mesas | 15 | De dos y cuatro plazas, incluidas las altas y los veladores. Los asientos van incluidos. |
| Plantas | 8 | Desde tres cactus hasta un olivo en macetón. |
| Decoración | 11 | Incluye sombrilla, biombo, acuario, carrito de postres y piano. |
| Luces | 9 | Farolillo, lámparas de pie y de arco y seis modelos de techo. |
| Servicio | 6 | Papelera, banco de espera, estación de camareros, sofá, aparador y sillón. |
| Equipo | 13 | Seis piezas de baño, perchero, barra, fogoncillo, lavavasos, taburete, escritorio y estantería de despensa. |
| Cocina | 19 | Cocción, refrigeración, preparación, lavado, campana, pases, isla y cafetera. |

### 1.2 Qué hace cada mueble en la simulación hoy

- `ambiente`: se sumaba **a todo el local**, sin importar dónde estuviera el mueble ni cuántos
  hubiera del mismo tipo. *(Ya resuelto: ver §9.1.)*
- `comodidad` (solo mesas): estaba en los datos pero no se usaba. *(Ya resuelto: ver §9.1.)*
- `equipo` (cocina): etiquetas que piden las recetas (`fuego`, `horno`, `plancha`, `nevera`,
  `mesa`).
- `capacidad`, `rapidez`, `limpieza` (cocina): platos a la vez, % de tiempo ahorrado y limpieza.
- `uso`, `objeto`, `puesto`, `pase`, `taburete`, `solo_en`, `zona`, `techo`, `huella`: reglas de
  colocación y de uso por los personajes (ver §4).

### 1.3 Problemas del catálogo inicial

Esta lista explica el origen de las propuestas. El apartado 9.1 recoge las mejoras aplicadas.

1. **Ambiente global y lineal**: diez plantas en un rincón valen diez veces una, y una mesa
   junto a la puerta del baño disfruta igual que otra junto al acuario. Invita a llenar el
   local de lo más rentable por euro y no a decorar con criterio.
2. **Comodidad sin efecto**: pagar una mesa elegante solo da +2/+3 de ambiente global.
3. **Sin variedad visual**: cada mueble tiene un único aspecto; no hay colores ni acabados.
4. **Sin estilos**: no hay forma de que el local «tenga personalidad» ni de premiarla.
5. **Sin gamas**: el salto de 260 € a 600 € en mesas no tiene escalones intermedios.
6. **Familias incompletas**: no hay recepción, estación de camareros, climatización,
   seguridad (extintor) ni exterior, aunque el juego ya tiene estaciones del año, inspecciones
   y quejas por ruido que podrían usarlos.
7. **Sin mantenimiento**: nada se gasta ni se estropea; el dinero en muebles es un gasto único.
8. **Categorías mezcladas**: «equipo» mezcla baños, barra y despacho; el sofá (un asiento)
   está en «decoración».

---

## 2. Qué hacen otros juegos del género

Lo que interesa de cada uno es **la mecánica**, no su contenido.

| Juego | Mecánica de mobiliario | Qué tomamos |
|---|---|---|
| **Los Sims** (sobre todo la ampliación de restaurantes de la cuarta entrega) | Catálogo «por función» y «por habitación»; cada objeto tiene precio, gama, y valores de **comodidad** y **entorno** (decoración) que afectan al ánimo **de quien está cerca**; variantes de color en cada objeto; objetos «inteligentes» que anuncian lo que ofrecen. El restaurante exige puestos concretos (recepción, cocinero, camarero) además de mesas. | Variantes de color, efectos por cercanía, gamas por precio, **puesto de recepción** y **estación de camareros** con función. |
| **Two Point Hospital / Campus** | Objetos **obligatorios** de cada sala frente a opcionales; las salas tienen **prestigio** según decoración, tamaño y ventanas; objetos con necesidades (radiadores para el frío, plantas que hay que **regar**, máquinas de bebidas que **dan dinero**); mejoras de los aparatos y averías que reparan los conserjes. | Obligatorio/opcional por habitación (ya lo hacemos), **prestigio de sala**, temperatura, plantas que se cuidan, desgaste y averías, máquinas que generan ingresos. |
| **Restaurant Empire (I y II)** | Decoración y mobiliario por **temática** (cocina francesa, italiana…); la coherencia de temática con el tipo de cocina sube la valoración; las mesas tienen tamaños y calidades. | **Estilos/colecciones** con afinidad al tipo de cocina. |
| **Chef: A Restaurant Tycoon Game** | Valores separados de **comodidad** (asientos) y **decoración**; los clientes de distinto perfil valoran cosas distintas. | Comodidad y ambiente separados; afinidad por perfil. |
| **Theme Hospital / Planet Coaster** | Los objetos decorativos influyen en un **radio**; el *theming* coherente da bonificación. | Efecto por radio con caída por distancia; bonificación por coherencia de estilo. |
| **Animal Crossing (con su ampliación de interiorismo)** | Puntuación por **series** y **conjuntos** de muebles; variantes y patrones personalizables; los muebles cuentan más si combinan. | Bonificación por **colección completa** en una zona, variantes de color. |
| **Juegos de cafetería para móvil** (de tipo «My Café», «Restaurant Story») | El equipo **se mejora por niveles** (cafetera nivel 1-3) en vez de sustituirse; colecciones de decoración por temporada; catálogo con miniaturas grandes y filtros simples. | **Mejora por niveles** del equipo de cocina, decoración de temporada, interfaz de catálogo pensada para el pulgar. |
| **Recipe for Disaster / Cooking Simulator** | Cada estación de cocina tiene una **función concreta** y un tiempo; la distribución de la cocina afecta a los recorridos. | Ya lo hacemos con etiquetas de equipo; ampliar con freidora, horno de leña, etc. |

**Conclusiones para nuestro juego**

1. Los muebles deben **notarse donde están**: efecto por radio y por mesa, no global.
2. Debe haber **rendimientos decrecientes** por repetir el mismo objeto.
3. **Comodidad** (asientos) y **ambiente** (decoración) son cosas distintas y las valoran
   distinto los distintos perfiles de cliente.
4. **Estilos** con bonificación por coherencia y afinidad con el barrio y el tipo de cocina.
5. **Variantes de color** baratas de producir (mismo modelo, otra paleta).
6. Algo de **mantenimiento** (desgaste, averías, plantas que se riegan) para que el
   mobiliario no sea un gasto de una sola vez.
7. Muebles **funcionales** que cambian cómo trabaja la gente (recepción, estación de
   camareros, mesa caliente, lavavasos), no solo números.

---

## 3. Reglas comunes a todos los muebles

### 3.1 Ficha de datos (formato propuesto para `muebles.json`)

Se amplía el formato actual sin romperlo (los campos nuevos son opcionales):

```json
{
  "id": "silla_bistro",
  "nombre": "Mesa bistró de 2",
  "familia": "mesas",              // pestaña del catálogo (sustituye a "categoria")
  "subfamilia": "mesa_2",          // para filtrar y para los kits
  "gama": "E",                     // B, E o P
  "coleccion": "bistro",           // estilo (ver §5), "" si es neutro
  "tipo": "mesa",                  // mesa | asiento | decoracion | equipo | luz | ...
  "plazas": 2,
  "precio": 340,
  "huella": [[0, 0]],              // casillas que ocupa (sin girar)
  "colocacion": "suelo",           // suelo | pared | techo | encimera | exterior
  "solo_en": "",                   // habitación obligatoria
  "zona": "",                      // "Cocina" para equipos de cocina
  "uso": [0, 1],                   // casilla desde la que se usa
  "efectos": { "ambiente": 2, "radio": 2, "comodidad": 65, "luz": 0, "absorcion": 0 },
  "mantenimiento": { "durabilidad": 240, "averia": 0.0, "reparacion": 0 },
  "consumo": 0,                    // € al día si está encendido
  "variantes": [
    { "id": "roble", "nombre": "Roble y verde", "colores": { "madera": "b07a4a", "tela": "2f6b5e", "metal": "2f3236" } },
    { "id": "nogal", "nombre": "Nogal y mostaza", "colores": { "madera": "6e4628", "tela": "d9a441", "metal": "2f3236" } }
  ],
  "desbloqueo": { "estrellas": 0, "dia": 0 },
  "estilo": "bistro",              // función de modelo en FurnitureModels
  "descripcion": "Tablero redondo de roble y sillas de rejilla. Clásico de café."
}
```

- `variantes`: el modelo se pinta con **ranuras de color** con nombre (`madera`, `tela`,
  `metal`, `acento`, `ceramica`…). Cambiar de variante no cambia el precio ni los efectos.
- La variante elegida se guarda en el mueble colocado (`{uid, tipo, celda, rot, variante}`).

### 3.2 Gamas

| Gama | Precio relativo | Comodidad típica | Ambiente | Durabilidad | Aspecto |
|---|---|---|---|---|---|
| **B · Básica** | ×1 | 35-50 | 0-1 | 150 días | Pino o melamina, metal pintado, plástico; formas rectas, sin adornos. |
| **E · Estándar** | ×1,8-2,2 | 55-70 | 1-3 | 300 días | Madera maciza (roble, haya), tapizado, latón cepillado; algún detalle. |
| **P · Premium** | ×3,5-4,5 | 75-95 | 3-6 | 500 días | Nogal, mármol, terciopelo, latón pulido, cristal; molduras, mantel. |

Los efectos de una gama superior **no sustituyen** a la decoración: una mesa premium rodeada de
nada sigue estando en un sitio sin ambiente.

### 3.3 Efectos (qué mide cada número)

| Efecto | Rango | Qué hace | Dónde se nota |
|---|---|---|---|
| **Ambiente** (Amb) | −5 … +12 por pieza | Lo bonito que es lo que hay alrededor. | Mesas y asientos dentro de su **radio**. |
| **Radio** (R) | 1-5 casillas | Hasta dónde llega el ambiente (y la luz o la absorción). | — |
| **Comodidad** (Com) | 0-100 | Lo a gusto que se está sentado. | Solo quien se sienta en ese asiento. |
| **Luz** (Luz) | 0-60 | Cuánto ilumina. | Casillas en su radio; importa de noche. |
| **Absorción** (Abs) | 0-10 | Cuánto ruido se come (cortinas, sofás, plantas grandes, alfombras). | Ruido en su radio y quejas de vecinos. |
| **Limpieza** (Lim) | −3 … +6 | Cuánto ensucia o limpia. | Limpieza del local o de la cocina. |
| **Temperatura** (Cal/Frí) | 0-20 | Calor o frío que aporta. | Comodidad en invierno/verano en su radio. |
| **Velocidad** (Vel) | % | Lo que acelera un proceso (cocinar, servir, cobrar). | Personal que lo usa. |
| **Capacidad** (Cap) | n | Platos a la vez, plazas, kilos de despensa… | El proceso al que sirve. |
| **Consumo** (Kw) | € / día | Electricidad o gas. | Gastos fijos del día. |

### 3.4 Cómo se calculan (fórmulas propuestas)

**Ambiente de una mesa** (sustituye al ambiente global):

```
amb_mesa = base_zona                       # suelo + paredes + ventanas de esa habitación o zona
         + Σ  amb_i · caída(d_i, R_i) · repetición(n_i)
         + coherencia_estilo
         − molestias                       # puerta del baño, cocina a la vista, papelera, etc.

caída(d, R)     = 1                 si d ≤ R/2
                = 1 − (d − R/2)/(R/2)  si R/2 < d ≤ R
                = 0                 si d > R
repetición(n)   = 1, 0,6, 0,35, 0,2, 0,1, 0…   para la 1.ª, 2.ª, 3.ª… pieza **igual** en el radio
coherencia      = +8  si ≥ 60 % de las piezas del radio son de la misma colección
                  +4  si ≥ 40 %
                  −4  si hay 4 colecciones distintas o más
amb_mesa se limita a 0-100.
```

- La distancia `d` es la de casillas en diagonal (Chebyshev), desde el centro de la mesa.
- `molestias`: la puerta de los baños a ≤ 2 casillas (−6), el pase o la cocina sin paredes a
  ≤ 2 (−4), una papelera a ≤ 1 (−3), la puerta de la calle a ≤ 1 en invierno (−5, corriente).
- El ambiente que ve el cliente pasa a ser el de **su mesa**; el valor del local completo (la
  media de las mesas) se sigue mostrando en el ordenador.

**Comodidad**: la de la silla en la que se sienta cada cliente. Propuesta de uso:
- Paciencia: `paciencia × (0,85 + comodidad/400)` → de ×0,85 (0) a ×1,10 (100).
- Satisfacción: el componente «ambiente» pasa a ser `0,7 · amb_mesa + 0,3 · comodidad`.
  Más adelante se puede separar con su propio peso (y quitar 0,05 a comida y a tiempo).
- Sobremesa: con comodidad ≥ 75 piden postre o café con un 15 % más de probabilidad.

**Luz** (fase posterior): de 20:00 al cierre, una mesa con menos de 30 de luz pierde 10 de
ambiente; con 30-60 está bien; con más de 80, los perfiles «romántico/tranquilo» pierden 5.
De día las ventanas en un radio de 4 aportan 50.

**Ruido** (enlaza con las quejas de los vecinos que ya existen): el ruido de una zona es la
gente que hay (los ruidosos ×1,8) más la música, menos la absorción de lo que haya en el radio.
Afecta a la comodidad de las mesas cercanas y al ruido que llega a la calle en la hora de
silencio.

**Temperatura** (fase posterior, usa las estaciones que ya tiene el calendario): invierno
−15 de comodidad sin calefacción en un radio de 3; verano −15 sin aire acondicionado o ventilador.

### 3.5 Desgaste, suciedad y averías

- Cada mueble tiene **estado** 100 % → 0 %. Baja con el uso (una silla, cada vez que alguien
  se sienta; un fogón, por plato) y un poco cada día.
- **< 50 %**: se ve gastado (el color se apaga un 15 %, aparece una mancha) y pierde la mitad
  de su ambiente.
- **< 20 %**: los equipos pueden **averiarse** (probabilidad diaria según `averia`); un equipo
  averiado no funciona hasta que se repara (`reparacion` €, tarda horas o un día). Las sillas
  rotas no se pueden usar.
- **Reparar** desde el ordenador o tocando el mueble: vuelve a 100 % por un 25-40 % de su
  precio. Futuro rol de personal: **mantenimiento**.
- **Plantas**: en lugar de desgaste, necesitan **riego** cada 3-4 días (el personal de
  limpieza o el gestor). Secas, restan ambiente (−2) en vez de sumar.

### 3.6 Colocación y uso

El montaje de sala debe facilitar el paso de los clientes, también de quienes necesitan
más espacio. Es uno de los criterios profesionales para distribuir mesas y aparadores del
[Real Decreto 100/2019, apartado CR1.3 de puesta a punto del servicio](https://www.boe.es/diario_boe/txt.php?id=BOE-A-2019-3992).
En el juego lo representamos comprobando los recorridos desde la entrada y el espacio de trabajo.

**Reglas actuales**

- En la sala, la terraza y el suelo del local sin zona asignada caben mesas, barra, perchero,
  cafetera, asientos de espera, estaciones de camareros y aparadores. En una zona libre, un
  perchero puede dar nombre de ropero al espacio. Si también hay barra, prevalece la barra.
  Se pueden añadir mesas en ambos casos.
- Los sanitarios, el escritorio, la estantería de despensa y el equipo de cocina conservan su
  zona propia. El primer mueble de este tipo puede dar uso a una habitación libre compatible.
  La cafetera se admite también en la cocina. Por sí sola conserva el uso del comedor.
- Deja sitio para las sillas y el frente de trabajo. El perchero, la cafetera de sala y los
  aparadores se usan desde una zona de clientes, sin bloquear puertas ni puestos de cocina.
  Se comprueba que se llega a las mesas, los asientos, los objetos y los puestos de servicio.
- **Encajar** busca la posición válida más cercana y prueba los cuatro giros. Al mover una
  pieza se libera su propia huella para la comprobación. Tras comprarla solo se propone otra
  copia si cabe cerca y alcanza el presupuesto.
- Una lámpara puede colgar sobre una mesa o la entrada y una campana sobre el puesto de
  cocina. El suelo sigue disponible. Al mover una pieza elevada, se puede arrastrar desde
  el propio modelo o desde su casilla en el suelo. Cada tramo de pared admite un adorno.

**Propuestas para futuras versiones**
- **Encimera** (`colocacion: "encimera"`): objetos pequeños que van **encima** de un mueble con
  superficie (barra, mesa de acero, aparador): cafetera, caja registradora, vitrina, botellero.
  No ocupan casilla; cada superficie tiene huecos (1 por casilla).
- **Pegado a pared** (`contra_pared: true`): estanterías, aparadores, chimenea, piano. Solo se
  pueden poner con la espalda contra una pared (en el borde de su casilla, como en los Sims).
- **Exterior** (`colocacion: "exterior"`): terraza, solo en la acera y con licencia de terraza.

---

## 4. Catálogo por familias

Cada familia indica su **papel en el juego**, sus **reglas** y la **lista de piezas**. Debajo
de cada tabla, la ficha de modelo de las piezas, con piezas geométricas simples (como el resto
del juego) y medidas en la escala del juego.

### 4.1 Mesas y asientos del comedor

**Papel**: dan plazas (ingresos) y comodidad. Son el mueble más comprado y el que más se ve.

**Reglas**
- Una mesa se compra **con sus sillas** (kit), como ahora. En la ficha se elige la variante de
  color y, en las de gama E y P, el **modelo de silla** (tabla 4.1.2).
- Los asientos de cada plaza están en las casillas de alrededor (2 plazas: izquierda y
  derecha; 4 plazas: los cuatro lados). Mesas de 6 ocupan 2 casillas de tablero.
- Mesa redonda y cuadrada se diferencian en el aspecto y un +1 de ambiente para la redonda
  (se ve más acogedora), no en la plaza.

#### 4.1.1 Mesas

| Estado | id | Nombre | Gama | Plazas | Huella | Precio | Efectos |
|---|---|---|---|---|---|---|---|
| ✅🔁 | `mesa_2` | Mesa de pino de 2 | B | 2 | 1 | 180 | Com 45 |
| ✅🔁 | `mesa_4` | Mesa de pino de 4 | B | 4 | 1 | 260 | Com 45 |
| 🆕 | `mesa_2_bistro` | Mesa bistró de 2 | E | 2 | 1 | 340 | Amb 1 R1 · Com 60 |
| 🆕 | `mesa_4_roble` | Mesa de roble de 4 | E | 4 | 1 | 480 | Amb 1 R1 · Com 62 |
| 🆕 | `mesa_4_redonda` | Mesa redonda de 4 | E | 4 | 1 | 520 | Amb 2 R1 · Com 62 |
| 🆕 | `mesa_6` | Mesa larga de 6 | E | 6 | 2 | 760 | Amb 1 R1 · Com 60 |
| ✅🔁 | `mesa_2_elegante` | Mesa con mantel de 2 | P | 2 | 1 | 420 → 620 | Amb 3 R2 · Com 80 |
| ✅🔁 | `mesa_4_elegante` | Mesa con mantel de 4 | P | 4 | 1 | 600 → 900 | Amb 4 R2 · Com 80 |
| 🆕 | `mesa_4_marmol` | Mesa de mármol de 4 | P | 4 | 1 | 980 | Amb 4 R2 · Com 82 |
| 🆕 | `reservado_4` | Reservado (banco corrido en U) | E | 4 | 3×2 | 1.150 | Amb 3 R2 · Com 78 · Abs 3 |
| 🆕 | `mesa_alta_2` | Mesa alta con taburetes | B | 2 | 1 | 220 | Com 35 · solo comidas rápidas (+10 % rotación) |
| 🆕 | `mesa_infantil` | Rincón infantil (mesita y 2 sillitas) | E | 2 niños | 1 | 300 | Familias: +15 satisfacción si hay niños |

Notas de diseño:
- Subir el precio de las elegantes es necesario para que quepa la gama E entre medias.
- La **mesa alta** encaja con estudiantes y oficinistas (comen rápido); la usan grupos de 1-2.
- El **reservado** es la mesa «premium» de comodidad y ruido: muy valorada por parejas,
  ejecutivos y jubilados.
- La **mesa infantil** solo la usan los niños de grupos familiares (ya hay niños en la
  simulación): se sientan allí mientras los adultos comen, más paciencia del grupo.

**Fichas de modelo**

- **`mesa_2` / `mesa_4` · pino** — tablero cuadrado 0,76 × 0,76 × 0,04 a 0,43 de alto, borde
  0,02 más oscuro; **cuatro patas** cuadradas 0,05 × 0,40 en las esquinas (hoy tiene pie
  central: el pie central pasa a ser de las E). Sillas: asiento 0,36 × 0,36 × 0,04 a 0,15,
  respaldo de **tres listones verticales** 0,04 × 0,36. Colores: madera `e2bc88`, borde
  `c9955e`. Variantes: *natural* (`e2bc88`), *blanca* (`f1ede4` con patas `e2bc88`),
  *negra* (`3a3632` con asiento `c9955e`).
- **`mesa_2_bistro`** — tablero **redondo** r 0,36 × 0,03 a 0,44, canto de latón 0,01; pie
  central de hierro: base de disco r 0,2 + columna r 0,035 + cruceta. Sillas de **rejilla**:
  asiento circular r 0,19 de mimbre `d8b67a` con aro de madera curvada `6e4628`, respaldo en
  arco (toroide medio) con rejilla. Variantes: *café de París* (mimbre `d8b67a`, metal
  `2f3236`), *menta* (metal `8fc1b5`), *roja* (metal `b5443b`).
- **`mesa_4_roble`** — tablero 0,8 × 0,8 × 0,05 de roble `b07a4a` con 2 vetas (bandas 0,005
  más oscuras); **pie central** de hierro (como el actual). Sillas tapizadas: asiento con cojín
  0,36 × 0,07, respaldo macizo 0,32 × 0,30 curvado (dos cajas giradas ±8°). Variantes de tela:
  *verde botella* `2f6b5e`, *mostaza* `d9a441`, *terracota* `c46a3c`, *azul petróleo* `2e5e74`.
- **`mesa_4_redonda`** — tablero redondo r 0,42 × 0,05; pie de **trípode** de madera (tres
  patas inclinadas 12°). Sillas «de bistró curvada» (tabla 4.1.2). Variantes de madera:
  *roble* `b07a4a`, *nogal* `6e4628`, *blanca* `f1ede4`.
- **`mesa_6`** — tablero 1,6 × 0,8 sobre dos casillas, **dos caballetes** de madera en X;
  sillas en los lados largos (2 + 2) y una en cada cabecera. Variantes como la de roble.
- **`mesa_2_elegante` / `mesa_4_elegante`** — como hoy: **mantel** blanco que cae 0,2,
  vela encendida en candelero de latón, florero. Sillas de terciopelo con patas de latón.
  Variantes de terciopelo: *verde* `2f6b5e`, *burdeos* `7a2e3a`, *azul noche* `27345c`,
  *rosa empolvado* `d9a3a6`.
- **`mesa_4_marmol`** — tablero de **mármol** blanco `f2f0eb` con vetas grises `c9c6c0`
  (textura procedural 64 px), canto biselado; pie de latón dorado `c9a15a` en cono invertido;
  sillas de terciopelo con respaldo en concha (5 gajos). Variantes de mármol: *Carrara*
  (blanco), *negro Marquina* `2b2b2e` con vetas `e8e4dc`, *verde* `3d5c4a`.
- **`reservado_4`** — banco en U tapizado en 3 lados de una mesa rectangular 1,0 × 0,7:
  asientos 0,4 de fondo a 0,16, respaldo alto 0,55 con **capitoné** (cuadrícula de botones
  esferas r 0,015), estructura de madera oscura `6e4628`. Ocupa 3 de ancho × 2 de fondo; se
  apoya contra una pared. Variantes: *cuero coñac* `8a4b2a`, *verde* `2f6b5e`, *rojo diner*
  `b5443b` (colección Retro).
- **`mesa_alta_2`** — tablero 0,6 × 0,6 a 0,68, columna de acero, reposapiés en aro r 0,2 a
  0,18; taburetes altos con asiento r 0,17 a 0,42. Variantes: *industrial* (acero `5b6168`,
  madera `8a5a35`), *blanca* (`f1ede4`).
- **`mesa_infantil`** — mesita 0,5 × 0,5 a 0,26 con **esquinas redondeadas** y sillitas a
  0,1; colores primarios: tablero `ffd166`, sillas `ef476f` y `118ab2`, ceras sobre la mesa
  (cilindros finos de colores).

#### 4.1.2 Modelos de silla (para los kits de gama E y P)

| id | Nombre | Com | Aspecto |
|---|---|---|---|
| `silla_listones` | De listones | 45 | Respaldo de 3 listones verticales, madera clara. (Gama B, por defecto.) |
| `silla_rejilla` | De rejilla | 58 | Asiento redondo de mimbre, respaldo en arco. Colección Bistró. |
| `silla_curvada` | Curvada | 60 | Madera curvada al vapor, respaldo en aro. Colección Bistró / Clásica. |
| `silla_tapizada` | Tapizada | 66 | Cojín y respaldo macizo tapizados. |
| `silla_metal` | De chapa | 48 | Chapa perforada con patas de varilla. Colección Industrial. |
| `silla_nordica` | Nórdica | 62 | Asiento de carcasa (caja con bordes redondeados) y 4 patas de madera abiertas. |
| `silla_terciopelo` | De terciopelo | 80 | Respaldo en concha, patas de latón. Premium. |
| `butaca` | Butaca | 88 | Brazos, respaldo envolvente. Solo con mesas de 2 (gama P). |

Cambiar de silla cambia la comodidad del kit (y su precio en ±20 %).

#### 4.1.3 Asientos sueltos y de espera

| Estado | id | Nombre | Gama | Huella | Precio | Efectos |
|---|---|---|---|---|---|---|
| ✅ | `sofa` | Sofá de espera | E | 2 | 380 | Amb 3 R2 · 2 plazas de espera |
| ✅ | `banco_espera` | Banco de espera | B | 2 | 150 | 2 plazas de espera |
| ✅ | `sillon_lectura` | Sillón orejero | P | 1 | 420 | Amb 3 R2 · 1 plaza de espera |

Los grupos de la cola que caben esperan sentados y tienen un 50 % más de paciencia.
Estas plazas sirven para esperar. Para comer hace falta una mesa o un taburete de barra.

### 4.2 Recepción y entrada

El **perchero** (`perchero`, 90 €) funciona por sí solo en la sala o en un ropero. Si el grupo
trae abrigos, una persona los deja antes de sentarse y vuelve al mismo punto para recogerlos
al salir. Mientras esté en uso, el perchero queda bloqueado para moverlo o venderlo.
Las siguientes piezas son propuestas para ampliar la recepción.

| Estado | id | Nombre | Gama | Huella | Precio | Efectos |
|---|---|---|---|---|---|---|
| 🆕 | `atril_recepcion` | Atril de recepción | B | 1 | 240 | **Puesto del acomodador**: −20 % tiempo de acomodar; la cola se ordena junto a él |
| 🆕 | `mostrador_recepcion` | Mostrador de recepción | P | 2 | 950 | Igual que el atril, −30 %, Amb 3 R2, hueco de encimera |
| 🆕 | `paraguero` | Paragüero | B | 1 | 45 | Días de lluvia: −50 % de suciedad en la entrada |
| 🆕 | `pizarra_menu` | Pizarra de menú del día | B | 1 (acera) | 80 | +5 % de gente de paso que entra (visibilidad) |
| 🆕 | `felpudo` | Felpudo con logo | B | suelo | 40 | −20 % de manchas cerca de la puerta |

Fichas:
- **`atril_recepcion`** — pie en columna 0,3 × 0,3 × 0,6 de madera `8a5a35`, tablero inclinado
  20° de 0,4 × 0,3 con libro de reservas abierto (caja blanca fina) y lamparita de latón.
  Variantes: *nogal*, *negro mate* `2f3236`, *blanco* `f1ede4`.
- **`mostrador_recepcion`** — mueble 1,8 × 0,5 × 0,62 con frente de **listones verticales**
  (como la barra actual) y encimera de mármol; maceta con orquídea y campanilla de latón.
- **`paraguero`** — cilindro r 0,12 × 0,4 de cerámica `c46a3c`, con 2 paraguas (cono cerrado
  + mango en J) en `27345c` y `ffd166`.
- **`pizarra_menu`** — caballete en A 0,5 × 0,8: dos tablas negras `2a2d34` con marco de madera
  y «letras» de tiza (rayas blancas finas). Se coloca en la acera junto a la puerta.
- **`felpudo`** — calca en el suelo 1,0 × 0,6 de fibra de coco `b98b54` con un borde.

### 4.3 Barra de bar

Con carta de bar hace falta un mostrador, un puesto accesible a su lado para servir
y alguna plaza de consumo. Hay tres distribuciones posibles.

| Distribución | Cómo funciona |
|---|---|
| Solo barra | Coloca al menos un taburete pegado a un lado del mostrador, sin pared en medio. Allí se pide, se come, se bebe y se paga. Los grupos necesitan plazas contiguas. |
| Barra y mesas | El personal prepara en la barra y atiende en las mesas. Se puede abrir sin taburetes. |
| Barra, mesas y taburetes | Quien viene solo prefiere la barra. Los grupos buscan primero mesa y pueden sentarse juntos al mostrador si hay sitio. |

Una carta de bebidas y tapas de barra permite trabajar sin cocina completa ni despensa.
Cada tramo amplía el almacenamiento de bebidas y tapas. La vitrina refleja las existencias
durante el servicio. Añade el fogoncillo para elaborar tapas calientes. En un restaurante
la barra también permite tomar algo mientras se espera mesa.

El mostrador, los taburetes y el fogoncillo se pueden colocar directamente en la sala,
en la terraza o en una zona sin marcar. La plantilla **Barra de bar** es opcional.
La cafetera actual ocupa una casilla y es opcional. Los accesorios de encimera y el
botellero de pared figuran como propuestas en la tabla.

| Estado | id | Nombre | Gama | Huella | Precio | Efectos |
|---|---|---|---|---|---|---|
| ✅ | `barra_bar` | Módulo de barra recto | B | 1 | 260 | Nevera de 18 l, armario de 12 kg y 6 raciones más en la vitrina |
| ✅ | `fogoncillo_bar` | Fogoncillo de barra | B | 1 | 280 | Un puesto para tortilla, bravas y croquetas. Necesita una casilla libre delante |
| 🆕 | `barra_esquina` | Módulo de esquina | E | 1 | 300 | Gira 90° la barra |
| 🆕 | `barra_extremo` | Remate redondeado | E | 1 | 280 | Amb 1 R1 |
| ✅ | `taburete` | Taburete | B | 1 | 60 | Una plaza para comer y beber si está pegado al mostrador |
| 🆕 | `taburete_respaldo` | Taburete con respaldo | E | 1 | 120 | Com 62 |
| 🆕 | `botellero` | Botellero iluminado | E | 2 (pared) | 520 | Amb 4 R3 · Luz 15 · +10 % precio de las bebidas |
| 🆕 | `cafetera_espresso` | Cafetera de barra | E | encimera | 1.200 | Vende **cafés** (nuevo producto de margen alto); el gestor también recupera energía |
| 🆕 | `grifo_cerveza` | Tirador de cerveza | E | encimera | 650 | Vende cañas; −30 % tiempo por bebida |
| 🆕 | `vitrina_tapas` | Vitrina refrigerada | E | encimera | 780 | Vende tapas sin pasar por la cocina; Amb 1 |
| ✅ | `lavavasos` | Lavavasos | E | 1 | 540 | 12 vasos en 2 min por ciclo, con espacio de carga delante |
| 🆕 | `caja_registradora` | Caja registradora / TPV | B | encimera | 300 | −25 % tiempo de cobro en todo el local |

Fichas:
- **`barra_bar`** (actual: caja oscura con canto dorado) → frente de **listones** `8a5a35`,
  zócalo de acero cepillado, encimera de madera `c9955e` o mármol, **reposapiés** de latón
  (cilindro r 0,015 a 0,1 por el frente) y tira LED cálida bajo el canto. Variantes:
  *taberna* (madera oscura, encimera de madera), *moderna* (frente blanco `f1ede4`, encimera
  de microcemento `bdb6ab`), *diner* (frente rojo `b5443b` con banda cromada).
- **`botellero`** — mueble 1,8 × 0,35 × 1,3 contra pared con 3 baldas de cristal y fondo
  **retroiluminado** (emisión `ffd59a`); 18-24 botellas (cilindro + cuello) en verde `3f6b3a`,
  ámbar `b8742a` y transparente.
- **`cafetera_espresso`** — cuerpo cromado 0,5 × 0,35 × 0,32 con 2 grupos (cilindros con
  mango negro), manómetro (disco), 4 tazas encima; acento de color en el panel lateral:
  *rojo* `b5443b`, *crema* `efe3c8`, *negro* `2a2d34`.
- **`grifo_cerveza`** — columna en T de acero 0,1 × 0,4 con 2-3 tiradores negros y una bandeja
  rejilla abajo.
- **`vitrina_tapas`** — urna curva de cristal (media cápsula) 0,9 × 0,35 sobre base de acero
  con 6 bandejas de colores de tapa (`e2a35a`, `7fb069`, `d9534f`).
- **`caja_registradora`** — la actual de la barra de fábrica: base gris oscura y pantalla azul
  luminosa; variante *vintage* de latón con teclas redondas.

### 4.4 Cocina

**Papel**: decide **qué platos** se pueden hacer (etiquetas de equipo), **cuántos a la vez**
(puestos y capacidad) y **cuánto tardan**. Hoy funciona; se amplía en variedad y en mejora por
niveles.

**Reglas**
- Todo va en la habitación Cocina (`zona: "Cocina"`).
- **Mejora por niveles** (en vez de comprar otro aparato): un fogón nivel 1 → 2 → 3 sube su
  capacidad y velocidad pagando la diferencia. Se ve en el modelo (más fuegos, más cromado).
- Cada equipo tiene **consumo** diario y puede **averiarse** (§3.5). Una cocina con equipo
  averiado avisa y los platos que lo necesitan se tachan de la carta automáticamente.
- **Calor**: una cocina con muchos fuegos y sin campana se calienta: −10 % de velocidad del
  personal y −5 de limpieza (hace la campana necesaria, no solo decorativa).

#### 4.4.1 Calor (fuegos y hornos)

| Estado | id | Nombre | Gama | Huella | Precio | Etiquetas | Efectos |
|---|---|---|---|---|---|---|---|
| ✅🔁 | `fogon` | Fogón de 2 fuegos | B | 1 | 450 | fuego | **Puesto** de cocinero · Cap 1 · Kw 3 |
| ✅🔁 | `fogon_4` | Cocina de 4 fuegos (= fogón nivel 2) | E | 1 | 650 | fuego | Puesto · Cap 2 · Kw 5 |
| 🆕 | `fogon_6` | Cocina de 6 fuegos con horno bajo (= nivel 3) | P | 2 | 1.900 | fuego, horno | Puesto · Cap 3 · Vel 5 % · Kw 8 |
| ✅ | `horno` | Horno de convección | E | 1 | 1.100 | horno | Kw 6 |
| 🆕 | `horno_lena` | Horno de leña | P | 2 | 3.200 | horno, pizza | Amb 5 R4 si se ve desde el comedor · Cal 10 |
| ✅ | `plancha` | Plancha y parrilla | E | 1 | 850 | plancha | Kw 5 |
| ✅ | `freidora` | Freidora doble | E | 1 | 700 | freidora | Lim −2 · Vel 4 % · Kw 4 (pendiente) |
| 🆕 | `wok` | Fuego de wok | E | 1 | 900 | wok | Kw 4 |
| 🆕 | `salamandra` | Gratinador de pared | E | pared | 600 | gratinar | Vel 5 % platos gratinados |
| 🆕 | `parrilla_carbon` | Parrilla de carbón | P | 1 | 1.400 | brasa | +5 calidad en carnes · Cal 8 · Lim −2 |

Las etiquetas nuevas (`pizza`, `freidora`, `wok`, `gratinar`, `brasa`) habilitan **recetas
nuevas** y los tipos de cocina del GDD (italiana, asiática, hamburguesería, asador).

#### 4.4.2 Frío

| Estado | id | Nombre | Gama | Huella | Precio | Etiquetas | Efectos |
|---|---|---|---|---|---|---|---|
| ✅ | `nevera_bajo` | Nevera bajo encimera | B | 1 | 750 | nevera | Encimera encima · Cap 15 frescos y 8 platos hechos · conserva +2 días los frescos · Kw 2 (pendiente) |
| ✅ | `nevera` | Nevera industrial (armario) | E | 1 | 1.400 | nevera | Kw 4 · Cap 40 frescos y 24 platos hechos · conserva +2 días los frescos |
| 🆕 | `congelador` | Arcón congelador | E | 1 | 900 | congelado | Los congelados no caducan · Kw 3 |
| 🆕 | `abatidor` | Abatidor de temperatura | P | 1 | 2.400 | — | Vel 10 % en postres fríos · Lim +1 |
| 🆕 | `maquina_hielo` | Máquina de hielo | B | 1 | 500 | hielo | Bebidas frías +5 satisfacción en verano |

#### 4.4.3 Preparación, lavado y extracción

| Estado | id | Nombre | Gama | Huella | Precio | Efectos |
|---|---|---|---|---|---|---|
| ✅ | `mesa_acero` | Mesa de trabajo | B | 1 | 380 | Vel 5 % |
| ✅ | `mesa_acero_balda` | Mesa con balda y tabla | E | 1 | 520 | Vel 7 % |
| ✅ | `estanteria_cocina` | Estantería de cocina | B | 1 | 160 | Vel 2 % (lo previsto, +20 % de despensa si no hay una grande, queda pendiente) |
| ✅ | `fregadero` | Fregadero industrial | B | 1 | 300 | Lim +2 |
| ✅ | `lavavajillas` | Lavavajillas | E | 1 | 950 | Lim +4 · hasta 16 piezas en 2,5 min |
| ✅ | `lavavajillas_capota` | Lavavajillas de capota | P | 1 | 2.100 | Lim +6 · Vel 3 % · hasta 24 piezas en 1 min |
| ✅ | `campana` | Campana extractora | E | techo | 700 | Lim +3 · quita el calor de 4 fuegos |
| 🆕 | `campana_mural` | Campana mural grande | P | techo, 2 | 1.300 | Lim +5 · quita el calor de 8 fuegos |
| ✅ | `pase` | Mostrador de pase | B | 1 | 320 | Pase de platos |
| ✅ | `pase_caliente` | Pase con lámparas de calor | E | 1 | 650 | Los platos esperan 50 % más sin enfriarse |
| ✅ | `cafetera` | Cafetera | E | 1 | 160 | Café del gestor (energía). Admite cocina, barra y sala. |
| ✅ | `cubo_reciclaje` | Cubos de reciclaje | B | 1 | 60 | Lim +1 · necesario en inspecciones (barrios con normativa) |

**Cómo está hecha la línea** (`kitchen_models.gd`): todos los aparatos tienen la encimera a la
misma altura (`KitchenModels.TOP`, 0,88 m; el pase, 0,91) con su peto, así que en fila forman una
sola encimera. Los de chapa se eligen en cinco acabados (acero, crema, verde salvia, rojo cereza y
azul noche; ranura `cuerpo` de las variantes). Los modelos van **limpios y apagados**: lo que se
cuece, la lumbre y los platos del pase los pone `kitchen_view.gd` según lo que se cocina de verdad.

Fichas de la cocina (estilo común: **acero inoxidable** `c7ccd1`, partes negras `3d4248`,
tiradores `b0bec5`, fuegos `e2553b` luminosos):
- **`fogon_6`** — caja 1,84 × 0,92 × 0,78 en dos casillas, 6 fuegos en 2 filas, puerta de
  horno con ventana oscura en el frente, 3 ollas de distintos tamaños; campana integrada
  opcional.
- **`horno_lena`** — cúpula de ladrillo (media esfera r 0,7 con anillos `b5654a`/`8f4a35`) sobre
  base de obra 1,6 × 1,0 × 0,6; boca en arco con **brasa luminosa** (emisión `ff7a3a`) y luz
  puntual naranja; pila de leña al lado (cilindros `8a5a35`). Variantes de acabado: *ladrillo*,
  *azulejo negro* `2a2d34`, *cobre* `b87333`.
- **`freidora`** — caja 0,92 × 0,92 × 0,8 con 2 cubetas de aceite (`d8a43a`, brillo alto) y 2
  cestas de rejilla.
- **`wok`** — fogón con aro grande y un wok (media esfera r 0,25) negro con asa de madera.
- **`salamandra`** — caja colgada en la pared 0,7 × 0,35 × 0,3 con resistencias rojas.
- **`parrilla_carbon`** — caja con rejilla de barras, brasas (esferas pequeñas emisivas) y
  chimenea.
- **`nevera_bajo`** — caja 0,92 × 0,7 × 0,6 con 2 puertas y tiradores largos; deja usar la
  encimera.
- **`congelador`** — arcón 0,92 × 0,7 × 0,55 blanco `e9ecef` con tapa y luz verde.
- **`abatidor`** — armario 0,9 × 0,8 × 1,4 con panel digital (emisión `81d4fa`).
- **`maquina_hielo`** — caja 0,6 × 0,6 × 0,9 con puerta abatible y cubitos visibles.
- **`pase_caliente`** — pase actual + 2 lámparas de **infrarrojos** (emisión `ff5a3a`) colgando.
- **`cubo_reciclaje`** — 3 cubos 0,25 × 0,25 × 0,4 en amarillo `ffd166`, azul `3a86c8` y
  verde `5d9e4f` con tapa.

### 4.5 Despensa y almacén

**Papel**: hace falta para abrir y tiene **capacidad** en kg o litros (GDD 5.5): cada casilla
de almacén suma 8 y los muebles, lo que dice la tabla. Falta que cada tipo de almacenaje cuide
la mercancía a su manera.

| Estado | id | Nombre | Gama | Huella | Precio | Efectos |
|---|---|---|---|---|---|---|
| ✅ | `estanteria_despensa` | Estantería metálica | B | 1 | 180 | Cap 60 kg de secos y bebidas |
| 🆕 | `estanteria_madera` | Estantería de madera con cajones | E | 1 | 320 | Cap 80 · los secos duran +3 días |
| 🆕 | `armario_frio` | Armario frigorífico de despensa | E | 1 | 1.300 | Cap 40 frescos · Kw 3 |
| 🆕 | `camara_frigorifica` | Cámara frigorífica (habitación) | P | 2×2 mín. | 4.500 | Cap 200 frescos · Kw 8 |
| 🆕 | `palet_bebidas` | Palé de bebidas | B | 1 | 90 | Cap 80 bebidas |
| 🆕 | `bascula` | Báscula de pesar | B | encimera | 120 | Pedidos −3 % (se controla lo que llega) |

Si se pide más de lo que cabe, lo que sobra se tira al cerrar (se pierde dinero): así la despensa
tiene tamaño importante y no es un trámite.

Fichas: **`estanteria_despensa`** como la actual (4 baldas, cajas, sacos y botes);
**`estanteria_madera`** igual con madera `b07a4a`, cajones con tirador y cestas de mimbre;
**`camara_frigorifica`** como habitación con puerta gruesa de acero, tira de lamas de PVC
(cajas finas translúcidas) y escarcha en las esquinas; **`palet_bebidas`** palé de listones con
cajas de botellas apiladas (rojo `b5443b`, verde `3f6b3a`).

### 4.6 Baños

**Papel**: hoy existen (inodoro y lavabo obligatorios). Se amplían en comodidad, limpieza y
detalles que valoran ciertos perfiles (familias, sibaritas).

| Estado | id | Nombre | Gama | Huella | Precio | Efectos |
|---|---|---|---|---|---|---|
| ✅🔁 | `inodoro` | Inodoro | B | 1 | 220 | 1 puesto |
| 🆕 | `inodoro_suspendido` | Inodoro suspendido | P | 1 | 520 | 1 puesto · Lim +1 · Amb 1 |
| ✅ | `cabina` | Cabina con inodoro | B | 1 | 340 | 1 puesto con puerta y pestillo; se entra por delante |
| ✅ | `urinario` | Urinario | B | pared | 180 | 1 puesto, más rápido; solo en baños de hombres |
| ✅ | `cartel_mujeres`, `cartel_hombres` | Carteles | B | pared | 25 | Dicen para quién es el baño (sin cartel, mixto) |
| ✅🔁 | `lavabo` | Lavabo de pie | B | 1 | 160 | Obligatorio |
| 🆕 | `lavabo_encimera` | Lavabo doble de encimera | P | 2 | 680 | Amb 2 · 2 a la vez |
| 🆕 | `secamanos` | Secamanos | B | pared | 110 | Lim +1 |
| 🆕 | `cambiador` | Cambiador de bebés | E | pared | 240 | Familias con bebé +10 satisfacción |
| 🆕 | `mampara` | Mampara divisoria | B | tabique fino | 90 | Separa puestos (no ocupa casilla): +5 comodidad de baño |
| 🆕 | `ambientador` | Ambientador automático | B | pared | 35 | La suciedad del baño resta un 30 % menos |

Fichas: **`inodoro_suspendido`** sin pie, cisterna empotrada (placa blanca en la pared con
pulsador `b0bec5`); **`lavabo_encimera`** encimera de madera `8a5a35` 1,6 × 0,45 con 2 senos
ovalados y espejo largo retroiluminado; **`urinario`** pieza ovalada en la pared con separador;
**`cambiador`** tabla abatible blanca con cinturón `8fc1b5` y dibujo de osito (círculos).

### 4.7 Despacho y zonas de personal

El ordenador abre la gestión y requiere un despacho. La silla forma parte del escritorio.
Cuando hay varios ordenadores o cafeteras, el gestor acude al que se ha tocado. El mueble
elegido queda reservado durante el trayecto y el uso. La sala de personal es una propuesta.

| Estado | id | Nombre | Gama | Huella | Precio | Efectos |
|---|---|---|---|---|---|---|
| ✅ | `ordenador` | Escritorio con ordenador | B | 1 + silla | 700 | Obligatorio en despacho |
| 🆕 | `ordenador_portatil` | Mesa con portátil | B | 1 | 380 | Obligatorio · gestión normal |
| 🆕 | `ordenador_doble` | Puesto con dos pantallas | P | 2 | 1.400 | Las pantallas del ordenador se abren sin tener que ir (el gestor trabaja 25 % más rápido) |
| 🆕 | `archivador` | Archivador | B | 1 | 120 | Inspecciones: −1 problema de papeles |
| 🆕 | `caja_fuerte` | Caja fuerte | E | 1 | 480 | Sin ella, pequeña probabilidad de robo de caja por la noche |
| 🆕 | `taquillas` | Taquillas del personal | B | 1 | 260 | **Sala de personal**: +5 ánimo del personal |
| 🆕 | `sofa_descanso` | Sofá de descanso | E | 2 | 450 | Sala de personal: los empleados recuperan energía en las pausas |
| 🆕 | `microondas_personal` | Microondas y nevera pequeña | B | 1 | 200 | Sala de personal: comida del personal (+3 ánimo) |
| 🆕 | `tablon_turnos` | Tablón de turnos | B | pared | 50 | −10 % retrasos/ausencias |

Fichas: **`ordenador_portatil`** mesa ligera de patas de varilla con portátil abierto
(dos cajas finas, pantalla luminosa); **`ordenador_doble`** escritorio en L de 2 casillas con 2
monitores, lámpara de flexo y silla ergonómica de malla `3b4a63`; **`taquillas`** bloque de 3
taquillas metálicas `8fa9bf` con rejillas y candados; **`caja_fuerte`** cubo gris `5b6168`
con rueda de combinación y bisagras.

### 4.8 Plantas

**Papel**: el ambiente más barato, con mantenimiento (riego). También **separan ambientes**
y absorben algo de ruido.

| Estado | id | Nombre | Gama | Huella | Precio | Efectos |
|---|---|---|---|---|---|---|
| ✅🔁 | `planta_pequena` | Planta en maceta | B | 1 | 35 | Amb 2 R1 |
| 🆕 | `cactus_trio` | Tres cactus | B | encimera/1 | 25 | Amb 1 R1 · no necesita riego |
| 🆕 | `monstera` | Costilla de Adán | E | 1 | 110 | Amb 3 R2 · Abs 1 |
| ✅🔁 | `ficus` | Árbol en jardinera | E | 1 | 90 | Amb 4 R2 · Abs 1 |
| 🆕 | `olivo` | Olivo en maceta | P | 1 | 260 | Amb 5 R3 · Abs 1 · Mediterránea |
| 🆕 | `bambu` | Bambú | E | 1 | 140 | Amb 3 R2 · Japonesa |
| 🆕 | `bonsai` | Bonsái en pedestal | P | 1 | 380 | Amb 5 R2 · Japonesa · riego diario |
| ✅🔁 | `macetero` | Jardinera divisoria | E | 2 | 140 | Amb 4 R2 · Abs 2 · separa zonas (cuenta como pared para la luz y el ruido) |
| 🆕 | `jardin_vertical` | Jardín vertical | P | pared 2 | 650 | Amb 7 R3 · Abs 3 · riego automático |
| ✅ | `estante_plantas` / `planta_colgante` | (adornos de pared) | B | pared | 55 / 45 | Amb 2 R2 |

Fichas (estilo común: hojas como esferas aplastadas en 3 verdes `5d9e4f`, `3f7d3f`,
`8cc063`; macetas con borde y tierra `5b3d26`):
- **`cactus_trio`** — 3 macetas pequeñas de terracota `c46a3c` con cactus de 1, 2 y 3 brazos
  (cilindros redondeados `4f8a4b`) y una flor rosa `f28b9b`.
- **`monstera`** — maceta de cerámica blanca r 0,18; 7 hojas grandes (esferas muy
  aplastadas 0,32 × 0,02 × 0,28 inclinadas) con 2-3 «agujeros» (discos del color del suelo no:
  mejor, hojas en dos mitades separadas por un hueco).
- **`olivo`** — macetón de terracota r 0,28; tronco retorcido (3 cilindros con giros); copa de
  esferas pequeñas verde grisáceo `8a9a6b`; 6 aceitunas `3f3a2a`.
- **`bambu`** — jardinera rectangular gris `8e979f`; 7 cañas (cilindros r 0,02 con nudos)
  de 0,9-1,3 y hojas finas.
- **`bonsai`** — pedestal de madera oscura 0,3 × 0,3 × 0,5; bandeja de cerámica azul `2e5e74`;
  tronco inclinado y 3 nubes de hojas.
- **`jardin_vertical`** — panel de pared 2,0 × 1,2 con 30-40 esferas de 3 verdes y flores.

**Plantas marchitas**: color de hojas pasa a `a69a5b` y se inclinan 15°.

### 4.9 Iluminación

**Papel**: ambiente y, en la fase de luz, **iluminar las mesas de noche**. La temperatura de
color (cálida/neutra) cambia cómo se ve el local.

| Estado | id | Nombre | Gama | Coloc. | Precio | Efectos |
|---|---|---|---|---|---|---|
| ✅ | `farolillo` | Farolillo en mesita | B | suelo | 70 | Amb 2 R1 · Luz 20 R1 |
| 🆕 | `vela_mesa` | Velas de mesa | B | sobre mesa | 15 | Amb 1 (esa mesa) · Luz 10 · solo de noche |
| ✅ | `lampara_pie` | Lámpara de pie | E | suelo | 120 | Amb 3 R2 · Luz 35 R2 |
| 🆕 | `lampara_arco` | Lámpara de arco | P | suelo | 340 | Amb 4 R2 · Luz 40 R2 (llega sobre una mesa) |
| ✅🔁 | `colgante` | Colgante de campana | E | techo | 95 | Amb 3 R1 · Luz 45 R1 |
| 🆕 | `colgante_globo` | Colgante de globo opal | E | techo | 110 | Amb 3 R2 · Luz 40 R2 |
| 🆕 | `colgante_mimbre` | Colgante de mimbre | E | techo | 120 | Amb 3 R1 · Luz 35 · Mediterránea |
| 🆕 | `colgante_edison` | Bombillas Edison | E | techo | 130 | Amb 4 R2 · Luz 30 · Industrial |
| 🆕 | `arana` | Lámpara de araña | P | techo | 1.200 | Amb 8 R3 · Luz 50 R3 · Clásica |
| 🆕 | `guirnalda` | Guirnalda de bombillas | B | techo (línea) | 60 | Amb 2 R2 · Luz 15 · terraza o comedor |
| 🆕 | `focos_carril` | Focos en carril | E | techo | 220 | Luz 60 R2 · neutra (no da ambiente) |
| ✅ | `aplique` | Aplique de pared | E | pared | 65 | Amb 2 R2 · Luz 25 |
| ✅ | `neon` | Letrero de neón | E | pared | 110 | Amb 3 R3 · Luz 10 de color · Retro/Industrial |

Fichas:
- **`colgante`** (actual, campana de latón) — variantes de pantalla: *latón* `c9a15a`, *negro*
  `2f3236`, *verde esmalte* `3f6b5e`, *cobre* `b87333`.
- **`colgante_globo`** — cable negro y esfera opal r 0,16 emisiva `fff1cf`, florón dorado.
- **`colgante_mimbre`** — pantalla en cúpula hecha de **anillos** finos (toros) de mimbre
  `d8b67a`, bombilla visible.
- **`colgante_edison`** — 3 cables de longitudes distintas con bombillas en pera (esfera
  alargada) ámbar `ffb347` con filamento.
- **`arana`** — estructura dorada en 2 pisos de brazos curvos (6 + 4), velas con llama
  emisiva y lágrimas de cristal (esferas pequeñas transparentes).
- **`lampara_arco`** — base de mármol (cilindro r 0,15), arco de acero (8 segmentos en curva) y
  pantalla semiesférica a 1,1 de altura y 0,8 de vuelo.
- **`guirnalda`** — se dibuja como una línea entre dos puntos del techo (como los tabiques), con
  bombillas cada 0,3 y catenaria (curva).
- **`focos_carril`** — carril negro de 1,0 con 3 focos cilíndricos orientables.

Luz real: cada luz es una `OmniLight3D` cálida. En el móvil hay que limitar las luces
dinámicas (ver §7): por encima de 8 luces encendidas, las de menos peso se «hornean» (se
quita la luz real y se deja el brillo de la bombilla).

### 4.10 Decoración de suelo

| Estado | id | Nombre | Gama | Huella | Precio | Efectos |
|---|---|---|---|---|---|---|
| ✅🔁 | `estanteria` | Estantería con libros | E | 2 | 220 | Amb 4 R2 · Abs 1 · contra pared |
| ✅ | `acuario` | Acuario | P | 2 | 650 | Amb 8 R3 · niños +10 · Kw 1 · limpiar cada semana |
| ✅ | `biombo` | Biombo | E | 2 | 180 | Amb 2 R1 · reduce a la mitad el ruido que cruza el biombo |
| 🆕 | `alfombra` | Alfombra | E | calca 2×3 | 160 | Amb 3 R2 · Abs 2 · Lim −1 |
| 🆕 | `barril_vino` | Barril de vino | B | 1 | 120 | Amb 2 R2 · Taberna |
| ✅ | `aparador` | Aparador con vajilla | E | 2 | 450 | Amb 3 R2 · **estación de camareros** (ver 4.12) |
| 🆕 | `escultura` | Escultura en peana | P | 1 | 700 | Amb 6 R3 · Artistas +10 |
| ✅ | `chimenea` | Chimenea | P | 2 | 2.800 | Amb 8 R4 · encendido en Turno · el calor se disipa poco a poco |
| 🆕 | `piano` | Piano vertical | P | 2 | 3.500 | Amb 7 R4 · Música en vivo si hay pianista (evento) |
| ✅ | `gramola` | Gramola | P | 1 | 1.600 | Amb 5 R3 · apagada, suave o alta · ruido en sala y molestias vecinales |
| 🆕 | `carrito_postres` | Carrito de postres | E | 1 | 380 | +10 % pedidos de postre en su radio |
| 🆕 | `maquina_chicles` | Máquina de bolas | B | 1 | 90 | Niños +5 · da 1-2 € al día |

Fichas:
- **`estanteria`** (actual) — variantes: *roble*, *negra industrial* (marco de tubo `2f3236`
  con baldas de madera), *blanca*; objetos variados además de libros (jarrones, cajas).
- **`acuario`** (actual) — variantes de agua: *tropical* (peces de colores), *agua fría*
  (peces dorados y plantas `3f7d3f`), *arrecife* (corales rosas).
- **`biombo`** — 3 hojas articuladas en zigzag de 0,6 × 1,2 cada una; marco de madera y tela
  con estampado (rayas o motivo de hojas). Variantes: *japonés* (papel `f4efe6` y retícula
  negra), *mimbre*, *tela verde*.
- **`alfombra`** — calca (no ocupa casilla) con borde y dibujo procedural: *kilim* (rombos
  `c46a3c`/`efe3c8`/`2e5e74`), *persa* (`7a2e3a` con medallón), *yute* (`c2a377` liso).
- **`barril_vino`** — barril de duelas `8a5a35` con 3 aros de hierro, de pie, con una tabla
  encima y dos copas.
- **`aparador`** — mueble bajo 1,8 × 0,45 × 0,55 con 4 puertas, encima pila de platos, cesto
  de pan, jarras de agua y cubiertos en vasos.
- **`escultura`** — peana blanca 0,35 × 0,35 × 0,6 con figura abstracta (toro o esferas
  apiladas) en bronce `8c6239` o mármol.
- **`chimenea`** — obra 1,6 × 0,4 × 1,2 con repisa, boca en arco con troncos y **fuego**
  (conos emisivos `ff7a3a` y `ffd166` animados) y luz puntual naranja. Variantes: *piedra*
  `9a958c`, *ladrillo* `b5654a`, *mármol blanco*.
- **`piano`** — mueble negro brillante `1d1d22` 1,5 × 0,6 × 1,1 con teclado (franjas blancas y
  negras), banqueta y candelabro.
- **`gramola`** — arco redondeado con luces de colores en el borde (emisión que cambia de
  color), rejilla cromada y discos visibles tras un cristal.
- **`carrito_postres`** — carrito de 2 baldas con ruedas, tartas (cilindros con capas de
  colores) y campana de cristal.

### 4.11 Pared

Los adornos de pared ocupan un tramo (1 casilla de pared). Los grandes ocupan 2 tramos.

| Estado | id | Nombre | Gama | Tramos | Precio | Efectos |
|---|---|---|---|---|---|---|
| ✅ | `cuadro_paisaje` / `cuadro_abstracto` | Cuadros | E | 1 | 45 / 60 | Amb 2 R2 |
| 🆕 | `cuadro_grande` | Lienzo grande | P | 2 | 280 | Amb 5 R3 · Artistas +10 |
| ✅ | `fotos` | Fotos enmarcadas | B | 1 | 35 | Amb 1 R2 |
| 🆕 | `fotos_barrio` | Fotos antiguas del barrio | E | 1 | 90 | Amb 3 R2 · Vecinos +5 (orgullo de barrio) |
| ✅ | `espejo` | Espejo | E | 1 | 90 | Amb 2 R2 · el local parece más grande (+1 casilla de radio a la luz) |
| ✅ | `reloj` | Reloj de pared | B | 1 | 40 | Amb 1 |
| 🆕 | `platos_decorativos` | Platos de cerámica | E | 1 | 70 | Amb 2 R2 · Mediterránea |
| 🆕 | `pizarra_pared` | Pizarra con la carta | B | 1 | 60 | Platos del día +10 % de pedidos |
| 🆕 | `tele` | Televisión | E | 1 | 450 | Partidos: los días de fútbol +20 % de jóvenes trabajadores · ruido +2 · Kw 1 |
| 🆕 | `estante_vinos` | Botellero de pared | E | 1 | 160 | Amb 2 · +5 % pedidos de vino |
| 🆕 | `tapiz` | Tapiz | E | 2 | 200 | Amb 3 R2 · Abs 3 |
| 🆕 | `cortinas` | Cortinas (en ventana) | E | ventana | 120 | Abs 2 · de día −20 % luz de esa ventana |
| 🆕 | `estor` | Estor de lino | B | ventana | 70 | Verano: −10 de calor junto a la ventana |
| 🆕 | `extintor` | Extintor | B | 1 | 60 | **Inspección**: falta → problema; 1 cada 40 m² |
| 🆕 | `senal_salida` | Señal de salida | B | 1 | 30 | **Inspección**: 1 por puerta |
| 🆕 | `altavoces` | Altavoces de hilo musical | E | 1 | 180 | Música: Amb 2 R4 · ruido +1 |
| ✅ | `aplique` / `neon` / `estante_plantas` / `planta_colgante` | (ver luces y plantas) | | 1 | | |

Fichas: **`cuadro_grande`** lienzo 1,6 × 0,9 con 4-5 manchas de color (planos superpuestos
con colores de la colección); **`fotos_barrio`** 6 marcos pequeños en sepia `8a6e4b`;
**`platos_decorativos`** 5 discos blancos con borde azul `2e5e74` en composición;
**`tele`** pantalla negra 0,9 × 0,5 con imagen de color (emisión verde campo `3f8f4f`
cuando hay partido); **`tapiz`** tela colgando de una barra con flecos; **`extintor`**
cilindro rojo `d1342f` con manguera negra y soporte; **`senal_salida`** caja verde `2e9e5b`
luminosa con flecha blanca.

### 4.12 Servicio (sala)

**Papel**: muebles que cambian el **trabajo del personal de sala**, no solo el ambiente.

| Estado | id | Nombre | Gama | Huella | Precio | Efectos |
|---|---|---|---|---|---|---|
| ✅ | `estacion_camareros` | Estación de camareros | B | 1 | 280 | Los camareros esperan cerca del puesto |
| ✅ | `aparador` | (ver 4.10) | E | 2 | 450 | Como la estación de camareros y además Amb 3 |
| 🆕 | `carro_recogida` | Carro de recogida | B | 1 | 150 | −20 % tiempo de recoger mesas en R3 |
| 🆕 | `papelera` | Papelera | B | 1 | 25 | Lim +1 R3 · molestia −3 a ≤ 1 casilla de una mesa |
| 🆕 | `dispensador_agua` | Fuente de agua | B | 1 | 160 | Los que esperan aguantan más (+10 % paciencia en R3) |

### 4.13 Climatización y confort

**Papel**: enlaza con las **estaciones del año** que ya tiene el calendario.

| Estado | id | Nombre | Gama | Coloc. | Precio | Efectos |
|---|---|---|---|---|---|---|
| 🆕 | `radiador` | Radiador | B | pared | 180 | Cal 10 R3 (invierno) · Kw 2 en invierno |
| 🆕 | `estufa_pellets` | Estufa de pellets | E | suelo 1 | 900 | Cal 15 R4 · Amb 3 · Kw 2 |
| 🆕 | `split_aire` | Aire acondicionado | E | pared | 850 | Frí 15 R4 (verano) · Kw 4 en verano |
| 🆕 | `ventilador_techo` | Ventilador de techo | B | techo | 160 | Frí 6 R2 · Amb 1 · gira |
| 🆕 | `cortina_aire` | Cortina de aire en la puerta | E | puerta | 600 | Anula la corriente de la puerta (molestia de invierno) |

Fichas: **`radiador`** de columnas blanco `f1ede4` 0,8 × 0,1 × 0,5 bajo una ventana;
**`estufa_pellets`** cuerpo negro redondeado con cristal y llama; **`split_aire`** caja blanca
alargada 0,8 × 0,2 × 0,25 alta en la pared, con lamas; **`ventilador_techo`** 4 aspas de madera
y lámpara central, las aspas giran (animación barata: rotación del nodo).

### 4.14 Exterior y fachada (fase de terraza)

| Estado | id | Nombre | Gama | Precio | Efectos |
|---|---|---|---|---|---|
| 🆕 | `mesa_terraza` | Mesa de terraza (2 sillas plegables) | B | 220 | 2 plazas en la acera; solo con licencia de terraza y buen tiempo |
| 🆕 | `mesa_terraza_4` | Mesa de terraza de 4 | B | 320 | 4 plazas |
| 🆕 | `sombrilla` | Sombrilla | B | 140 | Verano +10 comodidad en R1 |
| 🆕 | `estufa_terraza` | Estufa de terraza | E | 450 | Invierno: deja usar la terraza |
| 🆕 | `jardinera_terraza` | Jardinera de terraza | E | 160 | Amb 3 R2 · delimita la terraza |
| ✅ | toldo, cartel | 4 toldos y 3 carteles (`fachada.json`) | — | 380-950 | Elegibles en Construir → Fachada; suman visibilidad (el luminoso, más) |

---

## 5. Colecciones (estilos)

Cada colección es una **paleta** y un **juego de formas** que se repite en mesas, sillas,
luces, plantas y adornos. Una pieza pertenece a una colección (o a ninguna: neutra).

| Colección | Idea | Paleta (hex) | Materiales y formas | Cocinas afines | Perfiles a los que gusta |
|---|---|---|---|---|---|
| **Taberna** | Casa de comidas de toda la vida | `6e4628` nogal, `b5654a` ladrillo, `efe3c8` crema, `2f6b3a` verde botella | Madera oscura maciza, hierro forjado, cerámica, barriles; patas torneadas | Mediterránea, asador | Jubilado, familia, turista |
| **Bistró** | Café francés, ligero y de paso | `d8b67a` mimbre, `2f3236` negro, `f4efe6` blanco roto, `b5443b` rojo | Mesas redondas, rejilla, latón fino, pizarras | Mediterránea, cafetería | Docente, joven trabajador, turista |
| **Nórdica** | Clara, sencilla y luminosa | `f1ede4` blanco, `e2bc88` haya, `9fb7a6` salvia, `3b4a63` azul gris | Madera clara, patas abiertas, textiles, plantas | Healthy, cafetería | Joven trabajador, estudiante, oficinista |
| **Industrial** | Nave reconvertida | `2f3236` hierro, `8a5a35` madera recuperada, `b5654a` ladrillo, `ffb347` ámbar | Tubo de acero, chapa, bombillas Edison, cemento | Hamburguesería, brasa | Artista, estudiante, joven trabajador |
| **Clásica** | Restaurante de mantel | `7a2e3a` burdeos, `c9a15a` latón, `f7f5ef` mantel, `1d1d22` negro piano | Terciopelo, mármol, molduras, araña, mantel | Alta cocina, francesa | Ejecutivo, sibarita, jubilado |
| **Mediterránea** | Costa, luz y cerámica | `ffffff` cal, `2e5e74` azul, `d8b67a` fibra, `8a9a6b` olivo | Cal, fibra natural, cerámica pintada, olivos | Mediterránea, marisquería | Turista, familia, docente |
| **Japonesa** | Calma y orden | `f4efe6` papel, `1d1d22` laca, `b07a4a` cedro, `5d7a4f` musgo | Retícula, bambú, madera clara, piedra | Japonesa, asiática | Sibarita, artista, ejecutivo |
| **Retro diner** | Cafetería americana de los 50 | `b5443b` rojo, `8fc1b5` menta, `e8e4dc` cromo, `ffd166` amarillo | Cromo, vinilo brillante, ajedrezado, neón, gramola | Hamburguesería, postres | Estudiante, familia, joven trabajador |

**Reglas de colección**
- **Coherencia** (§3.4): +4/+8 de ambiente en la mesa si su alrededor es de la misma colección.
- **Afinidad de perfil**: el valor de ambiente de un cliente se multiplica por ×1,15 si la
  colección dominante de su mesa le gusta y por ×0,9 si le disgusta (los sibaritas detestan el
  retro diner; los estudiantes, la clásica por cara).
- **Afinidad de cocina** (cuando haya tipos de cocina): +5 de reputación de «concepto» si la
  colección dominante del local encaja con el tipo de cocina.
- **Barrio**: cada barrio tiene una colección «de moda» que se desbloquea antes y da +2.
- **Colección completa**: tener en el local al menos una pieza de 5 familias distintas de la
  misma colección da un logro y un bonus de visibilidad pequeño (+3 %).

---

## 6. Economía y progresión

- **Presupuesto de referencia**: tras comprar el local quedan 8.000-50.000 €. Montar lo
  imprescindible (cocina, despensa, despacho) cuesta ~2.900 €; un comedor básico de 6 mesas,
  ~1.500 €. La gama E de 6 mesas, ~3.000 €; la P, ~5.500 €.
- **Precio por ambiente** (para equilibrar): la decoración de suelo da ~1 de ambiente por
  cada 30-60 €; las luces y adornos de pared, ~1 por 25-40 €; las piezas «estrella»
  (acuario, chimenea, araña) son peores en € por punto pero tienen mucho radio y efectos
  únicos.
- **Desbloqueos**: gama B y E desde el principio; P a partir de 3,5 ★ o del día 14; colecciones
  completas por estrellas y por barrio; temporada (Navidad: árbol y guirnaldas; verano:
  sombrillas) en su época del año.
- **Reventa**: lo comprado en la misma reforma se devuelve entero; lo demás, a la mitad (como
  hoy), y menos si está gastado (× estado).
- **Mantenimiento**: el consumo eléctrico entra en los gastos fijos del día; las reparaciones,
  en «mantenimiento» del informe.

---

## 7. Arte y rendimiento en el móvil

- **Construcción**: modelos con piezas simples (cajas, cilindros, esferas) como ahora, con
  **mallas y materiales compartidos** (hecho: una malla por forma y medidas, un material por
  color, acabado y fantasma). Cada modelo nuevo es una función en `FurnitureModels` (las mesas y sus sillas, en
  `TableModels`; plantas, luces y decoración, en `DecorModels`; cocina y despensa, en
  `KitchenModels`; baños, ropero, barra y despacho, en `RoomModels`; las piezas curvas, en
  `Shapes`; la caja biselada y la fusión de mallas, en `MeshMerge`). Un
  material compartido no se cambia nunca: lo que brilla o cambia pide uno propio
  (`_glow`, que DayLight cambia con la hora), lo que luce fijo usa `_shine` y un acabado distinto se pide con `_set_finish`.
- **Pinceladas** (hecho, `PaintLook`): los materiales de los muebles llevan una textura de trazos
  proyectada desde los tres ejes (las mallas no tienen UV) que multiplica su color, y luz
  envolvente. Un material nuevo hecho a mano pasa por `PaintLook.paint`; los fantasmas, no.
- **Piezas con más forma** (hecho): además de cajas, cilindros y esferas, `FurnitureModels`
  tiene `_rbox` (caja con los **cantos achaflanados**: 44 triángulos, cada arista coge luz;
  para tableros, cojines, frentes y encimeras, no para patas), `_rod` (varilla entre dos
  puntos: patas abiertas, travesaños, barandillas) y `_ring` (aro: reposapiés, ribetes).
- **Formas curvas** (hecho, `Shapes`): lo que se ve de lejos es la silueta, así que casi nada
  es ya una caja. Piezas: `pad` (tablero, mueble o cojín de esquinas redondas, que puede ir
  abombado), `panel` (lo mismo de pie: puertas, pantallas), `lathe` (torneados: patas, macetas,
  lámparas, tazas), `tube` (tubo doblado: respaldos de varilla, grifos, brazos), `wrap`
  (respaldo que abraza el asiento), `leaf` (hoja) y `cloth` (mantel con pliegues). Son rectos a
  propósito los costados de la barra (los módulos se juntan sin juntas) y los de los aparatos
  de cocina (en fila forman una sola línea), con cantos suaves.
- **Todo cabe en su sitio** (hecho, `tests/test_mobiliario.gd`): ningún modelo se sale más de
  3 cm de sus casillas, ni flota, ni pasa de 8.000 triángulos. Un mueble no puede tapar el
  sitio desde el que se usa otro, ni compartir la silla de un escritorio.
- **Muebles fundidos en el local** (hecho): `FurnitureModels.build(..., merge = true)` funde
  las piezas de cada mueble en una malla por acabado y por si hacen sombra, con el color en
  los vértices (lo transparente, una por material). Lo que brilla, las luces y la mancha de
  sombra quedan aparte. Dos muebles iguales (mismo tipo y color) comparten las mallas
  fundidas. El catálogo entero pasa de 1.971 piezas sueltas a 418 dibujos (unos 179.000
  triángulos entre los 62 muebles). El fantasma y las miniaturas no se
  funden.
- **Acabados** (hecho, `data/acabados.json`): cada ranura de color (`madera`, `tela`, `metal`,
  `piedra`, `maceta`, `borde`, `acento`) tiene metálico, rugosidad y especular, y los colores
  fijos de los modelos (latón, acero, cromo, mármol, porcelana…) dicen el suyo en `colores`.
  Lo que no aparece es mate. Las piezas más pequeñas que `sin_sombra_bajo` no hacen sombra.
- **Ranuras de color**: los modelos piden colores por nombre (`madera`, `tela`, `metal`,
  `acento`) en vez de constantes, para que las variantes salgan solas.
- **Presupuesto por mueble**: ≤ 30 piezas en gama B/E, ≤ 60 en P. Al construir el modelo, se
  **fusionan** las piezas del mismo material en una sola malla (`SurfaceTool`), así cada mueble
  cuesta 2-5 llamadas de dibujo en vez de 20-60. Esto es importante con 40-80 muebles en un
  local grande.
- **Luces**: máximo 8 luces dinámicas visibles (ver 4.9); el resto, solo brillo.
- **Sombras**: las piezas pequeñas (< 0,16 m, en `acabados.json`) no proyectan sombra; el
  mueble entero usa la sombra de contacto. El fantasma del modo construir no hace sombra.
- **Miniaturas**: se generan con el mismo modelo, se dibujan **una sola vez** y se guardan como
  imagen por mueble (hecho; antes se redibujaban en cada fotograma).
- **Animaciones baratas**: girar un nodo (ventilador), escalar en bucle (llama de la chimenea),
  cambiar el color de emisión (gramola). Nada de esqueletos para muebles.
- **Desgaste visual**: oscurecer el material un 15 % y añadir una calca de mancha.

---

## 8. Interfaz del catálogo (móvil, en horizontal)

- **Pestañas por familia** (Decorar): Mesas · Asientos · Luces · Plantas · Decoración · Pared ·
  Servicio · Confort · Cocina · Equipo · Suelos · Paredes · Ventanas. Con muchas pestañas, la
  fila se desplaza con el dedo y la pestaña activa se queda visible.
- **Filtros** encima de las tarjetas: gama (B/E/P) y colección (iconos de color). Un botón
  «Solo lo que encaja aquí» filtra por lo que se puede poner en la habitación tocada.
- **Tarjeta**: miniatura grande, nombre, precio y **iconos de efecto** (corazón = ambiente,
  sillón = comodidad, bombilla = luz, onda = ruido, gota = limpieza, copo/llama = temperatura).
  Mantener pulsado abre la ficha con descripción, radio y variantes.
- **Variantes**: al elegir un mueble aparece una fila de **muestras de color** redondas junto al
  tic verde; tocar una cambia el fantasma al momento.
- **Radio visible**: mientras se coloca un mueble con efecto de zona, se ve un círculo suave en
  el suelo con su radio, y las mesas dentro se marcan con un «+2» flotante.
- **Mapa de ambiente** (botón en Decorar): colorea cada mesa de rojo a verde según su ambiente,
  para ver de un vistazo qué zonas faltan por decorar.
- **Cuentagotas**: tocar un mueble ya puesto con la herramienta cuentagotas lo selecciona para
  comprar otro igual (con la misma variante).

---

## 9. Plan de implementación (por fases)

| Fase | Contenido | Toca |
|---|---|---|
| **1. Base de datos y reglas** | Campos nuevos en `muebles.json` (familia, gama, colección, efectos, variantes); variante guardada en el mueble; **ambiente por mesa con radio y rendimiento decreciente**; **comodidad** aplicada a paciencia y satisfacción; molestias (baño, cocina). | `restaurant_layout.gd`, `restaurant_sim.gd`, `satisfaction.gd`, tests |
| **2. Catálogo, primera ola** (~35 piezas) | Mesas: bistró, roble, redonda, 6 plazas, mesa alta. Sillas: rejilla, curvada, tapizada, metal. Banco de espera y plazas de espera. Atril de recepción y estación de camareros. Plantas: monstera, olivo, cactus. Luces: globo, mimbre, Edison, focos. Decoración: alfombra, biombo, aparador, barril. Pared: pizarra, fotos del barrio, extintor, señal. Variantes de color en todo lo existente. | `muebles.json`, `furniture_models.gd`, `build_panel.gd` |
| **3. Colecciones** | Las 8 colecciones con afinidad por perfil y coherencia; filtros en el catálogo; mapa de ambiente. | datos, simulación, interfaz |
| **4. Cocina y barra ampliadas** | Mejora por niveles, freidora, horno de leña, wok, congelador, cafetera de barra, grifo, vitrina; recetas que los usan. | datos, recetas, simulación |
| **5. Luz, ruido y temperatura** | Luz de noche por mesa, absorción de ruido y climatización con las estaciones. | simulación, mundo 3D |
| **6. Mantenimiento** | Estado, desgaste visual, averías, reparaciones, riego de plantas; rol de mantenimiento. | simulación, personal, interfaz |
| **7. Personal, terraza y temporada** | Sala de personal, terraza con licencia, decoración de temporada. | todo |

Cada fase se prueba con los tests de la simulación (como hasta ahora) y con capturas.

### 9.1 Implementado (fases 1, 2 y 3)

**Reglas en la simulación** (`restaurant_layout.gd`, `restaurant_sim.gd`, `customer_group.gd`):
- **Ambiente por mesa**. Cada mesa calcula el suyo:
  `general + 2 × Σ (ambiente × caída × repetición) + estilo − molestias`, entre 0 y 100.
  - El *general* es el del local: base, suelos, estilo de pared y ventanas.
  - Cuentan los muebles con ambiente y los **adornos de pared** (estos ya no suman a todo el local).
  - El peso de lo cercano es ×2 (`NEAR_WEIGHT`).
  - El ambiente del local es la **media** del de sus mesas.
- **Caída por distancia** (en casillas, contando la diagonal): entera hasta 1 casilla (o
  encima, como las lámparas de techo). Después `1 − 0,5·(d−1)/R` hasta el radio, y nada
  más allá.
- **Repetición**: la 1.ª, 2.ª, 3.ª… pieza igual al alcance de una mesa valen 1; 0,6; 0,35;
  0,2; 0,1.
- **Estilo**: se cuentan las piezas al alcance de la mesa (con la propia mesa). Si hay 3 o
  más:
  - con ≥ 60 % de la misma colección, +8;
  - con ≥ 40 %, +4 (esa colección pasa a ser el estilo de la mesa);
  - con 4 colecciones distintas o más, −4.
- **Molestias**: puerta de los baños a ≤ 2 casillas, −6; pegada al pase de cocina (≤ 1), −3.
- **Comodidad** (la de la mesa):
  - La paciencia sentados va de ×0,9 (comodidad 0) a ×1,1 (comodidad 100).
  - En la satisfacción, el «ambiente» es `0,7·ambiente de la mesa + 0,3·comodidad`. Se
    multiplica por lo que le importa el ambiente al grupo (`valor_ambiente`) y por la
    afinidad de estilo.
- **Afinidad de estilo** (`colecciones.json`): ×1,15 si a ese perfil le gusta la colección
  de la mesa, ×0,9 si no, en media del grupo.
- Entre mesas libres del mismo tamaño, el grupo se sienta en la que tiene más ambiente.
- **Asientos de espera** (banco, sofá, sillón): los primeros grupos de la cola que caben
  esperan sentados, con la paciencia ×1,5.
- Los camareros se reparten entre las estaciones y los aparadores disponibles, con hasta
  cuatro puestos de espera.
- **Papelera**: +1 de limpieza, pero −3 de ambiente a la mesa de al lado.

**Catálogo de las tres primeras fases** (62 muebles en esa etapa). Cada mueble lleva su gama (B/E/P), su colección,
su radio, su comodidad, sus plazas de espera y sus variantes de color.
- **Mesas**:
  - pino (B), industrial (B);
  - bistró, diner, baja con cojines, roble, redonda (E);
  - mantel de 2 y de 4, mármol (P);
  - cada una con su modelo de silla: listones, chapa, rejilla, vinilo, cojín, tapizada,
    carcasa, terciopelo o concha.
- **Plantas**: tres cactus, planta, árbol en jardinera, costilla de Adán, bambú, jardinera,
  olivo, bonsái.
- **Luces**: farolillo, lámpara de pie, lámpara de arco, colgante de campana, globo opal,
  mimbre, bombillas de filamento, farol de papel, araña.
- **Decoración**: barril, máquina de bolas, estantería (ahora abierta, con los libros a la
  vista), biombo, carrito de postres, acuario, escultura, gramola, chimenea (con fuego y luz)
  y piano.
- **Servicio**: papelera, banco de espera, estación de camareros, sofá, aparador, sillón
  orejero.
- Los muebles de antes conservan su id. Las mesas con mantel pasan a 620 € y 900 €.

**Interfaz de Decorar** (`build_panel.gd`, `build_mode.gd`):
- Pestañas Mesas, Plantas, Decoración, Luces y Servicio.
- Cada tarjeta lleva un chip de gama y otro con la colección en su color. La línea de abajo
  dice el precio, las plazas y la comodidad de las mesas, o el ambiente y el alcance de lo
  demás.
- Las tarjetas van ordenadas de básica a premium y por precio.
- **Muestras de color** redondas en la barra al colocar o al coger un mueble. Enseñan la
  parte que cambia entre variantes. El color se guarda con el tic.
- **Alcance**: al colocar algo que da ambiente, se ilumina en naranja hasta dónde llega y
  se dice a cuántas mesas llega.
- **Mapa de ambiente**: en Decorar, cada mesa enseña su ambiente (♥), de rojo a verde.
- Al coger una mesa, se ve su ambiente, su comodidad y lo que más le suma o le resta.

**Queda para más adelante**:
- La mesa de 6, el reservado, la mesa infantil y el atril.
- La alfombra (es una calca: necesita colocación sin casilla).
- Los adornos de pared nuevos (fotos del barrio, platos, pizarra, extintor).
- Las fases 4 a 7: cocina por niveles, luz/ruido/temperatura, mantenimiento, terraza.

---

## 10. Preguntas abiertas

1. ¿Las **sillas** se eligen por mesa (más control, más pantallas) o la mesa viene con su silla
   fija según la colección (más simple en el móvil)? Propuesta: fija en B, a elegir en E y P.
2. ¿El **mantenimiento** (averías, riego) es parte del juego desde el principio o se activa con
   una opción para quien quiera algo más relajado?
3. ¿Las **colecciones** se desbloquean (progresión) o están todas desde el principio y solo
   cuestan dinero?
4. ¿Se quiere **terraza** pronto? Necesita la licencia de terraza del GDD (§5.2) y que la acera
   admita muebles.
5. ¿Cuántas **pestañas** aguanta la barra del catálogo en un móvil pequeño antes de agrupar
   (por ejemplo, Asientos dentro de Mesas y Confort dentro de Decoración)?
