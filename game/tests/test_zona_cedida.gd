extends RefCounted
## Un comedor conserva su identidad al ceder parte de su superficie. La
## cocina, sus puestos y sus acabados pertenecen solo al cuarto interior.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var start: Dictionary = data.sim_data("universitario", "mediano")
	data.free()
	_kitchen(t, start)
	_finishes(t, start)
	_service(t, start)
	_limits(t, start)
	_posts(t, start)
	_coverage(t, start)
	_terrace(t, start)
	_preset(t, start)


static func _kitchen(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 71)
	var layout := sim.layout
	var dining := Rect2i(1, 1, 10, 10)
	var kitchen := Rect2i(4, 3, 5, 4)
	t.check(sim.plan_open_room(dining, true).problema == "", "Abrir un comedor de cien casillas")
	var room := layout.room_at(dining.position)
	t.check(layout.room_area(room) == 100 and not layout.room_has_insets(room), "Toda la sala está disponible")
	var before := sim.snapshot()
	var result := sim.create_room("cocina", kitchen.position, kitchen.end - Vector2i.ONE,
			{ "suelo": true, "paredes": true, "equipo": true })
	t.check(result == "", "Se puede construir la cocina sin eliminar ni recortar el comedor · " + result)
	if result != "":
		return
	var inner := layout.room_at(kitchen.position)
	t.check(layout.rooms.size() == 2 and layout.room_area(room) == 80 and layout.room_area(inner) == 20
			and layout.room_cells(room).size() == 80, "Cien casillas se reparten entre 80 de sala y 20 de cocina")
	t.check(not layout.room_contains(room, kitchen.position) and layout.room_contains(inner, kitchen.position)
			and not layout.dining_at(kitchen.position), "Cada casilla tiene un único uso")
	t.check(inner.tipo == "cocina" and room.tipo == "comedor" and layout.kitchen_works() and RoomDoor.has_access(layout, kitchen)
			and layout.accessibility_problem() == "", "El pase puede mirar al comedor original y la cocina sigue accesible · " + sim.last_room_note)
	t.check(layout.furniture_in(room).is_empty() and not layout.furniture_in(inner, "fogon").is_empty(),
			"El fogón de la cocina no da uso al comedor ni se incluye en su equipo")
	t.check(layout.zone_floor_cells(dining.position).size() == 80 and layout.zone_floor_cells(kitchen.position).size() == 20,
			"La pintura por estancia no alcanza a los otros cuartos")
	var after := sim.snapshot()
	t.check(sim.remove_room_at(dining.position) != "" and sim.snapshot() == after,
			"No se puede derribar la sala mientras aloja una cocina")
	t.check(sim.buy_furniture("fogon", Vector2i(2, 2), 0) != "" and sim.snapshot() == after,
			"El comedor que contiene la cocina no se convierte en otra cocina")
	var saved := SaveGame.serialize(sim, sim.minutes)
	var loaded := SaveGame.restore(start, saved)
	for current in [sim, loaded]:
		var plan: RestaurantLayout = current.layout
		var dining_room := plan.room_at(dining.position)
		t.check(dining_room.id == room.id and plan.room_area(dining_room) == 80 and plan.room_at(kitchen.position).tipo == "cocina",
				"Cargar conserva la distribución y el identificador de la sala")
		var refund := RoomDemolition.plan(current, kitchen.position)
		var cash: float = current.finances.money
		var gone: String = current.remove_room_at(kitchen.position)
		t.check(gone == "" and is_equal_approx(cash + refund.devuelve, current.finances.money),
				"Se devuelve solo lo anunciado al quitar el cuarto interior · " + gone)
		t.check(plan.room_at(kitchen.position).id == room.id and plan.room_area(dining_room) == 100
				and plan.rooms.size() == 1 and plan.floors == before.floors and plan.walls == before.walls
				and plan.furniture.is_empty(), "Al derribar se recupera el comedor completo con su mismo suelo")
	sim.restore(after)
	t.check(sim.layout.kitchen_works() and sim.layout.room_area(sim.layout.room_at(dining.position)) == 80,
			"Deshacer el derribo restaura la cocina con todos sus puestos")


static func _finishes(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 72)
	var layout := sim.layout
	var dining := Rect2i(1, 1, 8, 8)
	var first := dining.position
	var corner := first + Vector2i(2, 2)
	var other := dining.end - Vector2i.ONE
	t.check(sim.plan_open_room(dining, true).problema == "" and sim.create_room("almacen", first, corner, {"suelo": true}) == "",
			"Un cuarto puede ocupar una esquina de la sala")
	var room := layout.room_at(other)
	t.check(layout.room_area(room) == 55 and layout.room_at(first).tipo == "almacen", "La esquina no determina la propiedad del resto")
	layout.rooms.reverse()
	t.check(layout.room_contains(room, other) and not layout.room_contains(room, first), "El orden de carga no cambia la propiedad")
	t.check(sim.paint_floor(layout.zone_floor_cells(other), "tarima").problema == "" and layout.floors[first] == "cocina",
			"Pintar el comedor conserva el pavimento de la despensa")
	t.check(sim.paint_floor([first], "barro").problema == "" and sim.remove_room_at(first) == ""
			and layout.floors[first] == "barro" and layout.floors[corner] == LotPlan.SLAB,
			"Se conserva una baldosa repintada y el resto vuelve al suelo del comedor")
	t.check(sim.remove_room_at(other) == "" and layout.floors[first] == "barro" and layout.floors[corner] == LotPlan.GRASS
			and layout.floors[other] == "tarima", "La segunda demolición recupera el césped respetando los dos acabados manuales")


static func _service(t, start: Dictionary) -> void:
	for item in ["barra_bar", "perchero"]:
		var sim := RestaurantSim.new(start, 720, 73)
		var layout := sim.layout
		var all := Rect2i(Vector2i.ZERO, layout.size)
		var c := Vector2i(4, 4)
		var kitchen := Rect2i(7, 3, 4, 4)
		t.check(sim.plan_open_room(all, true).problema == "" and sim.buy_furniture(item, c, 0) == "",
				"Zona de atención en todo el solar · " + item)
		var host := layout.room_at(c)
		var kind: String = host.tipo
		t.check(LotBuilder.build_room(sim, kitchen) == "" and sim.buy_furniture("fogon", kitchen.position + Vector2i.ONE, 0) == ""
				and host.tipo == kind and layout.room_at(kitchen.position).tipo == "cocina", "El uso de cada habitación se deduce por separado · " + item)
		t.check(sim.remove_room_at(kitchen.position) == "" and layout.furniture_at(c).get("tipo") == item
				and layout.room_area(host) == all.get_area(), "La reforma conserva el equipo de atención · " + item)


static func _limits(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 74)
	var layout := sim.layout
	var rect := Rect2i(2, 2, 8, 6)
	var left := Rect2i(2, 2, 4, 6)
	var right := Rect2i(6, 2, 4, 6)
	t.check(sim.plan_open_room(rect, true).problema == "" and sim.plan_open_room(left, true).problema == "",
			"Se puede delimitar una zona de atención más pequeña")
	var child := layout.room_at(left.position)
	var parent := layout.room_at(right.position)
	var before := sim.snapshot()
	for denied in [rect, left, right, Rect2i(3, 3, 2, 2), Rect2i(5, 3, 3, 3), Rect2i(9, 3, 3, 3)]:
		t.check(sim.plan_open_room(denied, true).problema != "" and sim.snapshot() == before,
				"Sin duplicar, solapar, crear terceros niveles ni agotar la sala · " + str(denied))
	t.check(layout.can_inset(parent, Rect2i(2, 2, 5, 6), child.id) and not layout.can_inset(parent, Rect2i(2, 2, 5, 6)),
			"Al redimensionar se libera primero la superficie antigua")
	t.check(sim.buy_furniture("estanteria_despensa", Vector2i(3, 3), 0) == "" and not layout.can_inset(child, Rect2i(2, 2, 2, 2)),
			"Una estancia privada no cede espacio")
	t.check(sim.buy_furniture("mesa_4", Vector2i(8, 5), 0) == "", "Hay una mesa en la sala junto al cuarto interior")
	before = sim.snapshot()
	t.check(sim.plan_open_room(Rect2i(6, 4, 2, 3), true).problema != "" and sim.snapshot() == before, "La reforma no parte una mesa y sus sillas")


static func _posts(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 75)
	var layout := sim.layout
	var at := layout.reception_cell
	for x in 6:
		for y in range(at.y - 3, at.y + 1):
			var c := Vector2i(x, y)
			layout.coverage[c] = LotPlan.BUILDING
			layout.floors[c] = "tarima"
	layout._rebuild()
	t.check(layout.waiter_homes.size() == 4 and layout.waiter_homes.all(func(c): return layout.coverage.has(c))
			and layout.coverage.has(layout.manager_home), "Los puestos de sala y del gestor quedan en el edificio")
	t.check(is_equal_approx(layout._floor_ambience(), float(layout.floor_catalog.tarima.ambiente))
			and is_equal_approx(layout._floor_cleanliness(), float(layout.floor_catalog.tarima.limpieza)),
			"El césped sin urbanizar no rebaja el ambiente ni la limpieza del pavimento interior")


static func _coverage(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 76)
	var layout := sim.layout
	# Franja cubierta, patio y franja de jardín sin acondicionar.
	for x in 11:
		for y in layout.size.y:
			layout.coverage[Vector2i(x, y)] = LotPlan.BUILDING if x < 6 else LotPlan.YARD
			layout.floors[Vector2i(x, y)] = LotPlan.SLAB
	layout._rebuild()
	var garden := Vector2i(12, 4)
	var inside := Vector2i(2, 4)
	var yard := Vector2i(7, 4)
	var before := sim.snapshot()
	for c in [garden, yard]:
		t.check(layout.room_problem("cocina", Rect2i(c, Vector2i(3, 3))).contains("Edificio")
				and LotBuilder.build_room(sim, Rect2i(c, Vector2i(3, 3))).contains("Edificio"),
				"No se construyen cuartos ni cocina en una zona sin techo")
		t.check(RoomPresets.plan(sim, "despensa", c).problema.contains("Edificio")
				and RoomPresets.plan(sim, "bano_pequeno", c).problema.contains("Edificio"),
				"Las plantillas privadas respetan los límites del edificio")
		t.check(sim.buy_furniture("colgante", c, 0).contains("techo") and sim.snapshot() == before,
				"No se cobra por intentar colgar una lámpara sin techo")
	t.check(layout.room_problem("terraza", Rect2i(inside, Vector2i(4, 3))).contains("Patio interior")
			and layout.room_problem("terraza", Rect2i(yard, Vector2i(4, 3))) == ""
			and layout.room_problem("terraza", Rect2i(garden, Vector2i(4, 3))) == "", "La terraza usa el patio o acondiciona el jardín exterior")
	t.check(sim.buy_furniture("mesa_4", garden, 0) != "" and sim.buy_furniture("barra_bar", garden, 0) != ""
			and sim.snapshot() == before, "La zona ajardinada aún no está preparada para el servicio")
	t.check(sim.buy_furniture("mesa_4", yard, 0) == "" and sim.buy_furniture("barra_bar", Vector2i(9, 8), 0) == "",
			"Una barra y una mesa sí admiten servicio en el patio")
	var mixed := Rect2i(3, 7, 5, 3)
	t.check(sim.plan_open_room(mixed, true).problema == "", "Una sala de clientes puede extenderse al patio")
	before = sim.snapshot()
	t.check(sim.buy_furniture("fogon", Vector2i(4, 7), 0).contains("Edificio") and sim.snapshot() == before,
			"Una sola pieza no convierte en cocina una zona parcialmente descubierta")


static func _terrace(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 78)
	var layout := sim.layout
	var lawn := Rect2i(10, 0, 6, layout.size.y)
	for x in 10:
		for y in layout.size.y:
			layout.coverage[Vector2i(x, y)] = LotPlan.BUILDING
	layout.add_room("terraza", lawn)
	var plant := Vector2i(14, 8)
	t.check(sim.buy_furniture("planta_pequena", plant, 0) == "", "Un adorno de jardín puede quedarse fuera de la zona de servicio")
	for tipo in ["mesa_4", "barra_bar"]:
		var at := Vector2i(12, 4)
		var placed := sim.buy_furniture(tipo, at, 0)
		t.check(placed == "", "La terraza permite poner el equipo sobre su suelo · " + tipo)
		if placed != "":
			continue
		var before := sim.snapshot()
		t.check(sim.remove_room_at(plant).contains("jardín") and sim.snapshot() == before,
				"Se conserva la terraza hasta retirar los muebles que perderían apoyo · " + tipo)
		sim.sell_furniture(layout.furniture_at(at).uid)
	t.check(sim.remove_room_at(plant) == "" and layout.furniture_at(plant).get("tipo") == "planta_pequena",
			"El jardín puede recuperar el terreno y sus plantas")


static func _preset(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 77)
	var layout := sim.layout
	var area := Rect2i(2, 1, 10, 10)
	var at := Vector2i(5, 3)
	t.check(sim.plan_open_room(area, true).problema == "", "Comedor de prueba para plantillas y reformas")
	var before := sim.snapshot()
	var preview := RoomPresets.plan(sim, "despensa", at)
	t.check(preview.problema == "" and sim.snapshot() == before, "Previsualizar una despensa dentro no recorta la sala")
	if preview.problema != "":
		return
	t.check(RoomPresets.place(sim, "despensa", at) == "" and layout.room_area(layout.room_at(area.position)) == 100 - preview.rect.get_area(),
			"La plantilla descuenta su superficie una sola vez")
	var child := layout.room_at(at)
	var parent := layout.room_at(area.position)
	var large := Rect2i(at, preview.rect.size + Vector2i.RIGHT)
	var done := RoomRemodel.plan(sim, child.id, large, child.tipo, RoomDoor.NONE, true)
	t.check(done.problema == "" and layout.room_area(parent) == 100 - large.get_area(), "La ampliación solo descuenta las casillas nuevas · " + done.problema)
	before = sim.snapshot()
	t.check(RoomRemodel.plan(sim, parent.id, Rect2i(2, 1, 4, 10), parent.tipo, RoomDoor.NONE, true).problema != ""
			and sim.snapshot() == before, "Reducir el comedor no puede partir la despensa")
	t.check(sim.remove_room_at(at) == "" and layout.room_area(parent) == 100, "La despensa ampliada devuelve toda la superficie")
