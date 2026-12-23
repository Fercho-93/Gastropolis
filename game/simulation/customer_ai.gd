class_name CustomerAI
extends RefCounted
## La cabeza de los clientes (docs/IA_PERSONAJES.md, fases 1 y 2): cada persona tiene
## necesidades que bajan con el tiempo, vive momentos que le alegran o le fastidian y, cada
## poco (no en cada fotograma), elige qué hacer entre las acciones de
## data/acciones_clientes.json según lo que le aprieta y cómo es. También toma las decisiones
## del guion de la visita que dependen de cada uno: entrar o no, postre, café, sobremesa y
## otra ronda. Lógica pura: los números salen de data/clientes_ia.json.

## Situaciones en las que se puede hacer una acción (campo "contextos" de las acciones).
const CONTEXT_QUEUE := "cola"
const CONTEXT_BAR := "barra"
const CONTEXT_WAITING := "mesa_espera"
const CONTEXT_EATING := "comiendo"
const CONTEXT_AFTER := "sobremesa"
## Orden en que se enseñan las necesidades en la ficha.
const NEED_ORDER := ["hambre", "sed", "vejiga", "comodidad", "social", "diversion"]

var sim: RestaurantSim
var cfg: Dictionary
var actions: Array
## id -> acción, para encontrarla deprisa.
var _by_id := {}
## Contexto -> acciones posibles en él, y id -> lo que anuncia cada acción (precalculado:
## se piensa muchas veces por minuto y en el móvil cada microsegundo cuenta).
var _by_context := {}
var _adverts := {}
## Guardar las 3 mejores opciones de cada uno (solo hace falta para el menú de pruebas).
var keep_ranking := false
var _state_names: Array = CustomerGroup.State.keys()
## Secciones de la configuración que se leen en cada pensamiento.
var _drink: Dictionary
var _mood_cfg: Dictionary
var _comfort_cfg: Dictionary
var _think_every: Array


func _init(restaurant: RestaurantSim, config: Dictionary, action_list: Array) -> void:
	sim = restaurant
	cfg = config if not config.is_empty() else load_json("clientes_ia.json")
	actions = action_list if not action_list.is_empty() else load_json("acciones_clientes.json")
	_drink = cfg.get("beber", {})
	_mood_cfg = cfg.get("animo", {})
	_comfort_cfg = cfg.get("comodidad", {})
	_think_every = cfg.get("pensar_cada", [0.5, 1.0])
	for a in actions:
		_by_id[a["id"]] = a
		var advert: Dictionary = a.get("anuncia", {}).duplicate()
		if advert.is_empty():
			for need in a.get("cubre", {}):
				advert[need] = float(a["cubre"][need]) / 10.0
		_adverts[a["id"]] = advert
		for ctx in a.get("contextos", []):
			if not _by_context.has(ctx):
				_by_context[ctx] = []
			_by_context[ctx].append(a)


## Lee un JSON de data/ (si la partida no lo trae ya cargado por GameData).
static func load_json(file_name: String) -> Variant:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/" + file_name))
	if parsed == null:
		push_error("No se pudo leer %s" % file_name)
		return {} if file_name.ends_with("ia.json") else []
	return parsed


func action(id: String) -> Dictionary:
	return _by_id.get(id, {})


func visit(key: String, default: Variant = 0.0) -> Variant:
	return cfg.get("visita", {}).get(key, default)


# --- Conocer al grupo -----------------------------------------------------------------

## Pone en marcha la cabeza de cada miembro la primera vez que hace falta (así no depende de
## cómo se creó el grupo: llegada normal, menú de pruebas o una prueba automática).
func ensure(g: CustomerGroup) -> void:
	if not g.minds.is_empty() or g.size <= 0:
		return
	var rng := sim.rng
	var period: Array = cfg.get("pensar_cada", [0.5, 1.0])
	for i in g.size:
		var mind := CustomerMind.new()
		mind.member = i
		mind.is_child = i == g.child_member
		mind.who = g.person(i)
		var initial := {}
		for id in cfg.get("necesidades", {}):
			var n: Dictionary = cfg["necesidades"][id]
			if n.has("solo_para") and not _need_applies(n["solo_para"], g, mind):
				continue
			initial[id] = rng.randf_range(float(n["inicial"][0]), float(n["inicial"][1]))
			mind.rates[id] = float(n.get("ritmo", 0.0)) * _rate_factor(id, mind)
		mind.needs = Needs.new(initial)
		mind.last_update = sim.minutes
		mind.next_think = UtilityAI.first_think(g.id * 8 + i, float(period[1]), sim.minutes)
		g.minds.append(mind)
	# Abrigos según el tiempo que hace (más en invierno).
	var coats: Array = cfg.get("abrigos_por_mes", [])
	if coats.size() == 12:
		g.has_coats = rng.randf() < float(coats[Calendar.month(sim.day()) - 1])
	if g.birthday:
		add_moment(g, "cumpleanos")
	# La prisa por su rutina (oficinista a mediodía...): la decide el barrio al formar el
	# grupo; aquí se aplica una vez a la paciencia.
	var head := g.person(0)
	if head != null and head.hurry > 0.0:
		g.patience_factor *= head.hurry


func _need_applies(only_for: Array, g: CustomerGroup, mind: CustomerMind) -> bool:
	return (only_for.has("nino") and mind.is_child) or (only_for.has("solo") and g.size == 1)


## Cuánto más rápido (o más despacio) se le gasta una necesidad por su perfil, sus rasgos y su edad.
func _rate_factor(need: String, mind: CustomerMind) -> float:
	var mods: Dictionary = cfg.get("modificadores", {})
	var f := 1.0
	if mind.is_child:
		f *= float(mods.get("nino", {}).get(need, 1.0))
	if mind.who != null:
		f *= float(mods.get("perfil", {}).get(mind.who.profile.get("id", ""), {}).get(need, 1.0))
		for t in mind.who.traits:
			f *= float(mods.get("rasgo", {}).get(t["id"], {}).get(need, 1.0))
	return f


# --- Momentos -------------------------------------------------------------------------

## Le pasa algo concreto (data/clientes_ia.json → momentos). member = -1: a todo el grupo.
## `scale` multiplica el valor (p. ej. a un habitual le alegra más que el jefe le salude).
func add_moment(g: CustomerGroup, id: String, member := -1, scale := 1.0) -> void:
	var def: Dictionary = cfg.get("momentos", {}).get(id, {})
	if def.is_empty():
		push_warning("Momento desconocido: %s" % id)
		return
	g.now = sim.minutes
	var value := float(def["valor"]) * scale
	var duration := float(def.get("duracion", INF))
	var mind := g.mind_of(member)
	var target: Moodlets = mind.moments if mind != null else g.moments
	target.add(id, def["texto"], value, g.now, duration, def.get("acumula", false))
	if def.get("en_satisfaccion", false):
		# Lo que cuenta en la valoración se recuerda aunque el momento ya haya pasado.
		var marks: Dictionary = mind.marks if mind != null else g.marks
		for m in target.items:
			if m["id"] == id:
				marks[id] = float(m["valor"])


## Lo que suman a la valoración los momentos de la visita: los del grupo enteros y los de
## cada persona, en media.
func moments_bonus(g: CustomerGroup) -> float:
	var total := 0.0
	for id in g.marks:
		total += float(g.marks[id])
	if not g.minds.is_empty():
		var people := 0.0
		for mind in g.minds:
			people += mind.marks_total()
		total += people / g.minds.size()
	return total


## Todos los momentos de la visita (también los ya pasados): [{id, texto, valor}].
func all_moments(g: CustomerGroup) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	list.append_array(g.moments.items)
	for mind in g.minds:
		list.append_array(mind.moments.items)
	return list


## Frase que se lleva a casa por un momento (su "recuerdo" o, si no tiene, su texto).
func memory_of(moment: Dictionary) -> String:
	return String(cfg.get("momentos", {}).get(moment["id"], {}).get("recuerdo", moment["texto"]))


# --- Cada fotograma: comer y pensar a ratos ---------------------------------------------

func update_group(g: CustomerGroup, dt: float) -> void:
	var now := sim.minutes
	var pace_chatting := float(cfg.get("comer", {}).get("ritmo_charlando", 0.8))
	for mind in g.minds:
		if mind.eat_left > 0.0:
			# Charlando se come más despacio.
			var step := minf(mind.eat_left, dt * (pace_chatting if mind.doing("charlar", now) else 1.0))
			mind.eat_left -= step
			mind.needs.change("hambre", mind.eat_rate * step)
		if now >= mind.next_think:
			think(g, mind)
			if g.state == CustomerGroup.State.SALIENDO:
				return


## Una persona piensa: se actualizan sus necesidades y, si no está ocupada, elige qué hacer.
func think(g: CustomerGroup, mind: CustomerMind) -> void:
	var now := sim.minutes
	mind.next_think = now + sim.rng.randf_range(float(_think_every[0]), float(_think_every[1]))
	var elapsed := maxf(0.0, now - mind.last_update)
	mind.last_update = now
	_update_needs(g, mind, elapsed)
	_need_moments(g, mind)
	var ctx := context(g, mind)
	if ctx == "":
		mind.last_options = []
		if now >= mind.activity_until:
			_stop(mind)
		return
	if now < mind.activity_until and not keep_ranking:
		return  # Ocupado: no hace falta puntuar nada.
	var options := options_for(g, mind, ctx)
	mind.last_options = UtilityAI.ranking(options, 3) if keep_ranking else []
	if now < mind.activity_until:
		return
	start_action(g, mind, UtilityAI.pick(options, sim.rng))


func _stop(mind: CustomerMind) -> void:
	mind.activity = ""
	mind.gesture = ""
	mind.icon = ""


func _update_needs(g: CustomerGroup, mind: CustomerMind, elapsed: float) -> void:
	if elapsed <= 0.0:
		return
	mind.needs.decay(elapsed, mind.rates)
	if g.heat_stress > 0.0 and g.at_table():
		mind.needs.change("sed", -sim.conditions.extra_thirst(g.heat_stress) * elapsed)
	mind.needs.change("comodidad", -_comfort_loss(g, mind) * elapsed)
	if mind.drink_left > 0.0:
		var b := _drink
		var sip := minf(mind.drink_left, float(b.get("vaso_por_minuto", 0.07)) * elapsed)
		mind.drink_left -= sip
		mind.needs.change("sed", sip * float(b.get("sed_por_vaso", 70.0)))
		mind.needs.change("vejiga", -sip * float(b.get("vejiga_por_vaso", 28.0)))
	var a := _mood_cfg
	var threshold := float(a.get("umbral", 20.0))
	var low := 0.0
	for id in mind.needs.values:
		low += maxf(0.0, threshold - float(mind.needs.values[id])) / 100.0
	mind.needs_penalty = -minf(float(a.get("maximo_castigo", 0.3)), float(a.get("peso", 0.8)) * low)


## Comodidad que pierde por minuto según dónde está (negativo = la recupera): de pie en la
## cola cansa; una butaca descansa; con el abrigo encima se está peor.
func _comfort_loss(g: CustomerGroup, mind: CustomerMind) -> float:
	var c := _comfort_cfg
	if g.state == CustomerGroup.State.LLEGANDO or g.state == CustomerGroup.State.EN_COLA:
		if g.at_bar:
			return float(c.get("barra", 0.25))
		return float(c.get("esperando_sentado", 0.1)) if g.waiting_seated else float(c.get("de_pie", 0.8))
	if g.at_table() and _seated(g, mind):
		var loss := (float(c.get("silla_neutra", 50.0)) - g.comfort) * float(c.get("silla_ritmo", 0.012))
		if g.has_coats and not g.coat_left:
			loss += float(c.get("abrigo_encima", 0.15))
		return loss
	return 0.0


## Momentos que salen de cómo tiene las necesidades (hambre, sed, aburrimiento, la silla...).
func _need_moments(g: CustomerGroup, mind: CustomerMind) -> void:
	var n := mind.needs
	var i := mind.member
	var waiting_food := g.state == CustomerGroup.State.EN_COLA or g.state == CustomerGroup.State.ESPERANDO_PEDIR \
			or g.state == CustomerGroup.State.ESPERANDO_COMIDA
	if waiting_food and n.has("hambre") and n.value("hambre") < 12.0:
		add_moment(g, "hambre", i)
	if n.has("sed") and n.value("sed") < 12.0:
		add_moment(g, "sed", i)
	if n.has("vejiga") and n.value("vejiga") < float(cfg.get("bano", {}).get("urgente", 8.0)) and not _away(g, mind):
		add_moment(g, "aguanta_bano", i)
	if n.has("diversion") and n.value("diversion") < 20.0:
		add_moment(g, "aburrido", i)
	if g.table != null and g.at_table() and _seated(g, mind):
		if n.value("comodidad") < 25.0 and not mind.marks.has("silla_incomoda"):
			add_moment(g, "silla_incomoda", i)
		elif g.comfort >= 75.0 and n.value("comodidad") > 90.0 and not mind.moments.has("silla_comoda", sim.minutes):
			add_moment(g, "silla_comoda", i)
	if n.has("social") and n.value("social") > 90.0 and mind.doing("charlar", sim.minutes):
		add_moment(g, "buena_charla", i)
	if g.state == CustomerGroup.State.EN_COLA and not g.at_bar and not g.waiting_seated and g.state_time > 12.0 \
			and not g.marks.has("espera_de_pie"):
		add_moment(g, "espera_de_pie")
	if CustomerGroup.PATIENCE.has(g.state) and g.state_time > g.patience_limit():
		add_moment(g, "espera_larga")


# --- Qué puede hacer ------------------------------------------------------------------

## Dónde está y qué está pasando, para saber qué acciones tienen sentido ("" = nada).
func context(g: CustomerGroup, mind: CustomerMind) -> String:
	if _away(g, mind):
		return ""
	match g.state:
		CustomerGroup.State.LLEGANDO, CustomerGroup.State.EN_COLA:
			return CONTEXT_BAR if g.at_bar else CONTEXT_QUEUE
	if not _seated(g, mind):
		return ""
	match g.state:
		CustomerGroup.State.ESPERANDO_PEDIR, CustomerGroup.State.ESPERANDO_COMIDA, CustomerGroup.State.ESPERANDO_CUENTA:
			return CONTEXT_WAITING
		CustomerGroup.State.COMIENDO:
			return CONTEXT_EATING
		CustomerGroup.State.SOBREMESA, CustomerGroup.State.PAGANDO:
			return CONTEXT_AFTER
	return ""


## ¿Está fuera de su sitio (en el baño, en la calle llamando, correteando)?
func _away(g: CustomerGroup, mind: CustomerMind) -> bool:
	var i := mind.member
	return (g.wc_state != "" and g.wc_member == i) or (g.trip_state != "" and g.trip_member == i) \
			or (g.child_state != "" and g.child_member == i) or (i == 0 and g.coat_state != "")


func _seated(g: CustomerGroup, mind: CustomerMind) -> bool:
	if g.table == null or mind.member >= g.members.size() or mind.member >= g.table.seats.size():
		return false
	var m := g.members[mind.member]
	return m.arrived() and m.last_cell == g.table.seats[mind.member]


## Opciones puntuadas: [{id, puntos, accion}].
func options_for(g: CustomerGroup, mind: CustomerMind, ctx: String) -> Array:
	var options := []
	_mood_cache = -1.0
	for a in _by_context.get(ctx, []):
		if not _meets(g, mind, a):
			continue
		var points := UtilityAI.score(mind.needs, _adverts[a["id"]], _liking(g, mind, a), 0.0, float(a.get("base", 0.0)))
		if points > 0.0:
			options.append({ "id": a["id"], "puntos": points, "accion": a })
	return options


## Ánimo del grupo mientras se puntúan las opciones (-1 = aún no calculado).
var _mood_cache := -1.0


## ¿Se cumplen las condiciones de la acción ("requiere")?
func _meets(g: CustomerGroup, mind: CustomerMind, a: Dictionary) -> bool:
	var req: Dictionary = a.get("requiere", {})
	var now := sim.minutes
	for key in req:
		var v = req[key]
		match key:
			"compania":
				if g.size <= 1:
					return false
			"solo":
				if g.size != 1:
					return false
			"adulto":
				if mind.is_child:
					return false
			"nino":
				if not mind.is_child:
					return false
			"estado":
				if _state_names[g.state] != v:
					return false
			"bebida":
				if mind.drink_left <= 0.0 and mind.eat_kind != "cafe":
					return false
			"recien_servido":
				if now - mind.served_at > float(cfg.get("comer", {}).get("recien_servido", 2.5)) or mind.eat_left <= 0.0:
					return false
			"esperando_camarero":
				if g.waiter != null or not (g.state == CustomerGroup.State.ESPERANDO_PEDIR or g.state == CustomerGroup.State.ESPERANDO_CUENTA):
					return false
			"espera_min":
				if not CustomerGroup.PATIENCE.has(g.state) or g.state_time < float(v) * g.patience_limit():
					return false
			"animo_max":
				if _mood_cache < 0.0:
					_mood_cache = g.mood()
				if _mood_cache > float(v):
					return false
			"urgencia_min":
				for need in v:
					if mind.needs.urgency(need) < float(v[need]):
						return false
			"barra_libre":
				if g.state != CustomerGroup.State.EN_COLA or g.at_bar or g.bar_wish or sim.has_counter_service() or not sim.bar_open() or sim.free_table_for(g) != null:
					return false
			"termino":
				if g.state != CustomerGroup.State.COMIENDO or mind.eat_left > 0.0 or mind.wants.has("postre"):
					return false
			"tarta":
				if not g.talked.has("tarta"):
					return false
	match a.get("especial", ""):
		"bano":
			return g.wc_state == "" and g.coat_state == "" and g.state != CustomerGroup.State.PAGANDO
		"salir":
			return g.trip_state == "" and g.state != CustomerGroup.State.PAGANDO
		"corretear":
			return g.child_state == "" and not g.child_wants_play
		"quejarse":
			return not g.complained
	return true


## Cuánto le apetece a esta persona (perfil, rasgos, si es niño o va solo; el ambiente de su
## mesa para mirar la decoración).
func _liking(g: CustomerGroup, mind: CustomerMind, a: Dictionary) -> float:
	var liking: float = mind.liking.get(a["id"], -1.0)
	if liking < 0.0:
		liking = _base_liking(g, mind, a)
		mind.liking[a["id"]] = liking
	if a.get("ambiente", false):
		var amb := g.table.ambience if g.table != null else sim.layout.ambiente
		liking *= clampf(amb / 50.0, 0.3, 2.0) * (mind.who.factor("valor_ambiente") if mind.who != null else 1.0)
	return liking


func _base_liking(g: CustomerGroup, mind: CustomerMind, a: Dictionary) -> float:
	var liking := 1.0
	var who := mind.who
	var likes: Dictionary = a.get("gustos", {})
	for key in likes:
		var hit := false
		if key.begins_with("rasgo:"):
			hit = who != null and who.has_trait(key.substr(6))
		elif key.begins_with("perfil:"):
			hit = who != null and who.profile.get("id", "") == key.substr(7)
		elif key == "nino":
			hit = mind.is_child
		elif key == "solo":
			hit = g.size == 1
		elif key == "cumple":
			hit = g.birthday
		if hit:
			liking *= float(likes[key])
	return liking


## Empieza la acción elegida (vacío = nada especial): sus efectos sobre las necesidades y,
## si es especial, lo que pone en marcha en la sala (ir al baño, salir, quejarse...).
func start_action(g: CustomerGroup, mind: CustomerMind, pick: Dictionary) -> void:
	if pick.is_empty():
		_stop(mind)
		return
	var a: Dictionary = pick["accion"]
	var range_min: Array = a.get("duracion", [1.0, 1.0])
	var duration := sim.rng.randf_range(float(range_min[0]), float(range_min[1]))
	mind.activity = a["id"]
	mind.activity_until = sim.minutes + duration
	mind.gesture = a.get("gesto", "")
	mind.icon = a.get("icono", "")
	for need in a.get("cubre", {}):
		mind.needs.change(need, float(a["cubre"][need]) * duration)
	var c := sim.customers
	match a.get("especial", ""):
		"bano":
			c.request_wc(g, mind.member)
		"salir":
			c.start_trip(g, mind.member, duration)
		"quejarse":
			c.maybe_complain(g)
		"irse":
			c.leave_angry(g, "Se cansaron de esperar")
		"corretear":
			g.child_wants_play = true
		"llorar":
			c.bother_neighbors(g, "nino_llora", 3.0)
		"pedir_postre":
			mind.wants["postre"] = true
		"barra":
			g.bar_wish = true


# --- Decisiones del guion de la visita ----------------------------------------------------

## Desde la puerta: ¿entran? Miran la cola, lo limpio que se ve y los precios frente a lo que
## suelen gastar; con prisa la cola asusta más; quien viene a propósito (habitual,
## cumpleaños, crítico) casi siempre entra. Devuelve "" (entran) o el motivo para irse.
func decide_enter(g: CustomerGroup) -> String:
	if not sim._fits_party(g.size):
		return "No cabía el grupo"
	var p: Dictionary = cfg.get("puerta", {})
	var reasons := {}
	if sim.free_table_for(g) == null:
		var ahead := 0
		var people := 0
		for other in sim.groups:
			if other != g and other.state == CustomerGroup.State.EN_COLA:
				ahead += 1
				people += other.size
		var expected := float(ahead + 1) * float(p.get("minutos_por_grupo", 8.0))
		var tolerance := float(CustomerGroup.PATIENCE[CustomerGroup.State.EN_COLA]) * g.patience_factor
		if sim.layout.waiting_seats >= people + g.size:
			tolerance *= 1.5
		if sim.bar_open():
			tolerance *= 1.3
		var queue := (expected / tolerance - 1.0) * float(p.get("peso_cola", 0.8))
		if hurried(g):
			queue *= float(p.get("prisa", 1.5))
		reasons["Mucha cola"] = clampf(queue, 0.0, float(p.get("max_cola", 0.9)))
	var dirt := (float(p.get("limpieza_minima", 50.0)) - sim.cleanliness()) * float(p.get("peso_suciedad", 0.015)) * g.factor("limpieza")
	reasons["Se veía sucio"] = clampf(dirt, 0.0, float(p.get("max_suciedad", 0.6)))
	var price := (cheapest_main_ratio(g) - float(p.get("precio_tolerado", 1.25))) * float(p.get("peso_precio", 0.8)) * g.factor("sensibilidad_precio")
	reasons["Muy caro"] = clampf(price, 0.0, float(p.get("max_precio", 0.6)))
	var keen := g.regular_name != "" or g.birthday or g.is_critic
	var stay := 1.0
	var worst := ""
	for r in reasons:
		var chance: float = reasons[r] * (float(p.get("con_ganas", 0.4)) if keen else 1.0)
		stay *= 1.0 - chance
		if chance > 0.0 and (worst == "" or chance > reasons[worst]):
			worst = r
	if worst == "" or sim.rng.randf() < stay:
		return ""
	return worst


## Lo que cuesta el plato principal más barato de la carta frente a lo que suelen gastar.
func cheapest_main_ratio(g: CustomerGroup) -> float:
	var cheapest := INF
	for recipe_id in sim.menu:
		if sim.customers.orders.category(recipe_id) == "principal" and sim.can_cook(recipe_id):
			cheapest = minf(cheapest, float(sim.menu[recipe_id]))
	if cheapest == INF:
		return 1.0
	var budget := 0.0
	var count := 0
	for p in g.people:
		if p != null:
			budget += p.budget
			count += 1
	if count == 0:
		return cheapest / (float(visit("presupuesto_anonimo", 18.0)) * sim.price_level)
	return cheapest / maxf(1.0, budget / count)


## Van con prisa: impacientes, u oficinistas a mediodía entre semana.
func hurried(g: CustomerGroup) -> bool:
	if g.has_trait("impaciente"):
		return true
	var head := g.person(0)
	if head != null and head.hurry < 1.0:
		return true
	var lunch := sim.hour() >= 13 and sim.hour() < 16 and not Calendar.is_weekend(sim.day())
	return lunch and g.people.any(func(p): return p != null and p.profile.get("id", "") == "oficinista")


## ¿Se nota que el local va a tope? Grupos esperando a que les atiendan (pedir, pagar o mesa).
## Cuando es así, la gente pide todo de una vez y se anima menos a alargar la visita, como
## en un restaurante real lleno (y así un camarero solo no se ahoga con rondas pequeñas).
func swamped() -> bool:
	var waiting := 0
	for other in sim.groups:
		if other.waiter == null and (other.state == CustomerGroup.State.ESPERANDO_PEDIR \
				or other.state == CustomerGroup.State.ESPERANDO_CUENTA or other.state == CustomerGroup.State.EN_COLA):
			waiting += 1
	return waiting >= int(visit("a_tope_desde", 3))


## Primera ronda al sentarse: casi siempre las bebidas; con prisa, con el local a tope (o a
## veces) lo piden todo junto.
func first_round(g: CustomerGroup) -> String:
	if not sim.customers.orders.offers("bebida") or hurried(g) or swamped() \
			or sim.rng.randf() < float(visit("pedir_todo_junto", 0.3)):
		return "comida"
	return "bebidas"


## Lo que puede gastar cada uno (euros por persona; los niños dependen de sus padres).
func budget_of(g: CustomerGroup, mind: CustomerMind) -> float:
	var base := float(visit("presupuesto_anonimo", 18.0)) * sim.price_level
	if mind.who != null:
		base = mind.who.budget
	return base * float(visit("presupuesto_holgura", 1.3)) - mind.spent


## Al terminar de comer: ¿postre? (goloso, cumpleaños, hambre que queda, presupuesto) ¿café?
## (jubilados, oficinistas, a mediodía). Deja lo que quiere cada uno en mind.wants y
## devuelve si alguien quiere algo.
func plan_after_meal(g: CustomerGroup) -> bool:
	ensure(g)
	var orders := sim.customers.orders
	var any := false
	var treated := g.talked.has("invitar")
	var dessert_price := orders.average_price("postre")
	var busy := float(visit("a_tope_postre", 0.4)) if swamped() and not treated else 1.0
	for mind in g.minds:
		var left := budget_of(g, mind)
		if orders.offers("postre", mind.who, mind.is_child):
			var p := float(visit("postre_prob", 0.25))
			if mind.who != null:
				p *= mind.who.factor("postre")
			if g.birthday:
				p += float(visit("postre_cumple", 0.5))
			if mind.needs.has("hambre") and mind.needs.value("hambre") < 70.0:
				p += float(visit("postre_hambre", 0.2))
			if mind.is_child:
				p = maxf(p, float(visit("postre_nino", 0.35)))
			elif left < dessert_price:
				p *= 0.3
			if treated or mind.wants.get("postre", false) or sim.rng.randf() < p * busy:
				mind.wants["postre"] = true
		if not mind.is_child and orders.offers("cafe", mind.who):
			var c := float(visit("cafe_prob", 0.15))
			if mind.who != null:
				c += float(visit("cafe_perfiles", {}).get(mind.who.profile.get("id", ""), 0.0))
			if sim.hour() < 17:
				c += float(visit("cafe_comida", 0.15))
			if left < orders.average_price("cafe"):
				c *= 0.5
			if sim.rng.randf() < c * busy:
				mind.wants["cafe"] = true
		any = any or not mind.wants.is_empty()
	return any


## Minutos de sobremesa: más si son sociables, jubilados, en fin de semana o de cumpleaños;
## si hay gente esperando mesa, los educados la acortan.
func sobremesa_minutes(g: CustomerGroup) -> float:
	var base: Array = visit("sobremesa_base", [0.0, 3.0])
	var m := sim.rng.randf_range(float(base[0]), float(base[1]))
	if g.has_trait("sociable"):
		m += float(visit("sobremesa_sociable", 6.0))
	if g.people.any(func(p): return p != null and p.profile.get("id", "") == "jubilado"):
		m += float(visit("sobremesa_jubilado", 5.0))
	if Calendar.is_weekend(sim.day()):
		m += float(visit("sobremesa_finde", 5.0))
	if g.birthday:
		m += float(visit("sobremesa_cumple", 6.0))
	m *= g.factor("estancia")
	var head := sim.first_in_queue()
	if head != null and sim.free_table_for(head) == null and (g.has_trait("educado") or g.factor("quejas") < 1.0):
		m *= float(visit("sobremesa_con_cola", 0.4))
	return m


## ¿Piden otra ronda en la sobremesa? Los sociables y ruidosos, de noche.
func wants_another_round(g: CustomerGroup) -> bool:
	if g.rounds_done.has("copas") or not sim.customers.orders.offers("bebida") or sim.hour() < int(visit("otra_ronda_desde_hora", 21)):
		return false
	var p := float(visit("otra_ronda_base", 0.08))
	if g.has_trait("sociable") or g.has_trait("ruidoso"):
		p = float(visit("otra_ronda_prob", 0.35))
	if g.birthday:
		p += 0.15
	return sim.rng.randf() < p


# --- Para la ficha y el menú de pruebas ---------------------------------------------------

## Nombre de lo que está haciendo ("" si nada especial).
func activity_name(mind: CustomerMind) -> String:
	if mind.activity == "" or sim.minutes >= mind.activity_until:
		return ""
	return String(action(mind.activity).get("nombre", mind.activity))


## "acción · 1) charlar 0,42 · 2) móvil 0,30 · 3) carta 0,25" para ver por qué decide algo.
func debug_label(g: CustomerGroup, member: int) -> String:
	var mind := g.mind_of(member)
	if mind == null:
		return ""
	var parts: Array[String] = [mind.activity if sim.minutes < mind.activity_until and mind.activity != "" else "—"]
	for i in mind.last_options.size():
		parts.append("%d) %s %.2f" % [i + 1, mind.last_options[i]["id"], float(mind.last_options[i]["puntos"])])
	return "\n".join(parts)
