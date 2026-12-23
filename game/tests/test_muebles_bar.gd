extends RefCounted
## Las piezas de bar y terraza tienen que seguir funcionando al girar, al combinar
## módulos y durante el servicio. Las dimensiones de las mallas se prueban en test_mobiliario.


static func run(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim: RestaurantSim = t.built(RestaurantSim.new(data.sim_data("universitario", "mediano"), 11 * 60, 127))
	data.free()
	sim.free_build = true
	_bar(t, sim)
	_tables(t, sim)
	_cold_island(t, sim)
	_service(t, sim)


static func _bar(t, sim: RestaurantSim) -> void:
	t.check(RoomPresets.place(sim, "barra", Vector2i(1, 0)) == "", "Cabe la barra junto a la entrada")
	var layout := sim.layout
	var styles := RoomModels.bar_styles(layout)
	t.check(not styles.has(Vector2i(1, 1)) and styles.get(Vector2i(2, 1)) == "barra_vajilla"
			and styles.get(Vector2i(4, 1)) == "barra_tapas", "Un solo tirador, vajilla en medio y tapas al final")
	var targets := RoomModels.stool_targets(layout)
	t.check(targets.get(Vector2i(3, 2)) == Vector2i(3, 1), "Los taburetes miran a su mostrador")
	var uid: int = layout.furniture_at(Vector2i(3, 1))["uid"]
	t.check(sim.sell_furniture(uid) == "", "Se puede quitar un tramo intermedio")
	styles = RoomModels.bar_styles(layout)
	t.check(styles.get(Vector2i(2, 1)) == "barra_tapas" and styles.get(Vector2i(4, 1)) == "barra_corta",
			"Al separar la barra el tramo suelto tiene tirador y vitrina")
	t.check(layout.catalog["barra_bar"]["estilo"] == "barra_bar", "No se altera el modelo del catálogo")


static func _tables(t, sim: RestaurantSim) -> void:
	var origin := Vector2i(4, 6)
	var layout := sim.layout
	# Se conserva una mesa durante la reforma para poder vender las demás.
	t.check(sim.buy_furniture("mesa_2", Vector2i(9, 8), 0) == "", "La sala conserva una mesa de servicio")
	for id in ["mesa_alta_2", "mesa_terraza_2", "mesa_alta_4", "mesa_terraza_4"]:
		var seats := int(layout.catalog[id]["plazas"])
		t.check(sim.buy_furniture(id, origin, 1) == "", "Se coloca %s girada" % id)
		var table := layout.table_for(layout.furniture_at(origin)["uid"])
		t.check(table.seats.size() == seats and table.seats.has(origin + Vector2i.DOWN),
				"%s tiene %d asientos y giran con ella" % [id, seats])
		t.check(layout.accessibility_problem() == "", "Se puede llegar a todos los asientos de %s" % id)
		t.check(sim.buy_furniture("sombrilla", table.seats[0], 0) != "", "La sombrilla no pisa el asiento de %s" % id)
		t.check(sim.sell_furniture(table.uid) == "", "La mesa y sus asientos se quitan de una vez")


static func _cold_island(t, sim: RestaurantSim) -> void:
	var origin := Vector2i(8, 0)
	t.check(RoomPresets.place(sim, "cocina_amplia", origin) == "", "Se coloca la cocina con hueco para la isla")
	var cell := origin + Vector2i(2, 0)
	var cold := sim.pantry.capacity("frio")
	var dishes := sim.prepared.capacity()
	t.check(sim.buy_furniture("isla_tapas", cell, 0, "noche") == "", "Se instala la isla entre el fogón y la cafetera")
	t.check(sim.pantry.capacity("frio") == cold + 20.0 and sim.prepared.capacity() == dishes + 12,
			"La isla aporta capacidad de frío y guarda platos")
	for place in ["nevera", "encimera"]:
		var appliance := sim.kitchen.appliance(place, ManagerCooking.KEY, sim.manager_cook_cell())
		t.check(appliance["sitio"] == place and appliance["celda"] in [cell, cell + Vector2i.RIGHT],
				"Se puede usar la isla como %s" % place)
	var island := sim.layout.furniture_at(cell)
	t.check(sim.layout.furniture_at(cell + Vector2i.RIGHT) == island, "Las dos casillas son el mismo mueble")
	t.check(sim.sell_furniture(island["uid"]) == "" and sim.pantry.capacity("frio") == cold
			and sim.prepared.capacity() == dishes, "Al vender la isla se descuenta su capacidad una sola vez")


## Esperar en la barra, pasar a una mesa alta y dejar allí el plato. El cuerpo cambia de
## altura, también al pasar a la mesa normal. El plato de los niños sigue apoyado.
static func _service(t, sim: RestaurantSim) -> void:
	t.check(sim.buy_furniture("mesa_alta_2", Vector2i(4, 6), 0) == "", "Se instala una mesa alta para el servicio")
	t.check(sim.buy_furniture("taburete", Vector2i(3, 1), 0) == "", "Cabe un taburete de costado entre los dos tramos")
	var world = load("res://scenes/world3d/restaurant_world.gd").new()
	world.sim = sim
	world._furniture_root = Node3D.new()
	world.add_child(world._furniture_root)
	world._rebuild_placed_furniture()
	_display(t, sim, world._bar_slots)
	_counter_service(t, sim, world)
	var bot := Bot.new()
	bot.setup(Bot.Role.CLIENTE, 1)
	var group := CustomerGroup.new()
	group.size = 1
	group.at_bar = true
	group.bar_cells = [Vector2i(1, 2)]
	group.members.append(Mover.new(group.bar_cells[0]))
	world._sync_customer(bot, group, 0)
	t.check(bot.pose == Bot.Pose.SENTADO and is_equal_approx(bot.position.y, RoomModels.STOOL_RISE),
			"En la barra, el cliente se sienta encima del taburete")
	group.at_bar = false
	group.bar_cells.clear()
	for table in sim.layout.tables:
		group.table = table
		group.members[0] = Mover.new(table.seats[0])
		world._sync_customer(bot, group, 0)
		var rise := TableModels.HIGH_RISE if table.cell == Vector2i(4, 6) else 0.0
		t.check(bot.pose == Bot.Pose.SENTADO and is_equal_approx(bot.position.y, rise), "Cliente a la altura de su asiento")
		var distance := Vector2(bot.position.x, bot.position.z).distance_to(Vector2(table.cell))
		t.check(is_equal_approx(distance + Bot.TABLE_PLATE.z, 0.25), "El plato queda sobre el tablero y cerca del cliente")
		world._sync_dirt()
		t.check(is_equal_approx(world._dirty_marks[table].position.y, 0.47 + rise), "Platos sucios a la altura del tablero")
	bot.make_child()
	t.check((bot.scale * bot._table_plate.position).is_equal_approx(Bot.TABLE_PLATE), "La vajilla del niño no baja del tablero")
	bot.free()
	world.free()


## Dos comensales de la fila y otro en un lateral. Cada tapa y cada vaso se
## quedan sobre la encimera de su comensal, también si se levanta o es un niño.
static func _counter_service(t, sim: RestaurantSim, world) -> void:
	var group := CustomerGroup.new()
	group.size = 3
	group.child_member = 1
	group.table = RestaurantLayout.Table.new()
	group.table.counter = true
	group.table.seats = [Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 1)]
	for seat in group.table.seats:
		group.members.append(Mover.new(seat))
		group.table.counter_cells.append(sim.layout.counter_target(seat))
	group.table.cell = group.table.counter_cells[0]
	sim.groups.append(group)
	sim.customers.ai.ensure(group)
	group.items = [{"quien": 0, "receta": "croquetas"}, {"quien": 0, "receta": "cana"},
			{"quien": 1, "receta": "aceitunas"}, {"quien": 2, "receta": "agua_mineral"}]
	var view := KitchenView.new()
	view.setup(sim)
	group.set_state(CustomerGroup.State.ESPERANDO_COMIDA)
	view.refresh()
	t.check(view.shown.is_empty(), "Las consumiciones pendientes aún no están en la encimera")
	group.set_state(CustomerGroup.State.COMIENDO)
	for i in group.size:
		var mind := group.mind_of(i)
		mind.drink_left = 1.0 if i != 1 else 0.0
		mind.eat_left = 5.0 if i != 2 else 0.0
		mind.eat_kind = "plato" if i != 2 else ""
		var bot := Bot.new()
		bot.setup(Bot.Role.CLIENTE, i)
		world._sync_customer(bot, group, i)
		bot._animate()
		var seat := group.table.seats[i]
		var to_counter := group.table.counter_cells[i] - seat
		var wanted := Vector3(seat.x, RoomModels.STOOL_RISE, seat.y) + Vector3(to_counter.x, 0, to_counter.y) * RoomModels.STOOL_INSET
		t.check(bot.pose == Bot.Pose.SENTADO and bot.position.is_equal_approx(wanted)
				and is_equal_approx(bot._target_yaw, atan2(-to_counter.x, -to_counter.y)),
				"El cliente %d mira a su propio tramo y está a la altura de su taburete" % i)
		t.check(bot.eating == (i != 2) and not bot._table_plate.visible, "Sin vajilla duplicada en el cliente de barra")
		bot.free()
	view.refresh()
	var positions: Array[Vector3] = []
	for spot in view.shown.values():
		positions.append(spot.transform * spot.get_child(0).position)
	t.check(positions.size() == 4 and positions.has(Vector3(1, 0.945, 1.34)) and positions.has(Vector3(2, 0.945, 1.34))
			and positions.has(Vector3(1.19, 0.945, 1.34)), "Dos tapas y dos bebidas se apoyan delante de sus taburetes")
	var side := group.table.counter_cells[2]
	var origin := Vector3(side.x, 0, side.y)
	t.check(positions.any(func(p: Vector3): return (p - origin).abs().is_equal_approx(Vector3(0.34, 0.945, 0.19))),
			"La bebida del lateral queda en su lado del mostrador")
	group.minds[0].eat_left = 0.0
	group.minds[2].drink_left = 0.0
	view.refresh()
	t.check(view.shown.size() == 2, "Se retiran solo las consumiciones terminadas")
	group.table = null
	view.refresh()
	t.check(view.shown.is_empty(), "Después de pagar el mostrador queda libre")
	sim.groups.erase(group)
	view.free()


static func _display(t, sim: RestaurantSim, slots: Array[Node3D]) -> void:
	var view := KitchenView.new()
	sim.add_dish("aceitunas")
	sim.add_dish("croquetas")
	sim.inventory.stock["aceitunas"] = 2.0 * float(sim.recipes["aceitunas"]["ingredientes"]["aceitunas"])
	sim.prepared.add("croquetas", 1, 80.0)
	view.setup(sim, slots)
	var full := func(slot: Node3D): return slot.get_child_count() == 1
	var stocked := slots.filter(full)
	t.check(slots.size() == 12 and stocked.size() == 3, "Las dos vitrinas se reparten las tres tapas sin duplicarlas")
	if stocked.size() == 3:
		var first: Node = stocked[0].get_child(0)
		view.refresh()
		t.check(first.get_meta("receta") == "croquetas" and stocked[0].get_child(0) == first,
				"Se exponen las tapas cocinadas sin volver a crear sus mallas en cada refresco")
	sim.inventory.consume(sim.recipes["aceitunas"])
	sim.prepared.take("croquetas")
	view.refresh()
	stocked = slots.filter(full)
	t.check(stocked.size() == 1 and stocked[0].get_child(0).get_meta("receta") == "aceitunas",
			"Al servir una de cada quedan solo las últimas aceitunas")
	sim.inventory.consume(sim.recipes["aceitunas"])
	view.refresh()
	t.check(not slots.any(full), "Las vitrinas quedan vacías cuando se agotan las tapas")
	view.free()
