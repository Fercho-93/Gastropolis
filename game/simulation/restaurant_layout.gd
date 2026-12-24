class_name RestaurantLayout
extends RefCounted
## Distribución física del local: rejilla, zonas, mesas, puestos y caminos (A*).
## La calle ocupa las columnas negativas (x < 0), por donde llegan y se van los clientes.
## Los muebles (mesas y decoración) se pueden comprar, mover, girar y vender en el modo
## construcción: cada cambio rehace las mesas, los caminos y el ambiente del local.

const STREET_WIDTH := 3
## Huecos alrededor de una mesa según sus plazas.
const SEAT_OFFSETS := {
	2: [Vector2i(-1, 0), Vector2i(1, 0)],
	4: [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)],
}


class Table:
	var id: int
	## Mueble del que sale esta mesa.
	var uid: int
	var cell: Vector2i
	var seats: Array[Vector2i] = []
	## En una reserva de barra, cada taburete tiene su propia encimera.
	var counter := false
	var counter_cells: Array[Vector2i] = []
	## Celda desde la que el camarero atiende la mesa.
	var service_cell: Vector2i
	## Grupo sentado (o reservado para sentarse): CustomerGroup o null si está libre.
	var group = null
	## Quedan platos sucios del grupo anterior: no se puede sentar nadie hasta recogerla.
	var dirty := false
	## Quien la está recogiendo ahora mismo (o null).
	var cleaner = null
	## Ambiente que se respira sentado aquí (0-100): el del local más lo que hay cerca.
	var ambience := 50.0
	## Lo cómodas que son sus sillas (0-100).
	var comfort := 50.0
	## Colección (estilo) que domina alrededor, o "" si no hay ninguna clara.
	var style := ""
	## Por qué tiene ese ambiente: [texto, puntos] de lo que más suma y lo que resta.
	var ambience_notes: Array = []

	func capacity() -> int:
		return seats.size()


var size: Vector2i
## Rejilla completa, calle incluida.
var region: Rect2i
## Zonas: {nombre, rect: Rect2i, color: Color, bloqueada: bool}
var zones: Array[Dictionary] = []
var tables: Array[Table] = []
var spawn_cell: Vector2i
var queue_cells: Array[Vector2i] = []
var pass_cell: Vector2i
## Dónde se recibe a los clientes de la cola para acompañarlos a su mesa.
var reception_cell: Vector2i
## Dónde esperan los camareros cuando no tienen trabajo (uno por camarero).
var waiter_homes: Array[Vector2i] = []
var manager_home: Vector2i
## Objetos que el gestor puede usar: id -> {nombre, celda: Vector2i, uso: Vector2i}
var objects: Dictionary = {}
var _selected_objects := {}
var cook_stations: Array[Vector2i] = []
var _kitchen_stoves := 0
var _bar_stations: Array[Vector2i] = []
var counter_cells: Array[Vector2i] = []
## Muebles que no se pueden atravesar (fogones, estanterías, plantas...).
var obstacles: Array[Vector2i] = []
## Ambiente del local (0-100): la media del de sus mesas. Cada mesa tiene el suyo: el del
## local (suelos, paredes, ventanas) más lo que tiene cerca (ver _compute_table_effects).
var ambiente: float
## Ambiente general (sin lo de cerca de cada mesa): local vacío, suelos y paredes.
var ambiente_general: float
var ambiente_base: float
## Limpieza del local: la base más lo que aportan los suelos.
var limpieza: float
var limpieza_base: float
## Catálogo de muebles: id -> datos (de muebles.json).
var catalog: Dictionary = {}
## Muebles colocados: {uid, tipo, celda: Vector2i, rot: 0-3}
var furniture: Array[Dictionary] = []
var kitchen_door := Vector2i(-999, -999)
## Acabados: suelos (celda -> id del material) y paredes.
## Las paredes van en el borde entre dos casillas, como en los Sims (ver EdgeGrid): borde ->
## {tipo: "pared" o "puerta", estilo, abertura, adorno}. Son la del fondo (arriba), la fachada
## a la calle (a la izquierda, salvo el hueco de la entrada) y las que construye el jugador.
## Las paredes no se atraviesan; las puertas sí. Ver WallPlan para construirlas.
var floor_catalog: Dictionary = {}
var wall_catalog: Dictionary = {}
var floors := {}
var walls := {}
## Superficie construida o descubierta por casilla, independiente del uso de la sala.
var coverage: Dictionary = {}
## Solo estos cierres los puede retirar la obra al unir dos superficies.
var surface_edges: Dictionary = {}
## Filas de la fachada que son el hueco de la entrada (sin pared).
var door_rows: Array[int] = []
## Modelo de la puerta de la calle de un solar ("" = el de serie; ver DoorStyles).
var entrance_door := ""
## Habitaciones: tipos (de habitaciones.json) y las creadas {id, tipo, rect: Rect2i}.
var room_types: Dictionary = {}
## Colecciones (estilos) de colecciones.json: id -> {nombre, gusta, disgusta, ...}
var collections: Dictionary = {}
var rooms: Array[Dictionary] = []
var _next_room_id := 1
## Local diáfano: no trae cocina, despensa ni despacho; se construyen como habitaciones.
## La cocina funciona con sus fogones (donde se pone cada cocinero) y su mostrador de pase
## (donde recogen los platos los camareros). Los puestos de sala y del gestor se buscan solos.
var open_plan := false
const NONE := Vector2i(-999, -999)
## Lo que trae el plano de fábrica (en un local diáfano, nada): se le suma lo construido.
var _fixed_cook_stations: Array[Vector2i] = []
## Los puestos con fogón de obra (los comprados son muebles y se dibujan como tales).
var fixed_cook_stations: Array[Vector2i]:
	get:
		return _fixed_cook_stations
var _fixed_pass := NONE
var _fixed_waiter_homes: Array[Vector2i] = []
var _fixed_manager_home := NONE
var _fixed_kitchen_buildable := {}
## Objetos que trae el local de fábrica (la cafetera); el resto salen de los muebles.
var _fixed_objects := {}
## Taburetes colocados.
var stools: Array[Vector2i] = []
var counter_seating := CounterSeating.new()
## Asientos para esperar mesa (bancos, sofás) y casilla de la estación de camareros.
var waiting_seats := 0
var _stations: Array[Vector2i] = []
var _ref_floor_ambience := 0.0
var _ref_floor_cleanliness := 0.0
var _ref_wall_ambience := 0.0
## Celdas donde se pueden poner muebles: celda -> true
var buildable := {}
## Celdas de la cocina donde se pueden poner equipos (fogones, horno, nevera...): celda -> true
var kitchen_buildable := {}
## Lo que da la cocina: equipos disponibles (etiqueta -> cuántos), platos más que cada
## cocinero lleva a la vez, fracción de tiempo que se ahorra y limpieza que aporta.
var kitchen_tags := {}
## Cuánto más aguantan calientes los platos en el pase (1 = lo normal; con lámparas, más).
var pass_warmth := 1.0
var kitchen_capacity := 0
var kitchen_speed := 0.0
var kitchen_cleanliness := 0.0
## Celdas que deben quedar libres (puestos, pase, recepción, usos de objetos...): celda -> true
var reserved := {}
var _fixed_obstacles: Array[Vector2i] = []
var _next_uid := 1
## Rejilla de paso para todos: muebles, mesas, sillas y paredes son obstáculos. Las sillas
## (y la del ordenador) se abren solo para quien va a sentarse o se levanta de ellas.
var astar := NavGrid.new()
## Celdas en las que uno se puede sentar: celda -> true
var _sittable := {}


const DEFAULT_FLOORS := { "Comedor": "vinilico", "Cocina": "cocina", "Almacén": "cocina", "Despacho": "oficina" }
const DEFAULT_WALL := "crema"
## Un local comprado viene en bruto, como un solar de los Sims: solera de hormigón, paredes de
## bloque sin enlucir y sin ventanas (solo el hueco de la puerta). Suelos, paredes y ventanas
## los elige el jugador.
const RAW_FLOOR := "obra"
const RAW_WALL := "obra"
const DEFAULT_WINDOW := "ventana"
const WALL_HEIGHT := 1.6


## `finishes`: {suelos: id -> datos, paredes: {estilos, aberturas, adornos}} (de los JSON).
func _init(d: Dictionary, furniture_catalog: Dictionary = {}, finishes: Dictionary = {}) -> void:
	catalog = furniture_catalog
	floor_catalog = finishes.get("suelos", {})
	wall_catalog = finishes.get("paredes", {})
	room_types = finishes.get("habitaciones", {})
	collections = finishes.get("colecciones", {})
	size = v2i(d["tamano"])
	region = Rect2i(-STREET_WIDTH, 0, size.x + STREET_WIDTH, size.y)
	open_plan = d.get("diafano", false)
	spawn_cell = v2i(d["aparicion"])
	if d.has("pase"):
		_fixed_pass = v2i(d["pase"])
	pass_cell = _fixed_pass
	reception_cell = v2i(d["recepcion"])
	for c in d.get("puestos_camareros", []):
		_fixed_waiter_homes.append(v2i(c))
	waiter_homes = _fixed_waiter_homes.duplicate()
	if d.has("puesto_gestor"):
		_fixed_manager_home = v2i(d["puesto_gestor"])
	manager_home = _fixed_manager_home if _fixed_manager_home != NONE else reception_cell + Vector2i(1, 0)
	for o in d.get("objetos", []):
		objects[o["id"]] = { "nombre": o["nombre"], "celda": v2i(o["celda"]), "uso": v2i(o["uso"]),
				"sentado": o.get("sentado", true) }
	_fixed_objects = objects.duplicate(true)
	ambiente_base = float(d["ambiente"])
	ambiente = ambiente_base
	if d.has("puerta_cocina"):
		kitchen_door = v2i(d["puerta_cocina"])
	limpieza = float(d["limpieza"])
	limpieza_base = limpieza
	for c in d["cola"]:
		queue_cells.append(v2i(c))
	for c in d.get("puestos_cocina", []):
		_fixed_cook_stations.append(v2i(c))
	cook_stations = _fixed_cook_stations.duplicate()
	for c in d.get("barra_cocina", []):
		counter_cells.append(v2i(c))
	for c in d.get("obstaculos", []):
		_fixed_obstacles.append(v2i(c))
	# El fogón está junto a cada puesto de cocina.
	for c in _fixed_cook_stations:
		_fixed_obstacles.append(c + Vector2i(1, 0))
	for z in d["zonas"]:
		var r: Array = z["rect"]
		zones.append({
			"nombre": z["nombre"],
			"rect": Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])),
			"color": Color(z["color"]),
			"bloqueada": z.get("bloqueada", false),
			"construible": z.get("construible", false),
			"equipable": z.get("equipable", false),
		})
	_find_buildable_cells()
	_init_finishes()
	_init_rooms()
	for m in d.get("muebles", []):
		furniture.append({ "uid": _next_uid, "tipo": m["tipo"], "celda": v2i(m["celda"]), "rot": int(m.get("rot", 0)),
				"variante": String(m.get("variante", "")) })
		_next_uid += 1
	# Partidas antiguas: mesas sin catálogo de muebles.
	for t in d.get("mesas", []):
		var tipo := "mesa_%d" % int(t["plazas"])
		if not catalog.has(tipo):
			catalog[tipo] = { "id": tipo, "nombre": "Mesa", "tipo": "mesa", "plazas": int(t["plazas"]), "precio": 0, "ambiente": 0 }
		furniture.append({ "uid": _next_uid, "tipo": tipo, "celda": v2i(t["celda"]), "rot": 0 })
		_next_uid += 1
	_rebuild()


func _find_buildable_cells() -> void:
	for c in [_fixed_pass, reception_cell, _fixed_manager_home, kitchen_door, spawn_cell]:
		if c != NONE:
			reserved[c] = true
	for c in _fixed_waiter_homes + queue_cells:
		reserved[c] = true
	for o in objects.values():
		reserved[o["celda"]] = true
		reserved[o["uso"]] = true
	for zone in zones:
		if not zone["construible"] and not zone["equipable"]:
			continue
		var rect: Rect2i = zone["rect"]
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				var c := Vector2i(x, y)
				if counter_cells.has(c) or _fixed_obstacles.has(c) or reserved.has(c):
					continue
				if zone["equipable"]:
					# En la cocina solo van equipos, y los puestos de los cocineros quedan libres.
					if not _fixed_cook_stations.has(c):
						_fixed_kitchen_buildable[c] = true
				else:
					buildable[c] = true
	kitchen_buildable = _fixed_kitchen_buildable.duplicate()


# --- Muebles -------------------------------------------------------------------

## Gira una celda relativa un cuarto de vuelta `rot` veces.
static func rotate_cell(c: Vector2i, rot: int) -> Vector2i:
	for i in posmod(rot, 4):
		c = Vector2i(-c.y, c.x)
	return c


## Celdas que ocupa un mueble: {solid: celdas que bloquea, seats: sillas de las mesas}.
func footprint(tipo: String, cell: Vector2i, rot: int) -> Dictionary:
	var def: Dictionary = catalog.get(tipo, {})
	var solid: Array[Vector2i] = []
	var seats: Array[Vector2i] = []
	# Lo que cuelga del techo no ocupa el suelo.
	for c in (def.get("huella", [[0, 0]]) if not def.get("techo", false) else []):
		solid.append(cell + rotate_cell(v2i(c), rot))
	if def.get("tipo", "") == "mesa":
		for offset in SEAT_OFFSETS[int(def["plazas"])]:
			seats.append(cell + rotate_cell(offset, rot))
	return { "solid": solid, "seats": seats }


func furniture_by_uid(uid: int) -> Dictionary:
	for f in furniture:
		if f["uid"] == uid:
			return f
	return {}


## Mueble que ocupa esta celda (contando las sillas), o {}.
func furniture_at(cell: Vector2i) -> Dictionary:
	var all := furniture_all_at(cell)
	return all[0] if not all.is_empty() else {}


## Todos los muebles de esta celda: el de abajo y lo que cuelga del techo encima.
func furniture_all_at(cell: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f in furniture:
		var fp := footprint(f["tipo"], f["celda"], f["rot"])
		var def: Dictionary = catalog.get(f["tipo"], {})
		if fp["solid"].has(cell) or fp["seats"].has(cell) or (def.get("techo", false) and f["celda"] == cell) \
				or (_has_chair(def) and RoomReview.use_cell(self, f["tipo"], f["celda"], f["rot"]) == cell):
			out.append(f)
	return out


## ¿Se puede poner (o mover) este mueble aquí? Devuelve "" si sí, o el motivo si no.
## `ignore_uid` es el mueble que se está moviendo; `people`, celdas con gente encima.
func placement_problem(tipo: String, cell: Vector2i, rot: int, ignore_uid: int = -1, people: Array[Vector2i] = []) -> String:
	if not catalog.has(tipo):
		return "Mueble desconocido"
	# En una habitación libre el mueble puede cambiarle el uso (un fogón la hace cocina): se
	# prueba como si ya lo tuviera.
	var solid: Array = [cell] if catalog[tipo].get("techo", false) else footprint(tipo, cell, rot)["solid"]
	var change := RoomUsage.conversion(self, tipo, solid, ignore_uid)
	if change.has("problema"):
		return change["problema"]
	if change.is_empty():
		return _placement_problem(tipo, cell, rot, ignore_uid, people)
	var room: Dictionary = change["room"]
	var before: String = room["tipo"]
	room["tipo"] = change["tipo"]
	_refresh_kitchen_cells()
	var problem := _placement_problem(tipo, cell, rot, ignore_uid, people)
	room["tipo"] = before
	_refresh_kitchen_cells()
	return problem


func _refresh_kitchen_cells() -> void:
	_update_kitchen_cells()
	for c in cook_stations:
		kitchen_buildable.erase(c)


## Al mover un fogón se libera también el puesto del cocinero.
func _moving_station(tipo: String, uid: int) -> Vector2i:
	if uid >= 0 and catalog[tipo].get("puesto", false):
		var old := furniture_by_uid(uid)
		if old.get("tipo", "") == tipo and not old.get("auxiliar", false):
			return RoomReview.use_cell(self, tipo, old["celda"], old["rot"])
	return NONE


## Una jardinera se queda en el terreno al retirar la terraza. Los puestos
## de servicio y los comensales necesitan una superficie acondicionada.
func needs_surface(tipo: String) -> bool:
	return catalog.get(tipo, {}).get("tipo") == "mesa" or RoomUsage.public_item(self, tipo) or RoomUsage.purpose(self, tipo) != ""


func _placement_problem(tipo: String, cell: Vector2i, rot: int, ignore_uid: int, people: Array[Vector2i]) -> String:
	var fp := footprint(tipo, cell, rot)
	if catalog[tipo].get("techo", false):
		if not coverage.is_empty() and coverage.get(cell) != LotPlan.BUILDING:
			return "Necesitas un techo. Cubre esa zona con Edificio"
		for f in furniture:
			if f["uid"] != ignore_uid and f["celda"] == cell and catalog[f["tipo"]].get("techo", false):
				return "Aquí ya hay algo colgado"
		if catalog[tipo].get("zona", "") != "":
			# Colgar algo en la cocina (una campana): vale cualquier casilla de la cocina.
			return "" if zone_name_at(cell) == catalog[tipo]["zona"] else "Esto va en la cocina"
		# Colgar algo del techo: vale cualquier casilla del comedor o del despacho.
		if not buildable.has(cell) and not _is_hangable(cell):
			return "Aquí no se puede colgar"
		var place: String = catalog[tipo].get("solo_en", "")
		if place != "" and room_at(cell).get("tipo", "") != place:
			return "Esto va dentro de %s" % room_types.get(place, {}).get("dentro_de", "una habitación")
		return Bathrooms.placement_problem(self, tipo, cell, ignore_uid)
	var def: Dictionary = catalog[tipo]
	var in_kitchen_only: bool = def.get("zona", "") != "" and (tipo != "cafetera" or kitchen_buildable.has(cell))
	var in_public := RoomUsage.public_item(self, tipo)
	var private_item := in_kitchen_only or (RoomUsage.purpose(self, tipo) != "" and not in_public)
	var requires_floor := not coverage.is_empty() and needs_surface(tipo)
	var old_station := _moving_station(tipo, ignore_uid)
	for c in fp["solid"] + fp["seats"]:
		if c == reception_cell:
			return "Deja libre la entrada de la calle. Mueve el mueble una casilla"
		if not inside(c):
			return "El mueble y sus sillas deben quedar dentro del local"
		if requires_floor:
			if private_item and coverage.get(c) != LotPlan.BUILDING:
				return "Ese equipo necesita una habitación cubierta. Usa Edificio"
			if not LotPlan.in_use(self, c):
				return "Acondiciona el suelo con Edificio o Terraza antes de poner mesas o equipo de sala"
		if not in_kitchen_only and kitchen_buildable.has(c):
			return "En la cocina solo van los equipos de cocina"
	if in_kitchen_only:
		for c in fp["solid"]:
			if not kitchen_buildable.has(c) and (old_station == NONE or c != old_station):
				return "Ponlo en una cocina o en una habitación libre"
			if room_at(c).get("id") != room_at(cell).get("id"):
				return "El equipo debe caber entero en una cocina"
	elif in_public:
		for c in fp["solid"]:
			if not _public_cell(tipo, c):
				return "Busca un hueco libre en la sala o en la terraza"
	elif def.get("solo_en", "") != "":
		for c in fp["solid"]:
			var room := room_at(c)
			if room.is_empty() or room["tipo"] != def["solo_en"]:
				return "Ponlo en %s o en una habitación libre" % room_types.get(def["solo_en"], {}).get("dentro_de", "una habitación")
	elif def.get("tipo", "") == "mesa":
		for c in fp["solid"] + fp["seats"]:
			if not dining_at(c):
				return "Las mesas van en la sala o en una terraza"
	var in_bathroom := Bathrooms.placement_problem(self, tipo, cell, ignore_uid)
	if in_bathroom != "":
		return in_bathroom
	var across := WallPlan.furniture_wall_problem(self, tipo, cell, rot)
	if across != "":
		return across
	var taken := {}
	for f in furniture:
		if f["uid"] == ignore_uid:
			continue
		var other := footprint(f["tipo"], f["celda"], f["rot"])
		for c in other["solid"] + other["seats"]:
			taken[c] = true
	for c in fp["solid"] + fp["seats"]:
		if not in_kitchen_only and not buildable.has(c):
			return "Aquí no se puede poner" if not reserved.has(c) else "Ese sitio tiene que quedar libre"
		if taken.has(c):
			return "Choca con otro mueble"
		if people.has(c):
			return "Hay alguien en medio"
		if _doorway(c):
			return "Deja libre el paso de la puerta"
	# La casilla desde la que se usa un mueble (la silla del ordenador, delante del inodoro)
	# tiene que quedar libre: el gestor se sienta ahí aunque la prueba de paso dé por buena
	# cualquier casilla «para sentarse», tenga encima lo que tenga.
	var in_use := _use_spots(ignore_uid)
	for c in fp["solid"] + fp["seats"]:
		if in_use.has(c):
			return "Ese sitio tiene que quedar libre"
	if def.has("uso"):
		var spot := cell + rotate_cell(v2i(def["uso"]), rot)
		var room := room_at(cell)
		if not inside(spot):
			return "Gíralo para poder usarlo desde dentro del local"
		if spot == reception_cell:
			return "Gíralo para que el puesto de trabajo no ocupe la entrada"
		if requires_floor and not LotPlan.in_use(self, spot):
			return "Gíralo hacia el edificio o la terraza para dejar el puesto sobre suelo acondicionado"
		if def.get("pase", false):
			if not dining_at(spot) or _fixed_kitchen_buildable.has(spot):
				return "Pon el pase en el borde de la cocina, mirando a la sala"
			var wall: Dictionary = walls.get(EdgeGrid.edge_between(cell, spot), {})
			if wall.get("adorno", "") != "" or wall.get("abertura", "") not in ["", WallPlan.HATCH]:
				return "Retira antes la ventana o el adorno para abrir el pase"
		elif in_public and not in_kitchen_only:
			if not _public_cell(tipo, spot) or _doorway(spot):
				return "Gíralo para usarlo desde la sala sin tapar la puerta"
			if room.get("tipo") == "ropero" and not room.get("libre", false) and not room_contains(room, spot):
				return "Gíralo hacia el interior del ropero"
			if not def.get("puesto", false) and (cook_stations.has(spot) or _bar_stations.has(spot)):
				return "Deja libre el puesto del cocinero"
		elif not room.is_empty() and (in_kitchen_only or RoomUsage.purpose(self, tipo) != "") and not room_contains(room, spot):
			# Las cafeteras de los locales antiguos podían abrirse hacia el comedor.
			if tipo != "cafetera" or room.get("libre", false) or not _public_cell(tipo, spot):
				return "Gíralo para poder usarlo desde dentro de la habitación"
		# El fogoncillo reserva su puesto incluso antes de completar la barra.
		if def.get("puesto", false) and spot != old_station \
				and (cook_stations.has(spot) or (tipo == "fogoncillo_bar" and in_use.has(spot))):
			return "Cada cocinero necesita un puesto distinto"
		if taken.has(spot):
			return "Delante tiene que quedar sitio libre"
		if _has_chair(def) and (_doorway(spot) or reserved.has(spot) or people.has(spot)):
			return "Deja sitio para la silla sin tapar el paso"
		# Dos muebles pueden usarse desde la misma casilla, salvo que en ella haya una silla.
		if in_use.has(spot) and (in_use[spot] or _has_chair(def)):
			return "Ahí ya hay una silla"
	return _with_access_check(tipo, cell, rot, ignore_uid, people)


## Respeta los dos lados de cada puerta aunque haya otro camino para entrar.
func _doorway(cell: Vector2i) -> bool:
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if walls.get(2 * cell + d, {}).get("tipo") == "puerta":
			return true
	return false


## ¿Trae el mueble su propia silla en la casilla de uso (el escritorio)?
static func _has_chair(def: Dictionary) -> bool:
	return def.has("objeto") and def.get("sentado", true)


## Casillas de uso de los muebles colocados (menos el que se está moviendo) -> si hay una silla.
func _use_spots(ignore_uid: int) -> Dictionary:
	var out := {}
	for f in furniture:
		var def: Dictionary = catalog.get(f["tipo"], {})
		if f["uid"] != ignore_uid and def.has("uso") and not def.get("techo", false) and not f.get("auxiliar", false):
			var spot: Vector2i = f["celda"] + rotate_cell(v2i(def["uso"]), f["rot"])
			out[spot] = out.get(spot, false) or _has_chair(def)
	return out


## Prueba de verdad que con el mueble en su sitio todo el local sigue siendo accesible.
func _with_access_check(tipo: String, cell: Vector2i, rot: int, ignore_uid: int, people: Array[Vector2i]) -> String:
	var saved := furniture.duplicate(true)
	var saved_walls := walls.duplicate(true)
	var moving := furniture_by_uid(ignore_uid)
	if not moving.is_empty():
		moving["celda"] = cell
		moving["rot"] = rot
		moving.erase("auxiliar")
	else:
		furniture.append({ "uid": -1, "tipo": tipo, "celda": cell, "rot": rot })
	_rebuild()
	var problem := WallPlan.access_problem(self, people)
	furniture.assign(saved)
	walls = saved_walls
	_rebuild()
	return problem


## El pase contra una pared abre en ella una ventanilla: por ahí recogen los platos.
func _open_hatch(tipo: String, cell: Vector2i, rot: int) -> void:
	var def: Dictionary = catalog.get(tipo, {})
	if def.get("pase", false):
		var edge := EdgeGrid.edge_between(cell, cell + rotate_cell(v2i(def["uso"]), rot))
		if walls.has(edge) and walls[edge]["tipo"] == "pared" and walls[edge]["adorno"] == "" and walls[edge]["abertura"] == "":
			walls[edge]["abertura"] = WallPlan.HATCH


## Comprueba los muebles colocados tal y como están (al ampliar el local, por ejemplo):
## devuelve "" si todo cabe y se puede pasar, o qué mueble estorba y por qué.
func furniture_problem() -> String:
	for f in furniture:
		var def: Dictionary = catalog.get(f["tipo"], {})
		if def.get("techo", false):
			continue
		var fp := footprint(f["tipo"], f["celda"], f["rot"])
		var in_kitchen: bool = def.get("zona", "") != "" and (f["tipo"] != "cafetera" or kitchen_buildable.has(f["celda"]))
		if not f.get("auxiliar", false) and WallPlan.furniture_wall_problem(self, f["tipo"], f["celda"], f["rot"]) != "":
			return "%s: choca con una pared" % def.get("nombre", f["tipo"])
		for c in fp["solid"] + fp["seats"]:
			if not (kitchen_buildable.has(c) if in_kitchen else buildable.has(c)):
				return "%s: %s" % [def.get("nombre", f["tipo"]), "ese sitio tiene que quedar libre" if reserved.has(c) else "se quedaría fuera de su sitio"]
		for g in furniture:
			if g["uid"] == f["uid"] or catalog.get(g["tipo"], {}).get("techo", false):
				continue
			var other := footprint(g["tipo"], g["celda"], g["rot"])
			for c in fp["solid"] + fp["seats"]:
				if other["solid"].has(c) or other["seats"].has(c):
					return "%s: choca con otro mueble" % def.get("nombre", f["tipo"])
	return accessibility_problem()


## ¿Queda todo el local accesible? (mesas, sillas, pase, puestos, objetos...) "" si sí.
func accessibility_problem() -> String:
	var from := reception_cell
	var must_reach: Array[Vector2i] = [manager_home]
	if pass_cell != NONE:
		must_reach.append(pass_cell)
	if kitchen_door != NONE:
		must_reach.append(kitchen_door)
	must_reach.append_array(waiter_homes)
	must_reach.append_array(cook_stations)
	for o in objects.values():
		must_reach.append(o["uso"])
	must_reach.append_array(use_cells())
	must_reach.append_array(stools)
	must_reach.append_array(bar_posts())
	for c in must_reach:
		if find_path(from, c).is_empty():
			if stools.has(c):
				return "Deja un pasillo para llegar a los taburetes de la barra"
			if cook_stations.has(c):
				return "El cocinero no podría llegar al fogón"
			if c == pass_cell:
				return "Los camareros no podrían recoger los platos del pase"
			return "Cortaría el paso por el local"
	for t in tables:
		if t.service_cell == Vector2i(-999, -999):
			return "No quedaría hueco para atender la mesa"
		if find_path(from, t.service_cell).is_empty():
			return "No se podría llegar a una mesa"
		for seat in t.seats:
			if find_path(from, seat).is_empty():
				return "No se podría llegar a una silla"
	return ""


## Añade un mueble sin comprobar nada (para eso está placement_problem). Devuelve su uid.
func add_furniture(tipo: String, cell: Vector2i, rot: int = 0, variant: String = "") -> int:
	var uid := _next_uid
	_next_uid += 1
	furniture.append({ "uid": uid, "tipo": tipo, "celda": cell, "rot": posmod(rot, 4), "variante": variant })
	if tipo == "fogon_4":
		furniture.back()["auxiliar"] = false
	_rebuild()
	return uid


func move_furniture(uid: int, cell: Vector2i, rot: int) -> void:
	var f := furniture_by_uid(uid)
	if f.is_empty():
		return
	f["celda"] = cell
	f["rot"] = posmod(rot, 4)
	if f.has("auxiliar"):
		f["auxiliar"] = false
	_rebuild()


func remove_furniture(uid: int) -> void:
	furniture = furniture.filter(func(f: Dictionary): return f["uid"] != uid)
	_rebuild()


## La mesa que sale de un mueble (o null si no es una mesa).
func table_for(uid: int) -> Table:
	for t in tables:
		if t.uid == uid:
			return t
	return null


## El atajo del menú usa la última pieza elegida. Todas las copias siguen
## teniendo su propia casilla, acceso y destino al tocarlas en el local.
func select_object(id: String) -> String:
	var kind := id.get_slice("#", 0)
	if kind != id:
		var chosen: Dictionary = objects[id]
		objects.erase(id)
		objects["%s#%d" % [kind, objects[kind].get("uid", 0)]] = objects[kind]
		objects[kind] = chosen
	_selected_objects[kind] = objects[kind].get("uid", 0)
	return kind


func _register_object(kind: String, item: Dictionary) -> void:
	if not objects.has(kind):
		objects[kind] = item
		return
	var key := "%s#%d" % [kind, item["uid"]]
	objects[key] = item
	if _selected_objects.get(kind) == item["uid"]:
		select_object(key)


## Rehace mesas, obstáculos, caminos y ambiente a partir de los muebles.
## Las mesas que siguen existiendo conservan su estado (grupo, sucia...).
func _rebuild() -> void:
	var old := {}
	for t in tables:
		old[t.uid] = t
	tables.clear()
	obstacles = _fixed_obstacles.duplicate()
	waiting_seats = 0
	_stations.clear()
	kitchen_tags = _fixed_kitchen_tags()
	kitchen_capacity = 0
	kitchen_speed = 0.0
	kitchen_cleanliness = 0.0
	pass_warmth = 1.0
	stools.clear()
	objects = _fixed_objects.duplicate(true)
	RoomUsage.refresh(self)
	_update_kitchen_cells()
	counter_seating.collect(self)
	cook_stations = _fixed_cook_stations.duplicate()
	_bar_stations.clear()
	pass_cell = _fixed_pass
	# Las ventanillas pertenecen al pase. Si se mueve o vende, el paño antiguo
	# queda libre para una puerta o una ventana y conserva su pintura.
	for segment in walls.values():
		if segment["abertura"] == WallPlan.HATCH:
			segment["abertura"] = ""
	for f in furniture:
		var def: Dictionary = catalog.get(f["tipo"], {})
		waiting_seats += int(def.get("espera", 0))
		if def.get("estacion", false):
			_stations.append(RoomReview.use_cell(self, f["tipo"], f["celda"], f["rot"]))
		for tag in def.get("equipo", []):
			kitchen_tags[tag] = int(kitchen_tags.get(tag, 0)) + 1
		kitchen_capacity += int(def.get("capacidad", 0))
		kitchen_speed += float(def.get("rapidez", 0.0))
		kitchen_cleanliness += float(def.get("limpieza", 0.0))
		pass_warmth = maxf(pass_warmth, float(def.get("aguanta_caliente", 1.0)))
		if def.get("taburete", false):
			stools.append(f["celda"])
		if def.has("objeto"):
			# Un mueble que el gestor puede usar (el ordenador, la cafetera): va a la casilla de uso.
			_register_object(def["objeto"], { "uid": f["uid"], "nombre": def["nombre"], "celda": f["celda"],
					"uso": f["celda"] + rotate_cell(v2i(def["uso"]), f["rot"]), "sentado": def.get("sentado", true) })
		# Un fogón en la cocina es el puesto de un cocinero; el mostrador de pase, donde se
		# recogen los platos.
		if def.get("puesto", false) and not f.get("auxiliar", false):
			var spot := RoomReview.use_cell(self, f["tipo"], f["celda"], f["rot"])
			if kitchen_buildable.has(f["celda"]):
				cook_stations.append(spot)
			elif f["tipo"] == "fogoncillo_bar" and counter_seating.has_counter_at(f["celda"]):
				_bar_stations.append(spot)
		if def.get("pase", false) and pass_cell == NONE and kitchen_buildable.has(f["celda"]):
			pass_cell = f["celda"] + rotate_cell(v2i(def["uso"]), f["rot"])
		# Si la pared se levanta después que el pase, también lleva su ventanilla.
		_open_hatch(f["tipo"], f["celda"], f["rot"])
		var fp := footprint(f["tipo"], f["celda"], f["rot"])
		if def.get("tipo", "") == "mesa":
			var table: Table = old.get(f["uid"], Table.new())
			table.uid = f["uid"]
			table.id = tables.size()
			table.cell = f["celda"]
			table.seats.assign(fp["seats"])
			table.comfort = float(def.get("comodidad", 50))
			tables.append(table)
		else:
			obstacles.append_array(fp["solid"])
	# Una cocina completa se encarga de los platos de restaurante. Sin ella,
	# los cocineros preparan las tapas junto a la barra y el camarero recoge allí.
	_kitchen_stoves = cook_stations.size()
	if not kitchen_works() and bar_stove():
		cook_stations = _bar_stations.duplicate()
	# Donde se pone el cocinero no se puede poner nada más.
	for c in cook_stations:
		kitchen_buildable.erase(c)
	_build_navigation()
	_find_posts()
	counter_seating.rebuild(self)
	_recompute_finish_effects()
	for t in tables:
		t.service_cell = _service_cell_for(t)


## Casillas de las cocinas: las de fábrica y las de las habitaciones de cocina.
func _update_kitchen_cells() -> void:
	kitchen_buildable = _fixed_kitchen_buildable.duplicate()
	for room in rooms_of("cocina"):
		for c in room_cells(room):
			if not reserved.has(c):
				kitchen_buildable[c] = true


## En un local diáfano los puestos de la sala (junto al pase, o junto a la entrada si aún no
## hay cocina) y el del gestor se buscan entre las casillas libres.
func _find_posts() -> void:
	if not _stations.is_empty():
		# Reparte los puestos entre los aparadores de la sala y la terraza.
		waiter_homes.clear()
		var options := []
		for station in _stations:
			options.append(_free_cells_near(station, 4, [pass_cell, reception_cell]))
			if options.size() == 4:
				break
		for i in 4:
			for near in options:
				if i < near.size() and not waiter_homes.has(near[i]):
					waiter_homes.append(near[i])
					if waiter_homes.size() == 4:
						break
			if waiter_homes.size() == 4:
				break
		if waiter_homes.is_empty():
			waiter_homes.assign(_fixed_waiter_homes if not _fixed_waiter_homes.is_empty() else [reception_cell])
	elif _fixed_waiter_homes.is_empty():
		var anchor := pass_cell if pass_cell != NONE else reception_cell
		waiter_homes.assign(_free_cells_near(anchor, 4, [pass_cell, reception_cell]))
		if waiter_homes.is_empty():
			waiter_homes.append(reception_cell)
	else:
		waiter_homes = _fixed_waiter_homes.duplicate()
	if _fixed_manager_home == NONE:
		var spots := _free_cells_near(reception_cell + Vector2i(1, -1), 1, [reception_cell, pass_cell] + waiter_homes)
		manager_home = spots[0] if not spots.is_empty() else reception_cell


## Las `count` casillas libres del local más cercanas a `anchor` (sin contar `skip`): de pie,
## en la sala o sus terrazas, sin estorbar el uso de ningún mueble.
func _free_cells_near(anchor: Vector2i, count: int, skip: Array) -> Array[Vector2i]:
	var avoid := {}
	for c in use_cells() + cook_stations + queue_cells:
		avoid[c] = true
	for o in objects.values():
		avoid[o["uso"]] = true
	for t in tables:
		for d in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			avoid[t.cell + d] = true
	var found: Array[Vector2i] = []
	for radius in range(0, maxi(size.x, size.y) + 1):
		var ring: Array[Vector2i] = []
		for dx in range(-radius, radius + 1):
			for dy in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) != radius:
					continue
				var c := anchor + Vector2i(dx, dy)
				if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y or skip.has(c) or avoid.has(c):
					continue
				if not can_stand(c) or kitchen_buildable.has(c) or not dining_at(c):
					continue
				if not LotPlan.in_use(self, c):
					continue
				ring.append(c)
		ring.sort_custom(func(a: Vector2i, b: Vector2i): return Vector2(a - anchor).length() < Vector2(b - anchor).length())
		for c in ring:
			if find_path(reception_cell, c).is_empty():
				continue
			found.append(c)
			if found.size() >= count:
				return found
	return found


## ¿Funciona la cocina? (hay al menos un puesto de cocinero y un sitio donde recoger los platos)
func kitchen_works() -> bool:
	return _kitchen_stoves > 0 and pass_cell != NONE


func bar_stove() -> bool:
	return not _bar_stations.is_empty()


func has_bar() -> bool:
	return not counter_seating.areas.is_empty() or not rooms_of("barra").is_empty()


## Lo que falta construir para poder abrir (vacío si nada).
func missing_essentials(bar_service := false) -> Array[String]:
	var out: Array[String] = []
	if not open_plan:
		return out
	out.append_array(LotPlan.missing(self))
	if bar_service:
		if bar_posts().is_empty():
			if not counter_seating.areas.any(func(a): return not a.counters.is_empty()):
				out.append("un mostrador de barra")
			elif tables.is_empty() and bar_stools().is_empty():
				out.append("un taburete junto al mostrador o una mesa")
			else:
				out.append("sitio libre junto al mostrador para servir")
		elif tables.is_empty() and counter_seating.seats.is_empty():
			out.append("un taburete junto al mostrador o una mesa")
		return out
	if rooms_of("cocina").is_empty():
		out.append("Cocina")
	else:
		if _kitchen_stoves == 0:
			out.append("un fogón en la cocina")
		if pass_cell == NONE:
			out.append("un mostrador de pase en la cocina")
	if rooms_of("almacen").is_empty():
		out.append("Despensa")
	elif not rooms_of("almacen").any(func(rm: Dictionary): return room_ready(rm)):
		out.append("una estantería en la despensa")
	return out


## Celda junto a la mesa desde la que el camarero atiende (de pie, sin ser una silla).
func _service_cell_for(t: Table) -> Vector2i:
	# Las dos sillas de una mesa de cuatro pueden dejar aislada una esquina
	# del local. En ese caso el camarero puede atender desde el otro lado.
	for d in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
			Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		var c: Vector2i = t.cell + d
		if not astar.wall_near(t.cell, c) and reachable_floor(c):
			return c
	return Vector2i(-999, -999)


func _build_navigation() -> void:
	_sittable.clear()
	astar = NavGrid.new()
	# Los tabiques de las cabinas de los baños también cortan el paso.
	var barriers := walls.duplicate()
	barriers.merge(Bathrooms.partitions(self))
	# El jardín se puede decorar, pero no es un atajo para las bandejas.
	# El borde virtual desaparece al acondicionar el terreno contiguo.
	if not coverage.is_empty() and LotPlan.in_use(self, reception_cell):
		var active_area := LotPlan.service_area(self)
		for cell in active_area:
			for dir in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
				var next: Vector2i = cell + dir
				if inside(next) and not active_area.has(next):
					barriers[cell + next] = { "tipo": "pared" }
	astar.setup(region, barriers)
	for zone in zones:
		if zone["bloqueada"]:
			astar.fill_solid_region(zone["rect"])
	for c in counter_cells + obstacles:
		astar.set_point_solid(c)
	for table in tables:
		astar.set_point_solid(table.cell)
		for seat in table.seats:
			_sittable[seat] = true
	for o in objects.values():
		astar.set_point_solid(o["celda"])
		if o["sentado"]:
			_sittable[o["uso"]] = true
	for c in stools:
		_sittable[c] = true
	# Una cabina está ocupada por su inodoro, pero se puede entrar en ella a usarlo.
	for f in furniture:
		if f["tipo"] == "cabina":
			_sittable[f["celda"]] = true
	for seat in _sittable:
		astar.set_point_solid(seat)
	# Quien pasa por la calle evita la fila de la cola (como haría la gente).
	for c in queue_cells:
		astar.set_point_weight_scale(c, 4.0)


## Camino de celdas (incluye el origen) esquivando muebles y las celdas `occupied`.
## Vacío si no hay camino.
func find_path(from: Vector2i, to: Vector2i, occupied: Array[Vector2i] = []) -> Array[Vector2i]:
	if not region.has_point(from) or not region.has_point(to):
		return []
	var changed: Array[Vector2i] = []
	# Se puede salir de una silla y llegar a una silla.
	for c in [from, to]:
		if _sittable.has(c) and astar.is_point_solid(c):
			astar.set_point_solid(c, false)
			changed.append(c)
	var blocked: Array[Vector2i] = []
	for c in occupied:
		if c != from and c != to and region.has_point(c) and not astar.is_point_solid(c):
			astar.set_point_solid(c)
			blocked.append(c)
	var path := astar.get_id_path(from, to)
	for c in blocked:
		astar.set_point_solid(c, false)
	for c in changed:
		astar.set_point_solid(c)
	return path


func is_sittable(cell: Vector2i) -> bool:
	return _sittable.has(cell)


## ¿Se puede estar de pie en esta celda? (no es mueble ni silla)
func can_stand(cell: Vector2i) -> bool:
	return region.has_point(cell) and not astar.is_point_solid(cell)


## Una esquina puede estar vacía y quedar aislada entre dos sillas.
func reachable_floor(cell: Vector2i) -> bool:
	return inside(cell) and can_stand(cell) and not find_path(reception_cell, cell).is_empty()


## ¿Se puede dar un paso de una casilla a la de al lado? (libre y sin pared en medio)
func can_step(from: Vector2i, to: Vector2i) -> bool:
	return can_stand(to) and astar.step_clear(from, to)


## ¿Hay una pared (no una puerta) entre estas dos casillas vecinas?
func wall_between(a: Vector2i, b: Vector2i) -> bool:
	return walls.has(a + b) and walls[a + b]["tipo"] == "pared"


## Celda libre para estar de pie más cercana a `cell` (y, a igualdad, a `from`).
func nearest_free_cell(cell: Vector2i, from: Vector2i, occupied: Array[Vector2i] = []) -> Vector2i:
	if can_stand(cell) and not occupied.has(cell):
		return cell
	var best := cell
	var best_d := INF
	for dx in range(-3, 4):
		for dy in range(-3, 4):
			var c := cell + Vector2i(dx, dy)
			if not can_stand(c) or occupied.has(c):
				continue
			var d := Vector2(dx, dy).length() + Vector2(c - from).length() * 0.01
			if d < best_d:
				best = c
				best_d = d
	return best


func table_at(cell: Vector2i) -> Table:
	for t in tables:
		if t.cell == cell:
			return t
	return null


func zone_name_at(cell: Vector2i) -> String:
	if cell.x < 0:
		return "Calle"
	var room := room_at(cell)
	if not room.is_empty():
		return room_types.get(room["tipo"], {}).get("nombre", "")
	for zone in zones:
		if zone["rect"].has_point(cell):
			return zone["nombre"]
	return ""


static func v2i(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))


# --- Acabados: suelos y paredes ------------------------------------------------------------

## Lo que trae la cocina de fábrica: un fuego en cada puesto y la encimera de trabajo.
func _fixed_kitchen_tags() -> Dictionary:
	var tags := {}
	if not _fixed_cook_stations.is_empty():
		tags["fuego"] = _fixed_cook_stations.size()
	if not counter_cells.is_empty():
		tags["mesa"] = 1
	return tags


## ¿Hay en la cocina todo este equipo?
func has_equipment(tags: Array) -> bool:
	for tag in tags:
		if int(kitchen_tags.get(tag, 0)) <= 0:
			return false
	return true


## Qué equipo falta para esto.
func missing_equipment(tags: Array) -> Array:
	return tags.filter(func(tag): return int(kitchen_tags.get(tag, 0)) <= 0)


## Posibles ubicaciones antes de comprobar los giros y los accesos. El primer
## aparato puede dar uso a una zona libre que ya contenga muebles compatibles.
func cells_for(tipo: String, ignore_uid := -1) -> Dictionary:
	var purpose := RoomUsage.purpose(self, tipo)
	var overhead: bool = catalog.get(tipo, {}).get("techo", false)
	if RoomUsage.public_item(self, tipo):
		var cells := kitchen_buildable.duplicate() if tipo == "cafetera" else {}
		for c in buildable:
			if _public_cell(tipo, c):
				cells[c] = true
		return cells
	if purpose == "":
		if overhead:
			# La altura libre incluye la entrada y los puestos de sala.
			var hangable := buildable.duplicate()
			for y in size.y:
				for x in size.x:
					var c := Vector2i(x, y)
					if not hangable.has(c) and _is_hangable(c):
						hangable[c] = true
			if not coverage.is_empty():
				for c in hangable.keys():
					if coverage.get(c) != LotPlan.BUILDING:
						hangable.erase(c)
			return hangable
		if not coverage.is_empty() and catalog[tipo].get("tipo") == "mesa":
			var spots := {}
			for c in buildable:
				if LotPlan.in_use(self, c):
					spots[c] = true
			return spots
		return buildable
	var matching := kitchen_buildable.duplicate() if purpose == "cocina" else {}
	var old_station := _moving_station(tipo, ignore_uid)
	if old_station != NONE:
		matching[old_station] = true
	if overhead and purpose == "cocina":
		# La campana también se instala encima del puesto del cocinero.
		for y in size.y:
			for x in size.x:
				var c := Vector2i(x, y)
				if zone_name_at(c) == "Cocina":
					matching[c] = true
	for room in rooms:
		var free: bool = room.get("libre", false) and room["tipo"] == RoomUsage.DEFAULT
		if not free and (room["tipo"] != purpose or purpose == "cocina"):
			continue
		var cells := room_cells(room)
		if cells.is_empty() or (free and RoomUsage.conversion(self, tipo, [cells[0]], ignore_uid).has("problema")):
			continue
		for c in cells:
			if buildable.has(c):
				matching[c] = true
	return matching


## Casillas del comedor donde caben mesas y decoración.
func dining_cells() -> int:
	var n := 0
	for zone in zones:
		if zone["nombre"] == "Comedor":
			for c in buildable:
				if zone["rect"].has_point(c):
					n += 1
	return n


func _is_hangable(cell: Vector2i) -> bool:
	if kitchen_buildable.has(cell):
		return false
	for zone in zones:
		if zone["rect"].has_point(cell) and not zone["bloqueada"] and zone["nombre"] != "Cocina":
			return true
	return false


func _init_finishes() -> void:
	if floor_catalog.is_empty():
		return
	for zone in zones:
		var id: String = DEFAULT_FLOORS.get(zone["nombre"], "vinilico")
		if not floor_catalog.has(id):
			continue
		var r: Rect2i = zone["rect"]
		for x in range(r.position.x, r.end.x):
			for y in range(r.position.y, r.end.y):
				floors[Vector2i(x, y)] = id
	var style := DEFAULT_WALL if wall_catalog.get("estilos", {}).has(DEFAULT_WALL) else ""
	if style == "":
		return
	door_rows.clear()
	# El local de siempre tiene una entrada ancha de tres filas; un solar, una puerta normal
	# de una casilla, como en los Sims (ver LotPlan.ENTRANCE_WIDTH).
	var half := (LotPlan.ENTRANCE_WIDTH - 1) / 2 if open_plan else 1
	for dy in range(-half, half + 1):
		door_rows.append(maxi(reception_cell.y + dy, 0))
	for x in size.x:
		var back := WallPlan.back_edge(x)
		walls[back] = WallPlan.segment("pared", style)
		if wall_catalog["aberturas"].has(DEFAULT_WINDOW) and x % 3 == 1 and absf(x - size.x * 0.55) > 2.2:
			walls[back]["abertura"] = DEFAULT_WINDOW
	# La fachada es una cristalera: deja ver la calle y la cola desde dentro.
	var shopfront := "ventanal" if wall_catalog["aberturas"].has("ventanal") else ""
	for z in size.y:
		if not door_rows.has(z):
			walls[WallPlan.front_edge(z)] = WallPlan.segment("pared", style, shopfront)
	# El ambiente y la limpieza de los acabados se miden respecto a este local de serie; uno
	# en bruto empieza por debajo y sube a medida que se arregla.
	_ref_wall_ambience = _wall_ambience()
	_ref_floor_ambience = _floor_ambience()
	_ref_floor_cleanliness = _floor_cleanliness()
	if open_plan:
		_strip_finishes()


## Deja el local como un solar de los Sims: césped en todo el suelo y ninguna pared (el
## jugador levanta el edificio; ver LotPlan). Sin el césped en el catálogo, en bruto: solera
## y bloque sin ventanas.
func _strip_finishes() -> void:
	if floor_catalog.has(LotPlan.GRASS):
		for c in floors:
			floors[c] = LotPlan.GRASS
		walls.clear()
		return
	if floor_catalog.has(RAW_FLOOR):
		for c in floors:
			floors[c] = RAW_FLOOR
	if wall_catalog.get("estilos", {}).has(RAW_WALL):
		for key in walls:
			walls[key] = WallPlan.segment("pared", RAW_WALL)


## Acabado básico del edificio levantado. El del solar sin construir es césped.
func base_floor(cell: Vector2i) -> String:
	if not floors.has(cell):
		return ""
	if open_plan and floor_catalog.has(RAW_FLOOR):
		return RAW_FLOOR
	for zone in zones:
		if (zone["rect"] as Rect2i).has_point(cell):
			var id: String = DEFAULT_FLOORS.get(zone["nombre"], "vinilico")
			return id if floor_catalog.has(id) else ""
	return ""


## ¿Se puede pintar esta casilla? (solo el interior, no el almacén)
func floor_paintable(cell: Vector2i) -> bool:
	if not floors.has(cell):
		return false
	for zone in zones:
		if zone["rect"].has_point(cell):
			return not zone["bloqueada"]
	return false


## Una habitación recuerda solo las casillas que cubre su obra. Si el jugador
## vuelve a pintar una de ellas, ese acabado se conserva al derribar o reducir.
func set_floor(cells: Array, material: String, room: Dictionary = {}) -> int:
	var changed := 0
	for c in cells:
		if floor_paintable(c) and floors[c] != material:
			if not room.is_empty():
				room["suelo_anterior"][c] = floors[c]
			else:
				# Un acabado manual también prevalece si después se desmonta
				# la sala original, que puede tener otra capa debajo del cuarto.
				for owner in rooms:
					if owner["rect"].has_point(c):
						owner["suelo_anterior"].erase(c)
			floors[c] = material
			changed += 1
	if changed > 0:
		_recompute_finish_effects()
	return changed


## Casillas que cambiarían de material si se pintaran con `material`.
func floor_changes(cells: Array, material: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var seen := {}
	for c in cells:
		if not seen.has(c) and floor_paintable(c) and floors[c] != material:
			seen[c] = true
			out.append(c)
	return out


## Todas las casillas pintables de la zona (comedor, cocina o despacho) que contiene `cell`.
func zone_floor_cells(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var room := room_at(cell)
	if not room.is_empty():
		for c in room_cells(room):
			if floor_paintable(c):
				out.append(c)
		return out
	for zone in zones:
		if zone["rect"].has_point(cell) and not zone["bloqueada"]:
			var r: Rect2i = zone["rect"]
			for x in range(r.position.x, r.end.x):
				for y in range(r.position.y, r.end.y):
					var c := Vector2i(x, y)
					if room_at(c).is_empty() and floor_paintable(c):
						out.append(c)
	return out


## Por qué no se puede poner `id` en la parte `part` ("estilo", "abertura" o "adorno") de esta
## pared (su borde). "" si se puede; con id "" se quita lo que haya.
func wall_problem(key: Vector2i, part: String, id: String) -> String:
	return WallPlan.finish_problem(self, key, part, id)


func set_wall_part(key: Vector2i, part: String, id: String) -> void:
	if part == "puerta":
		DoorStyles.apply(self, key, id)
		_recompute_finish_effects()
		return
	if not walls.has(key):
		return
	walls[key][part] = id
	_recompute_finish_effects()


## Aportación de los suelos: ambiente medio del comedor y limpieza media de todo el local,
## respecto a como viene de serie.
func _floor_ambience() -> float:
	var total := 0.0
	var count := 0
	for zone in zones:
		if zone["nombre"] != "Comedor":
			continue
		var r: Rect2i = zone["rect"]
		for x in range(r.position.x, r.end.x):
			for y in range(r.position.y, r.end.y):
				var c := Vector2i(x, y)
				if not coverage.is_empty() and not LotPlan.in_use(self, c):
					continue
				total += float(floor_catalog.get(floors.get(c, ""), {}).get("ambiente", 0))
				count += 1
	return total / count if count > 0 else 0.0


func _floor_cleanliness() -> float:
	var total := 0.0
	var count := 0
	for c in floors:
		if floor_paintable(c) and (coverage.is_empty() or LotPlan.in_use(self, c)):
			total += float(floor_catalog.get(floors[c], {}).get("limpieza", 0))
			count += 1
	return total / count if count > 0 else 0.0


func _wall_ambience() -> float:
	return WallPlan.ambience(self)


func _recompute_finish_effects() -> void:
	var extra := 0.0
	var clean := 0.0
	if not floor_catalog.is_empty():
		extra = (_floor_ambience() - _ref_floor_ambience) + (_wall_ambience() - _ref_wall_ambience)
		clean = _floor_cleanliness() - _ref_floor_cleanliness
	ambiente_general = clampf(ambiente_base + extra, 0.0, 100.0)
	_compute_table_effects()
	limpieza = clampf(limpieza_base + clean + kitchen_cleanliness, 0.0, 100.0)


# --- Ambiente de cada mesa --------------------------------------------------------------------

## Cuánto pesa lo que hay cerca de una mesa respecto al número de la ficha del mueble.
const NEAR_WEIGHT := 2.0
## Lo que vale la 1.ª, 2.ª, 3.ª... pieza igual cerca de la misma mesa.
const REPEAT := [1.0, 0.6, 0.35, 0.2, 0.1]
const DEFAULT_RADIUS := 2
## Molestias: puerta de los baños cerca (a 2 casillas o menos) y pase de la cocina al lado.
const NUISANCE_WC := 6.0
const NUISANCE_PASS := 3.0


## Lo que llega de un mueble a `d` casillas con radio `radius`: entero hasta 1 casilla
## (o encima), y luego va cayendo poco a poco hasta el borde del radio.
static func falloff(d: int, radius: int) -> float:
	radius = maxi(1, radius)
	if d > radius:
		return 0.0
	if d <= 1:
		return 1.0
	return 1.0 - 0.5 * float(d - 1) / float(radius)


## Lo que puede aportar ambiente: muebles (mesas incluidas) y adornos de pared.
## Cada fuente: {clave, nombre, celdas, ambiente, radio, coleccion}.
func _ambience_sources() -> Array:
	var out := []
	for f in furniture:
		var def: Dictionary = catalog.get(f["tipo"], {})
		var amb := float(def.get("ambiente", 0))
		var col: String = def.get("coleccion", "")
		if amb == 0.0 and col == "":
			continue
		var cells: Array = []
		for c in def.get("huella", [[0, 0]]):
			cells.append(f["celda"] + rotate_cell(v2i(c), f["rot"]))
		out.append({ "clave": f["tipo"], "nombre": def.get("nombre", ""), "celdas": cells, "ambiente": amb,
				"radio": int(def.get("radio", DEFAULT_RADIUS)), "coleccion": col, "uid": f["uid"] })
	var adornos: Dictionary = wall_catalog.get("adornos", {})
	for key in walls:
		var id: String = walls[key]["adorno"]
		if id == "" or not adornos.has(id):
			continue
		var cells: Array = EdgeGrid.edge_cells(key).filter(func(c: Vector2i): return inside(c))
		var def: Dictionary = adornos[id]
		out.append({ "clave": "adorno:" + id, "nombre": def.get("nombre", ""), "celdas": cells,
				"ambiente": float(def.get("ambiente", 0)), "radio": int(def.get("radio", DEFAULT_RADIUS)),
				"coleccion": def.get("coleccion", ""), "uid": -1 })
	return out


## Delante de las puertas de los baños (la casilla de fuera de cada una).
func _wc_doors() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for room in rooms_of("aseos"):
		var r: Rect2i = room["rect"]
		for e in EdgeGrid.rect_border(r):
			if walls.has(e) and walls[e]["tipo"] == "puerta":
				for c in EdgeGrid.edge_cells(e):
					if not r.has_point(c):
						out.append(c)
	return out


## ¿Está la casilla dentro del local? (no en la calle)
func inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y


static func _cheb(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


## Ambiente de cada mesa: el general más lo de cerca (con caída por distancia y menos valor
## al repetir la misma pieza), más la coherencia de estilo, menos las molestias. El ambiente
## del local es la media de sus mesas.
func _compute_table_effects() -> void:
	var sources := _ambience_sources()
	var wc_doors := _wc_doors()
	var total := 0.0
	for t in tables:
		var by_key := {}
		var styles := {}
		var pieces := 0
		for s in sources:
			var d := 999
			for c in s["celdas"]:
				d = mini(d, _cheb(t.cell, c))
			var reach := falloff(d, int(s["radio"]))
			if s["uid"] == t.uid:
				reach = 1.0
			if reach <= 0.0:
				continue
			pieces += 1
			if s["coleccion"] != "":
				styles[s["coleccion"]] = int(styles.get(s["coleccion"], 0)) + 1
			if s["ambiente"] != 0.0:
				if not by_key.has(s["clave"]):
					by_key[s["clave"]] = []
				by_key[s["clave"]].append([float(s["ambiente"]) * reach, s["nombre"]])
		var near := 0.0
		var notes := []
		for key in by_key:
			var list: Array = by_key[key]
			list.sort_custom(func(a, b): return a[0] > b[0])
			var sum := 0.0
			for i in list.size():
				sum += list[i][0] * (REPEAT[i] if i < REPEAT.size() else 0.0)
			near += sum
			notes.append([list[0][1] if list.size() == 1 else "%s ×%d" % [list[0][1], list.size()], sum * NEAR_WEIGHT])
		# Coherencia: si casi todo lo de alrededor es de la misma colección, se nota.
		var bonus := 0.0
		t.style = ""
		if pieces >= 3 and not styles.is_empty():
			var best := ""
			for st in styles:
				if best == "" or styles[st] > styles[best]:
					best = st
			var share := float(styles[best]) / pieces
			if share >= 0.6:
				bonus = 8.0
			elif share >= 0.4:
				bonus = 4.0
			if share >= 0.4:
				t.style = best
				notes.append(["Estilo %s" % collections.get(best, {}).get("nombre", best).to_lower(), bonus])
			if styles.size() >= 4:
				bonus -= 4.0
				notes.append(["Mezcla de estilos", -4.0])
		var nuisance := 0.0
		for door in wc_doors:
			if _cheb(t.cell, door) <= 2:
				nuisance = NUISANCE_WC
				notes.append(["Junto a los baños", -NUISANCE_WC])
				break
		if pass_cell != NONE and _cheb(t.cell, pass_cell) <= 1:
			nuisance += NUISANCE_PASS
			notes.append(["Pegada al pase de cocina", -NUISANCE_PASS])
		notes.sort_custom(func(a, b): return absf(a[1]) > absf(b[1]))
		t.ambience_notes = notes
		t.ambience = clampf(ambiente_general + near * NEAR_WEIGHT + bonus - nuisance, 0.0, 100.0)
		total += t.ambience
	ambiente = total / tables.size() if not tables.is_empty() else ambiente_general


## Ambiente que tendría una mesa en `cell` (para enseñarlo al decorar): el de la mesa que haya
## ahí, o -1.
func table_ambience_at(cell: Vector2i) -> float:
	for t in tables:
		if t.cell == cell:
			return t.ambience
	return -1.0


# --- Habitaciones --------------------------------------------------------------------------

## El despacho de fábrica es una habitación más.
func _init_rooms() -> void:
	if not room_types.has("despacho"):
		return
	for zone in zones:
		if zone["nombre"] == "Despacho":
			rooms.append({ "id": _next_room_id, "tipo": "despacho", "rect": zone["rect"], "suelo_anterior": {} })
			_next_room_id += 1


## Una habitación dentro del comedor ocupa sus propias casillas. Se conserva
## el rectángulo original de la sala para recuperarlas al quitar el cuarto.
## La más pequeña gana también tras cargar una partida en otro orden.
func room_at(cell: Vector2i) -> Dictionary:
	var found := {}
	for r in rooms:
		var rect: Rect2i = r["rect"]
		if rect.has_point(cell) and (found.is_empty() or rect.get_area() < found.rect.get_area()):
			found = r
	return found


func room_has_insets(room: Dictionary) -> bool:
	if room.is_empty():
		return false
	var rect: Rect2i = room.rect
	for other in rooms:
		if rect != other.rect and rect.encloses(other.rect):
			return true
	return false


## Al cambiar el tamaño de un cuarto se libera su antigua superficie antes
## de medir la que quedaría. Ni siquiera varios cuartos juntos pueden
## consumir la última casilla de la sala.
func can_inset(outer: Dictionary, inner: Rect2i, skip_id := 0) -> bool:
	if outer.get("tipo", "") != RoomUsage.DEFAULT and not (outer.get("libre", false) and outer.get("tipo") in ["barra", "ropero"]):
		return false
	var rect: Rect2i = outer.rect
	if not inner.has_area() or rect == inner or not rect.encloses(inner):
		return false
	var remaining := rect.get_area() - inner.get_area()
	for other in rooms:
		if other.id == skip_id or other.rect == rect:
			continue
		# Los cuartos de una sala son independientes entre sí. Ninguno
		# puede englobar nuevos cuartos ni ampliarse sobre el vecino.
		if other.rect.encloses(rect) or other.rect.intersects(inner):
			return false
		if rect.encloses(other.rect):
			remaining -= other.rect.get_area()
	return remaining > 0


func room_contains(room: Dictionary, cell: Vector2i) -> bool:
	if room.is_empty() or not room.rect.has_point(cell):
		return false
	# Los planos aún sin registrar solo tienen rectángulo.
	return not room.has("id") or room_at(cell).get("id") == room.id


func room_cells(room: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if room.is_empty():
		return out
	var rect: Rect2i = room.rect
	var divided := room_has_insets(room)
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var c := Vector2i(x, y)
			if not divided or room_contains(room, c):
				out.append(c)
	return out


func room_area(room: Dictionary) -> int:
	if room.is_empty():
		return 0
	var rect: Rect2i = room.rect
	var area := rect.get_area()
	for other in rooms:
		if rect != other.rect and rect.encloses(other.rect):
			area -= other.rect.get_area()
	return area


## Las terrazas comparten con el comedor los asientos, el servicio y el acceso a otras salas.
func dining_at(cell: Vector2i) -> bool:
	var room := room_at(cell)
	var tipo: String = room.get("tipo", "comedor")
	return tipo == "comedor" or room_types.get(tipo, {}).get("mesas", false) \
			or (tipo in ["barra", "ropero"] and room.get("libre", false))


## El equipo de barra se puede colocar directamente donde se admiten clientes.
## Las barras de plantilla siguen teniendo su propio espacio de servicio.
func bar_cell(cell: Vector2i) -> bool:
	return _public_cell("barra_bar", cell)


func _public_cell(tipo: String, cell: Vector2i) -> bool:
	if not buildable.has(cell) or kitchen_buildable.has(cell):
		return false
	if not coverage.is_empty() and not LotPlan.in_use(self, cell):
		return false
	var room := room_at(cell)
	return room.get("tipo") != "cocina" and RoomUsage.accepts_public(self, tipo, room.get("tipo", ""), room.get("libre", false))


func rooms_of(tipo: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in rooms:
		if r["tipo"] == tipo:
			out.append(r)
	return out


static func rect_between(a: Vector2i, b: Vector2i) -> Rect2i:
	var top_left := Vector2i(mini(a.x, b.x), mini(a.y, b.y))
	return Rect2i(top_left, Vector2i(absi(a.x - b.x) + 1, absi(a.y - b.y) + 1))


## Muebles de este tipo que hay dentro de la habitación.
func furniture_in(room: Dictionary, tipo: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f in furniture:
		if (tipo == "" or f["tipo"] == tipo) and room_contains(room, f["celda"]):
			out.append(f)
	return out


## ¿Tiene la habitación todo lo que necesita para funcionar?
func room_ready(room: Dictionary) -> bool:
	for need in room_types.get(room["tipo"], {}).get("necesita", []):
		if not _has_any(room, need):
			return false
	return true


## Una necesidad puede cumplirse con varios muebles: «inodoro|cabina».
func _has_any(room: Dictionary, need: String) -> bool:
	if room["tipo"] == "barra" and need == "taburete" and not tables.is_empty():
		return true
	# El taburete puede estar pegado al mostrador por fuera de la marca de suelo.
	if room["tipo"] == "barra" and room.get("libre", false):
		for f in furniture_in(room):
			if RoomUsage.purpose(self, f["tipo"]) == "barra" and counter_seating.ready_at(f["celda"]):
				return true
	for tipo in need.split("|"):
		if furniture_in(room, tipo).any(func(f): return not f.get("auxiliar", false)):
			return true
	return false


## Nombre de una necesidad: «Inodoro o cabina individual».
func need_name(need: String) -> String:
	if need == "taburete":
		return "Taburete junto al mostrador o una mesa"
	var names: PackedStringArray = []
	for tipo in need.split("|"):
		var name: String = catalog.get(tipo, {}).get("nombre", tipo)
		names.append(name if names.is_empty() else name.to_lower())
	return " o ".join(names)


## Lo que le falta a la habitación (nombres de muebles), o [] si está completa.
func room_missing(room: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for need in room_types.get(room["tipo"], {}).get("necesita", []):
		if not _has_any(room, need):
			out.append(need_name(need))
	return out


## Los planos antiguos sin cubierta explícita siguen admitiendo el montaje
## por habitaciones. La terraza puede acondicionar su propio suelo exterior.
func surface_problem(tipo: String, c: Vector2i, closed := false) -> String:
	if coverage.is_empty() or not inside(c):
		return ""
	if tipo == "terraza" and not closed:
		return "Descubre esa parte del edificio con Patio interior antes de dibujar una terraza" if coverage.get(c) == LotPlan.BUILDING else ""
	if closed or room_types.get(tipo, {}).get("paredes", true):
		return "" if coverage.get(c) == LotPlan.BUILDING else "Esta habitación necesita techo. Cubre antes esa zona con Edificio"
	return "" if coverage.has(c) else "Dibuja primero un Edificio o una Terraza en esa zona del jardín"


## Marcar el suelo del comedor no ocupa la casilla de paso. Las habitaciones
## cerradas o de uso exclusivo sí deben dejar la recepción fuera.
func room_cell_problem(tipo: String, c: Vector2i, closed := false) -> String:
	var surface := surface_problem(tipo, c, closed)
	if surface != "":
		return surface
	if buildable.has(c):
		return ""
	if not inside(c):
		return "Dibuja dentro del local"
	var shared := not closed and tipo in ["comedor", "terraza", "barra"]
	if c == reception_cell:
		return "" if shared else "Deja la entrada fuera o dibuja una zona abierta"
	if _fixed_waiter_homes.has(c) or c == _fixed_manager_home:
		return "" if shared and tipo != "barra" else "Deja libre el puesto del personal"
	if c == _fixed_pass or c == kitchen_door:
		return "Deja libre el acceso a la cocina"
	if counter_cells.has(c) or _fixed_kitchen_buildable.has(c) or _fixed_cook_stations.has(c):
		return "Aquí está la cocina del local"
	return "Deja fuera las instalaciones fijas del local"


## Por qué no se puede crear una habitación de este tipo en este rectángulo ("" si se puede).
func room_problem(tipo: String, rect: Rect2i, libre := false, open_zone := false) -> String:
	if not room_types.has(tipo):
		return "Habitación desconocida"
	var minimum := 1 if libre else int(room_types[tipo]["minimo"])
	if rect.size.x * rect.size.y < minimum:
		return "Es muy pequeña: necesita al menos %d casillas" % minimum
	if rect.get_area() == 1 and rect.position == reception_cell:
		return "Amplía la zona. La entrada debe quedar libre para pasar"
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var problem := room_cell_problem(tipo, Vector2i(x, y), libre and not open_zone)
			if problem != "":
				return problem
	var inset := false
	for r in rooms:
		if r["rect"].intersects(rect):
			if r["rect"] == rect:
				return "Ya hay una zona aquí. Usa Reformar para cambiarla"
			if not can_inset(r, rect):
				return "Se solapa con otra habitación"
			inset = true
	var shared := tipo in RoomRemodel.DINING or (libre and tipo in ["barra", "ropero"])
	for f in furniture:
		var def: Dictionary = catalog.get(f["tipo"], {})
		var inside_room := rect.has_point(f["celda"])
		if RoomUsage.public_item(self, f["tipo"]):
			var crosses := def.has("uso") and rect.has_point(RoomReview.use_cell(self, f["tipo"], f["celda"], f["rot"])) != inside_room
			if (crosses and not shared) or (inside_room and not RoomUsage.accepts_public(self, f["tipo"], tipo, libre)):
				return "Mueve antes %s para dejar libre su puesto" % String(def["nombre"]).to_lower()
		if def.get("pase", false) and not shared \
				and rect.has_point(RoomReview.use_cell(self, f["tipo"], f["celda"], f["rot"])):
			return "El pase necesita espacio de recogida en la sala"
		if libre or inset:
			var fp := footprint(f["tipo"], f["celda"], f["rot"])
			for c in fp["solid"] + fp["seats"]:
				if rect.has_point(c) != inside_room:
					return "Mueve antes %s para que quepa entero" % String(catalog[f["tipo"]]["nombre"]).to_lower()
	for t in tables:
		if tipo != "comedor" and not room_types[tipo].get("mesas", false) and (rect.has_point(t.cell) or t.seats.any(func(c: Vector2i): return rect.has_point(c))):
			return "Hay mesas dentro: muévelas antes"
	if tipo == "cocina":
		for f in furniture:
			if catalog.get(f["tipo"], {}).get("techo", false) or f["tipo"] == "cafetera":
				continue
			if footprint(f["tipo"], f["celda"], f["rot"])["solid"].any(func(c: Vector2i): return rect.has_point(c)):
				return "Hay muebles dentro: en la cocina solo va el equipo de cocina"
	return ""


## `libre`: habitación sin tipo fijo, cuyo uso deciden sus muebles (RoomUsage).
func add_room(tipo: String, rect: Rect2i, libre: bool = false) -> int:
	var id := _next_room_id
	_next_room_id += 1
	var room := { "id": id, "tipo": tipo, "rect": rect, "suelo_anterior": {} }
	if libre:
		room["libre"] = true
	rooms.append(room)
	_rebuild()
	return id


## Quita la zona de la habitación (su equipo y sus paredes los gestiona RoomDemolition).
func remove_room(id: int) -> void:
	rooms = rooms.filter(func(r: Dictionary): return r["id"] != id)
	_rebuild()


## Casillas desde las que se usa cada mueble de equipo (delante del inodoro, del perchero...).
func use_cells(room_tipo: String = "") -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for f in furniture:
		var def: Dictionary = catalog.get(f["tipo"], {})
		if not def.has("uso") or def.has("objeto") or f.get("auxiliar", false):
			continue
		if room_tipo != "" and def.get("solo_en", "") != room_tipo:
			continue
		out.append(f["celda"] + rotate_cell(v2i(def["uso"]), f["rot"]))
	return out


## Casillas en las que se está al usar cada puesto de unos baños (ver Bathrooms.stalls).
func stall_cells(room: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for s in Bathrooms.stalls(self, room):
		out.append(s["celda"])
	return out


## Plazas disponibles en el plano para comer y beber en la barra.
func counter_seats() -> Array[Vector2i]:
	return counter_seating.seats


func counter_target(stool: Vector2i) -> Vector2i:
	return counter_seating.target_for(stool)


## Para esperar mesa se puede usar también un taburete apartado del mostrador.
func bar_stools() -> Array[Vector2i]:
	return counter_seating.waiting


## Casillas de uso de las habitaciones de este tipo que funcionan.
func working_use_cells(room_tipo: String) -> Array[Vector2i]:
	if room_tipo == "ropero":
		# El propio perchero presta servicio aunque no haya una zona dibujada.
		return use_cells("ropero")
	var out: Array[Vector2i] = []
	for room in rooms_of(room_tipo):
		if not room_ready(room):
			continue
		for f in furniture_in(room):
			var def: Dictionary = catalog.get(f["tipo"], {})
			if def.get("solo_en", "") == room_tipo and def.has("uso"):
				out.append(f["celda"] + rotate_cell(v2i(def["uso"]), f["rot"]))
	return out


## Puestos de servicio junto al mostrador, por orden de preferencia.
func bar_posts() -> Array[Vector2i]:
	return counter_seating.posts


## Línea de casillas entre dos toques (en horizontal o vertical, la dirección más larga).
static func line_between(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if absi(b.x - a.x) >= absi(b.y - a.y):
		for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
			out.append(Vector2i(x, a.y))
	else:
		for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
			out.append(Vector2i(a.x, y))
	return out


## Equipo básico para una habitación de este tipo y tamaño, colocado como se haría a mano:
## los inodoros y lavabos contra una pared mirando hacia dentro, la barra con el mostrador,
## el sitio del camarero y los taburetes en fila... Lista de {tipo, celda, rot}; con "uno"
## solo hace falta que se pueda poner el primero de los que lleven la misma etiqueta. `public`:
## para quién son unos baños ("mujeres", "hombres" o "todos").
func plan_equipment(tipo: String, rect: Rect2i, public: String = "") -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var x0 := rect.position.x
	var y0 := rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	match tipo:
		"aseos":
			items = Bathrooms.plan(self, rect, public)
		"ropero":
			# En una sola fila, el perchero mira hacia el otro lado de la fila: así quien deja
			# el abrigo se queda dentro del ropero.
			items.append({ "tipo": "perchero", "celda": Vector2i(x0, y0), "rot": 3 if h == 1 and w >= 2 else 0 })
			if w * h >= 6:
				items.append({ "tipo": "perchero", "celda": Vector2i(x0 + w - 1, y0), "rot": 0 })
		"barra":
			# Los taburetes, pegados al frente del mostrador; con fondo, el camarero trabaja
			# detrás y entra por el hueco del final (si el mostrador ocupara todo el ancho, se
			# quedaría encerrado).
			if h > w and w >= 2:
				# Más alta que ancha: el mostrador en columna, con el frente a la derecha.
				var counters := h - 1
				var counter_col := x0 + w - 2
				for i in counters:
					items.append({ "tipo": "barra_bar", "celda": Vector2i(counter_col, y0 + i), "rot": 3 })
				for i in mini(counters, 4):
					items.append({ "tipo": "taburete", "celda": Vector2i(counter_col + 1, y0 + i), "rot": 0 })
			else:
				var counters := maxi(1, w - 1)
				var counter_row := y0 + h - 2 if h >= 3 else y0
				for i in counters:
					items.append({ "tipo": "barra_bar", "celda": Vector2i(x0 + i, counter_row), "rot": 0 })
				if h >= 2:
					for i in mini(counters, 4):
						items.append({ "tipo": "taburete", "celda": Vector2i(x0 + i, counter_row + 1), "rot": 0 })
		"cocina":
			# El pase en el borde, con su lado de recoger hacia fuera (lo más cerca posible de
			# la entrada); el fogón al fondo, con el cocinero dentro; y la cafetera.
			var front := Vector2i(0, 1)
			var pases: Array[Dictionary] = []
			var stoves: Array[Dictionary] = []
			var coffee: Array[Dictionary] = []
			for y in range(y0, y0 + h):
				for x in range(x0, x0 + w):
					for rot in 4:
						var c := Vector2i(x, y)
						var u := c + rotate_cell(front, rot)
						if rect.has_point(u):
							stoves.append({ "tipo": "fogon", "celda": c, "rot": rot, "uno": "fogon", "d": -Vector2(c - reception_cell).length() })
							coffee.append({ "tipo": "cafetera", "celda": c, "rot": rot, "uno": "cafetera", "d": -Vector2(c - reception_cell).length() })
						elif LotPlan.in_use(self, u) and dining_at(u) and u != reception_cell:
							pases.append({ "tipo": "pase", "celda": c, "rot": rot, "uno": "pase", "d": Vector2(u - reception_cell).length() })
			for group in [pases, stoves, coffee]:
				group.sort_custom(func(a: Dictionary, b: Dictionary): return a["d"] < b["d"])
				for item in group:
					item.erase("d")
					items.append(item)
		"almacen":
			# Estanterías contra la pared más larga de la despensa (la del fondo o la izquierda).
			if h > w and w >= 2:
				for i in clampi(h - 1, 1, 3):
					items.append({ "tipo": "estanteria_despensa", "celda": Vector2i(x0, y0 + i), "rot": 3 })
			else:
				for i in clampi(w - 1, 1, 3) if h >= 2 else 1:
					items.append({ "tipo": "estanteria_despensa", "celda": Vector2i(x0 + i, y0), "rot": 0 })
		"despacho":
			# La silla (la casilla de uso) siempre dentro: si no, al levantar las paredes se
			# queda al otro lado. Mejor con la mesa de espaldas a una pared, y primero a la del
			# fondo (la pantalla mira a la cámara), luego a la de la izquierda.
			var desks: Array[Dictionary] = []
			for y in range(y0, y0 + h):
				for x in range(x0, x0 + w):
					for rot in [3, 2, 0, 1]:
						var c := Vector2i(x, y)
						var chair := c + rotate_cell(v2i(catalog.get("ordenador", {}).get("uso", [-1, 0])), rot)
						if not rect.has_point(chair):
							continue
						var against_wall := not rect.has_point(c - (chair - c))
						# sort_custom no respeta el orden de los empates: el sitio también cuenta.
						var rank := ([3, 2, 0, 1].find(rot) + (0 if against_wall else 10)) * 1000 + (y - y0) * w + (x - x0)
						desks.append({ "tipo": "ordenador", "celda": c, "rot": rot, "uno": "ordenador", "orden": rank })
			desks.sort_custom(func(a: Dictionary, b: Dictionary): return a["orden"] < b["orden"])
			for d in desks:
				d.erase("orden")
				items.append(d)
	return items
