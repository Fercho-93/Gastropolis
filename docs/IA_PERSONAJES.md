# IA de los personajes · Análisis y propuesta

Documento de trabajo: cómo se comportan hoy los personajes que no maneja el jugador
(clientes, niños, personal, gente de la calle), qué les falta para parecer gente de
verdad y un plan por fases para conseguirlo. Complementa el apartado 5.1.1 del GDD.

> Estado: **hecho** (las cinco fases a la vez, en un solo PR). Los apartados 1 y 2 describen
> cómo era antes; el 3 y el 4, la propuesta; el **5**, cómo ha quedado y sus números.

---

## 1. Qué hay ahora

### 1.1 Clientes (`customer_group.gd`, `restaurant_sim.gd` `_update_groups` y siguientes)

- **El grupo es la unidad de decisión.** Un `CustomerGroup` tiene un estado, un ánimo y
  una paciencia comunes; sus miembros (`Mover`) solo andan. Nadie en el grupo decide nada
  por su cuenta.
- **Máquina de estados lineal y fija:** llegar → cola → ir a la mesa → esperar para pedir
  → esperar la comida → comer → esperar la cuenta → salir. Siempre en ese orden; no hay
  ramas (no se piden bebidas, ni postre, ni café, ni otra ronda, ni sobremesa).
- **Paciencia por estado** (`PATIENCE`): minutos fijos multiplicados por perfil, rasgos y
  comodidad. Al doble se van. Es el único "motor" de decisión real.
- **Decisiones de un solo tiro, a dados, al sentarse:** si alguien irá al baño (30–50 %),
  quién, y si el primero deja el abrigo (70 %). No dependen de nada que le pase al cliente.
- **Comportamientos sueltos:** el niño que se aburre y corretea, la queja en voz alta
  ("¡Oiga!"), el ruidoso que resta ánimo a las mesas de al lado al sentarse, levantar la
  mano para llamar al camarero, esperar en la barra tomando algo.
- **Elección de plato** bien hecha: favoritos ×3, presupuesto y precio respecto a lo normal.
- **Satisfacción** calculada solo al pagar (fórmula del GDD 5.7). Si se van enfadados, sale
  un número al azar entre 5 y 15.
- **La ficha** muestra cuatro barras (ánimo, paciencia, hambre, entorno), pero son
  **derivadas** del estado, no necesidades reales: el "hambre" es 0,3 que baja despacio
  hasta que comen, y no cambia nada de lo que hacen.

### 1.2 Vecinos (`population.gd`, `neighbor.gd`)

- Población persistente con perfil, hasta 2 rasgos, presupuesto, 2 favoritos, opinión
  (0–1), visitas y 5 recuerdos. Muy buena base.
- **Quién viene no depende de la hora:** un grupo se forma eligiendo vecinos al azar entre
  todo el barrio. A las 13:30 de un martes puede llegar un grupo de estudiantes igual que
  de oficinistas; los jubilados cenan a las 23:00 igual que los jóvenes.
- **Sin relaciones:** los acompañantes se eligen al azar (70 % del mismo perfil). No hay
  amigos, parejas ni familias estables; cada visita es un grupo nuevo.
- **Sin boca a boca individual:** la opinión de un vecino solo cambia si viene él.

### 1.3 Personal (`staff_member.gd`, `restaurant_sim.gd` `_update_waiters`, `_update_cooks`)

- Atributos fijos (velocidad, trato, habilidad) y **una sola necesidad: la moral**, que
  baja en línea recta mientras trabaja (−0,015/min) y sube parado (+0,02/min). El gestor
  puede felicitar o meter prisa.
- **Elección de tarea por tabla global de prioridades** (`WAITER_PRIORITY`): todos los
  camareros eligen igual. Sin distancias, sin preferencias, sin cansancio. El que queda
  libre coge la más urgente aunque esté en la otra punta y haya un compañero al lado.
- **Sin vida propia:** sin cansancio, hambre ni baño; sin descansos; sin rasgos (perezoso,
  perfeccionista, charlatán...); sin relaciones con compañeros. Cuando no hay trabajo,
  vuelven a su sitio y se quedan quietos.
- **Cocineros estáticos:** no se mueven entre fogón, nevera y pase; la animación es la
  misma para todo.

### 1.4 Gente de la calle (`scenes/world3d/street_life.gd`)

- Decorado puro en la parte visual: pasan por la acera y a veces se paran a mirar. No
  tienen relación con los vecinos de la simulación ni con lo que pasa dentro.

### 1.5 Cómo se ve (`bot.gd`, `restaurant_world.gd`)

- Cuatro poses (de pie, andando, sentado, trabajando), tres caras (feliz, normal,
  enfadado; cerrados para el gestor dormido), saludar con la mano y un bocadillo de
  pensamiento con icono. Un solo miembro del grupo "piensa" para no saturar.

### 1.6 Rendimiento

- Todo se actualiza **en cada fotograma** para todos: cada camarero libre recorre todos los
  grupos, mesas, manchas y baños (`_find_task`), y dentro de eso `free_table_for` recorre
  todas las mesas (coste grupos × mesas por camarero y fotograma). Con 4–6 camareros y un
  local lleno sigue yendo bien, pero no escala a la IA más rica que se propone aquí.

---

## 2. Diagnóstico: por qué no parecen gente de verdad

1. **Nadie tiene motivos propios.** Lo que hace un cliente lo decide su estado, no lo que
   necesita. Las barras de la ficha son decorado.
2. **Todos se comportan igual.** El perfil y los rasgos cambian números (paciencia,
   propina), pero no **lo que hacen**: un sibarita y un estudiante siguen exactamente los
   mismos pasos.
3. **Visitas sin ritmo.** No hay bebida al sentarse, ni postre, ni café, ni sobremesa, ni
   "¿nos pedimos otra?"; comer dura un número al azar.
4. **No reaccionan a lo que ven.** Nadie se da la vuelta al ver una cola enorme o el local
   sucio, nadie pide cambiar de mesa, nadie mira la carta en la puerta.
5. **El barrio no tiene horarios ni vínculos.** Cualquiera viene a cualquier hora y con
   cualquiera.
6. **El personal son máquinas.** No se cansan, no descansan, no charlan, no tienen manías;
   el rato libre es estar de pie quieto.
7. **El "porqué" no se ve.** La satisfacción final no se explica por momentos concretos
   ("el plato llegó frío", "la mesa de al lado gritaba").

---

## 3. Propuesta: necesidades + objetos que anuncian + árbol de la visita

Modelo inspirado en los Sims, pero acotado al restaurante y pensado para el móvil.

### 3.1 Necesidades por persona (no por grupo)

Cada persona (cliente o empleado) tiene barras de 0 a 100 que **bajan o suben con el
tiempo** y con lo que le pasa. Ritmos y umbrales en `data/necesidades.json`, modulados por
perfil y rasgos.

| Necesidad | Clientes | Personal | Se cubre con |
|---|---|---|---|
| Hambre | ✔ (baja al comer, según el plato) | ✔ (a lo largo del turno) | Platos; comida de personal |
| Sed | ✔ | ✔ | Bebidas, barra, agua |
| Vejiga | ✔ (sube al beber) | ✔ | Baños |
| Comodidad | ✔ (silla, espera de pie) | — | Sillas, sofás, bancos |
| Social | ✔ (según sociable/solo) | ✔ | Charlar con el grupo, el gestor, compañeros |
| Entretenimiento | ✔ (niños, quien viene solo) | — | Móvil, mirar el local, decoración, jugar |
| Energía | — | ✔ (cansancio) | Descansos, sala de personal, café |
| Paciencia | ✔ (derivada de las esperas) | — | Que le atiendan |

El **ánimo** deja de ser una fórmula aparte: es la media ponderada de las necesidades más
los **momentos** (ver 3.3). La paciencia actual se conserva como la necesidad que manda
en las esperas, para no romper el equilibrio que ya hay.

### 3.2 Decidir: árbol de la visita + elección por utilidad

Dos capas, para que sea **variado pero predecible para el jugador**:

1. **Árbol de la visita (el guion).** Fija el orden lógico y lo que no puede pasar (nadie
   paga antes de comer). Se amplía con ramas:

   ```
   Llegar a la puerta
   ├─ ¿Entrar?  (mira cola, limpieza visible, precios de la carta, si va con prisa)
   │   └─ No → se va sin entrar ("Mucha cola", "Muy caro"...)  → lo recuerda
   ├─ Esperar mesa (de pie, sentado, en la barra tomando algo)
   ├─ Sentarse (¿le gusta la mesa? quien es exigente puede pedir otra si hay libre)
   ├─ Bebidas  (casi siempre lo primero; la sed sube con el calor y el perfil)
   ├─ Pedir    (entrante para compartir si son ≥3 y hay apetito; principal cada uno)
   ├─ Comer    (ritmo según plato, apetito y si charlan; plato frío si tarda en llegar)
   ├─ ¿Postre? (goloso, cumpleaños, hambre que queda, presupuesto)
   ├─ ¿Café / sobremesa? (sociable, jubilado, cena del fin de semana; se acorta si hay cola
   │                      y son educados)
   ├─ ¿Otra ronda? (sociable + ruidoso + noche)
   ├─ Pedir la cuenta → pagar (¿dividir la cuenta? tarda más) → propina
   └─ Salir (recoger el abrigo, despedirse, quizá comentar en la puerta)
   ```

2. **Microcomportamientos por utilidad.** Dentro de cada paso, cada persona elige cada
   poco (no en cada fotograma) entre acciones que **anuncian** cuánto cubren de cada
   necesidad, al estilo de los objetos inteligentes de los Sims:

   `utilidad = Σ urgencia(necesidad) × lo que la acción la cubre × gusto(personalidad)
   − coste (distancia, vergüenza, prisa)`

   y se escoge **al azar entre las 2–3 mejores** (con peso), para que dos personas iguales
   no hagan lo mismo a la vez. Ejemplos de acciones:

   - Sentados esperando: charlar, mirar el móvil, mirar la carta, mirar el local o la
     decoración, hacer una foto al plato, levantar la mano, ir al baño, salir a fumar o a
     llamar por teléfono, quejarse.
   - Esperando mesa: mirar el reloj, asomarse a ver si se libera algo, pedir algo en la
     barra, irse.
   - Niños: corretear, jugar con el móvil de los padres, llorar si se aburren mucho
     (molesta a las mesas de al lado), pedir postre.

   Las acciones nuevas son **datos** (`data/acciones.json`): necesidad que cubren, duración,
   animación, icono de pensamiento, condiciones. Añadir variedad no exige tocar código.

### 3.3 Momentos (moodlets): el porqué de cada opinión

Cada cosa que le pasa a un cliente deja un **momento** con valor y duración, que se ve en
la ficha y alimenta el ánimo y, al final, su recuerdo:

- "Plato buenísimo" +12 · "Plato frío" −8 · "La mesa de al lado grita" −4 ·
  "El jefe vino a saludar" +6 · "Le cambiaron la silla incómoda" +3 ·
  "Esperó de pie 15 min" −6 · "Le invitaron al postre" +10 · "Baño sucio" −7.

La satisfacción final sigue la fórmula del GDD 5.7, pero los momentos la explican y la
**nota del recuerdo** sale del momento más fuerte (hoy sale del componente peor).
Sustituye a `mood_bonus`, que hoy mezcla todo en un número.

### 3.4 Barrio con horarios y vínculos

- **Rutinas por perfil** (`perfiles.json`): a qué horas y qué días suele salir cada uno.
  Oficinistas: comida entre semana 13–15 h, con prisa. Familias: fines de semana. Jubilados:
  comida temprano y cena pronto. Estudiantes: cenas baratas y tarde. Turistas: según la
  temporada del barrio.
- **Vínculos persistentes:** parejas, familias (con sus niños) y pandillas de amigos que se
  generan al crear el barrio y vienen juntos; compañeros de trabajo para los oficinistas.
  Así reaparecen las mismas caras juntas.
- **Boca a boca:** al salir, cada cliente cuenta su visita a algunos de sus vínculos (su
  opinión se mueve un poco). Un mal día se nota luego en ese círculo.
- **Calle viva conectada:** algunos de los que pasan por la acera son vecinos reales; quien
  se para a mirar puede decidir entrar (rama "¿entrar?").

### 3.5 Personal con vida propia

- **Necesidades:** energía (cansancio), hambre, sed, vejiga, social. La moral pasa a ser el
  resultado de necesidades + momentos ("El jefe me felicitó", "Turno de 10 horas",
  "Un cliente me gritó", "Se me cayó un plato").
- **Rasgos del personal** (`data/rasgos_personal.json`): perezoso (se escaquea si el gestor
  no mira), perfeccionista (más lento, menos errores), charlatán (se para a hablar con
  compañeros y clientes: +trato, −rapidez), torpe, madrugador/trasnochador (rinde según la
  hora), compañero (sube la moral de los demás), conflictivo (roces).
- **Elegir tarea por utilidad personal:** urgencia de la tarea + **distancia real** +
  afinidad con su rol y rasgos − cansancio. Se coordinan: si un compañero ya va, otro no va.
  Mismo rol, decisiones distintas.
- **Descansos:** si la energía baja y hay calma, piden descanso y van a la sala de personal
  (enlaza con el issue #12) o salen a la puerta. Sin sala, descansan peor.
- **Rato libre con sentido:** doblar servilletas, repasar cubiertos, colocar sillas, charlar
  con un compañero, apoyarse en la barra; el perezoso mira el móvil (y si le pilla el
  gestor, momento negativo para los dos).
- **Relaciones entre empleados:** afinidad que sube trabajando juntos y baja con roces;
  amistades (mejor moral si coinciden) y conflictos que el gestor puede mediar hablando.
- **Cocineros que se mueven:** nevera → encimera → fogón → pase, según la receta; se ve
  cuando la cocina está saturada.

### 3.6 Cómo se ve en pantalla

- Animaciones nuevas por código (sin modelos nuevos): beber, mirar el móvil, charlar
  (gestos y giro de cabeza hacia el otro), mirar el reloj, estirarse (cansancio), bostezar,
  doblar servilletas, brindar, aplaudir (cumpleaños).
- Bocadillos de pensamiento con la **acción o necesidad más urgente** de cada uno, no solo
  del primero del grupo (con un límite de bocadillos en pantalla para no saturar).
- Ficha con **necesidades reales** y la lista de **momentos** con su causa.

### 3.7 Rendimiento y depuración

- **Pensar a ratos:** cada persona decide cada 0,5–1 min de juego, **escalonado** (no todos
  en el mismo fotograma). El movimiento sigue siendo continuo.
- **Lista de tareas compartida por fotograma:** se calcula una vez qué hay pendiente (mesas
  libres, grupos que llaman, manchas) y los camareros eligen de esa lista, en vez de
  recorrer todo cada uno. Elimina el coste grupos × mesas × camareros.
- **Menú de pruebas:** ver sobre cada personaje su acción y sus tres mejores opciones con su
  puntuación; situaciones preparadas nuevas ("personal agotado", "sobremesa de domingo",
  "cola que asusta").
- **Pruebas automáticas** de cada decisión (con semilla fija) y una simulación de una semana
  para comprobar que el equilibrio no se rompe (enlaza con el issue #6).

---

## 4. Plan por fases

Cada fase es un PR jugable por sí mismo, con su situación preparada en el menú de pruebas.

| Fase | Qué cambia para el jugador | Toca |
|---|---|---|
| **1 · Base de la IA** | Clientes con necesidades reales (hambre, sed, vejiga, comodidad, social) y **momentos** en la ficha. El baño y el abrigo pasan a depender de las necesidades. Mismo equilibrio general. | Nuevo `simulation/ai/` (necesidades, momentos, selector por utilidad), extracción de los clientes de `restaurant_sim.gd` a `customers.gd`, `necesidades.json`, guardado |
| **2 · Visitas con ritmo** | Bebidas al sentarse, postre, café y sobremesa, otra ronda; ¿entrar o no?; microcomportamientos visibles (móvil, charlar, fotos); niños más vivos. Más ingresos posibles por bebida y postre. | `acciones.json`, recetas de bebida/postre/café, animaciones nuevas en `bot.gd` |
| **3 · Barrio vivo** | Cada perfil a sus horas; parejas, familias y amigos que vuelven juntos; boca a boca; algunos de la acera entran. | `population.gd`, `perfiles.json`, `street_life.gd` |
| **4 · Personal con vida propia** | Cansancio, hambre y descansos; rasgos del personal; elección de tareas por cercanía y coordinación; rato libre con tareas pequeñas. | `staff_member.gd`, extracción de camareros a `staff_ai.gd`, `rasgos_personal.json` |
| **5 · Equipo** | Relaciones entre empleados, roces y amistades, cocineros que se mueven por la cocina, sala de personal (issue #12). | Personal, cocina, construcción |

Las fases 1 y 4 incluyen la parte de rendimiento (pensar a ratos y lista de tareas
compartida) para el tipo de personaje que tocan.

### Riesgos y cómo se controlan

- **Equilibrio:** más pasos en la visita = mesas ocupadas más tiempo. Se compensa con el
  gasto extra (bebida, postre) y se comprueba con la simulación de una semana.
- **Legibilidad:** más comportamientos no debe significar más ruido; el bocadillo muestra
  solo lo importante y el jugador siempre puede abrir la ficha.
- **Partidas guardadas:** las necesidades de quien está dentro del local no se guardan (al
  cargar se reinician en valores razonables); los vínculos y rutinas del barrio sí, con
  subida de `SaveGame.VERSION`.
- **Choque con el diseño acordado:** el GDD 5.4 habla de atributos *higiene* y *resistencia*
  y de cansancio del personal; esta propuesta los cubre con la necesidad de energía y los
  rasgos. Si se prefiere mantener esos atributos tal cual, se añaden en la fase 4.

---

## 5. Cómo ha quedado

### 5.1 Base común (`game/simulation/ai/`)

- `Needs`: necesidades de 0 a 100. Urgencia = (1 − valor/100)²; bienestar = media que pesa
  más las peores.
- `Moodlets`: momentos `{id, texto, valor, hasta}`; el mismo id se renueva (o se acumula si
  se pide); se ordenan por fuerza para la ficha.
- `UtilityAI`: puntos = Σ urgencia × lo que cubre × gusto − coste; se sortea entre las 3
  mejores que lleguen al 40 % de la mejor; `first_think` reparte cuándo piensa cada uno.

### 5.2 Clientes (`customers.gd`, `customer_ai.gd`, `customer_mind.gd`, `customer_orders.gd`)

Datos: `data/clientes_ia.json` (ritmos, momentos, guion de la visita) y
`data/acciones_clientes.json` (gestos: qué cubren, cuánto duran, en qué momento de la visita).

- **Ánimo** = paciencia + necesidades + momentos (40 puntos de momento = todo el ánimo).
  Necesidades por debajo de 20 restan: −mín(0,3; 0,8·Σ(20 − v)/100). Los momentos marcados
  `en_satisfaccion` se suman a la valoración final.
- **Puerta**: cola = (minutos de espera previstos / tolerancia − 1) · 0,8; la tolerancia
  sube con banco de espera o barra y la prisa la multiplica por 1,5. También cuentan la
  suciedad y el precio frente al presupuesto. Quien viene con ganas (habitual, cumpleaños,
  crítico) lo pesa ×0,4. Si no entran: grupo perdido («Mucha cola», «Muy caro»…) y recuerdo.
- **Rondas**: bebidas → comida (entrante para compartir si son ≥3) → postre o café →
  sobremesa → otra ronda (de noche, sociables) → pagar (dividir la cuenta tarda más) →
  abrigo. Cada ronda reutiliza las esperas de pedir, comida y cuenta, así que el camarero no
  cambia. Con 3 o más grupos esperando, piden todo junto y el postre o café baja a ×0,4. Si
  nadie les toma nota del postre u otra ronda, no se enfadan: piden la cuenta.
- **Plato frío** si espera más de 10 min en el pase: −5 de calidad y momento malo.
- **Al irse enfadados**, la valoración sale de su ánimo real (3-25).
- La **prisa** de la rutina del barrio multiplica la paciencia del grupo.

### 5.3 Barrio (`routines.gd`, `social_ties.gd`, `word_of_mouth.gd`, `street_crowd.gd`)

Datos: campo `rutina` de `perfiles.json` y `data/vida_barrio.json`.

- **Ganas de salir** = horas × día de la semana × mes del perfil. Quién llega = población del
  barrio × ganas de salir; la afluencia total por hora sigue siendo la de `demand.json`.
  Prisa: oficinista ×0,8, ejecutivo ×0,85, joven trabajador ×0,9 (lun-vie, 13-16 h).
- **Vínculos** al crear el barrio: familias (75 % con pareja, un hijo con nombre), parejas
  entre perfiles afines, pandillas de 3-5 y compañeros de oficina o colegio (3-6). En grupos
  de 2 o más, el 80 % viene con un vínculo, elegido según el momento (compañeros en comida
  entre semana, familia el fin de semana).
- **Boca a boca** al cerrar el día: cada visita llega a 2 allegados; fuerza = 0,12 ×
  confianza (pareja 1,5; familia 1,4; amigos 1; compañeros 0,7) × (1 + |satisfacción − 50|/50),
  como mucho 0,5. Quedan 3 recuerdos de oídas.
- **Calle**: la mitad de los que pasan son vecinos; el 40 % se para a mirar. Probabilidad de
  entrar = 0,35 × opinión (0,3-1,6) × ganas de salir × precio / (1 + 0,4 × grupos en cola).

### 5.4 Personal (`staff_ai.gd`, `kitchen.gd`, `staff_life.gd`, `staff_relations.gd`)

Datos: `data/personal_ia.json` y `data/rasgos_personal.json`.

- **Moral** tiende a 30 + 60 × bienestar + momentos, y se acerca en unos 30 minutos.
- **Rapidez** × rasgos × cansancio (de 0,88 a 1 con la energía entre 0 y 40).
- **Tarea** = (10 − prioridad + espera × 0,15) × gusto − 0,22 × distancia − 2 × cansancio ×
  esfuerzo. Si un compañero libre está 2 o más casillas más cerca, la deja para él. Lista de
  tareas compartida (se rehace como mucho cada 0,1 min).
- **Descansos** con calma y como mucho un tercio de la plantilla; con energía < 15,
  aunque haya lío. Se cortan si se les necesita y no hay nadie más. Sin sala de personal
  descansan en un rincón y recuperan menos. El personal va al baño sin ocupar cabina.
- **Plato caído**: probabilidad × rasgo (torpe ×2,2, perfeccionista ×0,4).
- **Limpieza de baños**: urge cuando les quedan dos usos para quedar fuera de servicio.
- **Cocinar** (`recipe_steps.gd`, `manager_cooking.gd`): cada receta tiene sus pasos en
  `data/cocina_pasos.json`. `Kitchen.step_for` dice dónde ponerse y qué hacer según la parte del
  plato que va hecha. Si falta el mueble, se usa el que haga sus veces; si lo ocupa otro, sigue
  en su fogón. El gestor sigue los mismos pasos cuando cocina.
- **Lo que se hace solo** (`kitchen_view.gd`): `RecipeSteps.heat_step` dice en qué aparato está un
  plato aunque el cocinero esté en otro, y `Kitchen.appliance` dónde queda ese aparato (sin él, el
  fogón: `AT_STOVE`). `Kitchen.pass_dishes` son los platos del pase; solo para verlos, no se guardan.
- Respecto al GDD 5.4: no hay atributos de higiene ni resistencia; la resistencia la cubren
  la energía y los rasgos.

### 5.5 Equilibrio y rendimiento

Media de 10 días simulados (semillas distintas), antes → después:

| | Grupos servidos | Perdidos | Ventas | Satisfacción | Beneficio |
|---|---|---|---|---|---|
| Sin barrio | 20,0 → 18,3 | 5,1 → 5,8 | 550 → 706 € | 74,9 → 75,4 | −172 → −80 € |
| Universitario | 16,8 → 14,3 | 5,2 → 3,8 | 437 → 499 € | 70,0 → 71,6 | −265 → −267 € |
| Acomodado | 13,3 → 12,1 | 1,7 → 2,8 | 395 → 573 € | 71,6 → 69,9 | −387 → −273 € |

Las visitas son más largas y gastan más: las mesas y los camareros pasan a ser el cuello de
botella. Simular un día a pasos de 0,25 min cuesta ~1,1-1,3 s (antes ~0,5-0,6 s); jugando a
×1 son unas centésimas de milisegundo más por fotograma.

### 5.6 Pendiente

- Sala de personal como habitación construible (issue #12): el código ya la busca.
- Quejas por sueldo, reseñas que leen otros vecinos y rivales del barrio.
- Tocar a la gente de la acera para ver su ficha.
- Mostrar el boca a boca y los que entran desde la calle en el informe del día (los datos ya
  están en el informe).
