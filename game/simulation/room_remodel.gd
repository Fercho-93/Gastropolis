class_name RoomRemodel
extends RefCounted
## Cambia el contorno sin vender los muebles. Una sala nueva usa id 0. La vista previa
## ensaya la misma obra que la confirmación, sin emitir señales ni tocar la caja.

const DINING := ["comedor", "terraza", "galeria"]


static func room_by_id(layout: RestaurantLayout, id: int) -> Dictionary:
	for room in layout.rooms:
		if room["id"] == id:
			return room
	return {}


static func plan(sim: RestaurantSim, id: int, rect: Rect2i, tipo: String, wish := RoomDoor.NONE, commit := false) -> Dictionary:
	var layout := sim.layout
	var room := room_by_id(layout, id)
	var out := { "problema": "", "coste": 0.0, "bordes": [], "puerta": RoomDoor.NONE, "puertas": [],
			"obras": 0.0, "suelos": 0.0, "retirados": [] }
	out["problema"] = _check(sim, room, id, rect, tipo)
	if out["problema"] != "":
		return out
	var old: Rect2i = room.get("rect", Rect2i())
	var before: String = room.get("tipo", "")
	var enclosed := old.has_area() and (sim.room_has_walls(before) or (before == "comedor" and RoomReview.is_walled(layout, old)))
	var close := enclosed if tipo == before else sim.room_has_walls(tipo)
	var saved_walls := layout.walls
	var saved_floors := layout.floors
	var saved_rooms := layout.rooms
	layout.rooms = saved_rooms.duplicate(true)
	layout.walls = saved_walls.duplicate(true)
	layout.floors = saved_floors.duplicate()
	var own := WallPlan.own_border(layout, room) if enclosed else ([] as Array[Vector2i])
	var keep := EdgeGrid.rect_border(rect) if close else ([] as Array[Vector2i])
	var moved_door := {}
	var moved_walls := {}
	var auto_door := wish == RoomDoor.NONE
	for e in own:
		if keep.has(e):
			continue
		var seg: Dictionary = layout.walls[e]
		var projected := _project(old, rect, e)
		if seg["tipo"] == "puerta":
			moved_door = seg
			if wish == RoomDoor.NONE:
				wish = projected
		elif keep.has(projected) and not layout.walls.has(projected):
			moved_walls[projected] = seg
		elif seg["adorno"] != "" or seg["abertura"] != "":
			out["problema"] = "Retira antes la ventana o el adorno de la pared que desaparece"
			break
		layout.walls.erase(e)
		out["retirados"].append(e)
	if id == 0:
		layout.rooms.append({ "id": layout._next_room_id, "rect": rect, "tipo": tipo })
	else:
		var changed := room_by_id(layout, id)
		changed["rect"] = rect
		changed["tipo"] = tipo
		if tipo != before:
			changed.erase("libre")
	var price := float(layout.room_types[tipo]["precio_casilla"])
	var added := rect.get_area() - old.intersection(rect).get_area()
	out["obras"] = price * added
	if id != 0 and tipo != before:
		out["obras"] += maxf(0.0, price - float(layout.room_types[before]["precio_casilla"])) * (rect.get_area() - added)
	_floor(sim, room, rect, tipo, out)
	layout._rebuild()
	if close and out["problema"] == "":
		var before_border := layout.walls.duplicate(true)
		var building_cost: float = out["obras"]
		_enclose(sim, rect, wish, moved_walls, moved_door, out)
		# La puerta más cercana puede dar a un rincón sin salida entre dos mesas.
		# Si no se ha elegido a mano, busca una por la que se pueda servir de verdad.
		if auto_door and out["problema"] != "":
			var first: Vector2i = out["puerta"]
			for e in out["puertas"]:
				if e == first or not RoomDoor.opens_to_dining(layout, rect, e):
					continue
				layout.walls = before_border.duplicate(true)
				layout._rebuild()
				out["obras"] = building_cost
				out["problema"] = ""
				_enclose(sim, rect, e, moved_walls, moved_door, out)
				if out["problema"] == "":
					break
	elif out["problema"] == "":
		out["problema"] = _access(sim)
	out["coste"] = 0.0 if sim.free_build else out["obras"] + out["suelos"]
	if out["problema"] == "" and out["coste"] > 0.0 and out["coste"] > sim.finances.money:
		out["problema"] = "Faltan fondos para la obra de %d €" % int(out["coste"])
	if commit and out["problema"] == "":
		if id == 0:
			layout._next_room_id += 1
		for k in ["obras", "suelos"]:
			if not sim.free_build and out[k] > 0.0:
				sim.finances.spend(k, out[k])
		sim.notify_layout_changed()
	else:
		layout.walls = saved_walls
		layout.floors = saved_floors
		layout.rooms = saved_rooms
		layout._rebuild()
	return out


static func _access(sim: RestaurantSim) -> String:
	var layout := sim.layout
	var problem := layout.accessibility_problem()
	if problem != "":
		return problem
	for c in sim.people_cells():
		if layout.inside(c) and layout.find_path(layout.reception_cell, c).is_empty():
			return "Alguien se quedaría encerrado"
	return ""


static func _check(sim: RestaurantSim, room: Dictionary, id: int, rect: Rect2i, tipo: String) -> String:
	var layout := sim.layout
	if not layout.room_types.has(tipo) or (id != 0 and room.is_empty()):
		return "Vuelve a elegir la habitación"
	if not rect.has_area() or not Rect2i(Vector2i.ZERO, layout.size).encloses(rect):
		return "Dibuja dentro del solar"
	if id == 0:
		if tipo not in DINING:
			return "Elige un espacio para mesas"
		var problem := layout.room_problem(tipo, rect)
		if problem != "":
			return problem
	else:
		var old: Rect2i = room["rect"]
		if rect == old and tipo == room["tipo"]:
			return "Arrastra una flecha para cambiar el tamaño"
		if tipo != room["tipo"] and (tipo not in DINING or room["tipo"] not in DINING):
			return "Esta sala tiene otro uso"
		if not rect.intersects(old):
			return "Conserva parte del espacio original"
		var minimum := 1 if room.get("libre", false) and tipo == "comedor" else int(layout.room_types[tipo]["minimo"])
		if rect.get_area() < minimum:
			return "Necesita al menos %d casillas" % minimum
		for other in layout.rooms:
			if other["id"] != id and rect.intersects(other["rect"]):
				return "Se solapa con otra habitación"
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				if not layout.buildable.has(Vector2i(x, y)):
					return "Deja libre la entrada y los puestos fijos"
	# El contorno no puede llevarse media mesa ni dejar un aparato al otro lado.
	for f in layout.furniture:
		var def: Dictionary = layout.catalog[f["tipo"]]
		var fp := layout.footprint(f["tipo"], f["celda"], f["rot"])
		var parts: Array = fp["solid"] + fp["seats"] + [f["celda"]]
		var inside := rect.has_point(f["celda"])
		var belonged := not room.is_empty() and (room["rect"] as Rect2i).has_point(f["celda"])
		var reason := "Mueve antes %s" % String(def["nombre"]).to_lower()
		if belonged and not inside and (tipo not in DINING or RoomUsage.purpose(layout, f["tipo"]) != ""):
			return reason
		if inside and not belonged and tipo not in DINING:
			return reason
		if inside and tipo in DINING and RoomUsage.purpose(layout, f["tipo"]) != "":
			return reason
		for c in parts:
			if rect.has_point(c) != inside:
				return reason + " para que quepa entero"
		if def.has("uso") and inside and not def.get("techo", false):
			var use := RoomReview.use_cell(layout, f["tipo"], f["celda"], f["rot"])
			if rect.has_point(use) == bool(def.get("pase", false)):
				return "El pase debe quedar en el borde, hacia la sala" if def.get("pase", false) else reason + " para poder usarlo"
	return ""


## El acabado de la pared acompaña al lado que se estira. Un paño compartido queda fijo.
static func _project(old: Rect2i, rect: Rect2i, edge: Vector2i) -> Vector2i:
	if EdgeGrid.runs_along_x(edge):
		return Vector2i(edge.x, 2 * (rect.position.y if edge.y == 2 * old.position.y - 1 else rect.end.y) - 1)
	return Vector2i(2 * (rect.position.x if edge.x == 2 * old.position.x - 1 else rect.end.x) - 1, edge.y)


static func _enclose(sim: RestaurantSim, rect: Rect2i, wish: Vector2i, moved: Dictionary, door: Dictionary, out: Dictionary) -> void:
	var layout := sim.layout
	var blocked := WallPlan.furniture_edges(layout)
	for e in EdgeGrid.rect_border(rect):
		if blocked.has(e):
			out["problema"] = "Un mueble quedaría atravesado por la pared"
			return
	# Una puerta conservada sigue dando servicio. El selector sirve para la que
	# hay que reconstruir, no para perforar una segunda puerta por accidente.
	if RoomDoor.existing(layout, rect).is_empty():
		out["puertas"] = RoomDoor.options(layout, rect)
	else:
		wish = RoomDoor.NONE
	var border := WallPlan.room_border(layout, rect, wish)
	var chosen: Vector2i = border["puerta"]
	out["bordes"] = border["bordes"]
	out["puerta"] = chosen
	if chosen != RoomDoor.NONE:
		var seg: Dictionary = layout.walls.get(chosen, moved.get(chosen, {}))
		if seg.get("abertura", "") != "" or seg.get("adorno", "") != "":
			out["problema"] = "Elige una puerta en un tramo sin ventana ni adorno"
			return
	out["obras"] += WallPlan.border_cost(border)
	WallPlan.build_border(layout, border)
	for e in moved:
		if e != chosen:
			layout.walls[e] = moved[e]
			out["obras"] -= RestaurantSim.WALL_PRICE
	if not door.is_empty() and chosen != RoomDoor.NONE:
		layout.walls[chosen] = door
		out["obras"] -= RestaurantSim.DOOR_PRICE
	layout._rebuild()
	if RoomDoor.existing(layout, rect).is_empty():
		out["problema"] = "Deja hueco para una puerta hacia la sala"
	else:
		out["problema"] = _access(sim)


static func _floor(sim: RestaurantSim, room: Dictionary, rect: Rect2i, tipo: String, out: Dictionary) -> void:
	var layout := sim.layout
	var old: Rect2i = room.get("rect", Rect2i())
	var material: String = layout.room_types[tipo]["suelo"]
	if old.has_area():
		for c in RoomDemolition.floor_reset(layout, room):
			if not rect.has_point(c):
				layout.floors[c] = layout.base_floor(c)
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var c := Vector2i(x, y)
			if old.has_point(c):
				continue
			# Continúa el acabado que había al borde, incluso si se pintó a mano.
			var use := material
			if old.has_area():
				var near := c.clamp(old.position, old.end - Vector2i.ONE)
				use = layout.floors.get(near, material)
				if use == LotPlan.GRASS:
					use = material
			if layout.floors.get(c, "") != use and layout.floor_catalog.has(use):
				out["suelos"] += float(layout.floor_catalog[use]["precio"])
				layout.floors[c] = use
