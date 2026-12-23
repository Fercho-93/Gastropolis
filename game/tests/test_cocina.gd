extends RefCounted
## Pruebas del camino de la comida (GDD 5.5): proveedores (Suppliers), despensa con lotes,
## capacidad y cajas (Pantry) y platos hechos por adelantado (PreparedDishes).
## `t` es el ejecutor (run_tests.gd): t.check(...), t.load_data(...), t.stock_pantry(...).

const DAY := RestaurantSim.MINUTES_PER_DAY


static func run(t) -> void:
	_data(t)
	_suppliers(t)
	_unreliable_supplier(t)
	_lots_and_expiry(t)
	_capacity(t)
	_boxes(t)
	_staff_stores_boxes(t)
	_unfinished_bar_delivery(t)
	_batches(t)
	_cooks_prepare(t)
	_manager_prepares(t)
	_serve_ready_dishes(t)
	_leaving_group(t)
	_reservations(t)
	_batch_lots(t)
	_saved(t)
	_debug_shortcuts(t)


## El restaurante de siempre, con su cocina montada y su personal.
static func _classic(t, hour := 9.0, seed_value := 5) -> RestaurantSim:
	return RestaurantSim.new(t.load_data("universitario"), hour * 60.0, seed_value)


static func _advance(sim: RestaurantSim, minutes: float) -> void:
	var end := sim.minutes + minutes
	while sim.minutes < end:
		sim.update(0.25)


static func _data(t) -> void:
	var sim := _classic(t)
	for id in sim.ingredients:
		t.check(not sim.suppliers.supplier(sim.suppliers.category_of(id)).is_empty(), "alguien vende «%s»" % id)
		t.check(sim.pantry.volume_of(id) > 0.0, "«%s» ocupa sitio" % id)
		t.check(is_equal_approx(sim.suppliers.price_of(id), float(sim.ingredients[id]["precio_base"])), "con el proveedor de siempre, «%s» cuesta lo de siempre" % id)
	for c in sim.suppliers.categories():
		t.check(c["proveedores"].size() >= 2, "en «%s» se puede elegir" % c["nombre"])
	t.check(sim.prepared.can_prepare("tortilla_patatas") and not sim.prepared.can_prepare("entrecot"), "la tortilla se adelanta; el entrecot, no")


static func _suppliers(t) -> void:
	var sim := _classic(t)
	var order := { "tomate": 10.0, "pollo": 5.0 }
	var before: float = sim.suppliers.quote(order)["total"]
	t.check(sim.suppliers.set_supplier("huerta", "no_existe") != "" and sim.suppliers.set_supplier("fresco", "congelados_norte") == "", "se elige proveedor de los que hay")
	var cheap := sim.suppliers.quote(order)
	t.check(cheap["total"] < before and is_zero_approx(cheap["portes"]), "uno barato abarata el pedido (%.1f -> %.1f €)" % [before, cheap["total"]])
	t.check(sim.suppliers.quality_of("pollo") < 0.0 and is_zero_approx(sim.suppliers.quality_of("tomate")), "a cambio de peor género, y solo en su reparto")
	sim.suppliers.set_supplier("fresco", "lonja_y_dehesa")
	var small := sim.suppliers.quote({ "pollo": 1.0 })
	var big := sim.suppliers.quote({ "pollo": 60.0 })
	t.check(small["portes"] > 0.0 and is_zero_approx(big["portes"]), "por debajo del pedido mínimo se pagan portes")
	# El género bueno se nota en el plato.
	sim.inventory.stock["pollo"] = 0.0
	sim.pantry.add_lot("pollo", 5.0, sim.suppliers.quality_of("pollo"))
	t.check(sim.pantry.quality(sim.recipes["pollo_asado"]) > 0.0, "el buen género mejora el plato")


static func _unreliable_supplier(t) -> void:
	var short := 0
	for i in 40:
		var sim := _classic(t, 9.0, 100 + i)
		sim.suppliers.set_supplier("huerta", "agromayor")
		sim.inventory.stock["tomate"] = 0.0
		sim.inventory.stock["lechuga"] = 0.0
		var money := sim.finances.money
		var cost := sim.order_cost()
		sim.suppliers.deliver(true)
		if sim.inventory.amount("tomate") < float(sim.stock_targets["tomate"]) - 0.01 or sim.inventory.amount("lechuga") < float(sim.stock_targets["lechuga"]) - 0.01:
			short += 1
			t.check(money - sim.finances.money < cost - 0.01, "lo que no traen no se cobra")
	t.check(short >= 1 and short <= 15, "Agromayor falla de vez en cuando (%d de 40)" % short)


static func _lots_and_expiry(t) -> void:
	var sim := _classic(t)
	var reports: Array[Dictionary] = []
	sim.day_closed.connect(func(r: Dictionary): reports.append(r))
	sim.stock_targets.clear()  # Que nadie compre: solo cuenta lo que ponemos aquí.
	sim.menu.clear()
	sim.inventory.stock.clear()
	sim.pantry.lots.clear()
	sim.pantry.add_lot("lechuga", 2.0, 0.0)
	var life := sim.pantry.shelf_days("lechuga")
	t.check(sim.pantry.days_left("lechuga") == life and life >= 2, "recién llegada, dura %d días" % life)
	_advance(sim, DAY)
	sim.pantry.add_lot("lechuga", 1.0, 0.0)
	t.check(sim.pantry.days_left("lechuga") == life - 1, "manda lo más antiguo")
	sim.inventory.stock["lechuga"] = 2.5
	sim.pantry.sync()
	t.check(is_equal_approx(sim.pantry.lots["lechuga"][0]["cantidad"], 1.5), "se gasta primero lo más antiguo")
	while sim.pantry.days_left("lechuga") > 1:
		_advance(sim, 60.0)
	t.check(is_equal_approx(sim.pantry.expiring_tonight().get("lechuga", 0.0), 1.5), "se avisa de lo que caduca esta noche")
	_advance(sim, DAY)
	t.check(is_equal_approx(sim.inventory.amount("lechuga"), 1.0) or is_zero_approx(sim.inventory.amount("lechuga")), "lo caducado se tira (quedan %.1f)" % sim.inventory.amount("lechuga"))
	var wasted := 0.0
	for r in reports:
		wasted += float(r["merma"])
	t.check(wasted > 0.0, "y se apunta como merma (%.2f €)" % wasted)


static func _capacity(t) -> void:
	var sim := _classic(t)
	var cold := sim.pantry.capacity("frio")
	var dry := sim.pantry.capacity("seco")
	var dishes := sim.prepared.capacity()
	sim.free_build = true
	var placed := false
	for y in sim.layout.size.y:
		for x in sim.layout.size.x:
			if not placed and sim.buy_furniture("nevera", Vector2i(x, y), 0) == "":
				placed = true
	t.check(placed and sim.pantry.capacity("frio") > cold and sim.prepared.capacity() > dishes, "una nevera da sitio para género y platos hechos")
	t.check(is_equal_approx(sim.pantry.capacity("seco"), dry), "y no para lo seco")
	# Lo que no cabe se estropea esa noche.
	var other := _classic(t)
	other.stock_targets.clear()
	other.menu.clear()
	other.inventory.stock = { "patata": other.pantry.capacity("seco") * 2.0 / other.pantry.volume_of("patata") }
	other.pantry.sync()
	t.check(other.pantry.overflowing(), "el doble de patatas no cabe")
	_advance(other, DAY)
	t.check(other.pantry.used("seco") <= other.pantry.capacity("seco") + 0.1 and other.inventory.amount("patata") > 0.0, "por la mañana solo queda lo que cabía")


static func _boxes(t) -> void:
	var sim := _classic(t)
	for id in ["lechuga", "tomate", "patata", "arroz"]:
		sim.inventory.stock[id] = 0.0
	sim.suppliers.deliver(true)
	var count := sim.pantry.boxes.size()
	t.check(count >= 2 and count <= 6, "el pedido llega en cajas (%d)" % count)
	t.check(sim.pantry.boxes[0]["frio"], "primero, las de frío")
	t.check(sim.inventory.amount("tomate") > 0.0, "y el género ya se puede usar")
	t.check(sim.layout.can_stand(sim.pantry.boxes_cell()), "se dejan donde se puede llegar")
	var fresh := ""
	for id in sim.pantry.boxes[0]["productos"]:
		fresh = id
	var left := sim.pantry.days_left(fresh)
	sim.staff.clear()
	_advance(sim, 200.0)
	t.check(sim.pantry.boxes.size() == count and sim.pantry.days_left(fresh) == left - 1, "si nadie las guarda, lo fresco dura un día menos")
	# El gestor las guarda y termina solo.
	sim.set_manager_covering("almacen")
	_advance(sim, 60.0)
	t.check(sim.pantry.boxes.is_empty() and sim.manager.covering == "", "el gestor guarda el pedido y queda libre (%d cajas)" % sim.pantry.boxes.size())


static func _staff_stores_boxes(t) -> void:
	var sim := _classic(t, 9.0, 12)
	_advance(sim, 3.0 * 60.0 + 90.0)
	t.check(sim.pantry.boxes.is_empty(), "el personal guarda solo el pedido de las 11:00")


static func _unfinished_bar_delivery(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim: RestaurantSim = t.built(RestaurantSim.new(data.sim_data("universitario", "pequeno"), 720, 71))
	data.free()
	var counter := Vector2i(3, 2)
	t.check(sim.buy_furniture("barra_bar", counter, 0) == "", "Se instala el mostrador antes de comprar las mesas")
	sim.add_dish("agua_mineral")
	sim.add_dish("frutos_secos")
	sim.suppliers.deliver(true)
	var cold := sim.pantry.storage_cell(true)
	var dry := sim.pantry.storage_cell(false)
	t.check(not sim.is_open_for_new_customers() and not sim.pantry.boxes.is_empty()
			and sim.layout.reachable_floor(cold) and sim.layout.reachable_floor(dry)
			and counter.distance_squared_to(cold) == 1 and counter.distance_squared_to(dry) == 1,
			"El pedido se puede guardar junto a la barra sin mesas, taburetes ni pase")
	if cold != RestaurantLayout.NONE and dry != RestaurantLayout.NONE:
		sim.set_manager_covering("almacen")
		_advance(sim, 30)
		t.check(sim.pantry.boxes.is_empty(), "Antes de abrir, el gestor guarda la bebida y los frutos secos")
	t.check(sim.buy_furniture("mesa_alta_2", Vector2i(4, 6), 0) == "", "Se añade la mesa después del pedido")
	var posts := sim.layout.bar_posts().duplicate()
	cold = sim.pantry.storage_cell(true)
	t.check(posts.size() > 1 and cold == posts.back() and sim.layout.bar_posts() == posts,
			"Descargar por el extremo libre no cambia el puesto del empleado de barra")
	dry = sim.pantry.storage_cell(false)
	t.check(dry == cold and sim.layout.bar_posts() == posts, "Las dos cajas usan el mismo extremo sin invertir los puestos")


static func _batches(t) -> void:
	var sim := _classic(t)
	var p := sim.prepared
	var reports: Array[Dictionary] = []
	sim.day_closed.connect(func(r: Dictionary): reports.append(r))
	t.check(p.next_batch().is_empty(), "sin objetivos no se adelanta nada")
	t.check(p.request_batch("entrecot") != "", "el entrecot no se puede adelantar")
	t.check(p.request_batch("tortilla_patatas") == "" and p.pending("tortilla_patatas") == 6, "se encarga una tanda de tortilla")
	var eggs := sim.inventory.amount("huevo")
	var ticket := p.start_next()
	t.check(ticket["receta"] == "tortilla_patatas" and ticket["tanda"] == 6 and p.requests.is_empty(), "la tanda sale con sus seis raciones")
	t.check(is_equal_approx(sim.inventory.amount("huevo"), eggs - 18.0), "y gasta sus ingredientes al empezar")
	var one := float(sim.recipes["tortilla_patatas"]["tiempo_prep_min"])
	t.check(p.base_minutes(ticket) > one and p.base_minutes(ticket) < one * 3.0, "seis a la vez cunden más que una a una")
	p.abandon(ticket)
	t.check(is_equal_approx(sim.inventory.amount("huevo"), eggs), "si se deja a medias, los ingredientes vuelven")
	# Objetivos: se repone cuando falta media tanda, no por una ración suelta.
	p.set_target("tortilla_patatas", 6)
	p.add("tortilla_patatas", 5, 60.0)
	t.check(p.pending("tortilla_patatas") == 1 and p.next_batch().is_empty(), "por una ración no se enciende el fuego")
	for i in 3:
		p.take("tortilla_patatas")
	t.check(p.next_batch().get("raciones", 0) == 4, "si faltan cuatro, sí")
	p.set_target("tortilla_patatas", 0)
	t.check(p.next_batch().is_empty(), "y sin objetivo se deja de hacer")
	# Lo hecho caduca; lo recién hecho no.
	p.add("ensalada_mixta", 3, 60.0)
	t.check(p.days_left("ensalada_mixta") == 1 and p.days_left("tortilla_patatas") == 2, "cada plato dura lo suyo")
	p.apply_suggestions()
	t.check(p.targets.has("flan") and not p.targets.has("entrecot") and PreparedDishes._sum(p.targets) <= p.capacity(), "las sugerencias caben en la nevera")
	sim.remove_dish("flan")
	t.check(not p.targets.has("flan"), "al quitar un plato de la carta se deja de preparar")
	p.targets.clear()
	p.add("ensalada_mixta", 80, 60.0)
	_advance(sim, DAY)
	t.check(p.count("ensalada_mixta") == 0 and int(reports[0]["platos_caducados"]) >= 1, "la ensalada de ayer se tira")
	t.check(p.sold.has("tortilla_patatas"), "y se apunta lo vendido para sugerir")
	# Sin sitio no se cocina más.
	p.ready.clear()
	p.add("macarrones_queso", p.capacity(), 50.0)
	t.check(p.request_batch("tortilla_patatas") != "" and p.free_room() == 0, "con la nevera llena no caben más platos")


static func _cooks_prepare(t) -> void:
	var sim := _classic(t, 9.0, 7)
	sim.prepared.set_target("tortilla_patatas", 6)
	sim.prepared.set_target("flan", 4)
	_advance(sim, 150.0)
	t.check(sim.prepared.count("tortilla_patatas") >= 1 and sim.prepared.count("flan") >= 1, "por la mañana los cocineros adelantan los platos (%d y %d)" % [sim.prepared.count("tortilla_patatas"), sim.prepared.count("flan")])
	t.check(sim.day_stats["platos_preparados"] >= 6, "y cuentan en el día")


## Sin cocineros, el gestor los adelanta con sus tres pasos (preparar, al fuego, recoger).
static func _manager_prepares(t) -> void:
	var sim := _classic(t, 9.0, 7)
	for s in sim.staff.duplicate():
		if s.rol == "cocina":
			sim.staff.erase(s)
	t.check(sim.prepared.request_batch("macarrones_queso") == "", "el gestor se encarga una tanda")
	sim.set_manager_covering("cocina")
	_advance(sim, 100.0)
	t.check(sim.prepared.count("macarrones_queso") + int(sim.day_stats["platos_tirados"]) >= 6, "y la cocina él (%d hechos, %s)" % [sim.prepared.count("macarrones_queso"), sim.manager.covering])


## Con los platos ya hechos las mesas esperan menos y salen de la nevera, no de la despensa.
static func _serve_ready_dishes(t) -> void:
	var sim := _classic(t, 12.0, 3)
	for id in sim.menu:
		if sim.prepared.can_prepare(id):
			sim.prepared.add(id, 30, 70.0)
	var line: Dictionary = sim.customers.orders._take("principal", null, false, 0)
	while not line.get("hecho", false):
		line = sim.customers.orders._take("principal", null, false, 0)
	t.check(line["calidad"] == 70.0 and line["quien"] == 0, "se sirve lo que ya estaba hecho")
	t.check(sim.prepared.base_minutes(line) < float(sim.recipes[line["receta"]]["tiempo_prep_min"]), "y solo hay que acabarlo")
	var before := sim.prepared.total()
	_advance(sim, 180.0)
	t.check(int(sim.day_stats["grupos_servidos"]) > 0 and sim.prepared.total() < before - 3, "las mesas los van gastando (%d -> %d)" % [before, sim.prepared.total()])
	# Un plato sin ingredientes pero hecho se puede servir.
	for id in sim.recipes["flan"]["ingredientes"]:
		sim.inventory.stock[id] = 0.0
	t.check(not sim.dishes_without_stock().has("flan") and sim.customers.orders.available("flan"), "el flan hecho se vende aunque no queden huevos")


static func _leaving_group(t) -> void:
	var sim := _classic(t, 12.0, 3)
	while sim.groups.is_empty():
		sim.update(0.25)
	var g: CustomerGroup = sim.groups[0]
	sim.prepared.add("ensalada_mixta", sim.prepared.free_room() - 1, 68.0)
	sim.kitchen_queue.append({ "grupo": g, "receta": "flan", "hecho": true, "calidad": 64.0, "dia": sim.day() })
	var had := sim.prepared.count("flan")
	var room := sim.prepared.free_room()
	t.check(room == 0 and sim.prepared.request_batch("tortilla_patatas") != "",
			"Una ración reservada sigue ocupando su hueco hasta que la recoge cocina")
	var saved := SaveGame.serialize(sim, sim.minutes)
	var again := SaveGame.restore(t.load_data("universitario"), saved)
	t.check(again.prepared.count("flan") == had + 1 and sim.prepared.count("flan") == had,
			"Al cargar se devuelve el flan en espera sin alterar la partida en curso")
	sim.customers.leave(g)
	t.check(sim.prepared.count("flan") == had + 1 and sim.prepared.free_room() == room,
			"Si la mesa se va, el flan que nadie ha tocado vuelve a su sitio en la nevera")


## El huevo de ayer se consume primero, aunque una reserva abarque dos entregas.
static func _two_lots(t) -> RestaurantSim:
	var sim := _classic(t, 12.0, 3)
	sim.menu = { "tortilla_patatas": 6.0, "flan": 3.0 }
	sim.inventory.stock["huevo"] = 0.0
	sim.pantry.add_lot("huevo", 2, 4)
	sim.minutes += DAY
	sim.pantry.add_lot("huevo", 20, -3)
	return sim


static func _reservations(t) -> void:
	var sim := _two_lots(t)
	var first: CustomerGroup = t._seated_group(sim, 100, 1, 0)
	first.round = "comida"
	sim.customers.take_order(first)
	t.check(sim.kitchen_queue.size() == 1 and sim.inventory.amount("huevo") == 19,
			"Al tomar nota se apartan los tres huevos de la tortilla")
	var again := SaveGame.restore(t.load_data("universitario"), SaveGame.serialize(sim, sim.minutes))
	t.check(again.inventory.amount("huevo") == 22 and again.pantry.lots.huevo[0].dia == 0
			and again.pantry.lots.huevo[0].calidad == 4 and sim.inventory.amount("huevo") == 19,
			"Al cargar se liberan las reservas intactas con su fecha y calidad")
	var second: CustomerGroup = t._seated_group(sim, 101, 1, 1)
	second.round = "comida"
	sim.customers.take_order(second)
	sim.customers.leave(first)
	t.check(sim.kitchen_queue.size() == 1 and sim.inventory.amount("huevo") == 19
			and sim.pantry.lots.huevo[0].cantidad == 2 and sim.pantry.lots.huevo[0].dia == 0
			and sim.pantry.lots.huevo[1].cantidad == 17 and sim.pantry.lots.huevo[1].calidad == -3,
			"Cancelar solo una mesa devuelve a sus lotes los huevos sin tocar")
	t.check(sim.kitchen.manager_next_prep(sim.manager), "El gestor empieza la segunda tortilla")
	again = SaveGame.restore(t.load_data("universitario"), SaveGame.serialize(sim, sim.minutes))
	t.check(again.inventory.amount("huevo") == 19 and again.pantry.lots.huevo == sim.pantry.lots.huevo,
			"Guardar durante la preparación de una comanda no devuelve el género ya utilizado")
	sim.customers.leave(second)
	t.check(sim.inventory.amount("huevo") == 19 and sim.kitchen_queue.is_empty(),
			"Una vez iniciada la preparación no se devuelven ingredientes")
	var third: CustomerGroup = t._seated_group(sim, 102, 1, 0)
	sim.kitchen_queue.append({ "grupo": third, "receta": "flan", "hecho": true, "calidad": 64.0, "dia": sim.day() })
	sim.kitchen.manager_put_on_fire()
	t.check(sim.manager.tickets.is_empty() and sim.kitchen_queue.size() == 1,
			"Cancelar la tortilla del gestor no adelanta el flan de otra mesa")
	if sim.kitchen_queue.is_empty():
		return
	var cook := sim.cooks()[0]
	sim.kitchen._start_ticket(cook, sim.kitchen_queue.pop_front())
	sim.kitchen.requeue(cook.tickets)
	sim.customers.leave(third)
	t.check(sim.prepared.count("flan") == 0, "Un flan empezado y devuelto a la cola no vuelve a la nevera")


static func _batch_lots(t) -> void:
	var sim := _two_lots(t)
	var original: Array = sim.pantry.lots.huevo.duplicate(true)
	sim.prepared.request_batch("tortilla_patatas")
	var ticket := sim.prepared.start_next()
	sim.manager.task["tanda"] = ticket
	var state := SaveGame.serialize(sim, sim.minutes)
	var loaded := SaveGame.restore(t.load_data("universitario"), SaveGame.from_bytes(SaveGame.to_bytes(state)))
	t.check(loaded.pantry.lots.huevo == original and loaded.inventory.amount("huevo") == 22
			and sim.inventory.amount("huevo") == 4 and sim.pantry.lots.huevo[0].cantidad == 4,
			"Guardar una tanda respeta los dos lotes, sin renovar ni duplicar los huevos")
	sim.manager.task.clear()
	sim.prepared.abandon(ticket)
	t.check(sim.pantry.lots.huevo == original and sim.inventory.amount("huevo") == 22,
			"Interrumpir una tanda conserva la antigüedad y calidad del género")


static func _saved(t) -> void:
	var sim := _classic(t, 9.0, 7)
	sim.suppliers.set_supplier("huerta", "ecohuerta")
	sim.prepared.set_target("flan", 5)
	sim.prepared.request_batch("tortilla_patatas")
	sim.prepared.add("paella_marisco", 3, 66.0)
	sim.inventory.stock["tomate"] = 0.0
	sim.suppliers.deliver(true)
	var eggs := sim.inventory.amount("huevo")
	_advance(sim, 1.0)
	t.check(sim.prepared.cooking() > 0, "hay una tanda en marcha")
	var state := SaveGame.serialize(sim, sim.minutes)
	var again := SaveGame.restore(t.load_data("universitario"), SaveGame.from_bytes(SaveGame.to_bytes(state)))
	t.check(again.suppliers.chosen["huerta"] == "ecohuerta", "se guarda el proveedor")
	t.check(again.prepared.targets.get("flan", 0) == 5 and again.prepared.count("paella_marisco") == 3, "los objetivos y los platos hechos")
	t.check(again.pantry.boxes.size() == sim.pantry.boxes.size() and again.pantry.free_box().size() > 0, "las cajas por guardar")
	t.check(is_equal_approx(again.inventory.amount("huevo"), eggs), "y los ingredientes de lo que estaba al fuego (%.1f de %.1f huevos)" % [again.inventory.amount("huevo"), eggs])
	# Una partida de antes, sin nada de esto, se carga igual.
	for key in ["despensa", "proveedores", "platos_hechos"]:
		state.erase(key)
	var old := SaveGame.restore(t.load_data("universitario"), SaveGame.from_bytes(SaveGame.to_bytes(state)))
	t.check(old.prepared.total() == 0 and old.pantry.days_left("huevo") > 1, "una partida antigua sigue con su despensa")


static func _debug_shortcuts(t) -> void:
	# Los atajos del menú de pruebas para ver todo esto sin esperar.
	var sim := _classic(t)
	DebugActions.delivery(sim)
	t.check(not sim.pantry.free_box().is_empty(), "atajo: llega un pedido con cajas")
	DebugActions.ready_dishes(sim)
	t.check(sim.prepared.total() > 0 and sim.prepared.total() <= sim.prepared.capacity(), "atajo: nevera con platos hechos")
	DebugActions.expiring_goods(sim)
	var expiring := sim.pantry.expiring_tonight()
	t.check(expiring.has("tomate") and not expiring.has("arroz"), "atajo: solo caduca lo fresco")
	# El camino entero desde un local recién montado: carta, pedido, cajas, tanda y nevera.
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var new_sim := RestaurantSim.new(data.sim_data("universitario", data.locales.keys()[0]), 9.0 * 60.0, 5)
	data.free()
	var built := DebugActions.new_kitchen(new_sim)
	t.check(built.begins_with("Local montado") and not new_sim.free_build, "atajo: cocina recién montada (%s)" % built)
	t.check(new_sim.menu.is_empty() and new_sim.pantry.used("frio") == 0.0, "sin carta y con la despensa vacía")
	t.check(is_equal_approx(new_sim.suppliers.dish_cost(new_sim.recipes["flan"]), RecipeCosting.cost(new_sim.recipes["flan"], new_sim.ingredients)),
			"con los proveedores de siempre, el plato cuesta lo de siempre")
	t.check(new_sim.add_dish("flan") == "", "se elige el primer plato")
	DebugActions.delivery(new_sim)
	new_sim.set_manager_covering("todo")
	new_sim.set_manager_covering("almacen")
	_advance(new_sim, 60.0)
	t.check(new_sim.pantry.boxes.is_empty(), "el gestor guarda las cajas")
	t.check(new_sim.manager.covering == "todo", "y vuelve a encargarse de todo")
	t.check(new_sim.prepared.request_batch("flan") == "", "se encarga una tanda de flanes")
	new_sim.set_manager_covering("cocina")
	_advance(new_sim, 90.0)
	t.check(new_sim.prepared.count("flan") > 0, "y acaban en la nevera (%d)" % new_sim.prepared.count("flan"))
