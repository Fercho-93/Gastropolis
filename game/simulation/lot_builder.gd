class_name LotBuilder
extends RefCounted
## Las obras del solar, como en el modo construcción de los Sims:
##  - «Edificio entero»: levanta de una vez lo que falta del edificio (paredes de bloque
##    alrededor, con el hueco de la entrada, y solera donde hay césped);
##  - la herramienta de habitación: se dibuja un rectángulo y salen sus paredes, una puerta y
##    solera debajo, sin tipo (lo que sea lo deciden los muebles de dentro).
## Cada obra tiene su plan (qué se hará, cuánto cuesta y si se puede) y se aplica después.


## «paredes» incluye todos los tramos nuevos. «cambios» son los que se
## transforman de muro a valla o al revés solo al pedir la reforma.
static func building_plan(sim: RestaurantSim, patio := false, convert := false) -> Dictionary:
	return _building(sim, patio, convert, false)


## Presupuesto ligero para el catálogo. No cambia la rejilla, ni siquiera
## de forma provisional. La previsualización y la compra prueban el acceso.
static func quote(sim: RestaurantSim, patio := false, convert := false) -> Dictionary:
	var layout := sim.layout
	var plan := LotPlan.perimeter_work(layout, patio, convert)
	plan["suelo"] = LotPlan.grass_cells(layout)
	plan["coste"] = 0.0
	plan["problema"] = ""
	if not LotPlan.is_lot(layout):
		plan["problema"] = "Este local ya tiene su edificio"
		return plan
	if plan.paredes.is_empty() and plan.suelo.is_empty() and plan.cambios.is_empty():
		if plan.posibles > 0:
			plan["problema"] = "El perímetro está completo. Puedes cambiar los tramos existentes"
		elif not plan.protegidos.is_empty():
			plan["problema"] = "Perímetro completo. Se conservan las habitaciones, puertas y acabados"
		else:
			plan["problema"] = "El patio ya está terminado" if patio else "El edificio ya está levantado"
		return plan
	plan["coste"] = _cost(sim, plan.paredes + plan.cambios, plan.suelo)
	if plan["coste"] > 0.0 and plan["coste"] > sim.finances.money:
		plan["problema"] = "No hay dinero suficiente (cuesta %d €)" % int(plan["coste"])
	return plan


## El plano también ensaya el cierre. En un solar sin fachada aún se puede
## llegar a un puesto rodeando el tabique por la calle.
static func _building(sim: RestaurantSim, patio: bool, convert: bool, commit: bool) -> Dictionary:
	var layout := sim.layout
	var plan := quote(sim, patio, convert)
	if plan.problema != "":
		return plan
	var saved := layout.walls
	var saved_floors := layout.floors
	layout.walls = saved.duplicate(true)
	layout.floors = saved_floors.duplicate()
	LotPlan.raise_building(layout, plan)
	if WallPlan.access_problem(layout, sim.people_cells()) != "":
		plan["problema"] = "Cerraría el paso. Abre una puerta en el tabique o deja un pasillo"
	if commit and plan["problema"] == "":
		_pay(sim, plan["coste"])
	else:
		_undo(layout, saved, saved_floors)
	return plan


## Levanta el edificio entero. "" si se hizo, o el motivo.
static func raise_building(sim: RestaurantSim, patio := false, convert := false) -> String:
	return _building(sim, patio, convert, true)["problema"]


## Plan de la herramienta de habitación en este rectángulo: {bordes, puerta, puertas (dónde
## puede ir), con_puerta (si reutiliza una existente), suelo, coste, problema}. Respeta los
## tramos ya hechos a mano, incluso si solo queda registrar el cuarto para poder equiparlo.
## Con only_walls se cierra una zona ya registrada y se conserva todo su suelo.
static func room_plan(sim: RestaurantSim, rect: Rect2i, wish: Vector2i = RestaurantLayout.NONE, only_walls := false) -> Dictionary:
	var layout := sim.layout
	var floor_cells: Array[Vector2i] = []
	var plan := { "bordes": [], "puerta": RoomDoor.NONE, "puertas": [], "con_puerta": false,
			"suelo": floor_cells, "coste": 0.0, "problema": "" }
	if not rect.has_area() or not Rect2i(Vector2i.ZERO, layout.size).encloses(rect):
		plan["problema"] = "Dibújala dentro del solar"
		return plan
	var whole := rect.size == layout.size
	if only_walls:
		if rect.has_point(layout.reception_cell):
			plan["problema"] = "La entrada queda dentro. Reduce la zona o mueve la puerta de la calle antes de cerrarla"
			return plan
	elif not whole and LotPlan.is_lot(layout):
		plan["problema"] = layout.room_problem(RoomUsage.DEFAULT, rect, true)
		if plan["problema"] != "":
			return plan
	elif not whole:
		# En el restaurante original se permiten los huecos de paso entre las mesas
		# que ya trae. Las zonas de los puestos fijos se siguen respetando.
		for room in layout.rooms:
			if rect.intersects(room["rect"]):
				plan["problema"] = "Esa habitación ya existe" if rect == room["rect"] else "Se solapa con otra habitación"
				return plan
	if only_walls or (not whole and LotPlan.is_lot(layout)):
		var blocked := WallPlan.furniture_edges(layout)
		for e in EdgeGrid.rect_border(rect):
			if blocked.has(e):
				var item: String = layout.catalog[blocked[e]]["nombre"]
				plan["problema"] = "El muro cortaría el paso. Mueve o gira %s" % item.to_lower()
				return plan
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var c := Vector2i(x, y)
			if not only_walls and not whole and not LotPlan.is_lot(layout) and not layout.buildable.has(c):
				plan["problema"] = "Deja libre la entrada y los puestos fijos"
				return plan
			if not only_walls and layout.floors.get(c, "") == LotPlan.GRASS:
				floor_cells.append(c)
	var border := WallPlan.room_border(layout, rect)
	plan["bordes"] = border["bordes"]
	plan["puerta"] = border["puerta"]
	if whole and (plan["bordes"] as Array).is_empty() and floor_cells.is_empty():
		plan["problema"] = "Ahí ya está todo hecho"
		return plan
	if only_walls and (plan["bordes"] as Array).is_empty() and plan["puerta"] == RoomDoor.NONE:
		plan["problema"] = "Ya está rodeada"
		return plan
	# Una puerta compartida puede ser la única salida de la sala vecina. Prueba primero
	# si aún permite pasar al cerrar este cuarto y, si no, deja elegir una salida más.
	var existing := RoomDoor.existing(layout, rect)
	if not whole:
		for e in RoomDoor.options(layout, rect):
			if not existing.has(e):
				plan["puertas"].append(e)
		if wish != RoomDoor.NONE:
			if existing.has(wish):
				plan["problema"] = "Ahí ya hay una puerta"
				return plan
			plan["problema"] = RoomDoor.problem(layout, rect, wish)
			if plan["problema"] != "":
				return plan
			plan["puerta"] = wish
		if plan["puerta"] == RoomDoor.NONE and existing.is_empty():
			plan["problema"] = "Deja sitio para una puerta en el contorno"
			return plan
	# La más próxima puede dar a un rincón cerrado. Si se ha elegido a mano, se respeta.
	var saved := layout.walls
	var doors: Array[Vector2i] = [plan["puerta"]]
	if wish == RoomDoor.NONE:
		for e in plan["puertas"]:
			if e != plan["puerta"] and RoomDoor.opens_to_dining(layout, rect, e):
				doors.append(e)
	var people := sim.people_cells()
	for e in doors:
		layout.walls = saved.duplicate(true)
		plan["puerta"] = e
		WallPlan.build_border(layout, plan)
		plan["problema"] = WallPlan.access_problem(layout, people)
		if plan["problema"] == "" and not whole and not RoomDoor.has_access(layout, rect):
			plan["problema"] = "La puerta debe comunicar con la sala"
		if plan["problema"] == "":
			if not whole and e == RoomDoor.NONE:
				plan["con_puerta"] = true
				plan["puertas"].clear()
			break
	layout.walls = saved
	layout._rebuild()
	plan["coste"] = _cost(sim, [], floor_cells) + (0.0 if sim.free_build else WallPlan.border_cost(plan))
	if plan["problema"] == "" and plan["coste"] > 0.0 and plan["coste"] > sim.finances.money:
		plan["problema"] = "No hay dinero suficiente (cuesta %d €)" % int(plan["coste"])
	return plan


## Hace la habitación (paredes, puerta y solera). "" si se hizo, o el motivo.
static func build_room(sim: RestaurantSim, rect: Rect2i, wish: Vector2i = RestaurantLayout.NONE) -> String:
	var plan := room_plan(sim, rect, wish)
	if plan["problema"] != "":
		return plan["problema"]
	WallPlan.build_border(sim.layout, plan)
	var room := {}
	if rect.size != sim.layout.size:
		sim.layout.add_room(RoomUsage.DEFAULT, rect, true)
		room = sim.layout.room_at(rect.position)
	sim.layout.set_floor(plan["suelo"], LotPlan.SLAB, room)
	_pay(sim, plan["coste"])
	return ""


static func _cost(sim: RestaurantSim, walls: Array, cells: Array) -> float:
	if sim.free_build:
		return 0.0
	return walls.size() * RestaurantSim.WALL_PRICE + float(sim.layout.floor_catalog.get(LotPlan.SLAB, {}).get("precio", 0)) * cells.size()


static func _pay(sim: RestaurantSim, cost: float) -> void:
	if cost > 0.0:
		sim.finances.spend("obras", cost)
	sim.notify_layout_changed()


static func _undo(layout: RestaurantLayout, walls: Dictionary, floors: Dictionary) -> void:
	layout.walls = walls
	layout.floors = floors
	layout._rebuild()
	layout._recompute_finish_effects()
