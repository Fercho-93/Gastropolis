# Gastropolis · Documento de Diseño del Juego (GDD)

> **Gastropolis**: juego de gestión de restaurantes para móvil (Android + iOS).
> Documento vivo: se actualiza a medida que avanzamos.

---

## 1. Decisiones tomadas

| Tema | Decisión |
|---|---|
| Plataformas | Android e iOS |
| Motor | Godot 4.5 (GDScript), renderer *GL Compatibility* (máxima compatibilidad móvil) |
| Vista | Isométrica en 3D (cámara ortográfica) |
| Orientación | Horizontal (landscape) |
| Tiempo | Tiempo real continuo estilo *Los Sims*: pausa, x1, x2, x4 |
| Tipo de partida | Continua y abierta, estilo *Los Sims*: sin misiones ni objetivos. El restaurante evoluciona de forma orgánica (crece, mejora o empeora) según tus decisiones |
| Público | Aficionado a la gestión profunda (*Sims*, *tycoons*, simuladores), pero **intuitivo**: fácil de entender, con todo el detalle y el realismo disponibles para quien quiera profundizar |
| Gestor (protagonista) | Tu avatar, al que controlas (personaje de `docs/arte/personaje_referencia.png`). Se mueve por el local y hace las gestiones en persona; puede delegar contratando personal |
| Monetización | Se decide más adelante, cuando la estructura del juego esté asentada |
| Forma de trabajo | Desarrollo iterativo, *vibe coding*, paso a paso |

---

## 2. Concepto

El jugador es el **gestor** de un restaurante: un personaje que controla y que vive en
el local. Empieza con poco dinero, monta el local, contrata personal, diseña la carta
y lo saca adelante día a día, sin fin y sin misiones: como en *Los Sims*, la partida
es una vida continua del restaurante, que puede crecer (más grande, más calidad, más
fama) o venirse abajo. La capa visual es **amable, colorida y divertida**; la capa de
gestión es **profunda y realista**, pero siempre **intuitiva**.

### El gestor: tu avatar

- Lo controlas directamente: tocas el suelo y va andando; tocas un objeto y lo usa.
- **Las gestiones se hacen en persona, en su sitio** (la "física" del local importa):
  - **Despacho / ordenador**: abre el módulo de gestión (carta y precios, personal y
    contratación, pedidos a proveedores, finanzas, informes).
  - **Comedor**: puede saludar, acomodar clientes o echar una mano en momentos de
    agobio; su presencia mejora el ambiente.
  - **Cocina y almacén**: revisar el stock, ver cómo va la cocina.
- Mientras está en el despacho no está en la sala: **su tiempo es un recurso**.
- Según crece el negocio puede **delegar**: contratar un encargado de compras, un
  jefe de sala o un jefe de cocina que hagan solos parte de las gestiones (con su
  habilidad y sus errores).
- Las órdenes se pueden dar también en pausa: se ejecutan al reanudar el tiempo.
- Puede **ponerse a trabajar** cubriendo un puesto para ahorrar un sueldo.

### Evolución orgánica (sin objetivos)

No hay misiones: el progreso sale de la propia simulación.
- **Crecer**: más reputación → más clientes → más caja → ampliar el local, mejores
  muebles y cocina, más personal, carta más ambiciosa, segundo local.
- **Empeorar**: mala comida, esperas, suciedad o malos precios → malas reseñas → menos
  clientes → problemas de caja → deudas.
- Hitos que surgen solos (no se exigen): primera reseña de 5, primer mes en positivo,
  visita de un crítico, aniversario del restaurante… sirven como recuerdos del historial.

### Pilares

1. **Realismo en la gestión**: cada decisión tiene consecuencias económicas y humanas
   que se pueden entender y medir (escandallos, mermas, turnos, reputación...).
2. **Se ve lo que pasa**: la simulación no es una hoja de cálculo; los problemas se
   ven en el restaurante (colas, camareros que corren, clientes enfadados).
3. **Agradable en el móvil**: partidas que se pueden pausar en cualquier momento,
   controles táctiles cómodos, menús claros.

---

## 3. Bucle de juego

```
 ┌───────────── Planificar (pausa o x1) ──────────────┐
 │  carta · precios · pedidos · turnos · decoración   │
 └──────────────────────┬─────────────────────────────┘
                        ▼
 ┌──────────── Servicio (x1 / x2 / x4) ───────────────┐
 │  llegan clientes · se cocina · se sirve · eventos  │
 └──────────────────────┬─────────────────────────────┘
                        ▼
 ┌──────────────── Cierre del día ────────────────────┐
 │  caja · reseñas · stock · moral · informe diario   │
 └──────────────────────┬─────────────────────────────┘
                        ▼
              Decidir mejoras → vuelta a empezar
```

Bucle largo: local pequeño → reputación → reformas → segundo local → cadena.

---

## 4. Tiempo

- El reloj de juego avanza continuamente. Velocidades: **pausa, x1, x2, x4**.
- A x1, **1 segundo real = 1 minuto de juego** (ajustable). Un servicio de
  12:00 a 24:00 dura 12 minutos reales a x1, 3 minutos a x4.
- El jugador puede **dar órdenes en pausa** (como en Los Sims).
- Calendario: días de la semana, meses y estaciones (afectan a la demanda y a los
  precios de las materias primas).

---

## 5. Sistemas de gestión

### 5.1 Ubicación (barrios)
- Al empezar la partida se elige barrio. Cada uno es una forma distinta de jugar:
  - **Universitario**: mucha gente con poco dinero (estudiantes, docentes). Precios
    bajos (×0,8), alquiler barato. Funciona un bar de raciones/menús baratos.
  - **Acomodado**: menos clientes, exigentes y con dinero (ejecutivos, jubilados,
    sibaritas). Precios altos (×1,35), alquiler caro. Calidad, trato y ambiente.
  - **Alternativo**: artistas y jóvenes que valoran el ambiente y la originalidad, cenas
    largas y fuertes por la noche. Precios medios.
  - **Oficinas**: avalancha a mediodía de gente con prisa, casi nadie por la noche.
    Servir rápido es lo que más importa.
  - **Casco histórico**: pocos vecinos (jubilados, artistas) y muchísimos turistas: más
    de la mitad de la clientela viene de fuera, así que lo que más cuenta es lo visible que
    sea el local. Locales caros, la licencia de obras casi nunca sale (Patrimonio) y hay
    muchas inspecciones. Fuerte en Semana Santa y en verano.
  - **Residencial**: familias y abuelos, grupos grandes. Entre semana flojo; las comidas del
    sábado y, sobre todo, del domingo se llenan. Cenas tempranas: licencia hasta las 23:00,
    silencio desde las 22:00 y vecinos quisquillosos. Poca competencia y casi nadie de fuera.
  - **Paseo marítimo**: barrio de temporada. En julio y agosto viene más del doble de gente
    que en primavera y en invierno el paseo se vacía (enero, ×0,35). La partida empieza en
    septiembre, bajando: hay que guardar dinero para el invierno. Muchos turistas.
  - **Obrero**: el más barato para empezar (alquiler ×0,6, precios ×0,85). Gente trabajadora
    que come fuera a diario, menú del día a mediodía, estable todo el año, pero lleno de
    bares de toda la vida que compiten en precio.
- Cada barrio define (en `data/barrios.json`): su población por perfiles, la gente que
  sale a comer por la zona cada hora, el tamaño de los grupos, el nivel de precios
  "normal", el alquiler y lo animada que está la calle. Se pueden añadir barrios solo con
  datos (comida rápida, centro turístico, residencial familiar…).
- **Competencia** (`competencia`): cada barrio tiene sus rivales, con tipo de cocina,
  precio (respecto a lo normal del barrio), nota, tamaño y público al que se dirigen. La
  gente que sale a comer se reparte entre ellos y tú según lo que atrae cada sitio:
  `estrellas^1,5 × atractivo del precio` (el precio pesa según la sensibilidad de cada
  perfil). Un rival que no se dirige a un perfil le atrae un 30 %. Con un solo rival igual
  que tú te llevas la mitad, y esa es la afluencia "normal". También cambia *quién* viene:
  llegan más los perfiles que no tienen una alternativa clara.
  - Universitario: lleno de bares baratos. Bajar precios un 20 % atrae bastante más gente.
  - Acomodado: dos rivales caros. Un restaurante normal se lleva la mitad.
  - Alternativo y oficinas: bastante saturados, sobre todo a mediodía en las oficinas.
  - Casco histórico: un «atrapaturistas» flojo y dos buenos sitios caros.
  - Residencial: solo una pizzería y un bar; obrero: tres rivales baratos.
- **Días de la semana y estaciones** (`semana`, `meses`): la partida empieza el lunes 1 de
  septiembre y cada día de juego es un día del calendario (`Calendar`). Cada barrio tiene
  un multiplicador por día de la semana, separado para comidas y cenas, y otro por mes.
  Las oficinas se vacían el fin de semana y en agosto; el alternativo se llena el viernes y
  el sábado por la noche; el universitario tiene el jueves de fiesta, baja en los exámenes
  de enero y junio y se muere en verano; el acomodado tiene comidas familiares el domingo y
  se va de vacaciones en agosto. El HUD muestra la fecha ("Lun 1 sep") y el ordenador, la
  previsión de los próximos siete días.
- **Gente de fuera y visibilidad** (`de_paso`, `transporte`; `calle` y `visibilidad` en
  `locales.json`): además de los vecinos, llegan grupos de fuera del barrio (turistas,
  visitas de negocios, gente que sale de noche). Tienen perfil y rasgos, pero no se guardan
  ni vuelven, aunque su opinión cuenta para la reputación. Cuántos llegan depende de lo
  bien comunicado que esté el barrio y de lo que se ve el local. Cada local tiene una
  ubicación (calle secundaria, calle principal, esquina, plaza): uno visible atrae mucha
  más gente de fuera y algo más de vecinos, pero cuesta más. Nuevo perfil: turista.
- **Normativa y vecindad** (`normativa`):
  - Licencia: hasta qué hora puede entrar gente. En el ordenador el gestor elige la última
    entrada (21:00 a 00:00) y puede pasarse de la licencia, a su riesgo.
  - Hora de silencio: desde ella, la gente que hay dentro o esperando en la puerta hace
    ruido (los ruidosos, casi el doble). Cada hora hay una probabilidad de queja que
    depende de ese ruido y de lo quisquillosos que sean los vecinos. La primera queja es un
    aviso de la policía; las siguientes, multas crecientes. Una semana sin quejas y se
    olvida.
  - Inspecciones: cada día hay una probabilidad (distinta en cada barrio) de que pase un
    inspector durante el servicio. Revisa la limpieza, que haya aseos para los clientes y
    el horario. La primera vez que ve un problema solo avisa; si se repite, multa. Todo
    aparece como aviso en pantalla y en el informe del día.
  - Pendiente el permiso municipal para ocupar la vía pública. Las terrazas actuales
    se construyen dentro de la parcela.
- Más adelante: rivales que abren, cierran y mejoran; mudarse o abrir un segundo local.

### 5.1.1 La gente del barrio (la "IA" de los personajes)
Inspirado en los Sims pero centrado en el restaurante: la vida fuera del local solo se
intuye (gente que pasa por la acera, alguno se para a mirar), sin abrumar.

- **Vecinos persistentes**: al empezar se genera el vecindario (240-320 personas) con
  nombre, **perfil** (estudiante, docente, joven trabajador, oficinista, ejecutivo,
  jubilado, familia, sibarita, artista), hasta 2 **rasgos**, presupuesto, platos
  favoritos y **memoria** (visitas, opinión del local, últimos recuerdos).
- Los grupos que llegan son vecinos de verdad. Quien tiene buena opinión vuelve más; quien
  salió mal parado casi no vuelve; nadie repite antes de 2 días. Con varias visitas
  buenas un vecino se hace **habitual** (se anuncia al llegar y le gusta que el jefe le
  salude).
- El **perfil** marca paciencia, sensibilidad al precio, exigencia con la comida,
  cuánto valora el ambiente, propina y cuánto se queda. Los **rasgos** lo matizan:
  impaciente, tranquilo, tacaño, generoso, quisquilloso (comida y limpieza), educado
  (casi nunca se queja en voz alta), sociable (charlar le alegra mucho), ruidoso
  (molesta a las mesas de al lado), goloso (invitarle al postre le encanta).
- Al pedir, cada uno elige según sus favoritos, su presupuesto y lo que le parece el
  precio respecto a lo normal del barrio.
- **Ficha** (botón "Ficha" en el cuadro de diálogo): barras de necesidades en directo
  (ánimo, paciencia, hambre, entorno), perfil, presupuesto, rasgos con su explicación,
  gustos, visitas, opinión y lo que recuerda. También para empleados (ánimo y
  atributos) y para el gestor (energía, trato).

Plan para escalar la IA (detalle en [IA_PERSONAJES.md](IA_PERSONAJES.md)):
1. ✅ Necesidades y momentos para clientes y personal: cansancio, descansos, amistades y
   roces. Faltan la sala de personal (issue #12) y las quejas por sueldo.
2. ✅ Relaciones vecino ↔ local más ricas: vínculos persistentes, rutinas por perfil y boca a
   boca. Faltan reseñas que leen los demás y rivales del barrio.
3. Eventos del barrio (fiestas, exámenes, verano) que cambian la demanda unos días.
   ✅ Base hecha: semana y meses por barrio (apartado 5.1). Faltan fiestas puntuales.

### 5.2 Local
- **Alquiler** (fianza + mensualidad) o **compra** (préstamo hipotecario).
- Estado del edificio (instalación eléctrica, salida de humos, accesibilidad):
  condiciona las reformas obligatorias.
- **Licencias**: apertura, terraza, alcohol, música. Tienen plazos y costes.

### 5.3 Distribución y decoración (editor isométrico)

> Catálogo completo de muebles, familias, gamas, colecciones y reglas de efectos: ver
> [MOBILIARIO.md](MOBILIARIO.md).

**Dos visiones que comparten el mismo restaurante** (como en los Sims): el *modo
construcción* (con el tiempo parado se monta el local) y el *modo vivir* (se ve cómo la
gente usa lo que has montado). Lo que construyes cambia cómo se mueve y cómo se siente la
gente, y verlo funcionar te dice qué cambiar.

Plan por pasos:
1. ✅ **Muebles**: catálogo en barra inferior con pestañas (Mesas, Decoración, Luces) y
   miniaturas 3D; tocar para elegir, tocar el suelo para situar el "fantasma" (verde si
   se puede, rojo con el motivo si no), girar, comprar, mover y vender. No deja tapar el
   paso (comprueba que se llega a todas las mesas, sillas, pase, puestos y objetos) ni
   poner nada encima de alguien o de una mesa ocupada. Construir cuesta dinero, con un
   *modo libre* gratis para probar; lo comprado en la misma reforma se devuelve entero
   al venderlo y lo antiguo a mitad de precio. Al salir, la gente recalcula sus caminos.
2. ✅ **Ambiente por mesa, comodidad y estilos** (ver [MOBILIARIO.md §9.1](MOBILIARIO.md)):
   cada mueble llega hasta su radio y la gente valora lo que tiene cerca de su mesa. Repetir
   la misma pieza vale cada vez menos, y un rincón coherente de una colección suma más. A
   cada perfil le gustan unas colecciones y otras no. Las sillas cómodas dan paciencia; los
   bancos y sofás dejan esperar sentado, y la estación de camareros fija dónde esperan.
   Hay 62 muebles en gamas básica, estándar y premium, con 8 colecciones y variantes de
   color. Pendiente: luz, ruido, temperatura, desgaste y averías.
3. **Paredes, puertas, suelos** y detección de habitaciones (comedor, cocina, aseos,
   almacén, sala de personal).
   - ✅ **Suelos**: 7 materiales con textura propia (vinílico, madera natural, tarima
     laminada, microcemento, gres porcelánico, suelo de cocina y de oficina) que se pintan
     por casilla, en 3×3 o por zona entera, con precio por casilla. Cada uno aporta ambiente
     (el del comedor) y limpieza (la media del local) respecto a como viene de serie.
   - ✅ **Paredes y ventanas**: pared del fondo y fachada cristalera, con 6 estilos (pintura,
     ladrillo, azulejo, madera), 3 ventanas (pequeña, normal, ventanal) y adornos que se
     cuelgan por tramos o en la pared entera. No cambian por dónde pasa la gente.
   - ✅ **Iluminación y decoración**: cuadros, fotos, espejo, reloj, apliques y neón en la
     pared; lámpara colgante (cuelga del techo, se puede poner sobre una mesa), sofá y
     macetero. De noche el cielo se oscurece, los cristales también y las luces cobran
     protagonismo.
   - ✅ **Habitaciones**: se dibujan en el suelo (dos esquinas) y cuestan por casilla:
     cocina, despensa, baños, ropero, barra de bar y despacho. El equipo de barra
     también se puede colocar directamente en el espacio libre, en el comedor o en
     la terraza, sin delimitar una habitación y sin retirar las mesas.
     En la **cocina** cada fogón es el puesto de un cocinero (trabaja delante) y el pase va en
     el borde, donde los camareros recogen los platos por el otro lado. Con un taburete
     junto al mostrador y espacio para servir, el bar puede abrir sin mesas, despensa ni
     cocina independiente. Un fogoncillo permite preparar tapas calientes. El ordenador va en el despacho. Los clientes
     las usan de verdad: van al baño mientras esperan o comen (sin baños se quejan y baja la
     valoración), el que lidera el grupo deja los abrigos en el ropero, y los que esperan mesa
     se sientan en la barra a tomar algo (dinero extra y más paciencia).
   - ✅ **Paredes finas, como en los Sims**: las paredes van en el **borde entre dos
     casillas**, no ocupan casilla. Se dibujan arrastrando por las líneas del suelo **de
     esquina a esquina** (o tocando las dos esquinas), se les abre una puerta en cualquier
     tramo, se tiran (recuperando la mitad) o se rodea una habitación entera con paredes y una
     puerta. Nadie cruza una pared ni corta una esquina en diagonal; las puertas sí se
     cruzan. La fachada también es una pared de verdad: se entra por el hueco de la puerta.
     El juego no deja cerrar el paso a ninguna parte del local. En la cabecera de Construir,
     **Paredes: subidas / cortadas / bajadas** (como en los Sims): con «cortadas» se bajan las
     de dentro y la del local que queda delante de la cámara; con «subidas» se ven enteras,
     con sus cuadros y ventanas también en las paredes interiores.
   - ✅ **Copas durante la espera**. En un restaurante, los clientes que esperan mesa pueden
     tomar una copa si hay personal de barra, quedan bebidas de espera y el mostrador está
     limpio. Cada copa ensucia la barra. La limpia el personal de limpieza o el de barra.
   - ✅ **Baños con aforo y limpieza**: un inodoro es un puesto, así que solo entran tantos
     a la vez como inodoros haya; el resto espera su turno y, pasados 8 minutos, se queja.
     Cada uso ensucia los baños: sucios los limpia el personal de limpieza (o la sala si no
     hay) y del todo sucios quedan fuera de servicio, lo que cuenta como no tener baños.
     La suciedad también baja la limpieza que ven los clientes y el rótulo avisa.
   - ✅ **Baños de mujeres y de hombres** (diciembre 2026): cada baño es de mujeres, de hombres
     o mixto, según el cartel que se le ponga, y cada cliente usa el suyo. La privacidad la da
     la **cabina** (con puerta y pestillo verde o rojo; se entra solo por delante). Los
     **urinarios** de pared solo caben en los de hombres. Después se lavan las manos. Si no hay
     baño para alguien se queja, y la inspección lo apunta. Un baño individual, con su propia
     puerta, sigue valiendo para todos.

   - ✅ **Construir habitaciones como en los Sims**: se dibujan **arrastrando** (vista previa
     verde o roja con el precio, y las paredes en azul); de un gesto salen la zona, el suelo
     a juego, el equipo básico colocado según la forma de la habitación y las paredes con su
     puerta (cada cosa se puede apagar). "Equipar habitación" completa lo que falte en una ya
     hecha y **Deshacer** devuelve el local y el dinero a como estaban antes de cada reforma
     (hasta 25 pasos).
   - ✅ **Habitaciones de tamaño fijo**: junto a «Libre» (dibujarla) hay botones **2×2 a
     6×6** (en la hoja de abajo, junto a las pestañas de Construir, para no tapar el local).
     Con un tamaño elegido, un toque pone la habitación entera y se **encaja sola** en
     el hueco libre más cercano al dedo (sin salirse del local ni pisar otra habitación);
     arrastrando se mueve antes de aceptarla con el tic verde. Los tamaños que no llegan al
     mínimo de la habitación o no caben en el local salen apagados
     (`simulation/room_stamp.gd`).
   - ✅ **La puerta, donde quiera el jugador**: el plano de una habitación marca en amarillo
     todos los tramos donde puede ir su puerta; se toca un lado (o el botón «Puerta», que pasa
     al siguiente). Con la habitación hecha, **Mover puerta** la lleva a otro lado por lo que
     cuesta un tramo de pared. Se prueban las dos caras de una medianera y los recorridos
     a cada lado. Las puertas traseras se desplazan por el perímetro y la entrada de
     clientes conserva su propia herramienta de fachada.
   - ✅ **Revisar habitaciones**: busca lo que no tiene sentido (un sitio de uso que cae al
     otro lado de la pared, un hueco sin tapiar, un cuarto cerrado sin puerta), lo marca en rojo
     con su precio y lo arregla con el tic verde. Lo abierto a propósito se respeta.
   - ✅ **Habitaciones abiertas y cerradas, como en un restaurante de verdad**: el
     **comedor** (la sala), la **barra de bar** y el **ropero** (un rincón junto a la entrada)
     son espacios abiertos: no se rodean de paredes ni llevan puerta. La **cocina**, la
     **despensa**, los **baños** y el **despacho** salen cerrados, con paredes y puerta. Cada
     habitación lo dice en `habitaciones.json` (`"paredes": false` = abierta); con
     Muros → «Abrir o cerrar» se puede añadir un cierre con puerta o retirar los
     tabiques propios de la sala, la barra o el ropero. Las terrazas se cambian en Reformar.
   - ✅ **Derribar habitaciones como en los Sims**: al tocar una habitación con «Derribar» se
     marca en rojo con sus paredes y se dice qué pasará («¿Derribar baños? Se venden 3
     muebles, se tiran sus paredes · +685 €»); con el tic verde se derriba. Se vende su
     equipo (lo que es de esa habitación; mesas, plantas y decoración se quedan), se tiran sus
     paredes y su puerta (no las que comparte con otra habitación) y se recupera la mitad
     (todo, si se compró en esta misma sesión de obras). Al derribar o reducir la habitación,
     cada casilla recupera el césped o el suelo anterior a la obra. Los acabados que el jugador
     haya pintado después se conservan. Se puede deshacer
     (`simulation/room_demolition.gd`).
   - ✅ **Un dedo mueve la vista también en Construir**, como en los juegos de móvil: un
     arrastre solo coge la pieza que está elegida (el mueble levantado o el plano de una
     habitación de tamaño fijo). Para mover otro mueble se toca primero y luego se arrastra.
     En «Libre» un dedo dibuja la habitación y dos mueven la vista. La barra flotante de la
     pieza (girar, quitar, aceptar) se pone debajo si no cabe encima, para no tapar la pieza.
   - ✅ **Ilustraciones de las habitaciones**: cada tarjeta de Construir → Habitaciones lleva
     un dibujo de la habitación (comedor con su mesa, cocina con fogones y campana, despensa
     con estanterías, baños, ropero, barra de bar y despacho) en vez del recuadro con el
     nombre. Están en `game/ui/art/habitaciones/<id>.svg`; una habitación nueva sin dibujo
     sigue saliendo con el recuadro de su color.
   - ✅ **Modo construir más cómodo en el móvil** (como los Sims y los juegos de ciudades):
     al entrar, la cámara encuadra el local entero en el hueco que deja libre el panel; el
     catálogo se **pliega** con un toque en el asa (quedan las pestañas y «Listo»); mientras
     se arrastra un mueble o se dibuja, el panel se vuelve casi transparente; cabecera en una
     sola línea («Construir y decorar», tiempo parado, Ambiente, Modo libre); y al cambiar de
     pestaña se suelta lo que se tenía en la mano.

4. ✅ **Decorar y Construir, dinámico y flexible** (estilo de los juegos de vida y
   construcción para móvil). La hoja de abajo se separa en **Decorar** (Mesas, Decoración,
   Luces, Cocina, Suelos, Paredes, Ventanas, Cuadros) y **Construir** (Habitaciones,
   Muros, Fachada, Ampliar local).
   - **Decorar**: tocar un mueble lo **levanta** (desaparece de su sitio y queda el fantasma);
     se **arrastra con el dedo** por el local (o se toca el suelo para llevarlo allí). Junto
     al mueble flotan tres botones redondos: **girar**, **aspa roja** (el nuevo se descarta;
     el del local se vende, diciendo cuánto se recupera) y **tic verde** (comprar aquí o
     dejarlo en su sitio nuevo; apagado si el sitio no vale, con el motivo en rojo). "Dejarlo
     como estaba" lo devuelve sin cambios. Arrastrar un mueble del local lo coge directamente.
   - **Construir**: las habitaciones y paredes se dibujan arrastrando (o tocando dos puntos) y
     quedan como **plano** en verde o rojo con su precio, con el aspa roja y el tic verde al
     lado; no se construye nada hasta aceptarlo.
   - **Ampliar el local** (solo si es comprado): hace falta una **licencia de obras** del
     ayuntamiento. Cada barrio pone sus condiciones (tasa, días de respuesta, probabilidad de
     aprobarla, cuánto deja crecer y el motivo típico de denegación): universitario 350 €,
     2 días, casi siempre; acomodado 900 €, 5 días, la mitad de las veces y poco crecimiento
     (los vecinos alegan); alternativo 450 €, 3 días (edificios protegidos); oficinas 600 €,
     2 días. La respuesta llega al cerrar el día; si la deniegan hay que esperar 2 días para
     volver a pedirla. Con la licencia aprobada aparecen **flechas azules** en las paredes del
     lado abierto y abajo: se **arrastran hacia fuera** y se ve en verde lo que crece, con el
     precio (terreno al precio por casilla del local + 90 € de obra por casilla). Con el tic
     verde se hace la obra: en un local diáfano las columnas nuevas se añaden a la derecha y
     las filas nuevas justo encima de la franja de la entrada (lo que cruza esa línea, como
     una habitación o un tabique, se alarga) y todo lo construido se traslada a su sitio. La licencia se gasta, los
     impuestos (IBI y tasas) suben con la superficie, y la obra se hace con el local vacío.
     Si algo estorbaría (un mueble o una habitación sobre un puesto nuevo del personal), lo
     dice para moverlo antes.

#### Personal y roles
El gestor contrata entre 3 candidatos nuevos cada día y asigna a cada empleado uno de
estos roles según sus características (velocidad, trato, habilidad): **cocina**, **sala**
(toma nota, sirve y cobra), **barra**, **acompañar** a los clientes a la mesa y
**limpieza**. Cada uno solo hace las tareas de su rol; si nadie acompaña o limpia, lo
hace la sala. El módulo Personal del ordenador muestra la aptitud de cada uno para cada rol.
4. **Nuevas necesidades**: aseos para clientes, sala de descanso para el personal.
5. **Vida visual**: día y noche, luces, fachada y calle según el barrio, sonido.
6. **Empezar de cero**: elegir un local vacío del barrio (tamaño, forma, precio) y montarlo.
   - ✅ Primer paso: tras elegir barrio se **compra un local** (5 tamaños, de 12×10 a 21×18
     casillas, ampliables con obras hasta 28×22) con un presupuesto inicial de 66.000 € igual para todos; el precio del local
     se multiplica por lo caro que es el suelo del barrio. El local es un **espacio diáfano
     y en bruto**, como un solar de los Sims: solera de hormigón, paredes de bloque sin
     enlucir y sin ventanas; solo trae el hueco de la puerta a la calle. Suelos, pintura y
     ventanas los pone el jugador (el ambiente parte por debajo del de un local acabado y
     sube al arreglarlo). El jugador decide dónde van la cocina, la despensa, el
     despacho y el resto de habitaciones construyéndolas (con su equipo básico de un gesto);
     los puestos de espera de la sala y del gestor se buscan solos junto al pase y la entrada.
     La carta determina si hace falta una cocina con despensa o basta con una barra.
     Arriba se indica lo que falta para abrir.
   - ✅ Sin nada de serie: ni toldo ni cartel (se eligen en Construir → Fachada) y la
     puerta de la calle se puede llevar a cualquier punto de la fachada.
   - Pendiente: contratar personal desde cero, terraza, doble planta y solares sin edificio
     en los que también se levanten las paredes de fuera.

Lo aprendido en el paso 1: los pasillos de una casilla provocaban atascos sin fin. Ahora,
cuando dos personas se encuentran de frente en un pasillo estrecho, una cede el paso
(personal > gestor > clientes) metiéndose en un hueco fuera del camino del otro, y quien
está parado sin hacer nada busca un hueco aunque no esté justo al lado.

- Rejilla isométrica. Zonas: comedor, cocina, almacén, cámara frigorífica, barra,
  baños, terraza, vestuario.
- **Mobiliario y equipamiento** con: precio, calidad, capacidad, consumo eléctrico,
  desgaste y probabilidad de avería.
- **Decoración**: suma *ambiente* por estilo (rústico, moderno, japonés...). El estilo
  coherente con el tipo de cocina da un bonus.
- **Flujo**: la distancia real entre cocina, pase y mesas afecta a los tiempos de
  servicio (los camareros caminan de verdad por el mapa).

### 5.4 Personal
- Puestos: jefe de cocina, cocinero, ayudante, friegaplatos, camarero, jefe de sala,
  barman, limpieza, encargado.
- Atributos (0-100): **habilidad**, **velocidad**, **trato al cliente**, **higiene**,
  **resistencia**. Estado: **moral**, **cansancio**.
- Contratación: candidatos con CV y expectativa salarial; entrevista revela
  atributos parcialmente.
- Turnos y horarios, horas extra, vacaciones, bajas, formación, despidos
  (con coste de indemnización), conflictos entre empleados.

### 5.4.1 Empiezas solo: el gestor lo hace todo
Al comprar un local no hay plantilla. Tú cocinas (tarea «cocinar»: vas al fogón, pones los platos y se hacen solos), sirves, limpias y haces los pedidos. Modos de cobertura: sala, limpieza, cocina o todo. Al contratar, cada puesto libera esa parte de tu trabajo. El rol **Compras** automatiza los pedidos con un 3–12 % de descuento.

#### Cocinar tú: preparar, fuego, recoger
Cada plato que cocina el gestor pasa por tres pasos. **Preparar** (≈15 % del tiempo del plato, con él delante en el fogón; si repite el mismo plato seguido va un 40 % más rápido). **Al fuego**: se hace solo en el fogón/horno/plancha, y mientras tanto puede atender otra cosa; caben tantos platos a la vez como su habilidad y el equipo permitan. **Recoger**: al terminar el plato espera; si el gestor pasa a menos de 2 casillas lo saca, y con un plato listo deja lo que va a hacer (salvo servir o cobrar) y vuelve. Tras 4 min el plato empieza a pasarse (−3 de calidad por minuto) y a los 14 min se quema: se tira, se gastan de nuevo los ingredientes y hay que repetirlo. Los cocineros contratados no tienen estos pasos: son profesionales y están siempre pendientes. **Lo que se ve** sale de `cocina_pasos.json`: cada receta tiene sus pasos (dónde se pone, qué gesto hace y qué se lee en su ficha), iguales para el gestor y los cocineros, y no cambian lo que tarda el plato. El gestor hace los primeros mientras prepara y, con platos al fuego y sin otra tarea, se queda pendiente del que antes acaba.

### Ordenador del despacho (interfaz)
Ocho secciones en el orden en que se necesitan, con atajo de teclado (1-8) y Esc para levantarse: **Resumen**, **Carta y precios**, **Despensa**, **Cocina**, **Horario**, **Personal**, **Barrio** y **Finanzas**.
- **Resumen**: cifras grandes (caja, balance de hoy, reputación, clientes) y una lista **«Qué hacer ahora»** (urgente / aviso / info) con un botón que lleva a resolver cada cosa: hacer la carta, pedir a proveedores (se pide desde ahí mismo), poner mesas o comprar equipo de cocina (abre Construir en la pestaña correcta), revisar el horario o la licencia, descansar, contratar.
- **Avisos en las pestañas**: un número rojo (urgente) o naranja (aviso) en cada sección con algo pendiente.
- Todo va en tarjetas con columnas con título, botones − / + grandes y estados de color (Listo, Falta horno, Sin ingredientes). Cada acción deja un mensaje abajo («Pedido hecho: llega mañana a las 11:00»).
- **Carta**: precio frente al normal del barrio, coste, margen en € y %, estado de cada plato; platos para añadir con lo que necesitan; equipo de cocina con botón para comprarlo.
- **Despensa** (`ui/pantry_section.gd`): el pedido arriba con su coste y cuándo llega, las cajas por guardar, a qué proveedor se compra cada reparto, lo que ocupan la nevera y el almacén, y el inventario de ingredientes: cuánto hay, cuánto dura, cuánto se quiere tener y para qué platos sirve. «Raciones por plato» recalcula toda la lista de la compra de golpe.
- **Cocina** (`ui/kitchen_section.gd`): el inventario de platos (hechos, en marcha, por cocinar y cuántos se quieren tener), el botón para encargar una tanda, quién está cocinando qué, y los que se hacen al momento con las raciones para las que hay género.
- **Horario**: día a día con interruptor y horas, gente esperada, y horarios rápidos (mediodía, comidas y cenas, todo el día).
- **Finanzas**: entradas y salidas de hoy por categoría, gastos fijos diarios e historial de los últimos días.
- El tiempo sigue corriendo (lo dice la cabecera) y hay botón de pausa; las secciones que cambian solas se refrescan cada segundo sin perder la posición.

### 5.4.2 Planificador semanal
Módulo «Horario» del ordenador: por cada día de la semana, abierto/cerrado, hora de apertura, hora de cierre (mín. 8 h, máx. 20 h) y última entrada, con una estimación de afluencia por día. Los días cerrados no entra nadie ni hay inspecciones, pero se pagan alquiler y nóminas.

### 5.5 Proveedores e inventario
El camino de la comida, de principio a fin: **carta → pedido → cajas → despensa → tanda →
nevera → último toque → mesa**. Datos en `proveedores.json` y `despensa.json`; lo que dura y
ocupa cada ingrediente, en `ingredients.json`.

- **Proveedores** (`simulation/suppliers.gd`): cuatro repartos (frutas y verduras; carne y
  pescado; huevos, lácteos y despensa; bebidas y café) y en cada uno se elige a quién se
  compra. El primero es **el de siempre** (precio base, no falla). Los baratos (−15 a −20 %)
  quitan calidad a los platos y a veces traen un producto a medias (y lo cobran a medias);
  los buenos (+30 a +35 %) la suben (+6 a +8) pero piden un **pedido mínimo**: por debajo se
  pagan 12 € de portes. El margen de la carta sale de los precios del proveedor elegido.
- **Lotes** (`simulation/pantry.gd`): cada entrega guarda su día y su calidad; se gasta
  primero lo más antiguo. Lo que caduca se tira al cerrar (**merma**, sale en el informe).
- **Sitio**: nevera y almacén aparte, en kg o litros. De base caben 20 en frío y 45 en seco;
  la nevera industrial suma 40 en frío y alarga lo fresco 2 días, la estantería de despensa
  60 en seco, y cada casilla de almacén 8. Lo que no quepa al cerrar se tira.
- Cada tramo de barra añade al espacio del local 18 litros de frío, 12 kg de seco y
  6 raciones preparadas. Sin despensa, las cajas se llevan al mostrador. Allí se enfrían
  el agua, los refrescos y las bebidas de espera. Se mantiene la caducidad de cada producto.
- Por hacer: congelado, y robos (con baja moral).

#### Servicio de bar

Los taburetes junto al mostrador son plazas para comer y beber. Con carta de bar,
los clientes pueden hacer su pedido, consumirlo y pagar allí mismo. Se reservan juntas
las plazas de cada grupo y varios grupos pueden compartir una fila. Las mesas son
opcionales. Quien viene solo prefiere la barra. Los grupos eligen una mesa si caben
en ella y, en su defecto, tantos taburetes juntos como necesiten.
Los pedidos de la carta cuentan como ventas, con su precio y su consumo de género.
Las copas de espera del restaurante se contabilizan aparte.
El mostrador también abastece a las mesas sin necesidad de instalar taburetes.
El límite de un grupo viene dado por la mayor mesa o fila de taburetes contiguos.

Al tocar la barra se accede a **Carta y precios**, **Pedidos** y **Vitrina y tandas** sin
pasar por el despacho. La carta rápida suma los ingredientes compartidos al calcular
la compra. Bebidas, aceitunas, frutos secos, pan con aceite y pinchos de queso se
descuentan al pedir. El fogoncillo admite tortilla, bravas y croquetas. El gestor o
un cocinero pueden hacerlas al momento o por tandas. Cada tanda consume sus ingredientes
una sola vez. Al pedir una tapa preparada se retira la ración más antigua y se sirve
directamente. La vitrina muestra las existencias listas y las salidas del día.

### 5.5.1 Pedidos y cajas
Sin nadie en Compras, los pedidos los haces tú desde «Despensa» en la oficina o
«Pedidos» en la barra. Eliges cuánto quieres tener de cada ingrediente y pides.
El encargo llega a las 11:00 del mismo día si aún no han dado o del siguiente si ya
han pasado. A las 10:00 hay un aviso si falta género.

El pedido se queda en **cajas** en la entrada: de cartón (al almacén) y blancas con tapa azul
(a la nevera). Las guardan quienes llevan Compras, la limpieza o la sala (en un rato libre), o tú:
tocando las cajas o desde el ordenador; al acabar vuelves a lo que estabas haciendo. El género se puede usar aunque siga
en cajas (nadie se queda sin cocinar por eso), pero lo frío que pase **3 horas** sin guardar
pierde un día de vida.

### 5.5.2 Platos hechos por adelantado
`simulation/prepared_dishes.gd`. Muchos platos se pueden dejar hechos («tanda» en
`recipes.json`): croquetas, tortilla, macarrones, tarta, flan... Otros, como el entrecot, se
hacen siempre al momento.

- Se dice **cuántas raciones se quieren tener hechas** de cada plato (hay un botón que lo
  sugiere por lo que se vende) o se encarga **una tanda suelta**.
- La cocina las prepara cuando no hay comandas, desde las 8:00, y siempre deja un hueco libre
  por si entra una. Hacer una tanda cunde mucho más que ir de uno en uno (+15 % de tiempo por
  ración extra).
- Hay sitio para 12 raciones de base, 24 más por nevera industrial y 6 por tramo de barra.
  Aguantan de 1 a 4 días según el plato. Lo pasado se tira al cerrar.
- En el restaurante, al pedirlo una mesa solo le falta el **último toque** (de medio minuto
  a 4), con 3 puntos menos de calidad que recién hecho. Las tapas de vitrina salen al momento.
- Sin cantidades ni encargos, todo se cocina al momento, como siempre: adelantar es una
  ventaja, no una obligación.

### 5.6 Carta y cocina
- Tipos de cocina: mediterránea, italiana, japonesa, mexicana, hamburguesería,
  alta cocina...
- **Receta** = ingredientes + cantidades + tiempo de preparación + dificultad +
  equipamiento necesario.
- **Escandallo**: coste de materia prima por plato calculado automáticamente con
  los precios reales de compra. Muestra margen y % de coste.
- Popularidad de cada plato (ingeniería de menú: estrellas, caballos, puzzles, perros).
- Alérgenos, menú del día, platos de temporada.

### 5.6.0 La carta la haces tú
Al empezar no hay carta ni existencias. En «Carta y precios» eliges los platos y las
bebidas, ajustas sus precios y ves el coste, el margen y lo que falta. Cada opción que
añades incorpora sus ingredientes a la lista de la compra para unas 20 raciones. Al
retirarla se quitan los que ninguna otra receta usa. Las copas de espera tienen su
propio objetivo de compra. Para abrir basta con una bebida o un plato en la carta
y el local preparado para servirlo.

### 5.6.1 Muebles y electrodomésticos de cocina
La zona Cocina es equipable (pestaña «Cocina» en construcción): fogón, horno, plancha, nevera, mesa de acero, fregadero, lavavajillas y campana. Cada receta exige equipo (tortilla/paella: fuego; pollo: horno; entrecot: plancha; flan: nevera; macarrones: fuego+horno); sin él, el plato no se cocina. Fogones/hornos aumentan la capacidad simultánea, la mesa acelera, fregadero/lavavajillas/campana mejoran la limpieza.

### 5.7 Clientes
- Son los vecinos del barrio (apartado 5.1.1): perfil, rasgos, presupuesto, gustos,
  **paciencia** y memoria. Además: críticos de incógnito, cumpleaños, familias con niños.
- **Satisfacción** (primera versión de la fórmula, a equilibrar):

  ```
  satisfacción = 0.35·comida + 0.20·tiempo_espera + 0.15·trato
               + 0.10·ambiente + 0.10·limpieza + 0.10·relación_calidad_precio
  ```

- Resultado: propina, reseña (1-5 ★) y probabilidad de volver.

### 5.8 Reputación y marketing
- Nota media online + boca a boca por barrio.
- Campañas: redes sociales, folletos, influencers, ofertas.

### 5.9 Finanzas
- Caja, cuenta de resultados diaria/mensual, balance.
- Fijos: alquiler, suministros, seguros, licencias, nóminas, Seguridad Social.
- Variables: materia prima, mermas, reparaciones.
- IVA e impuesto de sociedades simplificados. Préstamos con interés.

#### Dificultades económicas y bancarrota (realista y gradual)
Cerrar definitivamente es el final de un largo camino, con margen para reaccionar:
1. **Pérdidas**: los informes avisan y explican el porqué (ventas, costes, mermas…).
2. **Medidas del gestor**: comprar menos materia prima o más barata, cambiar a una carta
   más económica, recortar personal (con indemnización) y **ponerse él mismo a trabajar**
   cubriendo un puesto (camarero, cocina) para ahorrar un sueldo.
3. **Financiación**: préstamos del banco con interés y cuotas; el límite depende de la
   solvencia y del historial del restaurante.
4. **Impagos**: si no llega el dinero, los proveedores dejan de servir a crédito, los
   empleados sin nómina se marchan y las deudas crecen.
5. **Cierre temporal**: se puede cerrar el local unos días para cortar gastos, a costa de
   perder clientela y reputación.
6. **Bancarrota**: si el endeudamiento pasa el límite y no hay forma de pagar, se declara
   la bancarrota y termina la partida.

### 5.10 Eventos y problemas
Ejemplos: inspección de sanidad, avería del horno o de la cámara, proveedor que no
entrega, empleado enfermo, intoxicación, visita de un crítico, ola de calor,
subida de precios, competidor que abre al lado, fiesta local, obras en la calle.
Cada evento: condiciones de aparición, probabilidad, efecto y opciones de respuesta.

### 5.11 Progresión (orgánica)
- Sin misiones ni objetivos obligatorios: se progresa porque el negocio va bien.
- La reputación y la caja abren puertas: proveedores mejores, críticos, ampliar el
  local, mudarse a un barrio mejor, segundo local (fase avanzada).
- Historial del restaurante con hitos espontáneos (primer 5/5, primer mes en positivo…).

---

## 6. Arte y sonido

![Personaje de referencia](arte/personaje_referencia.png)

- **Referencias: Tiny Glade y Brushland** (diciembre 2026). El juego se ve como un cuadro
  amable, no como plástico:
  - **Pinceladas en cada superficie** (`PaintLook`, `scenes/world3d/texturas/`, pintadas con
    `tools/texturas/pintar.py`) y luz envolvente. Va en los materiales, nunca en un filtro a
    pantalla completa: en el móvil costaría demasiado.
  - **Luz** (`data/iluminacion.json`): sol cálido, sombras azuladas en las que se sigue viendo
    todo, sin negros puros ni blancos quemados. La noche es azul de luna.
  - **Entorno** (`Meadow`): prado con hierba y flores que mueve el viento, árboles y arbustos de
    hojas y calle de adoquines, deshaciéndose en la bruma. La hierba depende del ajuste «Efectos».
- **Mundo 3D con cámara isométrica ortográfica** (se ve en diagonal, como un juego
  isométrico clásico, pero con volumen, luces y sombras reales). 1 celda = 1 metro.
- **Personajes**: todos siguen el estilo del gestor (imagen de arriba): cuerpo blanco
  redondeado tipo "judía", visor negro con ojos luminosos, manos y pies ovalados, sin
  boca. Aspecto de vinilo mate, colores suaves.
  - El **gestor** es el protagonista: blanco puro, algo más grande, saluda a los clientes.
  - **Variantes por puesto**: cocinero (gorro y pañuelo), camarero (pajarita y delantal);
    clientes con tono pastel y complementos (gorra, lazo, bufanda).
  - **Expresiones con los ojos**: feliz (^ ^), normal, enfadado y parpadeo. Reflejan el
    ánimo del cliente.
  - Animaciones por código: andar con balanceo, sentarse, comer, cocinar, llevar platos,
    saludar.
  - Pendiente: versiones masculinas y femeninas, más ropa y peinados; sustituir las formas
    básicas por modelos 3D definitivos (Blender) manteniendo el mismo estilo.
- Música ambiente distinta para planificación y servicio; efectos de cocina y sala.

## 7. Interfaz (móvil)

### Estética de la interfaz

Claro, cálido y redondeado, como en las maquetas de referencia (elegir barrio, Oficina,
vista del local y modo Construir). Todo sale de `game/ui/ui_style.gd` (`UiStyle`), que
también rellena el tema global al arrancar.

- **Letra**: Nunito (600–900), en `game/ui/fonts/` (licencia OFL).
- **Colores**: los menús son **blancos y azules**, elegantes y sobrios: texto azul marino
  (`#24324d`), tarjetas blancas con borde suave y sombra, fondos azul muy claro
  (`#f5f9ff`, `#e6f0fd`), y el **azul** (`#4a8fe8`) para botones principales, pestañas y
  selección. Verde para dinero y confirmar, naranja y rojo solo para avisos y errores.
  Cada barrio conserva su color en las barras de su tarjeta.
- **Iconos**: SVG de trazo blanco en `game/ui/icons/`, teñidos por código.
- **Piezas**: píldoras blancas (fecha, dinero, reputación, energía), chips con icono,
  barras por segmentos, recuadros de cifras y botones con un borde inferior más grueso.
- **Oficina**: panel blanco azulado con tarjetas blancas, la pestaña elegida en azul.
- **Ilustraciones**: las cabeceras de las tarjetas de barrio (`game/ui/art/`) son de
  momento recortes de la maqueta; hay que sustituirlas por arte definitivo.

### Pantallas

- **HUD superior**: fecha y hora, velocidad (pausa, normal, rápido, muy rápido), dinero,
  reputación y energía del gestor. Debajo, el estado del servicio (abierto o cerrado y
  clientes) y la píldora del gestor (qué está haciendo; al tocarla, hablas con él).
- **Barra inferior**: Construir · Personal · Carta · Cocina · Oficina · Barrio. Personal,
  Carta, Cocina, Oficina y Barrio mandan al gestor al ordenador y abren esa sección; la Oficina muestra
  cuántas cosas hay pendientes.
- **Elegir barrio / local**: tarjetas blancas con ilustración, barras por segmentos
  (locales, afluencia, competencia, ticket medio), chips con los datos del barrio y una
  barra inferior con el presupuesto y el botón amarillo.
- **Modo Construir y Decorar**: cabecera arriba a la izquierda, hoja blanca abajo con el
  selector Decorar / Construir y las pestañas de icono de cada uno, una barra con lo que
  pasa y, junto al mueble o al plano, botones redondos flotantes (girar, aspa roja, tic
  verde). Al ampliar, flechas azules redondas en las paredes que se arrastran.
- **Avisos**: píldoras blancas con una campana amarilla; tocarlas lleva la cámara al sitio.
- **Cierre del día**: tarjeta blanca con las cifras del día, lo que salió mal y la caja.
- Gestos: arrastrar para mover la cámara (con deslizamiento al soltar), dos dedos para
  mover, pellizcar y girar a la vez, tocar para seleccionar.
- Botones de al menos 48 dp; zonas seguras de *notch* respetadas.
- El juego es apaisado (1920 × 1080); las maquetas de referencia son verticales, así que
  la disposición se adapta a horizontal.

---

## 8. Arquitectura técnica

```
game/
  simulation/   Lógica pura (sin gráficos): reloj, economía, clientes, cocina...
  data/         JSON con el contenido: ingredientes, recetas, muebles, eventos...
  scenes/       Escenas visuales (mundo isométrico, personajes)
  ui/           Interfaz (HUD, menús de gestión)
  assets/       Gráficos, animaciones, sonido
  tests/        Pruebas automáticas de la simulación
```

Reglas:
1. **La simulación no conoce la parte visual.** Las escenas leen el estado de la
   simulación y escuchan sus señales.
2. **Todo el contenido es dato.** Añadir un ingrediente o una receta es editar un
   JSON, no programar.
3. **La simulación se puede probar sin pantalla** (`game/tests`).

---

## 9. Hoja de ruta

Principios: primero **lo jugable con gráficos provisionales**; pronto un **corte
vertical** para fijar el aspecto final en un móvil real; el arte en cantidad, después.
Cada hito termina en algo que se prueba en el móvil.

| Hito | Contenido | Pregunta que responde |
|---|---|---|
| 0 · Base | Motor, web, pruebas, simulación del servicio, vista 3D, cámara, personajes provisionales | ✅ hecho |
| 1 · Primer juego de verdad | **Gestor controlable** (andar, usar objetos, cola de órdenes); **despacho con ordenador** que abre la gestión: carta y precios (con escandallo), personal (candidatos, contratar, despedir, sueldos), pedidos y almacén; **guardar/cargar**; informes que explican resultados; consecuencias reales (caja negativa, deudas) | ¿Es divertido decidir? |
| 2 · Corte vertical | Gestor y camarero con modelo 3D definitivo, un local con aspecto final, estilo final de la interfaz, sonido básico, primera APK de Android | ¿Se ve y funciona bien en un móvil real? ¿Cuánto cuesta producir arte? |
| 3 · Construcción | Editor del local: mover/comprar mesas, cocina y decoración; ambiente; ampliar el local | ¿Es divertido montar y mejorar el local? |
| 4 · Profundidad | Proveedores y caducidad, perfiles de cliente, moral/cansancio/turnos del personal, **delegar** (encargados), eventos, finanzas mensuales y préstamos | ¿Aguanta semanas de juego? |
| 5 · Evolución larga | Ciudad y barrios, mudanzas, alquilar/comprar, segundo local, historial y estaciones | ¿Aguanta meses de juego? |
| 6 · Contenido y arte | Variedad de personajes (masculino/femenino, ropa, puestos), recetas, tipos de cocina, muebles | — |
| 7 · Lanzamiento | Tutorial, equilibrado, monetización, beta con jugadores, tiendas | — |

---

## 10. Estado actual

**Durante el turno** se registran esperas, pasos previstos y reales, tiempo
de transporte, entregas por hora y molestias de los clientes. Desde la barra
y la oficina se consulta **Turno**. Al cerrar, **Servicio** conserva las cifras
de la jornada. Los equipos en uso, las conversaciones, el sol, la sombra y la
distribución del local influyen en la comodidad, la sed y el esfuerzo del personal.
La gramola y la chimenea se controlan desde el panel. El editor permite comparar
mapas de ambiente, ruido y temperatura con el local lleno.

**Vajilla, carta y compras.** Hay 24 vasos y 24 platos iniciales, recogida,
lavado manual, máquinas con ciclos y compra de lotes. La carta cruza los
ingredientes con ocho perfiles alimentarios. Hay ensalada de la huerta, café
solo y cortado. Las compras pueden basarse en 28 días de raciones entregadas,
peticiones sin género y merma. Aplicar una previsión solo afecta al próximo
reparto y respeta las cantidades fijadas por el jugador.

**Antes de abrir**. En **Construir → Revisar**, el montaje, las existencias,
el personal y los recorridos se comprueban con la carta actual. Se distingue
entre lo que impide abrir y los avisos de servicio. La ruta de una bandeja mixta
pasa por la barra y después por el pase. En **Pedidos** se puede fijar la
cantidad de cada ingrediente o volver al cálculo según la carta. Las reservas
sin empezar conservan su lote al cancelar. La [guía de servicio](SERVICIO.md)
recoge los criterios de diseño, las referencias y los límites de la simulación.

**Construcción manual**. En **Muros** se dibuja el edificio por rectángulos
contiguos, se abre un patio interior y se añaden terrazas. En **Habitaciones**,
una zona abierta permite agrupar una barra y mesas sin tabiques. Si el jugador
instala una cocina de 20 m² dentro de un comedor de 100 m², quedan 80 m² de
comedor. La sala puede contener varios cuartos sin solaparse. Recupera la
superficie y el suelo al retirarlos. El plano y la vista 3D muestran el área útil.

Los planos anticipan cambios de material, acceso, coste y devolución. Las puertas
se pueden abrir, trasladar conservando su modelo o tapiar. El derribo actúa por
tramo, línea o arrastre. Se comprueban las rutas de clientes y personal y el
acceso a habitaciones sin equipar. La temperatura se calcula según la cubierta
en cada mesa. Las partidas sin planta a medida conservan el criterio de la
mayoría de vallas en el contorno libre.
La [guía de Muros](CONSTRUCCION.md#qué-elegir-en-muros) detalla las alternativas.

**Reforma y servicio de bar**. El jugador puede estirar y reducir habitaciones por sus
cuatro lados, reaprovechar paredes y puertas, alternar entre sala, terraza y galería,
copiar mobiliario y rehacer operaciones. Hay cuatro conjuntos nuevos de mesas y una
carta de bar que permite abrir sin mesas ni despensa y añadir un fogoncillo para tapas calientes.
**Pruebas → Solo barra** muestra el servicio completo en los taburetes.
La [guía de construcción](CONSTRUCCION.md) explica los casos de uso y las pruebas de recorrido.

Hecho (hito 0):
- Clientes en grupos (1-4) que llegan por la calle según la hora (picos de comida y cena),
  hacen cola, se sientan, piden, esperan, comen, piden la cuenta, pagan y se van.
- Paciencia por fase: si esperan demasiado se enfadan y, al doble, se marchan.
- Camareros con prioridades (servir > cobrar > tomar nota) que caminan esquivando mesas (A*).
- Cocineros que preparan varios platos a la vez; su habilidad marca la calidad.
- Inventario que se gasta con cada plato y pedido automático diario a las 11:00.
- Satisfacción (apartado 5.7), propinas, reputación que atrae más o menos clientes.
- Informe de cierre del día. Vista 3D isométrica con personajes al estilo del gestor.

Hito 1 en curso:
- ✅ Gestor controlable: tocar el suelo para que vaya andando, tocar el ordenador para
  usarlo; las órdenes dadas en pausa se ejecutan al reanudar.
- ✅ Despacho con ordenador; al sentarse se abre la gestión (Resumen en directo; Carta,
  Personal, Pedidos y Finanzas por hacer).
- ✅ Nadie atraviesa nada: gestor, empleados y clientes caminan de casilla en casilla
  reservando la siguiente; rodean muebles y sillas (salvo la suya al sentarse), esperan
  si alguien les corta el paso, buscan otro camino, piden paso a quien está parado sin
  hacer nada (se aparta) y, si se encuentran de frente en un pasillo, uno se aparta.
  La cocina tiene puerta y la gente que pasa por la calle respeta la cola.
- ✅ Hablar con la gente: tocar a un cliente o a un empleado hace que el gestor vaya
  hasta él y se abra un cuadro de diálogo. Lo que dicen sale del estado real (esperas,
  lo que han comido, precios, trabajo pendiente). Los camareros se paran a hablar.
  De momento hablar solo informa; más adelante tendrá efectos (ánimo del cliente,
  moral del empleado, quejas, propinas…).
- ✅ Hablar tiene efectos: disculparse (más paciencia), invitar (cuesta dinero, sube mucho
  la valoración), preguntar qué mejorar (responden con lo peor real de su visita),
  compensar a quien se va enfadado. Empleados con ánimo (rapidez, trato, calidad):
  felicitar lo sube; meter prisa acelera pero desanima.
- ✅ Nuevas tareas de sala: acomodar a los clientes (ya no se sientan solos), recoger las
  mesas sucias (sin recoger no se puede sentar nadie) y fregar manchas. La limpieza del
  local baja con manchas y mesas sucias, y los clientes lo notan.
- ✅ El gestor trabaja: tareas sueltas desde la conversación (acompañar, tomar nota,
  servir, cobrar), tocar una mesa sucia o una mancha para limpiarla, o tocarse a sí
  mismo para ponerse a atender mesas o a limpiar de continuo.
- ✅ Vida en la sala: bocadillos con iconos (reloj, ?, cubiertos, €, corazón, !, tarta,
  lápiz) teñidos según el ánimo; clientes que levantan la mano si llevan rato esperando;
  quejas en voz alta que molestan a las mesas cercanas; niños que se levantan a
  corretear mientras esperan la comida.
- ✅ Eventos con aviso en pantalla (tocarlo lleva la cámara allí): platos que se caen
  (más con prisa o desánimo; se repite el plato y mancha el suelo), clientes habituales
  (les alegra que el jefe les salude), críticos de incógnito (su reseña pesa mucho) y
  cumpleaños (se puede invitar a la tarta).
- ✅ Cansancio del gestor: energía que baja con el día (más andando y mucho más
  trabajando); por debajo de la mitad va más lento y trata peor, y agotado no puede
  trabajar. La cafetera de la barra la recupera y la noche la repone del todo. Se le
  nota en la cara (ojos entornados, "Zzz").
- ✅ Ritmo más pausado (sin cambiar el reloj): la gente camina un 25 % más despacio, los
  clientes tienen 1,6 veces más paciencia, llegan un 25 % menos por hora, y el gestor y
  los empleados se cansan/desaniman la mitad de rápido.
- ✅ El gestor siempre puede ayudar a los clientes que llegan: acompañarles a una mesa
  (aunque aún estén llegando o un camarero ya fuera a por ellos: le releva), prepararles
  una mesa sucia o tranquilizarles si no hay ninguna libre.
- Pendiente de equilibrar: con el ritmo más pausado se atiende a menos clientes y el día
  sale con pérdidas; se ajustará con la carta y los precios, sueldos y alquiler.
- ✅ Barrios y vecinos (apartados 5.1 y 5.1.1): pantalla inicial para elegir barrio,
  vecindario persistente con perfiles, rasgos, gustos y memoria, comportamiento según
  quién es cada cliente, ficha estilo Sims al tocar a alguien, transeúntes por la acera
  y datos del barrio en el resumen del ordenador. En una semana simulada el barrio
  universitario ya da beneficio (alquiler barato) y el acomodado pierde dinero hasta
  que se suban los precios: hace falta Carta y precios.
- ✅ Barrios más realistas (apartado 5.1): competencia con rivales, días de la semana y
  estaciones, gente de fuera del barrio con locales más o menos visibles, y normativa
  (licencia, quejas por ruido e inspecciones). Nuevo módulo del ordenador, "Barrio y
  horario", para elegir la hora de cierre y ver rivales, clientela y previsión de la semana.
- ✅ Pantallas de inicio con estilo editorial, sencillo y sobrio: menú principal, «Elige tu
  barrio», «Elige tu local» y «Cargar partida». Papel claro, solo tipografía (Instrument Serif para nombres y
  títulos, Inter para el texto, las dos con licencia OFL en `ui/fonts/`) y líneas finas, sin
  ilustraciones, iconos ni etiquetas de colores. Las piezas comunes (paleta, tipografías,
  cabecera, filas de lista, cifras con medidor, botón) están en `ui/editorial.gd`.
  - Menú principal: «Gastrópolis» en grande y las opciones como una lista (Continuar con el
    día, la hora y el dinero de la última partida; Nueva partida; Cargar partida).
  - Elige tu barrio: lista de barrios con su «desde» y la ficha del elegido (cuatro cifras
    con medidor de rayas, horario, clientela, rivales). El resumen sale de
    `simulation/district_summary.gd`, con sus pruebas.
  - Elige tu local: lista de locales con su precio (los que no llegan, en gris) y la ficha
    con el plano, tamaño, mesas, visibilidad, tasas y la cuenta presupuesto − local = lo que
    queda. Un doble toque en una fila confirma, en las dos pantallas.
  - Cargar partida (desde el menú principal y desde ☰): a pantalla completa, la lista de
    restaurantes a la izquierda y sus guardados a la derecha, cada uno con «Cargar» y
    «Borrar» (borrar pide un segundo toque, en rojo).
- ✅ Modo construcción, paso 1 (apartado 5.3): comprar, colocar, girar, mover y vender
  mesas y decoración, con avisos y sin poder tapar el paso. El ambiente del local sale de
  los muebles. Tráfico más robusto en pasillos estrechos.
- ✅ Decorar y Construir más dinámicos (apartado 5.3, paso 4): coger y arrastrar muebles con
  tic verde y aspa roja, planos de habitaciones por aceptar, y ampliar el local comprado
  con licencia de obras arrastrando sus paredes.
- ✅ Locales más grandes: los cinco que se venden miden bastante más (de 12×10 a 21×18
  casillas; antes, de 9×8 a 16×14) **por el mismo precio**, y con obras se llega a 28×22. Al
  comprar se anuncian las mesas de 4 que caben de verdad (de unas 8 a unas 30). Lo que frena
  un local grande es llenarlo: levantarlo, amueblarlo y el personal. Las partidas ya
  empezadas conservan el tamaño de su local. El restaurante montado también crece: de 12×10 y 6 mesas a
  16×13 y 12 mesas, con una camarera más (`planos_antiguos.json` guarda el plano de antes para
  las partidas empezadas con él).
- ✅ Gráficos de las salas, primera mejora: sillas tapizadas con patas y respaldo, mesas de
  pie central con florero, plantas y árboles con flores, lámparas de latón, banco corrido,
  paredes con rodapié, zócalo y moldura, barra de madera con encimera de mármol y luz
  cálida, fogones con ollas y campana, almacén con estanterías, y toldo a rayas. Fuera, lo
  mínimo para situar el restaurante: césped liso, una calle estrecha con su acera, bordillo y
  farolas, tres árboles y dos arriates de flores. El césped y la calle siguen más allá de lo
  que alcanza la cámara, así que nunca se ve hueco vacío alrededor (antes era una maqueta
  recortada sobre el cielo). La cámara empieza con el local **llenando la pantalla, sea del
  tamaño que sea**, y vuelve a ese encuadre al salir de Construir; alejarse tiene tope según
  el tamaño del local: cabe entero, y poco más.
- ✅ Cámara giratoria: girando los dos dedos (o con uno quieto y el otro alrededor; Q / E o el
  botón derecho en el ordenador) se gira la vista. Con dos dedos se mueve, se acerca y se gira
  a la vez, como en un mapa (`scenes/world3d/iso_camera.gd`): cada cosa se activa al pasar
  su umbral (el giro, a los 10°, para que un pellizco no gire sin querer) y se calcula desde
  donde empezó el gesto, así el suelo no se escapa de los dedos. El giro y el pellizco se miden
  sobre el suelo, no sobre la pantalla (la vista inclinada achata el suelo en vertical), y los
  grados del umbral se recuperan poco a poco: al rato lo tocado va justo bajo los dedos. Al
  soltar un giro con fuerza sigue girando y frena; después se asienta con suavidad en el
  múltiplo de 45° más cercano (Q / E giran 45° con la misma animación). Al soltar un arrastre,
  la vista sigue deslizando y frena. Con las paredes cortadas, cada lado se baja y se sube con
  dos umbrales distintos, así no parpadea al girar despacio. Con tres dedos, al levantar uno, siguen los otros dos; al
  coger un mueble, un segundo dedo lo suelta y pasa a mover la cámara con los dos. La pared que quedaría delante se recorta a un murete bajo.
  Barra con caja registradora, vitrina con bollería,
  vasos, grifo de cerveza y plantas; tabiques que cierran cocina, almacén y despacho;
  azulejo y baldas con tarros en la pared de la cocina; y dos adornos nuevos de pared en
  Decoración: estante con plantas y plantas colgantes.
- ✅ Acabado gráfico menos "prototipo": suelos continuos sin cuadrícula (la textura se pinta
  en coordenadas del mundo), vinílico liso, sombras de contacto suaves bajo cada mueble y
  sombreado en la base de las paredes, sol con sombras más nítidas y luz de relleno fría,
  mapeo de tonos fílmico, brillo suave en las luces y antialiasing (MSAA 2x).
- ✅ Local diáfano: al comprar el local no hay cocina, despensa ni despacho de fábrica; se
  construyen como habitaciones donde quiera el jugador. La cocina funciona con fogones (un
  cocinero por fogón) y un mostrador de pase en su borde. La cafetera se admite también en la sala y la barra.
  El botón Oficina, sin despacho, lleva a construirlo.
- ✅ Al comprar el local se entra directamente en Construir. Cada habitación (comedor, cocina,
  despensa, baños, ropero, barra, despacho) se dibuja arrastrando y sale con su suelo y sus
  paredes con puerta, pero **sin muebles**: el equipo se compra luego en Decorar (pestañas
  Cocina y Equipo). El mostrador de pase puesto contra la pared de la cocina abre en ella una
  ventanilla. En un comedor dibujado también van mesas.
- ✅ **Solar vacío** (fase 2 del modo construcción de los Sims; `simulation/lot_plan.gd`,
  `lot_builder.gd`, `lot_surface.gd`). El local comprado es un **solar de césped sin paredes**.
  En Construir → Muros se puede dibujar una planta a medida.
  - **Edificio** levanta el contorno y la solera. **Patio interior** descubre solo
    el área elegida. En una reforma se cobran 2 €/m² por descubrir y 5 €/m² por
    volver a cubrir, además de los tramos, puertas y suelos necesarios. Los atajos
    **Todo el solar** y **Patio exterior** permiten completar o convertir la parcela.
  - **Habitación** crea un cuarto con acceso y solera. El mobiliario determina
    el uso de los cuartos libres. **Terraza** reserva un comedor al aire libre.
  - En las plantas a medida, el terreno sin usar queda fuera del cálculo de
    ambiente y limpieza, y de las rutas de servicio. Ampliar la parcela deja el
    edificio en su sitio y el terreno adquirido sigue siendo césped.
  - **Puertas al exterior**: la entrada de un solar es una **puerta de una casilla** (de
    cristal, abierta hacia dentro; `LotPlan.ENTRANCE_WIDTH`), no un hueco de tres. Con la
    herramienta **Puerta** se abre una **puerta trasera** en cualquier pared de fuera (80 €;
    los clientes no la usan) y, si se toca la fachada, **la entrada se muda ahí** (la obra de
    mover la puerta; no se deshace). En la puerta de la calle pueden coincidir dos personas,
    para que nadie parado en ella cierre el local, y quien espera junto a su sitio porque está
    ocupado sigue recordando adónde iba (`Mover.detour_to`).
  - **Modelos de puerta**, como las ventanas (Decorar → **Puertas**; `simulation/door_styles.gd`,
    `data/paredes.json` → `puertas`): paso con marco, arco, madera, blanca lacada, cristal,
    doble de cristal, vaivén, rústica, metálica con ojo de buey, corredera de cristal y cortina
    de tiras. Se elige el modelo y se toca una puerta: interior, trasera o **la de la calle**
    (en un solar). Las que dan al comedor (y la entrada) suman su ambiente. De serie: madera
    dentro y en las traseras, y cristal en la entrada.
  - **Las puertas de dentro se abren solas** cuando alguien va a cruzarlas y se cierran detrás
    (`scenes/world3d/door_leaves.gd`). Con las paredes bajadas se ven cortadas a media altura.
  - **Requisitos para abrir** (en la barra de arriba, «Para abrir: …», y en el ordenador):
    perímetro completo (incluidas las barandillas de terraza) y sin césped dentro. Un
    restaurante necesita una mesa, cocina con fogón y pase y despensa con estantería.
    Para la carta de bar basta con una barra con espacio para servir y una mesa
    o un taburete junto al mostrador. Para las tapas calientes se usa el fogoncillo de la barra o una
    cocina que ya funcione. Las paredes de la derecha y de abajo se bajan cuando tapan la
    vista. Guardado versión 3: las partidas de antes cargan con su edificio cerrado.
- ✅ **Vista de paredes siempre a mano** (`ui/wall_view.gd`): tres botones en el borde
  derecho, jugando y construyendo, como en los Sims: paredes subidas, cortadas (se bajan las
  que tapan la vista) y bajadas. Las tarjetas de construir se deslizan con el dedo y tienen
  flechas cuando hay más (`ui/swipe_scroll.gd`); la cámara ya no se atasca tras dibujar.
- ✅ **Habitaciones libres y habitaciones hechas** (fase 3; `simulation/room_usage.gd`,
  `room_presets.gd`, `data/habitaciones_hechas.json`):
  - Una habitación dibujada con la herramienta «Habitación» **no tiene tipo**: lo deciden
    sus muebles. Un fogón o un pase la hacen cocina; una estantería de despensa, despensa;
    un inodoro o un lavabo, baños; un ordenador, despacho; un perchero, ropero; un mostrador
    de bar, barra. Sin nada de eso es una sala más del comedor (caben mesas). Al quitar su
    equipo vuelve a ser una sala. No se mezclan usos: ni un fogón en unos baños ni una mesa
    en la cocina (hay que vaciarla antes).
  - **Habitaciones hechas** (Construir → Habitaciones, al final): baño individual 2×2, baños
    de mujeres y de hombres 4×3, cocina básica 3×3, cocina amplia 5×3, cocina completa 5×4,
    despensa 3×2, despacho 2×2, ropero 2×2 y barra 5×3. Se toca el suelo, se arrastran para
    moverlas, «Girar» las gira y el tic las pone de una vez con paredes y puerta (si su uso
    las lleva), suelo y equipo básico. El precio del plano es el de verdad: se monta de prueba.
    Quedan como habitaciones libres.
  - Cada una está **pensada a mano** en el JSON (dónde va cada mueble y la puerta) y se gira
    entera, en cuatro cuartos de vuelta: nada queda fuera ni se usa desde el otro lado de la
    pared. Junto a una pared del local se da la vuelta sola para que la puerta mire a la sala.
    Las pruebas las montan todas, en sus cuatro giros y en ocho sitios del local.
  - Cada habitación hecha puede llevar **adornos** (`extras` en el JSON: `sobre:<mueble>` para
    lo que cuelga, `rincon` para lo de suelo): lámpara y planta en el despacho, lámparas de
    bombilla y planta en la barra, planta y papelera en los baños... Se ponen al final y solo
    si caben sin estorbar y se pueden pagar; si no, la habitación sale sin ellos.
  - **Equipo bien colocado** en las habitaciones dibujadas a mano: la casilla de uso de cada
    mueble (la silla del despacho, el sitio de colgar el abrigo...) queda siempre dentro de la
    habitación y ningún otro mueble la tapa. El ordenador va de espaldas a una pared, mejor la
    del fondo; la barra pone los taburetes **pegados al mostrador** y el camarero trabaja
    detrás, entrando por el hueco del final.
  - **Elegir y mover la puerta** (`simulation/room_door.gd`) y **Revisar habitaciones**
    (`simulation/room_review.gd`), también para las partidas donde el despacho salió con la
    silla fuera. Si hay algo mal, se avisa al entrar en Construir y la tarjeta sale la primera.
  - Menú de pruebas → situación **Todas las habitaciones**: una de cada en un salón grande, con
    el despacho estropeado a propósito para probar la revisión.
  - **Pestaña Habitaciones.** Se puede dibujar una habitación a mano o por tamaños,
    delimitar una zona abierta sin muros, reformar, derribar o colocar una
    plantilla equipada. Una habitación libre sin equipo se rotula «SALA».
    La tarjeta **Habitación** también figura en **Muros**, junto a **Edificio**.
  - Las habitaciones de tipo fijo de partidas anteriores siguen funcionando igual (la marca
    `libre` es nueva y opcional).
- ✅ **Local en bruto** (debajo del solar): solera de hormigón (ambiente −6, limpieza −6),
  paredes de bloque sin enlucir (ambiente −3) y ni una ventana. Ambiente de partida 25 en vez de 50.
  El jugador elige suelos, pintura y ventanas en Decorar (la solera y el bloque no salen en
  el catálogo: son como viene el local), y las habitaciones ponen su propio suelo. Al
  derribar vuelve la solera si la habitación se construyó sobre ella. El restaurante
  montado del menú de pruebas sigue acabado como siempre.
- ✅ **Fachada a elegir** (Construir → Fachada, `simulation/facade.gd`, `data/fachada.json`,
  dibujada en `scenes/world3d/facade_view.gd`): el local comprado no trae nada. Seis partes,
  cada una con varios modelos con su forma y su dibujo en la tarjeta:
  - **Toldo** (7): de brazos a rayas o liso con faldón de ondas, capota de bistró, toldo
    corrido de lona a lo largo de la fachada y marquesina de cristal con tirantes.
  - **Rótulo** (6), encima de la puerta y coronando la fachada (se lee desde la calle y desde
    dentro): madera, lacado blanco, caja luminosa, letras corpóreas doradas con luz, neón y
    azulejo con cenefa azul.
  - **Banderola** (3), perpendicular a la fachada junto a la puerta: disco de forja con plato
    y cubiertos, caja luminosa «COMIDAS» y chapa «CAFÉ».
  - **Pizarra** (3): caballete en la acera «Menú del día», atril con la carta y pizarra
    colgada.
  - **Plantas** (3), a los lados de la puerta: geranios, jardineras de boj y olivos.
  - **Luces** (3): faroles de forja, guirnalda de bombillas y focos sobre el rótulo; se
    encienden de noche.
  Lo de la acera va del lado contrario a la cola. Cada elemento suma **visibilidad** (cuánto se
  fija la gente que pasa): sin nada, 0,85; con toldo y rótulo normales, 1,0; con todo de lo
  mejor, hasta 1,21. Quitar algo devuelve la mitad. Mientras está abierta la pestaña Fachada,
  la fachada no se baja aunque la cámara mire desde la calle. El restaurante montado trae el
  toldo a rayas y el rótulo de madera (ya sobre la entrada, no en la pared del fondo), y las
  partidas guardadas antes de esto conservan lo que tenían.
- ✅ **Puerta de la calle donde quieras**, como en los Sims: en Construir → Fachada → «Puerta
  de la calle» se toca un punto de la fachada y se ve dónde quedan la puerta, la recepción y
  la cola de fuera (que empieza al lado de la puerta y sigue por la acera). La obra cuesta 900 €, se hace con el local vacío
  de clientes, tapia el hueco viejo y no deja mover la puerta si algo estorba (una habitación
  o un mueble donde iría la recepción) o si una parte del local quedaría sin acceso.
- ✅ **Paredes finas entre casillas, como en los Sims** (fase 1 del modo construcción de los
  Sims; `simulation/edge_grid.gd`, `nav_grid.gd`, `wall_plan.gd`, `wall_migration.gd`):
  cada pared va en el borde entre dos casillas y se guarda por su borde (coordenadas «finas»
  al doble de resolución). Los caminos usan una rejilla al doble de resolución que no cruza
  paredes ni corta esquinas. Construir → Muros: pared de esquina a esquina, rodear
  habitación, puerta en cualquier tramo y tirar. Las paredes interiores se decoran como las
  del local (estilo, ventanas, cuadros) y se ven subidas, cortadas o bajadas (botón en la
  cabecera). Si dos personas se ceden el paso sin fin en un pasillo estrecho, una acaba
  pasando (cruce forzado). Partidas: versión 2 del guardado; las antiguas pasan sus tabiques
  de casilla al borde de sus habitaciones (los sueltos se quitan).
  - Siguiente fase (acordada): **3** habitaciones sin tipo (su uso lo deciden los muebles de
    dentro) y un catálogo de habitaciones prediseñadas.
- ✅ Mobiliario a fondo ([MOBILIARIO.md](MOBILIARIO.md)):
  - el ambiente se calcula para cada mesa, con radio, menos valor al repetir piezas,
    bonificación de estilo y molestias (baños, pase);
  - la comodidad de las sillas da paciencia y satisfacción;
  - 8 colecciones con perfiles a los que gustan y a los que no;
  - el catálogo pasa a 62 muebles con 30 modelos nuevos, gamas y variantes de color;
  - **formas curvas** (diciembre 2026): los 62 muebles rehechos con tableros y muebles de
    esquinas redondas, respaldos que abrazan, patas torneadas, tubos doblados, cojines
    mullidos y hojas de verdad (`scenes/world3d/shapes.gd`). Repaso de colocación: ningún
    modelo se sale de sus casillas (la banqueta del piano y la lámpara de arco podían
    atravesar una pared) y ningún mueble tapa el sitio desde el que se usa otro. Lo que el
    local trae puesto (mostrador, fogones, almacén, despacho, árboles y arriates) usa las
    mismas piezas (`fixture_models.gd`);
  - pestañas Plantas y Servicio (bancos de espera, estación de camareros, aparador,
    papelera);
  - en Decorar: muestras de color, alcance visible y mapa de ambiente por mesa (sale solo
    al colocar o mover un mueble; el botón **Ambiente** de la cabecera lo deja encendido).
- ✅ Listas que se deslizan con el dedo desde cualquier punto, también sobre tarjetas y botones
  (`ui/touch_list.gd`): ordenador, partidas guardadas y menú de pruebas.
- ✅ Menú principal y partidas guardadas ([#3](https://github.com/Fercho-93/Gastropolis/issues/3)):
  - al abrir, directamente el menú principal (sin pantalla de presentación): el logotipo de
    **Gastrópolis** animado (la campana respira, ondas y un brillo en el título), luces que
    flotan sobre la ciudad y botones de cristal que se hunden al tocarlos. **Continuar** (solo
    si hay algún guardado: si se borran todos, desaparece al momento) (el guardado más reciente, con restaurante, día, hora y dinero), **Nueva
    partida** (elegir barrio y local) y **Cargar partida** (todas las partidas guardadas);
  - cada partida (restaurante) tiene sus guardados: **autoguardado** (uno, se sobrescribe:
    cada hora de juego, tras obras y compras, al salir de la app, al cargar otra y al volver
    al menú), **inicio del día** (al cerrar cada día; quedan los 3 últimos, para volver atrás
    si una decisión sale mal) y **manuales** (desde el menú ☰ de la partida; no se pisan
    nunca, se borran a mano);
  - «Cargar partida» lista los restaurantes y, de cada uno, sus guardados con el día y la
    hora de juego, el dinero y cuándo se guardaron; se puede cargar o borrar (con segundo
    toque) un guardado o la partida entera;
  - menú ☰ dentro de la partida (para el tiempo): seguir jugando, guardar, cargar partida y
    salir al menú principal;
  - se guarda todo lo que dura (local y obras, dinero e historial, personal, carta, despensa,
    horario, permisos, vecinos con su memoria); los clientes que estaban en la sala no: al
    cargar se sigue a la misma hora con la sala vacía. La partida única de la versión
    anterior pasa sola a la lista.
- ✅ **Luz del día y de la noche** (`scenes/world3d/light_cycle.gd`, `day_light.gd`; datos en
  `data/iluminacion.json`): el sol sale por el lado de la cocina, cruza el cielo y se pone
  por el de la calle, con sombras que giran y se alargan. Por la tarde la luz se dora (hora
  dorada hacia las 19:30, el sol entra por las cristaleras y dibuja franjas en el suelo), se
  pone hacia las 21:00 con tonos naranjas y, tras un rato de luz azul, cae la noche con luz
  de luna. Al anochecer se encienden **una a una** las lámparas del local, unos focos de
  techo que alumbran la sala, las luces de la fachada, y las farolas de la calle. Cada clave del JSON es una hora con el color y la
  fuerza del sol, el cielo, la luz ambiente, el contraste y la saturación; entre claves se
  mezcla con una curva suave. Tono general más cálido y con más contraste (mapeo de tonos
  ACES, sombras más marcadas y teñidas de azul frente a un sol dorado). Menú de pruebas:
  **Hora dorada**, **Anochecer** y **Noche** (con x16 se ve la transición entera).
- ✅ **Sonido** (`audio/audio.gd`, autoload `Audio`; reglas en `audio/audio_mix.gd`; datos en
  `data/audio.json`): música tranquila para planificar (tiempo parado o local cerrado) y otra
  de aire de bossa para el servicio, con fundido entre las dos; ambiente de calle de fondo,
  murmullo de la sala que crece con la gente dentro y chisporroteo de la cocina según los
  platos al fuego; efectos de botones, construir (colocar, quitar, no se puede), campanilla de
  la puerta al llegar un grupo, caja al cobrar, timbre del pase, plato roto y plato quemado
  (la simulación avisa con la señal `service_event`). Volúmenes de música, ambiente y efectos
  en el menú de la partida (se guardan en el móvil). A x8 y x16 se callan los efectos del
  servicio; al salir de la app, silencio. Música y sonidos generados con ElevenLabs (música
  suave y melódica: piano y guitarra al planificar, bossa nova tranquila en el servicio;
  ambientes sin «aire» de fondo) y preparados con `tools/sonidos/preparar_elevenlabs.py` (bucle
  sin corte, niveles igualados); en `tools/sonidos/README.md` están las descripciones usadas.
  Se pueden cambiar por otros dejando el mismo nombre de archivo. En el navegador no suena nada hasta el primer toque y en
  un iPhone en silencio no se oye: nada importante depende solo del sonido. Menú de pruebas:
  **Qué suena**, forzar la música de servicio o de planificar y **Probar efectos**.
- ✅ **Medidor de rendimiento** (menú de pruebas → Rendimiento; `debug/perf_meter.gd`,
  `perf_sampler.gd`): imágenes por segundo, tiempo por imagen, llamadas de dibujo, objetos,
  triángulos y memoria de vídeo en una esquina; **Medir 10 s** da media, peor y mejor para
  comparar antes y después de un cambio; **Aparato y ajustes** dice con qué se dibuja (tipo
  de aparato, gráfica, resolución, antialiasing, tamaño de las sombras y si se aplican los
  ajustes de móvil).
- ✅ IA de los personajes ([IA_PERSONAJES.md](IA_PERSONAJES.md)): necesidades, momentos y
  decisiones por utilidad (cada persona sortea entre sus 2-3 mejores opciones y piensa cada
  0,5-1 min de juego, escalonado):
  - **clientes**: cada persona tiene hambre, sed, vejiga, comodidad, compañía y (niños y quien
    va solo) entretenimiento; **momentos** con causa («+8 Plato buenísimo», «Plato frío»,
    «Ruido de la mesa de al lado», «El jefe invita») que explican el ánimo, cuentan en la
    valoración y deciden qué recuerda el vecino; deciden en la puerta si entran (cola,
    suciedad, precios, prisa); la visita va por rondas (bebidas, comida con entrante para
    compartir, postre o café, sobremesa, otra ronda de noche, pagar y recoger el abrigo);
    bebidas y cafés los pone el camarero sin pasar por cocina; van al baño por la vejiga;
    gestos (charlar, móvil, foto al plato, brindar, niño que corretea o llora); carta con
    agua, refresco, caña, vino, café, bravas, croquetas y tarta de queso;
  - **barrio**: cada perfil sale a sus horas y días (oficinistas a mediodía entre semana y con
    prisa, familias el fin de semana, jubilados pronto, estudiantes tarde); parejas, familias
    (con el mismo niño, con nombre), pandillas y compañeros que vuelven juntos; boca a boca
    al cerrar el día (quien vino se lo cuenta a sus allegados y les queda un recuerdo de
    oídas); algunos de los que pasan por la acera son vecinos y pueden entrar;
  - **personal**: energía, hambre, sed, vejiga y compañía; la moral sale de ellas y de sus
    momentos; descansos con calma (como mucho un tercio a la vez); rato libre con sentido
    (servilletas, cubiertos, sillas, charlar, móvil); rasgos (perezoso, perfeccionista,
    charlatán, torpe, madrugador, trasnochador, buen compañero, conflictivo) que al
    contratar solo se intuyen; eligen tarea por urgencia, cercanía y cansancio, y se
    coordinan; amistades, roces y discusiones que el gestor puede mediar; cocineros que van
    de la nevera a la encimera, al fuego y al pase;
  - ficha con necesidades reales, momentos, vínculos y lo que está haciendo; menú de pruebas
    con situaciones preparadas (sobremesa de domingo, cola que asusta, oficinistas un
    martes, domingo de familias, personal agotado, equipo con roces) y modos que muestran
    por qué decide cada uno;
  - se guardan vínculos, recuerdos de oídas, rasgos, necesidades y relaciones del personal
    (lo que falte en una partida antigua se crea al cargar).
- ✅ Cuatro barrios nuevos (apartado 5.1), solo con datos: **casco histórico** (turistas y
  locales a la vista), **residencial** (familias y fines de semana), **paseo marítimo**
  (temporada de verano) y **obrero** (barato y estable). Ya son ocho; en «Elige tu barrio»
  la lista pasa a filas más bajas para que quepan todos con el botón a la vista, y la ficha
  de la playa avisa «Lleno en verano, vacío en invierno».
- ✅ **Efectos visuales** (`scenes/fx/`; datos en `data/efectos.json`; ver
  `conceptos/07_animacion_vfx_fisica.md`): biblioteca de partículas `CPUParticles3D` con
  pocas partículas, hechas por código (nube suave y trozos), sin ficheros de imagen.
  `FxLibrary` fabrica cada efecto desde su receta, `FxMix` decide cuándo y cuántos (lógica
  probada) y `FxStage` los lanza con los sucesos de la simulación (`service_event`, la misma
  señal del sonido: la simulación no sabe nada de esto). Salen: **humo negro** al quemarse un
  plato, **vapor** al estar listo y mientras alguien cocina (con chisporroteo, brasa, llamas, calor del horno o frío de la
  nevera, según el gesto),
  **migas y polvo** al caerse un plato, **chispas doradas** al cobrar y **confeti** al darle
  la tarta a un cumpleaños (suceso nuevo `tarta`). Siguen el tiempo real, a x8 y x16 no
  salen, hay un máximo de 20 a la vez y un ajuste «Efectos: todos / pocos / ninguno» (se
  guarda en el móvil, de momento solo en el menú de pruebas). Para añadir un efecto basta una
  receta nueva en el JSON. Menú de pruebas → **Efectos visuales**: ajuste de calidad y un
  botón por efecto, más «Todos a la vez» para ver que el límite aguanta.
- ✅ **Gráficos de suelos, paredes, muebles y modo construir** (ver
  [MOBILIARIO.md](MOBILIARIO.md) §7 y `conceptos/03_materiales.md`):
  - **Acabados de los muebles** (`data/acabados.json`): cada ranura de color tiene su brillo
    y su metal (el latón y el acero brillan, la tela es mate, el mármol y la cerámica pulidos,
    el vinilo de las sillas de diner brillante). Vale también para la barra y la cocina fijas.
  - **Suelos y paredes con relieve** (`scenes/world3d/finish.gdshader`): juntas hundidas,
    tablas biseladas, ladrillo y azulejo con su junta, y la cara de las baldosas más brillante
    que la junta (se nota de noche con las lámparas). Las tablas de madera tienen largos,
    tonos y nudos distintos. El sombreador lee la textura una vez por píxel (antes, tres): el
    relieve sale gratis. Cada suelo y pared dice su `relieve` (y las paredes, su `rugosidad`)
    en `suelos.json` y `paredes.json`.
  - **Más ligero**: mallas y materiales compartidos en muebles y paredes (el catálogo entero:
    1.174 piezas con 372 mallas y 255 materiales; antes, una de cada por pieza), piezas finas
    con menos caras, las pequeñas sin sombra, la rejilla de Construir en una sola pieza, los
    cristales sin el tirón al anochecer y las **miniaturas del catálogo dibujadas una sola vez**
    (antes se redibujaban en cada fotograma: unas 570 llamadas de dibujo de más con el panel
    abierto).
  - **Modo construir con más vida**: el fantasma se desliza hasta la casilla en vez de
    saltar, gira suave, flota con su sombra en el suelo (más alto mientras se lleva con el
    dedo), sale con un pequeño rebote, se tiñe de rojo si no cabe y tiembla si se intenta
    poner donde no se puede (`scenes/build/ghost_motion.gd`, con pruebas). Las casillas son
    cuadrados redondeados que laten. Al poner un mueble cae a su sitio con un aplastón y
    levanta **polvo y destellos**; al venderlo sale una **nube**, y al pintar suelo o pared,
    **destellos** (recetas nuevas en `efectos.json`).
  - Menú de pruebas → **Acabados**: madera y ladrillo, gres y azulejo, tarima y friso,
    microcemento y bloque, puestos gratis de golpe para ver el relieve y el brillo.
- ✅ **Cocina de principio a fin** (apartados 5.5 a 5.5.2): proveedores a elegir, despensa con
  lotes, caducidad y sitio limitado, cajas del pedido que alguien guarda (se ven en la entrada
  y en brazos de quien las lleva), platos hechos por adelantado en la nevera, secciones
  Despensa y Cocina en el ordenador, botón Cocina abajo y merma en el informe del día.
  - Con los proveedores de siempre y sin adelantar platos, los costes y los tiempos son los de
    antes.
  - Los platos hechos se ven en el ordenador, no dentro de la nevera en 3D.
  - Menú de pruebas → **Cocina y despensa** (llega el pedido, nevera con platos hechos, género a
    punto de caducar) y la situación **Cocina recién montada** (local listo, sin carta, género
    ni personal).
- ✅ **Muebles más bonitos y más baratos de dibujar** (ver [MOBILIARIO.md](MOBILIARIO.md) §7):
  tableros, cojines, frentes y encimeras con los cantos biselados; sillas con patas redondas,
  travesaños y asientos mullidos (cada modelo de silla con su detalle: botones del
  terciopelo, rejilla del bistró, ribete del vinilo...); mesas con faldón, pies de trípode o
  de cruz y servilletero en la de diner. La **barra del bar** pasa de cubo liso a mostrador
  con cuarterones, barandilla de latón, encimera de mármol continua y tirador de cerveza, y
  el **taburete** tiene patas abiertas, aro para los pies y asiento con ribete. También se
  rehacen el sofá (cojines sueltos, capitoné), el sillón de orejas, el banco, el aparador, la
  estación de camareros (cajones), el piano (lacado, atril, pedales, banqueta tapizada), la
  estantería (libros variados y adornos), el acuario (piedras, algas, peces), el inodoro, el
  lavabo, el perchero y la mesa del despacho (silla de oficina con ruedas). En el local cada
  mueble se **funde en unas pocas mallas** (una por acabado, color en los vértices): con más
  detalle, el catálogo se dibuja en 374 pasadas en vez de las 1.174 de antes.
- **Baños separados** (diciembre 2026): cabinas individuales con puerta, urinarios solo en los
  de hombres, carteles, lavarse las manos y dos habitaciones hechas nuevas (apartado 5.3).
  Las partidas antiguas se adaptan: donde había varios inodoros a la vista pasa a haber cabinas.
- **Cocinar paso a paso** (diciembre 2026): sin cocineros, el gestor se pone gorro y delantal y
  hace él los 15 platos y bebidas de principio a fin: abre la nevera, corta, bate, aliña, reboza,
  fríe, saltea, da la vuelta a la tortilla en el aire, flambea, usa las pinzas en la brasa, mete
  y saca la bandeja del horno, sirve copas, hace café y emplata (21 gestos, con sus utensilios y
  efectos). Los cocineros contratados hacen lo mismo. Cada receta tiene su plato, que se ve en el
  pase, en la mano de quien lo lleva y en la mesa. En la cocina ya montada, el horno, la plancha
  y la nevera están en fila contra la pared: antes no se podía llegar al horno ni a la plancha.
  Menú de pruebas → «Cocinas tú».
- **Cocina en marcha**: toda la línea de cocina rehecha a una misma altura y en cinco acabados;
  se ve cada olla, sartén, horno, plancha y freidora con lo que se está haciendo, y los platos
  terminados esperan en el pase; quien cocina lleva en las manos el género, lo cortado o el plato
  de un sitio a otro. Aparatos nuevos: freidora, nevera bajo encimera, mesa con balda, estantería,
  cubos de reciclaje, lavavajillas de capota y pase con lámparas de calor (los platos aguantan
  calientes un 50 % más). Habitación hecha «Cocina completa». Menú de pruebas → «Cocina completa».
- **Aspecto de cuadro** (GDD 6): pinceladas en muebles, suelos, paredes y personajes, luz suave
  con sombras de color y, alrededor del local, un prado vivo con arboleda y calle de adoquines
  en lugar del corte de maqueta y el asfalto.
- **Salida sin atascos** (diciembre 2026): la cola de fuera empieza al lado de la puerta, nunca
  delante (la puerta de un solar es de una casilla y el primero de la cola la cerraba), y solo se
  da un rodeo largo tras 3 minutos parado; antes, quien estaba a dos pasos de la puerta daba la
  vuelta entera al comedor si alguien se le cruzaba. Vale también para las partidas empezadas.
  Menú de pruebas → «Cola que asusta».
- Siguiente: fases 4-7 del mobiliario (cocina por niveles, luz/ruido/temperatura,
  mantenimiento, terraza) y la gestión.

## 11. Pendiente de decidir

- Monetización (más adelante).
- Nombre del personaje gestor (el juego se llama **Gastrópolis**).
- Moneda y país de ambientación (¿euros/España por defecto?).
