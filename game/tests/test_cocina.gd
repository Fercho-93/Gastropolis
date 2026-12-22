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
