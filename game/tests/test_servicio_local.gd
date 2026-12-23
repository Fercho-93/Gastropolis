extends RefCounted
## Las reglas de montaje se comprueban antes y después de equipar el local.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var start: Dictionary = data.sim_data("universitario", "pequeno")
	data.free()
	_opening(t, start)
	_before_seating(t, start)
	_storage(t, start)
	_replacement(t)
	_renovation(t, start)


static func _opening(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 71)
	var report := ServiceReview.new(sim)
	t.check(report.required == 2 and report.rows[0].tab == "tabiques" and report.rows[1].tab == "equipo",
			"El solar indica cómo terminar el local y elegir el servicio")
	t.built(sim)
	t.check(sim.missing_essentials().is_empty() and not sim.is_open_for_new_customers(), "Sin carta no se exige una cocina")
	sim.add_dish("agua_mineral")
	t.check(sim.missing_essentials() == ["un mostrador de barra"], "Una bebida admite una barra sencilla")
	t.check(sim.buy_furniture("barra_bar", Vector2i(3, 2), 0) == "", "Mostrador en sala sin zonificar")
	t.check(sim.missing_essentials() == ["un taburete junto al mostrador o una mesa"], "Hay dos formas de completar la barra")
	t.check(sim.buy_furniture("mesa_alta_2", Vector2i(4, 6), 0) == "", "Montaje con mesa y sin taburete")
	var before := sim.snapshot()
	report = ServiceReview.new(sim)
	t.check(before == sim.snapshot(), "Consultar recorridos y existencias no cambia la partida")
	t.check(report.required == 0 and report.table_seats == 2 and report.counter_seats == 0 and report.largest == 2,
			"Un mostrador que sirve al comedor no añade plazas de barra ficticias")
	t.check(sim._fits_party(2) and not sim._fits_party(3) and not sim.bar_open(), "Se admite a los grupos que caben y no se ofrecen copas de espera")
	t.check(report.available == 0 and report.rows.any(func(row): return row.titulo == "Falta género"),
			"El montaje es válido aunque aún no ha llegado el pedido")
	sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
	report = ServiceReview.new(sim)
	t.check(report.available == 1 and report.longest_walk > 0 and report.source == "la barra"
			and report.route[0] in sim.layout.bar_posts() and report.route.back() == sim.layout.tables[0].service_cell,
			"La revisión llega desde la barra a la casilla de servicio de la mesa")
	for i in range(1, report.route.size()):
		t.check(sim.layout.can_step(report.route[i - 1], report.route[i]), "Cada paso de la bandeja es transitable")
	t.check(sim.buy_furniture("taburete", Vector2i(3, 3), 0) == "", "Se añade una plaza en la barra")
	report = ServiceReview.new(sim)
	t.check(report.counter_seats == 1 and report.largest == 2, "Un grupo se sienta junto, sin sumar sillas separadas")
	sim.add_dish("ensalada_mixta")
	report = ServiceReview.new(sim)
	t.check(report.required > 0 and report.counter_seats == 0 and report.table_seats == 2, "Al cambiar a restaurante los taburetes quedan para la espera")


static func _before_seating(t, start: Dictionary) -> void:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 71))
	t.check(sim.buy_furniture("barra_bar", Vector2i(3, 2), 0) == "" and sim.buy_furniture("fogoncillo_bar", Vector2i(2, 1), 3) == "",
			"El bar puede colocar su equipo antes de decidir los asientos")
	sim.add_dish("patatas_bravas")
	t.check(sim.layout.bar_stove() and sim.can_cook("patatas_bravas") and sim.missing_essentials() == ["un taburete junto al mostrador o una mesa"],
			"La primera tapa caliente reconoce el fogoncillo que ya está colocado")
	sim.manager.mover = Mover.new(sim.layout.reception_cell)
	t.check(RoomPresets.place(sim, "cocina_basica", Vector2i(0, 4)) == "", "Se amplía el bar con una cocina")
	t.check(sim.missing_essentials() == ["un taburete junto al mostrador o una mesa"],
			"Añadir una cocina no obliga al bar a construir despensa y comedor")
	t.check(sim.buy_furniture("mesa_alta_2", Vector2i(4, 6), 0) == "", "Mesa junto a la cocina")
	sim.prepared.add("patatas_bravas", 1, 76)
	t.check(ServiceReview.new(sim).source == "la barra", "Una tapa de vitrina sale de la barra aunque haya pase")
	sim.prepared.take("patatas_bravas")
	sim.add_dish("agua_mineral")
	var review := ServiceReview.new(sim)
	t.check(review.route.has(sim.layout.pass_cell) and review.route[0] in sim.layout.bar_posts(),
			"La bandeja mixta recoge las bebidas antes que los platos de cocina")


static func _storage(t, start: Dictionary) -> void:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 71))
	t.check(sim.buy_furniture("barra_bar", Vector2i(3, 2), 0) == "", "Barra con vitrina")
	var uid: int = sim.layout.furniture.back().uid
	sim.prepared.add("patatas_bravas", sim.prepared.capacity(), 80)
	var before := sim.snapshot()
	t.check(sim.sell_furniture(uid).contains("Falta sitio") and sim.snapshot() == before, "Vender la última vitrina no descarta las raciones")
	t.check(sim.buy_furniture("barra_bar", Vector2i(4, 2), 0) == "" and sim.sell_furniture(uid) == "",
			"Con otra vitrina que tenga espacio se puede retirar la primera")


static func _replacement(t) -> void:
	var sim := RestaurantSim.new(t.load_data(), 720, 93)
	var g: CustomerGroup = t._seated_group(sim, 100, 1, 0)
	g.set_state(CustomerGroup.State.ESPERANDO_COMIDA)
	var recipe: Dictionary = sim.recipes["flan"]
	sim.inventory.stock = recipe.ingredientes.duplicate()
	var bill := g.bill
	sim.kitchen.repeat_dish(g, "flan")
	t.check(not sim.inventory.can_make(recipe) and sim.kitchen_queue.size() == 1 and sim.kitchen_queue.front().has("reserva")
			and g.bill == bill, "Reponer un plato descuenta sus ingredientes una vez y no modifica la cuenta")
	sim.kitchen_queue.clear()
	sim.prepared.add("flan", 1, 74)
	sim.kitchen.repeat_dish(g, "flan")
	t.check(sim.prepared.count("flan") == 0 and sim.kitchen_queue.front().hecho and sim.kitchen_queue.front().calidad == 74,
			"Un plato ya preparado también sirve de reposición")
	sim.kitchen_queue.clear()
	sim.kitchen.repeat_dish(g, "flan")
	t.check(g.left_angry and g.table == null and sim.kitchen_queue.is_empty(), "Sin género el grupo no espera un plato imposible")


static func _renovation(t, start: Dictionary) -> void:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 71))
	sim.finances.money = -10
	sim.free_build = true
	var changes := sim.paint_floor([Vector2i(2, 3)], "madera_natural")
	t.check(changes.problema == "" and changes.coste == 0 and sim.finances.money == -10, "El modo libre permite cambiar el suelo con saldo negativo")
