extends RefCounted
## Baños separados: para quién es cada uno, cabinas privadas, urinarios solo en los de hombres,
## lavarse las manos y las partidas antiguas.


static func run(t) -> void:
	_names(t)
	var sim := _local(t)
	_rooms(t, sim)
	_privacy(t, sim)
	_walk_in(t, sim)
	_trips(t)
	_only_men(t)
	_old_saves(t)
	_doors(t)


static func _local(t) -> RestaurantSim:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var sim: RestaurantSim = t.built(RestaurantSim.new(data.sim_data("universitario", "mediano"), 11 * 60, 8))
	data.free()
	sim.free_build = true
	return sim


static func _names(t) -> void:
	var women := ["Carmen García", "Lucía Pérez", "Inés Gil", "Beatriz Ramos", "Doña Encarna", "Noelia Rubio", "Sofía"]
	var men := ["Javier Ruiz", "Óscar Gil", "Don Ramón", "Pepe el del quiosco", "Andrés Díaz", "Lucas"]
	for n in women:
		t.check(Bathrooms.public_for_name(n) == Bathrooms.WOMEN, "%s va al de mujeres" % n)
	for n in men:
		t.check(Bathrooms.public_for_name(n) == Bathrooms.MEN, "%s va al de hombres" % n)


static func _rooms(t, sim: RestaurantSim) -> void:
	var layout := sim.layout
	t.check(RoomPresets.place(sim, "banos_mujeres", Vector2i(1, 1)) == "", "se ponen los baños de mujeres")
	var women := layout.room_at(Vector2i(1, 1))
	t.check(Bathrooms.public_of(layout, women) == Bathrooms.WOMEN and layout.furniture_in(women, "cabina").size() == 3, "con tres cabinas y su cartel")
	t.check(layout.furniture_in(women, "urinario").is_empty() and layout.furniture_in(women, "inodoro").is_empty(), "sin urinarios ni inodoros a la vista")
	t.check(Bathrooms.missing_public(layout, sim.usable_bathrooms()) == Bathrooms.MEN, "faltan los de hombres")
	t.check(sim.inspection_problems().has("Faltan baños de hombres"), "y el inspector lo dice")
	t.check(RoomPresets.place(sim, "banos_hombres", Vector2i(6, 1)) == "", "se ponen los de hombres")
	var men := layout.room_at(Vector2i(6, 1))
	t.check(Bathrooms.public_of(layout, men) == Bathrooms.MEN and layout.furniture_in(men, "urinario").size() == 2 and layout.furniture_in(men, "cabina").size() == 1, "una cabina y dos urinarios")
	t.check(Bathrooms.missing_public(layout, sim.usable_bathrooms()) == "" and sim.bathroom_capacity() == 6, "ya hay para todos (%d puestos)" % sim.bathroom_capacity())
	# Reglas al decorar.
	t.check(sim.build_problem("urinario", Vector2i(4, 3), 1).contains("mujeres"), "un urinario no va en los de mujeres")
	t.check(sim.build_problem("cartel_hombres", Vector2i(2, 2), 0).contains("cartel"), "ni un segundo cartel")
	t.check(sim.build_problem("cartel_hombres", Vector2i(2, 7), 0) != "", "el cartel solo se cuelga en unos baños")
	var sign: Dictionary = layout.furniture_in(men, "cartel_hombres")[0]
	sim.sell_furniture(sign["uid"])
	t.check(Bathrooms.public_of(layout, men) == Bathrooms.MEN, "sin cartel, los urinarios ya dicen que son de hombres")
	t.check(sim.build_problem("cartel_mujeres", Vector2i(8, 3), 0) != "", "y no se puede poner el de mujeres")
	t.check(sim.buy_furniture("cartel_hombres", Vector2i(8, 3), 0) == "", "el suyo, sí")
	# Dibujados a mano: el segundo es para quien falta.
	var other := _local(t)
	t.check(RoomPresets.place(other, "banos_mujeres", Vector2i(1, 1)) == "", "otra vez los de mujeres")
	t.check(other.create_room("aseos", Vector2i(6, 1), Vector2i(9, 3), { "equipo": true, "paredes": true }) == "", "y unos dibujados a mano")
	t.check(Bathrooms.public_of(other.layout, other.layout.room_at(Vector2i(6, 1))) == Bathrooms.MEN, "salen de hombres")


static func _privacy(t, sim: RestaurantSim) -> void:
	var layout := sim.layout
	var women := layout.room_at(Vector2i(1, 1))
	var men := layout.room_at(Vector2i(6, 1))
	t.check(Bathrooms.free_stalls(layout, women, Bathrooms.MEN, []).is_empty(), "un hombre no entra en los de mujeres")
	t.check(Bathrooms.free_stalls(layout, men, Bathrooms.WOMEN, []).is_empty(), "ni una mujer en los de hombres")
	var one := Bathrooms.free_stalls(layout, women, Bathrooms.WOMEN, [Vector2i(1, 1)])
	t.check(one.size() == 2, "con una cabina ocupada quedan dos")
	# Un inodoro suelto: de uno en uno, también mientras el otro se lava las manos.
	t.check(RoomPresets.place(sim, "bano_pequeno", Vector2i(1, 7)) == "", "un baño individual")
	var single := layout.room_at(Vector2i(1, 7))
	t.check(Bathrooms.public_of(layout, single) == Bathrooms.EVERYONE and Bathrooms.capacity(layout, single) == 1, "es para todos, de uno en uno")
	var stall: Vector2i = Bathrooms.stalls(layout, single)[0]["celda"]
	t.check(Bathrooms.free_stalls(layout, single, Bathrooms.WOMEN, [stall]).is_empty(), "ocupado, no entra nadie")
	t.check(Bathrooms.free_stalls(layout, single, Bathrooms.WOMEN, [Bathrooms.basins(layout, single)[0]]).is_empty(), "ni con alguien en el lavabo")


## A la cabina se entra solo por su puerta, y no se atraviesa.
static func _walk_in(t, sim: RestaurantSim) -> void:
	var layout := sim.layout
	var path := layout.find_path(layout.reception_cell, Vector2i(2, 1))
	t.check(path.size() > 2 and path[-2] == Vector2i(2, 2), "se entra de frente (%s)" % [path.slice(-3)])
	t.check(not layout.can_stand(Vector2i(2, 1)), "nadie se queda de pie dentro")
	var beside := layout.find_path(Vector2i(1, 1), Vector2i(2, 1))
	t.check(beside.size() >= 3, "de una cabina a otra hay que salir")
	var women := layout.room_at(Vector2i(1, 1))
	t.check(layout.can_stand(sim._bathroom_cell(women["id"], layout.reception_cell)), "quien limpia se queda delante, no dentro")


## Una jornada entera: cada uno en el suyo, un puesto por persona y las manos lavadas.
static func _trips(t) -> void:
	var sim := _local(t)
	t.stock_pantry(sim)
	sim.free_build = true
	for id in ["banos_mujeres", "banos_hombres"]:
		var done := false
		for x in range(0, 7):
			for y in range(0, 9):
				done = done or RoomPresets.place(sim, id, Vector2i(x, y)) == ""
		t.check(done, "%s: cabe junto a la cocina" % id)
	var placed := 0
	for y in range(0, 11):
		for x in range(0, 10):
			if placed < 4 and sim.buy_furniture("mesa_4", Vector2i(x, y), 0) == "":
				placed += 1
	sim.free_build = false
	sim.finances.money = 50000.0
	t.give_starting_crew(sim)
	var layout := sim.layout
	var used := {}
	var washed := 0
	var wrong := 0
	var shared := 0
	var before := {}
	while sim.minutes < 2 * 24 * 60:
		sim.update(0.25)
		var here := {}
		for g in sim.groups:
			if g.wc_state in ["yendo", "dentro"]:
				shared += 1 if here.has(g.wc_stall) else 0
				here[g.wc_stall] = true
			if before.get(g.id, "") != g.wc_state:
				before[g.id] = g.wc_state
				if g.wc_state == "dentro":
					var room := layout.room_at(g.wc_stall)
					var who := Bathrooms.public_for(g, g.wc_member)
					used[who] = used.get(who, 0) + 1
					if not Bathrooms.admits(Bathrooms.public_of(layout, room), who) or (g.wc_kind == "urinario" and who != Bathrooms.MEN):
						wrong += 1
				elif g.wc_state == "lavando":
					washed += 1
	t.check(used.get(Bathrooms.WOMEN, 0) > 0 and used.get(Bathrooms.MEN, 0) > 0, "van mujeres y hombres (%s)" % [used])
	t.check(wrong == 0, "cada uno al suyo (%d mal)" % wrong)
	t.check(shared == 0, "nunca dos en el mismo puesto (%d)" % shared)
	t.check(washed > 0, "y se lavan las manos (%d veces)" % washed)


## Con solo baños de hombres, las mujeres se quedan sin ir y se quejan.
static func _only_men(t) -> void:
	var sim := _local(t)
	t.check(RoomPresets.place(sim, "banos_hombres", Vector2i(1, 1)) == "", "solo baños de hombres")
	t.check(sim.buy_furniture("mesa_2", Vector2i(6, 6), 0) == "", "una mesa")
	var said: Array[String] = []
	sim.announcement.connect(func(text: String, _c: Vector2i): said.append(text))
	var table := sim.layout.tables[0]
	var g := DebugActions.spawn_group(sim, 1)
	var her := Neighbor.new()
	her.nombre = "Carmen García"
	her.profile = g.people[0].profile if not g.people.is_empty() and g.people[0] != null else {}
	g.people = [her]
	g.table = table
	table.group = g
	g.members[0].pos = Vector2(table.seats[0])
	g.members[0].last_cell = table.seats[0]
	g.members[0].path.clear()
	g.members[0].goal = table.seats[0]
	g.state = CustomerGroup.State.COMIENDO
	g.coat_state = ""
	sim.customers.request_wc(g, 0)
	sim.customers.update_wc(g, 0.1)
	t.check(g.wc_denied and said.any(func(s): return s.contains("mujeres")), "se avisa de que faltan los de mujeres (%s)" % [said])
	her.nombre = "Pablo Ruiz"
	g.wc_done = false
	sim.customers.request_wc(g, 0)
	sim.customers.update_wc(g, 0.1)
	t.check(g.wc_state == "yendo", "un hombre sí puede ir")


## Una partida de antes, con varios inodoros a la vista: pasan a ser cabinas.
static func _old_saves(t) -> void:
	var sim := _local(t)
	t.check(sim.create_room("aseos", Vector2i(1, 1), Vector2i(4, 3)) == "", "unos baños de los de antes")
	for x in [1, 2, 3]:
		sim.buy_furniture("inodoro", Vector2i(x, 1), 0)
	sim.buy_furniture("lavabo", Vector2i(4, 1), 0)
	var state := SaveGame.serialize(sim, sim.minutes)
	state["version"] = 4
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var again := SaveGame.restore(data.sim_data("universitario", "mediano"), state)
	state["version"] = SaveGame.VERSION
	var same := SaveGame.restore(data.sim_data("universitario", "mediano"), state)
	data.free()
	var room := again.layout.room_at(Vector2i(1, 1))
	t.check(again.layout.furniture_in(room, "cabina").size() == 3 and again.layout.furniture_in(room, "inodoro").is_empty(), "los inodoros sueltos pasan a cabinas")
	t.check(again.layout.room_ready(room) and again.layout.accessibility_problem() == "", "y siguen funcionando")
	t.check(same.layout.furniture_in(same.layout.room_at(Vector2i(1, 1)), "inodoro").size() == 3, "en una partida nueva se respeta lo puesto")


## Las puertas de las cabinas: cerradas, abiertas al entrar y con pestillo al usarlas.
static func _doors(t) -> void:
	var sim := _local(t)
	RoomPresets.place(sim, "banos_mujeres", Vector2i(1, 1))
	var view := BathroomView.new()
	t.root.add_child(view)
	view.setup(sim)
	t.check(view._doors.size() == 3 and view.door_state(Vector2i(1, 1)) == "libre", "tres puertas, libres")
	var g := CustomerGroup.new()
	g.members.assign([Mover.new(Vector2i(1, 2))])
	g.wc_state = "yendo"
	g.wc_stall = Vector2i(1, 1)
	g.wc_cell = Vector2i(1, 1)
	sim.groups.append(g)
	t.check(view.door_state(Vector2i(1, 1)) == "abierta" and view.door_state(Vector2i(2, 1)) == "libre", "se abre la suya al llegar")
	g.members[0].pos = Vector2(1, 1)
	g.wc_state = "dentro"
	t.check(view.door_state(Vector2i(1, 1)) == "ocupada", "y se cierra con ella dentro")
	var bot := Bot.new()
	t.root.add_child(bot)
	bot.setup(Bot.Role.CLIENTE, 1)
	t.check(BathroomView.pose(bot, sim.layout, g, 0) and bot.pose == Bot.Pose.SENTADO, "sentada mirando a la puerta")
	sim.groups.clear()
	for n in [bot, view]:
		t.root.remove_child(n)
		n.free()
