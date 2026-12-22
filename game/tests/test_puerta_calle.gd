extends RefCounted
## La puerta de la calle: la cola espera a un lado y nadie da la vuelta al local por no
## esperar un momento, así que quien ha pagado se va sin atascos.


static func run(t) -> void:
	_queue_beside(t)
	_fixed_plans(t)
	_short_wait(t)
	_nobody_stuck(t)


## Con cualquier altura de local y la puerta en cualquier fila, la cola no tapa la puerta.
static func _queue_beside(t) -> void:
	var wrong: Array[String] = []
	for h in range(LocalFactory.MIN_HEIGHT, 21):
		for door in range(1, h - 1):
			var plan := LocalFactory.build(12, h, door)
			var cells := {}
			for c in plan["cola"]:
				if int(c[1]) == door or int(c[1]) < 0 or int(c[1]) >= h:
					wrong.append("alto %d, puerta %d: %s" % [h, door, c])
				cells[c] = true
			if cells.size() != LocalFactory.QUEUE:
				wrong.append("alto %d, puerta %d: %d sitios" % [h, door, cells.size()])
	t.check(wrong.is_empty(), "la cola espera al lado de la puerta, en la acera y sin repetir sitio: %s" % str(wrong.slice(0, 3)))
	t.check(LocalFactory.queue_beside(8, 10)[0] == [-1, 7], "con sitio, sube por la acera desde la puerta")
	t.check(LocalFactory.queue_beside(1, 10)[0] == [-1, 2], "con la puerta arriba, baja")


static func _fixed_plans(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var ready_made := RestaurantSim.new(data.sim_data(""), 11 * 60, 1).layout
	data.free()
	var old := RestaurantSim.new(t.load_data(), 11 * 60, 1).layout
	for layout: RestaurantLayout in [ready_made, old]:
		t.check(layout.queue_cells.all(func(c: Vector2i): return not layout.door_rows.has(c.y)), "en el restaurante montado de %s la cola tampoco tapa la entrada" % layout.size)


## A dos pasos de la salida, si alguien se cruza, se espera; el rodeo largo es para cuando el
## otro lleva un rato sin moverse.
static func _short_wait(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim := RestaurantSim.new(data.sim_data(""), 11 * 60, 1)
	data.free()
	var layout := sim.layout
	sim.staff.clear()
	# Un pasillo: la fila de abajo, entre la pared y las mesas.
	var from := Vector2i(6, 12)
	var ahead := Vector2i(5, 12)
	sim.manager.mover = Mover.new(ahead)
	var m := Mover.new(from)
	m.go_to(layout, layout.spawn_cell)
	t.check(not m.path.is_empty() and m.path[0] == ahead, "sale por la fila de abajo")
	var others := sim.cells_taken_by_others("g1")
	var extra := layout.find_path(from, m.goal, others).size() - layout.find_path(from, m.goal).size()
	t.check(extra > RestaurantSim.MAX_DETOUR, "rodear a quien está delante es dar la vuelta al comedor (%d casillas más)" % extra)
	t.check(not sim._detour_is_sensible(m, "g1", m.goal, others), "si acaba de pararse, espera")
	m.wait_time = RestaurantSim.LONG_DETOUR_AFTER
	t.check(sim._detour_is_sensible(m, "g1", m.goal, others), "si el otro no se mueve, acaba dando la vuelta")
	m.path.clear()
	m.wait_time = 0.0
	t.check(not sim._detour_is_sensible(m, "g1", m.goal, others), "tras ceder el paso tampoco da la vuelta")


## Un día entero con el local lleno: antes había grupos que tardaban casi dos horas en salir.
static func _nobody_stuck(t) -> void:
	for seed_value in [3, 7]:
		var sim: RestaurantSim = t._equipped_local(true, seed_value)
		var slowest := 0.0
		var left := {}
		while sim.minutes < 24 * 60:
			sim.update(0.25)
			for g in sim.groups:
				if g.state == CustomerGroup.State.SALIENDO:
					slowest = maxf(slowest, g.state_time)
					left[g.id] = true
		t.check(left.size() > 15, "pasa gente por el local (%d grupos)" % left.size())
		t.check(slowest < 30.0, "nadie tarda en salir por la puerta (el que más, %d min)" % int(slowest))
