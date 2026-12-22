# Reformar y dar servicio en Gastrópolis

Para verlo en marcha, abre **Pruebas → Bar de tapas con terraza** en una versión local
o de prueba. Hay veladores junto a la calle, mesas altas en el centro y un mirador al
fondo. Deja correr el reloj para seguir a un grupo desde que entra hasta que paga.
El personal sirve desde la barra y el contador de cocina se mantiene a cero.

![Bar en servicio con terraza delantera y mirador al fondo](captura_bar_terraza.png)

## Empezar junto a la puerta

En un solar recién comprado, pulsa **Plano → Muros → Zona abierta**. Marca un
rectángulo de 4×3 que incluya la flecha de la calle. Pulsa **Aplicar** o el botón
verde de confirmación. El editor seguirá abierto para que coloques mesas o una
barra. Deja libre la casilla de la flecha, incluidas las sillas. Si prefieres una
terraza, puedes dibujarla desde **Sala y terrazas**. **Listo** sale del editor.

![Zona abierta de cuatro por tres junto a la entrada, con el precio de 60 euros antes de aplicar](captura_zona_entrada.png)

Puedes construir sin despacho. Si entras en **Oficina** o **Carta** antes de
tener ordenador, el juego te guía para instalarlo. Dibuja otra zona fuera del
acceso y elige **Decorar → Equipo → Escritorio con ordenador**. Deja sitio para
la silla. La cocina, la despensa y los aseos también necesitan zonas separadas.

**Zona abierta** marca solo el área dibujada. **Patio al aire libre** completa el
suelo y cierra el perímetro del solar con barandillas. Si has marcado todo el
solar como una sola zona, usa **Reformar** para reducirla antes de añadir otras.

## Construir el resto del local

1. Pulsa **Construir → Plano**. Con **Centrar** verás las cuatro esquinas. Arrastra con
   un dedo para dibujar y usa dos para desplazar o ampliar la vista. Las puertas
   existentes se marcan en verde agua.
2. En **Muros → Pared**, sigue las líneas de la cuadrícula. Un trazo que recorra
   toda la fachada respetará la entrada. Para un local al aire libre elige
   **Patio al aire libre**. Completa el suelo y los límites que falten con una
   barandilla baja, dejando espacio para la cola en la calle.
3. En **Habitaciones**, elige **Habitación** o **Zona abierta**. Toca dos esquinas
   o dibuja el rectángulo. Alterna **Con muros** y **Sin muros** antes de confirmar.
   Si ya levantaste las paredes y la puerta, delimita el mismo espacio para registrarlo
   sin volver a pagar esos tramos. El primer mueble especializado define el uso.
4. Coloca un fogón y un pase en el borde de la cocina, con la recogida hacia la sala.
   Reserva el espacio delante de cada puesto. Añade estanterías de despensa, barra,
   taburetes, ordenador y sanitarios en sus respectivas zonas. Deja paso a ambos lados
   de las puertas y entre las sillas.
5. En **Sala y terrazas**, busca las opciones **A medida**. Puedes dibujar una terraza
   junto a la calle y otra al fondo, abierta o acristalada. Añade las mesas una a una.
   Para ver los nombres de las zonas en el plano, cierra la herramienta actual.
6. Para mover una puerta, pulsa **Muros → Mover puerta**, toca la puerta y luego el
   nuevo tramo. Trasladar la entrada de la calle cambia también la recepción y la cola.
   Si el tramo tenía una ventana o un adorno, pasa al hueco anterior. Confirma el
   importe solo cuando estés conforme, porque esta obra borra el historial de deshacer.

![Plano del restaurante construido a mano con cocina, barra, despacho, baños, despensa y dos terrazas](captura_plano_manual.png)

## Repetir los dos montajes

Desde la raíz del proyecto con Godot 4.5 y los recursos importados, ejecuta cada
recorrido por separado.

```sh
godot --headless --path game -s res://tests/recorrido_construccion.gd
godot --headless --path game -s res://tests/recorrido_construccion.gd -- --abierto
godot --headless --path game -s res://tests/recorrido_construccion.gd -- --3d
godot --headless --path game -s res://tests/recorrido_construccion.gd -- --abierto --3d
```

La opción `--3d` vuelve a la perspectiva tras levantar el perímetro para colocar el
mobiliario y los acabados. La prueba activa las tarjetas del catálogo y envía toques y
arrastres a la superficie de juego. Parte de un solar de 16×13, sin habitaciones
prediseñadas y con el modo gratuito desactivado. Primero marca una zona en la entrada,
la deshace, mueve un plano de 3×3 desde una esquina y comprueba la ayuda de gestión
sin ordenador. A continuación monta siete zonas y compra 27 muebles,
entre ellos siete mesas. Para comprobar el servicio prepara la carta, el inventario
y el personal en la simulación, añade tres grupos y deja transcurrir 210 minutos con
las llegadas habituales del barrio. La variante abierta deja incluso los aseos sin
tabiques para comprobar que ninguna zona obliga a construirlos.

Para obtener imágenes, quita `--headless` y pasa `--capturas=<directorio>` después de
`--` con una carpeta existente. Las capturas de cada recorrido tienen nombres distintos.

La batería normal prueba las piezas del catálogo en cuatro giros. Para repetir cada
giro en el centro, los bordes y las esquinas, ejecuta la variante ampliada.

```sh
godot --headless --path game -s res://tests/run_tests.gd -- --catalogo-completo
```

![Servicio en la variante al aire libre con mesas, barra, cocina abierta y dos terrazas](captura_patio_manual.png)

## Cómo cambiar una distribución

1. Pulsa **Construir** para pausar. En **Sala y terrazas**, elige un conjunto amueblado
   o una zona vacía a medida. Para esta última, arrastra de esquina a esquina o toca
   las dos esquinas. La sala o una terraza abierta pueden incluir el acceso. Al
   acristalar, deja la entrada de la calle fuera del rectángulo.
2. En **Reformar**, toca el interior de una habitación. La cámara encuadra sus cuatro
   flechas. Arrastra un lado para ganar o ceder espacio. Si una mesa queda a caballo
   entre dos zonas o el pase de cocina pierde la salida, el juego indica qué debes mover.
3. En una zona de mesas, elige **Sala**, **Abierta** o **Acristalada**. Al cerrar, se
   aprovechan los muros y la puerta que sigan sirviendo. Si hace falta abrir una puerta,
   el juego busca un paso practicable. Usa **Puerta** para escoger otro tramo.
4. Revisa las medidas y el coste antes de pulsar **Aplicar**. **Cerrar** descarta la
   propuesta. **Deshacer** y **Rehacer** restauran la distribución y la caja durante
   la sesión de construcción.
5. Para eliminar una zona, selecciona **Derribar** y comprueba la devolución antes de
   confirmar. Se venden los equipos propios del cuarto. Las mesas, la decoración
   independiente y los muros compartidos permanecen.

En esta reforma se añade una columna de tres casillas a una terraza de 4×3.
El presupuesto incluye la superficie nueva y el suelo que continúa el dibujo del borde.

![Ampliación de una terraza a 5×3 por 57 euros antes de aplicar](captura_reforma_terraza.png)

## Qué montar según el servicio

| Tipo de local | Distribución inicial | Qué comprobar |
| --- | --- | --- |
| Restaurante de menú, sin barra | **Comedor familiar** de 6×4 con seis plazas, cocina básica y despensa | El pase da a la sala y los camareros llegan a las dos mesas. |
| Restaurante grande | Cocina completa de 5×4, despensa, varios comedores, ropero y baños | Hay espacio de trabajo ante cada fogón y paso hacia los aseos incluso con clientes sentados. |
| Bar de tapas frías | **Barra de bar** de 5×3, despensa y **Rincón de tapeo** de 4×3 con cuatro plazas | Queda libre el puesto tras el mostrador y hay paso entre las dos mesas altas. |
| Cafetería o bar de bebidas | Barra, despensa y veladores de dos plazas cerca de la entrada | La carta puede limitarse a bebidas o café. Comprueba las existencias antes de abrir. |
| Terraza delantera o patio trasero | **Terraza con parasol** de 4×3 con dos plazas | La barandilla aparece en el borde del solar. La cola de entrada y el camino hasta la mesa quedan libres. |
| Comedor acristalado | **Mirador acristalado** de 5×4 con cuatro plazas | Sube las paredes para ver los ventanales. La puerta debe comunicar con la sala. |

En un solar, completa el perímetro, pavimenta el interior y equipa la despensa. Añade
un despacho para gestionar el negocio desde el ordenador. En **Pruebas → Todas las
habitaciones** puedes comparar los tamaños de las catorce plantillas.

### Abrir sin fogones

Con barra equipada y al menos una mesa, ve a **Carta → Carta de bar**. Al confirmar
**Usar carta de bar** se quitan los platos de cocina y sus objetivos de preparación.
Se conservan los precios de los productos que continúan. Revisa **Oficina → Despensa**
y pide el género. Puedes quitar opciones para especializarte en desayunos o bebidas.

El pincho de queso y el pan con aceite salen de la barra. Para añadir bravas o
croquetas hace falta una cocina operativa. Una persona de barra puede atender
también las mesas si no hay personal de sala. Los taburetes sueltos del mostrador
sirven para tomar algo mientras se espera. Las comandas completas se sirven en mesas,
incluidas las altas y los veladores.

## Mobiliario y acabados

- Las medidas de las mesas incluyen los asientos. Los veladores y mesas altas de dos
  plazas ocupan 3×1 y los de cuatro, 3×3. Selecciona una pieza y usa **Copiar** para
  repetir su acabado. Cuando no quepa, **Encajar** busca sitio y giro cerca del punto elegido.
- La isla refrigerada de 2×1 combina almacenaje en frío y superficie de preparación.
  Los módulos de barra alineados reparten tirador, vajilla y tapas a lo largo del mostrador.
- En **Decorar → Suelos**, prueba **Rectángulo** para delimitar el acceso en baldosa
  hidráulica o **Zona entera** para cubrir un cuarto. En **Paredes**, elige **Habitación**
  para pintar todo el contorno. Solo se cobran los tramos que cambian.
- Las ventanas y adornos colocados a mano tienen prioridad sobre los ventanales
  automáticos. Si una pared decorada va a desaparecer y el adorno no se puede trasladar,
  la reforma pide retirarlo primero.

## Criterio de diseño

Antes había que desmontar una habitación para cambiar sus medidas. La referencia de
[Tiny Glade](https://store.steampowered.com/app/2198150/Tiny_Glade/) aporta dos ideas
útiles para reducir ese trabajo. La [guía de construcción de la comunidad](https://steamcommunity.com/sharedfiles/filedetails/?id=3336822132)
muestra cómo ajustar las dimensiones después de colocar una pieza. [PC Gamer](https://www.pcgamer.com/games/sim/tiny-glades-castle-doodling-demo-is-packed-with-delightful-little-reactive-surprises/)
describe cómo los detalles se adaptan al entorno. En Gastrópolis esto se traduce en
tiradores, puertas que buscan una salida, suelos que continúan el acabado y remates
que dependen de los elementos vecinos.

Las estancias siguen siendo rectangulares y se ajustan a casillas. Así se comprueba
que cada silla, puesto de trabajo y punto de servicio conserva un camino practicable.
Las terrazas ocupan terreno del propio solar. El cerramiento modifica los accesos y el
aspecto del local. La ocupación de la vía pública y los efectos del clima quedan fuera
de esta versión.
