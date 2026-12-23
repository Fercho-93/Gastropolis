extends RefCounted
## Las previsiones se calculan con servicios terminados y nunca hacen pedidos por sí mismas.


static func run(t) -> void:
	_record_service(t)
	_shortages(t)
	_demand(t)
	_prepared(t)
	_apply_and_save(t)
	_automatic(t)
	_expiry(t)
	await _ui(t)


static func _shop(t, menu: Array) -> RestaurantSim:
	var sim := RestaurantSim.new(t.load_data(), 720, 71)
	sim.menu.clear()
	sim.inventory.stock.clear()
	sim.pantry.lots.clear()
	sim.stock_targets.clear()
	sim.automatic_orders = false
	for id in menu:
		sim.add_dish(id)
	return sim


static func _record_service(t) -> void:
	var sim := _shop(t, ["agua_mineral"])
	t.check(sim.forecast.preview().muestras == 0 and not sim.forecast.apply(), "Sin servicio no se inventan previsiones")
	sim.inventory.stock["agua"] = 1.0
	var g: CustomerGroup = t._seated_group(sim, 51, 1, 0)
	g.set_state(CustomerGroup.State.ESPERANDO_PEDIR)
	sim._take_order(g)
	t.check(sim.day_stats.raciones_servidas.is_empty() and not g.dishes.is_empty(), "Tomar nota todavía no es entregar")
	sim._serve(g)
	t.check(sim.day_stats.raciones_servidas == { "agua_mineral": 1 }, "Se registra el agua cuando llega a la mesa")
	sim._charge(g)
	sim.minutes = RestaurantSim.MINUTES_PER_DAY
	sim._close_day()
	var plan := sim.forecast.preview()
	t.check(plan.muestras == 1 and not plan.mismo_dia and plan.ventas == g.bill and plan.consumo.agua == 1.0,
			"Si no hay martes se indica que se usó el lunes y se muestra la venta real")
	t.check(sim.day_stats.raciones_servidas.is_empty() and plan.dia == 1, "Tras el cierre empieza un día nuevo")


static func _shortages(t) -> void:
	var sim := _shop(t, ["agua_mineral"])
	var orders := sim.customers.orders
	orders.choose("bebida")
	orders._take("postre", null, false, 0)
	t.check(sim.day_stats.faltas_genero == 0, "Explorar la carta o pedir algo que nunca se ofreció no es una rotura de existencias")
	orders._take("bebida", null, false, 0)
	t.check(sim.day_stats.faltas_genero == 1 and sim.day_stats.agotados == { "agua_mineral": 1 }, "El pedido imposible se anota una sola vez")
	sim.add_dish("refresco")
	orders._take("bebida", null, false, 0)
	t.check(sim.day_stats.faltas_genero == 2 and sim.day_stats.agotados.size() == 1 and sim.day_stats.agotados.agua_mineral == 1,
			"Dos bebidas agotadas no implican dos peticiones ni permiten adivinar una elección")
	sim.add_dish("cafe")
	sim.inventory.stock = { "cafe": 1.0, "leche": 1.0 }
	var item := orders._take("bebida", null, false, 0, "cafe")
	t.check(item.get("receta") == "cafe" and sim.day_stats.faltas_genero == 2, "Una alternativa válida cubre la petición")
	var child := _shop(t, ["cana"])
	child.customers.orders._take("bebida", null, true, 0)
	t.check(child.day_stats.faltas_genero == 0, "Una bebida incompatible no suma demanda")


static func _day(sim: RestaurantSim, date: int, portions: Dictionary, waste: Dictionary = {}) -> void:
	sim.minutes = (date + 1) * RestaurantSim.MINUTES_PER_DAY
	sim.day_stats.raciones_servidas = portions
	sim.day_stats.merma_detalle = waste
	sim.forecast.close_day()
	sim._reset_day_stats()


static func _demand(t) -> void:
	var sim := _shop(t, ["agua_mineral"])
	_day(sim, 0, { "agua_mineral": 10 })
	_day(sim, 1, { "agua_mineral": 100 })
	_day(sim, 7, { "agua_mineral": 30 })
	sim.minutes = 14 * RestaurantSim.MINUTES_PER_DAY + 9 * 60
	var before := SaveGame.to_bytes(SaveGame.serialize(sim, sim.minutes))
	var plan := sim.forecast.preview()
	t.check(plan.mismo_dia and plan.muestras == 2 and plan.consumo.agua == 20.0 and plan.objetivos.agua == 30.0,
			"Los lunes usan su media y la variación de otros lunes, sin mezclar el martes")
	t.check(SaveGame.to_bytes(SaveGame.serialize(sim, sim.minutes)) == before, "Consultar la previsión no modifica la partida")
	sim.forecast.history[0].desecho["agua"] = 20.0
	t.check(sim.forecast.preview().objetivos.agua == 20.0, "La merma recorta el margen de seguridad")
	sim.minutes += 3 * 60
	t.check(sim.forecast.preview().objetivos.agua == 100.0, "Tras la entrega se prevé el martes")
	sim.schedule.toggle(1)
	t.check(sim.forecast.preview().cerrado and not sim.forecast.apply(), "El día de descanso no recibe una previsión de servicio")
	sim.schedule.toggle(1)
	sim.add_dish("refresco")
	t.check(sim.forecast.preview().objetivos.refresco == sim.stock_targets.refresco, "Las recetas sin histórico conservan el cálculo de la carta")
	var empty := _shop(t, ["agua_mineral"])
	for i in 3:
		empty.customers.orders._take("bebida", null, false, 0)
	_day(empty, 0, { "agua_mineral": 10 })
	var short := empty.forecast.preview()
	t.check(short.objetivos.agua == 20.0 and short.sin_servir.agua == 3.0, "Las tres peticiones perdidas se añaden a las diez servidas antes de redondear")


static func _prepared(t) -> void:
	var sim := _shop(t, ["flan", "cafe"])
	_day(sim, 0, { "flan": 10, "cafe": 10 })
	sim.prepared.add("flan", 5, 76)
	var plan := sim.forecast.preview()
	t.check(is_equal_approx(plan.consumo.leche, 2.2) and plan.objetivos.leche == 1.5 and plan.objetivos.huevo == 10.0,
			"Se suman las recetas que usan leche y se descuentan solo los flanes que siguen buenos")
	sim.minutes = 5 * RestaurantSim.MINUTES_PER_DAY
	t.check(sim.forecast.preview().objetivos.leche == 2.5, "La vitrina que va a caducar no reduce la compra")
	sim.prepared.close_day({}, true)
	_day(sim, 4, { "flan": 1 })
	t.check(sim.forecast.history.back().desecho.huevo == 10.0, "La merma de una tanda se expresa en sus ingredientes")


static func _apply_and_save(t) -> void:
	var sim := _shop(t, ["agua_mineral", "refresco"])
	_day(sim, 0, { "agua_mineral": 37, "refresco": 50 })
	sim.inventory.stock["agua"] = 7.0
	sim.set_stock_target("refresco", 10.0)
	var initial := sim.stock_targets.duplicate()
	var plan := sim.forecast.preview()
	t.check(plan.pedido.agua == 33.0 and not plan.cambios.has("refresco"), "Solo se pide la diferencia y se respetan los productos fijados")
	t.check(sim.forecast.apply() and not sim.forecast.apply() and not sim.order_placed and is_equal_approx(sim.order_cost(), plan.coste),
			"La previsión se acepta una vez, conserva el presupuesto y deja pendiente la confirmación")
	var state := SaveGame.serialize(sim, sim.minutes)
	var loaded := SaveGame.restore(t.load_data(), SaveGame.from_bytes(SaveGame.to_bytes(state)))
	t.check(loaded.forecast.history == sim.forecast.history and loaded.forecast.previous == sim.forecast.previous,
			"Se conserva la propuesta aceptada y su historial")
	loaded.place_order()
	loaded._deliver_order()
	t.check(loaded.inventory.amount("agua") == 40 and loaded.inventory.amount("refresco") == 10 and loaded.stock_targets == initial,
			"Se recibe el pedido previsto y se restauran los objetivos de la carta")
	sim.forecast.reset()
	t.check(initial == sim.stock_targets, "Se puede revertir la previsión antes de pedir")
	sim.forecast.apply()
	sim.set_stock_target("agua", 25)
	sim.forecast.reset()
	t.check(sim.stock_targets.agua == 25, "Se respeta un ajuste manual posterior a la previsión")
	state.erase("prevision")
	for key in ["raciones_servidas", "raciones_caducadas", "agotados", "faltas_genero"]:
		state.hoy.erase(key)
	var old := SaveGame.restore(t.load_data(), state)
	t.check(old.forecast.history.is_empty() and old.forecast.previous.is_empty(), "Una partida antigua empieza sin ventas inventadas")
	old.forecast.served("refresco")
	t.check(old.day_stats.raciones_servidas.refresco == 1, "Las partidas antiguas admiten nuevos consumos")


static func _automatic(t) -> void:
	var sim := _shop(t, ["agua_mineral"])
	sim.automatic_orders = true
	_day(sim, 0, { "agua_mineral": 2000 })
	var plan := sim.forecast.preview()
	var room := sim.pantry.capacity(sim.pantry.storage_kind("agua"))
	t.check(is_equal_approx(plan.pedido.agua * sim.pantry.volume_of("agua"), room), "Compras automáticas ajusta la propuesta al espacio disponible")
	sim.forecast.apply()
	t.check(sim.suppliers.needed() == plan.pedido, "La estimación respeta los mismos límites que la entrega")
	sim.set_portions(30)
	t.check(sim.forecast.previous.is_empty() and sim.stock_targets.agua == 30, "Al cambiar las raciones prevalece el nuevo objetivo de la carta")


static func _expiry(t) -> void:
	var sim := _shop(t, ["agua_mineral"])
	for i in 35:
		_day(sim, i, { "agua_mineral": 2 })
	t.check(sim.forecast.history.size() == 28 and sim.forecast.history[0].dia == 7, "El historial abarca cuatro semanas")
	_day(sim, 64, {})
	t.check(sim.forecast.history.is_empty(), "Tras un mes cerrado caducan los datos sin añadir ventas de cero")


static func _ui(t) -> void:
	var game = t.root.get_node("Game")
	var old = game._sim
	var sim := _shop(t, ["agua_mineral"])
	_day(sim, 0, { "agua_mineral": 40 })
	game._sim = sim
	var screen := ComputerScreen.new()
	screen.theme = load("res://ui/theme/game_theme.tres")
	t.root.add_child(screen)
	await t.process_frame
	for bar in [true, false]:
		screen.open("pedidos", bar)
		for label in ["Ver cálculo", "Aplicar al próximo reparto", "Quitar previsión", "Ocultar cálculo"]:
			await t.process_frame
			var buttons := screen.find_children("*", "Button", true, false).filter(func(b): return b.text == label)
			t.check(buttons.size() == 1, "Acceso al cálculo desde barra y oficina · " + label)
			if not buttons.is_empty():
				buttons.front().pressed.emit()
		t.check(sim.forecast.previous.is_empty() and not sim.order_placed, "Cerrar la propuesta no envía un pedido")
	screen.queue_free()
	await t.process_frame
	game._sim = old
