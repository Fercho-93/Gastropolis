class_name LocalFactory
extends RefCounted
## Genera el plano de un local comprado: un espacio diáfano, sin cocina, despensa ni despacho.
## El jugador decide dónde va cada cosa construyendo habitaciones. Solo vienen hechas la puerta
## a la calle (con la recepción) y la cola de fuera; los puestos del personal se buscan solos.

## El local mide `comedor_w + BACK_WIDTH` de ancho: lo que antes era la columna de la cocina,
## el almacén y el despacho ahora es espacio libre.
const BACK_WIDTH := 4
const MIN_HEIGHT := 8
## Sitios en la cola de fuera.
const QUEUE := 6
## Casillas de comedor que ocupa una mesa de 4 con sus sillas y su parte de pasillo.
const CELLS_PER_TABLE := 10.0


## Mesas de 4 que caben, a ojo, tras reservar la franja de la cocina, la despensa y el despacho.
static func table_estimate(comedor_w: int, alto: int) -> int:
	return int(comedor_w * maxi(alto, MIN_HEIGHT) / CELLS_PER_TABLE)


## `door_row`: fila de la puerta de la calle (la de la recepción); -1 = la de siempre, abajo.
static func build(comedor_w: int, alto: int, door_row := -1) -> Dictionary:
	var h := maxi(alto, MIN_HEIGHT)
	var w := comedor_w + BACK_WIDTH
	var door := clampi(door_row, 1, h - 2) if door_row >= 0 else h - 2
	return {
		"diafano": true,
		"tamano": [w, h],
		"ambiente": 50,
		"limpieza": 70,
		"zonas": [
			{ "nombre": "Comedor", "rect": [0, 0, w, h], "color": "e9c79a", "construible": true },
		],
		"recepcion": [0, door],
		"aparicion": [-2, h - 1],
		"cola": queue_beside(door, h),
	}


## La cola de fuera, pegada a la fachada: empieza al lado de la puerta y nunca delante, porque
## la puerta es de una casilla y quien esperase ahí parado no dejaría salir a nadie. Va hacia
## arriba (o hacia abajo si arriba no cabe y abajo hay más sitio) y, si la acera se acaba,
## los últimos esperan al otro lado de la puerta.
static func queue_beside(door: int, height: int) -> Array:
	var above: Array = []
	for y in range(door - 1, -1, -1):
		above.append([-1, y])
	var below: Array = []
	for y in range(door + 1, height):
		below.append([-1, y])
	var up_first := above.size() >= QUEUE or above.size() >= below.size()
	return (above + below if up_first else below + above).slice(0, QUEUE)
