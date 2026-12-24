class_name RoomDemolition
extends RefCounted
## Derribar una habitación entera, como en los Sims: se venden los muebles que son de esa
## habitación (fogones, inodoros, perchero...), se tiran sus paredes y su puerta, y se
## recupera parte de lo que costó. Cada casilla recupera el suelo que cubrió la obra,
## salvo las que el jugador haya pintado después.
## Lo que no es de la habitación (mesas, plantas, decoración) se queda donde está, y las
## paredes que también son de otra habitación de al lado no se tocan.


## Qué pasaría al derribar la habitación de esta casilla:
## {problema, habitacion, muebles: [uid], paredes: [Vector2i], suelo: {casilla: material
## anterior}, devuelve: float}.
static func plan(sim: RestaurantSim, cell: Vector2i) -> Dictionary:
	var layout := sim.layout
	var out := { "problema": "", "habitacion": {}, "muebles": [], "paredes": [], "suelo": {}, "devuelve": 0.0 }
	var room := layout.room_at(cell)
	if room.is_empty():
		out["problema"] = "Ahí no hay ninguna habitación"
		return out
	if layout.room_has_insets(room):
		out["problema"] = "Esta sala contiene otras habitaciones. Retira primero las interiores"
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
	# Varias vitrinas pueden sustituirse entre sí al vender un tramo, pero
	# desaparecer juntas si se derriba el conjunto.
	var storage := sim.storage_sale_problem(furniture)
	if storage != "":
		out["problema"] = "No se puede derribar: %s" % storage.to_lower()
		return out
	if room.tipo == "terraza" and not layout.coverage.is_empty():
		# La silla o la casilla de trabajo también pueden quedar sobre el
		# jardín aunque el mueble esté anclado al otro lado del límite.
		for f in layout.furniture:
			if f.uid in furniture or not layout.needs_surface(f.tipo):
				continue
			var fp := layout.footprint(f.tipo, f.celda, f.rot)
			var cells: Array = fp.solid + fp.seats
			var def: Dictionary = layout.catalog[f.tipo]
			if def.has("uso"):
				cells.append(RoomReview.use_cell(layout, f.tipo, f.celda, f.rot))
			for c in cells:
				if not layout.coverage.has(c) and layout.room_contains(room, c):
					out.problema = "Mueve antes %s. Al quitar la terraza quedaría sobre el jardín" % String(def.nombre).to_lower()
					return out
	var walls := own_walls(layout, room)
	if not sim.free_build:
		for c in walls:
			refund += wall_refund(layout.walls[c]["tipo"])
	out["muebles"] = furniture
	out["paredes"] = walls
	out["suelo"] = room["suelo_anterior"].duplicate()
	out["devuelve"] = refund
	return out


## Derriba según el plan. "" si se hizo, o el motivo.
static func apply(sim: RestaurantSim, p: Dictionary) -> String:
	if p["problema"] != "":
		return p["problema"]
	var room: Dictionary = p["habitacion"]
	if sim.layout.room_has_insets(room):
		return "Esta sala contiene otras habitaciones. Retira primero las interiores"
	for uid in p["muebles"]:
		var result := sim.sell_furniture(uid)
		if result != "":
			return result
	if not (p["paredes"] as Array).is_empty():
		sim.demolish_inner(p["paredes"])
	# remove_room recalcula el ambiente y la limpieza con el suelo ya restaurado.
	sim.layout.floors.merge(p["suelo"], true)
	sim.layout.remove_room(room["id"])
	sim.finishes_changed.emit()
	return ""


## Paredes y puertas del contorno de la habitación que no son también de otra (ni del local).
static func own_walls(layout: RestaurantLayout, room: Dictionary) -> Array[Vector2i]:
	# Una zona abierta no aportó tabiques. Los que haya al borde se hicieron
	# a mano o pertenecen a los vecinos y se conservan al quitar la zona.
	if room.get("abierta", false) or room["tipo"] == "terraza":
		return []
	return WallPlan.own_border(layout, room)


## Lo que se recupera al tirar un tramo de pared o una puerta.
static func wall_refund(kind: String) -> float:
	return (RestaurantSim.WALL_PRICE if kind == "pared" else RestaurantSim.DOOR_PRICE) * RestaurantSim.RESALE_FRACTION


## ¿Es este mueble el equipo de la habitación? (lo que sin ella no tiene sentido)
static func _belongs(layout: RestaurantLayout, room: Dictionary, f: Dictionary) -> bool:
	# Una zona dibujada alrededor de un mostrador no se apropia de él.
	# El conjunto comprado con la habitación sí se vende al derribarla.
	if RoomUsage.public_item(layout, f["tipo"]) and RoomRemodel.can_change_enclosure(room):
		return f.get("conjunto") == room["id"]
	var def: Dictionary = layout.catalog.get(f["tipo"], {})
	return def.get("solo_en", "") == room["tipo"] or (room["tipo"] == "cocina" and def.get("zona", "") == "Cocina")
