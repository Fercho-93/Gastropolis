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
	t.check(styles.get(Vector2i(2, 1)) == "barra_tapas" and not styles.has(Vector2i(4, 1)),
			"Al separar la barra se reparten de nuevo los accesorios")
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
	var world = load("res://scenes/world3d/restaurant_world.gd").new()
	world.sim = sim
	world._furniture_root = Node3D.new()
	world.add_child(world._furniture_root)
	world._rebuild_placed_furniture()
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
