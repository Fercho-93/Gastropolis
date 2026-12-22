extends RefCounted
## Cocinar paso a paso: cada receta con sus pasos, el gestor cocinando él solo todos los
## platos, hacia dónde se mira en cada mueble y los gestos y utensilios del personaje.


static func run(t) -> void:
	_steps(t)
	_places(t)
	_manager_cooks_everything(t)
	_interrupted(t)
	_gestures(t)
	_dishes(t)
	_alone_in_kitchen(t)
	_heat(t)
	_full_kitchen(t)
	_live_view(t)
	_carrying(t)


static func _sim(t, recipe_seed: int) -> RestaurantSim:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim: RestaurantSim = t.built(RestaurantSim.new(data.sim_data("universitario", "mediano"), 11 * 60, recipe_seed))
	data.free()
	t.stock_pantry(sim)
	return sim


static func _steps(t) -> void:
	var recipes: Dictionary = t.load_data()["recipes"]
	var errors := RecipeSteps.validate(recipes)
	t.check(errors.is_empty(), "todas las recetas tienen sus pasos (%s)" % str(errors))
	t.check(not RecipeSteps.validate({ "sopa": {} }).is_empty(), "una receta sin pasos se avisa")
	for id in recipes:
		var steps := RecipeSteps.of(id)
		var places := steps.map(func(s): return s["sitio"])
		for need in recipes[id].get("equipo", []):
			t.check(places.has(need), "%s: si pide %s, se usa" % [id, need])
		t.check(steps[-1]["sitio"] == "pase", "%s acaba en el pase" % id)
		t.check(RecipeSteps.index_at(steps, 0.0) == 0 and RecipeSteps.index_at(steps, 1.0) == steps.size() - 1, "%s: del primer paso al último" % id)
	var used := {}
	for id in recipes:
		for s in RecipeSteps.of(id):
			used[s["actividad"]] = true
	for a in RecipeSteps.ACTIVITIES:
		t.check(used.has(a), "el gesto «%s» lo usa alguna receta" % a)


## En cada paso se pone junto al mueble que toca y mirándolo.
static func _places(t) -> void:
	_places_in(t, _sim(t, 21))
	var sim := RestaurantSim.new(t.load_data(), 11 * 60, 21)
	_places_in(t, sim)
	# En la cocina ya montada se llega a todo el equipo, y si otro lo usa, no se hace cola.
	for c in sim.cooks():
		for place in ["nevera", "horno", "plancha", "encimera", "pase"]:
			t.check(sim.kitchen.spot(place, c) != RestaurantLayout.NONE, "%s llega a: %s" % [c.nombre, place])
	var cook: StaffMember = sim.cooks()[0]
	sim.cooks()[1].kitchen_step = { "celda": sim.kitchen.spot("nevera", cook) }
	var waiting := sim.kitchen.step_for({}, "flan", 0.0, cook.id, cook.home, {})
	t.check(waiting["celda"] == cook.home and waiting["actividad"] == "vigilar", "con la nevera ocupada, espera en su fogón")


static func _places_in(t, sim: RestaurantSim) -> void:
	var home := sim.manager_cook_cell()
	for id in sim.recipes:
		var steps := RecipeSteps.of(id)
		for s in steps:
			var ticket := { "receta": id }
			var step := sim.kitchen.step_for(ticket, id, float(s["hasta"]) - 0.01, -1, home, {})
			var cell: Vector2i = step["celda"]
			t.check(sim.layout.can_stand(cell), "%s: de pie en un sitio libre" % id)
			t.check(absi(step["mira"].x) + absi(step["mira"].y) == 1, "%s: mira a un lado" % id)
			if step["mueble"] != "barra":
				var there := false
				for f in sim.layout.furniture:
					if f["tipo"] == step["mueble"] and sim.layout.footprint(f["tipo"], f["celda"], f["rot"])["solid"].has(cell + step["mira"]):
						there = true
				t.check(there or step["mueble"] in ["fogon", ""], "%s: tiene delante su %s" % [id, step["mueble"]])
			t.check(is_same(sim.kitchen.step_for(ticket, id, float(s["hasta"]) - 0.01, -1, home, step), step), "el mismo paso no se rehace")


## Sin ningún cocinero, el gestor hace todos los platos: prepara, vigila el fuego y emplata.
static func _manager_cooks_everything(t) -> void:
	var sim := _sim(t, 22)
	for c in sim.cooks():
		sim.fire(c)
	for id in sim.recipes:
		if not sim.can_cook(id):
			continue
		sim.kitchen_queue.clear()
		sim.manager.tickets.clear()
		sim.manager.energy = 100.0
		sim.set_manager_covering("cocina")
		var g := CustomerGroup.new()
		g.state = CustomerGroup.State.ESPERANDO_COMIDA
		g.dishes.assign([id])
		sim.kitchen_queue.append({ "grupo": g, "receta": id })
		var done := {}
		var texts := {}
		for i in 60 * 10:
			sim.manager.energy = 100.0
			sim.kitchen.manager_cooking.update()
			sim._update_manager(0.1)
			sim.kitchen.update_manager_dishes(0.1)
			var step := sim.manager.cooking
			if not step.is_empty() and sim.manager.mover.arrived() and sim.manager.mover.last_cell == step["celda"]:
				done[step["actividad"]] = true
				texts[sim.manager.describe()] = true
			if g.dishes_ready > 0:
				break
		sim._update_manager(0.1)
		t.check(g.dishes_ready == 1, "el gestor cocina solo: %s" % id)
		t.check(sim.manager.cooking.is_empty(), "al terminar %s recoge los utensilios" % id)
		if float(sim.recipes[id]["tiempo_prep_min"]) >= 5.0:
			t.check(done.size() >= 3, "%s: se le ve hacer varios pasos (%s)" % [id, str(done.keys())])


## Si le mandan otra cosa con un plato al fuego, va; y el plato se sigue haciendo.
static func _interrupted(t) -> void:
	var sim := _sim(t, 23)
	var m := sim.manager
	m.covering = "cocina"
	m.tickets = [{ "grupo": null, "receta": "paella_marisco", "tiempo": 8.0, "total": 10.0, "listo": false, "espera": 0.0 }]
	sim.kitchen.manager_cooking.update()
	t.check(m.cooking.get("receta", "") == "paella_marisco", "con un plato al fuego, está pendiente de él")
	m.task = { "tipo": "fregar", "fase": "ir" }
	sim.kitchen.manager_cooking.update()
	t.check(m.cooking.is_empty(), "si tiene otra tarea, deja los fogones")
	m.task = {}
	m.covering = ""
	sim.kitchen.manager_cooking.update()
	t.check(m.cooking.is_empty(), "si no se encarga de la cocina, no se pone solo")


## Todos los gestos con sus utensilios, en los dos tamaños de personaje.
static func _gestures(t) -> void:
	for role in [Bot.Role.GESTOR, Bot.Role.COCINERO]:
		var bot := Bot.new()
		bot.setup(role, 0)
		bot.set_chef(true)
		for id in RecipeSteps.recipes():
			for s in RecipeSteps.of(id):
				bot.set_cooking({ "actividad": s["actividad"], "receta": id, "sitio": s["sitio"], "mueble": s["sitio"] })
				for i in 12:
					_move(bot, 0.2)
				var hands := [bot._hand_l.position, bot._hand_r.position]
				t.check(hands[0].distance_to(hands[1]) < 1.4 and hands[0].is_finite() and hands[1].is_finite(), "%s/%s: manos en su sitio" % [id, s["actividad"]])
				t.check(bot._cooking.station.get_child_count() > 0, "%s/%s: tiene utensilios" % [id, s["actividad"]])
		bot.set_cooking({})
		for i in 30:
			_move(bot, 0.1)
		t.check(not bot._cooking.active() and bot._cooking.parts.is_empty(), "al dejar de cocinar no queda nada en las manos")
		t.check(absf(bot._rig.position.z) < 0.01, "y vuelve a su sitio")
		bot.free()


static func _move(bot: Bot, delta: float) -> void:
	bot._idle_t += delta
	bot._cooking.settle(delta)
	bot._animate()


static func _dishes(t) -> void:
	for id in RecipeSteps.recipes():
		var dish := DishModels.served(id)
		var meshes := dish.find_children("*", "MeshInstance3D", true, false)
		t.check(not meshes.is_empty() and meshes.size() <= 6, "%s: plato propio y ligero (%d mallas)" % [id, meshes.size()])
		dish.free()


## La situación preparada del menú de pruebas.
static func _alone_in_kitchen(t) -> void:
	var sim := _sim(t, 24)
	DebugActions.cook_yourself(sim)
	t.check(sim.cooks().is_empty() and sim.manager.covering == "cocina", "«Cocinas tú»: solo cocina el gestor")
	t.check(sim.menu.size() == sim.recipes.size(), "con todas las recetas en la carta")


## Qué se ve haciéndose solo en cada momento de una receta.
static func _heat(t) -> void:
	for id in t.load_data()["recipes"]:
		var steps := RecipeSteps.of(id)
		var hot := steps.any(func(s): return s["sitio"] in RecipeSteps.HEAT)
		t.check(RecipeSteps.heat_step(id, 0.0).is_empty(), "%s: al empezar no hay nada al fuego" % id)
		t.check(RecipeSteps.heat_step(id, 1.0).is_empty(), "%s: al emplatar ya no queda nada al fuego" % id)
		t.check(RecipeSteps.heat_step(id, 0.0, true).is_empty() != hot, "%s: lo que deja el gestor está al calor (si lo lleva)" % id)


## La cocina completa: todo el equipo, a mano y con su acabado; y los aparatos nuevos sirven.
static func _full_kitchen(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim := RestaurantSim.new(data.sim_data("universitario", "mediano"), 11 * 60, 31)
	data.free()
	var missing := DebugActions.open_new_kitchen(sim)
	t.check(missing == "", "el local con la cocina completa no echa nada en falta (%s)" % missing)
	var layout := sim.layout
	var types := layout.furniture.map(func(f): return f["tipo"])
	for tipo in ["fogon", "pase", "cafetera", "horno", "nevera", "mesa_acero", "plancha", "freidora", "fregadero"]:
		t.check(types.has(tipo), "la cocina completa trae %s" % tipo)
	for f in layout.furniture:
		if layout.catalog[f["tipo"]].get("zona", "") == "Cocina" and layout.catalog[f["tipo"]].has("variantes"):
			t.check(f.get("variante", "") == "crema", "%s sale en el color de la cocina" % f["tipo"])
	var home := sim.manager_cook_cell()
	for place in Kitchen.PIECES:
		t.check(sim.kitchen.spot_at(place, ManagerCooking.KEY, home) != RestaurantLayout.NONE, "en la cocina completa se llega a: %s" % place)
	for id in sim.recipes:
		t.check(sim.can_cook(id), "con la cocina completa se puede hacer: %s" % id)
	t.check(sim.kitchen.appliance("freidora", ManagerCooking.KEY, home)["sitio"] == "freidora", "lo frito va a la freidora")
	t.check(layout.fixed_cook_stations.is_empty(), "un fogón comprado no pinta otro de fábrica")
	# Sin freidora, se fríe en la sartén.
	var plain := _sim(t, 32)
	var at := plain.kitchen.appliance("freidora", 1, plain.manager_cook_cell())
	t.check(at["sitio"] == "fuego" and RecipeSteps.AT_STOVE["freir_cesta"] == "freir", "sin freidora se fríe en el fogón")
	# Las lámparas de calor alargan lo que un plato aguanta.
	t.check(is_equal_approx(layout.pass_warmth, 1.0), "un pase normal no calienta")
	for f in layout.furniture:
		if f["tipo"] == "pase":
			f["tipo"] = "pase_caliente"
	layout._rebuild()
	t.check(is_equal_approx(layout.pass_warmth, 1.5) and layout.pass_cell != RestaurantLayout.NONE, "el pase caliente alarga un 50 % y sirve de pase")


## Se ve lo que se está haciendo de verdad, y los platos del pase aparecen y desaparecen.
static func _live_view(t) -> void:
	var sim := _sim(t, 33)
	for c in sim.cooks():
		sim.fire(c)
	var view := KitchenView.new()
	view.sim = sim
	view.refresh()
	t.check(view.shown.is_empty(), "con la cocina parada no hay nada al fuego")
	var g := CustomerGroup.new()
	g.state = CustomerGroup.State.ESPERANDO_COMIDA
	for id in ["macarrones_queso", "pollo_asado"]:
		sim.manager.tickets.append({ "grupo": g, "receta": id, "tiempo": 5.0, "total": 10.0, "listo": false, "espera": 0.0 })
	view.refresh()
	t.check(view.shown.size() == 2, "cada plato en marcha se ve en su aparato (%s)" % [view.shown.keys()])
	var before: Array = view.shown.values()
	view.refresh()
	t.check(view.shown.values() == before, "si nada cambia no se rehace nada")
	sim.manager.tickets.clear()
	sim.kitchen.pass_dishes.append({ "grupo": g, "receta": "pollo_asado" })
	view.refresh()
	t.check(view.shown.size() == 1 and String(view.shown.keys()[0]).begins_with("pase|"), "el plato terminado espera en el pase")
	g.state = CustomerGroup.State.COMIENDO
	view.refresh()
	t.check(view.shown.is_empty(), "al servirlo desaparece del pase")
	sim.kitchen.clear_pass(g)
	t.check(sim.kitchen.pass_dishes.is_empty(), "y la cocina lo olvida")
	view.free()
	for id in sim.recipes:
		for kind in ["olla", "sarten", "horno", "plancha", "freidora"]:
			var model := DishModels.cooking(id, kind)
			t.check(model.find_children("*", "MeshInstance3D", true, false).size() in range(1, 13), "%s en %s: pocas piezas" % [id, kind])
			model.free()


## De un sitio a otro se lleva algo en las manos.
static func _carrying(t) -> void:
	for what in ["llevar_genero", "llevar_bol", "llevar_plato"]:
		for id in ["pollo_asado", "cana"]:
			var bot := Bot.new()
			bot.set_cooking({ "actividad": what, "receta": id })
			t.check(bot._cooking.carries() and bot._cooking.parts["util"].get_child_count() > 0, "%s: lleva %s" % [id, what])
			bot.set_cooking({})
			t.check(not bot._cooking.carries(), "%s: al llegar lo suelta" % id)
			bot.free()
