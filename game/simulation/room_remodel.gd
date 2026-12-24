class_name RoomRemodel
extends RefCounted
## Cambia el contorno sin vender los muebles. Una sala nueva usa id 0. La vista previa
## ensaya la misma obra que la confirmación, sin emitir señales ni tocar la caja.

const DINING := ["comedor", "terraza", "galeria"]


## Una zona que recibe clientes conserva los tiradores y las opciones de
## cerramiento aunque el primer mueble le haya dado nombre de barra o ropero.
static func can_change_enclosure(room: Dictionary) -> bool:
	var tipo: String = room.get("tipo", "")
	return tipo in DINING or (room.get("libre", false) and tipo in ["barra", "ropero"])


static func room_by_id(layout: RestaurantLayout, id: int) -> Dictionary:
	for room in layout.rooms:
		if room["id"] == id:
			return room
	return {}


static func plan(sim: RestaurantSim, id: int, rect: Rect2i, tipo: String, wish := RoomDoor.NONE, commit := false) -> Dictionary:
	var layout := sim.layout
	var room := room_by_id(layout, id)
	# En una planta a medida, cambiar el uso de una terraza también debe
	# cubrirla. El plano recuerda la envolvente anterior hasta comprobar
	# juntos el acceso, el mobiliario y el importe de las dos operaciones.
	if not _needs_roof_change(layout, room, tipo, rect):
		return _plan_room(sim, id, rect, tipo, wish, commit)
	var walls := layout.walls
	var floors := layout.floors
	var coverage := layout.coverage
	var edges := layout.surface_edges
	var patio := tipo == "terraza"
	var roof := preload("res://simulation/lot_surface.gd").plan(sim, rect, patio,
			wish if patio else RoomDoor.NONE, false, false, true, id)
	if roof.problema != "":
		roof["otras_puertas"] = []
		return roof
	var out := _plan_room(sim, id, rect, tipo, RoomDoor.NONE if patio else wish, commit, roof.coste)
	out.bordes.append_array(roof.bordes)
	out.retirados.append_array(roof.retirados)
	if patio and roof.puerta != RoomDoor.NONE:
		out.puerta = roof.puerta
		out.puertas = roof.puertas
	if not commit or out.problema != "":
		layout.walls = walls
		layout.floors = floors
		layout.coverage = coverage
		layout.surface_edges = edges
		layout._rebuild()
		layout._recompute_finish_effects()
	return out


static func _needs_roof_change(layout: RestaurantLayout, room: Dictionary, tipo: String, rect: Rect2i) -> bool:
	if layout.coverage.is_empty() or not can_change_enclosure(room) or room.tipo == tipo or rect != room.rect:
		return false
	if tipo not in DINING or (room.tipo != "terraza" and tipo != "terraza") or layout.room_has_insets(room):
		return false
	for c in layout.room_cells(room):
		if (layout.coverage.get(c) == LotPlan.BUILDING) == (tipo == "terraza"):
			return true
	return false


static func _plan_room(sim: RestaurantSim, id: int, rect: Rect2i, tipo: String, wish: Vector2i, commit: bool, roof_cost := 0.0) -> Dictionary:
	var layout := sim.layout
	var room := room_by_id(layout, id)
	var out := { "problema": "", "coste": 0.0, "bordes": [], "puerta": RoomDoor.NONE, "puertas": [],
			"obras": 0.0, "suelos": 0.0, "retirados": [], "otras_puertas": [] }
	var old: Rect2i = room.get("rect", Rect2i())
	var before: String = room.get("tipo", "")
	# Un mostrador o un perchero cambian el uso de una habitación libre,
	# pero sus paredes y su puerta deben seguir acompañándola al ampliarla.
	var enclosed: bool = old.has_area() and not room.get("abierta", false) \
			and (sim.room_has_walls(before) or (before in ["comedor", "barra", "ropero"] and RoomReview.is_walled(layout, old)))
	var close := enclosed if tipo == before else sim.room_has_walls(tipo)
	out["problema"] = _check(sim, room, id, rect, tipo, close)
	if out["problema"] != "":
		return out
	var saved_walls := layout.walls
	var saved_floors := layout.floors
	var saved_rooms := layout.rooms
	layout.rooms = saved_rooms.duplicate(true)
	layout.walls = saved_walls.duplicate(true)
	layout.floors = saved_floors.duplicate()
	var own := WallPlan.own_border(layout, room) if enclosed else ([] as Array[Vector2i])
	var keep := EdgeGrid.rect_border(rect) if close else ([] as Array[Vector2i])
	var moved_doors := {}
	var moved_walls := {}
	var auto_door := wish == RoomDoor.NONE
	for e in own:
		if keep.has(e):
			continue
		var seg: Dictionary = layout.walls[e]
		var projected := _project(old, rect, e)
		if seg["tipo"] == "puerta":
			moved_doors[projected] = seg
		elif keep.has(projected) and not layout.walls.has(projected):
			moved_walls[projected] = seg
		elif seg["adorno"] != "" or seg["abertura"] != "":
			out["problema"] = "Retira antes la ventana o el adorno de la pared que desaparece"
			break
		layout.walls.erase(e)
		out["retirados"].append(e)
	var changed := room_by_id(layout, id)
	if id == 0:
		changed = { "id": layout._next_room_id, "rect": rect, "tipo": tipo, "suelo_anterior": {} }
		layout.rooms.append(changed)
	else:
		changed["rect"] = rect
		changed["tipo"] = tipo
		if tipo != before:
			changed.erase("libre")
			changed.erase("abierta")
	# Una sala abierta, incluso en una esquina, no es dueña de los tabiques
	# que encuentra al dibujarla. El cierre manual posterior se detecta aparte.
	if tipo == "comedor" and not close:
		changed["abierta"] = true
	var price := float(layout.room_types[tipo]["precio_casilla"])
	var added := rect.get_area() - old.intersection(rect).get_area()
	out["obras"] = price * added + roof_cost
	if id != 0 and tipo != before:
		out["obras"] += maxf(0.0, price - float(layout.room_types[before]["precio_casilla"])) * (layout.room_area(changed) - added)
	_floor(sim, room, changed, out)
	if tipo == "terraza" and LotPlan.is_lot(layout):
		# En un solar sin edificio, el límite de la terraza ya es barandilla.
		# El resto del solar se puede cerrar luego sin pagar dos veces ese tramo.
		for e in EdgeGrid.rect_border(rect):
			if WallPlan.is_shell(layout, e) and not LotPlan.is_entrance(layout, e) and not layout.walls.has(e):
				out["bordes"].append(e)
				layout.walls[e] = WallPlan.segment("pared", RestaurantLayout.RAW_WALL)
				layout.walls[e]["barandilla"] = true
				out["obras"] += RestaurantSim.WALL_PRICE
	layout._rebuild()
	if tipo == "terraza" and out.problema == "":
		out.problema = terrace_access(layout, rect, wish, out)
		if out.puerta != RoomDoor.NONE:
			out.obras += RestaurantSim.DOOR_PRICE
	if close and out["problema"] == "":
		var before_border := layout.walls.duplicate(true)
		var building_cost: float = out["obras"]
		_enclose(sim, rect, wish, moved_walls, moved_doors, out)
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
				_enclose(sim, rect, e, moved_walls, moved_doors, out)
				if out["problema"] == "":
					break
	elif out["problema"] == "":
		out["problema"] = WallPlan.access_problem(layout, sim.people_cells())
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


## Una terraza exterior necesita comunicación con la sala. No se cuenta el
## jardín como pasillo ni se compra otra puerta si se puede usar un paso.
static func terrace_access(layout: RestaurantLayout, rect: Rect2i, wish: Vector2i, out: Dictionary) -> String:
	if layout.coverage.is_empty():
		return ""
	var blocked := WallPlan.furniture_edges(layout)
	var options: Array[Vector2i] = []
	var front := rect.has_point(layout.reception_cell)
	for e in EdgeGrid.rect_border(rect):
		var neighbor := RoomDoor.outer_cell(rect, e)
		if not LotPlan.in_use(layout, neighbor) or not layout.dining_at(neighbor):
			continue
		if not front and not layout.reachable_floor(neighbor):
			continue
		var inside := RoomDoor.inner_cell(rect, e)
		if layout.can_step(inside, neighbor):
			return ""
		if layout.walls.get(e, {}).get("tipo") == "pared" and RoomDoor.passage_problem(layout, e, blocked) == "":
			options.append(e)
	if options.is_empty():
		return "Conecta la terraza con la sala o el patio y deja libre un paso"
	out.puertas = options
	if wish != RoomDoor.NONE and not options.has(wish):
		return "Elige un acceso marcado al lado de la terraza"
	out.puerta = wish if wish != RoomDoor.NONE else RoomDoor.nearest(options, Vector2(layout.reception_cell))
	WallPlan.build(layout, [out.puerta], "puerta")
	return ""


static func _check(sim: RestaurantSim, room: Dictionary, id: int, rect: Rect2i, tipo: String, close: bool) -> String:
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
		if tipo != room["tipo"] and (tipo not in DINING or not can_change_enclosure(room)):
			return "Esta sala tiene otro uso"
		if not rect.intersects(old):
			return "Conserva parte del espacio original"
		var flexible: bool = room.get("libre", false) and tipo == room["tipo"] and can_change_enclosure(room)
		var minimum := 1 if flexible else int(layout.room_types[tipo]["minimo"])
		if rect.get_area() < minimum:
			return "Necesita al menos %d casillas" % minimum
		var remaining := rect.get_area()
		for other in layout.rooms:
			if other.id == id:
				continue
			if old.encloses(other.rect):
				if not rect.encloses(other.rect):
					return "La reforma cortaría una estancia interior. Mueve primero su límite"
				if tipo != room.tipo and tipo != RoomUsage.DEFAULT:
					return "Conserva la sala que rodea los cuartos. Dibuja la terraza solo en la parte libre"
				remaining -= other.rect.get_area()
			elif other.rect.encloses(old):
				if not layout.can_inset(other, rect, id):
					return "Deja espacio para la sala y los demás cuartos"
			elif rect.intersects(other.rect):
				return "Se solapa con otra habitación"
		if remaining < minimum:
			return "Deja espacio útil en la sala alrededor de los cuartos"
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				if old.has_point(Vector2i(x, y)) and not layout.room_contains(room, Vector2i(x, y)):
					continue
				var reason := layout.room_cell_problem(RoomUsage.DEFAULT if flexible else tipo, Vector2i(x, y), close)
				if reason != "":
					return reason
	# El contorno no puede llevarse media mesa ni dejar un aparato al otro lado.
	var shared := tipo in DINING or can_change_enclosure(room)
	for f in layout.furniture:
		if not room.is_empty() and room.rect.has_point(f.celda) and not layout.room_contains(room, f.celda):
			continue
		var def: Dictionary = layout.catalog[f["tipo"]]
		var fp := layout.footprint(f["tipo"], f["celda"], f["rot"])
		var parts: Array = fp["solid"] + fp["seats"] + [f["celda"]]
		var inside := rect.has_point(f["celda"])
		var belonged := not room.is_empty() and (room["rect"] as Rect2i).has_point(f["celda"])
		var reason := "Mueve antes %s" % String(def["nombre"]).to_lower()
		if room.get("tipo", "") == "terraza" and not layout.coverage.is_empty() and layout.needs_surface(f.tipo):
			var support := parts.duplicate()
			if def.has("uso"):
				support.append(RoomReview.use_cell(layout, f.tipo, f.celda, f.rot))
			for cell in support:
				if not layout.coverage.has(cell) and not rect.has_point(cell) and room.rect.has_point(cell):
					return reason + " para que no quede sobre el jardín"
		var public_item := RoomUsage.public_item(layout, f["tipo"])
		var exclusive := not public_item and RoomUsage.purpose(layout, f["tipo"]) != ""
		if belonged and not inside and (not shared or exclusive):
			return reason
		if inside and not belonged and not shared:
			return reason
		if inside and shared and exclusive:
			return reason
		for c in parts:
			if rect.has_point(c) != inside:
				return reason + " para que quepa entero"
		if def.has("uso") and not def.get("techo", false) and not f.get("auxiliar", false):
			var use := RoomReview.use_cell(layout, f["tipo"], f["celda"], f["rot"])
			if not inside and rect.has_point(use) and not shared:
				return reason + " para dejar libre su puesto"
			if not inside or (shared and public_item and not close):
				continue
			if rect.has_point(use) == bool(def.get("pase", false)):
				return "El pase debe quedar en el borde, hacia la sala" if def.get("pase", false) else reason + " para poder usarlo"
	return ""


## El acabado de la pared acompaña al lado que se estira. Un paño compartido queda fijo.
static func _project(old: Rect2i, rect: Rect2i, edge: Vector2i) -> Vector2i:
	if EdgeGrid.runs_along_x(edge):
		return Vector2i(edge.x, 2 * (rect.position.y if edge.y == 2 * old.position.y - 1 else rect.end.y) - 1)
	return Vector2i(2 * (rect.position.x if edge.x == 2 * old.position.x - 1 else rect.end.x) - 1, edge.y)


static func _enclose(sim: RestaurantSim, rect: Rect2i, wish: Vector2i, moved: Dictionary, doors: Dictionary, out: Dictionary) -> void:
	var layout := sim.layout
	var blocked := WallPlan.furniture_edges(layout)
	for e in EdgeGrid.rect_border(rect):
		if blocked.has(e):
			out["problema"] = "Un mueble quedaría atravesado por la pared"
			return
	# Cada puerta viaja con su pared, incluso si queda otra en un lado fijo.
	# Un recorte puede eliminar su tramo. Se busca el libre más próximo.
	var fixed := RoomDoor.existing(layout, rect)
	var options: Array[Vector2i] = []
	for edge in RoomDoor.options(layout, rect):
		var wall: Dictionary = moved.get(edge, {})
		if not fixed.has(edge) and wall.get("abertura", "") == "" and wall.get("adorno", "") == "":
			options.append(edge)
	out["puertas"] = options.duplicate()
	out["otras_puertas"] = []
	if wish != RoomDoor.NONE and not options.has(wish):
		out["problema"] = "Elige un tramo libre para la puerta"
		return
	if doors.size() > options.size():
		out["problema"] = "No caben todas las puertas. Mueve o retira alguna antes de reformar"
		return
	if wish == RoomDoor.NONE and not doors.is_empty():
		wish = RoomDoor.nearest(options, EdgeGrid.world_center(doors.keys()[0]))
	var border := WallPlan.room_border(layout, rect, wish)
	var chosen: Vector2i = border["puerta"]
	out["bordes"] = border["bordes"]
	out["puerta"] = chosen
	if chosen != RoomDoor.NONE and not options.has(chosen):
		out["problema"] = "Elige una puerta en un tramo sin ventana ni adorno"
		return
	var placed := {}
	for target in doors:
		var edge := chosen if placed.is_empty() else RoomDoor.nearest(options, EdgeGrid.world_center(target))
		if not placed.is_empty():
			out["otras_puertas"].append(edge)
		placed[edge] = doors[target]
		options.erase(edge)
	out["obras"] += WallPlan.border_cost(border)
	WallPlan.build_border(layout, border)
	for e in moved:
		if e != chosen and not placed.has(e):
			layout.walls[e] = moved[e]
			out["obras"] -= RestaurantSim.WALL_PRICE
	for e in placed:
		layout.walls[e] = placed[e]
		# La primera está presupuestada como puerta, las demás como tramos
		# de pared si faltaban. Se reutilizan sin comprarlas de nuevo.
		if e == chosen:
			out["obras"] -= RestaurantSim.DOOR_PRICE
		elif border["bordes"].has(e):
			out["obras"] -= RestaurantSim.WALL_PRICE
	layout._rebuild()
	if not RoomDoor.has_access(layout, rect):
		out["problema"] = "Deja hueco para una puerta hacia la sala"
	else:
		out["problema"] = WallPlan.access_problem(layout, sim.people_cells())
	# Dos galerías pueden compartir una puerta y quedar aisladas juntas. Solo
	# se descarta buscar otra cuando ya hay salida hasta la recepción.
	if out["problema"] == "" and chosen == RoomDoor.NONE:
		out["puertas"] = []


static func _floor(sim: RestaurantSim, room: Dictionary, changed: Dictionary, out: Dictionary) -> void:
	var layout := sim.layout
	var old: Rect2i = room.get("rect", Rect2i())
	var rect: Rect2i = changed["rect"]
	var material: String = layout.room_types[changed["tipo"]]["suelo"]
	# Solo se retira lo que puso la obra, aunque la terraza se haya acristalado
	# y su suelo original ya no coincida con el que trae una galería nueva.
	var previous: Dictionary = changed["suelo_anterior"]
	for c in room.get("suelo_anterior", {}):
		if not rect.has_point(c):
			layout.floors[c] = previous[c]
			previous.erase(c)
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var c := Vector2i(x, y)
			if old.has_point(c) or not layout.room_contains(changed, c) or layout.floors.get(c, "") not in [LotPlan.GRASS, layout.base_floor(c)]:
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
				previous[c] = layout.floors[c]
				layout.floors[c] = use
