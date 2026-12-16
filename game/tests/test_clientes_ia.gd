extends RefCounted
## Pruebas de la IA de los clientes (docs/IA_PERSONAJES.md, fases 1 y 2): necesidades por
## persona, momentos que explican la nota, la visita por rondas, la puerta, los baños según
## la vejiga y un día entero sin atascos. `t` es el ejecutor (run_tests.gd): t.check(...),
## t.load_data(...) y sus ayudas (stock_pantry, _seated_group, _equipped_local).


static func run(t) -> void:
	_data(t)
	_needs_decay(t)
	_moments_and_mood(t)
	_bladder_and_wc(t)
	_rounds_raise_bill(t)
	_drinks_skip_kitchen(t)
	_door(t)
	_notes_from_moments(t)
	_angry_from_real_state(t)
	_sheet(t)
	_scenarios(t)
	_full_day(t)


## Un restaurante a las 13:00 con la despensa llena y sin clientes que lleguen solos.
static func _quiet_sim(t, seed_value: int, barrio := "") -> RestaurantSim:
	var sim := RestaurantSim.new(t.load_data(barrio), 13 * 60, seed_value)
	t.stock_pantry(sim)
	sim.open_today = false
	return sim


static func _data(t) -> void:
	var data = load("res://simulation/game_data.gd").new()
	data.load_all()
	var errors: Array = data.validate()
	t.check(errors.is_empty(), "los datos de la IA de clientes son coherentes %s" % str(errors))
	var cats := {}
	for id in data.recipes:
		cats[data.recipes[id].get("categoria", "")] = true
	t.check(cats.has("bebida") and cats.has("cafe") and cats.has("entrante") and cats.has("postre") and cats.has("principal"), "hay bebidas, cafés, entrantes, principales y postres")
	t.check(not data.acciones_clientes.is_empty() and data.clientes_ia.has("momentos"), "acciones y momentos en JSON")
	data.free()


static func _needs_decay(t) -> void:
	var sim := _quiet_sim(t, 3)
	var g: CustomerGroup = t._seated_group(sim, 900, 2, 0)
	g.set_state(CustomerGroup.State.ESPERANDO_PEDIR)
	sim.customers.ai.ensure(g)
	t.check(g.minds.size() == 2, "cada persona tiene su cabeza")
	var mind := g.mind_of(0)
	t.check(mind.needs.has("hambre") and mind.needs.has("sed") and mind.needs.has("vejiga"), "necesita comer, beber e ir al baño")
	t.check(not mind.needs.has("diversion"), "la diversión solo cuenta para niños y quien va solo")
	var hunger := mind.needs.value("hambre")
	var thirst := mind.needs.value("sed")
	sim.minutes += 20.0
	sim.customers.ai.think(g, mind)
	t.check(mind.needs.value("hambre") < hunger and mind.needs.value("sed") < thirst, "el hambre y la sed bajan con el tiempo (%.0f → %.0f)" % [hunger, mind.needs.value("hambre")])
	# De pie en la cola se cansa; sentado en una butaca se descansa.
	var q: CustomerGroup = t._seated_group(sim, 901, 2, 1)
	q.table.group = null
	q.table = null
	q.set_state(CustomerGroup.State.EN_COLA)
	sim.customers.ai.ensure(q)
	var standing := q.mind_of(0)
	var comfort := standing.needs.value("comodidad")
	sim.minutes += 20.0
	sim.customers.ai.think(q, standing)
	t.check(standing.needs.value("comodidad") < comfort - 10.0, "esperar de pie cansa (%.0f → %.0f)" % [comfort, standing.needs.value("comodidad")])


static func _moments_and_mood(t) -> void:
	var sim := _quiet_sim(t, 4)
	var g: CustomerGroup = t._seated_group(sim, 910, 2, 0)
	g.set_state(CustomerGroup.State.COMIENDO)
	sim.customers.ai.ensure(g)
	var before := g.mood()
	sim.customers.moment(g, "sin_bano")
	t.check(g.mood() < before, "un momento malo baja el ánimo")
	t.check(sim.customers.ai.moments_bonus(g) < 0.0, "y cuenta en la valoración final")
	var ai := sim.customers.ai
	var mind := g.mind_of(1)
	sim.customers.moment(g, "plato_buenisimo", 1)
	t.check(mind.moments.has("plato_buenisimo", sim.minutes), "los momentos pueden ser de una sola persona")
	t.check(ai.all_moments(g).size() == 2, "la visita recuerda todos sus momentos")
	# Las necesidades muy bajas también pesan en el ánimo.
	var calm := g.mood()
	for m in g.minds:
		m.needs.set_value("sed", 0.0)
		m.needs.set_value("hambre", 0.0)
		m.last_update = sim.minutes
		ai.think(g, m)
	t.check(g.mood() < calm, "con hambre y sed de verdad, el ánimo baja (%.2f → %.2f)" % [calm, g.mood()])
	t.check(g.mood() >= 0.0 and g.mood() <= 1.0, "el ánimo sigue entre 0 y 1")


static func _bladder_and_wc(t) -> void:
	# Con baños: quien tiene la vejiga a reventar va al baño; quien no, no.
	var sim: RestaurantSim = t._equipped_local(true, 6, false)
	sim.open_today = false
	var urgent: CustomerGroup = t._seated_group(sim, 920, 2, 0)
	var relaxed: CustomerGroup = t._seated_group(sim, 921, 2, 1)
	for g in [urgent, relaxed]:
		g.set_state(CustomerGroup.State.COMIENDO)
		g.eat_time_left = 999.0
		sim.customers.ai.ensure(g)
		for m in g.minds:
			m.rates["vejiga"] = 0.0
			m.eat_left = 999.0
			m.eat_kind = "plato"
			m.needs.set_value("vejiga", 100.0)
	urgent.mind_of(1).needs.set_value("vejiga", 4.0)
	var went := -1
	var relaxed_went := false
	for i in 200:
		sim.update(0.1)
		if urgent.wc_state != "" and went < 0:
			went = urgent.wc_member
		relaxed_went = relaxed_went or relaxed.wc_state != ""
	t.check(went == 1, "va al baño quien lo necesita (miembro %d)" % went)
	t.check(not relaxed_went, "y quien no tiene ganas, no va")
	for i in 300:
		sim.update(0.1)
	t.check(urgent.mind_of(1).needs.value("vejiga") > 90.0, "al volver del baño, alivio (%.0f)" % urgent.mind_of(1).needs.value("vejiga"))


static func _rounds_raise_bill(t) -> void:
	var sim := _quiet_sim(t, 7)
	var g: CustomerGroup = t._seated_group(sim, 930, 2, 0)
	sim.customers.ai.ensure(g)
	g.set_state(CustomerGroup.State.ESPERANDO_PEDIR)
	g.round = "bebidas"
	for m in g.minds:
		m.needs.set_value("sed", 0.0)  # Muertos de sed: seguro que piden algo de beber.
	sim._take_order(g)
	t.check(g.state == CustomerGroup.State.ESPERANDO_COMIDA and not g.dishes.is_empty(), "primera ronda: las bebidas")
	t.check(g.dishes.all(func(d): return sim.customers.orders.category(d) == "bebida"), "solo bebidas en la primera ronda %s" % str(g.dishes))
	var drinks_bill := g.bill
	sim.customers.ai.cfg["visita"]["pedir_al_traer_bebidas"] = 0.0
	sim._serve(g)
	t.check(g.round == "comida" and g.state == CustomerGroup.State.ESPERANDO_PEDIR, "tras las bebidas, toca pedir la comida")
	t.check(g.minds.all(func(m): return m.drink_left > 0.0), "cada uno tiene su bebida")
	sim._take_order(g)
	t.check(g.bill > drinks_bill, "la comida sube la cuenta (%.2f → %.2f)" % [drinks_bill, g.bill])
	t.check(g.dishes.any(func(d): return sim.customers.orders.category(d) == "principal"), "un principal por persona")
	g.dishes_ready = g.dishes.size()
	g.food_quality_sum = 80.0 * (g.dishes.size() - g.poured)
	sim._serve(g)
	t.check(g.state == CustomerGroup.State.COMIENDO, "comen")
	# Acaban de comer y quieren postre: otra ronda, otra vez más cuenta.
	var meal_bill := g.bill
	for m in g.minds:
		m.wants["postre"] = true
	g.round = "postre"
	g.set_state(CustomerGroup.State.ESPERANDO_PEDIR)
	sim._take_order(g)
	t.check(g.bill > meal_bill, "el postre sube la cuenta (%.2f → %.2f)" % [meal_bill, g.bill])
	t.check(g.dishes.all(func(d): return sim.customers.orders.category(d) == "postre"), "en la ronda de postres, postres")
	g.dishes_ready = g.dishes.size()
	g.food_quality_sum = 80.0 * (g.dishes.size() - g.poured)
	sim._serve(g)
	# Sobremesa y a pagar.
	sim.customers.start_sobremesa(g)
	g.wants_another_round = false
	g.sobremesa_left = 0.1
	sim.update(0.25)
	t.check(g.state == CustomerGroup.State.ESPERANDO_CUENTA, "tras la sobremesa piden la cuenta")
	sim._charge(g)
	t.check(g.state == CustomerGroup.State.PAGANDO and g.pay_left > 0.0, "pagar lleva un momento")
	for i in 40:
		sim.update(0.25)
	t.check(g.state == CustomerGroup.State.SALIENDO or g.state == CustomerGroup.State.FUERA, "y se van")
	t.check(g.rounds_done.has("comida") and g.rounds_done.has("postre"), "las rondas quedan apuntadas %s" % str(g.rounds_done))


static func _drinks_skip_kitchen(t) -> void:
	var sim := _quiet_sim(t, 8)
	var g: CustomerGroup = t._seated_group(sim, 940, 2, 0)
	sim.customers.ai.ensure(g)
	g.set_state(CustomerGroup.State.ESPERANDO_PEDIR)
	g.round = "bebidas"
	for m in g.minds:
		m.needs.set_value("sed", 0.0)
	var queued := sim.kitchen_queue.size()
	sim._take_order(g)
	t.check(sim.kitchen_queue.size() == queued, "las bebidas no pasan por los fogones")
	t.check(g.is_food_ready(), "y el camarero las puede llevar ya")


static func _door(t) -> void:
	# Local vacío y limpio: casi todos entran. Mesas llenas y una cola enorme: muchos se van.
	var sim := _quiet_sim(t, 9)
	var refused_empty := 0
	for i in 40:
		var g := CustomerGroup.new()
		g.id = 2000 + i
		g.size = 2
		if sim.customers.ai.decide_enter(g) != "":
			refused_empty += 1
	for i in sim.layout.tables.size():
		var seated: CustomerGroup = t._seated_group(sim, 950 + i, 2, i)
		seated.set_state(CustomerGroup.State.COMIENDO)
	for i in 8:
		var q := CustomerGroup.new()
		q.id = 960 + i
		q.size = 2
		q.state = CustomerGroup.State.EN_COLA
		sim.groups.append(q)
	var refused_queue := 0
	var reason := ""
	for i in 40:
		var g := CustomerGroup.new()
		g.id = 3000 + i
		g.size = 2
		var r := sim.customers.ai.decide_enter(g)
		if r != "":
			refused_queue += 1
			reason = r
	t.check(refused_empty <= 4, "con el local vacío casi todos entran (%d de 40 se van)" % refused_empty)
	t.check(refused_queue >= 20 and reason == "Mucha cola", "con una cola enorme, muchos se dan la vuelta (%d de 40: %s)" % [refused_queue, reason])
	# Darse la vuelta cuenta como grupo perdido y se recuerda.
	var bsim := _quiet_sim(t, 10, "universitario")
	var who: Neighbor = bsim.population.neighbors[0]
	var g := CustomerGroup.new()
	g.id = 990
	g.size = 1
	g.people = [who]
	g.members.append(Mover.new(bsim.layout.spawn_cell))
	bsim.groups.append(g)
	bsim.customers.walk_away(g, "Mucha cola")
	t.check(bsim.day_stats["grupos_perdidos"] == 1 and bsim.day_stats["motivos_perdida"].has("Mucha cola"), "se cuenta como perdido por la cola")
	t.check(not who.memories.is_empty() and String(who.memories[0]).contains("cola"), "y el vecino lo recuerda: %s" % str(who.memories.slice(0, 1)))


static func _notes_from_moments(t) -> void:
	var sim := _quiet_sim(t, 11)
	var ai := sim.customers.ai
	var good: CustomerGroup = t._seated_group(sim, 1000, 2, 0)
	ai.ensure(good)
	ai.add_moment(good, "plato_buenisimo", 0)
	good.satisfaction = 85.0
	var parts := sim.satisfaction_parts(good, 70.0)
	t.check(sim._visit_note(good, parts) == ai.memory_of({ "id": "plato_buenisimo", "texto": "" }), "contento: se lleva el mejor momento (%s)" % sim._visit_note(good, parts))
	var bad: CustomerGroup = t._seated_group(sim, 1001, 2, 1)
	ai.ensure(bad)
	ai.add_moment(bad, "plato_buenisimo", 0)
	ai.add_moment(bad, "sin_bano")
	bad.satisfaction = 40.0
	t.check(sim._visit_note(bad, parts) == ai.memory_of({ "id": "sin_bano", "texto": "" }), "descontento: se lleva el peor (%s)" % sim._visit_note(bad, parts))
	var plain: CustomerGroup = t._seated_group(sim, 1002, 2, 2)
	ai.ensure(plain)
	plain.satisfaction = 65.0
	t.check(sim._visit_note(plain, parts) != "", "sin momentos fuertes, la nota sale de la fórmula")


static func _angry_from_real_state(t) -> void:
	# Dos grupos iguales que se van enfadados valoran igual (ya no es al azar); quien ya había
	# comido algo bien valora mejor que quien se va sin probar bocado.
	var sim := _quiet_sim(t, 12)
	var a: CustomerGroup = t._seated_group(sim, 1010, 2, 0)
	var b: CustomerGroup = t._seated_group(sim, 1011, 2, 1)
	for g in [a, b]:
		g.set_state(CustomerGroup.State.ESPERANDO_COMIDA)
		g.state_time = 60.0
		g.comfort = 50.0
		sim.customers.ai.ensure(g)
	sim._leave_angry(a, "La comida tardó demasiado")
	sim._leave_angry(b, "La comida tardó demasiado")
	# (Solo cambia un poco el ambiente de cada mesa.)
	t.check(absf(a.satisfaction - b.satisfaction) < 3.0, "misma situación, casi la misma valoración (%.1f y %.1f)" % [a.satisfaction, b.satisfaction])
	t.check(a.satisfaction >= 3.0 and a.satisfaction <= 25.0, "enfadados, valoran muy bajo (%.1f)" % a.satisfaction)
	var c: CustomerGroup = t._seated_group(sim, 1012, 2, 2)
	c.set_state(CustomerGroup.State.ESPERANDO_CUENTA)
	c.state_time = 60.0
	c.meal_quality_sum = 180.0
	c.meal_quality_count = 2
	sim.customers.ai.ensure(c)
	sim._leave_angry(c, "Se fueron sin pagar")
	t.check(c.satisfaction > a.satisfaction, "quien comió bien se va menos mal (%.1f > %.1f)" % [c.satisfaction, a.satisfaction])


static func _sheet(t) -> void:
	var sim := _quiet_sim(t, 13, "universitario")
	var g: CustomerGroup = t._seated_group(sim, 1020, 2, 0)
	g.people = [sim.population.neighbors[0], null]
	g.set_state(CustomerGroup.State.COMIENDO)
	sim.customers.ai.ensure(g)
	sim.customers.moment(g, "plato_buenisimo", 0)
	var sheet := PersonSheet.build({ "entity": g, "member": 0 }, sim)
	var names: Array = sheet["necesidades"].map(func(n): return n[0])
	t.check(names.has("Sed") and names.has("Vejiga") and names.has("Comodidad"), "la ficha enseña sus necesidades reales %s" % str(names))
	t.check(sheet["momentos"].any(func(l: String): return l.begins_with("+8")), "y lo que le ha pasado: %s" % str(sheet["momentos"]))
	t.check(sheet["accion"] != "", "y qué está haciendo (%s)" % sheet["accion"])


static func _scenarios(t) -> void:
	var sim := RestaurantSim.new(t.load_data(), 15 * 60, 14)
	t.stock_pantry(sim)
	DebugActions.sunday_sobremesa(sim)
	var after := sim.groups.filter(func(g: CustomerGroup): return g.state == CustomerGroup.State.SOBREMESA)
	t.check(after.size() >= 3, "situación de sobremesa: mesas de charla (%d)" % after.size())
	var sim2 := RestaurantSim.new(t.load_data(), 14 * 60, 15)
	t.stock_pantry(sim2)
	DebugActions.scary_queue(sim2)
	for i in 400:
		sim2.update(0.1)
	t.check(int(sim2.day_stats["motivos_perdida"].get("Mucha cola", 0)) >= 1, "cola que asusta: alguien se da la vuelta %s" % str(sim2.day_stats["motivos_perdida"]))
	t.check(DebugActions.toggle_customer_ai(sim2) and sim2.customers.ai.keep_ranking, "se puede ver la IA de cada cliente")
	for i in 20:
		sim2.update(0.25)
	var labels := sim2.groups.filter(func(g: CustomerGroup): return g.table != null).map(func(g: CustomerGroup): return sim2.customers.ai.debug_label(g, 0))
	t.check(labels.any(func(l: String): return l.contains("1)")), "con sus tres mejores opciones")
	DebugActions.toggle_customer_ai(sim2)


## Un día entero con semillas fijas: nadie atascado, gente servida, cuentas razonables.
static func _full_day(t) -> void:
	for barrio in ["", "universitario"]:
		var sim := RestaurantSim.new(t.load_data(barrio), 11 * 60 + 30, 12345)
		var report := {}
		sim.day_closed.connect(func(r: Dictionary): report.merge(r))
		var start := Time.get_ticks_msec()
		var max_wait := 0.0
		while sim.minutes < 24 * 60 + 3 * 60:
			sim.update(0.25)
			for g in sim.groups:
				if g.state != CustomerGroup.State.SALIENDO and g.state != CustomerGroup.State.FUERA:
					max_wait = maxf(max_wait, g.state_time)
		var ms := Time.get_ticks_msec() - start
		var served: int = report.get("grupos_servidos", 0)
		var sales := float(report.get("ingresos", {}).get("ventas", 0.0))
		t.check(sim.groups.is_empty(), "a las 3:00 no queda nadie (%s)" % barrio)
		t.check(served >= 8, "se sirve a gente todo el día (%s: %d grupos)" % [barrio, served])
		t.check(sales / maxf(1.0, served) > 15.0, "con rondas, cada mesa gasta más (%.2f € por grupo)" % (sales / maxf(1.0, served)))
		t.check(max_wait < 6 * 60, "nadie se queda en el mismo sitio horas (%.0f min)" % max_wait)
		print("IA de clientes, día en «%s»: %d grupos servidos, %d perdidos %s, satisfacción %.0f, ventas %.2f €, %d ms" % [
			barrio if barrio != "" else "sin barrio", served, report.get("grupos_perdidos", 0), str(report.get("motivos_perdida", {})),
			float(report.get("satisfaccion_media", 0.0)), sales, ms])
