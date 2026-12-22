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
	for item in layout.plan_equipment(tipo, rect, preset.get("publico", "")):
		var group: String = item.get("uno", "")
		if group != "" and placed.has(group):
			continue
		if layout.placement_problem(item["tipo"], item["celda"], item["rot"], -1, people) != "":
			continue
		layout.add_furniture(item["tipo"], item["celda"], item["rot"], _finish(layout, preset, item["tipo"]))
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
	if problem == "":
		var budget: float = INF if sim.free_build else sim.finances.money - (cost["obras"] + cost["suelos"] + cost["muebles"])
		cost["muebles"] += _add_extras(sim, preset, room, rect, budget)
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


## Los adornos de la habitación hecha («extras» del JSON): una lámpara sobre el mueble
## principal, una planta en un rincón... Van al final, con las paredes y la puerta ya puestas,
## y solo los que caben sin estorbar y se pueden pagar: si no, la habitación sale igual, sin él.
## Devuelve lo que cuestan.
static func _add_extras(sim: RestaurantSim, preset: Dictionary, room: Dictionary, rect: Rect2i, budget: float) -> float:
	var layout := sim.layout
	var cost := 0.0
	for extra in preset.get("extras", []):
		var tipo: String = extra["tipo"]
		if not layout.catalog.has(tipo) or cost + sim.furniture_price(tipo) > budget:
			continue
		for spot in _extra_spots(layout, String(extra["donde"]), rect):
			var cell: Vector2i = spot[0]
			var rot: int = spot[1]
			# Dos adornos iguales, con al menos una casilla entre ellos (dos lámparas sobre la
			# barra, repartidas).
			if layout.furniture.any(func(f): return f["tipo"] == tipo and (f["celda"] - cell).length_squared() <= 1):
				continue
			if layout.placement_problem(tipo, cell, rot) != "":
				continue
			var uid := layout.add_furniture(tipo, cell, rot, _finish(layout, preset, tipo))
			# Un adorno no puede cambiar el uso de la habitación ni dejarla sin funcionar.
			var now := layout.room_at(rect.position)
			if now.get("tipo", "") != room["tipo"] or not layout.room_ready(now) or layout.accessibility_problem() != "" or not _fronts_free(layout, rect):
				layout.remove_furniture(uid)
				continue
			cost += sim.furniture_price(tipo)
			break
	return cost


## El acabado de la habitación hecha («acabado» del JSON), si este mueble lo tiene.
static func _finish(layout: RestaurantLayout, preset: Dictionary, tipo: String) -> String:
	var wanted: String = preset.get("acabado", "")
	for v in layout.catalog.get(tipo, {}).get("variantes", []):
		if v["id"] == wanted:
			return wanted
	return ""


## ¿Se puede uno poner delante de cada aparato de la cocina?
static func _fronts_free(layout: RestaurantLayout, rect: Rect2i) -> bool:
	for f in layout.furniture:
		if rect.has_point(f["celda"]) and layout.catalog[f["tipo"]].get("zona", "") == "Cocina" \
				and not layout.can_stand(f["celda"] + RestaurantLayout.rotate_cell(Vector2i(0, 1), f["rot"])):
			return false
	return true


## [casilla, giro] donde probar un extra, en orden: «sobre:<tipo>» = encima de ese mueble (lo
## que cuelga del techo); «rincon» = las esquinas, primero las del fondo; «pared» = de espaldas a
## la pared, en fila: primero la del fondo y luego las de los lados.
static func _extra_spots(layout: RestaurantLayout, where: String, rect: Rect2i) -> Array:
	var out := []
	if where == "pared":
		for x in range(rect.position.x, rect.end.x):
			out.append([Vector2i(x, rect.position.y), 0])
		for y in range(rect.position.y, rect.end.y):
			out.append([Vector2i(rect.position.x, y), 3])
		for y in range(rect.position.y, rect.end.y):
			out.append([Vector2i(rect.end.x - 1, y), 1])
		for x in range(rect.position.x, rect.end.x):
			out.append([Vector2i(x, rect.end.y - 1), 2])
	elif where.begins_with("sobre:"):
		for f in layout.furniture:
			if f["tipo"] == where.substr(6) and rect.has_point(f["celda"]):
				out.append([f["celda"], 0])
	elif where == "rincon":
		var a := rect.position
		var b := rect.end - Vector2i.ONE
		for c in [a, Vector2i(b.x, a.y), Vector2i(a.x, b.y), b]:
			if not out.has([c, 0]):
				out.append([c, 0])
	return out
