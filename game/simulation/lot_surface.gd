extends RefCounted
## La planta se dibuja por casillas, sin asignar usos. Al sumar dos alas
## se retira la divisoria de obra, pero se dejan los tabiques del jugador.

const COVER_PRICE := 5.0
const UNCOVER_PRICE := 2.0
const DIRECTIONS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]


## El atajo de solar completo puede respetar lo construido o transformarlo.
## El dibujo manual sustituye solo lo seleccionado.
static func plan(sim: RestaurantSim, rect: Rect2i, patio: bool, wish: Vector2i, commit: bool,
		whole := false, convert := true, remodel_id := 0) -> Dictionary:
	var layout := sim.layout
	var work := {"problema": "", "coste": 0.0, "celdas": [], "suelo": [], "bordes": [], "vallas": [], "retirados": [],
			"puerta": RoomDoor.NONE, "puertas": [], "con_puerta": false, "reforma": 0.0, "nuevas": 0, "modificadas": 0,
			"posibles": 0, "protegidos": []}
	if not LotPlan.is_lot(layout) or not rect.has_area() or not Rect2i(Vector2i.ZERO, layout.size).encloses(rect):
		work.problema = "Dibuja dentro del solar"
		return work
	var previous := _existing(layout)
	var next := previous.duplicate()
	var kind := LotPlan.YARD if patio else LotPlan.BUILDING
	var edges := {}
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var c := Vector2i(x, y)
			work.celdas.append(c)
			var room := layout.room_at(c)
			var target := kind
			if not room.is_empty() and room.id != remodel_id and room.tipo not in ["comedor", "barra", "ropero"]:
				var protected := LotPlan.YARD if room.tipo == "terraza" else LotPlan.BUILDING
				if not whole and kind != protected:
					work.problema = "Cambia antes la terraza a sala en Reformar" if room.tipo == "terraza" else "Deja fuera del patio los cuartos cerrados"
					return work
				target = protected
			elif previous.has(c) and previous[c] != target:
				work.posibles += 1
				if not convert:
					target = previous[c]
			if not previous.has(c):
				work.nuevas += 1
			elif previous[c] != target:
				work.modificadas += 1
				if not sim.free_build:
					work.reforma += COVER_PRICE if target == LotPlan.BUILDING else UNCOVER_PRICE
			next[c] = target
			if layout.floors.get(c, "") == LotPlan.GRASS:
				work.suelo.append(c)
			for dir in DIRECTIONS:
				edges[c * 2 + dir] = true
	for f in layout.furniture:
		if rect.has_point(f.celda) and next[f.celda] == LotPlan.YARD and layout.catalog[f.tipo].get("techo", false):
			work.problema = "Retira antes las lámparas de techo de la zona que quedará al aire libre"
			return work
	var blocked := WallPlan.furniture_edges(layout)
	var walls := layout.walls.duplicate(true)
	var owned := layout.surface_edges.duplicate(true)
	for e in edges:
		var error := _boundary(layout, e, next, walls, owned, blocked, work)
		if error != "":
			work.problema = error
			return work
	if work.nuevas + work.modificadas == 0 and work.retirados.is_empty() and work.bordes.is_empty() and work.suelo.is_empty():
		work.problema = "La selección ya está al aire libre" if patio else "La selección ya está cubierta"
		return work
	# Cualquier ensayo debe dejar sin cambios también los puestos de trabajo
	# que dependen del contorno, no solo el diccionario de paredes.
	var old_walls := layout.walls
	var old_floors := layout.floors
	var old_coverage := layout.coverage
	layout.walls = walls
	layout.coverage = next
	layout.floors = old_floors.duplicate()
	for c in work.suelo:
		layout.floors[c] = LotPlan.SLAB
	layout._rebuild()
	work.problema = _access(sim, edges, blocked, work, wish)
	if work.problema == "":
		if work.puerta != RoomDoor.NONE:
			owned[work.puerta] = layout.walls[work.puerta].duplicate()
			work.vallas.erase(work.puerta)
			if not work.bordes.has(work.puerta):
				work.bordes.append(work.puerta)
		if not sim.free_build:
			work.coste = work.reforma + WallPlan.border_cost(work) + float(layout.floor_catalog.get(LotPlan.SLAB, {}).get("precio", 0)) * work.suelo.size()
			if work.coste > 0 and work.coste > sim.finances.money:
				work.problema = "No hay dinero suficiente (cuesta %d €)" % int(work.coste)
	if remodel_id and work.problema == "":
		# Reformar ensaya a continuación la distribución sobre esta cubierta.
		# La obra completa tiene una sola confirmación y un único cargo.
		layout.surface_edges = owned
		layout._recompute_finish_effects()
	elif commit and work.problema == "":
		layout.surface_edges = owned
		layout._recompute_finish_effects()
		if work.coste > 0:
			sim.finances.spend("obras", work.coste)
		sim.notify_layout_changed()
	else:
		layout.walls = old_walls
		layout.floors = old_floors
		layout.coverage = old_coverage
		layout._rebuild()
		layout._recompute_finish_effects()
	return work


## En una partida que se levantó por el contorno, la primera reforma
## registra la cubierta previa completa. En un solar sin obra no se
## considera edificado todo el césped que rodea la primera selección.
static func _existing(layout: RestaurantLayout) -> Dictionary:
	if not layout.coverage.is_empty() or not LotPlan.missing_walls(layout).is_empty() or not LotPlan.grass_cells(layout).is_empty():
		return layout.coverage
	var general := LotPlan.is_patio(layout)
	var previous := {}
	for cell in layout.floors:
		previous[cell] = LotPlan.YARD if LotPlan.outdoors(layout, cell, general) else LotPlan.BUILDING
	return previous


## Los cierres automáticos recuerdan su acabado original. Una ventana,
## un cuadro o una puerta cambiada a mano impiden que se borren al unir.
static func _boundary(layout: RestaurantLayout, e: Vector2i, next: Dictionary, walls: Dictionary,
		owned: Dictionary, blocked: Dictionary, work: Dictionary) -> String:
	if LotPlan.is_entrance(layout, e):
		return ""
	var cells := EdgeGrid.edge_cells(e)
	var a: String = next.get(cells[0], "")
	var b: String = next.get(cells[1], "")
	var old: Dictionary = walls.get(e, {})
	if a == b:
		if not owned.has(e) or old != owned[e]:
			return ""
		for c in cells:
			var room := layout.room_at(c)
			if not room.is_empty() and room.tipo not in ["comedor", "barra", "ropero", "terraza"] \
					and (room.rect.has_point(cells[0]) != room.rect.has_point(cells[1])):
				return ""
		walls.erase(e)
		owned.erase(e)
		work.retirados.append(e)
		return ""
	var low := a != LotPlan.BUILDING and b != LotPlan.BUILDING
	if old.is_empty() and blocked.has(e):
		return "El trazado corta un mueble o su puesto. Mueve antes %s" % String(layout.catalog[blocked[e]].nombre).to_lower()
	if not old.is_empty():
		if old.tipo == "puerta" or old.get("barandilla", false) == low:
			return ""
		if old.abertura != "" or old.adorno != "":
			work.protegidos.append(e)
			return ""
	var segment := WallPlan.segment("pared", RestaurantLayout.RAW_WALL) if old.is_empty() else old.duplicate()
	if low:
		segment.barandilla = true
		work.vallas.append(e)
	else:
		segment.erase("barandilla")
	if old.is_empty() or old == owned.get(e):
		owned[e] = segment.duplicate()
	walls[e] = segment
	work.bordes.append(e)
	return ""


## Dos zonas con distinto techo se comunican por una puerta. Se aprovecha
## el acceso existente antes de cobrar otro, incluido el de la calle.
static func _access(sim: RestaurantSim, edges: Dictionary, blocked: Dictionary, work: Dictionary, wish: Vector2i) -> String:
	var layout := sim.layout
	var area := LotPlan.service_area(layout)
	var reached := LotPlan.connected(layout, area)
	var people := sim.people_cells()
	var street := area.has(layout.reception_cell)
	var linked := reached.size() == area.size()
	var entrances: Array[Vector2i] = []
	for e in edges:
		if WallPlan.is_shell(layout, e) or not layout.walls.has(e):
			continue
		var cells := EdgeGrid.edge_cells(e)
		var inside := area.has(cells[0]) and area.has(cells[1])
		if layout.walls[e].tipo == "puerta":
			if not street and not inside and layout.reachable_floor(cells[0]) and layout.reachable_floor(cells[1]):
				street = true
			continue
		if reached.has(cells[0]) == reached.has(cells[1]) or (inside == linked):
			continue
		if not LotPlan.surface_border(layout, e) or RoomDoor.passage_problem(layout, e, blocked) != "":
			continue
		entrances.append(e)
	if linked and street:
		work.con_puerta = true
		return WallPlan.access_problem(layout, people)
	if entrances.is_empty():
		return "Une la obra al resto de la planta y deja sitio para una puerta"
	entrances.sort_custom(func(a, b): return (a - layout.reception_cell * 2).length_squared() < (b - layout.reception_cell * 2).length_squared())
	work.puertas = entrances
	if wish != RoomDoor.NONE and not entrances.has(wish):
		return "Elige un acceso marcado en el contorno"
	var error := "Separa la obra en dos partes o abre otra puerta para conservar el paso"
	for e in entrances:
		if wish != RoomDoor.NONE and wish != e:
			continue
		work.puerta = e
		var saved: Dictionary = layout.walls[e].duplicate()
		WallPlan._put(layout, [e], "puerta")
		if LotPlan.connected(layout, area).size() == area.size():
			layout._rebuild()
			error = WallPlan.access_problem(layout, people)
			var cells := EdgeGrid.edge_cells(e)
			if error == "" and layout.reachable_floor(cells[0]) and layout.reachable_floor(cells[1]):
				return ""
			if error == "":
				error = "La puerta debe comunicar con la entrada del local"
		layout.walls[e] = saved
	return error
