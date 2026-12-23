extends RefCounted
## Las restricciones se aplican antes de reservar, cobrar y descontar la vitrina.


static func run(t) -> void:
	_recipes(t)
	_service(t)
	_bar(t)
	_groups(t)
	_missing(t)
	_neighbors(t)
	await _ui(t)


static func _shop(t, ids: Array) -> RestaurantSim:
	var sim := RestaurantSim.new(t.load_data(), 720, 93)
	sim.menu.clear()
	for id in ids:
		sim.add_dish(id)
	sim.inventory.restock_to(sim.stock_targets, sim.ingredients)
	return sim


static func _table(t, sim: RestaurantSim, diets: Array) -> CustomerGroup:
	var g: CustomerGroup = t._seated_group(sim, 701, diets.size(), 0)
	for id in diets:
		var who := Neighbor.new()
		who.nombre = "Ana"
		who.profile = { "nombre": "Estudiante", "id": "estudiante" }
		who.budget = 20.0
		who.diet = id
		g.people.append(who)
	g.round = "comida"
	g.set_state(CustomerGroup.State.ESPERANDO_PEDIR)
	sim.customers.ai.ensure(g)
	return g


static func _recipes(t) -> void:
	var sim := _shop(t, ["ensalada_mixta"])
	var orders := sim.customers.orders
	var diets := orders.diets
	t.check(diets.allows("ensalada_mixta", "vegetariana") and not diets.allows("ensalada_mixta", "vegana"),
			"Una ensalada con huevo es vegetariana y queda fuera de la dieta vegana")
	t.check(not diets.allows("pollo_asado", "vegetariana") and not diets.allows("entrecot", "vegetariana")
			and not diets.allows("paella_marisco", "vegetariana") and not diets.allows("paella_marisco", "sin_crustaceos"),
			"Se identifican carnes y marisco por los ingredientes")
	t.check(not diets.allows("cafe", "sin_leche") and not diets.allows("copa_vino", "sin_sulfitos")
			and not diets.allows("frutos_secos", "sin_frutos") and not diets.allows("cana", "sin_gluten"),
			"También se comprueba lo que se sirve directamente en barra")
	var tags := diets.description("croquetas", true)
	t.check(tags.contains("huevo") and tags.contains("gluten") and tags.contains("leche"), "Se ven los tres alérgenos de las croquetas")
	t.check(orders.diet_summary().contains("vegana") and orders.diet_summary().contains("sin huevo"), "La carta señala qué perfiles se quedan fuera")
	sim.add_dish("ensalada_huerta")
	t.check(orders.diet_summary().is_empty(), "La ensalada de la huerta cubre las dietas del juego")
	var bad := diets.profiles.duplicate(true)
	bad.vegana.parte = 1.5
	bad.vegana.evita.append("inventado")
	t.check(DietaryMenu.validate(bad, sim.ingredients).size() == 2, "El catálogo avisa de ingredientes desconocidos y proporciones imposibles")


static func _service(t) -> void:
	var sim := _shop(t, ["ensalada_mixta", "ensalada_huerta", "tarta_queso", "cafe"])
	var g := _table(t, sim, ["vegana"])
	g.person(0).favorites.append("ensalada_mixta")
	sim.prepared.add("ensalada_mixta", 1, 80)
	var target := { "entity": g, "member": 0 }
	var sheet := PersonSheet.build(target, sim)
	t.check(sheet.dieta.contains("huerta") and not sheet.dieta.contains("mixta") and sheet.gustos.is_empty(), "La ficha refleja solo opciones compatibles")
	sim._take_order(g)
	t.check(g.dishes == ["ensalada_huerta"] and g.bill == sim.menu.ensalada_huerta and g.minds[0].spent == g.bill,
			"Se reserva y cobra exclusivamente el principal compatible")
	t.check(sim.prepared.count("ensalada_mixta") == 1, "Ni el plato favorito ni una tanda preparada saltan el filtro de la receta")
	t.check(not sim.customers.orders.can_invite(g), "No se ofrece invitar a la mesa a un postre incompatible")
	g.birthday = true
	var gifts := Conversation.options(target, sim).filter(func(o): return o.id in ["invitar", "tarta"])
	Conversation.choose(target, "tarta", sim)
	t.check(gifts.is_empty() and not g.talked.has("tarta") and sim.day_stats.invitaciones == 0,
			"No se ofrece ni se cobra una tarta de cumpleaños que no puede tomar toda la mesa")
	g.talked["invitar"] = true
	t.check(not sim.customers.ai.plan_after_meal(g), "No pide tarta ni café con leche, incluso si le invitan")


static func _bar(t) -> void:
	var sim := _shop(t, ["pincho_queso", "aceitunas", "cana", "agua_mineral"])
	var g := _table(t, sim, ["sin_gluten"])
	sim._take_order(g)
	t.check(g.dishes == ["aceitunas", "agua_mineral"] and g.bill == sim.menu.aceitunas + sim.menu.agua_mineral,
			"En un bar pide una tapa y una bebida compatibles sin exigir un principal")
	t.check(not sim.day_stats.has("sin_opcion"), "El tapeo cuenta como comida")
	t.check(not sim.customers.orders.compatible("cana", null, true), "Se conserva la restricción de alcohol para menores")
	var drinks := _shop(t, ["cana", "agua_mineral"])
	var guest := _table(t, drinks, ["sin_gluten"])
	drinks._take_order(guest)
	t.check(guest.dishes == ["agua_mineral"] and drinks.customers.orders.diet_summary() == "" and not drinks.day_stats.has("sin_opcion"),
			"En una barra de bebidas se revisan las bebidas, sin penalizar que no haya platos")
	var cafe := _shop(t, ["cafe", "cafe_solo"])
	var coffee := _table(t, cafe, ["sin_leche"])
	var milk := cafe.inventory.amount("leche")
	cafe._take_order(coffee)
	cafe._serve(coffee)
	t.check(coffee.dishes == ["cafe_solo"] and cafe.inventory.amount("leche") == milk and coffee.bill == cafe.menu.cafe_solo,
			"El café solo se cobra a su precio y no consume leche")
	t.check(coffee.minds[0].drink_left == 0.0 and coffee.minds[0].eat_kind == "cafe" and coffee.minds[0].eat_left > 0.0,
			"La taza se termina como un café, sin añadir un vaso de bebida")
	var bar := _shop(t, ["cana", "cafe_solo"])
	var pair := _table(t, bar, ["", "sin_gluten"])
	pair.rounds_done.append("bebidas")
	pair.minds[0].served_at = bar.minutes
	bar._take_order(pair)
	t.check(pair.dishes == ["cafe_solo"] and pair.items[0].quien == 1, "La cerveza del acompañante no impide pedir un café individual")


static func _groups(t) -> void:
	var sim := _shop(t, ["pincho_queso", "frutos_secos", "aceitunas"])
	var g := _table(t, sim, ["vegana", "sin_frutos"])
	var orders := sim.customers.orders
	var item := orders._take("entrante", null, false, -1, "", g.minds)
	t.check(item.get("receta") == "aceitunas" and item.quien == -1, "Lo compartido respeta a cada comensal")
	sim.remove_dish("aceitunas")
	t.check(orders.choose("entrante", null, false, g.minds) == "", "Se omite el entrante si no lo puede comer toda la mesa")
	var meal := _shop(t, ["ensalada_mixta", "aceitunas"])
	var person := _table(t, meal, ["sin_huevo"])
	meal._take_order(person)
	t.check(person.dishes == ["aceitunas"] and person.bill == meal.menu.aceitunas, "Un entrante puede sustituir al principal, a su propio precio")


static func _missing(t) -> void:
	var sim := _shop(t, ["ensalada_mixta"])
	var g := _table(t, sim, ["sin_huevo", ""])
	sim._take_order(g)
	t.check(g.dishes == ["ensalada_mixta"] and g.items[0].quien == 1 and g.bill == sim.menu.ensalada_mixta and g.minds[0].spent == 0,
			"Si solo come un miembro de la mesa, se cobra un plato")
	sim.customers.orders.note_unmet(g)
	t.check(sim.day_stats.get("sin_opcion", {}) == { "Sin huevo": 1 } and g.minds[0].marks.has("sin_opcion") and not g.minds[1].marks.has("sin_opcion"),
			"El informe y el recuerdo identifican una sola vez a la persona sin alternativa")
	t.check(Conversation._food_opinion(g, sim, 0).contains("dieta"), "El cliente sin opción no opina del plato de su acompañante")
	var empty := _shop(t, ["ensalada_mixta", "ensalada_huerta"])
	var hungry := _table(t, empty, ["vegana"])
	empty.inventory.stock.clear()
	empty._take_order(hungry)
	t.check(not empty.day_stats.has("sin_opcion") and hungry.left_angry, "La falta de ingredientes no cuenta como fallo de la carta")
	var drinks := _shop(t, ["ensalada_mixta", "agua_mineral"])
	var paid := _table(t, drinks, ["vegana"])
	paid.served_any = true
	paid.rounds_done.append("bebidas")
	paid.bill = drinks.menu.agua_mineral
	drinks._take_order(paid)
	t.check(paid.state == CustomerGroup.State.SOBREMESA and paid.bill == drinks.menu.agua_mineral and not paid.left_angry,
			"Si se sirvió bebida antes de conocer la restricción, se conserva su cuenta")


static func _neighbors(t) -> void:
	var start: Dictionary = t.load_data("universitario")
	var sim := RestaurantSim.new(start, 720, 70)
	sim.menu.clear()
	sim.add_dish("cafe")
	var restrictions := 0
	var tastes := true
	for who in sim.population.neighbors:
		if who.diet != "":
			restrictions += 1
			for id in who.favorites:
				tastes = tastes and sim.customers.orders.compatible(id, who)
	t.check(restrictions > 0 and restrictions < sim.population.neighbors.size() and tastes, "El barrio incluye perfiles estables con gustos compatibles")
	var state := SaveGame.serialize(sim, sim.minutes)
	var loaded := SaveGame.restore(start, SaveGame.from_bytes(SaveGame.to_bytes(state)))
	var names := func(n: Neighbor): return n.diet
	t.check(sim.population.neighbors.map(names) == loaded.population.neighbors.map(names), "Las restricciones viajan con cada vecino al guardar y cargar")
	for person in state.vecinos:
		person.erase("dieta")
	var old := SaveGame.restore(start, state)
	t.check(old.population.neighbors.all(func(n: Neighbor): return n.diet == ""), "Los vecinos antiguos no cambian de dieta al cargar")
	t.check(old.menu == sim.menu and not old.menu.has("cafe_solo"), "El café solo no se añade a las cartas que ya tenían cortado")


static func _ui(t) -> void:
	var game = t.root.get_node("Game")
	var old = game._sim
	game._sim = _shop(t, ["ensalada_mixta"])
	var screen := ComputerScreen.new()
	screen.theme = load("res://ui/theme/game_theme.tres")
	t.root.add_child(screen)
	await t.process_frame
	screen.open("carta")
	await t.process_frame
	var buttons := screen.find_children("*", "Button", true, false).filter(func(b): return b.text == "Vegana · 0")
	t.check(buttons.size() == 1, "Desde Carta se ve cuántas opciones tiene cada dieta")
	if not buttons.is_empty():
		buttons.front().pressed.emit()
		var labels := screen.find_children("*", "Label", true, false)
		t.check(labels.any(func(l): return l.text.contains("Puedes añadir") and l.text.contains("huerta")), "Al tocar el perfil se proponen alternativas")
	screen.queue_free()
	await t.process_frame
	game._sim = old
