class_name StaffLife
extends RefCounted
## La vida propia del personal (docs/IA_PERSONAJES.md, fases 4 y 5): necesidades que se gastan
## en el turno, momentos, moral, descansos, rato libre, rasgos y relaciones entre compañeros.
## Lógica pura: los ritmos y umbrales están en data/personal_ia.json y los rasgos en
## data/rasgos_personal.json. StaffAI (tareas) y Kitchen (cocina) le preguntan qué quiere hacer
## cada uno cuando no tiene trabajo.

var sim: RestaurantSim
## personal_ia.json entero.
var cfg: Dictionary
var relations := StaffRelations.new()
## Azar propio del personal: así sus decisiones no cambian la llegada de clientes (que usa
## el azar de la simulación) y una misma semilla da el mismo día con o sin cambios aquí.
var rng := RandomNumberGenerator.new()
## Minutos acumulados para lo que se calcula una vez por minuto (necesidades, moral,
## relaciones, momentos) y cada medio minuto (gestos y bocadillos).
var _minute_acc := 0.0
var _looks_acc := 0.0
## Cada cuántos minutos de juego se recalculan necesidades, moral y relaciones (van despacio:
## no hace falta más a menudo, y así cuesta poco con mucha plantilla).
const NEEDS_EVERY := 2.0
## Cuándo toca renovar los momentos de equipo (amigos, roces, buen ambiente).
var _team_moments_at := 0.0


func _init(restaurant: RestaurantSim, config: Dictionary) -> void:
	sim = restaurant
	cfg = config
	rng.seed = hash([restaurant.rng.seed, "personal"])
	sim.group_left.connect(_on_group_left)


# --- Alta de un empleado ------------------------------------------------------------------

## Prepara a un empleado nuevo (o cargado): rasgos (los dados o, si no hay, unos al azar con
## una semilla fija por persona, para que las partidas antiguas siempre den los mismos),
## necesidades iniciales y su turno para pensar.
func setup_member(s: StaffMember, trait_ids = null) -> void:
	var ids: Array = trait_ids if trait_ids is Array else default_traits(s.id, s.nombre)
	s.set_traits(ids, sim.staff_traits)
	s.needs = Needs.new(cfg.get("necesidades_iniciales", StaffMember.DEFAULT_NEEDS))
	s.now = sim.minutes
	s.refresh_speed()
	s.next_think = UtilityAI.first_think(s.id, think_period(s), sim.minutes)


func default_traits(staff_id: int, nombre: String) -> Array[String]:
	var r := RandomNumberGenerator.new()
	r.seed = hash([staff_id, nombre, "rasgos"])
	return random_traits(r, sim.staff_traits)


## Lo que se sabe del carácter de un candidato al contratarle: los rasgos a la vista por su
## nombre y, de los ocultos (perezoso, torpe, conflictivo), solo la pista. "" si nada.
static func candidate_traits_text(ids: Array, catalog: Dictionary) -> String:
	var parts: Array[String] = []
	for id in ids:
		var t: Dictionary = catalog.get(id, {})
		if t.is_empty():
			continue
		if t.get("oculto", false):
			if t.has("pista"):
				parts.append(String(t["pista"]))
		else:
			parts.append(String(t["nombre"]))
	return " · ".join(parts)


## Hasta dos rasgos al azar (uno de cada tres, ninguno). Madrugador y trasnochador no van juntos.
static func random_traits(r: RandomNumberGenerator, catalog: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	var count: int = [0, 1, 1, 2][r.randi() % 4]
	var pool: Array = catalog.keys()
	pool.sort()
	for i in count:
		if pool.is_empty():
			break
		var t: String = pool.pop_at(r.randi() % pool.size())
		if (t == "madrugador" and ids.has("trasnochador")) or (t == "trasnochador" and ids.has("madrugador")):
			continue
		ids.append(t)
	return ids


## Cada cuánto piensa (0,5-1 min), distinto para cada uno.
func think_period(s: StaffMember) -> float:
	var range: Array = cfg.get("pensar_cada", [0.5, 1.0])
	return lerpf(float(range[0]), float(range[1]), fposmod(float(s.id) * 0.618034, 1.0))


# --- Cada actualización ---------------------------------------------------------------------

## ¿Es hora de trabajar? Desde una hora antes de abrir hasta que se va el último cliente.
func in_shift() -> bool:
	if not sim.groups.is_empty():
		return true
	if not sim.open_today:
		return false
	var h := sim.hour()
	return h >= sim.opening_hour - 1 and h < sim.last_entry_hour


## Cada actualización solo se apunta lo que hace cada uno (barato); necesidades, moral,
## relaciones y momentos se calculan cada NEEDS_EVERY minutos de juego, y el gesto y el bocadillo
## cada medio minuto (docs/IA_PERSONAJES.md, 3.7: pensar a ratos).
func update(dt: float) -> void:
	_minute_acc += dt
	_looks_acc += dt
	for s in sim.staff:
		s.now = sim.minutes
		if s.is_working():
			s.worked += dt
		elif s.mover.is_moving():
			s.walked += dt
		s.mover.speed = Mover.BASE_SPEED * s.speed_factor()
	if _minute_acc >= NEEDS_EVERY:
		var step := _minute_acc
		_minute_acc = 0.0
		var on := in_shift()
		for s in sim.staff:
			if on:
				_spend(s, step)
			else:
				_recover(s, step)
			s.worked = 0.0
			s.walked = 0.0
			_update_moral(s, step)
			s.moments.expire(sim.minutes)
			s.refresh_speed()
		if on:
			_team_minute(step)
			if sim.kitchen.is_swamped():
				for c in sim.cooks():
					if not c.tickets.is_empty():
						add_moment(c, "cocina_desbordada")
	if _looks_acc >= 0.5:
		_looks_acc = 0.0
		_update_looks()


## Lo que gasta el turno: la energía según lo que ha hecho este rato (trabajar cansa más que
## andar, y andar más que estar parado); lo demás, a su ritmo.
func _spend(s: StaffMember, dt: float) -> void:
	var spend: Dictionary = cfg.get("gasto", {})
	var energy: Dictionary = spend.get("energia", {})
	var still := maxf(0.0, dt - s.worked - s.walked)
	if s.is_resting() and s.personal.get("fase", "") == "hacer":
		still = 0.0
	var e := float(energy.get("trabajando", 0.1)) * s.worked + float(energy.get("andando", 0.06)) * s.walked \
			+ float(energy.get("libre", 0.025)) * still
	var heat := sim.conditions.heat_at(s.mover.last_cell)
	s.needs.change("energia", -e * sim.conditions.effort(heat))
	s.needs.change("sed", -sim.conditions.extra_thirst(heat) * dt)
	for need in ["hambre", "sed", "vejiga", "social"]:
		var rate := float(spend.get(need, 0.0))
		if need == "social":
			rate *= s.trait_factor("social")
		s.needs.change(need, -rate * dt)
	s.shift_minutes += dt
	var long_shift: Dictionary = cfg.get("momentos", {}).get("turno_largo", {})
	if s.shift_minutes >= float(long_shift.get("a_partir_de", 540)) and not s.moments.has("turno_largo", sim.minutes + 1.0):
		add_moment(s, "turno_largo")


## Fuera del turno (en casa) se recuperan y se olvida lo que estaba haciendo.
func _recover(s: StaffMember, dt: float) -> void:
	var rate := float(cfg.get("fuera_de_turno", {}).get("recupera", 0.6))
	for need in s.needs.values.keys():
		s.needs.change(need, rate * dt)
	s.shift_minutes = 0.0
	if not s.personal.is_empty():
		stop_personal(s)
	s.kitchen_step = {}


## La moral tiende a lo que dicen sus necesidades y sus momentos (poco a poco).
func _update_moral(s: StaffMember, dt: float) -> void:
	var m: Dictionary = cfg.get("moral", {})
	var target := float(m.get("base", 20)) + float(m.get("bienestar", 60)) * s.needs.wellbeing() + s.moments.total(sim.minutes)
	target = clampf(target, 0.0, 100.0)
	s.moral = clampf(s.moral + (target - s.moral) * minf(1.0, dt / float(m.get("respuesta", 30))), 0.0, 100.0)


# --- Momentos ------------------------------------------------------------------------------

## Le pasa algo (un momento de personal_ia.json): `who` rellena el %s del texto.
func add_moment(s: StaffMember, id: String, who := "") -> void:
	var m: Dictionary = cfg.get("momentos", {}).get(id, {})
	if m.is_empty():
		return
	var text: String = m["texto"]
	if text.contains("%s"):
		text = text % who
	var stack := m.has("maximo")
	s.moments.add(id, text, float(m["valor"]), sim.minutes, float(m["minutos"]), stack, float(m.get("maximo", 30)))


func _on_group_left(g: CustomerGroup) -> void:
	if not g.left_angry:
		return
	# A los de sala les sienta mal que un cliente se vaya enfadado.
	for s in sim.staff:
		if s.puesto == StaffMember.ROLE_WAITER and s.rol != "limpieza":
			add_moment(s, "cliente_enfadado")


## El gestor felicita: sube al momento y deja un buen recuerdo (seguido, cuenta poco).
## Devuelve lo que ha subido la moral.
func praise(s: StaffMember, full_gain: float) -> float:
	var full := sim.minutes - s.last_praise >= 60.0
	var gain := full_gain if full else full_gain * 0.2
	s.moral = minf(100.0, s.moral + gain)
	s.last_praise = sim.minutes
	if full:
		add_moment(s, "felicitado")
	else:
		var m: Dictionary = cfg.get("momentos", {}).get("felicitado_otra_vez", {})
		s.moments.add("felicitado", m.get("texto", "El jefe me felicitó"), float(m.get("valor", 2)), sim.minutes, float(m.get("minutos", 180)), true, 14.0)
	return gain


## El gestor mete prisa: va más rápido un rato, pero se desanima.
func rush(s: StaffMember, minutes: float, moral_loss: float) -> void:
	s.rushed_until = sim.minutes + minutes
	s.moral = maxf(0.0, s.moral - moral_loss)
	add_moment(s, "prisa")


## El gestor media en un conflicto: mejora la relación con quien peor se lleva. Devuelve el
## nombre del otro ("" si no había conflicto).
func mediate(s: StaffMember) -> String:
	var worst := relations.extreme(s, sim.staff, true)
	if worst.is_empty() or float(worst[1]) > -10.0:
		return ""
	var other: StaffMember = worst[0]
	relations.change(s.id, other.id, float(cfg.get("relaciones", {}).get("mediar", 30)))
	for p in [s, other]:
		p.moments.remove("roces")
		p.moments.remove("discusion")
	add_moment(s, "mediacion")
	return other.nombre


## Con quién tiene un conflicto (afinidad baja) o null.
func conflict_with(s: StaffMember) -> StaffMember:
	var worst := relations.extreme(s, sim.staff, true)
	return worst[0] if not worst.is_empty() and float(worst[1]) <= -10.0 else null


## Charlar con los clientes cubre su necesidad de hablar (al charlatán, mucho).
func on_client_contact(s: StaffMember) -> void:
	s.needs.change("social", 3.0 * (2.0 if s.has_trait("charlatan") else 1.0))


# --- Cuidarse: descansar, comer, beber, ir al baño ------------------------------------------

## Lo que más necesita hacer ahora ("" si nada): si aprieta mucho, aunque haya lío; si no,
## solo con calma.
func wanted_care(s: StaffMember) -> String:
	var best := ""
	var best_margin := INF
	for id in cfg.get("cuidarse", {}):
		var c: Dictionary = cfg["cuidarse"][id]
		var v := s.needs.value(c["necesidad"])
		if v >= float(c["pide"]):
			continue
		if v >= float(c["urgente"]) and not is_calm_for(s, float(c["minutos"]) > 2.0):
			continue
		var margin := v - float(c["pide"])
		if margin < best_margin:
			best = id
			best_margin = margin
	return best


func care_is_urgent(s: StaffMember, id: String) -> bool:
	var c: Dictionary = cfg.get("cuidarse", {}).get(id, {})
	return not c.is_empty() and s.needs.value(c["necesidad"]) < float(c["urgente"])


## ¿Hay calma para que este empleado se vaya un rato? Para lo largo (descanso, comer) hace
## falta que no haya clientes esperando y que no estén ya descansando demasiados.
func is_calm_for(s: StaffMember, long := true) -> bool:
	if s.puesto == StaffMember.ROLE_COOK:
		if not sim.kitchen_queue.is_empty() or (long and not s.tickets.is_empty()):
			return false
	elif sim.staff_ai.has_urgent_for(s):
		return false
	if not long:
		return true
	var resting := 0
	for o in sim.staff:
		if o != s and o.is_resting() and float(o.personal.get("minutos", 0.0)) > 2.0:
			resting += 1
	if resting >= maxi(1, floori(sim.staff.size() * float(cfg.get("descansos_a_la_vez", 0.34)))):
		return false
	if s.puesto == StaffMember.ROLE_COOK:
		return true
	for g in sim.groups:
		if g.state in [CustomerGroup.State.LLEGANDO, CustomerGroup.State.EN_COLA, CustomerGroup.State.ESPERANDO_PEDIR, CustomerGroup.State.ESPERANDO_CUENTA] or g.is_food_ready():
			return false
	return true


## Se va a cuidarse: a la sala de personal (o a un rincón, si no hay), al baño o bebe agua
## donde esté.
func start_care(s: StaffMember, id: String) -> void:
	var c: Dictionary = cfg.get("cuidarse", {}).get(id, {})
	if c.is_empty():
		return
	stop_personal(s)
	s.kitchen_step = {}
	var cell := s.mover.last_cell
	var no_room := false
	match id:
		"descanso", "comer":
			var spot := rest_spot(s)
			cell = spot[0]
			no_room = not spot[1]
		"bano":
			cell = _bathroom_spot(s)
	s.personal = { "tipo": id, "cuidarse": true, "fase": "ir", "celda": cell, "texto": c.get("texto", id),
			"actividad": c.get("actividad", ""), "minutos": float(c["minutos"]), "cubre": c.get("cubre", {}),
			"sin_sala": no_room, "desde": sim.minutes }
	if cell != s.mover.last_cell:
		s.mover.go_to(sim.layout, cell)


## Dónde descansa: [casilla, ¿en la sala de personal?]. Sin sala, en un rincón (junto a la
## cafetera o la puerta de la cocina) o en su propio sitio.
func rest_spot(s: StaffMember) -> Array:
	var layout := sim.layout
	var taken: Array[Vector2i] = []
	for o in sim.staff:
		if o != s and not o.personal.is_empty():
			taken.append(o.personal.get("celda", RestaurantLayout.NONE))
		if o != s:
			taken.append(o.home)
	for room in layout.rooms_of("personal"):
		if not layout.room_ready(room):
			continue
		var r: Rect2i = room["rect"]
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var c := Vector2i(x, y)
				if layout.can_stand(c) and not taken.has(c) and not layout.find_path(s.mover.last_cell, c).is_empty():
					return [c, true]
	var anchors: Array[Vector2i] = []
	if layout.objects.has("cafetera"):
		anchors.append(layout.objects["cafetera"]["uso"])
	if layout.kitchen_door != RestaurantLayout.NONE:
		anchors.append(layout.kitchen_door)
	# Sin estorbar: ni el sitio de la cafetera (es del gestor), ni el pase, ni la recepción.
	var avoid := taken.duplicate()
	avoid.append_array(anchors)
	avoid.append_array([layout.pass_cell, layout.reception_cell, layout.manager_home])
	for a in anchors:
		var c := layout.nearest_free_cell(a, s.mover.last_cell, avoid)
		if c != a and layout.can_stand(c) and not layout.find_path(s.mover.last_cell, c).is_empty():
			return [c, false]
	return [s.home, false]


## Los baños son de los clientes: el personal entra un momento sin ocupar ningún puesto (se
## queda a la puerta, fuera de la habitación). Sin baños, usa el rincón de descanso.
func _bathroom_spot(s: StaffMember) -> Vector2i:
	var layout := sim.layout
	for room in layout.rooms_of("aseos"):
		var r: Rect2i = room["rect"]
		var avoid: Array[Vector2i] = []
		for x in range(r.position.x - 1, r.end.x + 1):
			for y in range(r.position.y - 1, r.end.y + 1):
				if r.has_point(Vector2i(x, y)):
					avoid.append(Vector2i(x, y))
		var c := layout.nearest_free_cell(r.get_center(), s.mover.last_cell, avoid)
		if layout.can_stand(c) and not r.has_point(c) and not layout.find_path(s.mover.last_cell, c).is_empty():
			return c
	return rest_spot(s)[0]


## El gestor le manda a descansar (aunque haya lío).
func send_to_break(s: StaffMember) -> void:
	if not s.task.is_empty():
		sim._end_waiter_task(s)
	start_care(s, "descanso")


# --- Rato libre -----------------------------------------------------------------------------

## Opciones para su rato libre, puntuadas por necesidades y carácter: [{id, puntos, ...}].
func idle_options(s: StaffMember) -> Array:
	var options := []
	var free_time: Dictionary = cfg.get("rato_libre", {})
	for id in free_time:
		var a: Dictionary = free_time[id]
		if a.has("roles") and not (a["roles"] as Array).has(s.rol):
			continue
		var extra := {}
		match id:
			"charlar":
				var mate := _chat_mate(s)
				if mate == null:
					continue
				extra["con"] = mate
			"sillas":
				var t := _table_to_tidy(s)
				if t == null:
					continue
				extra["celda"] = t.service_cell
		var pts := UtilityAI.score(s.needs, a.get("cubre", {}), s.liking(id), 0.0, float(a.get("base", 0.2)))
		var o := { "id": id, "puntos": pts }
		o.merge(extra)
		options.append(o)
	return options


## Empieza algo en su rato libre: el que se le pide (`forced`) o uno de los mejores, al azar
## con peso (así dos camareros iguales no hacen lo mismo a la vez).
func start_idle(s: StaffMember, forced := "", slacking := false) -> void:
	var options := idle_options(s)
	var chosen := {}
	if forced != "":
		chosen = { "id": forced, "puntos": 1.0 }
		for o in options:
			if o["id"] == forced:
				chosen = o
	else:
		chosen = UtilityAI.pick(options, rng)
		s.last_options = UtilityAI.ranking(options, 3)
	if chosen.is_empty():
		return
	var a: Dictionary = cfg.get("rato_libre", {}).get(chosen["id"], {})
	var span: Array = a.get("minutos", [1, 2])
	var minutes := rng.randf_range(float(span[0]), float(span[1]))
	var cell: Vector2i = chosen.get("celda", s.home)
	if chosen["id"] in ["movil", "puesto"] and s.puesto == StaffMember.ROLE_WAITER:
		cell = s.home
	var p := { "tipo": chosen["id"], "fase": "ir", "celda": cell, "tiempo": minutes, "minutos": minutes,
			"texto": a.get("texto", chosen["id"]), "actividad": a.get("actividad", ""), "escaqueo": slacking }
	if chosen.has("con"):
		var mate: StaffMember = chosen["con"]
		p["con"] = mate.id
		p["texto"] = "Charlando con %s" % mate.nombre
		p["celda"] = sim.layout.nearest_free_cell(mate.mover.last_cell, s.mover.last_cell, [mate.mover.last_cell])
		stop_personal(mate)
		mate.personal = { "tipo": "charlar", "fase": "hacer", "celda": mate.mover.last_cell, "tiempo": minutes, "minutos": minutes,
				"texto": "Charlando con %s" % s.nombre, "actividad": a.get("actividad", ""), "con": s.id, "invitado": true }
	s.personal = p
	if p["celda"] != s.mover.last_cell:
		s.mover.go_to(sim.layout, p["celda"])


## Un compañero libre cerca con quien charlar (o null).
func _chat_mate(s: StaffMember) -> StaffMember:
	var best: StaffMember = null
	var best_d := 6
	for o in sim.staff:
		if o == s or not o.task.is_empty() or not o.tickets.is_empty() or o.talking or o.is_resting():
			continue
		if not o.personal.is_empty() and (o.personal["tipo"] == "charlar" or o.personal.get("escaqueo", false)):
			continue
		if (o.puesto == StaffMember.ROLE_COOK) != (s.puesto == StaffMember.ROLE_COOK):
			continue
		var d := StaffAI.distance(o.mover.last_cell, s.mover.last_cell)
		if d < best_d:
			best = o
			best_d = d
	return best


## Una mesa libre y limpia, no muy lejos, para colocarle las sillas.
func _table_to_tidy(s: StaffMember) -> RestaurantLayout.Table:
	var options := []
	for t in sim.layout.tables:
		if t.group == null and not t.dirty and StaffAI.distance(t.service_cell, s.home) <= 6:
			options.append(t)
	return options[s.id % options.size()] if not options.is_empty() else null


## El perezoso, ¿se escaquea ahora? Solo si el jefe está lejos (y según lo perezoso que sea).
func slacks_off(s: StaffMember) -> bool:
	var chance := 0.0
	for t in s.traits:
		chance = maxf(chance, float(t.get("escaqueo", 0.0)))
	if chance <= 0.0:
		return false
	var far := float(cfg.get("escaqueo", {}).get("distancia_jefe", 6))
	if Vector2(sim.manager.mover.last_cell).distance_to(Vector2(s.mover.last_cell)) <= far:
		return false
	return rng.randf() < chance


## Deja lo que hacía por su cuenta (y, si charlaba, el otro también).
func stop_personal(s: StaffMember) -> void:
	if s.personal.is_empty():
		return
	if s.personal.has("con"):
		for o in sim.staff:
			if o.id == s.personal["con"] and o.personal.get("con", -1) == s.id:
				o.personal = {}
				o.next_think = minf(o.next_think, sim.minutes)
	s.personal = {}


## Los cocineros sin platos: cuidarse o algo en su rato libre (en la cocina).
func think_cook(c: StaffMember) -> void:
	c.next_think = sim.minutes + think_period(c)
	if not in_shift() or c.personal.get("tipo", "") == "discutir":
		return
	var care := wanted_care(c)
	if care != "":
		c.last_options = [{ "id": care, "puntos": 20.0 }]
		start_care(c, care)
	elif c.personal.is_empty():
		start_idle(c)
	else:
		# Ya está con algo suyo: no vuelve a pensar hasta que acabe (lo avisa _finish_personal).
		c.next_think = sim.minutes + float(c.personal.get("tiempo", 1.0)) + 1.0


## Sigue con lo que hace por su cuenta: ir al sitio, hacerlo y terminar.
func progress_personal(s: StaffMember, dt: float) -> void:
	var p := s.personal
	if p.is_empty():
		return
	if p.get("cuidarse", false) and float(p["minutos"]) > 2.0 and _must_return(s):
		if p["tipo"] == "descanso":
			add_moment(s, "descanso_cortado")
		stop_personal(s)
		s.next_think = sim.minutes
		return
	match p["fase"]:
		"ir":
			# Si no consigue llegar (atasco), lo hace donde está.
			if (s.mover.arrived() and s.mover.last_cell == p["celda"]) or (s.mover.arrived() and s.mover.path.is_empty() and s.mover.wait_time > 1.0) \
					or (s.mover.arrived() and s.mover.last_cell != p["celda"] and not s.mover.go_to(sim.layout, p["celda"])):
				p["fase"] = "hacer"
				p["tiempo"] = float(p["minutos"])
		"hacer":
			if p["tipo"] == "discutir" and _partner_on_the_way(s):
				return  # La discusión empieza cuando llega el otro.
			p["tiempo"] = float(p["tiempo"]) - dt
			if p.get("cuidarse", false):
				var factor := 1.0
				if p.get("sin_sala", false) and p["tipo"] == "descanso":
					factor = float(cfg.get("sin_sala_de_personal", {}).get("recupera", 0.6))
				for need in p["cubre"]:
					s.needs.change(need, float(p["cubre"][need]) / float(p["minutos"]) * dt * factor)
			elif p["tipo"] == "charlar":
				s.needs.change("social", float(cfg.get("charla_social", 4.0)) * dt)
				if not p.get("invitado", false):
					relations.change(s.id, int(p["con"]), float(cfg.get("relaciones", {}).get("charlando", 0.6)) * dt)
			elif p["tipo"] == "movil" and p.get("escaqueo", false):
				var caught := float(cfg.get("escaqueo", {}).get("pillado", 3))
				if Vector2(sim.manager.mover.last_cell).distance_to(Vector2(s.mover.last_cell)) <= caught:
					add_moment(s, "pillado_movil")
					sim.announcement.emit("¡Has pillado a %s mirando el móvil!" % s.nombre, s.mover.last_cell)
					stop_personal(s)
					s.next_think = sim.minutes
					return
			else:
				var a: Dictionary = cfg.get("rato_libre", {}).get(p["tipo"], {})
				for need in a.get("cubre", {}):
					s.needs.change(need, float(a["cubre"][need]) * dt)
			if float(p["tiempo"]) <= 0.0:
				_finish_personal(s)


func _partner_on_the_way(s: StaffMember) -> bool:
	for o in sim.staff:
		if o.id == s.personal.get("con", -1):
			return o.personal.get("con", -1) == s.id and o.personal.get("fase", "") == "ir"
	return false


func _finish_personal(s: StaffMember) -> void:
	var p := s.personal
	if p.get("tipo", "") == "descanso":
		add_moment(s, "descanso")
		if p.get("sin_sala", false):
			add_moment(s, "sin_sala")
	stop_personal(s)
	s.next_think = sim.minutes


## ¿Tiene que volver al trabajo aunque esté descansando? Si se le necesita y no hay nadie más.
func _must_return(s: StaffMember) -> bool:
	if s.puesto == StaffMember.ROLE_COOK:
		if sim.kitchen_queue.is_empty():
			return false
		for o in sim.cooks():
			if o != s and not o.is_resting():
				return false
		return true
	if not sim.staff_ai.has_urgent_for(s):
		return false
	for o in sim.waiters():
		if o != s and o.rol == s.rol and not o.is_resting() and not o.talking:
			return false
	return true


# --- Equipo: relaciones -------------------------------------------------------------------

## Una vez por minuto: cómo se llevan (trabajar juntos, roces, escaqueos) y lo que eso les hace.
func _team_minute(step: float) -> void:
	var rel: Dictionary = cfg.get("relaciones", {})
	var near := float(rel.get("distancia_juntos", 5))
	var staff := sim.staff
	for i in staff.size():
		var a: StaffMember = staff[i]
		for j in range(i + 1, staff.size()):
			var b: StaffMember = staff[j]
			var change := 0.0
			if a.is_working() and b.is_working() and Vector2(a.mover.last_cell).distance_to(Vector2(b.mover.last_cell)) <= near:
				change += float(rel.get("trabajando_juntos", 0.05))
			change += a.trait_sum("afinidad") + b.trait_sum("afinidad")
			if (a.personal.get("escaqueo", false) and b.is_working()) or (b.personal.get("escaqueo", false) and a.is_working()):
				change += float(rel.get("escaqueo_ajeno", -0.08))
			if change != 0.0:
				relations.change(a.id, b.id, change * step)
			_maybe_fight(a, b, step)
	# Los momentos de equipo duran 5 minutos: basta con renovarlos cada 4.
	if sim.minutes < _team_moments_at:
		return
	_team_moments_at = sim.minutes + 4.0
	var friends := float(rel.get("amigos", 35))
	var foes := float(rel.get("roces", -35))
	for s in staff:
		var best := relations.extreme(s, staff)
		if not best.is_empty() and float(best[1]) >= friends:
			add_moment(s, "amigo", best[0].nombre)
		var worst := relations.extreme(s, staff, true)
		if not worst.is_empty() and float(worst[1]) <= foes:
			add_moment(s, "roces", worst[0].nombre)
		for o in staff:
			# Un buen compañero anima a los que coinciden con él en el turno.
			if o != s and o.trait_sum("animo_equipo") > 0.0:
				add_moment(s, "buen_ambiente", o.nombre)
				break


## Dos que no se soportan, libres a la vez, a veces discuten delante de todos.
func _maybe_fight(a: StaffMember, b: StaffMember, step: float) -> void:
	var rel: Dictionary = cfg.get("relaciones", {})
	if relations.value(a.id, b.id) > float(rel.get("roces", -35)):
		return
	for s in [a, b]:
		if s.is_working() or s.is_resting() or s.talking or not s.personal.is_empty() and s.personal["tipo"] == "discutir":
			return
	var k := StaffRelations.key(a.id, b.id)
	if sim.minutes - float(relations.last_fight.get(k, -1000.0)) < float(rel.get("discusion_cada", 120)):
		return
	var chance := float(rel.get("discusion_por_minuto", 0.01)) * step * a.trait_factor("discusiones") * b.trait_factor("discusiones")
	if rng.randf() >= chance:
		return
	start_fight(a, b)


## Discuten: se paran un momento, se nota (bocadillo y aviso) y les queda mal cuerpo.
func start_fight(a: StaffMember, b: StaffMember) -> void:
	var rel: Dictionary = cfg.get("relaciones", {})
	var minutes := float(rel.get("discusion_minutos", 1.5))
	relations.last_fight[StaffRelations.key(a.id, b.id)] = sim.minutes
	relations.change(a.id, b.id, float(rel.get("discusion_afinidad", -6)))
	for pair in [[a, b], [b, a]]:
		var s: StaffMember = pair[0]
		var o: StaffMember = pair[1]
		if not s.task.is_empty():
			sim._end_waiter_task(s)
		stop_personal(s)
		s.personal = { "tipo": "discutir", "fase": "hacer", "celda": s.mover.last_cell, "tiempo": minutes, "minutos": minutes,
				"texto": "Discutiendo con %s" % o.nombre, "actividad": "discutir", "con": o.id, "invitado": s == b }
		add_moment(s, "discusion", o.nombre)
	# El segundo se planta delante del primero (si está lejos, va hasta él).
	var spot := sim.layout.nearest_free_cell(a.mover.last_cell, b.mover.last_cell, sim.cells_taken_by_others("s%d" % b.id))
	if spot != b.mover.last_cell and StaffAI.distance(spot, a.mover.last_cell) <= 1:
		b.personal["fase"] = "ir"
		b.personal["celda"] = spot
		b.mover.go_to(sim.layout, spot)
	sim.announcement.emit("¡%s y %s están discutiendo!" % [a.nombre, b.nombre], a.mover.last_cell)


# --- Cómo se ve -------------------------------------------------------------------------------

## Gesto y bocadillo de cada uno. Los bocadillos, como mucho `bocadillos_max` a la vez (los más
## importantes), para no llenar la pantalla.
func _update_looks() -> void:
	var candidates := []
	for s in sim.staff:
		s.activity = _activity_for(s)
		var b := _bubble_for(s)
		s.bubble = ""
		if StaffAI.debug_show:
			s.bubble = _debug_bubble(s)
		elif b[0] != "":
			candidates.append([b[1], s, b[0]])
	candidates.sort_custom(func(x, y): return x[0] > y[0])
	for i in mini(candidates.size(), int(cfg.get("bocadillos_max", 3))):
		candidates[i][1].bubble = candidates[i][2]


func _activity_for(s: StaffMember) -> String:
	var p := s.personal
	if not p.is_empty() and p.get("fase", "") == "hacer" and s.mover.arrived():
		return p.get("actividad", "")
	if s.puesto == StaffMember.ROLE_COOK and not s.kitchen_step.is_empty() and s.mover.arrived():
		return s.kitchen_step.get("actividad", "")
	if s.task.is_empty() and p.is_empty() and s.mover.arrived():
		if s.needs.value("energia") < 30.0:
			return "bostezar"
		var rest: Dictionary = {}
		for m in s.moments.items:
			if m["id"] == "descanso":
				rest = m
		if not rest.is_empty() and sim.minutes - float(rest["cuando"]) < 1.0:
			return "estirarse"
	return ""


## [bocadillo, importancia] de un empleado.
func _bubble_for(s: StaffMember) -> Array:
	var p := s.personal
	match p.get("tipo", ""):
		"discutir":
			return ["!", 5]
		"descanso":
			if p.get("fase", "") == "hacer":
				return ["café", 3]
		"comer":
			if p.get("fase", "") == "hacer":
				return ["cubiertos", 2]
		"charlar":
			if relations.value(s.id, int(p.get("con", -1))) >= float(cfg.get("relaciones", {}).get("amigos", 35)) and not p.get("invitado", false):
				return ["corazon", 2]
	if s.needs.value("energia") < 20.0:
		return ["Zzz", 4]
	if s.kitchen_step.get("prisa", false):
		return ["reloj", 3]
	return ["", 0]


func _debug_bubble(s: StaffMember) -> String:
	if s.last_options.is_empty():
		return ""
	return String(s.last_options[0]["id"])


## Para el menú de pruebas: qué hace cada uno y sus tres mejores opciones con su puntuación.
func decision_lines() -> Array[String]:
	var lines: Array[String] = []
	for s in sim.staff:
		var opts := []
		for o in s.last_options:
			opts.append("%s %.1f" % [o["id"], float(o["puntos"])])
		lines.append("%s (%s): %s · %s · energía %d, moral %d" % [s.nombre, s.rol, s.describe_task(),
				" / ".join(opts) if not opts.is_empty() else "sin decidir", roundi(s.needs.value("energia")), roundi(s.moral)])
	return lines


# --- Guardar y cargar -------------------------------------------------------------------------

## Lo que dura de un empleado: rasgos, necesidades y momentos.
static func serialize_member(s: StaffMember) -> Dictionary:
	return { "rasgos": s.trait_ids(), "necesidades": s.needs.serialize(), "momentos": s.moments.serialize() }


## Lo recupera (de una partida antigua sin estos datos: rasgos con su semilla fija y
## necesidades al empezar).
func restore_member(s: StaffMember, d: Dictionary) -> void:
	setup_member(s, d.get("rasgos", null))
	if d.has("necesidades"):
		s.needs = Needs.restore(d["necesidades"])
	if d.has("momentos"):
		s.moments = Moodlets.restore(d["momentos"])
	s.refresh_speed()
