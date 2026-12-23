class_name WallPlan
extends RefCounted
## Construir paredes finas y puertas (en el borde entre casillas, como en los Sims; ver
## EdgeGrid): qué se puede hacer, lo que cuesta y el contorno de una habitación con su puerta.
## Las paredes del contorno del local son la «carcasa». En el restaurante de siempre vienen
## hechas y no se tiran; en un solar (local comprado, ver LotPlan) las levanta y las tira el
## jugador, salvo la puerta de la entrada. En la carcasa de un solar caben puertas al exterior
## (traseras, de servicio), como en los Sims; la de la fachada es la entrada de los clientes. Las demás, sueltas o rodeando una habitación.

## La ventanilla que abre el mostrador de pase en la pared de la cocina.
const HATCH := "ventanilla"


## Un tramo de pared o de puerta.
static func segment(tipo: String, estilo: String, abertura := "", adorno := "") -> Dictionary:
	return { "tipo": tipo, "estilo": estilo, "abertura": abertura, "adorno": adorno }


## Borde de la pared del fondo en la columna x (arriba del local).
static func back_edge(x: int) -> Vector2i:
	return Vector2i(2 * x, -1)


## Borde de la fachada en la fila z (a la izquierda, contra la calle).
static func front_edge(z: int) -> Vector2i:
	return Vector2i(-1, 2 * z)


## ¿Es un tramo de la fachada (la pared de la calle)?
static func is_facade(e: Vector2i) -> bool:
	return e.x == -1 and posmod(e.y, 2) == 0


## ¿Es una pared de la carcasa del local? (tiene un lado fuera: la calle o el exterior)
static func is_shell(layout: RestaurantLayout, e: Vector2i) -> bool:
	for c in EdgeGrid.edge_cells(e):
		if not layout.inside(c):
			return true
	return false


# --- Acabados de las paredes ------------------------------------------------------------------

## Por qué no se puede poner `id` en la parte `part` de la pared de este borde ("" si se puede;
## con id "" se quita lo que haya).
static func finish_problem(layout: RestaurantLayout, key: Vector2i, part: String, id: String) -> String:
	if part == "puerta":
		return DoorStyles.problem(layout, key, id)
	var group: String = {"estilo": "estilos", "abertura": "aberturas", "adorno": "adornos"}.get(part, "")
	if group == "" or (id != "" and not layout.wall_catalog.get(group, {}).has(id)):
		return "Ese acabado de pared no existe"
	if not layout.walls.has(key):
		if key.x == -1 and posmod(key.y, 2) == 0 and layout.door_rows.has(key.y / 2):
			return "Es la puerta del local"
		return "Ahí no hay pared"
	var seg: Dictionary = layout.walls[key]
	if part != "estilo" and seg["tipo"] == "puerta":
		return "Es una puerta"
	if part != "estilo" and seg["abertura"] == HATCH:
		return "Es la ventanilla del pase"
	if id == "":
		return "No hay nada que quitar" if part == "estilo" or seg[part] == "" else ""
	if seg[part] == id:
		return "Ya está puesto"
	if part == "abertura" and seg["adorno"] != "":
		return "Quita antes lo que cuelga de esa pared"
	if part == "adorno" and seg["abertura"] != "":
		return "Ahí hay una ventana"
	return ""


## Lo que aportan las paredes que dan al comedor: la media de sus estilos (hasta +3 con todo
## de lo mejor) más sus ventanas.
static func ambience(layout: RestaurantLayout) -> float:
	var styles: Dictionary = layout.wall_catalog.get("estilos", {})
	var openings: Dictionary = layout.wall_catalog.get("aberturas", {})
	var total := 0.0
	var style_total := 0.0
	var count := 0
	for key in layout.walls:
		if not _faces_dining(layout, key):
			continue
		var seg: Dictionary = layout.walls[key]
		style_total += float(styles.get(seg["estilo"], {}).get("ambiente", 0))
		total += float(openings.get(seg["abertura"], {}).get("ambiente", 0))
		count += 1
	return total + (style_total / count if count > 0 else 0.0) + DoorStyles.ambience(layout)


static func faces_dining(layout: RestaurantLayout, e: Vector2i) -> bool:
	return _faces_dining(layout, e)


## ¿Da al comedor esta pared? (por algún lado tiene una casilla del local fuera de las
## habitaciones, o de un comedor)
static func _faces_dining(layout: RestaurantLayout, e: Vector2i) -> bool:
	for c in EdgeGrid.edge_cells(e):
		if layout.inside(c) and layout.dining_at(c):
			return true
	return false


# --- Muebles y paredes -----------------------------------------------------------------------

## Bordes que no pueden tener pared por los muebles: entre las piezas de un mueble grande,
## entre una mesa y sus sillas y entre un mueble y la casilla desde la que se usa (salvo el
## pase, que se usa a través de su ventanilla).
static func furniture_edges(layout: RestaurantLayout, skip_uid := -1) -> Dictionary:
	var out := {}
	for f in layout.furniture:
		if f["uid"] == skip_uid or f.get("auxiliar", false):
			continue
		for e in _own_edges(layout, f["tipo"], f["celda"], f["rot"]):
			out[e] = f["tipo"]
	return out


static func _own_edges(layout: RestaurantLayout, tipo: String, cell: Vector2i, rot: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var def: Dictionary = layout.catalog.get(tipo, {})
	if def.get("techo", false):
		return out
	var fp := layout.footprint(tipo, cell, rot)
	var parts: Array = fp["solid"] + fp["seats"]
	if def.has("uso") and not def.get("pase", false):
		parts = parts + [cell + RestaurantLayout.rotate_cell(RestaurantLayout.v2i(def["uso"]), rot)]
	for a in parts:
		for b in parts:
			if a < b and absi(a.x - b.x) + absi(a.y - b.y) == 1:
				out.append(EdgeGrid.edge_between(a, b))
	return out


## Por qué no se puede poner este mueble aquí por culpa de una pared ("" si se puede).
static func furniture_wall_problem(layout: RestaurantLayout, tipo: String, cell: Vector2i, rot: int) -> String:
	var def: Dictionary = layout.catalog.get(tipo, {})
	for e in _own_edges(layout, tipo, cell, rot):
		if layout.walls.has(e) and layout.walls[e]["tipo"] == "pared":
			if def.get("tipo", "") == "mesa":
				return "Una silla quedaría al otro lado de la pared"
			if def.has("uso"):
				return "Por ese lado hay una pared: gíralo"
			return "Atraviesa una pared"
	return ""


# --- Construir y tirar ------------------------------------------------------------------------

## Por qué no se pueden poner estas paredes (o puertas) en estos bordes ("" si se puede).
static func build_problem(layout: RestaurantLayout, edges: Array, kind: String, people: Array[Vector2i] = []) -> String:
	if edges.is_empty():
		return "No hay nada que construir ahí"
	var work := changed_edges(layout, edges, kind)
	if work.is_empty():
		return "Ya está construido"
	var blocked := furniture_edges(layout)
	for e in work:
		if not EdgeGrid.is_edge(e):
			return "Ahí no se puede construir"
		if is_shell(layout, e):
			if LotPlan.is_entrance(layout, e):
				return "Ya es la entrada del local" if kind == "puerta" else "Ahí va la entrada: se mueve con la herramienta Puerta"
			if not LotPlan.is_lot(layout) or not _in_lot(layout, e):
				return "Ese es el borde del local"
			# En la fachada, la herramienta Puerta lleva ahí la entrada (ver
			# RestaurantSim.build_inner); en los otros lados abre una puerta trasera.
			if kind == "puerta" and is_facade(e):
				return "Las puertas van en una pared" if not layout.walls.has(e) else "La entrada se mueve de una en una"
		for c in EdgeGrid.edge_cells(e):
			if _locked(layout, c):
				return "Ahí no se puede construir"
		var now: String = layout.walls.get(e, {}).get("tipo", "")
		if kind == "puerta":
			if now != "pared":
				return "Las puertas van en una pared"
			var reason := RoomDoor.passage_problem(layout, e, blocked)
			if reason != "":
				return reason
		if kind == "pared" and blocked.has(e):
			return "Hay un mueble en medio"
	# Se prueba de verdad: todo el local tiene que seguir siendo accesible.
	var connected: Array[Rect2i] = []
	if kind == "pared":
		for room in layout.rooms:
			if RoomDoor.has_access(layout, room["rect"]):
				connected.append(room["rect"])
	var saved := layout.walls
	layout.walls = saved.duplicate(true)
	_put(layout, edges, kind)
	layout._rebuild()
	var problem := access_problem(layout, people)
	# Los cuartos vacíos y las despensas aún sin puesto de uso también necesitan salida.
	for rect in connected:
		if RoomReview.gaps(layout, rect).is_empty() and not RoomDoor.has_access(layout, rect):
			problem = "Deja una puerta de acceso a la habitación"
			break
	layout.walls = saved
	layout._rebuild()
	return problem


## El personal puede estar lejos de su puesto cuando se pausa la partida para reformar.
static func access_problem(layout: RestaurantLayout, people: Array[Vector2i]) -> String:
	var problem := layout.accessibility_problem()
	if problem != "":
		return problem
	for c in people:
		if layout.inside(c) and layout.find_path(layout.reception_cell, c).is_empty():
			return "Alguien se quedaría encerrado"
	# Los cuartos vacíos o solo con estanterías no tienen casillas de uso.
	# Una obra contigua tampoco puede cortar su único pasillo de entrada.
	for room in layout.rooms:
		var rect: Rect2i = room["rect"]
		if not RoomReview.gaps(layout, rect).is_empty():
			continue
		if not RoomDoor.existing(layout, rect).is_empty() and not RoomDoor.has_access(layout, rect):
			return "Deja un pasillo hasta la puerta de la habitación"
	return ""


## Casillas en las que no se construye (el almacén cerrado del local de siempre).
## ¿Separa este borde una casilla del local de las de fuera (el contorno del solar, no la
## calle de delante)? La fachada sí cuenta.
static func _in_lot(layout: RestaurantLayout, e: Vector2i) -> bool:
	return LotPlan.perimeter(layout).has(e)


static func _locked(layout: RestaurantLayout, c: Vector2i) -> bool:
	for zone in layout.zones:
		if zone["bloqueada"] and (zone["rect"] as Rect2i).has_point(c):
			return true
	return false


## Un trazo largo continúa el muro a ambos lados de cualquier puerta, incluida la entrada.
## Para tapiar a propósito una puerta interior basta dibujar solo ese tramo.
static func changed_edges(layout: RestaurantLayout, edges: Array, kind: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for e in edges:
		var seg: Dictionary = layout.walls.get(e, {})
		if seg.get("tipo", "") == kind and not seg.get("barandilla", false):
			continue
		if kind == "pared" and edges.size() > 1 and (LotPlan.is_entrance(layout, e) or seg.get("tipo", "") == "puerta"):
			continue
		if not out.has(e):
			out.append(e)
	return out


static func changes(layout: RestaurantLayout, edges: Array, kind: String) -> int:
	return changed_edges(layout, edges, kind).size()


## Pone paredes o puertas sin comprobar nada (para eso está build_problem).
static func build(layout: RestaurantLayout, edges: Array, kind: String) -> void:
	_put(layout, edges, kind)
	layout._rebuild()


static func _put(layout: RestaurantLayout, edges: Array, kind: String) -> void:
	var style := RestaurantLayout.DEFAULT_WALL
	for e in changed_edges(layout, edges, kind):
		if layout.walls.has(e):
			var seg: Dictionary = layout.walls[e]
			if kind == "puerta" and seg.get("barandilla", false):
				# Al trasladar una puerta de servicio se repone la valla de origen.
				seg["sobre_barandilla"] = true
			seg.erase("barandilla")
			if seg["tipo"] == "puerta" and kind != "puerta":
				seg["abertura"] = ""  # el modelo de puerta no se queda en la pared
				seg.erase("sobre_barandilla")
			seg["tipo"] = kind
			if kind == "puerta":
				seg["abertura"] = ""
				seg["adorno"] = ""
		else:
			layout.walls[e] = segment(kind, style)


## Tira las paredes y puertas de estos bordes (las de la carcasa no). Devuelve
## {borde: tipo} de lo que se ha tirado.
static func demolish(layout: RestaurantLayout, edges: Array) -> Dictionary:
	var out := {}
	for e in edges:
		if layout.walls.has(e) and (not is_shell(layout, e) or LotPlan.is_lot(layout)):
			out[e] = layout.walls[e]["tipo"]
			layout.walls.erase(e)
	if not out.is_empty():
		layout._rebuild()
	return out


# --- Habitaciones --------------------------------------------------------------------------

## Paredes que hay que levantar alrededor de una habitación y su puerta: {bordes: [borde]
## sin pared todavía, puerta: borde (o NONE si ya tiene una)}. Las paredes compartidas con otra
## habitación o con la carcasa ya están; entre un mueble y su silla o su sitio de uso queda
## hueco. La puerta va en `door` si vale; si no, donde mejor quede (RoomDoor).
static func room_border(layout: RestaurantLayout, rect: Rect2i, door: Vector2i = RestaurantLayout.NONE) -> Dictionary:
	var blocked := furniture_edges(layout)
	var edges: Array[Vector2i] = []
	for e in EdgeGrid.rect_border(rect):
		if layout.walls.has(e) or blocked.has(e):
			continue
		# En un solar, el contorno también se levanta (el hueco de la entrada ya es puerta).
		if is_shell(layout, e) and (LotPlan.is_entrance(layout, e) or not LotPlan.is_lot(layout)):
			continue
		edges.append(e)
	return { "bordes": edges, "puerta": RoomDoor.for_new(layout, rect, door) }


## Lo que cuesta ese contorno (la puerta puede ir en una pared que ya estaba).
static func border_cost(border: Dictionary) -> float:
	var edges: Array = border["bordes"]
	var total := edges.size() * RestaurantSim.WALL_PRICE
	if border["puerta"] != RestaurantLayout.NONE:
		total += RestaurantSim.DOOR_PRICE - (RestaurantSim.WALL_PRICE if edges.has(border["puerta"]) else 0.0)
	return total


## Levanta ese contorno, con su puerta.
static func build_border(layout: RestaurantLayout, border: Dictionary) -> void:
	if not (border["bordes"] as Array).is_empty():
		build(layout, border["bordes"], "pared")
	if border["puerta"] != RestaurantLayout.NONE:
		build(layout, [border["puerta"]], "puerta")


## Paredes y puertas del contorno de esta habitación que son solo suyas (no de la carcasa ni
## compartidas con otra habitación).
static func own_border(layout: RestaurantLayout, room: Dictionary) -> Array[Vector2i]:
	var rect: Rect2i = room["rect"]
	var out: Array[Vector2i] = []
	for e in EdgeGrid.rect_border(rect):
		if not layout.walls.has(e) or is_shell(layout, e):
			continue
		var shared := false
		for other in layout.rooms:
			if other["id"] == room["id"]:
				continue
			# Una zona abierta contigua no necesita conservar el muro del vecino.
			if other.get("abierta", false) or other["tipo"] == "terraza":
				continue
			for c in EdgeGrid.edge_cells(e):
				if (other["rect"] as Rect2i).has_point(c):
					if layout.room_types.get(other["tipo"], {}).get("paredes", true) or RoomReview.is_walled(layout, other["rect"]):
						shared = true
		if not shared:
			out.append(e)
	return out
