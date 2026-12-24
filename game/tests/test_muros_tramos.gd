extends RefCounted
## El plano, el precio y la obra tienen que coincidir también al mezclar
## puertas, vallas, medianeras y huecos en un único gesto.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var start: Dictionary = data.sim_data("universitario", "mediano")
	data.free()
	_segments(t, start)
	_demolition(t, t.built(RestaurantSim.new(start, 720, 72)))
	_surround(t, t.built(RestaurantSim.new(start, 720, 73)))
	_shared(t, t.built(RestaurantSim.new(start, 720, 74)))
	_obstacles(t, t.built(RestaurantSim.new(start, 720, 75)))
	_uses(t, start)


static func _segments(t, start: Dictionary) -> void:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 71))
	var layout := sim.layout
	var line := EdgeGrid.line_edges(Vector2i(5, 5), Vector2i(13, 5))
	var door: Vector2i = line[1]
	t.check(sim.build_inner([line[0], line[0]], "pared") == "" and sim.inner_cost(line, "pared") == 3 * RestaurantSim.WALL_PRICE,
			"El presupuesto descuenta el tramo que ya estaba levantado")
	var cash := sim.finances.money
	t.check(sim.build_inner(line, "pared") == "" and cash - sim.finances.money == 3 * RestaurantSim.WALL_PRICE,
			"El trazo se completa abonando solo lo que faltaba")
	t.check(sim.change_wall(door, "estilo", "azul") == "" and sim.build_inner(line, "barandilla") == ""
			and layout.walls[door].estilo == "azul", "La valla baja conserva el color del tabique")
	t.check(not layout.can_step(Vector2i(3, 2), Vector2i(3, 3)) and sim.inner_cost(line, "barandilla") == 0,
			"La valla divide el espacio y no se puede volver a pagar")
	var view := RoomFinishes.new()
	view.sim = sim
	t.check(view._terrace_edge(door) == "terraza", "En el interior el separador se ve como una valla baja")
	view.free()
	var before := sim.snapshot()
	t.check(sim.change_wall(door, "abertura", "ventanal") != "" and sim.change_wall(door, "adorno", "aplique") != ""
			and before == sim.snapshot(), "Colgar o abrir una ventana exige volver a levantar el muro")
	t.check(sim.build_inner([door], "puerta") == "" and sim.change_wall(door, "puerta", "vaiven") == ""
			and layout.walls[door].get("sobre_barandilla", false), "El paso recuerda de qué material era el cierre")
	before = sim.snapshot()
	for kind in ["pared", "barandilla"]:
		t.check(sim.build_inner([door], kind) != "" and sim.inner_cost([door], kind) == 0 and before == sim.snapshot(),
				"Un toque no tapia accidentalmente la puerta con " + kind)
	cash = sim.finances.money
	t.check(sim.build_inner(line, "pared") == "" and cash - sim.finances.money == 3 * RestaurantSim.WALL_PRICE
			and layout.walls[door].abertura == "vaiven", "Subir el resto de la valla respeta la puerta y su modelo")
	var restored := SaveGame.restore(start, SaveGame.from_bytes(SaveGame.to_bytes(SaveGame.serialize(sim, sim.minutes))))
	cash = restored.finances.money
	t.check(restored.build_inner([door], "tapiar") == "" and cash - restored.finances.money == RestaurantSim.WALL_PRICE,
			"Cerrar el hueco cuesta un tramo incluso tras recargar")
	var seg: Dictionary = restored.layout.walls[door]
	t.check(seg.get("barandilla", false) and not seg.has("sobre_barandilla") and seg.abertura == "" and seg.estilo == "azul",
			"Se recupera la valla pintada, sin el modelo de la hoja")
	before = restored.snapshot()
	t.check(restored.build_inner([door], "tapiar") != "" and before == restored.snapshot(), "Cerrar dos veces no vuelve a cobrar")


static func _demolition(t, sim: RestaurantSim) -> void:
	var line := EdgeGrid.line_edges(Vector2i(5, 5), Vector2i(13, 5))
	var entry := WallPlan.front_edge(sim.layout.door_rows[0])
	t.check(sim.build_inner([line[0], line[1]], "pared") == "" and sim.build_inner([line[1]], "puerta") == ""
			and sim.change_wall(line[0], "abertura", "ventana") == "" and sim.build_inner([line[2]], "barandilla") == "",
			"Un trazo atraviesa una ventana, puerta, valla y hueco libre")
	var before := sim.snapshot()
	var edges := line + [line[2], entry]
	var plan := WallPlan.demolition_plan(sim, edges)
	var refund := (2 * RestaurantSim.WALL_PRICE + RestaurantSim.DOOR_PRICE) * RestaurantSim.RESALE_FRACTION
	t.check(plan.problema == "" and plan.bordes == line.slice(0, 3) and plan.reembolso == refund
			and plan.puertas == 1 and plan.barandillas == 1 and plan.acabados == 1 and before == sim.snapshot(),
			"El plano de derribo excluye los huecos, repeticiones y entrada y avisa de los acabados")
	t.check(sim.demolish_inner(edges) == "" and sim.finances.money - before.money == refund
			and plan.bordes.all(func(e): return not sim.layout.walls.has(e)), "El derribo por tramos coincide con lo presupuestado")
	before = sim.snapshot()
	t.check(sim.demolish_inner(edges) != "" and sim.demolish_inner([entry]) != "" and before == sim.snapshot(),
			"Ni el hueco de la entrada ni un segundo derribo dan dinero")
	sim.free_build = true
	t.check(sim.build_inner(line, "barandilla") == "" and WallPlan.demolition_plan(sim, line).reembolso == 0
			and sim.demolish_inner(line) == "" and sim.finances.money == before.money, "En modo libre no se genera dinero")
	var fixed := RestaurantSim.new(t.load_data(), 720, 76)
	var shell := [WallPlan.back_edge(2)]
	before = fixed.snapshot()
	t.check(WallPlan.demolition_plan(fixed, shell).problema != "" and fixed.demolish_inner(shell) != "" and fixed.snapshot() == before,
			"La estructura fija del restaurante clásico no se puede tirar")


static func _surround(t, sim: RestaurantSim) -> void:
	var layout := sim.layout
	var rect := Rect2i(4, 4, 3, 3)
	var at := rect.position
	var door := Vector2i(8, 7)
	var second := Vector2i(12, 13)
	t.check(sim.surround_plan(at).problema != "" and sim.open_surround_plan(at).problema != "",
			"Rodear y abrir indican que falta elegir una habitación")
	t.check(sim.plan_open_room(rect, true).problema == "" and sim.paint_floor([at], "tarima").problema == "",
			"Se marca una zona abierta con suelo propio")
	var room := layout.room_at(at)
	var before := sim.snapshot()
	var plan := sim.surround_plan(at, door)
	t.check(plan.problema == "" and plan.rect == rect and plan.puerta == door and plan.puertas.has(second)
			and plan.coste == 11 * RestaurantSim.WALL_PRICE + RestaurantSim.DOOR_PRICE and before == sim.snapshot(),
			"Antes de cobrar se muestran el precio, la puerta elegida y las alternativas")
	t.check(sim.build_inner(EdgeGrid.rect_border(rect), "barandilla") != "" and before == sim.snapshot(),
			"No se puede aislar la zona marcada aunque esté vacía")
	t.check(sim.surround_room(at, door) == "" and before.money - sim.finances.money == plan.coste
			and not room.get("abierta", false) and layout.floors[at] == "tarima" and RoomDoor.has_access(layout, rect),
			"Rodear cierra la zona con paso y conserva la tarima")
	before = sim.snapshot()
	t.check(sim.surround_room(at) != "" and sim.build_inner([door], "tapiar") != "" and before == sim.snapshot(),
			"No se paga dos veces el mismo contorno ni se tapia la única salida")
	t.check(sim.build_inner([second], "puerta") == "" and sim.build_inner([door], "tapiar") == ""
			and layout.walls[door].tipo == "pared", "Una segunda salida permite cerrar el primer hueco")
	t.check(sim.demolish_inner([second]) == "" and not layout.walls.has(second) and layout.room_at(at).id == room.id,
			"Tirar una puerta deja un paso libre sin perder la habitación")
	before = sim.snapshot()
	t.check(sim.build_inner([second], "pared") != "" and before == sim.snapshot(),
			"Tras el derribo tampoco se puede levantar una pared en el único paso de la habitación")
	plan = sim.surround_plan(at, second)
	t.check(plan.coste == RestaurantSim.DOOR_PRICE and sim.surround_room(at, second) == "",
			"Restituir solo una puerta aprovecha todas las paredes")
	t.check(sim.demolish_inner(EdgeGrid.rect_border(rect)) == "" and room.get("abierta", false)
			and layout.floors[at] == "tarima", "Desmontar el contorno libera la zona y conserva el suelo")
	sim.finances.money = 0.0
	before = sim.snapshot()
	plan = sim.surround_plan(at)
	t.check(plan.problema != "" and sim.surround_room(at) == plan.problema and before == sim.snapshot(),
			"Sin presupuesto se rechaza la obra entera y el plano explica por qué")


static func _shared(t, sim: RestaurantSim) -> void:
	var layout := sim.layout
	var left := Rect2i(1, 0, 3, 3)
	var middle := Rect2i(4, 0, 3, 3)
	var right := Rect2i(7, 0, 3, 3)
	var at := middle.position
	for rect in [left, middle, right]:
		t.check(LotBuilder.build_room(sim, rect, Vector2i(2 * rect.position.x + 2, 5)) == "",
				"Sala con puerta propia junto al muro de fondo %s" % rect)
	var before := sim.snapshot()
	var plan := sim.open_surround_plan(at)
	t.check(plan.problema == "" and plan.bordes.size() == 3 and plan.puertas == 1
			and plan.bordes.all(func(e): return e.y == 5) and sim.snapshot() == before,
			"Abrir solo retira los tres tramos propios, sin las medianeras ni el exterior")
	t.check(sim.open_surround(at) == "" and sim.finances.money - before.money == plan.reembolso
			and layout.room_at(at).get("abierta", false) and RoomReview.is_walled(layout, middle),
			"La sala queda marcada como abierta aunque sus vecinas necesiten los dos tabiques")
	t.check(RoomReview.gaps(layout, left).is_empty() and RoomReview.gaps(layout, right).is_empty()
			and layout.walls.has(WallPlan.back_edge(5)) and sim.open_surround(at) != "",
			"Volver a abrir no desmonta el perímetro ni los cuartos contiguos")
	t.check(sim.surround_room(at) == "" and not layout.room_at(at).get("abierta", false)
			and RoomDoor.has_access(layout, middle), "Al rodear otra vez se recuerda el cierre y se abre una salida")
	t.check(sim.buy_furniture("estanteria_despensa", at, 0) == "" and layout.room_at(at).tipo == "almacen",
			"La sala pasa a ser una despensa")
	before = sim.snapshot()
	t.check(sim.open_surround(at) != "" and sim.build_inner([Vector2i(8, 5)], "barandilla") != "" and sim.snapshot() == before,
			"Una despensa conserva sus muros ante la apertura de sala y la valla")


static func _obstacles(t, sim: RestaurantSim) -> void:
	var layout := sim.layout
	var at := Vector2i(6, 6)
	t.check(sim.buy_furniture("mesa_2", at, 0) == "", "Mesa de dos en mitad de la sala")
	var wall := Vector2i(8, 5)
	var seat := EdgeGrid.edge_between(at, layout.tables[0].seats[0])
	var before := sim.snapshot()
	for kind in ["pared", "barandilla"]:
		t.check(sim.build_inner([wall, seat], kind) != "" and before == sim.snapshot(),
				"Una silla al otro lado de la división bloquea el trazo completo de " + kind)
		var person := Vector2i(9, 8)
		var border := EdgeGrid.rect_border(Rect2i(person, Vector2i.ONE))
		t.check(WallPlan.build_problem(layout, border, kind, [person]) != "" and before == sim.snapshot(),
				"No se puede encerrar a una persona con " + kind)
	t.check(sim.build_inner([wall], "pared") == "" and sim.change_wall(wall, "abertura", "ventanal") == "",
			"Muro con ventanal en el interior")
	before = sim.snapshot()
	t.check(sim.build_inner([Vector2i(6, 5), wall], "barandilla") != "" and before == sim.snapshot(),
			"El trazo no se inicia si una de sus vallas quitaría un ventanal")
	var back := WallPlan.back_edge(2)
	t.check(sim.build_inner([back], "barandilla") == "" and layout.walls[back].get("barandilla", false)
			and sim.build_inner([back], "pared") == "" and not layout.walls[back].get("barandilla", false),
			"El fondo libre se puede abrir a la vista o volver a cubrir por tramos")


static func _uses(t, start: Dictionary) -> void:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 77))
	var layout := sim.layout
	var deck := Rect2i(1, 0, 4, 3)
	var side := WallPlan.back_edge(2)
	t.check(RoomRemodel.plan(sim, 0, deck, "terraza", RoomDoor.NONE, true).problema == ""
			and WallPlan.is_railing(layout, side), "Una terraza en el edificio sustituye el muro de fondo por una valla")
	var before := sim.snapshot()
	t.check(sim.surround_room(deck.position) != "" and sim.open_surround(deck.position) != ""
			and sim.change_wall(side, "abertura", "ventanal") != "" and sim.snapshot() == before,
			"Una terraza solo se cierra cambiando su uso. No se le cobra un falso muro ni un ventanal")
	var bar := Rect2i(5, 5, 4, 4)
	var at := bar.position + Vector2i.ONE
	t.check(sim.plan_open_room(bar, true).problema == "" and sim.buy_furniture("barra_bar", at, 0) == ""
			and layout.room_at(at).tipo == "barra", "El mostrador da uso de barra a una zona abierta")
	var furniture := layout.furniture.duplicate(true)
	t.check(sim.surround_room(at) == "" and sim.open_surround(at) == "" and layout.room_at(at).get("abierta", false)
			and layout.room_at(at).tipo == "barra" and layout.furniture == furniture,
			"Se puede cerrar y volver a abrir la barra sin perder el puesto ni cambiar el uso")
