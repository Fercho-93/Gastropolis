class_name RoomPresets
extends RefCounted
## Habitaciones ya hechas (data/habitaciones_hechas.json), como las salas prediseñadas de
## los Sims: se elige una, se toca dónde va y sale de una vez con sus paredes y su puerta (si
## su uso las lleva), su suelo y su equipo. Quedan como habitaciones libres (RoomUsage): luego
## se puede cambiar lo que se quiera.
##
## Cada una está pensada a mano: el JSON dice dónde va cada mueble y la puerta, con el fondo
## arriba y la puerta abajo. Se gira entera (0 a 3 cuartos de vuelta), con muebles y puerta, y
## no se pone si algo suyo quedaría fuera de sus paredes.
##
## Se prueba de verdad (se monta, se mira si funciona y se deshace), así que el plano que se
## enseña es exactamente lo que se hará.

const PATH := "res://data/habitaciones_hechas.json"
const SIDES := { "arriba": Vector2i(0, -1), "derecha": Vector2i(1, 0), "abajo": Vector2i(0, 1), "izquierda": Vector2i(-1, 0) }

static var _catalog: Array = []


## Las habitaciones hechas, en el orden del JSON.
static func catalog() -> Array:
	if _catalog.is_empty():
		var text := FileAccess.get_file_as_string(PATH)
		var parsed = JSON.parse_string(text)
		if parsed is Array:
			_catalog = parsed
	return _catalog


static func find(id: String) -> Dictionary:
	for p in catalog():
		if p["id"] == id:
			return p
	return {}


## Tamaño de la habitación hecha con estos cuartos de vuelta.
static func size_of(preset: Dictionary, turns: int = 0) -> Vector2i:
	var s := Vector2i(int(preset["tamano"][0]), int(preset["tamano"][1]))
	return Vector2i(s.y, s.x) if posmod(turns, 2) == 1 else s


## La habitación girada y puesta en `origin`: {equipo: [{tipo, celda, rot}], puerta: borde (o
## NONE si es abierta), frente: casilla de fuera, delante de la puerta o del lado abierto}.
static func arranged(preset: Dictionary, origin: Vector2i, turns: int) -> Dictionary:
	var equipment: Array[Dictionary] = []
	for item in preset["equipo"]:
		equipment.append({ "tipo": item[0], "celda": origin + _turned(preset, Vector2i(int(item[1]), int(item[2])), turns), "rot": posmod(int(item[3]) + turns, 4) })
	var size := size_of(preset)
	var door_cell := Vector2i(int((size.x - 1) / 2), size.y - 1)
	var side: Vector2i = SIDES["abajo"]
	if preset.has("puerta"):
		door_cell = Vector2i(int(preset["puerta"][0]), int(preset["puerta"][1]))
		side = SIDES[preset["puerta"][2]]
	var inside := origin + _turned(preset, door_cell, turns)
	var outside := inside + RestaurantLayout.rotate_cell(side, turns)
	return { "equipo": equipment, "frente": outside,
			"puerta": EdgeGrid.edge_between(inside, outside) if preset.has("puerta") else RoomDoor.NONE }


## Una casilla de la habitación sin girar, tras `turns` cuartos de vuelta.
static func _turned(preset: Dictionary, cell: Vector2i, turns: int) -> Vector2i:
	var size := size_of(preset)
	for i in posmod(turns, 4):
		cell = Vector2i(size.y - 1 - cell.y, cell.x)
		size = Vector2i(size.y, size.x)
	return cell


## Plano de poner esta habitación con su esquina de arriba a la izquierda en `origin`, girada
## `turns` cuartos de vuelta y con la puerta en el tramo `door` (o donde mejor vaya): {rect,
## coste, problema, equipo, bordes (paredes nuevas), puerta, puertas (tramos en los que puede
## ir), natural (¿mira a la sala por su lado bueno?)}.
static func plan(sim: RestaurantSim, id: String, origin: Vector2i, turns: int = 0, door: Vector2i = RoomDoor.NONE) -> Dictionary:
	return _try(sim, id, origin, turns, door, false)


## La pone y la paga. "" si se hizo, o el motivo.
static func place(sim: RestaurantSim, id: String, origin: Vector2i, turns: int = 0, door: Vector2i = RoomDoor.NONE) -> String:
	return _try(sim, id, origin, turns, door, true)["problema"]


## El giro con el que mejor queda centrada en esta casilla: el pedido si vale y mira a la sala;
## si no, el primero que mire a la sala (contra la pared de abajo se da la vuelta sola); si no,
## el primero que quepa.
static func best_turn(sim: RestaurantSim, id: String, cell: Vector2i, turns: int) -> int:
	var preset := find(id)
	var fits := -1
	for extra in [0, 2, 1, 3]:
		var t := posmod(turns + extra, 4)
		var rect := RoomStamp.centered_rect(sim.layout, size_of(preset, t), cell)
		var p := plan(sim, id, rect.position, t)
		if p["problema"] != "":
			continue
		if p["natural"]:
			return t
		if fits < 0:
			fits = t
	return fits if fits >= 0 else posmod(turns, 4)


## El siguiente giro con el que cabe centrada en esta casilla (el de al lado si no cabe ninguno).
static func next_turn(sim: RestaurantSim, id: String, cell: Vector2i, turns: int) -> int:
	var preset := find(id)
	for extra in [1, 2, 3]:
		var t := posmod(turns + extra, 4)
		var rect := RoomStamp.centered_rect(sim.layout, size_of(preset, t), cell)
		if plan(sim, id, rect.position, t)["problema"] == "":
			return t
	return posmod(turns + 1, 4)


static func _try(sim: RestaurantSim, id: String, origin: Vector2i, turns: int, door: Vector2i, commit: bool) -> Dictionary:
	var layout := sim.layout
	var preset := find(id)
	var no_edges: Array[Vector2i] = []
	var out := { "rect": Rect2i(), "coste": 0.0, "problema": "", "equipo": [], "bordes": no_edges, "puerta": RoomDoor.NONE,
			"puertas": no_edges, "natural": false }
	if preset.is_empty():
		out["problema"] = "Habitación desconocida"
		return out
	var tipo: String = preset["uso"]
	var rect := Rect2i(origin, size_of(preset, turns))
	out["rect"] = rect
	if rect.position.x < 0 or rect.position.y < 0 or rect.end.x > layout.size.x or rect.end.y > layout.size.y:
		out["problema"] = "No cabe ahí: se sale del local"
		return out
	var arrangement := arranged(preset, origin, turns)
	out["equipo"] = arrangement["equipo"]
	var problem := layout.room_problem(tipo, rect)
	if problem != "":
		out["problema"] = problem
		return out
	var people := sim.people_cells()
	for c in people:
		if rect.has_point(c):
			out["problema"] = "Hay alguien en medio"
			return out
	# Se monta de verdad, con lo que costaría cada cosa.
	var saved := {
		"walls": layout.walls.duplicate(true), "floors": layout.floors.duplicate(),
		"rooms": layout.rooms.duplicate(true), "furniture": layout.furniture.duplicate(true),
		"next_room": layout._next_room_id, "next_uid": layout._next_uid,
	}
	var cost := { "obras": 0.0, "suelos": 0.0, "muebles": 0.0 }
	layout.add_room(tipo, rect, true)
	for item in arrangement["equipo"]:
		problem = _equipment_problem(layout, item, people)
		if problem != "":
			break
		layout.add_furniture(item["tipo"], item["celda"], item["rot"])
		cost["muebles"] += sim.furniture_price(item["tipo"])
	var front: Vector2i = arrangement["frente"]
	out["natural"] = layout.inside(front) and layout.can_stand(front) and layout.room_at(front).get("tipo", "comedor") == "comedor"
	# Paredes y puerta, si su uso las lleva (una barra o un ropero son abiertos).
	if problem == "" and sim.room_has_walls(tipo):
		problem = _walls_problem(layout, rect)
		out["puertas"] = RoomDoor.options(layout, rect)
		out["natural"] = out["natural"] and out["puertas"].has(arrangement["puerta"])
		# La que ha elegido el jugador; si no, la suya de siempre si da a la sala; si no, la mejor.
		var wish := door
		if not out["puertas"].has(wish):
			wish = arrangement["puerta"] if out["natural"] else RoomDoor.NONE
		var border := WallPlan.room_border(layout, rect, wish)
		out["bordes"] = border["bordes"]
		out["puerta"] = border["puerta"]
		cost["obras"] += WallPlan.border_cost(border)
		WallPlan.build_border(layout, border)
		if problem == "" and RoomDoor.existing(layout, rect).is_empty():
			problem = "Ahí no hay por dónde ponerle una puerta"
	if problem == "":
		var cells: Array = []
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				cells.append(Vector2i(x, y))
		var material: String = layout.room_types.get(tipo, {}).get("suelo", "")
		if layout.floor_catalog.has(material):
			var changes := layout.floor_changes(cells, material)
			cost["suelos"] = sim.floor_paint_cost(changes, material)
			layout.set_floor(changes, material)
		layout._rebuild()
		if layout.accessibility_problem() != "":
			problem = "Cerraría el paso a otra parte del local"
	var total: float = 0.0 if sim.free_build else cost["obras"] + cost["suelos"] + cost["muebles"]
	out["coste"] = total
	if problem == "" and total > sim.finances.money:
		problem = "No hay dinero suficiente (cuesta %d €)" % int(total)
	out["problema"] = problem
	if commit and problem == "":
		if not sim.free_build:
			for k in cost:
				if cost[k] > 0.0:
					sim.finances.spend(k, cost[k])
		sim.notify_layout_changed()
		return out
	# Plano o fallo: todo como estaba.
	layout.walls = saved["walls"]
	layout.floors = saved["floors"]
	layout.rooms.assign(saved["rooms"])
	layout.furniture.assign(saved["furniture"])
	layout._next_room_id = saved["next_room"]
	layout._next_uid = saved["next_uid"]
	layout._rebuild()
	layout._recompute_finish_effects()
	return out


## Por qué no se puede poner este mueble de la habitación en su sitio ("" si se puede).
static func _equipment_problem(layout: RestaurantLayout, item: Dictionary, people: Array[Vector2i]) -> String:
	var def: Dictionary = layout.catalog[item["tipo"]]
	if def.get("pase", false):
		# El pase se recoge por fuera: ese lado tiene que dar a la sala, no a la calle ni a otro
		# cuarto.
		var pick_up := RoomReview.use_cell(layout, item["tipo"], item["celda"], item["rot"])
		if not layout.inside(pick_up) or not layout.can_stand(pick_up) or layout.room_at(pick_up).get("tipo", "comedor") != "comedor":
			return "El pase tiene que dar a la sala: gírala o muévela"
	var reason := layout.placement_problem(item["tipo"], item["celda"], item["rot"], -1, people)
	return "%s: %s" % [def["nombre"], reason.to_lower()] if reason != "" else ""


## ¿Quedaría un hueco en la pared por algo de fuera? (una silla que entra, un mueble que se usa
## desde dentro)
static func _walls_problem(layout: RestaurantLayout, rect: Rect2i) -> String:
	var blocked := WallPlan.furniture_edges(layout)
	for e in RoomDoor.around(rect):
		if blocked.has(e):
			return "Un mueble de fuera estorba la pared: %s" % String(layout.catalog[blocked[e]]["nombre"]).to_lower()
	return ""
