extends RefCounted
## Pruebas de la IA del personal (docs/IA_PERSONAJES.md, fases 4 y 5): necesidades y
## descansos, elección de tarea por utilidad, rasgos, relaciones, cocina por pasos y un día
## entero con más plantilla. `t` es el ejecutor (run_tests.gd): t.check(...), t.load_data(...).


static func run(t) -> void:
	_needs_and_breaks(t)
	_task_choice(t)
	_traits(t)
	_team(t)
	_kitchen_steps(t)
	_conversation_and_sheet(t)
	_busy_day(t)


## Restaurante de siempre a las 11:00: en turno (abre a las 12) y todavía sin clientes.
static func _quiet_sim(t, seed_value := 7) -> RestaurantSim:
	return RestaurantSim.new(t.load_data(), 11 * 60, seed_value)


static func _needs_and_breaks(t) -> void:
	var sim := _quiet_sim(t)
	var life := sim.staff_life
	var w: StaffMember = sim.waiters()[0]
	t.check(life.in_shift(), "una hora antes de abrir ya están de turno")
	# Trabajar cansa más que estar parado.
	var worker := w.needs.value("energia")
	var idle: StaffMember = sim.waiters()[1]
	var rested := idle.needs.value("energia")
	w.worked = 2.0
	life._spend(w, 2.0)
	idle.worked = 0.0
	idle.walked = 0.0
	life._spend(idle, 2.0)
	t.check(worker - w.needs.value("energia") > rested - idle.needs.value("energia"), "trabajar gasta más energía que estar parado")

	# Cansado y con calma: pide un descanso. Con clientes esperando, aguanta (si no es urgente).
	w.needs.set_value("energia", 40.0)
	t.check(life.wanted_care(w) == "descanso", "cansado y sin clientes, quiere descansar")
	var g := DebugActions.spawn_group(sim, 2)
	t.check(g != null and not life.is_calm_for(w), "con clientes llegando no hay calma")
	t.check(life.wanted_care(w) == "", "en plena faena aguanta el descanso")
	w.needs.set_value("energia", 8.0)
	t.check(life.wanted_care(w) == "descanso", "agotado del todo, descansa aunque haya lío")

	# Sin clientes: se va a descansar él solo y vuelve con más energía.
	var calm := _quiet_sim(t, 8)
	var tired: StaffMember = calm.waiters()[0]
	tired.needs.set_value("energia", 35.0)
	tired.next_think = calm.minutes
	var went := false
	for i in 40:
		calm.update(0.25)
		went = went or tired.personal.get("tipo", "") == "descanso"
	t.check(went, "con calma, el camarero cansado se va a descansar")
	for i in 80:
		calm.update(0.25)
	t.check(tired.needs.value("energia") > 50.0, "el descanso le devuelve la energía (%d)" % roundi(tired.needs.value("energia")))
	t.check(tired.moments.has("descanso", calm.minutes) or tired.is_resting(), "y le queda el momento «Descanso merecido»")

	# Dos a la vez no: como mucho un tercio de la plantilla descansando (al menos uno).
	var crew := _quiet_sim(t, 9)
	var a: StaffMember = crew.waiters()[0]
	var b: StaffMember = crew.waiters()[1]
	a.needs.set_value("energia", 30.0)
	b.needs.set_value("energia", 30.0)
	crew.staff_life.start_care(a, "descanso")
	t.check(a.is_resting(), "empieza el descanso")
	t.check(not crew.staff_life.is_calm_for(b), "no descansan todos a la vez")


static func _task_choice(t) -> void:
	# El que está más cerca recoge la mesa; el otro no va a la misma.
	var sim := _quiet_sim(t, 11)
	var ai := sim.staff_ai
	var near: StaffMember = sim.waiters()[0]
	var far: StaffMember = sim.waiters()[1]
	var tables := sim.layout.tables
	t.check(tables.size() >= 2, "hay mesas para la prueba")
	var table = tables[0]
	var spot: Vector2i = table.service_cell
	near.mover = Mover.new(sim.layout.nearest_free_cell(spot, spot))
	far.mover = Mover.new(sim.layout.reception_cell)
	table.dirty = true
	for w in [near, far]:
		w.next_think = sim.minutes
		w.personal = {}
	ai.refresh_pending()
	ai.think(near)
	ai.think(far)
	t.check(table.cleaner == near, "recoge la mesa el camarero que está más cerca")
	t.check(far.task.get("mesa") != table, "el otro no va a la misma mesa")
	var options := ai.work_options(far)
	t.check(options.all(func(o): return o["tarea"].get("mesa") != table), "una tarea ya cogida no sale en las opciones de los demás")

	# Con dos mesas sucias, cada uno la suya.
	var sim2 := _quiet_sim(t, 12)
	for i in 2:
		sim2.layout.tables[i].dirty = true
	for w in sim2.waiters():
		w.next_think = sim2.minutes
	for i in 4:
		sim2.update(0.25)
	var c0 = sim2.layout.tables[0].cleaner
	var c1 = sim2.layout.tables[1].cleaner
	t.check((c0 != null or not sim2.layout.tables[0].dirty) and (c1 != null or not sim2.layout.tables[1].dirty), "las dos mesas sucias tienen quien las recoja")
	t.check(c0 == null or c1 == null or c0 != c1, "y no va el mismo a las dos")

	# El perezoso se escaquea si el jefe está lejos; con el jefe al lado, no.
	var lazy: StaffMember = sim.waiters()[0]
	lazy.set_traits(["perezoso"], sim.staff_traits)
	sim.manager.mover = Mover.new(sim.layout.manager_home)
	lazy.mover = Mover.new(sim.layout.manager_home)
	var close_slacks := 0
	for i in 100:
		if sim.staff_life.slacks_off(lazy):
			close_slacks += 1
	var far_cell := sim.layout.reception_cell
	lazy.mover = Mover.new(far_cell)
	var away_slacks := 0
	if Vector2(sim.manager.mover.last_cell).distance_to(Vector2(far_cell)) > 6.0:
		for i in 100:
			if sim.staff_life.slacks_off(lazy):
				away_slacks += 1
	t.check(close_slacks == 0, "con el jefe delante, el perezoso no se escaquea")
	t.check(away_slacks > 20, "con el jefe lejos, el perezoso deja lo que no corre prisa (%d de 100)" % away_slacks)
	var worker: StaffMember = sim.waiters()[1]
	worker.set_traits([], sim.staff_traits)
	worker.mover = Mover.new(far_cell)
	t.check(not sim.staff_life.slacks_off(worker), "quien no es perezoso no se escaquea")


static func _traits(t) -> void:
	var sim := _quiet_sim(t, 13)
	var w: StaffMember = sim.waiters()[0]
	w.set_traits([], sim.staff_traits)
	var plain := w.speed_factor()
	var plain_trato := w.effective_trato()
	w.set_traits(["charlatan"], sim.staff_traits)
	t.check(w.speed_factor() < plain, "el charlatán va algo más despacio")
	t.check(w.effective_trato() > plain_trato, "pero trata mejor a los clientes")
	# Madrugador: rinde más por la mañana que por la noche.
	w.set_traits(["madrugador"], sim.staff_traits)
	w.now = 10 * 60.0
	var morning := w.trait_speed()
	w.now = 22 * 60.0
	var night := w.trait_speed()
	t.check(morning > 1.0 and night < 1.0, "el madrugador rinde por la mañana y flojea por la noche")
	w.now = sim.minutes
	# Torpe: se le caen más platos que a un perfeccionista.
	var drops := {}
	for id in ["torpe", "perfeccionista"]:
		w.set_traits([id], sim.staff_traits)
		var n := 0
		for i in 2000:
			if sim.staff_ai.drops_plate(w):
				n += 1
		drops[id] = n
	t.check(drops["torpe"] > 2 * drops["perfeccionista"], "al torpe se le caen más platos (%d frente a %d)" % [drops["torpe"], drops["perfeccionista"]])
	# Los candidatos traen rasgos; los ocultos solo dejan ver una pista.
	var catalog := sim.staff_traits
	var text := StaffLife.candidate_traits_text(["charlatan", "torpe"], catalog)
	t.check(text.contains(catalog["charlatan"]["nombre"]) and not text.contains(catalog["torpe"]["nombre"]) and text.contains(catalog["torpe"]["pista"]), "al contratar, lo oculto solo se intuye: «%s»" % text)
	sim.refresh_candidates()
	t.check(sim.candidates.all(func(c): return c.has("rasgos") and (c["rasgos"] as Array).size() <= 2), "los candidatos traen sus rasgos")
	var with_traits := sim.candidates.filter(func(c): return not (c["rasgos"] as Array).is_empty())
	if not with_traits.is_empty():
		var index := sim.candidates.find(with_traits[0])
		sim.finances.money = 100000.0
		var expected: Array = with_traits[0]["rasgos"]
		t.check(sim.hire(index) == "", "se contrata a alguien con carácter")
		t.check(sim.staff[-1].trait_ids() == expected, "y llega con los rasgos que se vieron")
	# El personal de siempre tiene rasgos fijos (mismos en cada partida).
	var again := _quiet_sim(t, 99)
	t.check(again.staff[1].has_trait("charlatan"), "Marcos, el de siempre, es charlatán")


static func _team(t) -> void:
	var sim := _quiet_sim(t, 14)
	var life := sim.staff_life
	var a: StaffMember = sim.waiters()[0]
	var b: StaffMember = sim.waiters()[1]
	for s in [a, b]:
		s.set_traits([], sim.staff_traits)
	# Trabajando juntos y cerca, se van cayendo mejor.
	var cell := sim.layout.reception_cell
	a.mover = Mover.new(cell)
	b.mover = Mover.new(sim.layout.nearest_free_cell(cell, cell, [cell]))
	a.task = { "tipo": "fregar", "fase": "ir" }
	b.task = { "tipo": "fregar", "fase": "ir" }
	var before := life.relations.value(a.id, b.id)
	for i in 30:
		life._team_minute(2.0)
	t.check(life.relations.value(a.id, b.id) > before, "trabajar juntos les une (%.1f)" % life.relations.value(a.id, b.id))
	a.task = {}
	b.task = {}
	# Si no se soportan, roces y, a veces, una discusión que se ve.
	var said: Array[String] = []
	sim.announcement.connect(func(text: String, _cell: Vector2i): said.append(text))
	life.relations.set_value(a.id, b.id, -60.0)
	life._team_moments_at = 0.0
	life._team_minute(2.0)
	t.check(a.moments.has("roces", sim.minutes), "con quien no se soporta hay roces (momento malo)")
	life.start_fight(a, b)
	t.check(a.personal.get("tipo", "") == "discutir" and b.personal.get("tipo", "") == "discutir", "discuten los dos")
	t.check(not said.is_empty() and said[-1].contains(a.nombre), "la discusión se anuncia")
	t.check(a.moments.has("discusion", sim.minutes), "y les deja mal cuerpo")
	# El gestor media: mejora la relación y quita los roces.
	t.check(life.conflict_with(a) == b, "se sabe con quién tiene el conflicto")
	t.check(Conversation.options({ "entity": a }, sim).any(func(o): return o["id"] == "mediar"), "el gestor puede mediar al hablar con él")
	var reply := Conversation.choose({ "entity": a }, "mediar", sim)
	t.check(reply.contains(b.nombre) and life.relations.value(a.id, b.id) > -60.0, "mediar mejora la relación: «%s»" % reply)
	t.check(not a.moments.has("roces", sim.minutes) and a.moments.has("mediacion", sim.minutes), "y quita los roces")
	# Amigos: momento bueno si coinciden en el turno.
	life.relations.set_value(a.id, b.id, 50.0)
	life._team_moments_at = 0.0
	life._team_minute(2.0)
	t.check(a.moments.has("amigo", sim.minutes), "trabajar con un amigo anima")
	t.check(StaffRelations.describe(50.0) == "Amigos", "nombre de la relación")
	# Se olvida a quien ya no está.
	sim.fire(b)
	t.check(life.relations.value(a.id, b.id) == 0.0, "al despedir a alguien se olvidan sus relaciones")


static func _kitchen_steps(t) -> void:
	var sim := _quiet_sim(t, 15)
	var c: StaffMember = sim.cooks()[0]
	var recipe_id: String = sim.menu.keys()[0]
	c.tickets = [{ "receta": recipe_id, "tiempo": 10.0, "total": 10.0 }]
	sim.kitchen._follow_recipe(c, false)
	var fridge := sim.kitchen.spot("nevera", c)
	t.check(fridge != RestaurantLayout.NONE, "la cocina de siempre tiene nevera")
	t.check(c.kitchen_step.get("sitio", "") == "nevera" and c.mover.goal == fridge, "al empezar un plato, va a la nevera")
	c.tickets[0]["tiempo"] = 7.5
	sim.kitchen._follow_recipe(c, false)
	t.check(c.kitchen_step.get("sitio", "") == "encimera" and c.kitchen_step.get("actividad", "") == "cortar", "luego corta en la encimera")
	c.tickets[0]["tiempo"] = 4.0
	sim.kitchen._follow_recipe(c, false)
	t.check(c.kitchen_step.get("sitio", "") in ["fuego", "horno", "plancha"], "después, al fuego")
	c.tickets[0]["tiempo"] = 0.5
	sim.kitchen._follow_recipe(c, false)
	t.check(c.kitchen_step.get("sitio", "") == "pase", "y termina en el pase")
	t.check(c.describe_task().contains("pase"), "la ficha cuenta en qué paso va: %s" % c.describe_task())
	# Un sitio al que solo se llega pasando por el puesto del otro cocinero no vale.
	var other: StaffMember = sim.cooks()[1]
	for place in ["nevera", "encimera", "pase"]:
		var cell := sim.kitchen.spot(place, other)
		if cell != RestaurantLayout.NONE and cell != other.home:
			t.check(not sim.layout.find_path(other.home, cell, [c.home]).is_empty(), "%s: no hay que pasar por el puesto del compañero" % place)
	# Cocina desbordada: se nota.
	c.tickets = []
	for i in 12:
		sim.kitchen_queue.append({ "grupo": null, "receta": recipe_id })
	t.check(sim.kitchen.is_swamped(), "con muchos platos en cola, la cocina no da abasto")
	sim.kitchen_queue.clear()


static func _conversation_and_sheet(t) -> void:
	var sim := _quiet_sim(t, 16)
	var w: StaffMember = sim.waiters()[0]
	var moral := w.moral
	Conversation.choose({ "entity": w }, "felicitar", sim)
	t.check(w.moral > moral and w.moments.has("felicitado", sim.minutes), "felicitar sube la moral y deja un buen recuerdo")
	Conversation.choose({ "entity": w }, "prisa", sim)
	t.check(w.moments.has("prisa", sim.minutes) and sim.minutes < w.rushed_until, "meter prisa acelera pero deja un mal momento")
	w.needs.set_value("energia", 20.0)
	t.check(Conversation.choose({ "entity": w }, "como_estas", sim).contains("descanso"), "si está reventado, lo dice")
	t.check(Conversation.options({ "entity": w }, sim).any(func(o): return o["id"] == "descanso"), "se le puede mandar a descansar")
	Conversation.choose({ "entity": w }, "descanso", sim)
	t.check(w.is_resting(), "y se va a descansar")
	var sheet := PersonSheet.build({ "entity": w, "member": 0 }, sim)
	t.check(sheet["necesidades"].size() == 6 and sheet["necesidades"][1][0] != "", "la ficha enseña sus necesidades reales")
	t.check(sheet["rasgos"].size() == w.traits.size(), "y sus rasgos con explicación")
	t.check((sheet["momentos"] as Array).any(func(m: String): return m.contains("felicitó")), "y sus momentos («+10 El jefe me felicitó»)")
	t.check(String(sheet["resumen"]).contains("Descansando"), "y lo que está haciendo")
	# Menú de pruebas.
	t.check(DebugActions.staff_decisions(sim).split("\n").size() == sim.staff.size(), "el menú de pruebas enseña las decisiones de cada uno")
	DebugActions.tire_staff(sim)
	t.check(sim.staff.all(func(s): return s.needs.value("energia") < 20.0), "«Agotar al personal»")
	t.check(DebugActions.staff_feud(sim).contains("no se soportan"), "«Provocar una discusión»")


## Un día entero con más plantilla en el universitario: se atiende a casi todos y nadie se
## queda atascado descansando o charlando.
static func _busy_day(t) -> void:
	var sim := RestaurantSim.new(t.load_data("universitario"), 11 * 60 + 30, 99)
	sim.finances.money = 50000.0
	for i in 2:
		sim.hire(0)
	var reports: Array[Dictionary] = []
	sim.day_closed.connect(func(r: Dictionary): reports.append(r))
	var resting_ticks := 0
	var ticks := 0
	while sim.minutes < 24 * 60 + 3 * 60:
		sim.update(0.25)
		if sim.minutes < 24 * 60:
			ticks += sim.staff.size()
			resting_ticks += sim.staff.filter(func(s): return s.is_resting()).size()
	t.check(reports.size() == 1, "el día con más plantilla se cierra")
	if reports.is_empty():
		return
	var r := reports[0]
	var served := int(r["grupos_servidos"])
	var lost := int(r["grupos_perdidos"])
	t.check(served >= 10 and lost * 3 <= served, "con seis en plantilla se atiende a casi todos (%d servidos, %d perdidos)" % [served, lost])
	var share := float(resting_ticks) / maxf(1.0, float(ticks))
	t.check(share > 0.0 and share < 0.25, "descansan, pero poco rato del turno (%.0f %%)" % (share * 100.0))
	t.check(sim.staff.all(func(s): return s.moral > 15.0), "nadie acaba el día hundido")
