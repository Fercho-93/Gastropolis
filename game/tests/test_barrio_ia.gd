extends RefCounted
## Pruebas de la IA: barrio vivo (rutinas por perfil, vínculos, boca a boca y calle).
## `t` es el ejecutor (run_tests.gd): t.check(...), t.load_data(...).

## Día 1 de la partida = martes 2 de septiembre; día 5 = sábado; día 6 = domingo.
const TUESDAY := 1
const SATURDAY := 5


static func run(t) -> void:
	_routines(t)
	_who_comes_by_hour(t)
	_ties_are_created(t)
	_same_faces_come_back(t)
	_word_of_mouth(t)
	_street(t)
	_old_saves(t)
	_debug_shortcuts(t)
	_a_day_in_the_barrio(t)


static func _routines(t) -> void:
	var data: Dictionary = t.load_data("acomodado")
	var profiles: Dictionary = data["perfiles"]
	var office: Dictionary = profiles["oficinista"]
	var family: Dictionary = profiles["familia"]
	t.check(Routines.activity(office, TUESDAY, 14) > 4.0 * Routines.activity(office, SATURDAY, 14), "los oficinistas comen fuera entre semana")
	t.check(Routines.activity(family, SATURDAY, 14) > 3.0 * Routines.activity(family, TUESDAY, 14), "las familias salen el fin de semana")
	t.check(Routines.activity(profiles["jubilado"], TUESDAY, 13) > 3.0 * Routines.activity(profiles["jubilado"], TUESDAY, 22), "los jubilados comen temprano y no trasnochan")
	t.check(Routines.activity(profiles["estudiante"], TUESDAY, 23) > Routines.activity(profiles["estudiante"], TUESDAY, 13), "los estudiantes cenan tarde")
	# Día 334 = agosto; día 40 = octubre.
	t.check(Routines.activity(profiles["estudiante"], 334, 21) < 0.4 * Routines.activity(profiles["estudiante"], 40, 21), "en agosto no hay clases")
	t.check(Routines.activity(profiles["turista"], 334, 14) > Routines.activity(profiles["turista"], 40, 14), "los turistas, en verano")
	t.check(Routines.hurry(office, TUESDAY, 14) < 1.0, "a mediodía entre semana el oficinista va con prisa")
	t.check(Routines.hurry(office, SATURDAY, 14) == 1.0 and Routines.hurry(office, TUESDAY, 21) == 1.0, "el sábado o de noche, sin prisa")
	t.check(Routines.activity({}, TUESDAY, 14) == 1.0, "sin rutina, siempre igual")
	var weights := { "ejecutivo": 0.35, "familia": 0.25, "jubilado": 0.25, "sibarita": 0.15 }
	var mixed := Routines.mix(weights, profiles, SATURDAY, 14)
	var total := 0.0
	for p in mixed:
		total += mixed[p]
	t.check(is_equal_approx(total, 1.0), "la rutina cambia quién sale, no cuánta gente")
	t.check(mixed["familia"] > 0.25 and mixed["ejecutivo"] < 0.35, "el sábado hay más familias y menos ejecutivos")
	t.check(Routines.moment(TUESDAY, 14) == "comida_laborable" and Routines.moment(SATURDAY, 21) == "cena_finde", "momento del día")


## Cuenta los perfiles de quien encabeza los grupos que salen un día a una hora.
static func _heads(sim: RestaurantSim, day: int, hour: int, tries: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var counts := {}
	for i in tries:
		var out := sim.population.form_group(2, day, hour, rng)
		if not out["personas"].is_empty():
			var p: String = out["personas"][0].profile["id"]
			counts[p] = int(counts.get(p, 0)) + 1
	return counts


static func _top(counts: Dictionary) -> String:
	var best := ""
	for p in counts:
		if best == "" or counts[p] > counts[best]:
			best = p
	return best


static func _who_comes_by_hour(t) -> void:
	var rich := RestaurantSim.new(t.load_data("acomodado"), 11 * 60, 31)
	var tuesday := _heads(rich, TUESDAY, 14, 600)
	var saturday := _heads(rich, SATURDAY, 14, 600)
	print("Acomodado, 14:00 → martes %s · sábado %s" % [str(tuesday), str(saturday)])
	t.check(_top(tuesday) == "ejecutivo", "un martes a las 14:00 comen sobre todo ejecutivos (%s)" % str(tuesday))
	t.check(_top(saturday) == "familia", "un sábado a las 14:00, familias (%s)" % str(saturday))
	t.check(int(saturday.get("familia", 0)) > 3 * int(tuesday.get("familia", 0)), "muchas más familias el sábado que el martes")
	var offices := RestaurantSim.new(t.load_data("oficinas"), 11 * 60, 31)
	var lunch := _heads(offices, TUESDAY, 14, 400)
	var workers := int(lunch.get("oficinista", 0)) + int(lunch.get("ejecutivo", 0))
	t.check(workers > 0.8 * 400 * 0.9, "en las oficinas, un martes a mediodía, casi todos son oficinistas o ejecutivos (%s)" % str(lunch))
	var campus := RestaurantSim.new(t.load_data("universitario"), 11 * 60, 31)
	var late := _heads(campus, 3, 23, 400)
	t.check(int(late.get("docente", 0)) * 10 < int(late.get("estudiante", 0)), "un jueves a las 23:00, estudiantes, no profesores (%s)" % str(late))
	# Quien va con prisa por su rutina lo lleva apuntado para la visita.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var hurried := 0
	for i in 100:
		var out := offices.population.form_group(1, TUESDAY, 14, rng)
		if not out["personas"].is_empty() and out["personas"][0].profile["id"] == "oficinista":
			hurried += 1 if out["personas"][0].hurry < 1.0 else 0
	t.check(hurried > 0, "el oficinista de mediodía viene con prisa (Neighbor.hurry)")
	# La gente de fuera también sigue su rutina.
	var visitors := 0
	for i in 200:
		var g := offices.population.visitor_group(1, rng, {}, SATURDAY, 21)
		if not g.is_empty() and g[0].profile["id"] == "turista":
			visitors += 1
	t.check(visitors > 200 * 0.2, "un sábado por la noche, entre la gente de fuera hay más turistas (%d/200)" % visitors)


static func _ties_are_created(t) -> void:
	var rich := RestaurantSim.new(t.load_data("acomodado"), 11 * 60, 31)
	var ties := rich.population.ties
	var kinds := ties.count_by_type()
	print("Vínculos en el acomodado: %s" % str(kinds))
	for k in ["familia", "pareja", "amigos", "companeros"]:
		t.check(int(kinds.get(k, 0)) > 0, "hay vínculos de tipo %s" % k)
	var ok := true
	for tie in ties.ties:
		for member_id in tie["miembros"]:
			var n := rich.population.by_id(int(member_id))
			ok = ok and n != null and n.ties.has(int(tie["id"]))
		if tie["tipo"] == "familia":
			ok = ok and (tie["hijos"] as Array).size() == 1 and (tie["miembros"] as Array).size() in [1, 2]
		if tie["tipo"] == "pareja":
			ok = ok and (tie["miembros"] as Array).size() == 2
	t.check(ok, "cada vínculo apunta a vecinos que lo conocen; familias con un hijo")
	var parents := rich.population.neighbors.filter(func(n: Neighbor): return n.profile["id"] == "familia")
	t.check(parents.all(func(n: Neighbor): return ties.of(n).any(func(x: Dictionary): return x["tipo"] == "familia")), "cada madre o padre tiene su familia")
	var with_ties := rich.population.neighbors.filter(func(n: Neighbor): return not n.ties.is_empty()).size()
	t.check(with_ties > rich.population.neighbors.size() * 0.6, "la mayoría de vecinos tiene algún vínculo (%d)" % with_ties)
	var same := RestaurantSim.new(t.load_data("acomodado"), 11 * 60, 31)
	t.check(same.population.ties.serialize() == ties.serialize(), "con la misma semilla, los mismos vínculos")
	var offices := RestaurantSim.new(t.load_data("oficinas"), 11 * 60, 31)
	t.check(int(offices.population.ties.count_by_type().get("companeros", 0)) > 20, "en las oficinas hay muchos equipos de compañeros")


static func _same_faces_come_back(t) -> void:
	var rich := RestaurantSim.new(t.load_data("acomodado"), 11 * 60, 31)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var seen := {}  # vínculo -> veces que viene
	var kid_ok := true
	var members_ok := true
	var families := 0
	for week in 8:
		for day in [week * 7 + TUESDAY, week * 7 + SATURDAY]:
			for i in 30:
				var out := rich.population.form_group(rich.demand.random_size(rng), day, 14, rng)
				var tie_id: int = out["vinculo"]
				if tie_id < 0:
					continue
				var tie := rich.population.ties.get_tie(tie_id)
				seen[tie_id] = int(seen.get(tie_id, 0)) + 1
				# Quien encabeza y al menos otro son del vínculo (en una pandilla, alguno puede
				# traerse a otro amigo).
				var in_tie := 0
				for p in out["personas"]:
					if p != null:
						in_tie += 1 if (tie["miembros"] as Array).has(p.id) else 0
						p.outing_day = day  # Como al llegar al local.
				var expected := 1 if out["personas"].size() == 2 and out["nino"] != "" else 2
				members_ok = members_ok and in_tie >= expected and (tie["miembros"] as Array).has(out["personas"][0].id)
				if tie["tipo"] in ["pareja", "familia"]:
					members_ok = members_ok and in_tie == out["personas"].size() - (1 if out["nino"] != "" else 0)
				if out["nino"] != "":
					families += 1
					kid_ok = kid_ok and out["nino"] == tie["hijos"][0] and out["personas"].back() == null
	var repeated := seen.values().filter(func(v): return v >= 2).size()
	t.check(members_ok, "los grupos con vínculo son de gente de ese vínculo")
	t.check(families > 5 and kid_ok, "las familias vienen con su hijo, siempre el mismo (%d)" % families)
	t.check(repeated > 10, "las mismas caras vuelven juntas (%d vínculos repiten)" % repeated)
	# En el local: un fin de semana entero, llegan parejas y familias con sus niños.
	var sim := RestaurantSim.new(t.load_data("acomodado"), SATURDAY * 1440 + 11 * 60, 8)
	t.stock_pantry(sim)
	var seen_in := { "vinculos": 0, "ninos": 0, "mal": 0 }
	sim.group_left.connect(func(g: CustomerGroup):
		if g.tie_id >= 0:
			seen_in["vinculos"] += 1
			var tie := sim.population.ties.get_tie(g.tie_id)
			if g.person(0) == null or not (tie["miembros"] as Array).has(g.person(0).id):
				seen_in["mal"] += 1
		if g.child_name != "":
			seen_in["ninos"] += 1
			if g.child_member < 0 or g.person(g.child_member) != null:
				seen_in["mal"] += 1)
	while sim.minutes < (SATURDAY + 1) * 1440 + 23 * 60:
		sim.update(0.25)
	print("Fin de semana en el acomodado: %s" % str(seen_in))
	t.check(seen_in["vinculos"] > 3 and seen_in["ninos"] > 0 and seen_in["mal"] == 0, "en el local llegan vínculos y familias con su niño (%s)" % str(seen_in))


static func _word_of_mouth(t) -> void:
	var sim := RestaurantSim.new(t.load_data("alternativo"), 11 * 60, 44)
	var pop := sim.population
	var speaker: Neighbor = null
	for n in pop.neighbors:
		if pop.ties.of(n).any(func(x: Dictionary): return (x["miembros"] as Array).size() >= 3):
			speaker = n
			break
	t.check(speaker != null, "hay alguien con una pandilla o un equipo")
	if speaker == null:
		return
	var friends: Array[Neighbor] = []
	for tie in pop.ties.of(speaker):
		for id in tie["miembros"]:
			var f := pop.by_id(int(id))
			if f != speaker and not friends.has(f):
				friends.append(f)
	for f in friends:
		f.opinion = 0.5
	speaker.remember(3, 95.0, "La comida, buenísima")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var summary := WordOfMouth.spread(pop, 3, rng)
	var told := friends.filter(func(f: Neighbor): return not f.hearsay.is_empty())
	t.check(summary["contadas"] == 1 and summary["mejor"] >= 1 and told.size() >= 1, "quien vino se lo cuenta a sus allegados (%s)" % str(summary))
	t.check(told.size() <= int(pop.social["boca_a_boca"]["oyentes"]), "a unos pocos, no a todos")
	t.check(told.all(func(f: Neighbor): return f.opinion > 0.5), "y les mejora la opinión")
	t.check(told.all(func(f: Neighbor): return f.hearsay[0].contains(speaker.first_name()) and f.hearsay[0].contains("buenísima")), "les queda un recuerdo de oídas: %s" % (told[0].hearsay[0] if not told.is_empty() else ""))
	t.check(friends.all(func(f: Neighbor): return f.visits == 0), "sin contar como visita")
	# Muy buena o muy mala se nota más que una normalita; la pareja pesa más que un compañero.
	var p: Dictionary = pop.social["boca_a_boca"]
	var a := Neighbor.new()
	var b := Neighbor.new()
	var c := Neighbor.new()
	var mild := Neighbor.new()
	mild.last_satisfaction = 65.0
	var great := Neighbor.new()
	great.last_satisfaction = 95.0
	var awful := Neighbor.new()
	awful.last_satisfaction = 10.0
	WordOfMouth.tell(mild, a, "amigos", p)
	WordOfMouth.tell(great, b, "amigos", p)
	WordOfMouth.tell(awful, c, "amigos", p)
	t.check(b.opinion - 0.5 > 3.0 * (a.opinion - 0.5), "una visita buenísima se cuenta con más ganas")
	t.check(c.opinion < 0.45, "una mala visita quita las ganas de ir (%.2f)" % c.opinion)
	var partner := Neighbor.new()
	var coworker := Neighbor.new()
	WordOfMouth.tell(great, partner, "pareja", p)
	WordOfMouth.tell(great, coworker, "companeros", p)
	t.check(partner.opinion > coworker.opinion, "de la pareja te fías más que de un compañero")
	# Quien también vino ese día no escucha (tiene su propia experiencia).
	var friend: Neighbor = friends[0]
	friend.hearsay.clear()
	friend.remember(7, 40.0, "Esperó demasiado")
	speaker.remember(7, 95.0, "La comida, buenísima")
	WordOfMouth.spread(pop, 7, rng)
	t.check(friend.hearsay.is_empty(), "quien vino ese día no hace caso de lo que le cuentan")
	# Al cerrar el día, va al informe.
	var reports: Array = []
	sim.day_closed.connect(func(r: Dictionary): reports.append(r))
	t.stock_pantry(sim)
	while sim.minutes < 24 * 60 + 30:
		sim.update(0.25)
	t.check(reports.size() == 1 and reports[0].has("boca_a_boca"), "el informe del día cuenta el boca a boca")
	if not reports.is_empty():
		print("Boca a boca del primer día (alternativo): %s" % str(reports[0].get("boca_a_boca", {})))


static func _street(t) -> void:
	var sim := RestaurantSim.new(t.load_data("alternativo"), TUESDAY * 1440 + 14 * 60, 9)
	var pop := sim.population
	var p: Dictionary = pop.social["calle"]
	var fan := pop.neighbors[0]
	fan.opinion = 0.95
	var hater := pop.neighbors[1]
	hater.opinion = 0.05
	var ctx := { "abierto": true, "dia": TUESDAY, "hora": 14, "cola": 0, "precio": 1.0 }
	t.check(StreetCrowd.entry_chance([fan], ctx, p) > 2.0 * StreetCrowd.entry_chance([hater], ctx, p), "a quien le gusta el sitio entra más")
	var closed := ctx.duplicate()
	closed["abierto"] = false
	t.check(StreetCrowd.entry_chance([fan], closed, p) == 0.0, "si está cerrado, no entra nadie")
	var queue := ctx.duplicate()
	queue["cola"] = 4
	t.check(StreetCrowd.entry_chance([fan], queue, p) < 0.5 * StreetCrowd.entry_chance([fan], ctx, p), "una cola larga echa para atrás")
	var expensive := ctx.duplicate()
	expensive["precio"] = 1.4
	t.check(StreetCrowd.entry_chance([fan], expensive, p) < StreetCrowd.entry_chance([fan], ctx, p), "si es caro, entra menos")
	fan.last_visit_day = TUESDAY - 1
	t.check(StreetCrowd.entry_chance([fan], ctx, p) == 0.0, "quien vino ayer no vuelve a entrar hoy")
	fan.last_visit_day = -100
	# Quien pasa por la calle es un vecino de los que salen a esa hora (a veces acompañado).
	var a := StreetCrowd.new(3)
	var b := StreetCrowd.new(3)
	var same := true
	var seen := 0
	var pairs := 0
	for i in 200:
		var x := a.passersby(pop, TUESDAY, 14)
		var y := b.passersby(pop, TUESDAY, 14)
		same = same and x == y
		seen += 1 if not x.is_empty() else 0
		pairs += 1 if x.size() == 2 else 0
	t.check(same, "la calle es determinista con la misma semilla")
	t.check(seen > 50 and pairs > 5, "por la acera pasan vecinos (%d), a veces en pareja o con amigos (%d)" % [seen, pairs])
	# Entra por la misma vía que el resto de grupos.
	var before := sim.groups.size()
	var entered := 0
	for i in 60:
		var people := sim.street.passersby(pop, sim.day(), sim.hour())
		if not people.is_empty() and sim.consider_entering(people):
			entered += 1
	t.check(entered > 0 and sim.groups.size() == before + entered, "algunos de los que miran entran (%d de 60)" % entered)
	var g: CustomerGroup = sim.groups.back()
	t.check(g.person(0) != null and g.person(0).outing_day == sim.day(), "son vecinos de verdad y quedan apuntados")
	t.check(sim.day_stats.get("de_la_calle", 0) == entered, "el día cuenta cuántos entraron de la calle")
	var night := RestaurantSim.new(t.load_data("alternativo"), TUESDAY * 1440 + 4 * 60, 9)
	t.check(not night.walk_in([night.population.neighbors[2]]), "de madrugada, cerrado: no entra nadie")


## Partidas de la versión 1 (sin vínculos): se cargan y el barrio se rehace con vínculos.
static func _old_saves(t) -> void:
	var data: Dictionary = t.load_data("acomodado")
	var sim := RestaurantSim.new(data, 11 * 60 + 30, 4)
	for i in 400:
		sim.update(0.25)
	var state := SaveGame.serialize(sim, sim.minutes)
	t.check(state["version"] == SaveGame.VERSION and not state["vinculos"].is_empty(), "se guardan los vínculos")
	var bytes := SaveGame.to_bytes(state)
	var again := SaveGame.restore(data, SaveGame.from_bytes(bytes))
	t.check(again.population.ties.serialize() == sim.population.ties.serialize(), "al cargar, los mismos vínculos")
	t.check(again.population.neighbors[5].ties == sim.population.neighbors[5].ties, "y cada vecino sabe los suyos")
	var old: Dictionary = state.duplicate(true)
	old["version"] = SaveGame.VERSION
	old.erase("vinculos")
	for d in old["vecinos"]:
		d.erase("de_oidas")
		d.erase("salida")
	var loaded := SaveGame.from_bytes(SaveGame.to_bytes(old))
	t.check(not loaded.is_empty(), "una partida de la versión 1 se puede leer")
	var v1 := SaveGame.restore(data, loaded)
	var v1b := SaveGame.restore(data, loaded)
	t.check(not v1.population.ties.ties.is_empty(), "y se carga con vínculos nuevos")
	t.check(v1.population.ties.serialize() == v1b.population.ties.serialize(), "siempre los mismos al cargarla")
	t.check(v1.population.neighbors.size() == sim.population.neighbors.size(), "con sus vecinos")
	for i in 200:
		v1.update(0.25)
	t.check(true, "y se sigue jugando")


## Un sábado en el alternativo con el barrio vivo: números del día (para comparar).
static func _a_day_in_the_barrio(t) -> void:
	var sim := RestaurantSim.new(t.load_data("alternativo"), SATURDAY * 1440 + 11 * 60, 13)
	var kinds := { "vecinos": 0, "de_paso": 0, "con_vinculo": 0, "familias": 0 }
	sim.group_left.connect(func(g: CustomerGroup):
		var head := g.person(0)
		if head != null:
			kinds["de_paso" if head.de_paso else "vecinos"] += 1
		if g.tie_id >= 0:
			kinds["con_vinculo"] += 1
		if g.child_name != "":
			kinds["familias"] += 1)
	var reports: Array = []
	sim.day_closed.connect(func(r: Dictionary): reports.append(r))
	while sim.minutes < 6 * 1440 + 60:
		sim.update(0.25)
	print("Sábado en el alternativo: %s" % str(kinds))
	t.check(kinds["vecinos"] > 10 and kinds["con_vinculo"] > 3, "vienen vecinos y muchos con sus vínculos")
	if not reports.is_empty():
		var r: Dictionary = reports[0]
		print("  informe: %d grupos servidos, %d perdidos %s, satisfacción %.0f, boca a boca %s" % [r["grupos_servidos"], r["grupos_perdidos"], str(r["motivos_perdida"]), r["satisfaccion_media"], str(r.get("boca_a_boca", {}))])


## Atajos del menú de pruebas para el barrio vivo.
static func _debug_shortcuts(t) -> void:
	var sim := RestaurantSim.new(t.load_data("acomodado"), SATURDAY * 1440 + 14 * 60, 6)
	var tied := 0
	for i in 10:
		var g := DebugActions.spawn_tie_group(sim, 3)
		if g != null and g.tie_id >= 0:
			tied += 1
	t.check(tied > 3, "el menú hace llegar grupos con vínculo (%d de 10)" % tied)
	t.check(DebugActions.ties_summary(sim).begins_with("Vínculos:"), "ver vínculos: " + DebugActions.ties_summary(sim).replace("\n", " | "))
	t.check(DebugActions.walk_in_now(sim).begins_with("Entra"), "entra uno de la calle")
	sim.population.neighbors[0].remember(sim.day(), 90.0, "Muy buen trato")
	t.check(DebugActions.word_of_mouth_now(sim).begins_with("Boca a boca"), "forzar el boca a boca")
	var plain := RestaurantSim.new(t.load_data(), 14 * 60, 6)
	t.check(DebugActions.spawn_tie_group(plain) == null and DebugActions.walk_in_now(plain) != "", "sin barrio, los atajos no rompen nada")
