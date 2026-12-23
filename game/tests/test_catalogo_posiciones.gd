extends RefCounted
## Catálogo completo. En cada giro se ajusta la huella al borde contando sillas,
## celdas de uso y la dirección de salida del pase. Las zonas se dibujan a mano.
## Con --catalogo-completo se prueban los nueve anclajes en cada giro.
## Con --local=salon se puede repetir la matriz en otro tamaño de local.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var local := "mediano"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--local="):
			local = arg.trim_prefix("--local=")
	var start: Dictionary = data.sim_data("universitario", local)
	data.free()
	var sim := RestaurantSim.new(start, 720, 42)
	# Dejar libres las cuatro esquinas, incluida la de la entrada de serie.
	t.check(sim.move_door(5) == "" and LotBuilder.raise_building(sim) == "", "Preparar el solar para probar el catálogo")
	var empty := sim.snapshot()
	var n := 0
	var full := "--catalogo-completo" in OS.get_cmdline_user_args()
	for tipo in sim.layout.catalog:
		sim.restore(empty)
		n += _exercise(t, sim, tipo, full)
	print("Catálogo · %d piezas, cuatro giros, %d posiciones" % [sim.layout.catalog.size(), n])
	if local != "mediano":
		return  # Las pruebas de conjunto utilizan las coordenadas del local mediano.
	sim.restore(empty)
	_overhead(t, sim)
	sim.restore(empty)
	_four_burners(t, sim, start)
	sim.restore(empty)
	_old_stoves(t, sim, start)


static func _exercise(t, sim: RestaurantSim, tipo: String, full: bool) -> int:
	var layout := sim.layout
	var def: Dictionary = layout.catalog[tipo]
	var purpose: String = "cocina" if def.get("zona", "") == "Cocina" and tipo != "cafetera" else def.get("solo_en", "")
	var area := Rect2i(Vector2i.ZERO, layout.size)
	if purpose != "":
		area = Rect2i(3, mini(3, layout.size.y - 8), 7, 7)
		t.check(sim.plan_open_room(area, true)["problema"] == "", "Delimitar una zona para " + tipo)
		# La campana y los carteles se cuelgan cuando la zona ya tiene uso.
		if def.get("techo", false):
			var first := "fogon" if purpose == "cocina" else "lavabo"
			t.check(sim.buy_furniture(first, area.get_center(), 0) == "", "Equipar antes de colgar " + tipo)
	var budget := sim.finances.money
	var uid := -1
	var count := 0
	for rot in 4:
		var positions := _anchors(layout, tipo, area, rot)
		if not full:
			# Una posición por giro. Centro, borde y esquinas opuestas. El pase
			# necesita bordes hacia la sala en las cuatro orientaciones.
			var index: int = [3, 0, 6, 2][rot] if def.get("pase", false) else [4, 3, 8, 0][rot]
			positions = [positions[index]]
		for cell in positions:
			var title := "%s, giro %d, en %s" % [tipo, rot, cell]
			if uid < 0:
				t.check(sim.build_problem(tipo, cell, rot) == "", "Compra prevista de " + title)
			var result := sim.buy_furniture(tipo, cell, rot) if uid < 0 else sim.move_furniture(uid, cell, rot)
			t.check(result == "", "%s debería caber. %s" % [title, result])
			if result != "":
				continue
			if uid < 0:
				uid = layout.furniture.back()["uid"]
			var applied := layout.furniture_by_uid(uid)
			t.check(applied["celda"] == cell and applied["rot"] == rot and applied["tipo"] == tipo
					and is_equal_approx(sim.finances.money, budget - sim.furniture_price(tipo)), "Mover sin volver a cobrar " + title)
			if purpose != "":
				t.check(layout.room_at(cell)["tipo"] == purpose, "Uso de la zona al colocar " + title)
			if def.get("tipo", "") == "mesa":
				var table := layout.table_for(uid)
				t.check(not layout.find_path(layout.reception_cell, table.service_cell).is_empty(),
						"El camarero puede atender " + title)
			count += 1
		var before := sim.snapshot()
		t.check(uid >= 0 and sim.move_furniture(uid, Vector2i(-1, 0), rot) != "" and sim.snapshot() == before,
				"Ningún giro de %s puede salirse del solar ni cambiar la caja al fallar" % tipo)
		t.check(layout.furniture_problem() == "", "Tras girar %s se mantienen los accesos" % tipo)
	return count


static func _anchors(layout: RestaurantLayout, tipo: String, area: Rect2i, rot: int) -> Array[Vector2i]:
	var def: Dictionary = layout.catalog[tipo]
	var fp := layout.footprint(tipo, Vector2i.ZERO, rot)
	var offsets: Array = fp["solid"] + fp["seats"]
	var out: Array[Vector2i] = []
	if def.has("uso"):
		var direction := RestaurantLayout.rotate_cell(RestaurantLayout.v2i(def["uso"]), rot)
		if def.get("pase", false):
			# Solo puede salir por uno de los lados en este giro.
			var radius := area.size.x / 2
			var border := area.get_center() + direction * radius
			var along := Vector2i(-direction.y, direction.x)
			for i in range(-radius, radius + 1):
				out.append(border + along * i)
			return out
		offsets.append(direction)
	var lo := area.position
	var hi := area.end - Vector2i.ONE
	for c in offsets:
		lo = lo.max(area.position - c)
		hi = hi.min(area.end - Vector2i.ONE - c)
	for x in [lo.x, area.get_center().x, hi.x]:
		for y in [lo.y, area.get_center().y, hi.y]:
			# En la fachada se deja libre la recepción y sus casillas inmediatas.
			var front: bool = area.position == Vector2i.ZERO and x == lo.x and y == area.get_center().y
			out.append(Vector2i(x, y + 2 if front else y))
	return out


static func _overhead(t, sim: RestaurantSim) -> void:
	var a := Vector2i(3, 3)
	var b := Vector2i(9, 3)
	for cell in [a, b]:
		t.check(sim.plan_open_room(Rect2i(cell, Vector2i(4, 4)), true)["problema"] == "", "Zona vacía para equipo de techo")
	var layout := sim.layout
	var installed := sim.buy_furniture("campana", a, 0) == ""
	t.check(installed and layout.room_at(a)["tipo"] == "cocina", "Colgar primero la campana define la cocina")
	if not installed:
		return
	var uid: int = layout.furniture.back()["uid"]
	t.check(sim.move_furniture(uid, b, 0) == "" and layout.room_at(a)["tipo"] == RoomUsage.DEFAULT
			and layout.room_at(b)["tipo"] == "cocina", "Mover la última campana libera la cocina anterior")
	t.check(sim.buy_furniture("fogon", b, 0) == "", "Cabe el fogón bajo la campana")
	t.check(sim.move_furniture(layout.furniture.back()["uid"], a, 0) == "" and layout.room_at(b)["tipo"] == "cocina",
			"Al mover el fogón, la campana sigue en una cocina")
	t.check(sim.sell_furniture(uid) == "" and layout.room_at(b)["tipo"] == RoomUsage.DEFAULT, "Se libera la zona al vender la campana")
	t.check(sim.buy_furniture("cartel_mujeres", b, 0) == "" and layout.room_at(b)["tipo"] == "aseos",
			"Colgar el cartel en una zona vacía delimita los baños")


static func _four_burners(t, sim: RestaurantSim, start: Dictionary) -> void:
	var c := Vector2i(3, 3)
	var area := Rect2i(c, Vector2i(5, 4))
	t.check(sim.plan_open_room(area, true)["problema"] == "", "Zona para cocina de cuatro fuegos")
	var cash := sim.finances.money
	t.check(sim.buy_furniture("fogon_4", c, 0) == "" and sim.finances.money == cash - 650, "Comprar cuatro fuegos al mismo precio")
	var uid: int = sim.layout.furniture.back()["uid"]
	t.check(sim.buy_furniture("pase", Vector2i(5, 6), 0) == "" and sim.layout.kitchen_works()
			and sim.layout.room_ready(sim.layout.room_at(c)) and sim.layout.kitchen_capacity == 1, "Cuatro fuegos y pase bastan para cocinar")
	t.check(sim.buy_furniture("nevera", c + Vector2i.DOWN, 0) != "", "El puesto ante los cuatro fuegos queda reservado")
	t.check(sim.buy_furniture("nevera", c + Vector2i.RIGHT, 0) == "" and sim.move_furniture(uid, c, 3) != "",
			"No se puede girar sobre la nevera ni degradar una cocina nueva a auxiliar")
	var saved := SaveGame.serialize(sim, sim.minutes)
	var stove: Dictionary = saved["plano"]["muebles"].front()
	stove.erase("auxiliar")
	var loaded := SaveGame.restore(start, saved)
	t.check(loaded.layout.kitchen_works() and loaded.layout.cook_stations == [c + Vector2i.DOWN],
			"Una partida anterior con hueco delante gana el puesto de cocina")
	stove["rot"] = 3  # La nevera estaba delante cuando este equipo solo mejoraba la capacidad.
	loaded = SaveGame.restore(start, saved)
	t.check(loaded.layout.furniture_problem() == "" and loaded.layout.cook_stations.is_empty()
			and loaded.layout.kitchen_capacity == 1 and not loaded.layout.room_ready(loaded.layout.room_at(c)),
			"La cocina antigua con el puesto ocupado conserva su capacidad sin bloquear el local")
	loaded = SaveGame.restore(start, SaveGame.serialize(loaded, loaded.minutes))
	t.check(loaded.move_furniture(uid, c, 0) == "" and loaded.layout.kitchen_works()
			and loaded.layout.room_ready(loaded.layout.room_at(c)), "Girar el equipo antiguo hacia un hueco habilita el puesto")


static func _old_stoves(t, sim: RestaurantSim, start: Dictionary) -> void:
	var rect := Rect2i(3, 3, 6, 6)
	t.check(LotBuilder.build_room(sim, rect, Vector2i(12, 17)) == "", "Cocina cerrada de una partida anterior")
	t.check(sim.buy_furniture("fogon_4", Vector2i(3, 5), 3) == "" and sim.buy_furniture("fogon", Vector2i(3, 3), 0) == ""
			and sim.buy_furniture("fogon_4", Vector2i(5, 3), 0) == "", "Dos mejoras antiguas y un fogón nuevo")
	var saved := SaveGame.serialize(sim, sim.minutes)
	for f in saved["plano"]["muebles"]:
		if f["tipo"] == "fogon_4":
			f.erase("auxiliar")
			f["rot"] = 2  # Una miraba al puesto del fogón y otra contra el muro norte.
	var loaded := SaveGame.restore(start, saved)
	var layout := loaded.layout
	var station := Vector2i(3, 4)
	t.check(layout.cook_stations == [station] and loaded.kitchen.station_look(station)[1] == "fogon",
			"El cocinero mira el fogón que le corresponde aunque una mejora mire al mismo puesto")
	t.check(layout.furniture_problem() == "" and RoomReview.pending(loaded).is_empty()
			and not WallPlan.furniture_edges(layout).has(Vector2i(10, 5)), "La mejora auxiliar no atraviesa la pared")
	var room := layout.room_at(rect.position)
	var wider := Rect2i(rect.position, rect.size + Vector2i.RIGHT)
	var plan := RoomRemodel.plan(loaded, room["id"], wider, "cocina")
	t.check(plan["problema"] == "", "Se puede ampliar la cocina antigua. " + plan["problema"])
