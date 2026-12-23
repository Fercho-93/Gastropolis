extends RefCounted
## La forma de servir depende de la carta y del local. Se comprueba también el
## recorrido completo de una bandeja desde la barra hasta una mesa alta.


static func run(t) -> void:
	_scenario(t)
	_bar_visit(t, "sala")
	_bar_visit(t, "barra")
	_bar_visit(t, "sala", false)
	_pickup_routes(t)
	_drinks(t)
	_hot_tapas(t)
	_stock(t)
	_quick_menu(t)
	_shared_ingredients(t)
	_counter_cooking(t)
	_on_demand(t)
	_hot_scenario(t)
	_stools(t)
	_counter_visit(t)
	_manual_bar(t)
	_coffee_at_bar(t)
	_counter_only(t)


static func _scenario(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var start: Dictionary = data.sim_data("alternativo", "mediano")
	var sim := RestaurantSim.new(start, 11.5 * 60, 53)
	var problem := DebugActions.tapas_bar(sim)
	for i in 30 * 4:
		sim.update(0.25)
	t.check(problem == "" and sim.layout.accessibility_problem() == "", "Bar de tapas con terraza accesible (%s)" % problem)
	t.check(RoomReview.pending(sim).is_empty() and not sim.free_build, "El bar de pruebas queda listo para jugar")
	t.check(sim.cooks().is_empty() and sim.bar_open() and sim.is_open_for_new_customers()
			and sim.layout.rooms_of("almacen").is_empty(), "El bar de pruebas abre sin cocina ni despensa")
	t.check(sim.dishes_without_stock().is_empty() and sim.customers.orders.bar_service(), "La carta tiene género y sale de la barra")
	var again := SaveGame.restore(start, SaveGame.serialize(sim, sim.minutes))
	t.check(again.is_open_for_new_customers() and again.layout.rooms_of("galeria").size() == 1
			and again.layout.rooms_of("terraza").size() == 3, "Se conserva el bar con sus terrazas al cargar")
	data.free()
	# Dos empleados de sala tienen que poder servir a la vez que el de barra
	# ocupa su puesto. Antes los tres intentaban estar en la misma casilla.
	for size in [2, 4, 2]:
		DebugActions.spawn_group(sim, size)
	for i in 90 * 4:
		sim.update(0.25)
	t.check(sim.day_stats["grupos_servidos"] >= 3 and sim.finances.income.get("ventas", 0.0) > 0.0,
			"Las bandejas salen aunque haya un empleado tras el mostrador")


static func _bar_visit(t, role: String, with_stools := true) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim: RestaurantSim = t.built(RestaurantSim.new(data.sim_data("universitario", "pequeno"), 13 * 60, 184))
	data.free()
	sim.free_build = true
	if with_stools:
		t.check(RoomPresets.place(sim, "barra", Vector2i(1, 0)) == "", "Bar sin cocina con mostrador y taburetes")
	else:
		t.check(sim.buy_furniture("barra_bar", Vector2i(3, 2), 0) == "", "Mostrador para servir a las mesas sin zona previa")
	t.check(not sim.is_open_for_new_customers(), "Sin carta no abre el bar")
	sim.add_dish("pincho_queso")
	sim.add_dish("agua_mineral")
	if with_stools:
		t.check(sim.is_open_for_new_customers() and sim.has_counter_service() and sim.layout.tables.is_empty(),
				"Las bebidas y las tapas se pueden servir en los taburetes sin mesas")
	else:
		t.check(not sim.is_open_for_new_customers(), "Solo con el mostrador todavía falta dónde atender a los clientes")
	t.check(sim.buy_furniture("mesa_alta_2", Vector2i(4, 6), 0) == "", "Cabe una mesa alta frente a la barra")
	if not with_stools:
		t.check(sim.layout.counter_seats().is_empty() and not sim.has_counter_service()
				and not sim.layout.bar_posts().is_empty(), "La barra sin taburetes tiene puesto de trabajo para servir al comedor")
	t.check(not sim.layout.kitchen_works() and sim.is_open_for_new_customers(), "Con tapas frías y bebida se abre sin cocina")
	sim.add_dish("patatas_bravas")
	t.check(not sim.is_open_for_new_customers() and sim.missing_essentials().size() == 1
			and sim.missing_essentials()[0].contains("fogoncillo"), "Para las bravas solo falta el fogoncillo")
	sim.remove_dish("patatas_bravas")
	sim.add_dish("ensalada_mixta")
	t.check(not sim.is_open_for_new_customers() and not sim.can_cook("ensalada_mixta"), "Los principales se preparan en la cocina, incluso los fríos")
	sim.remove_dish("ensalada_mixta")
	t.check(sim.is_open_for_new_customers(), "Al volver a una carta de bar se puede abrir de nuevo")
	sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
	var bread := sim.inventory.amount("pan")
	var water := sim.inventory.amount("agua")
	t.check(sim.hire(0) == "", "Se contrata una persona para el bar")
	var waiter: StaffMember = sim.staff[0]
	if role == "barra":
		t.check(sim.set_role(waiter, role) == "", "Solo hay personal de barra")
	sim.assign_homes(true)
	sim.open_today = false  # Una sola visita, sin nuevas llegadas.
	sim._add_group(2, [])
	var group := sim.groups[0]
	var counter: Dictionary = sim.layout.furniture.filter(func(f): return f["tipo"] == "barra_bar")[0]
	t.check(sim.sell_problem(counter["uid"]) != "", "Durante la visita no se puede retirar el mostrador")
	var picked := false
	var seated := false
	var queued := false
	for i in 1200:
		sim.update(0.1)
		if waiter.task.get("fase", "") == "recoger" and waiter.mover.last_cell in sim.layout.bar_posts():
			picked = true
		seated = seated or (group.at_table() and not group.table.counter)
		queued = queued or not sim.kitchen_queue.is_empty()
		if sim.groups.is_empty():
			break
	t.check(seated and picked and not queued, "%s atiende la mesa desde la barra sin fogones" % role)
	t.check(sim.groups.is_empty() and not group.left_angry and sim.day_stats["clientes_servidos"] == 2,
			"Los dos clientes pagan y se marchan (%s, %s)" % [role, group.leave_reason])
	t.check(is_equal_approx(sim.inventory.amount("pan"), bread - 0.5) and is_equal_approx(sim.inventory.amount("agua"), water - 2.0),
			"Dos pinchos y dos aguas salen de la barra")
	var expected := 2.0 * (float(sim.menu["pincho_queso"]) + float(sim.menu["agua_mineral"]))
	t.check(is_equal_approx(sim.finances.income.get("ventas", 0.0), expected), "Se cobra una vez cada consumición")
	t.check(sim.sell_problem(counter["uid"]) == "", "Con el bar vacío se puede retirar el mostrador")


## La misma mesa y el mismo equipo. Solo cambia qué lleva la bandeja.
static func _pickup_routes(t) -> void:
	var routes := {
		StaffAI.Pickup.BARRA: ["barra"],
		StaffAI.Pickup.PASE: ["pase"],
		StaffAI.Pickup.AMBOS: ["barra", "pase"],
	}
	for route in routes:
		var sim := _small_bar(t)
		sim.manager.mover = Mover.new(sim.layout.reception_cell)
		var problem := RoomPresets.place(sim, "cocina_basica", Vector2i(0, 4))
		var posts := sim.layout.bar_posts()
		t.check(problem == "" and sim.layout.kitchen_works() and not posts.is_empty()
				and sim.layout.pass_cell not in posts, "El pase y el mostrador están separados · " + problem)
		sim.open_today = false
		sim.add_dish("patatas_bravas")
		if route != StaffAI.Pickup.PASE:
			sim.add_dish("agua_mineral")
		if route == StaffAI.Pickup.BARRA:
			sim.prepared.add("patatas_bravas", 1, 76)
		sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
		t.check(sim.hire(0) == "", "Una persona de sala para la ruta de recogida")
		var waiter := sim.staff[0]
		sim.set_manager_covering("cocina")
		var group: CustomerGroup = t._seated_group(sim, 31, 1, 0)
		group.set_state(CustomerGroup.State.ESPERANDO_PEDIR)
		sim._take_order(group)
		t.check(sim.staff_ai.pickup_for(group) == route, "Las bravas de vitrina y las recién hechas se recogen en su sitio · %s" % [group.dishes])
		var stops: Array[String] = []
		var picking := false
		for i in 600:
			sim.update(0.1)
			var collecting: bool = waiter.task.get("fase", "") == "recoger"
			if collecting and not picking:
				var cell := waiter.mover.last_cell
				if cell in posts:
					var bar := sim.layout.furniture.filter(func(f): return f.tipo == "barra_bar").front() as Dictionary
					t.check(sim.sell_problem(bar.uid) != "", "No se puede vender el mostrador mientras recogen la bandeja")
				stops.append("barra" if cell in posts else ("pase" if cell == sim.layout.pass_cell else "otro"))
			picking = collecting
			if group.served_any or group.left_angry:
				break
		t.check(group.served_any and stops == routes[route] and waiter.mover.last_cell == group.table.service_cell,
				"La bandeja llega a la mesa tras las paradas previstas · %s, se esperaba %s · %s" % [stops, routes[route], group.leave_reason])


static func _drinks(t) -> void:
	for id in ["cafe", "refresco", "pan_aceite"]:
		var sim := RestaurantSim.new(t.load_data(), 13 * 60, 47)
		sim.menu.clear()
		sim.add_dish(id)
		sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
		var g: CustomerGroup = t._seated_group(sim, 31, 1, 0)
		g.set_state(CustomerGroup.State.ESPERANDO_PEDIR)
		sim._take_order(g)
		t.check(g.dishes == [id] and g.is_food_ready(), "Una visita para tomar solo %s" % id)
		sim._serve(g)
		t.check(g.served_any and not g.left_angry and g.bill > 0.0, "Se sirve %s sin exigir un principal" % id)
		t.check(sim.satisfaction_parts(g, 75.0)["comida"] > 0.0, "No se penaliza tomar solo %s" % id)


static func _hot_tapas(t) -> void:
	var sim := RestaurantSim.new(t.load_data(), 13 * 60, 73)
	sim.menu.clear()
	sim.add_dish("patatas_bravas")
	t.check(sim.layout.bar_posts().is_empty() and sim.is_open_for_new_customers(), "Se puede tapear sin barra en un restaurante")
	var g: CustomerGroup = t._seated_group(sim, 32, 2, 0)
	g.set_state(CustomerGroup.State.ESPERANDO_PEDIR)
	sim._take_order(g)
	t.check(g.dishes == ["patatas_bravas", "patatas_bravas"] and sim.kitchen_queue.size() == 2, "Las tapas calientes sí pasan por cocina")


static func _small_bar(t) -> RestaurantSim:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim: RestaurantSim = t.built(RestaurantSim.new(data.sim_data("universitario", "pequeno"), 720, 71))
	data.free()
	var layout := sim.layout
	var fridge := sim.pantry.capacity("frio")
	var dry := sim.pantry.capacity("seco")
	var dishes := sim.prepared.capacity()
	t.check(sim.plan_open_room(Rect2i(2, 1, 4, 3), true).problema == ""
			and sim.buy_furniture("barra_bar", Vector2i(3, 2), 0) == ""
			and sim.buy_furniture("taburete", Vector2i(3, 3), 0) == ""
			and sim.buy_furniture("mesa_alta_2", Vector2i(4, 6), 0) == "", "Bar de un tramo montado a mano")
	var def: Dictionary = layout.catalog["barra_bar"]
	t.check(sim.pantry.capacity("frio") == fridge + def.guarda_frio and sim.pantry.capacity("seco") == dry + def.guarda_seco
			and sim.prepared.capacity() == dishes + def.guarda_platos, "El módulo añade nevera, armario y vitrina")
	return sim


static func _stock(t) -> void:
	var sim := _small_bar(t)
	var orders := sim.customers.orders
	for id in ["aceitunas", "frutos_secos", "agua_mineral"]:
		t.check(orders.bar_menu().has(id) and sim.add_dish(id) == "", "Carta sin fuego · " + id)
	t.check(sim.is_open_for_new_customers() and not orders.bar_menu().has("croquetas"), "Carta de barra sin ninguna otra habitación")
	var cash := sim.finances.money
	sim.suppliers.deliver(true)
	t.check(sim.finances.money < cash and not sim.pantry.boxes.is_empty() and not sim.pantry.overflowing(),
			"El pedido real cabe bajo una barra y se cobra")
	t.check(sim.pantry.storage_kind("agua") == "frio" and sim.pantry.storage_kind("frutos_secos") == "seco"
			and sim.pantry.storage_cell(true) in sim.layout.bar_posts() and sim.pantry.storage_cell(false) in sim.layout.bar_posts(),
			"El género de ambos tipos se guarda en la barra")
	sim.open_today = false
	sim.set_manager_covering("todo")
	for i in 200:
		sim.update(0.25)
	t.check(sim.pantry.boxes.is_empty(), "El gestor deja las cajas sin pase ni despensa")
	sim.inventory.stock["aceitunas"] = 1.0
	sim.inventory.stock["frutos_secos"] = 0.04
	sim.inventory.stock["agua"] = 21.0
	for i in 21:
		var items: Array[Dictionary] = orders.order_round(_guest(sim, i))
		t.check(items.size() == 2 and orders.display_portions("agua_mineral") == 20 - i
				and orders.display_portions("frutos_secos") + orders.display_portions("aceitunas") == 20 - i,
				"Una bebida y un aperitivo por persona hasta la última ración · %d" % i)
	t.check(not orders.offers("entrante") and not orders.offers("bebida") and sim.kitchen_queue.is_empty()
			and sim.inventory.amount("aceitunas") == 0.0, "No se sirve lo agotado ni se cocina lo que se compra hecho")


static func _guest(sim: RestaurantSim, id: int) -> CustomerGroup:
	var g := CustomerGroup.new()
	g.id = id
	g.size = 1
	g.members.append(Mover.new(sim.layout.reception_cell))
	sim.customers.ai.ensure(g)
	g.round = "comida"
	return g


static func _quick_menu(t) -> void:
	var sim := _small_bar(t)
	sim.use_bar_menu()
	t.check(sim.stock_targets.pan == 20 and not sim.menu.has("croquetas"),
			"Al comprar para 20 se suma el pan con aceite y el de los pinchos")
	sim.set_dish_price("aceitunas", 3.5)
	sim.set_stock_target("aceitunas", 2.5)
	sim.buy_furniture("fogoncillo_bar", Vector2i(2, 1), 3)
	sim.use_bar_menu()
	t.check(sim.menu.aceitunas == 3.5 and sim.stock_targets.aceitunas == 2.5,
			"La carta rápida conserva precios y objetivos manuales")
	t.check(sim.stock_targets.leche == 3.5 and sim.stock_targets.huevo == 80 and sim.stock_targets.patata == 10,
			"La leche del café y los huevos de la tortilla se suman a los de las croquetas")
	sim.suppliers.deliver(true)
	t.check(not sim.pantry.overflowing() and sim.prepared.targets.size() == 3
			and PreparedDishes._sum(sim.prepared.targets) <= sim.prepared.capacity(),
			"El pedido y las tandas propuestas caben en un solo tramo")
	# Si el jugador ya había construido una cocina pequeña, aprovecha sus fogones.
	var old := _small_bar(t)
	old.manager.mover = Mover.new(old.layout.reception_cell)
	var problem := RoomPresets.place(old, "cocina_basica", Vector2i(0, 4))
	old.use_bar_menu()
	t.check(problem == "" and old.layout.kitchen_works() and not old.layout.bar_stove()
			and old.menu.has("croquetas") and old.is_open_for_new_customers(),
			"Una barra con cocina básica puede servir tapas sin despensa ni fogoncillo extra · " + problem)


## Se compra para la carta entera. Editarla cambia la previsión, nunca lo que ya hay.
static func _shared_ingredients(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var start: Dictionary = data.sim_data("universitario", "pequeno")
	data.free()
	var sim := RestaurantSim.new(start, 720, 71)
	sim.set_stock_target("bebidas", 10)
	sim.add_dish("tortilla_patatas", 8.5)
	sim.set_stock_target("aceite_oliva", 0.0)
	sim.add_dish("croquetas")
	sim.add_dish("cafe")
	t.check(sim.stock_targets.huevo == 80 and sim.stock_targets.leche == 3.5,
			"Las compras a mano suman la tortilla y las croquetas, y redondean la leche tras añadir el café")
	t.check(sim.stock_targets.aceite_oliva == 0 and sim.stock_targets.bebidas == 10 and sim.menu.tortilla_patatas == 8.5,
			"Se respetan el objetivo a cero, las copas de espera y el precio elegido")
	sim.pantry.add_lot("huevo", 12, 4)
	sim.set_stock_target("leche", 5.0)
	sim = SaveGame.restore(start, SaveGame.serialize(sim, sim.minutes))
	t.check(sim.suppliers.needed().get("huevo") == 68, "Tras cargar solo se piden los huevos que faltan")
	sim.remove_dish("croquetas")
	t.check(sim.stock_targets.huevo == 60 and sim.stock_targets.leche == 5 and not sim.stock_targets.has("harina")
			and sim.inventory.amount("huevo") == 12, "Al quitar croquetas baja la previsión de huevos y se conserva la leche ajustada")
	sim.remove_dish("tortilla_patatas")
	t.check(not sim.stock_targets.has("huevo") and sim.inventory.amount("huevo") == 12 and sim.stock_targets.bebidas == 10,
			"Quitar la última receta deja de pedir huevos sin tirar los que quedan")

	var bar := _small_bar(t)
	bar.buy_furniture("fogoncillo_bar", Vector2i(2, 1), 3)
	bar.add_dish("ensalada_mixta")
	bar.prepared.set_target("ensalada_mixta", 4)
	bar.set_stock_target("huevo", 60)
	bar.use_bar_menu()
	t.check(bar.stock_targets.huevo == 60 and not bar.stock_targets.has("lechuga") and not bar.prepared.targets.has("ensalada_mixta")
			and bar.prepared.targets.size() == 3 and PreparedDishes._sum(bar.prepared.targets) <= bar.prepared.capacity(),
			"El cambio completo de carta mantiene el ajuste de huevos y libera la vitrina antes de proponer tapas")
	_fixed_ingredients(t, start)


static func _fixed_ingredients(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 72)
	sim.add_dish("tortilla_patatas")
	sim.set_stock_target("huevo", sim.stock_targets.huevo)
	sim.set_stock_target("aceite_oliva", 0.0)
	sim.pantry.add_lot("huevo", 12, 4)
	var saved := SaveGame.serialize(sim, sim.minutes)
	sim = SaveGame.restore(start, saved)
	sim.add_dish("croquetas")
	sim.set_portions(25)
	t.check(sim.stock_targets.huevo == 60 and sim.stock_targets.aceite_oliva == 0 and sim.suppliers.needed().get("huevo") == 48,
			"Fijar la cifra sugerida o cero resiste la carga, los cambios de carta y el ajuste de raciones")
	sim.remove_dish("tortilla_patatas")
	sim.remove_dish("croquetas")
	t.check(not sim.stock_targets.has("huevo") and not sim.suppliers.needed().has("huevo") and sim.inventory.amount("huevo") == 12,
			"Al retirar el último plato se suspende la compra también para las cantidades fijadas")
	sim = SaveGame.restore(start, SaveGame.serialize(sim, sim.minutes))
	sim.add_dish("croquetas")
	t.check(sim.stock_targets.huevo == 60 and sim.stock_targets.aceite_oliva == 0, "Al volver a usar los ingredientes se recupera el ajuste")
	sim.reset_stock_target("huevo")
	t.check(sim.stock_targets.huevo == 30 and sim.stock_targets.aceite_oliva == 0, "Usar carta recalcula solo el producto elegido")
	sim = SaveGame.restore(start, SaveGame.serialize(sim, sim.minutes))
	sim.add_dish("tortilla_patatas")
	t.check(sim.stock_targets.huevo == 100, "El cálculo automático vuelve a sumar las recetas tras cargar")
	saved.erase("stock_fijado")
	var legacy := SaveGame.restore(start, saved)
	legacy.add_dish("croquetas")
	t.check(legacy.stock_targets.huevo == 80 and legacy.stock_targets.aceite_oliva == 0,
			"Una partida antigua conserva las cantidades que diferían de la previsión y actualiza las demás")


static func _counter_cooking(t) -> void:
	var sim := _small_bar(t)
	var layout := sim.layout
	var orders := sim.customers.orders
	t.check(sim.buy_furniture("fogoncillo_bar", Vector2i(2, 1), 3) == "" and layout.bar_stove() and not layout.kitchen_works()
			and layout.cook_stations == [Vector2i(3, 1)] and not layout.bar_posts().has(Vector2i(3, 1)),
			"Los puestos de cocina y de servicio de la barra son distintos")
	for id in ["tortilla_patatas", "croquetas", "patatas_bravas"]:
		t.check(orders.bar_menu().has(id) and sim.can_cook(id), "El fogoncillo permite " + id)
	t.check(not sim.can_cook("paella_marisco") and not sim.can_cook("ensalada_mixta"), "El fogoncillo no sustituye una cocina completa")
	var dish := "tortilla_patatas"
	sim.add_dish(dish)
	sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
	t.check(orders.bar_service() and not orders.has_mains() and sim.is_open_for_new_customers()
			and sim.dishes_without_equipment().is_empty(), "La tortilla puede ser la única tapa de la carta")
	t.check(orders.display_portions(dish) == 0 and not orders.available(dish), "Con ingredientes solos y nadie cocinando la vitrina sigue vacía")
	sim.set_manager_covering("cocina")
	var eggs := sim.inventory.amount("huevo")
	var n := int(sim.prepared.batch_data(dish).raciones)
	sim.minutes = 9 * 60
	for i in 240:
		sim.update(0.25)
		if orders.display_portions(dish) > 0:
			break
	t.check(orders.display_portions(dish) == n and sim.inventory.amount("huevo") == eggs - n * 3,
			"El gestor cocina una tanda junto a la barra y descuenta sus ingredientes una vez")
	sim.set_manager_covering("")
	var g: CustomerGroup = t._seated_group(sim, 100, 2, 0)
	g.set_state(CustomerGroup.State.ESPERANDO_PEDIR)
	sim._take_order(g)
	t.check(g.dishes == [dish, dish] and g.is_food_ready() and sim.kitchen_queue.is_empty()
			and orders.display_portions(dish) == n - 2 and sim.inventory.amount("huevo") == eggs - n * 3,
			"Dos pinchos de vitrina salen al momento sin gastar más huevos")
	sim.add_dish("paella_marisco")
	t.check(not orders.bar_service() and sim.missing_essentials().has("Despensa") and sim.missing_essentials().has("Cocina"),
			"Una carta de restaurante exige cocina y despensa")


static func _on_demand(t) -> void:
	var sim := _small_bar(t)
	sim.add_dish("patatas_bravas")
	sim.buy_furniture("fogoncillo_bar", Vector2i(2, 1), 3)
	t.check(sim.buy_furniture("taburete", Vector2i(4, 2), 0) == "" and sim.sell_furniture(sim.layout.tables[0].uid) == ""
			and sim.layout.tables.is_empty(), "El gestor puede trabajar solo con dos taburetes y el fogoncillo")
	sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
	sim.set_manager_covering("todo")
	sim.open_today = false  # Solo esta visita y sin preparar tandas anticipadas.
	sim._add_group(2, [])
	var group := sim.groups[0]
	var cooking := false
	for i in 1200:
		sim.update(0.1)
		cooking = cooking or sim.prepared.ordered("patatas_bravas") > 0
		if sim.groups.is_empty():
			break
	t.check(cooking and sim.groups.is_empty() and not group.left_angry and sim.day_stats["clientes_servidos"] == 2,
			"El gestor atiende, cocina al momento y cobra sin salir del bar · " + group.leave_reason)
	t.check(sim.day_stats.platos.get("patatas_bravas", 0) == 2 and sim.inventory.amount("patata") == sim.stock_targets.patata - 0.5,
			"Dos de bravas gastan dos raciones, sin descontar una tanda entera")


static func _hot_scenario(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var start: Dictionary = data.sim_data("universitario", "mediano")
	data.free()
	var sim := RestaurantSim.new(start, 11.5 * 60, 53)
	var problem := DebugActions.tapas_bar(sim, true)
	t.check(problem == "" and sim.is_open_for_new_customers() == (sim.hour() >= sim.opening_hour)
			and sim.layout.rooms_of("almacen").is_empty() and sim.layout.rooms_of("cocina").is_empty()
			and sim.layout.bar_stove() and sim.cooks().size() == 1, "Bar de tapas calientes listo para jugar · " + problem)
	for i in 120:
		sim.update(0.25)
	t.check(sim.prepared.total() > 0 and not sim.pantry.overflowing(), "El cocinero repone la vitrina sin llenar de más el bar")
	var restored := SaveGame.restore(start, SaveGame.from_bytes(SaveGame.to_bytes(SaveGame.serialize(sim, sim.minutes))))
	t.check(restored.is_open_for_new_customers() and restored.layout.bar_stove() and restored.prepared.ready == sim.prepared.ready
			and restored.prepared.targets == sim.prepared.targets, "La barra conserva el fogoncillo, las tandas y las raciones al cargar")


static func _stools(t) -> void:
	var sim := _small_bar(t)
	sim.add_dish("cafe")
	var layout := sim.layout
	var seat := Vector2i(3, 3)
	var uid: int = layout.furniture_at(seat).uid
	t.check(sim.sell_furniture(layout.tables[0].uid) == "" and layout.tables.is_empty() and sim.is_open_for_new_customers(),
			"Se puede vender la última mesa y continuar como cafetería")
	t.check(sim.move_furniture(uid, Vector2i(5, 3), 0) == "" and layout.counter_seats().is_empty()
			and not sim.is_open_for_new_customers() and sim.missing_essentials()[0].contains("taburete"),
			"Un taburete apartado sirve para esperar, no para comer")
	t.check(sim.move_furniture(uid, seat, 0) == "" and sim.has_counter_service() and sim.bar_group_limit() == 1,
			"El taburete junto al mostrador da una plaza")
	for i in 10:
		t.check(sim._arrival_size() == 1, "Con un taburete llegan clientes individuales")
	t.check(sim.buy_furniture("taburete", Vector2i(4, 2), 0) == "" and sim.bar_group_limit() == 2,
			"También se puede tomar algo en el lateral")
	var couple := CustomerGroup.new()
	couple.size = 2
	var place := sim.free_table_for(couple)
	t.check(place != null and place.counter and place.counter_cells == [Vector2i(3, 2), Vector2i(3, 2)]
			and place.service_cell in layout.bar_posts(), "Los dos clientes comparten el tramo desde lados distintos")
	sim.add_dish("entrecot")
	t.check(not sim.is_open_for_new_customers() and sim.free_table_for(couple) == null, "Las comidas de restaurante conservan su servicio de mesa")


static func _counter_visit(t) -> void:
	var sim := _small_bar(t)
	sim.add_dish("aceitunas")
	sim.add_dish("agua_mineral")
	sim.sell_furniture(sim.layout.tables[0].uid)
	_two_visits(t, sim)


static func _manual_bar(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var start: Dictionary = data.sim_data("universitario", "pequeno")
	data.free()
	_on_grass(t, start)
	_in_dining_room(t, start)
	_across_border(t, start)
	# Solo perímetro y suelo. La barra debe funcionar sin dibujar ninguna zona.
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 71))
	var problem := sim.buy_furniture("barra_bar", Vector2i(3, 2), 0)
	if problem == "":
		problem = sim.buy_furniture("taburete", Vector2i(3, 3), 0)
	sim.add_dish("aceitunas")
	sim.add_dish("agua_mineral")
	var ready := problem == "" and sim.layout.rooms.is_empty() and sim.layout.tables.is_empty() \
			and sim.has_counter_service() and sim.is_open_for_new_customers()
	t.check(ready, "Se puede abrir solo con mostrador y taburete, sin marcar habitaciones · " + problem)
	if ready:
		_two_visits(t, sim)


static func _on_grass(t, start: Dictionary) -> void:
	var sim := RestaurantSim.new(start, 720, 71)
	sim.free_build = true
	var layout := sim.layout
	var counter := Vector2i(5, 3)
	var seat := counter + Vector2i.DOWN
	t.check(sim.plan_open_room(Rect2i(0, 0, 2, 6), true).problema == "" and layout.room_at(counter).is_empty()
			and layout.floors[counter] == LotPlan.GRASS, "La franja marcada como sala queda a la izquierda del mostrador")
	var before := sim.snapshot()
	t.check(layout.cells_for("barra_bar").has(counter), "Encajar encuentra también el césped fuera de la sala marcada")
	var preview := sim.build_problem("barra_bar", counter, 0)
	t.check(preview == "" and sim.snapshot() == before, "Previsualizar la barra no modifica el solar · " + preview)
	var problem := sim.buy_furniture("barra_bar", counter, 0)
	t.check(problem == "", "Se puede instalar la barra sin dibujar otra habitación · " + problem)
	if problem != "":
		return
	t.check(sim.buy_furniture("taburete", seat, 0) == "" and layout.counter_target(seat) == counter
			and not layout.bar_posts().is_empty(), "El taburete tiene mostrador y sitio desde el que servir")
	var stove := counter + Vector2i(-1, -1)
	var cook := stove + Vector2i.RIGHT
	t.check(sim.buy_furniture("fogoncillo_bar", stove, 3) == "" and layout.bar_stove() and sim.can_cook("croquetas")
			and layout.cook_stations == [cook] and not layout.bar_posts().has(cook), "El fogoncillo tiene su propio puesto")
	t.check(sim.finances.money == before.money and layout.rooms == before.rooms, "El modo gratis respeta la caja y la sala contigua")
	var loaded := SaveGame.restore(start, SaveGame.serialize(sim, sim.minutes))
	t.check(loaded.layout.counter_target(seat) == counter and loaded.layout.bar_posts() == layout.bar_posts()
			and loaded.layout.cook_stations == [cook] and loaded.can_cook("croquetas"), "Al cargar se mantienen las plazas y el fogoncillo")


static func _in_dining_room(t, start: Dictionary) -> void:
	var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 71))
	var counter := Vector2i(3, 2)
	var seat := counter + Vector2i.DOWN
	t.check(sim.create_room("comedor", Vector2i(2, 1), Vector2i(6, 8)) == ""
			and sim.buy_furniture("mesa_alta_2", Vector2i(4, 6), 0) == "", "Comedor a medida con una mesa")
	t.check(sim.buy_furniture("barra_bar", counter, 0) == "" and sim.buy_furniture("taburete", seat, 0) == ""
			and sim.layout.room_at(counter).get("tipo") == "comedor" and sim.layout.tables.size() == 1
			and sim.layout.counter_target(seat) == counter, "Se puede equipar el comedor con barra sin convertirlo ni quitar la mesa")
	var wc := Vector2i(0, 0)
	t.check(sim.create_room("aseos", wc, Vector2i.ONE) == "", "Baños fuera del comedor")
	var before := sim.snapshot()
	for item in ["barra_bar", "taburete", "fogoncillo_bar"]:
		t.check(sim.buy_furniture(item, wc, 0) != "" and sim.snapshot() == before, "En los baños no cabe equipo de barra · " + item)


## Una marca de suelo permite compartir el mostrador. Una pared lo separa.
static func _across_border(t, start: Dictionary) -> void:
	var rect := Rect2i(1, 1, 6, 3)
	var at := Vector2i(3, 3)
	var stool := at + Vector2i.DOWN
	for closed in [false, true]:
		var sim: RestaurantSim = t.built(RestaurantSim.new(start, 720, 71))
		var layout := sim.layout
		var problem: String = LotBuilder.build_room(sim, rect, Vector2i(1, 4)) if closed else sim.plan_open_room(rect, true).problema
		t.check(problem == "" and sim.buy_furniture("mesa_2", Vector2i(5, 1), 0) == ""
				and sim.buy_furniture("barra_bar", at, 0) == "" and sim.buy_furniture("taburete", stool, 0) == "",
				"Una mesa y una barra en la misma sala, con el taburete al otro lado del borde · " + problem)
		var room := layout.room_at(at)
		t.check(not room.is_empty() and layout.room_ready(room) and not layout.bar_posts().is_empty()
				and layout.counter_seats().has(stool) == (not closed),
				"Se puede servir a la mesa, pero solo cuenta el taburete si no hay una pared en medio")
		t.check(sim.buy_furniture("mesa_2", Vector2i(5, 3), 0) == "", "También caben mesas después de poner la barra")


static func _two_visits(t, sim: RestaurantSim) -> void:
	sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
	sim.inventory.stock["bebidas"] = 10.0
	sim.set_manager_covering("todo")
	sim.open_today = false
	# Dos turnos en el mismo taburete. No se puede reservar dos veces.
	for i in 2:
		var before := sim.inventory.amount("aceitunas")
		var water := sim.inventory.amount("agua")
		var g := DebugActions.spawn_group(sim, 1)
		var sat := false
		var ate := false
		var reserved := true
		var other := CustomerGroup.new()
		other.size = 1
		other.id = 99
		for step in 480:
			sim.update(0.25)
			if g.table != null:
				reserved = reserved and sim.free_table_for(other) == null and g.table.counter
				sat = sat or (g.at_table() and g.members[0].last_cell == g.table.seats[0])
				ate = ate or (g.served_any and g.dishes.has("aceitunas") and g.dishes.has("agua_mineral"))
			if sim.groups.is_empty():
				break
		t.check(reserved and sat and ate and sim.groups.is_empty() and not g.left_angry,
				"El gestor sienta, sirve y cobra en la barra · turno %d · %s" % [i, g.leave_reason])
		t.check(is_equal_approx(sim.inventory.amount("aceitunas"), before - 0.05) and sim.inventory.amount("agua") == water - 1
				and sim.inventory.amount("bebidas") == 10 and sim.finances.income.get("barra", 0.0) == 0,
				"Se descuenta la carta sin cobrar una copa de espera")
		t.check(sim.free_table_for(other) != null and sim.bar_dirty == i + 1,
				"Al salir se libera el taburete y se ensucia la barra")
	var price := float(sim.menu.aceitunas) + float(sim.menu.agua_mineral)
	t.check(is_equal_approx(sim.finances.income.get("ventas", 0.0), price * 2), "Una sola cuenta por visita")


static func _coffee_at_bar(t) -> void:
	var sim := _small_bar(t)
	sim.add_dish("cafe")
	sim.sell_furniture(sim.layout.tables[0].uid)
	sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
	sim.open_today = false
	t.check(sim.hire(0) == "" and sim.staff[0].rol == "sala", "Una sola persona de sala para el café")
	sim.bar_dirty = RestaurantSim.BAR_MAX_DIRT
	sim._add_group(1, [])
	var first := sim.groups[0]
	t.check(sim.free_table_for(first) == null, "Con la barra sucia hay que limpiarla antes de servir")
	var waiting := false
	var overlap := false
	for i in 720:
		sim.update(0.25)
		if not waiting and first.state == CustomerGroup.State.ESPERANDO_CUENTA:
			sim._add_group(1, [])
			waiting = true
		if sim.groups.size() > 1:
			overlap = overlap or (first.table != null and sim.groups[1].table != null)
		if sim.groups.is_empty():
			break
	t.check(waiting and not overlap and sim.day_stats.clientes_servidos == 2 and sim.groups.is_empty()
			and sim.day_stats.platos.get("cafe", 0) == 2 and sim.bar_dirty == 2,
			"El personal limpia, sirve dos cafés por turnos y vuelve a dejar libre la barra")


static func _counter_only(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var start: Dictionary = data.sim_data("universitario", "pequeno")
	data.free()
	var sim := RestaurantSim.new(start, 690, 53)
	var problem := DebugActions.counter_bar(sim)
	t.check(problem == "" and sim.layout.tables.is_empty() and sim.layout.counter_seats().size() == 4
			and sim.bar_group_limit() == 4 and sim.has_counter_service(), "Solo barra · " + problem)
	for i in 120:
		sim.update(0.25)
	var loaded := SaveGame.restore(start, SaveGame.serialize(sim, sim.minutes))
	t.check(loaded.layout.tables.is_empty() and loaded.has_counter_service() and loaded.is_open_for_new_customers(),
			"El bar sin mesas vuelve a abrir al cargar la partida")
	sim.open_today = false
	sim.inventory.stock["bebidas"] = 20.0
	for size in [2, 1]:
		sim._add_group(size, [])
	var shared := false
	var separated := true
	var seated := false
	for i in 480:
		sim.update(0.25)
		var taken := {}
		for group in sim.groups:
			if group.table != null:
				for seat in group.table.seats:
					separated = separated and not taken.has(seat)
					taken[seat] = true
		if taken.size() == 3:
			shared = true
			seated = seated or sim.groups.all(func(g): return g.at_table())
		if sim.groups.is_empty():
			break
	t.check(shared and seated and separated, "Dos grupos comparten barra sin compartir taburetes")
	t.check(sim.day_stats.clientes_servidos == 3 and sim.groups.is_empty() and sim.inventory.amount("bebidas") == 20,
			"El personal de barra termina las dos visitas sin copas de espera")
