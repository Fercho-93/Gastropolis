extends RefCounted
## Los mapas son consultas. Solo una jornada real genera esfuerzo y cifras de cierre.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var start: Dictionary = data.sim_data("universitario", "pequeno")
	data.free()
	_bar(t, start)
	_kitchen(t, start)
	_exposure(t, start)
	_walls_and_shade(t, start)
	_delivery(t)
	await _ui(t, start)


static func _setup(t, start: Dictionary) -> RestaurantSim:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 71))
	sim.open_today = false
	sim.free_build = true
	sim.set_manager_covering("todo")
	return sim


static func _bar(t, start: Dictionary) -> void:
	var sim := _setup(t, start)
	t.check(sim.buy_furniture("barra_bar", Vector2i(3, 2), 0) == "" and sim.buy_furniture("taburete", Vector2i(3, 3), 0) == "",
			"Hay una plaza de barra sin mesas")
	sim.add_dish("agua_mineral")
	sim.add_dish("aceitunas")
	sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
	var env := sim.conditions
	t.check(env.places() == { "Barra 1": Vector2i(3, 3) }, "El mapa cuenta cada taburete de servicio una vez")
	var before := env.serialize()
	var peak := env.sense(env.frame(true), Vector2i(3, 3))
	var live := env.sense(env.frame(), Vector2i(3, 3))
	t.check(before == env.serialize() and peak.x > live.x, "El cálculo con aforo completo no añade voces ni calor al turno")
	DebugActions.spawn_group(sim, 1)
	for i in 480:
		sim.update(0.25)
	var log: Dictionary = sim.day_stats.servicio
	t.check(log.bandejas > 0 and log.destinos.has("Barra") and log.minutos > 0, "Las rondas en los taburetes figuran en el informe")
	t.check(sim.day_stats.clientes_servidos == 1 and ServiceLog.busiest(log) == 12, "Un bar sin comedor mide hora punta y clientes atendidos")
	var reports := []
	sim.day_closed.connect(func(report: Dictionary): reports.append(report))
	sim.minutes = 1440.0
	sim._close_day()
	t.check(sim.day_stats.servicio == ServiceLog.empty() and reports[0].servicio == log, "El cierre conserva el turno y el siguiente empieza de cero")


static func _kitchen(t, start: Dictionary) -> void:
	var sim := _setup(t, start)
	var stove := Vector2i(2, 1)
	sim.buy_furniture("barra_bar", Vector2i(3, 2), 0)
	sim.buy_furniture("fogoncillo_bar", stove, 3)
	var env := sim.conditions
	var cook := sim.manager_cook_cell()
	var peak := env.sense(env.frame(true), cook)
	t.check(peak.y > 68 and env.sense(env.frame(), cook).y == 50, "Un fogoncillo parado no calienta la cocina")
	sim.manager.tickets.append({ "receta": "tortilla_patatas", "tiempo": 1.0, "total": 3.0 })
	env.update(12.0)
	var hot := env.heat_at(cook)
	t.check(hot > 0.0 and env.effort(hot) > 1 and env.extra_thirst(hot) > 0, "Una tapa en el fuego aumenta el esfuerzo y la sed en su puesto")
	sim.manager.tickets.clear()
	env.update(1.0)
	var first := env.sense(env.frame(), cook)
	env.update(15.0)
	t.check(first.y > 50 and first.y > env.sense(env.frame(), cook).y and env.heat_at(cook) == 0, "El calor decae un rato después de sacar el plato")
	# Plano de referencia para comparar la extracción sobre la misma fuente.
	sim.layout.furniture.append({ "tipo": "campana", "celda": stove, "uid": 1000, "rot": 0 })
	env.invalidate()
	var hood := env.sense(env.frame(true), cook)
	t.check(hood.y < peak.y and hood.x > peak.x, "La extracción reduce el calor y produce ruido")


static func _exposure(t, start: Dictionary) -> void:
	var sim := _setup(t, start)
	var at := Vector2i(4, 6)
	t.check(sim.buy_furniture("mesa_alta_2", at, 0) == "", "Mesa de prueba para comparar las molestias")
	var adjacent := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	for id in ["gramola", "chimenea"]:
		for offset in adjacent:
			if sim.buy_furniture(id, at + offset, 0) == "":
				break
	var env := sim.conditions
	t.check(env.has_piece("gramola") and env.has_piece("chimenea"), "Gramola y chimenea junto a la mesa")
	var g: CustomerGroup = t._seated_group(sim, 32, 2, 0)
	g.set_state(CustomerGroup.State.COMIENDO)
	env.volume = 0
	t.check(env.music_noise() == 0.0, "Una gramola apagada no molesta a los vecinos")
	env.update(1)
	var quiet := sim.customers.ambience_score(g)
	env.volume = 2
	t.check(env.music_noise() > 0.0, "El volumen de la gramola influye en el ruido nocturno")
	env.fire = true
	env.update(12)
	var log: Dictionary = sim.day_stats.servicio
	t.check(quiet > sim.customers.ambience_score(g) and g.heat_stress > 0.0, "El ambiente de la visita responde a las molestias acumuladas")
	t.check(log.minutos == 26 and log.ruido == 24 and log.temperatura == 24, "Se pondera el tiempo por el número de comensales")
	var review := ServiceReview.new(sim)
	t.check(review.rows.any(func(row): return row.tab == "ruido") and review.rows.any(func(row): return row.tab == "temperatura"),
			"La revisión lleva a cada plano con molestias")
	var saved := SaveGame.from_bytes(SaveGame.to_bytes(SaveGame.serialize(sim, sim.minutes)))
	var restored := SaveGame.restore(start, saved)
	t.check(restored.conditions.serialize() == env.serialize() and restored.day_stats.servicio == log, "Se guardan el calor residual, las decisiones y las métricas")
	saved.erase("ambiente_local")
	saved.hoy.erase("servicio")
	saved.version = 6
	restored = SaveGame.restore(start, saved)
	t.check(restored.conditions.volume == 1 and not restored.conditions.fire and restored.day_stats.servicio == ServiceLog.empty(),
			"Una partida anterior conserva su local y arranca con valores neutros")


static func _walls_and_shade(t, start: Dictionary) -> void:
	var sim := _setup(t, start)
	var env := sim.conditions
	var seat := Vector2i(4, 4)
	var radio := seat + Vector2i(2, 0)
	sim.buy_furniture("gramola", radio, 0)
	env.volume = 2
	var open := env.sense(env.frame(), seat)
	t.check(sim.buy_furniture("biombo", seat + Vector2i.RIGHT, 1) == "", "Biombo perpendicular a la línea del sonido")
	var screen := env.sense(env.frame(), seat)
	t.check(screen.x > 0 and screen.x < open.x, "El biombo entre la gramola y el oído atenúa las voces y la música")
	var edge := seat * 2 + Vector2i.RIGHT
	sim.layout.astar.setup(sim.layout.region, { edge: { "tipo": "pared" } })
	env.invalidate()
	var wall := env.sense(env.frame(), seat)
	t.check(wall.x < screen.x, "El ruido llega amortiguado al otro lado de un muro")
	sim.layout.astar.setup(sim.layout.region, { edge: { "tipo": "puerta" } })
	env.invalidate()
	t.check(is_equal_approx(env.sense(env.frame(), seat).x, screen.x), "El hueco de una puerta deja pasar las voces")
	sim.layout.rooms.append({ "tipo": "terraza", "rect": Rect2i(3, 3, 4, 4) })
	sim.minutes = 305 * 1440 + 13 * 60
	var sunny := env.sense(env.frame(), seat)
	sim.layout.furniture.append({ "tipo": "sombrilla", "celda": seat, "rot": 0, "uid": 1000 })
	env.invalidate()
	t.check(sunny.y > 68 and env.sense(env.frame(), seat).y < sunny.y, "La sombra suaviza el sol de verano en la terraza")
	sim.minutes = 130 * 1440 + 13 * 60
	t.check(env.warnings(env.sense(env.frame(), seat)).contains("frío"), "Una terraza en invierno se enfría")


static func _delivery(t) -> void:
	var sim := RestaurantSim.new(t.load_data(), 720, 71)
	var g: CustomerGroup = t._seated_group(sim, 17, 1, 0)
	g.ready_since = 718
	var w := sim.waiters()[0]
	w.task = { "tipo": "servir" }
	ServiceLog.pickup(w, 720)
	w.mover.path.assign([Vector2i(1, 2), Vector2i(2, 2)])
	ServiceLog.planned_leg(w)
	w.mover.steps_walked += 3
	ServiceLog.pickup(w, 721)
	w.mover.path.assign([Vector2i(3, 2), Vector2i(4, 2), Vector2i(4, 3)])
	ServiceLog.planned_leg(w)
	w.mover.steps_walked += 4
	ServiceLog.arrival(w, 723)
	var log: Dictionary = sim.day_stats.servicio
	t.check(log.bandejas == 0, "Llegar a la mesa sin entregar no suma una bandeja")
	ServiceLog.served(sim, w, g)
	t.check(log.pasos == 7 and log.espera == 2 and log.transporte == 3 and log.bandejas == 1, "La recogida mixta abarca los dos trayectos una sola vez")
	t.check(log.previstos == 5 and log.destinos["Mesa 1"].previstos == 5, "El recorrido inicial conserva los dos tramos sin sumar los desvíos")
	t.check(ServiceLog.slowest(log) == "Mesa 1", "La trayectoria se atribuye a la mesa real")


static func _ui(t, start: Dictionary) -> void:
	await t.process_frame
	var game = t.root.get_node("Game")
	var old = game._sim
	var sim := _setup(t, start)
	game._sim = sim
	sim.buy_furniture("gramola", Vector2i(2, 3), 0)
	sim.buy_furniture("chimenea", Vector2i(4, 4), 0)
	var screen := ComputerScreen.new()
	screen.theme = load("res://ui/theme/game_theme.tres")
	t.root.add_child(screen)
	for bar in [true, false]:
		screen.open("turno", bar)
		await t.process_frame
		t.check(screen._tabs.turno.visible and screen._tabs.turno.button_pressed, "Turno está accesible en barra y oficina")
		for title in ["Local lleno", "Ahora", "Alta", "Encender" if bar else "Apagar"]:
			var matches := screen.find_children("*", "Button", true, false).filter(func(b): return b.text == title)
			t.check(matches.size() == 1, "Control disponible · " + title)
			if not matches.is_empty():
				matches[0].pressed.emit()
				await t.process_frame
		t.check(sim.conditions.volume == 2 and sim.conditions.fire == bar, "El panel cambia el volumen y la chimenea del local")
	screen.queue_free()
	await t.process_frame
	game._sim = old
