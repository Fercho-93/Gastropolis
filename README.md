# Gastropolis

Juego de gestión de restaurantes para móvil (Android e iOS), hecho con **Godot 4.5**.

- Diseño del juego: [`docs/GDD.md`](docs/GDD.md)
- Proyecto de Godot: carpeta [`game/`](game/)
- Cómo trabajamos (flujo, áreas, reglas): [`CLAUDE.md`](CLAUDE.md)
- Tareas pendientes: [Issues](https://github.com/Fercho-93/Gastropolis/issues) y [hitos](https://github.com/Fercho-93/Gastropolis/milestones)
- Cambios por versión: [`CHANGELOG.md`](CHANGELOG.md)

## Jugar en el navegador (también en el móvil)

👉 **Versión estable:** https://fercho-93.github.io/Gastropolis/

🧪 **Versiones de prueba** (una por rama en desarrollo): https://fercho-93.github.io/Gastropolis/pruebas/

La estable se actualiza sola con cada cambio en `main`; cada rama tiene su versión de prueba,
con el menú de pruebas (botón **Pruebas** en el borde izquierdo) y su enlace en el pull request.

### A pantalla completa en el móvil

En el iPhone, Safari no deja que una web ocupe toda la pantalla: hay que instalarla como app.
Abre la dirección en **Safari**, pulsa **Compartir → Añadir a pantalla de inicio** y juega
desde el icono (en horizontal, sin barras). En Android, Chrome: menú **⋮ → Instalar app**.

| App | Dirección para instalarla | Qué abre |
|---|---|---|
| **Gastrópolis** | https://fercho-93.github.io/Gastropolis/ | la versión estable |
| **Gastrópolis Prueba** | https://fercho-93.github.io/Gastropolis/pruebas/ultima/ | la última versión de prueba subida, sea de la rama que sea |

Las dos se actualizan solas: al abrirlas cargan la versión más reciente (la esquina de
abajo a la izquierda dice cuál es). Si alguna vez se queda en una versión antigua, ciérrala
del todo y vuelve a abrirla.
En el móvil, gíralo en horizontal.

## Cómo abrirlo en Godot

1. Descarga [Godot 4.5](https://godotengine.org/download) (versión estándar, no .NET).
2. En el gestor de proyectos: **Importar** → selecciona `game/project.godot`.
3. Pulsa **F5** para jugar.

Al abrir: menú principal con **Continuar**, **Nueva partida** y **Cargar partida**.
La partida se guarda sola (cada hora de juego, al empezar cada día y al salir); el botón ☰
de arriba a la izquierda guarda a mano, carga otra partida o vuelve al menú. Al cargar se
sigue donde se dejó, con la sala vacía. En una partida nueva se elige el barrio (universitario, acomodado, alternativo, oficinas, casco histórico, residencial, paseo marítimo u obrero): cada
uno tiene su gente, sus precios, su alquiler y sus horas fuertes.

El botón **Construir** de la barra inferior pausa el juego. En **Decorar** puedes comprar,
girar, copiar, mover y vender muebles. Las medidas incluyen las sillas. Si la pieza está en
rojo, **Encajar** busca sitio y orientación cerca del dedo.

Para empezar sin plantillas, pulsa **Plano → Muros → Zona abierta**. Dibuja un
rectángulo junto a la calle, incluso sobre la entrada. Pulsa **Aplicar** y pon mesas
o barra dejando el paso libre. **Listo** sale del editor. Puedes construir sin despacho.
El ordenador sirve para gestionar el negocio y debe ir en otra zona.

En **Construir → Revisar** comprueba cuántas personas caben en mesas y en barra,
el mayor grupo que puedes sentar junto y qué parte de la carta puedes servir.
**Ver recorrido** dibuja el trayecto previsto más largo de una bandeja.
Prueba a mover una mesa y vuelve a revisarlo antes de gastar en una ampliación.

En **Muros**, prepara un **Edificio entero** o un **Patio exterior** y cambia
entre ambos conservando los tramos protegidos. Dibuja muros o vallas rectos
o en L. **Abrir o cerrar** reforma una sala sin vender su mobiliario.
La [guía de las nueve herramientas](docs/CONSTRUCCION.md#qué-elegir-en-muros)
explica cómo comprobar el importe, cambiar una puerta y derribar por tramos.
En **Habitaciones** toca dos esquinas y compara **Con muros** y **Sin muros** antes
de confirmar. Los muebles deciden el uso de cada zona.
También puedes elegir una habitación equipada y tocar el suelo para situarla. Usa
**Mover puerta** para cambiar el acceso y **Revisar habitaciones** para detectar problemas.

En **Construir → Sala y terrazas** puedes poner un comedor familiar, un rincón de tapeo,
una terraza con parasol o un mirador. También puedes dibujarlos a medida. En **Reformar**
toca una sala, arrastra las flechas azules y comprueba el importe antes de aplicar la obra.
En **Decorar → Suelos** puedes pintar un rectángulo y en **Paredes**, un cuarto completo.
**Deshacer** y **Rehacer** recuperan también el dinero.

Puedes montar **un bar sin mesas**. Coloca un tramo de barra, pega un taburete al
mostrador y deja una casilla libre para servir. Toca la barra, elige **Carta y precios →
Carta de bar** y compra el género en **Pedidos**. Los clientes pueden pedir, comer,
beber y pagar en el mismo taburete. Añade varios seguidos para atender a grupos.
Si prefieres que todos se sienten en mesas, basta un mostrador con sitio para
servir y una mesa. Los taburetes son opcionales en ese montaje.

La barra tiene nevera, armario y vitrina. Puedes abrir sin cocina, despensa ni despacho.
Para preparar tortilla, croquetas y bravas, añade un **Fogoncillo de barra** en
**Decorar → Equipo**. En la versión local puedes probar **Pruebas → Solo barra**,
**Pruebas → Bar de tapas con terraza** o **Pruebas → Bar con fogoncillo**.
En **Pedidos** pulsa **Fijar** para conservar la cantidad de un ingrediente aunque
cambies la carta. **Usar carta** vuelve a calcularla a partir de las recetas.

Abre **Turno** desde la barra o la oficina para ver qué pedidos tardan más,
los pasos que da el personal y el ambiente de cada mesa y taburete. En
**Construir → Ambiente** puedes ver el ruido y la temperatura con el local lleno.
El lavado a mano está incluido. En **Vitrina y tandas** o **Cocina** puedes
comprar más vasos y platos. **Carta y precios** permite comprobar las opciones
para distintos clientes. Tras el primer servicio, consulta en **Pedidos** qué
conviene comprar para el próximo reparto.

[Guía de construcción](docs/CONSTRUCCION.md) · [Cómo organizar el servicio](docs/SERVICIO.md).

Si montas un restaurante, elige los platos en **Carta**, mira qué falta y a qué proveedor se lo
compras en **Oficina → Despensa**, guarda las cajas cuando lleguen y, si quieres, adelanta
platos en **Cocina**: ahí se ve cuántos hay hechos y cuántos faltan.

Controles: tocar el suelo para mover al gestor; tocar a una persona para ir a hablar
con ella (el botón "Ficha" muestra sus necesidades, rasgos, gustos y recuerdos); tocarte a ti mismo para ponerte a atender mesas, limpiar o tomar un café;
tocar una mesa sucia o una mancha para limpiarla; tocar las cajas del pedido (en la entrada)
para guardarlas en el almacén y la nevera; el ordenador del despacho para
gestionar y la cafetera de la barra para recuperar energía. Cámara, como en un mapa: un dedo
la arrastra (y al soltar sigue deslizando un poco); con dos dedos se mueve, se hace zoom
(pellizcar) y se gira (girar los dos dedos, o uno quieto y el otro alrededor), todo a la vez si
se quiere. Al soltar un giro, la vista se asienta sola en la vista recta o diagonal más
cercana (si se suelta con fuerza, sigue girando un poco antes). En el ordenador: rueda para el
zoom, botón derecho o Q / E para girar (Q / E giran 45° de una vez). Barra
espaciadora para pausar.

![Servicio de comidas](docs/captura_3d_servicio.png)

## Pruebas

```bash
godot --headless --path game -s res://tests/run_tests.gd
```

## Estructura

```
game/
  simulation/  lógica pura del juego (reloj, economía, cocina...)
  data/        contenido en JSON (ingredientes, recetas, barrios, perfiles, rasgos...)
  scenes/      pantalla de inicio, mundo isométrico y personajes
  ui/          interfaz
  tests/       pruebas automáticas
docs/          documento de diseño
```
