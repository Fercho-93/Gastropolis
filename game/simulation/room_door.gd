class_name RoomDoor
extends RefCounted
## La puerta de una habitación: en qué tramos de su contorno puede ir, cuál tiene más sentido
## y cómo se cambia de sitio después. Una puerta vale donde se pueda pasar por los dos lados:
## ni contra un mueble, ni sobre una silla, ni en la carcasa del local.

const NONE := RestaurantLayout.NONE


## El contorno de un rectángulo en orden, como quien da la vuelta a la habitación (arriba,
## derecha, abajo, izquierda): así el botón «Puerta» la lleva siempre al tramo de al lado.
static func around(rect: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x - 1
	var y1 := rect.end.y - 1
	for x in range(x0, x1 + 1):
		out.append(Vector2i(2 * x, 2 * y0 - 1))
	for y in range(y0, y1 + 1):
		out.append(Vector2i(2 * x1 + 1, 2 * y))
	for x in range(x1, x0 - 1, -1):
		out.append(Vector2i(2 * x, 2 * y1 + 1))
	for y in range(y1, y0 - 1, -1):
		out.append(Vector2i(2 * x0 - 1, 2 * y))
	return out


## La casilla de dentro y la de fuera de un tramo del contorno.
static func inner_cell(rect: Rect2i, e: Vector2i) -> Vector2i:
	var cells := EdgeGrid.edge_cells(e)
	return cells[0] if rect.has_point(cells[0]) else cells[1]


static func outer_cell(rect: Rect2i, e: Vector2i) -> Vector2i:
	return e - inner_cell(rect, e)


## Por qué no puede ir la puerta de esta habitación en este tramo ("" si puede).
static func problem(layout: RestaurantLayout, rect: Rect2i, e: Vector2i) -> String:
	if not around(rect).has(e):
		return "Esa pared no es de la habitación"
	return _problem(layout, e, WallPlan.furniture_edges(layout))


static func _problem(layout: RestaurantLayout, e: Vector2i, blocked: Dictionary) -> String:
	if WallPlan.is_shell(layout, e):
		return "Ese lado es el borde del local"
	if layout.walls.get(e, {}).get("abertura", "") == WallPlan.HATCH:
		return "Ahí está la ventanilla del pase"
	if blocked.has(e):
		return "Hay un mueble en medio"
	for c in EdgeGrid.edge_cells(e):
		if not layout.can_stand(c) or layout.is_sittable(c):
			return "Un mueble taparía la puerta"
	return ""


## Tramos en los que puede ir la puerta, en orden alrededor de la habitación.
static func options(layout: RestaurantLayout, rect: Rect2i) -> Array[Vector2i]:
	var blocked := WallPlan.furniture_edges(layout)
	var out: Array[Vector2i] = []
	for e in around(rect):
		if _problem(layout, e, blocked) == "":
			out.append(e)
	return out


## ¿Da este tramo a la sala? (y no a otra habitación, que habría que cruzar para entrar)
static func opens_to_dining(layout: RestaurantLayout, rect: Rect2i, e: Vector2i) -> bool:
	return layout.room_at(outer_cell(rect, e)).get("tipo", "comedor") == "comedor"


## La mejor puerta: que dé a la sala, que no se abra encima de quien usa un mueble y lo más
## cerca posible de la entrada. NONE si no hay ningún tramo que valga.
static func best(layout: RestaurantLayout, rect: Rect2i) -> Vector2i:
	# También las sillas de los ordenadores, que no están entre los sitios de uso de los clientes.
	var used := layout.use_cells()
	for spot: Vector2i in layout._use_spots(-1):
		used.append(spot)
	var door := NONE
	var best_score := INF
	for e in options(layout, rect):
		var out_cell := outer_cell(rect, e)
		var score := Vector2(out_cell - layout.reception_cell).length()
		if not opens_to_dining(layout, rect, e):
			score += 1000.0
		if used.has(out_cell) or used.has(inner_cell(rect, e)):
			score += 100.0
		if score < best_score:
			best_score = score
			door = e
	return door


## Las puertas interiores que ya tiene esta habitación.
static func existing(layout: RestaurantLayout, rect: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for e in around(rect):
		if not WallPlan.is_shell(layout, e) and layout.walls.get(e, {}).get("tipo", "") == "puerta":
			out.append(e)
	return out


## La puerta que hay que abrirle a una habitación nueva: la elegida si vale; si no, la mejor.
## NONE si ya tiene una que dé a la sala (la de una habitación pegada no cuenta: para entrar
## por ella habría que cruzar la otra).
static func for_new(layout: RestaurantLayout, rect: Rect2i, wish := NONE) -> Vector2i:
	if wish != NONE and problem(layout, rect, wish) == "":
		return wish if layout.walls.get(wish, {}).get("tipo", "") != "puerta" else NONE
	var now := existing(layout, rect)
	for e in now:
		if opens_to_dining(layout, rect, e):
			return NONE
	var door := best(layout, rect)
	if door != NONE and not now.is_empty() and not opens_to_dining(layout, rect, door):
		return NONE
	return door


## El tramo de `edges` más cercano a un punto del suelo (x, z del mundo), o NONE si queda a
## más de `reach` casillas.
static func nearest(edges: Array[Vector2i], ground: Vector2, reach := INF) -> Vector2i:
	var out := NONE
	var best_d := reach
	for e in edges:
		var d := EdgeGrid.world_center(e).distance_to(ground)
		if d < best_d:
			best_d = d
			out = e
	return out


# --- Mover la puerta de una habitación ya hecha ------------------------------------------------

## La habitación y la puerta que se quieren tocar en este punto: {rect, puerta}, o {} si ahí no
## hay una habitación con puerta. Dentro de una habitación, su puerta más cercana; fuera, la
## puerta que quede al lado del dedo.
static func pick(layout: RestaurantLayout, ground: Vector2) -> Dictionary:
	var cell := Vector2i(roundi(ground.x), roundi(ground.y))
	var out := {}
	var best_d := INF
	for room in layout.rooms:
		var rect: Rect2i = room["rect"]
		var inside := rect.has_point(cell)
		var door := nearest(existing(layout, rect), ground, INF if inside else 0.75)
		if door == NONE:
			continue
		# La habitación tocada por dentro gana a la de al lado.
		var d := EdgeGrid.world_center(door).distance_to(ground) - (1000.0 if inside else 0.0)
		if d < best_d:
			best_d = d
			out = { "rect": rect, "puerta": door }
	return out


## Lo que cuesta cambiar de sitio una puerta: se aprovecha la misma, solo se tapia el hueco.
static func move_cost(sim: RestaurantSim) -> float:
	return 0.0 if sim.free_build else RestaurantSim.WALL_PRICE


## Lleva la puerta `from` de la habitación `rect` al tramo `to`, con su modelo, y tapia el hueco
## que deja. "" si se hizo, o el motivo.
static func move(sim: RestaurantSim, rect: Rect2i, from: Vector2i, to: Vector2i) -> String:
	var layout := sim.layout
	if layout.walls.get(from, {}).get("tipo", "") != "puerta":
		return "Ahí ya no hay puerta"
	if layout.walls.get(to, {}).get("tipo", "") == "puerta":
		return "Ahí ya hay una puerta"
	var reason := problem(layout, rect, to)
	if reason != "":
		return reason
	var cost := move_cost(sim)
	if cost > sim.finances.money:
		return "No hay dinero suficiente (cuesta %d €)" % int(cost)
	var saved := layout.walls.duplicate(true)
	var model: String = layout.walls[from]["abertura"]
	WallPlan.build(layout, [from], "pared")
	WallPlan.build(layout, [to], "puerta")
	layout.walls[to]["abertura"] = model
	if layout.accessibility_problem() != "":
		layout.walls = saved
		layout._rebuild()
		return "Cerraría el paso a otra parte del local"
	if cost > 0.0:
		sim.finances.spend("obras", cost)
	sim.notify_layout_changed()
	return ""
