class_name RoomReview
extends RefCounted
## Revisión de las habitaciones ya hechas (Construir → Habitaciones → Revisar): busca lo que
## no tiene sentido (una silla o un sitio de uso que cae al otro lado de la pared, un hueco sin
## tapiar, un cuarto cerrado sin puerta) y lo arregla de una vez.
##
## Un cuarto abierto a propósito (sin paredes, o con un hueco de paso en vez de puerta) está
## bien como está: no se toca.


## Casilla desde la que se usa este mueble puesto así.
static func use_cell(layout: RestaurantLayout, tipo: String, cell: Vector2i, rot: int) -> Vector2i:
	return cell + RestaurantLayout.rotate_cell(RestaurantLayout.v2i(layout.catalog[tipo]["uso"]), rot)


## Muebles de la habitación que se usan desde fuera de ella (el pase no cuenta: es lo suyo).
static func misplaced(layout: RestaurantLayout, room: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f in layout.furniture_in(room):
		var def: Dictionary = layout.catalog.get(f["tipo"], {})
		if def.has("uso") and not def.get("pase", false) and not def.get("techo", false) and not f.get("auxiliar", false) \
				and not (room["rect"] as Rect2i).has_point(use_cell(layout, f["tipo"], f["celda"], f["rot"])):
			out.append(f)
	return out


## Tramos del contorno sin pared (la carcasa del local no cuenta).
static func gaps(layout: RestaurantLayout, rect: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for e in RoomDoor.around(rect):
		if not layout.walls.has(e) and not WallPlan.is_shell(layout, e):
			out.append(e)
	return out


## ¿Es un cuarto con paredes? (tiene alguna suya y no le falta más de la mitad)
static func is_walled(layout: RestaurantLayout, rect: Rect2i) -> bool:
	var own := RoomDoor.around(rect).filter(func(e: Vector2i): return not WallPlan.is_shell(layout, e))
	return not own.is_empty() and gaps(layout, rect).size() * 2 < own.size()


## Lo que está mal en esta habitación, en palabras ([] si nada).
static func issues(sim: RestaurantSim, room: Dictionary) -> Array[String]:
	var layout := sim.layout
	var rect: Rect2i = room["rect"]
	var out: Array[String] = []
	if room.get("abierta", false) or not sim.room_has_walls(room["tipo"]) or not is_walled(layout, rect):
		return out
	var outside := misplaced(layout, room)
	for f in outside:
		out.append("%s se usa desde fuera" % String(layout.catalog[f["tipo"]]["nombre"]).to_lower())
	var holes := gaps(layout, rect).size()
	var doors := RoomDoor.existing(layout, rect).size()
	if holes > 0 and (doors > 0 or not outside.is_empty()):
		out.append("hay %d hueco%s en la pared" % [holes, "" if holes == 1 else "s"])
	if doors == 0 and (holes == 0 or not outside.is_empty()):
		out.append("no tiene puerta")
	return out


## Las habitaciones con algo que arreglar.
static func pending(sim: RestaurantSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for room in sim.layout.rooms:
		if not issues(sim, room).is_empty():
			out.append(room)
	return out


## Lo que costaría arreglar esta habitación: tapiar sus huecos y abrirle la puerta que le falte
## (mover los muebles es gratis).
static func cost(sim: RestaurantSim, room: Dictionary) -> float:
	if sim.free_build or issues(sim, room).is_empty():
		return 0.0
	var rect: Rect2i = room["rect"]
	return gaps(sim.layout, rect).size() * RestaurantSim.WALL_PRICE \
			+ (RestaurantSim.DOOR_PRICE if RoomDoor.existing(sim.layout, rect).is_empty() else 0.0)


## Arregla la habitación: mete dentro lo que se usa desde fuera, tapia los huecos y le abre una
## puerta si no tiene. Todo o nada: "" si se hizo, o el motivo (y queda como estaba).
static func fix(sim: RestaurantSim, room: Dictionary) -> String:
	var layout := sim.layout
	var rect: Rect2i = room["rect"]
	var price := cost(sim, room)
	if price > sim.finances.money:
		return "no hay dinero suficiente (cuesta %d €)" % int(price)
	var saved_walls := layout.walls.duplicate(true)
	var saved_furniture := layout.furniture.duplicate(true)
	var problem := _tidy(sim, room)
	if problem == "":
		var blocked := WallPlan.furniture_edges(layout)
		var holes := gaps(layout, rect).filter(func(e: Vector2i): return not blocked.has(e))
		if not holes.is_empty():
			WallPlan.build(layout, holes, "pared")
		if RoomDoor.existing(layout, rect).is_empty():
			var door := RoomDoor.best(layout, rect)
			if door != RoomDoor.NONE:
				WallPlan.build(layout, [door], "puerta")
		var left := issues(sim, room)
		if not left.is_empty():
			problem = ", ".join(left)
		elif WallPlan.access_problem(layout, sim.people_cells()) != "":
			problem = "cerraría el paso a otra parte del local"
	if problem != "":
		layout.walls = saved_walls
		layout.furniture.assign(saved_furniture)
		layout._rebuild()
		return problem
	if price > 0.0:
		sim.finances.spend("obras", price)
	sim.notify_layout_changed()
	return ""


## Lleva cada mueble mal puesto al sitio más cercano en el que se use desde dentro.
static func _tidy(sim: RestaurantSim, room: Dictionary) -> String:
	var layout := sim.layout
	var rect: Rect2i = room["rect"]
	var people := sim.people_cells()
	for f in misplaced(layout, room):
		var uid: int = f["uid"]
		var tipo: String = f["tipo"]
		var was_at: Vector2i = f["celda"]
		var was_rot: int = f["rot"]
		var locked := sim.furniture_locked(uid)
		if locked != "":
			return locked.to_lower()
		var spots: Array[Dictionary] = []
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				for rot in 4:
					var c := Vector2i(x, y)
					if rect.has_point(use_cell(layout, tipo, c, rot)):
						spots.append({ "celda": c, "rot": rot, "d": Vector2(c - f["celda"]).length() + (0.0 if rot == f["rot"] else 0.5) })
		spots.sort_custom(func(a: Dictionary, b: Dictionary): return a["d"] < b["d"])
		var done := false
		for s in spots:
			if _keeps_door(layout, rect, tipo, s) and layout.placement_problem(tipo, s["celda"], s["rot"], uid, people) == "":
				layout.move_furniture(uid, s["celda"], s["rot"])
				if not _reachable(layout, rect, tipo, use_cell(layout, tipo, s["celda"], s["rot"])):
					layout.move_furniture(uid, was_at, was_rot)
					continue
				done = true
				break
		if not done:
			return "no cabe dentro: %s" % String(layout.catalog[tipo]["nombre"]).to_lower()
	return ""


## ¿Se llega a la silla de este mueble desde otra casilla de la habitación? (en un rincón, con
## la mesa a un lado y una planta al otro, no). Los que no traen silla se usan de pie: vale con
## que su sitio esté libre.
static func _reachable(layout: RestaurantLayout, rect: Rect2i, tipo: String, use: Vector2i) -> bool:
	if not RestaurantLayout._has_chair(layout.catalog[tipo]):
		return true
	for d: Vector2i in RoomPresets.SIDES.values():
		var c := use + d
		if rect.has_point(c) and layout.can_stand(c) and not layout.wall_between(c, use):
			return true
	return false


## ¿Deja libre el paso de las puertas que ya hay? (ni el mueble ni su silla delante)
static func _keeps_door(layout: RestaurantLayout, rect: Rect2i, tipo: String, spot: Dictionary) -> bool:
	var taken: Array = layout.footprint(tipo, spot["celda"], spot["rot"])["solid"] + [use_cell(layout, tipo, spot["celda"], spot["rot"])]
	for e in RoomDoor.existing(layout, rect):
		if taken.has(RoomDoor.inner_cell(rect, e)):
			return false
	return true
