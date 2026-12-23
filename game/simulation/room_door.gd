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
	return passage_problem(layout, e, blocked)


## También se comprueba al abrir puertas con «Muros», incluidas las traseras del solar.
static func passage_problem(layout: RestaurantLayout, e: Vector2i, blocked: Dictionary) -> String:
	var seg: Dictionary = layout.walls.get(e, {})
	if seg.get("abertura", "") == WallPlan.HATCH:
		return "Ahí está la ventanilla del pase"
	if seg.get("tipo", "") == "pared" and (seg.get("abertura", "") != "" or seg.get("adorno", "") != ""):
		return "Retira antes la ventana o el adorno de la pared"
	if blocked.has(e):
		return "Hay un mueble en medio"
	var cells := EdgeGrid.edge_cells(e)
	for c in cells:
		if layout.inside(c) and not layout.can_stand(c):
			return "Un mueble taparía la puerta"
	# Es la misma regla que al comprar después la estación, la cafetera o
	# el perchero. Mientras se utilizan, el umbral debe seguir despejado.
	for f in layout.furniture:
		if not layout.catalog.get(f["tipo"], {}).has("uso") or not RoomUsage.public_item(layout, f["tipo"]):
			continue
		if not layout.kitchen_buildable.has(f["celda"]) and cells.has(RoomReview.use_cell(layout, f["tipo"], f["celda"], f["rot"])):
			return "Deja libre el puesto de servicio junto a la puerta"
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
	return layout.dining_at(outer_cell(rect, e))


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


## La habitación vacía aún no tiene muebles a los que exigir un camino.
static func has_access(layout: RestaurantLayout, rect: Rect2i) -> bool:
	for e in existing(layout, rect):
		var inside := inner_cell(rect, e)
		var outside := outer_cell(rect, e)
		if layout.can_stand(outside) and layout.can_step(outside, inside) and not layout.find_path(layout.reception_cell, inside).is_empty():
			return true
	return false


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

## Una zona abierta contigua no es la dueña de la puerta. Al tocar justo en el
## borde, el redondeo puede llevarnos a esa zona en lugar del cuarto cerrado.
static func _closed_rect(layout: RestaurantLayout, cell: Vector2i) -> Rect2i:
	var room := layout.room_at(cell)
	if room.get("abierta", false) or room.get("tipo", "") == "terraza":
		return Rect2i()
	return room.get("rect", Rect2i())


## Un toque directo elige la puerta del tabique. Dentro de un cuarto también basta tocar
## el suelo para elegir su puerta más cercana. Una puerta de servicio se mueve por el exterior.
static func pick(layout: RestaurantLayout, ground: Vector2) -> Dictionary:
	var cell := Vector2i(roundi(ground.x), roundi(ground.y))
	var rect := _closed_rect(layout, cell)
	var doors: Array[Vector2i] = []
	for e in layout.walls:
		if layout.walls[e]["tipo"] == "puerta" and (not WallPlan.is_shell(layout, e) or _service_edge(layout, e)):
			doors.append(e)
	var door := nearest(doors, ground, 0.75)
	if door != NONE and _service_edge(layout, door) and EdgeGrid.world_center(door).distance_to(ground) < 0.5:
		return { "rect": Rect2i(), "puerta": door }
	if rect.has_area():
		var own := existing(layout, rect)
		if door == NONE or EdgeGrid.world_center(door).distance_to(ground) >= 0.5:
			if not own.is_empty():
				door = nearest(own, ground)
		if own.has(door):
			return { "rect": rect, "puerta": door }
	if door == NONE:
		return {}
	if _service_edge(layout, door):
		return { "rect": Rect2i(), "puerta": door }
	for c in EdgeGrid.edge_cells(door):
		var side := _closed_rect(layout, c)
		if side.has_area() and around(side).has(door):
			return { "rect": side, "puerta": door }
	return { "rect": Rect2i(), "puerta": door }


## La fachada tiene su propia herramienta, que desplaza también la recepción y la cola.
static func _service_edge(layout: RestaurantLayout, edge: Vector2i) -> bool:
	return LotPlan.is_lot(layout) and not WallPlan.is_facade(edge) and WallPlan.is_shell(layout, edge)


## En una habitación se puede cambiar de lado. En un tabique suelto se recorre el muro.
static func move_options(layout: RestaurantLayout, rect: Rect2i, from: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var blocked := WallPlan.furniture_edges(layout)
	if _service_edge(layout, from):
		for e in LotPlan.perimeter(layout):
			if not WallPlan.is_facade(e) and layout.walls.get(e, {}).get("tipo") == "pared" and passage_problem(layout, e, blocked) == "":
				out.append(e)
		return out
	var edges := around(rect) if rect.has_area() else EdgeGrid.run_through(from, layout.walls)
	for e in edges:
		if layout.walls.get(e, {}).get("tipo", "") == "pared" and _problem(layout, e, blocked) == "":
			out.append(e)
	return out


## Lo que cuesta cambiar de sitio una puerta: se aprovecha la misma, solo se tapia el hueco.
static func move_cost(sim: RestaurantSim) -> float:
	return 0.0 if sim.free_build else RestaurantSim.WALL_PRICE


## Lleva la puerta `from` de la habitación `rect` al tramo `to`, con su modelo, y tapia el hueco
## que deja. "" si se hizo, o el motivo.
static func move(sim: RestaurantSim, rect: Rect2i, from: Vector2i, to: Vector2i) -> String:
	var layout := sim.layout
	var service := _service_edge(layout, from)
	if layout.walls.get(from, {}).get("tipo", "") != "puerta" or (WallPlan.is_shell(layout, from) and not service):
		return "Ahí ya no hay puerta"
	if rect.has_area() and not around(rect).has(from):
		return "Esa puerta no es de la habitación"
	if layout.walls.get(to, {}).get("tipo", "") == "puerta":
		return "Ahí ya hay una puerta"
	if service and not _service_edge(layout, to):
		return "Elige un tramo exterior de servicio. La fachada se reserva para la entrada"
	var furniture := WallPlan.furniture_edges(layout)
	var reason := passage_problem(layout, to, furniture) if service else _problem(layout, to, furniture)
	if reason != "":
		return reason
	if not move_options(layout, rect, from).has(to):
		return "Elige un tramo de pared marcado"
	var cost := move_cost(sim)
	if cost > 0.0 and cost > sim.finances.money:
		return "No hay dinero suficiente (cuesta %d €)" % int(cost)
	var saved := layout.walls.duplicate(true)
	var model: String = layout.walls[from]["abertura"]
	WallPlan.build(layout, [from], "pared")
	if saved[from].get("sobre_barandilla", false):
		layout.walls[from]["barandilla"] = true
	WallPlan.build(layout, [to], "puerta")
	layout.walls[to]["abertura"] = model
	var blocked := WallPlan.access_problem(layout, sim.people_cells()) != ""
	# La puerta retirada también podía ser el único acceso de otra habitación vacía.
	for c in EdgeGrid.edge_cells(from) + EdgeGrid.edge_cells(to):
		if layout.can_stand(c) and layout.find_path(layout.reception_cell, c).is_empty():
			blocked = true
	if blocked:
		layout.walls = saved
		layout._rebuild()
		return "Cerraría el paso a otra parte del local"
	if cost > 0.0:
		sim.finances.spend("obras", cost)
	sim.notify_layout_changed()
	return ""
