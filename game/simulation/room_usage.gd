class_name RoomUsage
extends RefCounted
## Habitaciones «libres», como en los Sims: la herramienta de habitación levanta paredes y no
## dice para qué es el cuarto; lo deciden los muebles que se ponen dentro. Un fogón o un pase
## la hacen cocina; una estantería de despensa, despensa; un inodoro o un lavabo, baños; un
## ordenador, despacho; un perchero, ropero; un mostrador de bar, barra. Sin nada de eso es
## una sala más del comedor (caben mesas).
##
## El uso se deduce cada vez que cambian los muebles (RestaurantLayout._rebuild), así que al
## quitar el último inodoro el cuarto vuelve a ser una sala. Lo que no se deja es mezclar
## usos: un inodoro en la cocina, un fogón junto a una mesa...

## El uso por defecto de una habitación libre vacía.
const DEFAULT := "comedor"


## Uso que da a una habitación libre. La cafetera también sirve en la sala
## y por sí sola no convierte el comedor en una cocina.
static func purpose(layout: RestaurantLayout, tipo: String) -> String:
	var def: Dictionary = layout.catalog.get(tipo, {})
	if def.get("solo_en", "") != "":
		return def["solo_en"]
	if def.get("zona", "") == "Cocina" and tipo != "cafetera":
		return "cocina"
	return ""


## Piezas de servicio que pueden ir directamente en la sala. La obra y el
## editor comparten la misma regla, también si se dibuja la zona después.
static func public_item(layout: RestaurantLayout, tipo: String) -> bool:
	var def: Dictionary = layout.catalog.get(tipo, {})
	return tipo == "cafetera" or def.get("solo_en", "") in ["barra", "ropero"] \
			or def.get("estacion", false) or def.get("espera", 0) > 0


static func accepts_public(layout: RestaurantLayout, tipo: String, room_type: String, libre := false) -> bool:
	if room_type in ["", DEFAULT, "barra"] or layout.room_types.get(room_type, {}).get("mesas", false):
		return true
	if room_type == "ropero":
		return libre or tipo == "perchero"
	return room_type == "cocina" and tipo == "cafetera"


## Lo que dicen los muebles de dentro que es esta habitación libre.
static func deduce(layout: RestaurantLayout, room: Dictionary) -> String:
	var fallback := DEFAULT
	for f in layout.furniture_in(room):
		var p := purpose(layout, f["tipo"])
		if p != "" and layout.room_types.has(p):
			# Un perchero no quita el servicio de barra, se coloque en el orden que sea.
			if p != "ropero":
				return p
			fallback = p
	return fallback


## Pone a cada habitación libre el uso que le dan sus muebles.
static func refresh(layout: RestaurantLayout) -> void:
	for room in layout.rooms:
		if room.get("libre", false):
			room["tipo"] = deduce(layout, room)


## Si poner este mueble aquí cambia el uso de una habitación libre: {room, tipo} con el uso
## nuevo, {problema} si no se puede mezclar, o {} si no cambia nada.
static func conversion(layout: RestaurantLayout, tipo: String, solid: Array, ignore_uid: int) -> Dictionary:
	var want := purpose(layout, tipo)
	if want == "" or solid.is_empty():
		return {}
	var room := layout.room_at(solid[0])
	if room.is_empty() or not room.get("libre", false) or room["tipo"] == want:
		return {}
	# El perchero y la barra comparten sala con las mesas y el pase.
	if public_item(layout, tipo) and accepts_public(layout, tipo, room["tipo"], true):
		return {}
	if layout.room_has_insets(room):
		return { "problema": "Dibuja otra habitación dentro de la sala para %s" % _name(layout, want).to_lower() }
	if not layout.coverage.is_empty():
		# La primera pieza transforma toda la zona, incluso si solo una
		# esquina del rectángulo cae en un patio.
		for cell in layout.room_cells(room):
			var problem := layout.surface_problem(want, cell)
			if problem != "":
				return { "problema": problem }
	if layout.room_contains(room, layout.reception_cell) and layout.room_cell_problem(want, layout.reception_cell) != "":
		return { "problema": "Esta zona incluye la entrada. Dibuja otra zona para %s" % _name(layout, want).to_lower() }
	for c in layout.reserved:
		if layout.room_contains(room, c) and layout.room_cell_problem(want, c) != "":
			return { "problema": "Esta zona incluye un puesto fijo. Dibuja otra para %s" % _name(layout, want).to_lower() }
	for c in solid:
		if layout.room_at(c).get("id", -1) != room["id"]:
			return {}
	# El centro de una mesa puede quedar fuera y una de sus sillas dentro.
	for table in layout.tables:
		if table.uid != ignore_uid and table.seats.any(func(c): return layout.room_contains(room, c)):
			return { "problema": "Hay mesas dentro. Muévelas antes de cambiar el uso" }
	if layout.room_contains(room, layout.pass_cell):
		return { "problema": "El pase necesita espacio de recogida en la sala" }
	for f in layout.furniture:
		if f["uid"] == ignore_uid or not public_item(layout, f["tipo"]):
			continue
		var def: Dictionary = layout.catalog[f["tipo"]]
		if def.has("uso") and layout.room_contains(room, RoomReview.use_cell(layout, f["tipo"], f["celda"], f["rot"])) \
				and not layout.room_contains(room, f["celda"]):
			return { "problema": "Deja el frente de %s hacia la sala" % String(def["nombre"]).to_lower() }
	# ¿Qué hay ya dentro que no se lleve con el uso nuevo?
	for f in layout.furniture_in(room):
		if f["uid"] == ignore_uid:
			continue
		var def: Dictionary = layout.catalog.get(f["tipo"], {})
		var p := purpose(layout, f["tipo"])
		if public_item(layout, f["tipo"]):
			if not accepts_public(layout, f["tipo"], want, true):
				return { "problema": "Mueve antes %s a la sala" % String(def["nombre"]).to_lower() }
			if want == "cocina" and not layout.room_contains(room, RoomReview.use_cell(layout, f["tipo"], f["celda"], f["rot"])):
				return { "problema": "Gira la cafetera hacia el interior de la cocina" }
			continue
		if p != "" and p != want:
			return { "problema": "Esta habitación ya es %s: no se pueden mezclar" % _name(layout, p).to_lower() }
		if def.get("tipo", "") == "mesa":
			return { "problema": "Hay mesas dentro: quítalas para hacerla %s" % _name(layout, want).to_lower() }
		if want == "cocina" and p == "" and not def.get("techo", false):
			return { "problema": "Hay muebles dentro: en una cocina solo va el equipo de cocina" }
	return { "room": room, "tipo": want }


static func _name(layout: RestaurantLayout, tipo: String) -> String:
	return layout.room_types.get(tipo, {}).get("nombre", tipo)
