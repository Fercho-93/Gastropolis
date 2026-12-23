extends RefCounted
## Pruebas sobre la simulación real y el plano que ve el jugador antes de pagar.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var start: Dictionary = data.sim_data("universitario", "mediano")
	data.free()
	_resize(t, start)
	_restore_ground(t, start)
	_terraces(t, start)
	_furniture(t, start)
	_shared_walls(t, start)
	_paint(t, start)
	_patios(t, start)
	_shared_service(t, start)
	_preset_refund(t, start)


## El uso de una zona se deduce de sus muebles. Sigue siendo espacio de clientes.
static func _shared_service(t, start: Dictionary) -> void:
	for item in ["barra_bar", "perchero"]:
		var sim := RestaurantSim.new(start, 720, 5)
		var layout := sim.layout
		var at := Vector2i(5, 4)
		var small := Rect2i(3, 3, 4, 3)
		var large := Rect2i(3, 3, 4, 6)
		t.check(sim.buy_furniture(item, at, 0) == "" and sim.plan_open_room(small, true).problema == ""
				and sim.buy_furniture("mesa_2", Vector2i(5, 7), 0) == "", "Zona de clientes dibujada después del mueble · " + item)
		var room := layout.room_at(at)
		t.check(RoomRemodel.can_change_enclosure(room), "Se conserva la opción de acristalar · " + item)
		var before := sim.snapshot()
		var plan := RoomRemodel.plan(sim, room.id, large, room.tipo)
		t.check(plan.problema == "" and sim.snapshot() == before and RoomRemodel.plan(sim, room.id, large, room.tipo, RoomDoor.NONE, true) == plan,
				"Se puede ampliar sobre una mesa sin vender nada · " + item)
		t.check(RoomRemodel.plan(sim, room.id, large, "galeria", RoomDoor.NONE, true).problema == ""
				and RoomDoor.has_access(layout, large) and layout.tables.size() == 1, "La sala se puede acristalar · " + item)
		var loaded := SaveGame.restore(start, SaveGame.serialize(sim, sim.minutes))
		t.check(loaded.remove_room_at(at) == "" and loaded.layout.furniture_at(at).get("tipo") == item
				and loaded.layout.tables.size() == 1 and loaded.layout.floors[at] == LotPlan.GRASS,
				"Al quitar la zona se recupera el césped y se conservan los muebles independientes · " + item)


static func _preset_refund(t, start: Dictionary) -> void:
	var at := Vector2i(3, 2)
	for id in ["barra", "ropero"]:
		var sim := RestaurantSim.new(start, 720, 5)
		var portions := sim.prepared.capacity() + 2
		t.check(RoomPresets.place(sim, id, at) == "", "Se compra el conjunto · " + id)
		if id == "barra":
			sim.prepared.add("croquetas", portions, 70.0)
			var before := sim.snapshot()
			var first := sim.layout.furniture_at(at + Vector2i.DOWN)
			t.check(sim.sell_problem(first.uid) == "" and sim.remove_room_at(at) != ""
					and sim.snapshot() == before and sim.prepared.count("croquetas") == portions,
					"Quitar un tramo deja sitio para las tapas, pero el derribo completo se frena sin vender nada")
			for i in portions:
				sim.prepared.take("croquetas")
		var saved := SaveGame.serialize(sim, sim.minutes)
		for current in [sim, SaveGame.restore(start, saved)]:
			# Dentro de la misma sesión se conserva lo realmente pagado por el
			# equipo, aunque después se active el modo gratuito.
			current.free_build = current == sim
			var plan := RoomDemolition.plan(current, at)
			var cash: float = current.finances.money
			t.check(plan.muebles.size() == RoomPresets.find(id).equipo.size() and plan.devuelve > 0
					and current.remove_room_at(at) == "" and is_equal_approx(current.finances.money, cash + plan.devuelve),
					"El derribo del conjunto reembolsa el equipo según lo anunciado · " + id)


static func _resize(t, start: Dictionary) -> void:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 5))
	var layout := sim.layout
	var small := Rect2i(3, 3, 4, 3)
	var large := Rect2i(3, 3, 5, 4)
	var wish := Vector2i(8, 11)
	t.check(LotBuilder.build_room(sim, small, wish) == "", "Sala de prueba con puerta al sur")
	var id: int = layout.room_at(small.position)["id"]
	layout.walls[wish]["abertura"] = "vaiven"
	layout.walls[Vector2i(13, 6)]["estilo"] = "vidriado"
	layout.set_floor(layout.zone_floor_cells(small.position), "barro")
	var before := sim.snapshot()
	var p := RoomRemodel.plan(sim, id, large, "comedor")
	t.check(p["problema"] == "" and p["coste"] > 0, "Ampliar una sala da presupuesto (%s)" % p["problema"])
	t.check(sim.snapshot() == before, "La vista previa de reforma no modifica nada")
	sim.finances.money = 0.0
	var denied := RoomRemodel.plan(sim, id, large, "comedor", RoomDoor.NONE, true)
	t.check(denied["problema"] != "" and layout.rooms == before["rooms"] and layout.walls == before["walls"] and layout.floors == before["floors"], "La reforma sin fondos no modifica el local")
	sim.finances.money = before["money"]
	var done := RoomRemodel.plan(sim, id, large, "comedor", RoomDoor.NONE, true)
	t.check(done == p and is_equal_approx(sim.finances.money, before["money"] - p["coste"]), "La reforma coincide con el plano y el presupuesto")
	t.check(layout.room_at(large.end - Vector2i.ONE).get("id") == id and layout.floors[large.end - Vector2i.ONE] == "barro", "Se conserva la identidad y continúa el suelo pintado")
	t.check(not layout.walls.has(wish) and RoomDoor.existing(layout, large) == [Vector2i(8, 13)] and layout.walls[Vector2i(8, 13)]["abertura"] == "vaiven", "La puerta acompaña a su lado sin perder su modelo")
	t.check(layout.walls.get(Vector2i(15, 6), {}).get("estilo") == "vidriado", "La pintura acompaña a la pared desplazada")
	var shrink := RoomRemodel.plan(sim, id, small, "comedor", RoomDoor.NONE, true)
	t.check(shrink["problema"] == "" and layout.room_at(large.end - Vector2i.ONE).is_empty() and not layout.walls.has(Vector2i(15, 6)), "Reducir devuelve espacio a la sala")
	sim.restore(before)
	t.check(before == sim.snapshot(), "Deshacer recupera acabados y caja")


static func _restore_ground(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 5)
	var layout := sim.layout
	var room := Rect2i(3, 3, 4, 3)
	var small := Rect2i(3, 3, 3, 3)
	var corner := room.end - Vector2i.ONE
	sim.paint_floor([room.position], "damero")
	var original := layout.floors.duplicate()
	t.check(LotBuilder.build_room(sim, room) == "", "Habitación con muros sobre césped y una baldosa previa")
	var id: int = layout.room_at(room.position)["id"]
	var before := sim.snapshot()
	t.check(RoomRemodel.plan(sim, id, small, "comedor").problema == "" and sim.snapshot() == before,
			"El plano de reducción mantiene intactos el suelo y la caja")
	t.check(RoomRemodel.plan(sim, id, small, "comedor", RoomDoor.NONE, true).problema == ""
			and layout.floors[corner] == LotPlan.GRASS, "Reducir una habitación devuelve el césped de la franja liberada")
	t.check(RoomRemodel.plan(sim, id, room, "comedor", RoomDoor.NONE, true).problema == ""
			and layout.floors[corner] == LotPlan.SLAB, "Ampliar vuelve a cubrir la franja")
	t.check(sim.remove_room_at(room.position) == "" and layout.floors == original,
			"Derribar tras reformar devuelve el césped y respeta la baldosa")


static func _terraces(t, start: Dictionary) -> void:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 9))
	var layout := sim.layout
	for x in [0, layout.size.x - 5]:
		var rect := Rect2i(x, 2, 5, 4)
		var created := RoomRemodel.plan(sim, 0, rect, "terraza", RoomDoor.NONE, true)
		t.check(created["problema"] == "", "Terraza abierta junto al borde %d" % x)
		var id: int = layout.room_at(rect.position)["id"]
		t.check(sim.buy_furniture("mesa_alta_2", rect.position + Vector2i(2, 1), 0) == "", "Mesa alta en la terraza")
		var table := layout.tables.back() as RestaurantLayout.Table
		t.check(layout.dining_at(table.cell) and not layout.find_path(layout.reception_cell, table.service_cell).is_empty(), "La mesa exterior recibe servicio")
		var outside := layout.zone_floor_cells(Vector2i(6, 2))
		t.check(not outside.has(table.cell) and layout.zone_floor_cells(table.cell).size() == rect.get_area(), "Pintar la sala no altera el suelo de terraza")
		var p := RoomRemodel.plan(sim, id, rect, "galeria", RoomDoor.NONE, true)
		t.check(p["problema"] == "" and RoomDoor.existing(layout, rect).size() == 1 and RoomReview.gaps(layout, rect).is_empty(), "Acristalar crea un recinto con acceso (%s)" % p["problema"])
		t.check(layout.accessibility_problem() == "" and LotPlan.missing(layout).is_empty(), "El mirador mantiene el paso y el edificio completo")
		var loaded := SaveGame.restore(start, SaveGame.serialize(sim, sim.minutes))
		t.check(loaded.layout.room_at(table.cell)["tipo"] == "galeria" and loaded.layout.accessibility_problem() == "", "El mirador se guarda con su mesa y sus caminos")
		var open := RoomRemodel.plan(sim, id, rect, "terraza", RoomDoor.NONE, true)
		t.check(open["problema"] == "" and RoomDoor.existing(layout, rect).is_empty() and layout.table_for(table.uid) != null, "Reabrir conserva la mesa")
		t.check(not layout.can_step(Vector2i(0, 3), Vector2i(-1, 3)), "La barandilla no permite atajos por la cola de la calle")


static func _furniture(t, start: Dictionary) -> void:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 8))
	var layout := sim.layout
	sim.free_build = true
	t.check(RoomPresets.place(sim, "cocina_basica", Vector2i(3, 2)) == "", "Cocina equipada antes de reformar")
	var id: int = layout.room_at(Vector2i(3, 2))["id"]
	var old := sim.snapshot()
	for rect in [Rect2i(4, 2, 2, 3), Rect2i(3, 2, 3, 4), Rect2i(3, 2, 3, 2)]:
		var result := RoomRemodel.plan(sim, id, rect, "cocina", RoomDoor.NONE, true)
		t.check(result["problema"] != "" and sim.snapshot() == old, "La obra respeta el fogón y el pase (%s)" % rect)
	var valid := RoomRemodel.plan(sim, id, Rect2i(3, 2, 5, 3), "cocina", RoomDoor.NONE, true)
	t.check(valid["problema"] == "" and valid["coste"] == 0.0 and layout.kitchen_works(), "Se puede ampliar la cocina equipada por un lado libre (%s)" % valid["problema"])
	t.check(layout.kitchen_buildable.has(Vector2i(7, 2)) and layout.accessibility_problem() == "", "Se puede usar el espacio ganado en cocina")
	t.check(RoomRemodel.plan(sim, 0, Rect2i(1, 2, 3, 3), "terraza")["problema"] != "", "No pisa otras habitaciones")
	t.check(RoomRemodel.plan(sim, 0, Rect2i(0, layout.reception_cell.y - 1, 3, 2), "terraza")["problema"] == "", "La terraza puede incluir el paso de la entrada")


static func _shared_walls(t, start: Dictionary) -> void:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 3))
	sim.free_build = true
	var layout := sim.layout
	var a := Rect2i(4, 2, 3, 3)
	var b := Rect2i(7, 2, 3, 3)
	LotBuilder.build_room(sim, a)
	LotBuilder.build_room(sim, b)
	var id: int = layout.room_at(a.position)["id"]
	var next := Rect2i(4, 2, 2, 3)
	var result := RoomRemodel.plan(sim, id, next, "comedor", RoomDoor.NONE, true)
	t.check(result["problema"] == "" and RoomReview.gaps(layout, b).is_empty() and RoomReview.gaps(layout, next).is_empty(), "Al separar dos salas se conserva el muro compartido")


static func _paint(t, start: Dictionary) -> void:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 15))
	var rect := Rect2i(1, 1, 4, 3)
	LotBuilder.build_room(sim, rect)
	var keys := EdgeGrid.rect_border(rect)
	var old := sim.layout.walls.duplicate(true)
	var unit := sim.wall_part_price("estilo", "vidriado")
	sim.finances.money = unit
	var denied := sim.change_walls(keys, "estilo", "vidriado")
	t.check(denied["tramos"] == 0 and sim.layout.walls == old and sim.finances.money == unit, "Sin dinero para todo el cuarto no se pinta a medias")
	sim.finances.money = unit * keys.size()
	keys.append(keys[0])
	var result := sim.change_walls(keys, "estilo", "vidriado")
	t.check(result["tramos"] == 14 and is_zero_approx(sim.finances.money), "Se paga cada tramo solo una vez")
	t.check(sim.change_walls(keys, "estilo", "vidriado")["tramos"] == 0, "No se vuelve a pagar por la misma pintura")


static func _patios(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 53)
	DebugActions.tapas_bar(sim)
	var layout := sim.layout
	var patio := layout.room_at(Vector2i.ONE)
	var rect: Rect2i = patio["rect"]
	var walls := layout.walls.duplicate(true)
	var enclosed := RoomRemodel.plan(sim, patio["id"], rect, "galeria", RoomDoor.NONE, true)
	t.check(enclosed["problema"] == "" and layout.accessibility_problem() == "", "Con dos terrazas adosadas la puerta evita el paso bloqueado por sillas (%s)" % enclosed["problema"])
	RoomRemodel.plan(sim, patio["id"], rect, "terraza", RoomDoor.NONE, true)
	t.check(layout.walls == walls, "Al volver a abrir la terraza desaparece la separación con el patio vecino")
