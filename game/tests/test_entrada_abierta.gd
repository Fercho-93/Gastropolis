extends RefCounted
## Abrir el editor en el solar o en el restaurante amueblado y marcar la entrada
## antes que ninguna otra zona. La recepción es un paso, no una pieza de mobiliario.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	_front(t, data.sim_data("universitario", ""), "inicial")
	for kind in data.locales:
		var start: Dictionary = data.sim_data("universitario", kind)
		_front(t, start, kind)
		_full_lot(t, start, kind)
	_corner(t, data.sim_data("universitario", "pequeno"))
	data.free()


static func _front(t, start: Dictionary, kind: String) -> void:
	var sim := RestaurantSim.new(start, 690, 12)
	var layout := sim.layout
	var at := layout.reception_cell
	var area := Rect2i(0, at.y - 1, 4, 3)
	var before := sim.snapshot()
	var plan := sim.plan_open_room(area)
	t.check(plan.problema == "" and before == sim.snapshot(), "%s · previsualizar la entrada sin gastar" % kind)
	var drawn := sim.plan_open_room(area, true)
	t.check(drawn.problema == "" and is_equal_approx(sim.finances.money, before.money - plan.coste)
			and layout.room_at(at).get("abierta", false), "%s · marcar la entrada cuesta lo anunciado" % kind)
	t.check(layout.can_step(at + Vector2i.LEFT, at) and layout.can_stand(at), "%s · sigue habiendo paso" % kind)
	before = sim.snapshot()
	t.check(sim.buy_furniture("planta_pequena", at, 0).contains("entrada")
			and sim.buy_furniture("mesa_2", at + Vector2i.RIGHT, 0).contains("entrada")
			and before == sim.snapshot(), "%s · ni el mueble ni las sillas pueden ocupar la puerta" % kind)
	if not layout.open_plan:
		return
	t.check(not sim.missing_essentials().has("Despacho") and not layout.objects.has("ordenador"),
			"%s · se puede construir sin ordenador" % kind)
	t.check(sim.buy_furniture("ordenador", at + Vector2i(3, 0), 0).contains("entrada")
			and layout.cells_for("ordenador").is_empty() and before == sim.snapshot(),
			"%s · el despacho necesita una zona aparte, sin cobro por el intento" % kind)
	sim.begin_build_session()
	t.check(sim.move_door(2) == "" and sim.manager.mover.last_cell == sim.layout.reception_cell
			and sim.move_door(at.y) == "", "%s · mover la puerta sin bloquear el interior con el gestor" % kind)
	sim.end_build_session()
	t.check(sim.buy_furniture("mesa_2", at + Vector2i(2, 0), 0) == ""
			and sim.layout.accessibility_problem() == "", "%s · mesa junto a la entrada" % kind)
	var back := Rect2i(layout.size.x - 3, 0, 3, 3)
	t.check(sim.plan_open_room(back, true).problema == ""
			and sim.buy_furniture("ordenador", Vector2i(layout.size.x - 1, 1), 0) == "",
			"%s · despacho al fondo" % kind)
	var restored := SaveGame.restore(start, SaveGame.serialize(sim, sim.minutes))
	t.check(restored.layout.room_at(at).get("abierta", false) and restored.layout.tables.size() == 1
			and restored.layout.objects.has("ordenador") and restored.layout.accessibility_problem() == "",
			"%s · guardar y recuperar el paso, la mesa y el ordenador" % kind)
	var wider := LocalExpansion.build(restored.layout, 1, 1)
	t.check(LocalExpansion.problem(restored.layout, wider) == "", "%s · ampliar el local con entrada abierta" % kind)
	sim = RestaurantSim.new(start, 690, 12)
	t.check(sim.plan_open_room(area, true).problema == "" and sim.buy_furniture("barra_bar", at + Vector2i(2, 0), 0) == ""
			and sim.layout.room_at(at).tipo == "barra" and sim.layout.can_stand(at), "%s · se admite una barra junto al acceso" % kind)


static func _full_lot(t, start: Dictionary, kind: String) -> void:
	var sim := RestaurantSim.new(start, 690, 12)
	var layout := sim.layout
	var all := Rect2i(Vector2i.ZERO, layout.size)
	t.check(sim.plan_open_room(all, true).problema == "" and layout.room_at(Vector2i.ZERO).get("abierta", false)
			and layout.walls.is_empty() and not LotPlan.missing(layout).is_empty(),
			"%s · una zona que abarca todo el solar no construye el perímetro" % kind)


static func _corner(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 690, 12)
	t.check(LotBuilder.raise_building(sim) == "", "Cerrar la fachada antes de aislar la esquina")
	sim.stains[Vector2i.ZERO] = null
	var before := sim.snapshot()
	t.check(sim.buy_furniture("mesa_4", Vector2i.ONE, 0) == "" and sim.layout.accessibility_problem() == "",
			"Una mesa junto a dos bordes se sirve desde dentro de la sala")
	t.check(not sim.layout.reachable_floor(Vector2i.ZERO) and sim.stains.is_empty(),
			"El personal no tiene que entrar en una esquina aislada al reformar")
	for i in 12:
		sim._add_stain_near(Vector2i.ONE)
	t.check(not sim.stains.is_empty() and sim.stains.keys().all(sim.layout.reachable_floor),
			"Las manchas nuevas son accesibles desde la sala")
	var saved := SaveGame.serialize(sim, sim.minutes)
	saved.suciedad.manchas.append(Vector2i.ZERO)
	var clean := SaveGame.restore(start, saved)
	t.check(clean.stains == sim.stains, "Se descartan solo las manchas inaccesibles al cargar")
	sim.restore(before)
	t.check(sim.stains.has(Vector2i.ZERO), "Deshacer también devuelve la suciedad previa a la obra")
