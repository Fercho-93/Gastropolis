extends RefCounted
## Las obras a medida delimitan lo construido sin obligar a ocupar el jardín.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	for id in data.locales:
		_partial(t, data.sim_data("universitario", id))
	var start: Dictionary = data.sim_data("universitario", "mediano")
	data.free()
	_courtyard(t, start)
	_access(t, start)
	_merge(t, start)
	_conflicts(t, start)
	_terraces(t, start)
	_complete(t, start)


static func _partial(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 22)
	var layout := sim.layout
	var size := layout.size
	var part := Rect2i(0, 0, size.x - 3, size.y)
	var before := sim.snapshot()
	var plan := LotBuilder.surface_plan(sim, part)
	t.check(plan.problema == "" and sim.snapshot() == before and plan.nuevas == part.get_area(),
			"%s · previsualizar un edificio parcial conserva el local y el dinero (%s)" % [size, plan.problema])
	t.check(plan.bordes.size() == 2 * (part.size.x + part.size.y) - 1 and plan.puerta == RoomDoor.NONE,
			"%s · usa la entrada de la calle sin facturar otra puerta" % size)
	sim.finances.money = 0
	var poor := sim.snapshot()
	t.check(LotBuilder.surface_plan(sim, part, false, RoomDoor.NONE, true).problema.contains("dinero") and sim.snapshot() == poor,
			"%s · no deja obra parcial si falta dinero" % size)
	sim.restore(before)
	var done := LotBuilder.surface_plan(sim, part, false, RoomDoor.NONE, true)
	t.check(done == plan and sim.finances.money == before.money - plan.coste and layout.coverage.size() == part.get_area(),
			"%s · se confirma lo presupuestado" % size)
	t.check(LotPlan.missing(layout).is_empty() and LotPlan.grass_cells(layout).size() == size.y * 3 and not LotPlan.in_use(layout, size - Vector2i.ONE),
			"%s · el jardín exterior no exige solera ni perímetro para abrir" % size)
	t.check(layout.waiter_homes.all(func(c): return part.has_point(c)) and part.has_point(layout.manager_home),
			"%s · el personal espera dentro de la parte construida" % size)
	var built := sim.snapshot()
	t.check(LotBuilder.surface_plan(sim, part, false, RoomDoor.NONE, true).problema != "" and built == sim.snapshot(),
			"%s · repetir la obra no vuelve a cobrar" % size)
	var common := Vector2i(part.end.x * 2 - 1, 4)
	t.check(sim.demolish_inner([common]) == "" and not LotPlan.missing(layout).is_empty(), "%s · si falta una fachada se detecta el hueco" % size)
	sim.restore(built)
	var rest := LotBuilder.building_plan(sim)
	t.check(rest.problema == "" and rest.retirados.has(common) and LotBuilder.raise_building(sim) == ""
			and layout.coverage.size() == size.x * size.y and not layout.walls.has(common) and LotPlan.missing(layout).is_empty(),
			"%s · completar el solar evita una falsa pared interior" % size)
	sim.restore(built)
	var garden := Rect2i(part.end.x, 0, 3, size.y)
	var yard := LotBuilder.surface_plan(sim, garden, true, RoomDoor.NONE, true)
	t.check(yard.problema == "" and yard.puerta != RoomDoor.NONE and yard.vallas.size() == size.y + 6
			and LotPlan.missing(layout).is_empty(), "%s · patio exterior unido por puerta, con valla solo en el exterior (%s)" % [size, yard.problema])


static func _courtyard(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 22)
	var layout := sim.layout
	var rect := Rect2i(4, 4, 4, 3)
	t.check(LotBuilder.raise_building(sim) == "", "Edificio de partida anterior al dibujo de cubiertas")
	var saved := sim.snapshot()
	var quote := LotBuilder.surface_plan(sim, rect, true)
	t.check(quote.problema == "" and quote.reforma == 24 and quote.puertas.size() > 1 and quote.vallas.is_empty() and saved == sim.snapshot(),
			"Al descubrir un patio interior se aprovecha el suelo y se ofrecen accesos (%s)" % quote.problema)
	if quote.puertas.is_empty():
		return
	var wish: Vector2i = quote.puertas.back()
	var yard := LotBuilder.surface_plan(sim, rect, true, wish, true)
	t.check(yard.problema == "" and yard.puerta == wish and layout.walls[wish].tipo == "puerta"
			and yard.coste == 24 + 13 * RestaurantSim.WALL_PRICE + RestaurantSim.DOOR_PRICE,
			"Se elige y cobra una sola puerta sobre el nuevo contorno")
	t.check(layout.coverage.get(rect.position) == LotPlan.YARD and layout.coverage.get(Vector2i.ONE) == LotPlan.BUILDING
			and layout.floors == saved.floors and LotPlan.missing(layout).is_empty(), "El resto del edificio sigue cubierto y la solera se conserva")
	var weather := {"fuentes": {}, "exterior": 28.0, "sol": 0.0, "lecturas": {}}
	t.check(sim.conditions.sense(weather, rect.position).y == 28 and sim.conditions.sense(weather, Vector2i.ONE).y == 50,
			"El clima del patio no enfría la sala contigua")
	var restored := SaveGame.restore(start, SaveGame.serialize(sim, sim.minutes))
	t.check(restored.layout.surface_edges == layout.surface_edges and restored.layout.coverage == layout.coverage,
			"La partida conserva la cubierta y el origen de cada cierre")
	var roof := LotBuilder.surface_plan(restored, rect, false, RoomDoor.NONE, true)
	t.check(roof.problema == "" and roof.retirados.size() == 14 and roof.coste == 60 and restored.layout.walls == saved.walls,
			"Volver a cubrir el patio retira solo sus cierres y cobra la cubierta")
	sim.restore(saved)
	t.check(sim.snapshot() == saved and layout.coverage.is_empty(), "Deshacer una primera reforma recupera también el plano anterior")


static func _access(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 22)
	var layout := sim.layout
	var part := Rect2i(3, 0, 8, layout.size.y)
	var front := Rect2i(0, 0, 3, layout.size.y)
	var away := LotBuilder.surface_plan(sim, part, false, RoomDoor.NONE, true)
	t.check(away.problema == "" and away.puerta != RoomDoor.NONE and not LotPlan.missing(layout).is_empty(),
			"Un edificio retirado de la calle aún necesita habilitar su acceso (%s)" % away.problema)
	var link := LotBuilder.surface_plan(sim, front, true, RoomDoor.NONE, true)
	t.check(link.problema == "" and link.puerta == RoomDoor.NONE and LotPlan.missing(layout).is_empty(),
			"El patio de entrada reutiliza la puerta del edificio (%s)" % link.problema)
	var built := sim.snapshot()
	var wrong := LotBuilder.surface_plan(sim, Rect2i(13, 4, 2, 2), false, RoomDoor.NONE, true)
	t.check(wrong.problema != "" and sim.snapshot() == built, "Un ala aislada no se cobra ni cambia la planta")


static func _merge(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 22)
	var layout := sim.layout
	var first := Rect2i(0, 0, 7, layout.size.y)
	var wing := Rect2i(5, 0, 7, 5)
	var painted := Vector2i(13, 4)
	var clean := Vector2i(13, 2)
	t.check(LotBuilder.surface_plan(sim, first, false, RoomDoor.NONE, true).problema == ""
			and sim.change_wall(painted, "estilo", "azul") == "", "Se pinta una pared de la primera nave")
	var before := sim.snapshot()
	var plan := LotBuilder.surface_plan(sim, wing)
	t.check(plan.problema == "" and plan.nuevas == 25 and plan.retirados.has(clean) and not plan.retirados.has(painted)
			and sim.snapshot() == before, "El ala en L no paga dos veces el solape ni desmonta las paredes decoradas")
	sim.free_build = true
	var done := LotBuilder.surface_plan(sim, wing, false, RoomDoor.NONE, true)
	t.check(done.problema == "" and done.coste == 0 and not layout.walls.has(clean) and layout.walls.get(painted, {}).get("estilo") == "azul"
			and layout.coverage.size() == first.get_area() + 25 and LotPlan.missing(layout).is_empty(), "La unión respeta la pintura y el modo libre")


static func _conflicts(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 22)
	sim.free_build = true
	t.check(LotBuilder.raise_building(sim) == "" and sim.buy_furniture("colgante", Vector2i(5, 4), 0) == "", "Lámpara en el techo de la sala")
	var before := sim.snapshot()
	var rect := Rect2i(4, 3, 4, 4)
	t.check(LotBuilder.surface_plan(sim, rect, true, RoomDoor.NONE, true).problema.contains("techo") and sim.snapshot() == before,
			"El patio no deja lámparas suspendidas en el aire")
	t.check(LotBuilder.surface_plan(sim, Rect2i(-1, 2, 4, 4), false, RoomDoor.NONE, true).problema != "" and sim.snapshot() == before,
			"No se permite construir en la calle")
	sim = RestaurantSim.new(start, 720, 22)
	t.check(LotBuilder.raise_building(sim) == "" and sim.buy_furniture("mesa_4", Vector2i(5, 4), 0) == "", "Mesa con sillas antes de cambiar la cubierta")
	before = sim.snapshot()
	var problem := LotBuilder.surface_plan(sim, Rect2i(5, 3, 4, 4), true, RoomDoor.NONE, true)
	t.check(problem.problema != "" and sim.snapshot() == before, "Un patio no corta una mesa por la mitad")
	sim = RestaurantSim.new(start, 720, 22)
	t.check(sim.plan_open_room(rect, true).problema == "" and sim.buy_furniture("fogon", Vector2i(5, 4), 0) == "", "Cocina sin tabiques")
	before = sim.snapshot()
	t.check(LotBuilder.surface_plan(sim, rect, true, RoomDoor.NONE, true).problema != "" and sim.snapshot() == before,
			"Una cocina abierta de una partida anterior también necesita cubierta")


static func _terraces(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 22)
	var layout := sim.layout
	var frame := Rect2i(0, 0, 10, layout.size.y)
	t.check(LotBuilder.surface_plan(sim, frame, false, RoomDoor.NONE, true).problema == "", "Edificio de planta parcial")
	t.check(sim.buy_furniture("planta_pequena", Vector2i(14, 3), 0) == "" and LotPlan.missing(layout).is_empty(),
			"Una planta en el jardín no necesita pavimentar la parcela")
	var side := Rect2i(10, 4, 4, 4)
	var terrace := RoomRemodel.plan(sim, 0, side, "terraza", RoomDoor.NONE, true)
	t.check(terrace.problema == "" and terrace.puerta != RoomDoor.NONE and LotPlan.missing(layout).is_empty(),
			"La terraza adosada pertenece al recorrido útil y comunica mediante la puerta (%s)" % terrace.problema)
	if terrace.puerta != RoomDoor.NONE and terrace.problema == "":
		WallPlan.build(layout, [terrace.puerta], "tapiar")
		t.check(not LotPlan.missing(layout).is_empty(), "La terraza sin acceso impide abrir aunque no tenga mesas")
	sim = RestaurantSim.new(start, 720, 22)
	layout = sim.layout
	var hall := Rect2i(1, 1, 10, 10)
	var patio := Rect2i(4, 4, 4, 3)
	t.check(LotBuilder.raise_building(sim) == "" and sim.plan_open_room(hall, true).problema == "", "Comedor de cien metros")
	var roof := LotBuilder.surface_plan(sim, patio, true, RoomDoor.NONE, true)
	t.check(roof.problema == "" and LotPlan.outdoors(layout, patio.position, false) and not LotPlan.outdoors(layout, hall.position, false),
			"En la misma sala se distinguen el patio descubierto y la zona cubierta")
	var inside := RoomRemodel.plan(sim, 0, patio, "terraza", RoomDoor.NONE, true)
	t.check(inside.problema == "" and layout.room_area(layout.room_at(hall.position)) == 88 and LotPlan.missing(layout).is_empty(),
			"El patio interior admite terraza con uso propio y mantiene el acceso (%s)" % inside.problema)
	t.check(sim.buy_furniture("colgante", Vector2i(5, 5), 0) != "", "No se instalan lámparas de techo en el patio")
	t.check(sim.surround_plan(patio.position).problema != "", "El cierre de zona no puede saltarse la falta de cubierta")


static func _complete(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 22)
	var layout := sim.layout
	var rect := Rect2i(0, 0, 8, layout.size.y)
	var all := Rect2i(Vector2i.ZERO, layout.size)
	var full := all.get_area()
	t.check(LotBuilder.surface_plan(sim, rect, false, RoomDoor.NONE, true).problema == "", "Ala inicial del local")
	var before := sim.snapshot()
	var plan := LotBuilder.room_plan(sim, all)
	t.check(plan.problema == "" and LotBuilder.build_room(sim, all) == "" and layout.coverage.size() == full
			and layout.rooms.is_empty() and LotPlan.missing(layout).is_empty(),
			"El atajo Habitación sobre todo el solar respeta la estructura parcial y la prolonga")
	sim.restore(before)
	var rest := LotBuilder.building_plan(sim, true)
	t.check(rest.problema == "" and rest.puerta != RoomDoor.NONE and LotBuilder.raise_building(sim, true) == ""
			and layout.coverage.get(Vector2i.ONE) == LotPlan.BUILDING and layout.coverage.get(all.end - Vector2i.ONE) == LotPlan.YARD,
			"Completar con patio deja la cubierta anterior y una puerta de comunicación")
	var restore := LotBuilder.building_plan(sim, false, true)
	t.check(restore.problema == "" and restore.modificadas == full - rect.get_area() and LotBuilder.raise_building(sim, false, true) == ""
			and layout.coverage.values().all(func(k): return k == LotPlan.BUILDING) and LotPlan.missing(layout).is_empty(),
			"Convertir también rehace la cubierta de todo el solar y une las salas")
