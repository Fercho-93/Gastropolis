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


## Para qué sirve este mueble dentro de una habitación ("" si vale en cualquier sitio).
static func purpose(layout: RestaurantLayout, tipo: String) -> String:
	var def: Dictionary = layout.catalog.get(tipo, {})
	if def.get("solo_en", "") != "":
		return def["solo_en"]
	if def.get("zona", "") == "Cocina":
		return "cocina"
	return ""


## Lo que dicen los muebles de dentro que es esta habitación libre.
static func deduce(layout: RestaurantLayout, room: Dictionary) -> String:
	for f in layout.furniture_in(room):
		var p := purpose(layout, f["tipo"])
		if p != "" and layout.room_types.has(p):
			return p
	return DEFAULT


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
	# La barra comparte la sala con las mesas, la entrada y la recogida del pase.
	if want == "barra" and room["tipo"] == DEFAULT:
		return {}
	if room["rect"].has_point(layout.reception_cell) and layout.room_cell_problem(want, layout.reception_cell) != "":
		return { "problema": "Esta zona incluye la entrada. Dibuja otra zona para %s" % _name(layout, want).to_lower() }
	for c in layout.reserved:
		if room["rect"].has_point(c) and layout.room_cell_problem(want, c) != "":
			return { "problema": "Esta zona incluye un puesto fijo. Dibuja otra para %s" % _name(layout, want).to_lower() }
	for c in solid:
		if layout.room_at(c).get("id", -1) != room["id"]:
			return {}
	# El centro de una mesa puede quedar fuera y una de sus sillas dentro.
	for table in layout.tables:
		if table.uid != ignore_uid and table.seats.any(func(c): return room["rect"].has_point(c)):
			return { "problema": "Hay mesas dentro. Muévelas antes de cambiar el uso" }
	if room["rect"].has_point(layout.pass_cell):
		return { "problema": "El pase necesita espacio de recogida en la sala" }
	# ¿Qué hay ya dentro que no se lleve con el uso nuevo?
	for f in layout.furniture_in(room):
		if f["uid"] == ignore_uid:
			continue
		var def: Dictionary = layout.catalog.get(f["tipo"], {})
		var p := purpose(layout, f["tipo"])
		if p != "" and p != want:
			return { "problema": "Esta habitación ya es %s: no se pueden mezclar" % _name(layout, p).to_lower() }
		if def.get("tipo", "") == "mesa":
			return { "problema": "Hay mesas dentro: quítalas para hacerla %s" % _name(layout, want).to_lower() }
		if want == "cocina" and p == "" and not def.get("techo", false):
			return { "problema": "Hay muebles dentro: en una cocina solo va el equipo de cocina" }
	return { "room": room, "tipo": want }


static func _name(layout: RestaurantLayout, tipo: String) -> String:
	return layout.room_types.get(tipo, {}).get("nombre", tipo)
