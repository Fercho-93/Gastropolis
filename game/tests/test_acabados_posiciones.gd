extends RefCounted
## Cada acabado se compra con dinero y se deshace en el mismo local pequeño.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim: RestaurantSim = t.built(RestaurantSim.new(data.sim_data("universitario", "pequeno"), 600, 53))
	data.free()
	var center := sim.layout.size / 2
	_floors(t, sim, center)
	# Dos tabiques perpendiculares, además de los dos lados de cada esquina exterior.
	var inner := [2 * center + Vector2i.UP, 2 * center + Vector2i.RIGHT]
	t.check(sim.build_inner(inner, "pared") == "", "Se levantan dos tabiques en el centro")
	var edges := LotPlan.perimeter(sim.layout) + inner
	_mixed(t, sim, inner)
	for part in ["estilo", "abertura", "adorno"]:
		_walls(t, sim, edges, part)

	# La fachada solo admite una entrada. En los otros tres lados se abren puertas de servicio.
	var doors := edges.filter(func(e): return not WallPlan.is_facade(e))
	t.check(sim.build_inner(doors, "puerta") == "", "Se abren las puertas interiores y de servicio")
	_walls(t, sim, doors + DoorStyles.street_edges(sim.layout), "puerta")
	for row in [1, center.y]:
		t.check(sim.move_door(row) == "", "Se traslada la entrada a la fila %d" % row)
		_walls(t, sim, [WallPlan.front_edge(row)], "puerta")


static func _floors(t, sim: RestaurantSim, center: Vector2i) -> void:
	var layout := sim.layout
	var last := layout.size - Vector2i.ONE
	var initial := sim.snapshot()
	t.check(not layout.floor_catalog.is_empty(), "Hay suelos en el catálogo")
	for id in layout.floor_catalog:
		# También la solera de serie debe producir un cambio real.
		if id == RestaurantLayout.RAW_FLOOR:
			sim.paint_floor(layout.floors.keys(), "tarima")
		var before := sim.snapshot()
		var expected := layout.floors.duplicate()
		for x in [0, center.x, last.x]:
			for y in [0, center.y, last.y]:
				var cell := Vector2i(x, y)
				var label := "Suelo %s en %s" % [id, cell]
				# Pincel de 3×3 recortado al local: 4, 6 o 9 casillas según la posición.
				var brush: Array[Vector2i] = []
				for dx in range(-1, 2):
					for dy in range(-1, 2):
						var c := cell + Vector2i(dx, dy)
						brush.append(c)
						if layout.inside(c):
							expected[c] = id
				var count := (3 if x == center.x else 2) * (3 if y == center.y else 2)
				var cost := count * float(layout.floor_catalog[id]["precio"])
				var cash := sim.finances.money
				t.check(sim.floor_paint_cost(brush, id) == cost, label + " · presupuesto")
				var result := sim.paint_floor(brush, id)
				t.check(result["problema"] == "" and result["casillas"] == count and layout.floors == expected,
						label + " · solo se pintan las casillas interiores")
				t.check(result["coste"] == cost and cash - sim.finances.money == cost, label + " · cobro")
				t.check(not layout.find_path(layout.spawn_cell, cell).is_empty(), label + " · acceso desde la calle")
		_undo(t, sim, before, "Suelo " + id)
		if id == RestaurantLayout.RAW_FLOOR:
			sim.restore(initial)


static func _walls(t, sim: RestaurantSim, edges: Array, part: String) -> void:
	var layout := sim.layout
	var catalog: Dictionary = layout.wall_catalog[part + "s"]
	var ids := catalog.keys()
	if ids.is_empty() or (part in ["estilo", "puerta"] and ids.size() < 2):
		t.check(false, "Faltan modelos para probar el cambio de " + part)
		return
	var initial := sim.snapshot()
	for id in ids:
		# Se parte de otro modelo incluso al probar la pintura y las puertas de serie.
		if part in ["estilo", "puerta"]:
			sim.change_walls(edges, part, ids[1] if id == ids[0] else ids[0])
		var before := sim.snapshot()
		var label := "%s %s en %d tramos" % [part, id, edges.size()]
		var cost := edges.size() * float(catalog[id]["precio"])
		t.check(sim.wall_part_price(part, id) * edges.size() == cost, label + " · presupuesto")
		var result := sim.change_walls(edges, part, id)
		t.check(result["problema"] == "" and result["tramos"] == edges.size(), label + " · aplicación")
		t.check(result["coste"] == cost and before["money"] - sim.finances.money == cost, label + " · cobro")
		for e in edges:
			var seg: Dictionary = layout.walls.get(e, {})
			var where := "%s · borde %s" % [label, e]
			if part == "puerta":
				var stored: String = layout.entrance_door if WallPlan.is_facade(e) else seg.get("abertura", "")
				t.check(stored == id and DoorStyles.model_of(layout, e) == id, where)
			else:
				t.check(seg.get(part) == id, where)
			if part == "puerta" and WallPlan.is_shell(layout, e) and not LotPlan.is_entrance(layout, e):
				var inside := RoomDoor.inner_cell(Rect2i(Vector2i.ZERO, layout.size), e)
				t.check(not layout.find_path(layout.reception_cell, inside).is_empty(), where + " · acceso a la puerta de servicio")
			else:
				var pair := EdgeGrid.edge_cells(e)
				t.check(layout.can_step(pair[0], pair[1]) == (part == "puerta")
						and layout.can_step(pair[1], pair[0]) == (part == "puerta"), where + " · paso en ambos sentidos")
		t.check(layout.accessibility_problem() == "" and not layout.find_path(layout.spawn_cell, layout.size / 2).is_empty(),
				label + " · acceso desde la calle al centro")
		var applied := sim.snapshot()
		t.check(sim.change_walls(edges, part, id)["problema"] != "" and sim.snapshot() == applied, label + " · no se cobra dos veces")
		_undo(t, sim, before, label)
	sim.restore(initial)


static func _mixed(t, sim: RestaurantSim, inner: Array) -> void:
	var before := sim.snapshot()
	for part in ["estilo", "abertura", "adorno", "puerta"]:
		var edge: Vector2i = WallPlan.front_edge(sim.layout.reception_cell.y) if part == "puerta" else inner[0]
		t.check(sim.change_wall(edge, part, "no_existe") != "" and sim.snapshot() == before,
				"Se rechaza un acabado desconocido sin tocar el plano ni la caja · " + part)
	var cells := [Vector2i.ZERO, Vector2i.ZERO, Vector2i.LEFT]
	var price := float(sim.layout.floor_catalog["tarima"]["precio"])
	var quote := sim.floor_paint_cost(cells, "tarima")
	var result := sim.paint_floor(cells, "tarima")
	t.check(quote == price and result["casillas"] == 1 and result["coste"] == price and before["money"] - sim.finances.money == price,
			"Una casilla repetida y otra fuera del local solo cuestan una baldosa")
	sim.restore(before)
	var window := float(sim.layout.wall_catalog["aberturas"]["ventana"]["precio"])
	sim.finances.money = window
	var short := sim.snapshot()
	t.check(sim.change_walls(inner, "abertura", "ventana")["problema"] != "" and sim.snapshot() == short,
			"Con dinero para una sola ventana no se empieza la obra de dos")
	sim.restore(before)
	t.check(sim.change_wall(inner[0], "adorno", "espejo") == "", "Espejo en el primer tabique")
	var decorated := sim.snapshot()
	result = sim.change_walls([inner[0], inner[1], inner[1]], "abertura", "ventana")
	var expected: Dictionary = decorated["walls"].duplicate(true)
	expected[inner[1]]["abertura"] = "ventana"
	t.check(result["tramos"] == 1 and result["coste"] == window and decorated["money"] - sim.finances.money == window
			and sim.layout.walls == expected, "Solo se cobra y cambia el tramo libre, sin pisar el espejo ni repetir la ventana")
	_undo(t, sim, decorated, "Quitar la última ventana conserva el espejo")
	sim.restore(before)


static func _undo(t, sim: RestaurantSim, before: Dictionary, label: String) -> void:
	sim.restore(before)
	t.check(sim.snapshot() == before and sim.layout.accessibility_problem() == "", label + " · deshacer restaura plano, caja y acceso")
