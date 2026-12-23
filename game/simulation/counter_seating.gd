class_name CounterSeating
extends RefCounted
## El equipo de barra funciona tanto en una barra de plantilla como en la sala.
## Solo se deducen las plazas y los puestos. La reserva vive en el grupo.

class Area:
	var counters: Array[Dictionary] = []
	var stools: Array[Vector2i] = []
	var posts: Array[Vector2i] = []
	var serves_tables := false

	func ready() -> bool:
		return not counters.is_empty() and (serves_tables or not stools.is_empty())


var areas: Array[Area] = []
var _area_at := {}
var waiting: Array[Vector2i] = []
var posts: Array[Vector2i] = []

var seats: Array[Vector2i] = []
var largest := 0
var _targets := {}
var _uids := {}
var _posts := {}
var _neighbors := {}


## Antes de asignar los puestos de cocina, agrupa las piezas que comparten
## espacio. No se crea ninguna habitación ni se modifica el suelo del local.
func collect(layout: RestaurantLayout) -> void:
	areas.clear()
	_area_at.clear()
	# Las mesas todavía se están reconstruyendo. Cuenta los muebles del plano
	# propuesto, también durante el arrastre y al recuperar una partida.
	var has_tables := false
	for f in layout.furniture:
		var def: Dictionary = layout.catalog.get(f["tipo"], {})
		if def.get("tipo") == "mesa":
			has_tables = true
		if def.get("solo_en", "") != "barra":
			continue
		var cell: Vector2i = f["celda"]
		if not _area_at.has(cell):
			_map_area(layout, cell)
		var area: Area = _area_at[cell]
		if f["tipo"] == "barra_bar":
			area.counters.append(f)
		elif f["tipo"] == "taburete":
			area.stools.append(cell)
	for area in areas:
		area.serves_tables = has_tables


## Los muros y puertas separan salas aunque el jugador las haya levantado
## a mano. Una marca de suelo abierta no corta una fila de taburetes.
func _map_area(layout: RestaurantLayout, start: Vector2i) -> void:
	var area := Area.new()
	areas.append(area)
	var room := layout.room_at(start)
	var dedicated: bool = room.get("tipo") == "barra" and not room.get("libre", false)
	var pending: Array[Vector2i] = [start]
	_area_at[start] = area
	var i := 0
	while i < pending.size():
		var c := pending[i]
		i += 1
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next := c + d
			if _area_at.has(next) or layout.walls.has(c + next) or not layout.bar_cell(next):
				continue
			if not (room["rect"].has_point(next) if dedicated else layout.dining_at(next)):
				continue
			_area_at[next] = area
			pending.append(next)


func ready_at(cell: Vector2i) -> bool:
	return _area_at.has(cell) and _area_at[cell].ready()


## Se puede preparar género antes de haber colocado el primer asiento.
func has_counter_at(cell: Vector2i) -> bool:
	return _area_at.has(cell) and not _area_at[cell].counters.is_empty()


func posts_at(cell: Vector2i) -> Array[Vector2i]:
	var area: Area = _area_at.get(cell)
	return area.posts if area != null else []


## Solo se buscan puestos junto a un tramo, dentro del local y sin pared
## de por medio. Se prefieren los de detrás, alejados de los taburetes.
func _find_posts(layout: RestaurantLayout) -> void:
	posts.clear()
	waiting.clear()
	var score := {}
	for area in areas:
		if not area.ready():
			continue
		waiting.append_array(area.stools)
		for counter in area.counters:
			var at: Vector2i = counter["celda"]
			for x in range(at.x - 1, at.x + 2):
				for y in range(at.y - 1, at.y + 2):
					var c := Vector2i(x, y)
					if _area_at.get(c) != area or not layout.can_stand(c) or layout.astar.wall_near(at, c) \
							or layout._bar_stations.has(c):
						continue
					if not score.has(c):
						posts.append(c)
						score[c] = 0
						for stool in area.stools:
							if stool.distance_squared_to(c) <= 2:
								score[c] += 3
					if at.distance_squared_to(c) == 1:
						score[c] -= 2
	posts.sort_custom(func(a: Vector2i, b: Vector2i):
		return a < b if score[a] == score[b] else score[a] < score[b])
	for c in posts:
		_area_at[c].posts.append(c)


func rebuild(layout: RestaurantLayout) -> void:
	seats.clear()
	_targets.clear()
	_uids.clear()
	_posts.clear()
	_neighbors.clear()
	largest = 0
	_find_posts(layout)
	for area in areas:
		var local := area.posts
		if local.is_empty():
			continue
		var row: Array[Vector2i] = []
		for seat in area.stools:
			var counter := _adjacent(layout, seat, area.counters)
			if counter.is_empty():
				continue
			var target: Vector2i = counter["celda"]
			_targets[seat] = target
			_uids[seat] = counter["uid"]
			# bar_posts ya ordena los empates dando preferencia a la parte
			# de atrás del mostrador, lejos de los clientes.
			var post: Vector2i = local[0]
			for c in local:
				if c.distance_squared_to(target) < post.distance_squared_to(target):
					post = c
			_posts[seat] = post
			_neighbors[seat] = []
			for other in row:
				var next := target_for(other)
				if target == next or (target.distance_squared_to(next) == 1 and not layout.wall_between(target, next) \
						and seat.distance_squared_to(other) == 1 and not layout.wall_between(seat, other)):
					_neighbors[seat].append(other)
					_neighbors[other].append(seat)
			row.append(seat)
		seats.append_array(row)
	seats.sort()
	var counted := {}
	for seat in seats:
		if not counted.has(seat):
			largest = maxi(largest, _together(seat, seats.size(), counted).size())


## El lado del cliente tiene prioridad en una esquina con dos mostradores.
func _adjacent(layout: RestaurantLayout, seat: Vector2i, counters: Array) -> Dictionary:
	var best := {}
	for counter in counters:
		var cell: Vector2i = counter["celda"]
		if seat.distance_squared_to(cell) != 1 or layout.wall_between(cell, seat):
			continue
		if seat == cell + RestaurantLayout.rotate_cell(Vector2i.DOWN, counter["rot"]):
			return counter
		best = counter
	return best


func target_for(seat: Vector2i) -> Vector2i:
	return _targets.get(seat, RestaurantLayout.NONE)


## Recorre un tramo de plazas libres sin saltar por encima de otra reserva.
func _together(start: Vector2i, count: int, seen: Dictionary) -> Array[Vector2i]:
	var found: Array[Vector2i] = [start]
	seen[start] = true
	var i := 0
	while i < found.size() and found.size() < count:
		for next in _neighbors[found[i]]:
			if seen.has(next):
				continue
			seen[next] = true
			found.append(next)
			if found.size() == count:
				break
		i += 1
	return found


## Una reserva usa el mismo servicio de comandas que una mesa, pero no es un
## mueble del plano. Dos grupos distintos pueden compartir una fila de barra.
func find_place(sim: RestaurantSim, g: CustomerGroup) -> RestaurantLayout.Table:
	if g.size > largest or sim.bar_dirty >= RestaurantSim.BAR_MAX_DIRT:
		return null
	var taken := sim.customers.reserved_use_cells()
	for c in sim.cells_taken_by_others("g%d" % g.id):
		taken[c] = true
	for seat in seats:
		if taken.has(seat):
			continue
		var picked := _together(seat, g.size, taken)
		if picked.size() < g.size:
			continue
		var place := RestaurantLayout.Table.new()
		place.counter = true
		place.seats = picked
		for c in picked:
			place.counter_cells.append(target_for(c))
		place.cell = place.counter_cells[0]
		place.uid = _uids[seat]
		place.service_cell = _posts[seat]
		place.ambience = sim.layout.ambiente
		place.comfort = float(sim.layout.catalog["taburete"].get("comodidad", 50))
		return place
	return null
