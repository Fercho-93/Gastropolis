class_name RoomDemolition
extends RefCounted
## Derribar una habitación entera, como en los Sims: se venden los muebles que son de esa
## habitación (fogones, inodoros, perchero...), se tiran sus paredes y su puerta, y se
## recupera parte de lo que costó. Antes se planifica (plan) para enseñarlo en rojo y
## pedir confirmación; luego se aplica (apply).
## Lo que no es de la habitación (mesas, plantas, decoración) se queda donde está, y las
## paredes que también son de otra habitación de al lado no se tocan.


## Qué pasaría al derribar la habitación de esta casilla:
## {problema, habitacion, muebles: [uid], paredes: [Vector2i], devuelve: float}.
static func plan(sim: RestaurantSim, cell: Vector2i) -> Dictionary:
	var layout := sim.layout
	var out := { "problema": "", "habitacion": {}, "muebles": [], "paredes": [], "devuelve": 0.0 }
	var room := layout.room_at(cell)
	if room.is_empty():
		out["problema"] = "Ahí no hay ninguna habitación"
		return out
	out["habitacion"] = room
	var refund := 0.0
	var furniture: Array = []
	for f in layout.furniture_in(room):
		if not _belongs(layout, room, f):
			continue
		var problem := sim.sell_problem(f["uid"])
		if problem != "":
			out["problema"] = "No se puede derribar: %s" % problem.to_lower()
			return out
		furniture.append(f["uid"])
		refund += sim.resale_value(f["uid"])
	var walls := own_walls(layout, room)
	for c in walls:
		refund += wall_refund(layout.inner_walls[c])
	out["muebles"] = furniture
	out["paredes"] = walls
	out["devuelve"] = 0.0 if sim.free_build else refund
	return out


## Derriba según el plan. "" si se hizo, o el motivo.
static func apply(sim: RestaurantSim, p: Dictionary) -> String:
	if p["problema"] != "":
		return p["problema"]
	var room: Dictionary = p["habitacion"]
	for uid in p["muebles"]:
		var result := sim.sell_furniture(uid)
		if result != "":
			return result
	if not (p["paredes"] as Array).is_empty():
		sim.demolish_inner(p["paredes"])
	sim.layout.remove_room(room["id"])
	sim.finishes_changed.emit()
	return ""


## Paredes y puertas de alrededor de la habitación que no son también de otra.
static func own_walls(layout: RestaurantLayout, room: Dictionary) -> Array[Vector2i]:
	var rect: Rect2i = room["rect"]
	var out: Array[Vector2i] = []
	for x in range(rect.position.x - 1, rect.end.x + 1):
		for y in range(rect.position.y - 1, rect.end.y + 1):
			var c := Vector2i(x, y)
			if rect.has_point(c) or not layout.inner_walls.has(c):
				continue
			var shared := false
			for other in layout.rooms:
				if other["id"] != room["id"] and (other["rect"] as Rect2i).grow(1).has_point(c):
					shared = true
					break
			if not shared:
				out.append(c)
	return out


## Lo que se recupera al tirar una casilla de pared o de puerta.
static func wall_refund(kind: String) -> float:
	return (RestaurantSim.WALL_PRICE if kind == "pared" else RestaurantSim.DOOR_PRICE) * RestaurantSim.RESALE_FRACTION


## ¿Es este mueble el equipo de la habitación? (lo que sin ella no tiene sentido)
static func _belongs(layout: RestaurantLayout, room: Dictionary, f: Dictionary) -> bool:
	var def: Dictionary = layout.catalog.get(f["tipo"], {})
	return def.get("solo_en", "") == room["tipo"] or (room["tipo"] == "cocina" and def.get("zona", "") == "Cocina")
