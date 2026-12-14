class_name LotBuilder
extends RefCounted
## Las obras del solar, como en el modo construcción de los Sims:
##  - «Edificio entero»: levanta de una vez lo que falta del edificio (paredes de bloque
##    alrededor, con el hueco de la entrada, y solera donde hay césped);
##  - la herramienta de habitación: se dibuja un rectángulo y salen sus paredes, una puerta y
##    solera debajo, sin tipo (lo que sea lo deciden los muebles de dentro).
## Cada obra tiene su plan (qué se hará, cuánto cuesta y si se puede) y se aplica después.


## Plan de levantar el edificio: {paredes: [borde], suelo: [casilla], coste, problema}.
static func building_plan(sim: RestaurantSim) -> Dictionary:
	var layout := sim.layout
	var plan := { "paredes": LotPlan.missing_walls(layout), "suelo": LotPlan.grass_cells(layout), "coste": 0.0, "problema": "" }
	if not LotPlan.is_lot(layout):
		plan["problema"] = "Este local ya tiene su edificio"
		return plan
	if (plan["paredes"] as Array).is_empty() and (plan["suelo"] as Array).is_empty():
		plan["problema"] = "El edificio ya está levantado"
		return plan
	plan["coste"] = _cost(sim, plan["paredes"], plan["suelo"])
	if plan["coste"] > sim.finances.money:
		plan["problema"] = "No hay dinero suficiente (cuesta %d €)" % int(plan["coste"])
	return plan


## Levanta el edificio entero. "" si se hizo, o el motivo.
static func raise_building(sim: RestaurantSim) -> String:
	var plan := building_plan(sim)
	if plan["problema"] != "":
		return plan["problema"]
	var saved := sim.layout.walls.duplicate(true)
	var saved_floors := sim.layout.floors.duplicate()
	LotPlan.raise_building(sim.layout)
	if sim.layout.accessibility_problem() != "":
		_undo(sim.layout, saved, saved_floors)
		return "Cerraría el paso: quita lo que estorba junto a las paredes"
	_pay(sim, plan["coste"])
	return ""


## Plan de la herramienta de habitación en este rectángulo: {bordes, puerta, suelo, coste,
## problema}. Las paredes que ya están no se repiten; la puerta, si no tiene ninguna.
static func room_plan(sim: RestaurantSim, rect: Rect2i) -> Dictionary:
	var layout := sim.layout
	var border := WallPlan.room_border(layout, rect)
	var floor_cells: Array[Vector2i] = []
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var c := Vector2i(x, y)
			if layout.floors.get(c, "") == LotPlan.GRASS:
				floor_cells.append(c)
	var plan := { "bordes": border["bordes"], "puerta": border["puerta"], "suelo": floor_cells, "coste": 0.0, "problema": "" }
	if rect.size.x < 1 or rect.size.y < 1 or rect.position.x < 0 or rect.position.y < 0 \
			or rect.end.x > layout.size.x or rect.end.y > layout.size.y:
		plan["problema"] = "Dibújala dentro del solar"
		return plan
	if (plan["bordes"] as Array).is_empty() and floor_cells.is_empty():
		plan["problema"] = "Ahí ya está todo hecho"
		return plan
	var door: Vector2i = plan["puerta"]
	plan["coste"] = _cost(sim, plan["bordes"], floor_cells) + (RestaurantSim.DOOR_PRICE - RestaurantSim.WALL_PRICE if door != RestaurantLayout.NONE and not sim.free_build else 0.0)
	# Se prueba de verdad: todo tiene que seguir accesible.
	var saved := layout.walls.duplicate(true)
	_put_walls(layout, plan)
	var blocked := layout.accessibility_problem() != ""
	layout.walls = saved
	layout._rebuild()
	if blocked:
		plan["problema"] = "Cerraría el paso a otra parte del local"
	elif plan["coste"] > sim.finances.money:
		plan["problema"] = "No hay dinero suficiente (cuesta %d €)" % int(plan["coste"])
	return plan


## Hace la habitación (paredes, puerta y solera). "" si se hizo, o el motivo.
static func build_room(sim: RestaurantSim, rect: Rect2i) -> String:
	var plan := room_plan(sim, rect)
	if plan["problema"] != "":
		return plan["problema"]
	_put_walls(sim.layout, plan)
	LotPlan.slab_rect(sim.layout, rect)
	mark_room(sim.layout, rect)
	_pay(sim, plan["coste"])
	return ""


## Apunta el cuarto como habitación libre (su uso lo deciden los muebles, ver RoomUsage),
## salvo que sea el edificio entero o se monte sobre otra habitación. Devuelve su id o -1.
static func mark_room(layout: RestaurantLayout, rect: Rect2i) -> int:
	if rect.size == layout.size:
		return -1
	for r in layout.rooms:
		if r["rect"].intersects(rect):
			return -1
	# Sobre la cocina de fábrica o los puestos del personal solo quedan las paredes.
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			if not layout.buildable.has(Vector2i(x, y)):
				return -1
	return layout.add_room(RoomUsage.DEFAULT, rect, true)


static func _put_walls(layout: RestaurantLayout, plan: Dictionary) -> void:
	if not (plan["bordes"] as Array).is_empty():
		WallPlan.build(layout, plan["bordes"], "pared")
	if plan["puerta"] != RestaurantLayout.NONE:
		WallPlan.build(layout, [plan["puerta"]], "puerta")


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
