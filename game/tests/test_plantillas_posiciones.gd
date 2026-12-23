extends RefCounted
## Las plantillas se prueban con dinero, sobre césped y en un edificio ya pagado.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var lot := RestaurantSim.new(data.sim_data("universitario", "pequeno"), 660, 3)
	var hall: RestaurantSim = t.built(RestaurantSim.new(data.sim_data("universitario", "alargado"), 660, 3))
	data.free()
	var catalog := RoomPresets.catalog()
	for i in catalog.size():
		# La geometría es barata. Repartimos las compras entre los cuatro giros
		# para no repetir el barrido de test_habitaciones.gd con cada local.
		var sim := lot if i % 2 == 0 else hall
		var last := sim.layout.size - Vector2i.ONE
		var points := [Vector2i.ZERO, Vector2i(last.x, last.y / 2), last, Vector2i(0, 4)]
		for turns in 4:
			var size := RoomPresets.size_of(catalog[i], turns)
			var rect := RoomStamp.centered_rect(sim.layout, size, points[turns])
			var name := "%s, giro %d en %s" % [catalog[i]["id"], turns, rect.position]
			t.check(rect.has_point(points[turns]) and Rect2i(Vector2i.ZERO, sim.layout.size).encloses(rect), name + " se ajusta al borde")
			var outside := sim.layout.size - size + Vector2i.RIGHT
			var reason: String = RoomPresets.plan(sim, catalog[i]["id"], outside, turns)["problema"]
			t.check(reason != "" and RoomPresets.place(sim, catalog[i]["id"], outside, turns) == reason, name + " no puede sobresalir una casilla")
			if turns == i % 4:
				_buy(t, sim, catalog[i], rect, turns, name)
	_budget(t, lot)
	_existing(t, hall)
	_access(t, hall)


static func _buy(t, sim: RestaurantSim, preset: Dictionary, rect: Rect2i, turns: int, name: String) -> void:
	var layout := sim.layout
	var before := sim.snapshot()
	var plan := RoomPresets.plan(sim, preset["id"], rect.position, turns)
	t.check(sim.snapshot() == before and plan["rect"] == rect, name + " no cambia el local al previsualizar")
	var reason := RoomPresets.place(sim, preset["id"], rect.position, turns)
	t.check(plan["problema"] == "" and reason == "", "%s debe caber (%s, %s)" % [name, plan["problema"], reason])
	if reason == "":
		var room := layout.room_at(rect.position)
		t.check(room["tipo"] == preset["uso"] and layout.room_ready(room) and layout.accessibility_problem() == "", name + " funciona")
		var items: Array[Dictionary] = []
		var cost := WallPlan.border_cost(plan)
		for f in layout.furniture:
			items.append({ "tipo": f["tipo"], "celda": f["celda"], "rot": f["rot"] })
			cost += sim.furniture_price(f["tipo"])
			t.check(sim.resale_value(f["uid"]) == sim.furniture_price(f["tipo"]), name + " devuelve el precio de compra en esta reforma")
		for c in room["suelo_anterior"]:
			cost += layout.floor_catalog[layout.floors[c]]["precio"]
		t.check(items == plan["equipo"], name + " muestra también los adornos que se pagan")
		t.check(cost == plan["coste"] and is_equal_approx(before["money"] - sim.finances.money, cost), name + " cobra lo presupuestado")
		if sim.room_has_walls(preset["uso"]):
			t.check(RoomDoor.existing(layout, rect) == [plan["puerta"]] and RoomDoor.has_access(layout, rect), name + " tiene la puerta prevista y se puede entrar")
		elif preset["uso"] == "terraza" and rect.position == Vector2i.ZERO:
			t.check(plan["bordes"].size() == rect.size.x + rect.size.y and plan["bordes"].all(func(e): return layout.walls[e].get("barandilla", false)), name + " completa la barandilla de la esquina")
		t.check(sim.remove_room_at(rect.position) == "" and layout.floors == before["floors"], name + " devuelve el suelo original al derribar")
	sim.restore(before)


static func _budget(t, sim: RestaurantSim) -> void:
	var at := Vector2i.ZERO
	sim.finances.money = 0.0
	var before := sim.snapshot()
	var bare := RoomPresets.plan(sim, "despacho", at)
	t.check(bare["problema"] != "" and RoomPresets.place(sim, "despacho", at) == bare["problema"] and sim.snapshot() == before, "Sin dinero no se cobra ni queda media obra")
	sim.finances.money = bare["coste"]
	var plan := RoomPresets.plan(sim, "despacho", at)
	t.check(plan["equipo"].size() == 1 and RoomPresets.place(sim, "despacho", at) == "" and sim.finances.money == 0.0, "Con el importe justo no se cargan adornos")
	sim.restore(before)
	sim.free_build = true
	sim.finances.money = -1.0
	t.check(RoomPresets.place(sim, "despacho", at) == "" and sim.finances.money == -1.0, "La obra gratuita se permite también en números rojos")
	sim.free_build = false
	t.check(sim.layout.furniture.all(func(f): return sim.resale_value(f["uid"]) == 0.0), "Devolver lo gratuito no da dinero")


static func _existing(t, sim: RestaurantSim) -> void:
	var before := sim.snapshot()
	t.check(sim.buy_furniture("mesa_2", Vector2i(5, 4), 0) == "", "Mesa junto a la zona de tapeo")
	t.check(RoomPresets.plan(sim, "altas", Vector2i(1, 3))["problema"] != "", "El nuevo comedor no se lleva una silla de la mesa vecina")
	sim.restore(before)
	var at := Vector2i(3, 2)
	var wall := 2 * at + Vector2i.UP
	t.check(sim.build_inner([wall], "pared") == "" and RoomPresets.place(sim, "altas", at) == "", "Zona de tapeo junto a un tabique existente")
	var demo := RoomDemolition.plan(sim, at)
	t.check(demo["paredes"].is_empty() and demo["suelo"].has(at), "Al quitar el rincón se retira su madera y se conserva el tabique")
	sim.restore(before)
	var rect := Rect2i(at, Vector2i(2, 2))
	t.check(sim.build_inner(EdgeGrid.rect_border(rect), "pared") == "", "Cuatro tabiques sin puerta")
	var before_plan := sim.snapshot()
	var plan := RoomPresets.plan(sim, "despacho", at)
	t.check(sim.snapshot() == before_plan, "El plano deja intactos los tabiques existentes")
	t.check(plan["problema"] == "" and plan["bordes"].is_empty() and WallPlan.border_cost(plan) == RestaurantSim.DOOR_PRICE, "El despacho aprovecha los cuatro tabiques y presupuesta solo la puerta del cerramiento")
	t.check(RoomPresets.place(sim, "despacho", at) == "" and RoomDoor.has_access(sim.layout, rect), "Se llega al ordenador de la habitación ya cerrada")
	sim.restore(before)


static func _access(t, sim: RestaurantSim) -> void:
	var pocket := Vector2i(5, 4)
	var at := pocket - Vector2i(2, 2)
	var blocked := 2 * pocket + Vector2i.UP
	t.check(sim.build_inner([2 * pocket + Vector2i.LEFT, 2 * pocket + Vector2i.RIGHT, 2 * pocket + Vector2i.DOWN], "pared") == "", "Rincón con una única salida")
	var plan := RoomPresets.plan(sim, "despensa", at)
	t.check(plan["problema"] == "" and plan["puerta"] != blocked, "La puerta automática evita el rincón sin salida")
	t.check(RoomPresets.plan(sim, "despensa", at, 0, blocked)["problema"] != "", "Una puerta manual sin acceso no se cambia a escondidas")
	sim.manager.mover = Mover.new(pocket)
	var before := sim.snapshot()
	var reason := RoomPresets.place(sim, "despensa", at, 0, plan["puerta"])
	t.check(reason != "" and sim.snapshot() == before, "La despensa no puede encerrar a quien esté en el rincón contiguo")
