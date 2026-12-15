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


## `door_row`: fila de la puerta de la calle (la de la recepción); -1 = la de siempre, abajo.
## La cola de fuera sale de la puerta hacia arriba por la acera, o hacia abajo si no cabe.
static func build(comedor_w: int, alto: int, door_row := -1) -> Dictionary:
	var h := maxi(alto, MIN_HEIGHT)
	var w := comedor_w + BACK_WIDTH
	var door := clampi(door_row, 1, h - 2) if door_row >= 0 else h - 2
	var step := -1 if door - (QUEUE - 1) >= 0 else 1
	var queue: Array = []
	for i in QUEUE:
		queue.append([-1, door + step * i])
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
		"cola": queue,
	}
