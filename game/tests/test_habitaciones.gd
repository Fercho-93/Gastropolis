extends RefCounted
## Pruebas de las habitaciones: que las hechas salgan siempre bien (todo dentro, sin huecos y
## con su puerta), que la puerta se pueda elegir y mover, y que «Revisar habitaciones» arregle
## las que quedaron mal. `t` es el ejecutor (run_tests.gd).


static func run(t) -> void:
	_presets_make_sense(t)
	_choose_door(t)
	_move_door(t)
	_office_fits_its_walls(t)
	_bar(t)
	_review(t)
	_debug_scenario(t)
	_doors_open_by_themselves(t)


## Un salón vacío y gratis, con el edificio levantado.
static func _hall(t, local := "mediano") -> RestaurantSim:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim: RestaurantSim = t.built(RestaurantSim.new(data.sim_data("universitario", local), 11 * 60, 3))
	data.free()
	sim.free_build = true
	return sim


## Lo que no cuadra en esta habitación ("" si todo bien).
static func _wrong(sim: RestaurantSim, room: Dictionary) -> String:
	var layout := sim.layout
	var rect: Rect2i = room["rect"]
	if not layout.room_ready(room):
		return "no funciona"
	for f in layout.furniture_in(room):
		for c in layout.footprint(f["tipo"], f["celda"], f["rot"])["solid"]:
			if not rect.has_point(c):
				return "%s se sale" % f["tipo"]
	if not RoomReview.misplaced(layout, room).is_empty():
		return "algo se usa desde fuera"
	if layout.accessibility_problem() != "":
		return layout.accessibility_problem()
	if not sim.room_has_walls(room["tipo"]):
		return ""
	if not RoomReview.gaps(layout, rect).is_empty():
		return "hay huecos en la pared"
	var doors := RoomDoor.existing(layout, rect)
	if doors.size() != 1:
		return "tiene %d puertas" % doors.size()
	if not RoomDoor.opens_to_dining(layout, rect, doors[0]):
		return "la puerta no da a la sala"
	for f in layout.furniture_in(room):
		if not layout.catalog[f["tipo"]].has("uso"):
			continue
		var use := RoomReview.use_cell(layout, f["tipo"], f["celda"], f["rot"])
		if layout.find_path(layout.reception_cell, use).is_empty():
			return "no se llega a %s" % f["tipo"]
	return ""


## Todas las habitaciones hechas, con sus cuatro giros, en medio, en las esquinas y contra las
## paredes: o salen bien o el plano dice por qué no caben.
static func _presets_make_sense(t) -> void:
	for preset in RoomPresets.catalog():
		var id: String = preset["id"]
		var made := 0
		var bad: Array[String] = []
		for turns in 4:
			var sim := _hall(t)
			var layout := sim.layout
			var far := layout.size - RoomPresets.size_of(preset, turns)
			var middle := far / 2
			for origin in [middle, Vector2i(0, 0), Vector2i(far.x, 0), Vector2i(0, far.y), far,
					Vector2i(far.x, middle.y), Vector2i(middle.x, far.y), Vector2i(middle.x, 0)]:
				var problem: String = RoomPresets.plan(sim, id, origin, turns)["problema"]
				if problem != "":
					# En medio del local cabe siempre, se gire como se gire.
					if origin == middle:
						bad.append("giro %d en medio: %s" % [turns, problem])
					continue
				if RoomPresets.place(sim, id, origin, turns) != "":
					bad.append("giro %d: el plano decía que sí" % turns)
					continue
				made += 1
				var wrong := _wrong(sim, layout.room_at(origin))
				if wrong != "":
					bad.append("giro %d en %s: %s" % [turns, origin, wrong])
				RoomDemolition.apply(sim, RoomDemolition.plan(sim, origin))
		t.check(bad.is_empty() and made >= 12, "%s: sale bien en todos los sitios (%d) %s" % [preset["nombre"], made, bad])
	# En cada rincón hay algún giro que sirve, y se elige solo.
	var hall := _hall(t)
	var last := hall.layout.size - Vector2i.ONE
	for preset in RoomPresets.catalog():
		for corner in [Vector2i(0, 0), Vector2i(last.x, 0), last]:
			var turn := RoomPresets.best_turn(hall, preset["id"], corner, 0)
			var at := RoomStamp.centered_rect(hall.layout, RoomPresets.size_of(preset, turn), corner)
			var plan := RoomPresets.plan(hall, preset["id"], at.position, turn)
			t.check(plan["problema"] == "" and plan["natural"], "%s en la esquina %s se gira sola hacia la sala (%s)" % [preset["nombre"], corner, plan["problema"]])


static func _choose_door(t) -> void:
	var sim := _hall(t)
	var layout := sim.layout
	var at := Vector2i(4, 3)
	var plan := RoomPresets.plan(sim, "despacho", at)
	var sides := {}
	for e in plan["puertas"]:
		sides[RoomDoor.outer_cell(plan["rect"], e) - RoomDoor.inner_cell(plan["rect"], e)] = e
	t.check(sides.size() >= 3, "la puerta del despacho puede ir en varios lados (%d)" % sides.size())
	var left: Vector2i = sides.get(Vector2i(-1, 0), RoomDoor.NONE)
	t.check(left != RoomDoor.NONE and left != plan["puerta"], "por ejemplo, en un lateral")
	t.check(RoomPresets.plan(sim, "despacho", at, 0, left)["puerta"] == left, "el plano la enseña donde se ha elegido")
	t.check(RoomPresets.place(sim, "despacho", at, 0, left) == "" and layout.walls[left]["tipo"] == "puerta", "y sale ahí")
	t.check(RoomDoor.existing(layout, plan["rect"]) == [left], "solo una")
	# También en una habitación libre, y pagando lo mismo que decía el plano.
	sim.free_build = false
	var rect := Rect2i(0, 0, 3, 3)
	var free := LotBuilder.room_plan(sim, rect)
	var other: Vector2i = free["puertas"].filter(func(e: Vector2i): return e != free["puerta"])[0]
	var chosen := LotBuilder.room_plan(sim, rect, other)
	t.check(chosen["puerta"] == other and is_equal_approx(chosen["coste"], free["coste"]), "elegir otra pared cuesta lo mismo")
	var money := sim.finances.money
	t.check(LotBuilder.build_room(sim, rect, other) == "" and RoomDoor.existing(layout, rect) == [other], "la habitación libre sale con la puerta elegida")
	t.check(is_equal_approx(sim.finances.money, money - chosen["coste"]), "pagando lo del plano")
	t.check(RoomDoor.problem(layout, rect, Vector2i(0, -1)) != "", "la puerta no va en la pared de la calle")


static func _move_door(t) -> void:
	var sim := _hall(t)
	var layout := sim.layout
	t.check(RoomPresets.place(sim, "banos_mujeres", Vector2i(4, 3)) == "", "unos baños")
	var rect := Rect2i(4, 3, 4, 3)
	var from: Vector2i = RoomDoor.existing(layout, rect)[0]
	layout.walls[from]["abertura"] = "vaiven"
	sim.free_build = false
	var to: Vector2i = RoomDoor.options(layout, rect).filter(func(e: Vector2i): return e != from)[0]
	var money := sim.finances.money
	t.check(RoomDoor.pick(layout, Vector2(5, 4)).get("puerta", RoomDoor.NONE) == from, "tocando dentro de la habitación se coge su puerta")
	t.check(RoomDoor.move(sim, rect, from, to) == "", "la puerta se cambia de sitio")
	t.check(RoomDoor.existing(layout, rect) == [to] and layout.walls[from]["tipo"] == "pared", "y el hueco viejo se tapia")
	t.check(layout.walls[to]["abertura"] == "vaiven", "es la misma puerta")
	t.check(is_equal_approx(sim.finances.money, money - RestaurantSim.WALL_PRICE), "cuesta un tramo de pared")
	t.check(RoomDoor.move(sim, rect, to, EdgeGrid.edge_between(Vector2i(4, 3), Vector2i(4, 2))) != "", "detrás de un inodoro no puede ir")
	t.check(RoomDoor.existing(layout, rect) == [to], "y entonces se queda como estaba")
	t.check(RoomDoor.pick(layout, Vector2(0, 0)).is_empty(), "en medio de la sala no hay puerta que coger")


## El despacho que se equipa solo mete también la silla, sea del tamaño que sea.
static func _office_fits_its_walls(t) -> void:
	for size: Vector2i in [Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 3)]:
		var sim := _hall(t)
		var far: Vector2i = sim.layout.size - size
		for origin in [far, far / 2, Vector2i(far.x, 0)]:
			var wrong := sim.create_room("despacho", origin, origin + size - Vector2i.ONE, { "equipo": true, "paredes": true })
			if wrong == "":
				wrong = _wrong(sim, sim.layout.room_at(origin))
			t.check(wrong == "", "despacho de %s en %s: todo dentro y con puerta (%s)" % [size, origin, wrong])


static func _bar(t) -> void:
	var sim := _hall(t)
	var layout := sim.layout
	t.check(RoomPresets.place(sim, "barra", Vector2i(4, 3)) == "", "una barra de bar")
	var post: Vector2i = layout.bar_posts()[0]
	t.check(post.y == 3, "quien sirve se pone detrás del mostrador (%s)" % post)
	var room := layout.room_at(Vector2i(4, 3))
	for stool in layout.furniture_in(room, "taburete"):
		var near := layout.furniture_in(room, "barra_bar").any(func(f: Dictionary): return (f["celda"] - stool["celda"]).length_squared() == 1)
		t.check(near, "el taburete de %s está pegado al mostrador" % stool["celda"])


## El caso que se vio en el móvil: el despacho con la silla fuera, un hueco y sin puerta.
static func _review(t) -> void:
	var sim := _hall(t)
	var layout := sim.layout
	for x in [2, 6]:
		RoomPresets.place(sim, "despacho", Vector2i(x, 3))
	t.check(layout.rooms.size() == 2 and RoomReview.pending(sim).is_empty(), "las habitaciones recién hechas están bien")
	sim.free_build = false
	t.check(DebugActions.spoil_office(sim).begins_with("Despacho estropeado"), "se estropea un despacho")
	var pending := RoomReview.pending(sim)
	t.check(pending.size() == 1, "la revisión encuentra uno (%d)" % pending.size())
	if pending.is_empty():
		return
	var room: Dictionary = pending[0]
	t.check(RoomReview.issues(sim, room).size() == 3, "con la silla fuera, un hueco y sin puerta (%s)" % [RoomReview.issues(sim, room)])
	var cost := RoomReview.cost(sim, room)
	var money := sim.finances.money
	sim.finances.money = 0.0
	t.check(RoomReview.fix(sim, room) != "" and RoomReview.pending(sim).size() == 1, "sin dinero no se arregla")
	sim.finances.money = money
	var result := RoomReview.fix(sim, room)
	t.check(result == "" and RoomReview.pending(sim).is_empty(), "y lo arregla (%s)" % result)
	t.check(_wrong(sim, room) == "", "con todo dentro, sin huecos y con puerta (%s)" % _wrong(sim, room))
	var desk: Dictionary = layout.furniture_in(room, "ordenador")[0]
	var chair := RoomReview.use_cell(layout, "ordenador", desk["celda"], desk["rot"])
	t.check(RoomDoor.inner_cell(room["rect"], RoomDoor.existing(layout, room["rect"])[0]) != chair, "la puerta no se abre encima de la silla")
	t.check(cost > 0.0 and is_equal_approx(sim.finances.money, money - cost), "por lo que decía (%d €)" % int(cost))
	# Un cuarto abierto a propósito se respeta.
	for e in RoomDoor.existing(layout, room["rect"]):
		sim.demolish_inner([e])
	t.check(RoomReview.issues(sim, room).is_empty(), "un hueco de paso en vez de puerta vale (%s)" % [RoomReview.issues(sim, room)])


## La situación del menú de pruebas: caben todas y solo falla el despacho.
static func _debug_scenario(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var biggest: String = data.locales.keys()[-1]
	data.free()
	var sim := _hall(t, biggest)
	var said := DebugActions.all_rooms(sim)
	t.check(said.contains("Despacho estropeado") and sim.layout.rooms.size() == RoomPresets.catalog().size(), "en el local más grande caben todas (%s)" % said)
	t.check(RoomReview.pending(sim).size() == 1, "y solo hay una que arreglar")
	for room in RoomReview.pending(sim):
		var result := RoomReview.fix(sim, room)
		t.check(result == "" and _wrong(sim, room) == "", "que se arregla con «Revisar» (%s%s)" % [result, _wrong(sim, room)])


## Las puertas de dentro están cerradas, se abren cuando alguien va a cruzarlas y se cierran.
static func _doors_open_by_themselves(t) -> void:
	var sim := _hall(t)
	RoomPresets.place(sim, "despacho", Vector2i(4, 3))
	var rect := Rect2i(4, 3, 2, 2)
	var door: Vector2i = RoomDoor.existing(sim.layout, rect)[0]
	var inner := RoomDoor.inner_cell(rect, door)
	var outer := RoomDoor.outer_cell(rect, door)
	var mover: Mover = sim.manager.mover
	mover.path.clear()
	t.check(not DoorLeaves.crossings(sim).has(door), "sin nadie que pase, la puerta sigue cerrada")
	mover.last_cell = outer
	mover.path.assign([inner])
	t.check(DoorLeaves.crossings(sim).has(door), "quien va a cruzarla la abre")
	var node := Node3D.new()
	var nodes: Array[Node3D] = [node]
	var leaves := DoorLeaves.new(sim)
	leaves.add(door, nodes, Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, 82.0)
	leaves.update(1.0)
	t.check(absf(rad_to_deg(node.rotation.y)) > 80.0, "gira la hoja (%.0f°)" % rad_to_deg(node.rotation.y))
	mover.last_cell = inner
	mover.path.clear()
	leaves.update(0.1)
	t.check(absf(rad_to_deg(node.rotation.y)) > 80.0, "no se cierra encima")
	leaves.update(1.0)
	t.check(absf(node.rotation.y) < 0.01, "y se cierra detrás")
	node.free()
