class_name RoomPresets
extends RefCounted
## Habitaciones ya hechas (data/habitaciones_hechas.json), como las salas prediseñadas de
## los Sims: se elige una, se toca dónde va su esquina y sale de una vez con sus paredes y su
## puerta (si su uso las lleva), su suelo y su equipo básico. Quedan como habitaciones libres
## (RoomUsage): luego se puede cambiar lo que se quiera.
##
## Se prueba de verdad (se monta, se mira si funciona y se deshace), así que el plano que se
## enseña es exactamente lo que se hará.

const PATH := "res://data/habitaciones_hechas.json"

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


## Tamaño de la habitación hecha (girada, si `turned`).
static func size_of(preset: Dictionary, turned: bool = false) -> Vector2i:
	var s := Vector2i(int(preset["tamano"][0]), int(preset["tamano"][1]))
	return Vector2i(s.y, s.x) if turned else s


## Plano de poner esta habitación con su esquina de arriba a la izquierda en `origin`:
## {rect, coste, problema}.
static func plan(sim: RestaurantSim, id: String, origin: Vector2i, turned: bool = false) -> Dictionary:
	return _try(sim, id, origin, turned, false)


## La pone y la paga. "" si se hizo, o el motivo.
static func place(sim: RestaurantSim, id: String, origin: Vector2i, turned: bool = false) -> String:
	return _try(sim, id, origin, turned, true)["problema"]


static func _try(sim: RestaurantSim, id: String, origin: Vector2i, turned: bool, commit: bool) -> Dictionary:
	var layout := sim.layout
	var preset := find(id)
	var out := { "rect": Rect2i(), "coste": 0.0, "problema": "" }
	if preset.is_empty():
		out["problema"] = "Habitación desconocida"
		return out
	var tipo: String = preset["uso"]
	var rect := Rect2i(origin, size_of(preset, turned))
	out["rect"] = rect
	if rect.position.x < 0 or rect.position.y < 0 or rect.end.x > layout.size.x or rect.end.y > layout.size.y:
		out["problema"] = "No cabe ahí: se sale del local"
		return out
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
	var room := layout.room_at(rect.position)
	# El equipo, como lo pondría uno a mano (con "uno", basta el primero que quepa).
	var placed := {}
	for item in layout.plan_equipment(tipo, rect):
		var group: String = item.get("uno", "")
		if group != "" and placed.has(group):
			continue
		if layout.placement_problem(item["tipo"], item["celda"], item["rot"], -1, people) != "":
			continue
		layout.add_furniture(item["tipo"], item["celda"], item["rot"])
		cost["muebles"] += sim.furniture_price(item["tipo"])
		if group != "":
			placed[group] = true
	if not layout.room_ready(room):
		problem = "Ahí no cabe su equipo: falta %s" % ", ".join(layout.room_missing(room)).to_lower()
	# Paredes y puerta, si su uso las lleva (una barra o un ropero son abiertos).
	if problem == "" and sim.room_has_walls(tipo):
		var border := WallPlan.room_border(layout, rect)
		var edges: Array = border["bordes"]
		if not edges.is_empty():
			WallPlan.build(layout, edges, "pared")
			cost["obras"] += edges.size() * RestaurantSim.WALL_PRICE
		if border["puerta"] != RestaurantLayout.NONE:
			WallPlan.build(layout, [border["puerta"]], "puerta")
			cost["obras"] += RestaurantSim.DOOR_PRICE - RestaurantSim.WALL_PRICE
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
