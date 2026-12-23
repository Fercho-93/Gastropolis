class_name Dishware
extends RefCounted
## Las cantidades se mueven en pares (vasos y tazas, platos y cuencos).
## Separar el material de una bandeja antes de salir evita que dos camareros
## prometan el mismo vaso. La suciedad de una mesa y su vajilla son distintas.

const MANUAL := -1
const SIDES := [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT]

var sim: RestaurantSim
var cfg: Dictionary
var _owned := Vector2i.ZERO
var _clean := Vector2i.ZERO
var _trays := {}       # Grupo -> piezas reservadas por su camarero.
var _served := {}      # Grupo -> piezas en la mesa y entrega de la ronda actual.
var _tables := {}      # UID de la mesa -> piezas pendientes de recoger.
var _bar := Vector2i.ZERO
var _queue := Vector2i.ZERO
var _loading := {}     # UID de equipo -> tarea de la persona que lava o carga.
var _running := {}     # UID de equipo -> ciclo automático sin operario.
var _stations: Array[Dictionary] = []
var _blocked := false
var _short := Vector2i.ZERO
var inaccessible: Array[String] = []


func _init(restaurant: RestaurantSim, settings: Dictionary) -> void:
	sim = restaurant
	cfg = settings
	if not cfg.is_empty():
		_owned = Vector2i(cfg["vasos"]["inicio"], cfg["platos"]["inicio"])
		_clean = _owned
		sim.layout_changed.connect(reset_layout)


static func _axis(kind: String) -> int:
	return 0 if kind == "vasos" else 1


func capacity(kind: String) -> int:
	return _owned[_axis(kind)]


func clean(kind: String) -> int:
	return _clean[_axis(kind)]


func dirty(kind: String) -> int:
	var total := _queue + _bar
	for pieces in _tables.values():
		total += pieces
	return total[_axis(kind)]


func washing(kind: String) -> int:
	var total := Vector2i.ZERO
	for order in _loading.values():
		total += order["piezas"]
	for cycle in _running.values():
		total += cycle["piezas"]
	return total[_axis(kind)]


func in_use(kind: String) -> int:
	return capacity(kind) - clean(kind) - dirty(kind) - washing(kind)


func buy_pack(kind: String) -> String:
	var pack: Dictionary = cfg[kind]
	var cost := float(pack["precio"])
	if sim.finances.money < cost:
		return "No hay saldo para comprar el lote"
	sim.finances.spend("suministros", cost)
	var axis := _axis(kind)
	_owned[axis] += int(pack["lote"])
	_clean[axis] += int(pack["lote"])
	return ""


func _needed(g: CustomerGroup, toast: bool) -> Vector2i:
	# Una misma comanda puede volver al pase. No sale otra vajilla hasta
	# que se toma una ronda nueva o se abandona la barra de espera.
	if _served.has(g) and _served[g].entregada:
		return Vector2i.ZERO
	if toast:
		return Vector2i(g.size, 0)
	var n := Vector2i.ZERO
	for id in g.dishes:
		if sim.customers.orders.poured(id):
			n.x += 1
		else:
			n.y += 1
	return n


func can_serve(g: CustomerGroup, toast := false) -> bool:
	if cfg.is_empty() or _trays.has(g):
		return true
	var need := _needed(g, toast)
	return need.x <= _clean.x and need.y <= _clean.y


func reserve(g: CustomerGroup, toast := false) -> bool:
	if cfg.is_empty() or _trays.has(g):
		return true
	if not can_serve(g, toast):
		return false
	var n := _needed(g, toast)
	_clean -= n
	_trays[g] = n
	return true


func deliver(g: CustomerGroup, toast := false) -> bool:
	if cfg.is_empty():
		return true
	if not reserve(g, toast):
		return false
	var previous: Vector2i = _served[g].piezas if _served.has(g) else Vector2i.ZERO
	_served[g] = { "piezas": previous + _trays[g], "entregada": true }
	_trays.erase(g)
	return true


func cancel_tray(g: CustomerGroup, dropped := false) -> void:
	if _trays.has(g):
		var n: Vector2i = _trays[g]
		if dropped and n.y > 0:
			n.y -= 1
			_queue.y += 1
		_clean += n
		_trays.erase(g)


## Al tomar la siguiente ronda se retiran los platos y las copas ya vacías.
func next_round(g: CustomerGroup) -> void:
	if not _served.has(g):
		return
	var at_table: Vector2i = _served[g].piezas
	var drinks := 0
	for mind in g.minds:
		if mind.drink_left > 0.0:
			drinks += 1
	var keep := Vector2i(mini(drinks, at_table.x), 0)
	_queue += at_table - keep
	_served[g] = { "piezas": keep, "entregada": false }


func leave_bar(g: CustomerGroup) -> void:
	if _served.has(g):
		_bar += _served[g].piezas
		_served.erase(g)


func leave(g: CustomerGroup) -> void:
	cancel_tray(g)
	if not _served.has(g):
		return
	if g.table == null or g.table.counter or g.at_bar:
		leave_bar(g)
	else:
		_tables[g.table.uid] = _served[g].piezas
		_served.erase(g)


func collect_table(uid: int) -> void:
	if _tables.has(uid):
		_queue += _tables[uid]
		_tables.erase(uid)


func collect_bar() -> void:
	_queue += _bar
	_bar = Vector2i.ZERO


func bar_waiting() -> bool:
	return _bar != Vector2i.ZERO


func blocked() -> bool:
	return _blocked


func update(dt: float) -> void:
	if cfg.is_empty():
		return
	for uid in _running.keys():
		var cycle: Dictionary = _running[uid]
		cycle["resta"] -= dt
		if cycle["resta"] <= 0.0:
			_done(cycle["piezas"], cycle["coste"])
			_running.erase(uid)
	var waiting := Vector2i.ZERO
	for g in sim.groups:
		if g.waiter != null:
			continue
		if g.is_food_ready():
			waiting = waiting.max(_needed(g, false) - _clean)
		elif g.at_bar and not g.bar_paid and g.state == CustomerGroup.State.EN_COLA and sim._seated_at_bar(g):
			waiting = waiting.max(_needed(g, true) - _clean)
	_short = waiting
	if waiting != Vector2i.ZERO:
		sim.day_stats["minutos_sin_vajilla"] += dt
		if not _blocked:
			var piece := "vasos" if waiting.x > 0 else "platos"
			sim.announcement.emit("Faltan %s limpios para servir" % piece, sim.layout.reception_cell)
	_blocked = waiting != Vector2i.ZERO


func reset_layout() -> void:
	_stations.clear()
	inaccessible.clear()
	# Si se vende una mesa sucia o se desmonta la barra se recoge el menaje.
	for uid in _tables.keys():
		if sim.layout.table_for(uid) == null:
			collect_table(uid)
	if sim.layout.bar_posts().is_empty():
		collect_bar()


## Los fregaderos y lavavajillas de partidas antiguas no reservaban casilla
## delantera. Solo se puede trabajar en ellos desde una cara accesible.
func _spot(f: Dictionary) -> Vector2i:
	var layout := sim.layout
	var at: Vector2i = f["celda"]
	var sides := [Vector2i.DOWN] if layout.catalog[f.tipo].has("uso") else SIDES
	for side in sides:
		var c := at + RestaurantLayout.rotate_cell(side, f["rot"])
		if layout.wall_between(at, c) or layout.cook_stations.has(c):
			continue
		if layout.reachable_floor(c):
			return c
	return RestaurantLayout.NONE


func stations() -> Array[Dictionary]:
	if not _stations.is_empty() or cfg.is_empty():
		return _stations
	var layout := sim.layout
	var equipment: Dictionary = cfg["equipos"]
	for f in layout.furniture:
		var id: String = f["tipo"]
		if not equipment.has(id):
			continue
		var spot := _spot(f)
		var name: String = layout.catalog[id]["nombre"]
		if spot == RestaurantLayout.NONE:
			inaccessible.append(name)
			continue
		_stations.append({ "uid": f["uid"], "tipo": id, "sitio": spot, "nombre": name })
	# Un bar pequeño ya cuenta con un seno para lavar junto a la barra.
	# En un restaurante básico se utiliza el espacio junto al pase.
	var hand := layout.pass_cell
	if not layout.bar_posts().is_empty():
		hand = layout.bar_posts()[0]
	if hand == RestaurantLayout.NONE:
		hand = layout.reception_cell
	_stations.append({ "uid": MANUAL, "tipo": "manual", "sitio": hand, "nombre": "Lavado a mano" })
	return _stations


func busy(uid: int) -> bool:
	return _running.has(uid) or _loading.has(uid)


func status(station: Dictionary) -> String:
	var uid: int = station.uid
	if _running.has(uid):
		return ("Quedan %.1f min" % _running[uid]["resta"]).replace(".", ",")
	if _loading.has(uid):
		return "En uso"
	return "Disponible"


## Se da preferencia al tipo que retiene las comandas, reservando el
## lavavasos para cristalería. Cada cesta se aparta al asignarla.
func next_wash() -> Dictionary:
	if _queue == Vector2i.ZERO:
		return {}
	var best := {}
	var best_time := INF
	for station in stations():
		if busy(station.uid):
			continue
		var spec: Dictionary = cfg["equipos"][station.tipo]
		var pieces := _load(spec)
		var count := pieces.x + pieces.y
		if count == 0:
			continue
		var work := float(spec["carga"]) if spec.has("ciclo") else float(spec["por_pieza"]) * count
		# La máquina libera a la persona para que vuelva a atender las mesas.
		var per_piece := work / count
		if spec.get("solo_vasos", false) and _short.y == 0:
			per_piece = 0.0
		if _short.y > 0 and pieces.y == 0 and _queue.y > 0:
			continue
		if per_piece < best_time:
			best_time = per_piece
			best = { "tipo": "lavar", "edad": 0.0, "estacion": station, "piezas": pieces, "trabajo": work,
					"prioridad": 0.5 if _blocked else RestaurantSim.WAITER_PRIORITY["lavar"] }
	return best


func _load(spec: Dictionary) -> Vector2i:
	var size := int(spec["cesta"])
	if spec.get("solo_vasos", false):
		return Vector2i(mini(size, _queue.x), 0)
	if _short.x > _short.y:
		var glasses := mini(_queue.x, size)
		return Vector2i(glasses, mini(_queue.y, size - glasses))
	var plates := mini(_queue.y, size)
	return Vector2i(mini(_queue.x, size - plates), plates)


func can_start(task: Dictionary) -> bool:
	var n: Vector2i = task["piezas"]
	return not busy(task.estacion.uid) and _queue.x >= n.x and _queue.y >= n.y and stations().has(task.estacion)


func start(task: Dictionary) -> void:
	_queue -= task["piezas"]
	_loading[task.estacion.uid] = task


func cancel(task: Dictionary) -> void:
	if _loading.erase(task.estacion.uid):
		_queue += task["piezas"]


func finish(task: Dictionary) -> void:
	var station: Dictionary = task["estacion"]
	if not _loading.erase(station.uid):
		return
	var spec: Dictionary = cfg["equipos"][station.tipo]
	var pieces: Vector2i = task["piezas"]
	if spec.has("ciclo"):
		_running[station.uid] = { "piezas": pieces, "resta": float(spec["ciclo"]), "coste": float(spec["euros_ciclo"]) }
	else:
		_done(pieces, (pieces.x + pieces.y) * float(spec["euros_pieza"]))


func _done(pieces: Vector2i, cost: float) -> void:
	_clean += pieces
	sim.finances.spend("suministros", cost)
	sim.day_stats["piezas_lavadas"] += pieces.x + pieces.y
	sim.day_stats["coste_lavado"] += cost


## La limpieza nocturna se ocupa de lo pendiente. Una cesta en marcha
## continúa su ciclo y quienes siguen comiendo conservan sus platos.
func close_day() -> void:
	for uid in _tables.keys():
		collect_table(uid)
	collect_bar()
	if _queue != Vector2i.ZERO:
		_done(_queue, (_queue.x + _queue.y) * float(cfg["equipos"]["manual"]["euros_pieza"]))
		_queue = Vector2i.ZERO


func serialize() -> Dictionary:
	# Los grupos no se guardan. Recogemos su vajilla y las cestas a medio
	# cargar en la copia, sin modificar la jornada que sigue en pantalla.
	var pending := _queue
	for service in _served.values():
		pending += service.piezas
	for task in _loading.values():
		pending += task["piezas"]
	return { "total": _owned, "pendiente": pending, "mesas": _tables.duplicate(),
			"barra": _bar, "ciclos": _running.duplicate(true) }


func restore(state: Dictionary) -> void:
	if state.is_empty():
		return
	_owned = state["total"]
	_queue = state["pendiente"]
	_tables = state["mesas"].duplicate()
	_bar = state["barra"]
	_running = state["ciclos"].duplicate(true)
	reset_layout()
	_clean = _owned - Vector2i(dirty("vasos") + washing("vasos"), dirty("platos") + washing("platos"))
