class_name LotPlan
extends RefCounted
## El solar de un local comprado, como en los Sims: se compra hierba y encima se levanta el
## edificio. Aquí está qué falta para que el edificio esté hecho (paredes alrededor con el
## hueco de la entrada y suelo en vez de césped) y cómo levantarlo de una vez.

## El suelo del solar recién comprado y el que queda debajo del edificio (la solera).
const GRASS := "cesped"
const SLAB := RestaurantLayout.RAW_FLOOR
## Ancho de la puerta de la calle de un solar (en casillas): una puerta normal, no un hueco.
const ENTRANCE_WIDTH := 1


## ¿Es un solar que el jugador construye? (todos los locales comprados)
static func is_lot(layout: RestaurantLayout) -> bool:
	return layout.open_plan


## Bordes del contorno del solar: el fondo, la fachada (sin el hueco de la puerta), el lado
## derecho y el de abajo.
static func perimeter(layout: RestaurantLayout) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var w := layout.size.x
	var h := layout.size.y
	for x in w:
		out.append(WallPlan.back_edge(x))
		out.append(Vector2i(2 * x, 2 * h - 1))
	for z in h:
		if not layout.door_rows.has(z):
			out.append(WallPlan.front_edge(z))
		out.append(Vector2i(2 * w - 1, 2 * z))
	return out


## ¿Es este borde el hueco de la entrada? (ahí no va pared: se cambia en Fachada)
static func is_entrance(layout: RestaurantLayout, e: Vector2i) -> bool:
	return e.x == -1 and posmod(e.y, 2) == 0 and layout.door_rows.has(e.y / 2)


## Tramos del contorno que aún no tienen pared.
static func missing_walls(layout: RestaurantLayout) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for e in perimeter(layout):
		if not layout.walls.has(e):
			out.append(e)
	return out


## Casillas del local que aún son césped.
static func grass_cells(layout: RestaurantLayout) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in layout.floors:
		if layout.floors[c] == GRASS:
			out.append(c)
	return out


## Lo que falta del edificio, para la lista de requisitos para abrir ([] si está hecho).
static func missing(layout: RestaurantLayout) -> Array[String]:
	var out: Array[String] = []
	if not is_lot(layout):
		return out
	var walls := missing_walls(layout).size()
	if walls > 0:
		out.append("completar el perímetro (faltan %d tramo%s de muro o valla)" % [walls, "" if walls == 1 else "s"])
	var grass := grass_cells(layout).size()
	if grass > 0:
		out.append("poner suelo (quedan %d casilla%s de césped)" % [grass, "" if grass == 1 else "s"])
	return out


## Levanta lo que falta del edificio: paredes de bloque alrededor (con el hueco de la entrada)
## y solera donde hay césped. Sin comprobar nada ni cobrar (eso lo hace la simulación).
static func raise_building(layout: RestaurantLayout) -> void:
	for e in missing_walls(layout):
		layout.walls[e] = WallPlan.segment("pared", RestaurantLayout.RAW_WALL)
	for c in grass_cells(layout):
		layout.floors[c] = SLAB
	layout._rebuild()
	layout._recompute_finish_effects()


## Pone solera en las casillas de césped de este rectángulo (la herramienta de habitación).
static func slab_rect(layout: RestaurantLayout, rect: Rect2i) -> int:
	var n := 0
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var c := Vector2i(x, y)
			if layout.floors.get(c, "") == GRASS:
				layout.floors[c] = SLAB
				n += 1
	if n > 0:
		layout._recompute_finish_effects()
	return n
