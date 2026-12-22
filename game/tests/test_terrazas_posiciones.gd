extends RefCounted
## Montar desde cualquier extremo del solar, conservar lo pagado y dejar libre el paso.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	for kind in data.locales:
		var start: Dictionary = data.sim_data("universitario", kind)
		_entry(t, start, kind)
		_positions(t, start, kind)
	_partitions(t, data.sim_data("universitario", "mediano"))
	data.free()


static func _entry(t, start: Dictionary, kind: String) -> void:
	var sim := RestaurantSim.new(start, 720, 22)
	var layout := sim.layout
	var at := layout.reception_cell
	var door := WallPlan.front_edge(at.y)
	var small := Rect2i(1, at.y - 2, 4, 4)
	var large := Rect2i(0, at.y - 2, 5, 4)
	var before := sim.snapshot()
	var plan := RoomRemodel.plan(sim, 0, large, "terraza")
	t.check(plan["problema"] == "" and not plan["bordes"].has(door) and before == sim.snapshot(),
			"%s · se puede empezar por la terraza de entrada sin levantar pared delante de la puerta" % kind)
	var drawn := RoomRemodel.plan(sim, 0, small, "terraza", RoomDoor.NONE, true)
	if drawn["problema"] != "":
		t.check(false, "%s · error al crear la terraza de prueba %s" % [kind, drawn["problema"]])
		return
	var id: int = layout.room_at(small.position)["id"]
	var wider := RoomRemodel.plan(sim, id, large, "terraza", RoomDoor.NONE, true)
	t.check(wider["problema"] == "" and layout.room_at(at).get("id") == id
			and wider["coste"] + drawn["coste"] == plan["coste"], "%s · ampliar sobre la entrada cuesta lo mismo que hacerlo de una vez" % kind)
	t.check(not layout.walls.has(door) and layout.can_step(at + Vector2i.LEFT, at)
			and sim.buy_furniture("sombrilla", at, 0) != "", "%s · la puerta sigue practicable y no admite una sombrilla encima" % kind)
	before = sim.snapshot()
	var denied := RoomRemodel.plan(sim, id, large, "galeria", RoomDoor.NONE, true)
	t.check(denied["problema"] != "" and before == sim.snapshot(), "%s · se descarta acristalar sobre la entrada sin cambiar el solar" % kind)
	var open := RoomRemodel.plan(sim, id, large, "comedor", RoomDoor.NONE, true)
	t.check(open["problema"] == "" and layout.room_at(at).get("tipo") == "comedor" and layout.can_step(at + Vector2i.LEFT, at),
			"%s · de terraza a sala abierta conservando el acceso" % kind)
	sim = RestaurantSim.new(start, 720, 22)
	t.check(LotBuilder.build_room(sim, small) == "", "%s · habitación cerrada junto a recepción" % kind)
	before = sim.snapshot()
	id = sim.layout.room_at(small.position).get("id", -1)
	var closed := RoomRemodel.plan(sim, id, large, "comedor", RoomDoor.NONE, true)
	t.check(closed["problema"] != "" and before == sim.snapshot(), "%s · ampliar una habitación cerrada no puede encerrar la entrada" % kind)
	# Si todo el solar es una terraza, el personal aún necesita puestos distintos y accesibles.
	sim = RestaurantSim.new(start, 720, 22)
	layout = sim.layout
	var patio := RoomRemodel.plan(sim, 0, Rect2i(Vector2i.ZERO, layout.size), "terraza", RoomDoor.NONE, true)
	t.check(patio["problema"] == "" and LotPlan.missing(layout).is_empty() and not layout.walls.has(door),
			"%s · la terraza de solar completo cierra solo los límites exteriores" % kind)
	t.check(layout.waiter_homes.size() == 4 and not layout.waiter_homes.has(at)
			and not layout.waiter_homes.has(layout.manager_home) and layout.manager_home != at and layout.accessibility_problem() == "",
			"%s · el personal dispone de puestos en la terraza sin esperar sobre la puerta" % kind)


static func _positions(t, start: Dictionary, kind: String) -> void:
	var sim := RestaurantSim.new(start, 720, 22)
	var layout := sim.layout
	var size := layout.size
	var original := sim.snapshot()
	# Las cuatro esquinas, ambos lados y el centro. Alternar el orden de los cerramientos.
	var index := 0
	for x in [0, (size.x - 4) / 2, size.x - 4]:
		for y in [0, (size.y - 4) / 2, size.y - 4]:
			var r := Rect2i(x, y, 4, 4)
			var label := "%s %s" % [kind, r.position]
			var first := "terraza" if r.has_point(layout.reception_cell) or index % 2 == 0 else "galeria"
			var next := "comedor" if r.has_point(layout.reception_cell) else ("galeria" if first == "terraza" else "terraza")
			index += 1
			sim.restore(original)
			var paid := r.position + Vector2i(3, 0)
			t.check(sim.paint_floor([paid], "damero")["problema"] == "", label + " · se coloca primero un acabado a mano")
			var before := sim.snapshot()
			var planned := RoomRemodel.plan(sim, 0, r, first)
			t.check(planned["problema"] == "" and sim.snapshot() == before, label + " · el plano se puede dibujar sin cambios")
			var placed := RoomRemodel.plan(sim, 0, r, first, RoomDoor.NONE, true)
			t.check(placed == planned and placed["problema"] == "" and sim.finances.money == before["money"] - planned["coste"],
					label + " · el presupuesto inicial coincide")
			if placed["problema"] != "":
				continue
			var id: int = layout.room_at(r.position)["id"]
			var tile := r.position + Vector2i(2, 3)
			t.check(sim.paint_floor([tile], "madera_natural")["problema"] == "", label + " · se pinta otro acabado después de la obra")
			var change := RoomRemodel.plan(sim, id, r, next, RoomDoor.NONE, true)
			t.check(change["problema"] == "" and change["suelos"] == 0.0 and layout.accessibility_problem() == "",
					label + " · cambiar cerramiento conserva los acabados y accesos")
			if next == "galeria":
				t.check(RoomReview.gaps(layout, r).is_empty() and RoomDoor.has_access(layout, r), label + " · mirador practicable")
			t.check(sim.remove_room_at(r.position) == "" and layout.room_at(r.position).is_empty() and layout.floors[paid] == "damero"
					and layout.floors[tile] == "madera_natural" and layout.floors[r.position] == LotPlan.SLAB,
					label + " · derribar conserva los dos acabados y retira el suelo aportado")


static func _partitions(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 11)
	var layout := sim.layout
	var r := Rect2i(0, 0, 4, 3)
	var sides := EdgeGrid.line_edges(Vector2i(-1, 5), Vector2i(7, 5))
	t.check(sim.build_inner(sides, "pared") == "", "Un tabique manual junto a la futura sala")
	var walls := layout.walls.duplicate(true)
	var room := RoomRemodel.plan(sim, 0, r, "comedor", RoomDoor.NONE, true)
	t.check(room["problema"] == "" and sim.remove_room_at(r.position) == "" and layout.walls == walls,
			"El comedor abierto no se lleva el tabique independiente de su vecino al quitarlo")
	var terrace := RoomRemodel.plan(sim, 0, r, "terraza", RoomDoor.NONE, true)
	var edge := WallPlan.back_edge(2)
	t.check(terrace["problema"] == "" and layout.walls.get(edge, {}).get("barandilla", false),
			"Una terraza en suelo sin edificar incorpora barandilla baja")
	t.check(sim.remove_room_at(r.position) == "" and layout.walls.get(edge, {}).get("barandilla", false),
			"La valla de la terraza conserva su altura al quitar la zona")
