class_name CounterSeating
extends RefCounted
## Las plazas de la barra se reparten entre grupos. El plano solo guarda qué
## taburetes tienen mostrador y cuáles están juntos. La reserva vive en el grupo.

var seats: Array[Vector2i] = []
var largest := 0
var _targets := {}
var _uids := {}
var _posts := {}
var _neighbors := {}


func rebuild(layout: RestaurantLayout) -> void:
	seats.clear()
	_targets.clear()
	_uids.clear()
	_posts.clear()
	_neighbors.clear()
	largest = 0
	if layout.stools.is_empty():
		return
	var posts := layout.bar_posts()
	for room in layout.rooms_of("barra"):
		if not layout.room_ready(room):
			continue
		var local := posts.filter(func(c: Vector2i): return room["rect"].has_point(c))
		if local.is_empty():
			continue
		var counters := layout.furniture_in(room, "barra_bar")
		var row: Array[Vector2i] = []
		for stool in layout.furniture_in(room, "taburete"):
			var seat: Vector2i = stool["celda"]
			var counter := _adjacent(layout, seat, counters)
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
