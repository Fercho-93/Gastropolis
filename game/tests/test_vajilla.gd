extends RefCounted


static func run(t) -> void:
	_table(t)
	_counter(t)
	_shortage(t)
	_appliance(t)
	_equipment(t)
	_interrupted_service(t)
	_clear_aisle(t)
	await _ui(t)


static func _start() -> Dictionary:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var start: Dictionary = data.sim_data("universitario", "pequeno")
	data.free()
	return start


static func _bar(t, start: Dictionary) -> RestaurantSim:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 71))
	sim.free_build = true
	sim.open_today = false
	t.check(sim.buy_furniture("barra_bar", Vector2i(3, 2), 0) == ""
			and sim.buy_furniture("taburete", Vector2i(3, 3), 0) == "", "Bar sin cocina para probar la vajilla")
	sim.set_manager_covering("todo")
	return sim


static func _table(t) -> void:
	var sim := RestaurantSim.new(t.load_data(), 720, 71)
	var v := sim.dishware
	var g: CustomerGroup = t._seated_group(sim, 31, 1, 0)
	var table := g.table
	g.dishes.assign(["agua_mineral", "aceitunas"])
	var w := sim.waiters()[0]
	sim.staff_ai.start_task(w, {"tipo": "servir", "grupo": g})
	t.check(v.in_use("vasos") == 1 and v.in_use("platos") == 1, "La bandeja aparta solo lo que va a servir")
	sim.staff_ai.end_task(w)
	t.check(v.clean("platos") == v.capacity("platos") and v.dirty("vasos") == 0, "Cancelar el viaje libera las piezas limpias")
	v.reserve(g)
	sim.customers.serve(g)
	v.deliver(g)
	t.check(v.in_use("vasos") == 1 and v.in_use("platos") == 1, "Servir una bandeja reservada no descuenta dos veces")
	v.next_round(g)
	t.check(v.in_use("vasos") == 1 and v.dirty("platos") == 1, "Al volver a pedir se retira el plato y se conserva la bebida sin terminar")
	sim.customers.leave(g)
	t.check(table.dirty and v.dirty("vasos") == 1 and v.next_wash().piezas.x == 0, "El vaso queda sucio sobre la mesa")
	sim.staff_ai.start_task(w, {"tipo": "recoger_mesa", "mesa": table})
	sim.staff_ai.finish(w)
	var wash := v.next_wash()
	t.check(not table.dirty and wash.piezas == Vector2i(1, 1), "Recoger la mesa lleva el vaso a la zona de lavado")
	sim.staff_ai.start_task(w, wash)
	t.check(v.washing("platos") == 1 and not v.can_start(wash), "No se puede cargar dos veces la misma cesta")
	sim.staff_ai.end_task(w)
	t.check(v.dirty("platos") == 1 and v.washing("platos") == 0, "Al interrumpir el lavado vuelven a la cola")
	v.close_day()
	t.check(v.clean("platos") == v.capacity("platos") and sim.day_stats.piezas_lavadas == 2, "El cierre recoge lo pendiente una sola vez")


static func _counter(t) -> void:
	var sim := _bar(t, _start())
	var v := sim.dishware
	sim.add_dish("aceitunas")
	sim.add_dish("agua_mineral")
	sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
	DebugActions.spawn_group(sim, 1)
	var eating := false
	var washing := false
	for step in 480:
		sim.update(0.25)
		eating = eating or (v.in_use("platos") == 1 and v.in_use("vasos") == 1)
		washing = washing or sim.manager.task.get("tipo", "") == "lavar"
		if sim.groups.is_empty() and sim.day_stats.piezas_lavadas == 2:
			break
	t.check(eating and washing and sim.day_stats.grupos_servidos == 1, "Una sola persona atiende, recoge y lava sin comprar máquinas")
	t.check(v.clean("vasos") == v.capacity("vasos") and v.clean("platos") == v.capacity("platos")
			and sim.day_stats.coste_lavado > 0.0, "Una tapa y un agua vuelven a dejar todo limpio y gastan suministros")


static func _shortage(t) -> void:
	var sim := _bar(t, _start())
	var v := sim.dishware
	for i in 6:
		var g := CustomerGroup.new()
		g.size = 4
		v.deliver(g, true)
		v.leave_bar(g)
	var waiting := CustomerGroup.new()
	waiting.dishes.assign(["agua_mineral"])
	waiting.dishes_ready = 1
	waiting.set_state(CustomerGroup.State.ESPERANDO_COMIDA)
	sim.groups.append(waiting)
	v.update(1.0)
	t.check(v.blocked() and not v.reserve(waiting) and v.clean("vasos") == 0
			and sim.day_stats.minutos_sin_vajilla == 1.0, "Falta un vaso y la comanda espera sin consumir otra unidad")
	v.collect_bar()
	var task := v.next_wash()
	t.check(task.prioridad < RestaurantSim.WAITER_PRIORITY.lavar and task.piezas.x == 6, "Con comandas pendientes se adelanta una tanda limitada")
	v.start(task)
	v.finish(task)
	v.update(1.0)
	t.check(not v.blocked() and v.reserve(waiting) and v.clean("vasos") == 5, "Tras el lavado la bandeja puede salir")
	var cash := sim.finances.money
	t.check(v.buy_pack("vasos") == "" and v.capacity("vasos") == 36 and v.clean("vasos") == 17
			and sim.finances.money == cash - 24.0, "Se compran doce vasos y el resto conserva su estado")
	sim.finances.money = 0.0
	t.check(v.buy_pack("platos") != "" and v.capacity("platos") == 24, "No se compra a crédito")


static func _appliance(t) -> void:
	var start := _start()
	var sim := _bar(t, start)
	var v := sim.dishware
	var problem := sim.buy_furniture("lavavasos", Vector2i(5, 2), 0)
	t.check(problem == "", "Lavavasos junto a la barra sin cocina · " + problem)
	if problem != "":
		return
	var g := CustomerGroup.new()
	g.dishes.assign(["agua_mineral", "aceitunas"])
	v.deliver(g)
	v.leave_bar(g)
	v.collect_bar()
	var task := v.next_wash()
	t.check(task.estacion.tipo == "lavavasos" and task.piezas == Vector2i(1, 0), "El lavavasos solo acepta cristalería")
	v.start(task)
	v.finish(task)
	v.update(0.5)
	t.check(v.washing("vasos") == 1 and v.next_wash().estacion.tipo == "manual"
			and sim.sell_problem(task.estacion.uid) != "", "La máquina sigue ocupada y se puede fregar el plato a mano")
	var state := SaveGame.from_bytes(SaveGame.to_bytes(SaveGame.serialize(sim, sim.minutes)))
	var restored := SaveGame.restore(start, state)
	restored.dishware.update(1.0)
	t.check(restored.dishware.washing("vasos") == 1 and restored.dishware.dirty("platos") == 1, "El guardado conserva la cola y el tiempo del ciclo")
	restored.dishware.update(0.6)
	restored.dishware.update(3.0)
	t.check(restored.dishware.clean("vasos") == 24 and restored.day_stats.piezas_lavadas == 1
			and is_equal_approx(restored.day_stats.coste_lavado, 0.12), "Tras cargar termina y se cobra el ciclo una sola vez")
	state.erase("vajilla")
	var old := SaveGame.restore(start, state)
	t.check(old.dishware.clean("vasos") == 24 and old.dishware.dirty("platos") == 0, "Las partidas antiguas reciben el juego inicial limpio")


static func _equipment(t) -> void:
	for id in ["fregadero", "lavavajillas", "lavavajillas_capota"]:
		var sim := _bar(t, _start())
		var problem: String = sim.plan_open_room(Rect2i(2, 4, 4, 4), true).problema
		if problem == "":
			problem = sim.buy_furniture(id, Vector2i(4, 6), 0)
		t.check(problem == "", "Instalar equipo de lavado · %s · %s" % [id, problem])
		if problem != "":
			continue
		var v := sim.dishware
		var g := CustomerGroup.new()
		g.dishes.assign(["agua_mineral", "aceitunas", "aceitunas"])
		v.deliver(g)
		v.next_round(g)
		var task := v.next_wash()
		t.check(task.estacion.tipo == id and task.piezas == Vector2i(1, 2), "El equipo admite una tanda mixta · " + id)
		v.start(task)
		v.finish(task)
		t.check((v.washing("platos") == 0) == (id == "fregadero"), "Solo el fregadero requiere atención durante todo el lavado · " + id)
		v.update(3.0)
		t.check(sim.day_stats.piezas_lavadas == 3 and v.clean("platos") == 24, "Fin de la tanda · " + id)


static func _interrupted_service(t) -> void:
	var start := _start()
	var sim := _bar(t, start)
	var v := sim.dishware
	var waiting := CustomerGroup.new()
	waiting.size = 2
	v.deliver(waiting, true)
	v.leave_bar(waiting)
	v.collect_bar()
	sim.order_manager_task(v.next_wash())
	var served := CustomerGroup.new()
	served.dishes.assign(["aceitunas"])
	v.deliver(served)
	var tray := CustomerGroup.new()
	tray.dishes.assign(["agua_mineral"])
	v.reserve(tray)
	var restored := SaveGame.restore(start, SaveGame.serialize(sim, sim.minutes)).dishware
	t.check(v.washing("vasos") == 2 and v.in_use("vasos") == 1 and v.in_use("platos") == 1, "Guardar no modifica el turno en curso")
	t.check(restored.dirty("vasos") == 2 and restored.dirty("platos") == 1 and restored.clean("vasos") == 22,
			"Al cargar se recoge lo servido y la cesta sin terminar. Solo la bandeja sin servir vuelve limpia")
	sim.stop_manager()
	t.check(v.washing("vasos") == 0 and v.dirty("vasos") == 2, "Detener al gestor libera la cesta y el puesto de lavado")


## Al ir a lavar, un camarero puede pedir paso al gestor libre. Si el hueco
## de destino estaba ocupado, antes el gestor se quedaba en medio para siempre.
static func _clear_aisle(t) -> void:
	var sim := RestaurantSim.new(t.load_data(), 720, 71)
	var m := Mover.new(Vector2i(6, 7))
	sim.manager.mover = m
	m.detour_to = Vector2i(7, 7)
	for step in 12:
		sim._update_manager_work(0.25)
	t.check(m.arrived() and m.last_cell == Vector2i(7, 7) and m.steps_walked == 1, "El gestor deja libre el pasillo tras esperar en una casilla temporal")
	m.detour_to = Vector2i(6, 7)
	sim.stop_manager()
	t.check(m.arrived(), "Al detenerse expresamente olvida el desvío")


static func _ui(t) -> void:
	await t.process_frame
	var game = t.root.get_node("Game")
	var old = game._sim
	var sim := _bar(t, _start())
	sim.add_dish("agua_mineral")
	game._sim = sim
	var screen := ComputerScreen.new()
	screen.size = Vector2(1100, 620)
	screen.theme = load("res://ui/theme/game_theme.tres")
	t.root.add_child(screen)
	for bar in [true, false]:
		screen.open("cocina", bar)
		await t.process_frame
		var buttons := screen.find_children("*", "Button", true, false).filter(func(b): return b.text == "Comprar 12 · 24 €")
		t.check(buttons.size() == 1, "Se puede ampliar la cristalería en Cocina y en Vitrina")
		if not buttons.is_empty():
			var total := sim.dishware.capacity("vasos")
			buttons.front().pressed.emit()
			t.check(sim.dishware.capacity("vasos") == total + 12, "Un toque compra un solo lote")
	screen.queue_free()
	await t.process_frame
	game._sim = old
