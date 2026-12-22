extends RefCounted
## La forma de servir depende de la carta y del local. Se comprueba también el
## recorrido completo de una bandeja desde la barra hasta una mesa alta.


static func run(t) -> void:
	_scenario(t)
	_bar_visit(t, "sala")
	_bar_visit(t, "barra")
	_drinks(t)
	_hot_tapas(t)


static func _scenario(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var start: Dictionary = data.sim_data("alternativo", "mediano")
	var sim := RestaurantSim.new(start, 11.5 * 60, 53)
	var problem := DebugActions.tapas_bar(sim)
	for i in 30 * 4:
		sim.update(0.25)
	t.check(problem == "" and sim.layout.accessibility_problem() == "", "Bar de tapas con terraza accesible (%s)" % problem)
	t.check(RoomReview.pending(sim).is_empty() and not sim.free_build, "El bar de pruebas queda listo para jugar")
	t.check(sim.cooks().is_empty() and sim.bar_open() and sim.is_open_for_new_customers(), "El bar de pruebas abre sin cocina")
	t.check(sim.dishes_without_stock().is_empty() and sim.customers.orders.bar_service(), "La carta tiene género y sale de la barra")
	var again := SaveGame.restore(start, SaveGame.serialize(sim, sim.minutes))
	t.check(again.is_open_for_new_customers() and again.layout.rooms_of("galeria").size() == 1
			and again.layout.rooms_of("terraza").size() == 3, "Se conserva el bar con sus terrazas al cargar")
	data.free()
	# Dos empleados de sala tienen que poder servir a la vez que el de barra
	# ocupa su puesto. Antes los tres intentaban estar en la misma casilla.
	for size in [2, 4, 2]:
		DebugActions.spawn_group(sim, size)
	for i in 90 * 4:
		sim.update(0.25)
	t.check(sim.day_stats["grupos_servidos"] >= 3 and sim.finances.income.get("ventas", 0.0) > 0.0,
			"Las bandejas salen aunque haya un empleado tras el mostrador")


static func _bar_visit(t, role: String) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim: RestaurantSim = t.built(RestaurantSim.new(data.sim_data("universitario", "pequeno"), 13 * 60, 184))
	data.free()
	sim.free_build = true
	t.check(RoomPresets.place(sim, "barra", Vector2i(1, 0)) == "", "Bar sin cocina con mostrador y taburetes")
	t.check(RoomPresets.place(sim, "despensa", Vector2i(9, 0)) == "", "El bar tiene despensa")
	t.check(not sim.is_open_for_new_customers(), "Sin carta no abre el bar")
	sim.add_dish("pincho_queso")
	sim.add_dish("agua_mineral")
	t.check(not sim.is_open_for_new_customers(), "Los taburetes de espera no sustituyen a las mesas")
	t.check(sim.buy_furniture("mesa_alta_2", Vector2i(4, 6), 0) == "", "Cabe una mesa alta frente a la barra")
	t.check(not sim.layout.kitchen_works() and sim.is_open_for_new_customers(), "Con tapas frías y bebida se abre sin cocina")
	sim.add_dish("patatas_bravas")
	t.check(not sim.is_open_for_new_customers(), "La carta de tapas calientes necesita cocina")
	sim.remove_dish("patatas_bravas")
	sim.add_dish("ensalada_mixta")
	t.check(not sim.is_open_for_new_customers() and not sim.can_cook("ensalada_mixta"), "Los principales se preparan en la cocina, incluso los fríos")
	sim.remove_dish("ensalada_mixta")
	t.check(sim.is_open_for_new_customers(), "Al volver a una carta de bar se puede abrir de nuevo")
	sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
	var bread := sim.inventory.amount("pan")
	var water := sim.inventory.amount("agua")
	t.check(sim.hire(0) == "", "Se contrata una persona para el bar")
	var waiter: StaffMember = sim.staff[0]
	if role == "barra":
		t.check(sim.set_role(waiter, role) == "", "Solo hay personal de barra")
	sim.assign_homes(true)
	sim.open_today = false  # Una sola visita, sin nuevas llegadas.
	sim._add_group(2, [])
	var group := sim.groups[0]
	var counter := sim.layout.furniture_in(sim.layout.rooms_of("barra")[0], "barra_bar")[0]
	t.check(sim.sell_problem(counter["uid"]) != "", "Durante la visita no se puede retirar el mostrador")
	var picked := false
	var seated := false
	var queued := false
	for i in 1200:
		sim.update(0.1)
		if waiter.task.get("fase", "") == "recoger" and waiter.mover.last_cell in sim.layout.bar_posts():
			picked = true
		seated = seated or group.at_table()
		queued = queued or not sim.kitchen_queue.is_empty()
		if sim.groups.is_empty():
			break
	t.check(seated and picked and not queued, "%s atiende la mesa desde la barra sin fogones" % role)
	t.check(sim.groups.is_empty() and not group.left_angry and sim.day_stats["clientes_servidos"] == 2,
			"Los dos clientes pagan y se marchan (%s, %s)" % [role, group.leave_reason])
	t.check(is_equal_approx(sim.inventory.amount("pan"), bread - 0.5) and is_equal_approx(sim.inventory.amount("agua"), water - 2.0),
			"Dos pinchos y dos aguas salen de la despensa")
	var expected := 2.0 * (float(sim.menu["pincho_queso"]) + float(sim.menu["agua_mineral"]))
	t.check(is_equal_approx(sim.finances.income.get("ventas", 0.0), expected), "Se cobra una vez cada consumición")
	t.check(sim.sell_problem(counter["uid"]) == "", "Con el bar vacío se puede retirar el mostrador")


static func _drinks(t) -> void:
	for id in ["cafe", "refresco", "pan_aceite"]:
		var sim := RestaurantSim.new(t.load_data(), 13 * 60, 47)
		sim.menu.clear()
		sim.add_dish(id)
		sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
		var g: CustomerGroup = t._seated_group(sim, 31, 1, 0)
		g.set_state(CustomerGroup.State.ESPERANDO_PEDIR)
		sim._take_order(g)
		t.check(g.dishes == [id] and g.is_food_ready(), "Una visita para tomar solo %s" % id)
		sim._serve(g)
		t.check(g.served_any and not g.left_angry and g.bill > 0.0, "Se sirve %s sin exigir un principal" % id)
		t.check(sim.satisfaction_parts(g, 75.0)["comida"] > 0.0, "No se penaliza tomar solo %s" % id)


static func _hot_tapas(t) -> void:
	var sim := RestaurantSim.new(t.load_data(), 13 * 60, 73)
	sim.menu.clear()
	sim.add_dish("patatas_bravas")
	t.check(sim.layout.bar_posts().is_empty() and sim.is_open_for_new_customers(), "Se puede tapear sin barra en un restaurante")
	var g: CustomerGroup = t._seated_group(sim, 32, 2, 0)
	g.set_state(CustomerGroup.State.ESPERANDO_PEDIR)
	sim._take_order(g)
	t.check(g.dishes == ["patatas_bravas", "patatas_bravas"] and sim.kitchen_queue.size() == 2, "Las tapas calientes sí pasan por cocina")
