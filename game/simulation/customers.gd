class_name Customers
extends RefCounted
## La visita de los clientes en la sala (sacado de restaurant_sim.gd): llegar y decidir si
## entran, esperar mesa (en la calle, en un banco o en la barra), sentarse, pedir por rondas
## (bebidas, comida, postre y café, otra ronda), comer, la sobremesa, pagar y salir; y por
## el camino, el ropero, los baños, el niño que corretea, las quejas y el ruido.
## RestaurantSim conserva los nombres de siempre (_take_order, _serve, _charge...) como
## envoltorios finos, porque los usan el personal, la conversación y las pruebas.
## Lo que piensa cada persona está en CustomerAI; lo que pide, en CustomerOrders.

## Minutos en el ropero y en el baño.
const COAT_TIME := 0.5
## Minutos que intenta llegar al lavabo antes de volverse a la mesa.
const WASH_PATIENCE := 4.0
## Minutos esperando un puesto libre en los baños antes de enfadarse.
const WC_PATIENCE := 8.0
const NONE := Vector2i(-999, -999)

var sim: RestaurantSim
var ai: CustomerAI
var orders: CustomerOrders


func _init(restaurant: RestaurantSim, config: Dictionary = {}, actions: Array = []) -> void:
	sim = restaurant
	ai = CustomerAI.new(restaurant, config, actions)
	orders = CustomerOrders.new(restaurant, ai.cfg.get("dietas", {}))


## Algo concreto que le pasa a un grupo (o a uno de sus miembros): ver CustomerAI.add_moment.
func moment(g: CustomerGroup, id: String, member := -1, scale := 1.0) -> void:
	ai.add_moment(g, id, member, scale)


# --- Cada fotograma -----------------------------------------------------------------------

func update(dt: float) -> void:
	update_queue_positions()
	for g in sim.groups:
		g.state_time += dt
		g.now = sim.minutes
		for m in g.members:
			sim._walk(m, "g%d" % g.id, dt)
		ai.ensure(g)
		match g.state:
			CustomerGroup.State.LLEGANDO:
				if g.all_arrived():
					if not g.door_checked:
						g.door_checked = true
						var reason := ai.decide_enter(g)
						if reason != "":
							walk_away(g, reason)
							continue
					g.set_state(CustomerGroup.State.EN_COLA)
			CustomerGroup.State.EN_COLA:
				update_bar(g, dt)  # Esperan mesa (en la calle o sentados en la barra).
			CustomerGroup.State.YENDO_A_MESA:
				update_coat(g, dt)
				if g.all_arrived() and g.coat_state == "":
					g.set_state(CustomerGroup.State.ESPERANDO_PEDIR)
					bother_neighbors_if_noisy(g)
			CustomerGroup.State.ESPERANDO_PEDIR:
				_maybe_skip_round(g)
			CustomerGroup.State.ESPERANDO_COMIDA:
				if g.ready_since < 0.0 and g.is_food_ready():
					g.ready_since = sim.minutes
			CustomerGroup.State.COMIENDO:
				_update_meal(g, dt)
			CustomerGroup.State.SOBREMESA:
				g.sobremesa_left -= dt
				if g.sobremesa_left <= 0.0:
					if g.wants_another_round:
						g.wants_another_round = false
						g.round = "copas"
						g.sobremesa_left = ai.sobremesa_minutes(g) * 0.5
						_wait_next_round(g)
					else:
						g.set_state(CustomerGroup.State.ESPERANDO_CUENTA)
			CustomerGroup.State.PAGANDO:
				g.pay_left -= dt
				if g.pay_left <= 0.0:
					leave(g)
			CustomerGroup.State.SALIENDO:
				_update_coat_pickup(g, dt)
				if g.all_arrived() and g.coat_state == "":
					g.set_state(CustomerGroup.State.FUERA)
		update_wc(g, dt)
		update_child(g, dt)
		_update_trip(g, dt)
		if g.state != CustomerGroup.State.SALIENDO and g.state != CustomerGroup.State.FUERA:
			ai.update_group(g, dt)
		if g.is_fed_up():
			leave_angry(g, fed_up_reason(g))


## Comen cada uno a su ritmo; cuando acaban todos, deciden qué más quieren.
func _update_meal(g: CustomerGroup, dt: float) -> void:
	if g.minds.is_empty() or not g.minds.any(func(m: CustomerMind): return m.eat_kind != ""):
		g.eat_time_left -= dt  # Grupo sin IA (pruebas antiguas): un tiempo para todos.
	else:
		g.eat_time_left = 0.0
		for mind in g.minds:
			g.eat_time_left = maxf(g.eat_time_left, mind.eat_left)
	if g.eat_time_left <= 0.0:
		for mind in g.minds:
			mind.eat_kind = ""
		after_round(g)


## Qué viene después de una ronda: tras las bebidas, la comida; tras la comida, postre y
## café (si alguien quiere) o la sobremesa; tras el postre, la sobremesa; tras otra ronda,
## vuelven a la sobremesa.
func after_round(g: CustomerGroup) -> void:
	match g.round:
		"bebidas":
			g.round = "comida"
			if g.state == CustomerGroup.State.ESPERANDO_COMIDA and sim.rng.randf() < float(ai.visit("pedir_al_traer_bebidas", 0.8)):
				# Al traer las bebidas, el camarero aprovecha y les toma nota de la comida.
				take_order(g)
			else:
				_wait_next_round(g)
		"comida":
			if not orders.has_mains():
				start_sobremesa(g)
				# Que dé tiempo a beber antes de pedir la cuenta en un bar de copas.
				var pace := float(ai.cfg.get("beber", {}).get("vaso_por_minuto", 0.07))
				for mind in g.minds:
					if pace > 0.0:
						g.sobremesa_left = maxf(g.sobremesa_left, mind.drink_left / pace)
			elif ai.plan_after_meal(g):
				g.round = "postre"
				_wait_next_round(g)
			else:
				start_sobremesa(g)
		"postre":
			start_sobremesa(g)
		_:
			g.set_state(CustomerGroup.State.SOBREMESA)


## Esperan para pedir otra ronda: ya están sentados y con algo en la mesa, así que tienen
## más paciencia que al llegar (si no, cada ronda más sería otra ocasión de enfadarse).
func _wait_next_round(g: CustomerGroup) -> void:
	g.set_state(CustomerGroup.State.ESPERANDO_PEDIR)
	g.patience_bonus = CustomerGroup.PATIENCE[CustomerGroup.State.ESPERANDO_PEDIR] * float(ai.visit("paciencia_otra_ronda", 0.6))


## Si para el postre o la otra ronda nadie viene a tomarles nota, no se van enfadados:
## se les pasan las ganas y piden la cuenta (pero lo notan).
func _maybe_skip_round(g: CustomerGroup) -> void:
	if g.round != "postre" and g.round != "copas":
		return
	if g.waiter != null or g.state_time <= g.patience_limit():
		return
	moment(g, "espera_larga")
	for mind in g.minds:
		mind.wants.erase("postre")
		mind.wants.erase("cafe")
	g.rounds_done.append(g.round)
	g.set_state(CustomerGroup.State.ESPERANDO_CUENTA)


func start_sobremesa(g: CustomerGroup) -> void:
	g.sobremesa_left = ai.sobremesa_minutes(g)
	g.wants_another_round = ai.wants_another_round(g)
	g.set_state(CustomerGroup.State.SOBREMESA)


# --- La puerta y la cola -----------------------------------------------------------------

## Se dan la vuelta sin entrar (mucha cola, sucio, caro): no cuenta en la reputación porque no
## han probado nada, pero lo recuerdan.
func walk_away(g: CustomerGroup, reason: String) -> void:
	g.turned_away = true
	g.leave_reason = reason
	g.satisfaction = float(ai.visit("recuerdo_no_entrar", 40.0))
	sim.day_stats["grupos_perdidos"] += 1
	sim.day_stats["motivos_perdida"][reason] = sim.day_stats["motivos_perdida"].get(reason, 0) + 1
	remember_visit(g, "No llegó a entrar: %s" % reason.to_lower())
	leave(g)


## Los grupos que esperan mesa forman cola en la calle, en orden de llegada.
func update_queue_positions() -> void:
	var index := 0
	var seated_people := 0
	var layout := sim.layout
	for g in sim.groups:
		if g.state != CustomerGroup.State.LLEGANDO and g.state != CustomerGroup.State.EN_COLA:
			continue
		if g.at_bar:
			continue
		# Los primeros que caben en los bancos y sofás de espera esperan sentados (más a gusto).
		seated_people += g.size
		g.waiting_seated = seated_people <= layout.waiting_seats
		var target := layout.queue_cells[mini(index, layout.queue_cells.size() - 1)]
		index += 1
		if g.queue_cell != target:
			g.queue_cell = target
			for m in g.members:
				m.go_to(layout, target)


## Casillas donde hay alguien parado o yendo (para no mandar a dos al mismo sitio).
func reserved_use_cells() -> Dictionary:
	var taken := {}
	for g in sim.groups:
		if g.wc_cell != NONE and g.wc_state != "":
			taken[g.wc_cell] = true
		if g.coat_cell != NONE and g.coat_state in ["yendo", "dejando", "recogiendo", "cogiendo"]:
			taken[g.coat_cell] = true
		for c in g.bar_cells:
			taken[c] = true
		if g.table != null and g.table.counter:
			# Desde que les reciben y también si se levantan para ir al baño.
			for c in g.table.seats:
				taken[c] = true
	return taken


# --- La barra -------------------------------------------------------------------------------

## Esperan mesa: si hay una barra con sitio para todos (y a alguien le apetece), se sientan a
## tomar algo.
func update_bar(g: CustomerGroup, _dt: float) -> void:
	if g.at_bar or g.table != null or sim.has_counter_service():
		return
	# Solo van a la barra si no hay mesa para ellos todavía.
	if g.state_time < 0.5 or sim.free_table_for(g) != null or not sim.bar_open():
		return
	if not g.minds.is_empty() and not g.bar_wish:
		return
	var free: Array[Vector2i] = []
	var reserved := reserved_use_cells()
	var taken := sim.cells_taken_by_others("")
	for c in sim.layout.bar_stools():
		if not reserved.has(c) and not taken.has(c):
			free.append(c)
	if free.size() < g.size:
		return
	var picked: Array[Vector2i] = []
	for i in g.size:
		picked.append(free[i])
	var moved := true
	for i in g.size:
		moved = g.members[i].go_to(sim.layout, picked[i]) and moved
	if not moved:
		return
	g.at_bar = true
	g.bar_cells = picked
	g.queue_cell = NONE


## ¿Están todos los del grupo ya sentados en sus taburetes?
func seated_at_bar(g: CustomerGroup) -> bool:
	if g.bar_cells.size() < g.size:
		return false
	for i in g.size:
		if not g.members[i].arrived() or g.members[i].last_cell != g.bar_cells[i]:
			return false
	return true


## El camarero de la barra sirve las copas: dinero en caja, menos bebidas, más suciedad,
## más paciencia mientras esperan mesa y algo de beber para cada uno.
func serve_bar(g: CustomerGroup) -> void:
	g.bar_paid = true
	if sim.inventory.amount("bebidas") < float(g.size):
		moment(g, "barra_sin_bebida")
		if not sim._warned_no_drinks:
			sim._warned_no_drinks = true
			sim.announcement.emit("¡Se han acabado las bebidas de la barra!", g.bar_cells[0])
		return
	if not sim.dishware.deliver(g, true):
		g.bar_paid = false
		return
	sim.inventory.stock["bebidas"] = sim.inventory.amount("bebidas") - float(g.size)
	sim.finances.earn("barra", RestaurantSim.BAR_DRINK_PRICE * g.size * sim.price_level)
	sim.bar_dirty += g.size
	g.patience_bonus += CustomerGroup.PATIENCE[CustomerGroup.State.EN_COLA] * 0.8
	moment(g, "copa_barra")
	for mind in g.minds:
		mind.drink_left = maxf(mind.drink_left, float(ai.cfg.get("beber", {}).get("copa_barra", 0.6)))


# --- Sentarse y el ropero ---------------------------------------------------------------------

## Lleva al grupo a su mesa (ya reservada en g.table). Si traen abrigo (según el tiempo) y
## hay ropero, quien lidera el grupo pasa antes a dejarlos.
func seat(g: CustomerGroup) -> void:
	if g.at_bar:
		sim.dishware.leave_bar(g)
	ai.ensure(g)
	if g.birthday:
		sim.announcement.emit("¡Hay un cumpleaños en la barra!" if g.table.counter else "¡Hay un cumpleaños en una mesa!", g.table.cell)
	g.at_bar = false
	g.waiting_seated = false
	g.bar_cells.clear()
	g.comfort = g.table.comfort
	for i in g.members.size():
		g.members[i].go_to(sim.layout, g.table.seats[i])
	var coat_spots := sim.layout.working_use_cells("ropero")
	if g.has_coats and not coat_spots.is_empty():
		var spot := coat_spots[sim.rng.randi() % coat_spots.size()]
		if g.members[0].go_to(sim.layout, spot):
			g.coat_state = "yendo"
			g.coat_cell = spot
	g.round = ai.first_round(g) if orders.has_mains() else "comida"
	g.set_state(CustomerGroup.State.YENDO_A_MESA)


## Quien deja los abrigos: va al ropero, tarda un momento y se une al grupo en la mesa.
func update_coat(g: CustomerGroup, dt: float) -> void:
	var leader := g.members[0]
	match g.coat_state:
		"yendo":
			if leader.arrived() and leader.last_cell == g.coat_cell:
				g.coat_state = "dejando"
				g.coat_timer = COAT_TIME
		"dejando":
			g.coat_timer -= dt
			if g.coat_timer <= 0.0:
				leader.go_to(sim.layout, g.table.seats[0])
				g.coat_state = "volviendo"
		"volviendo":
			if leader.arrived() and leader.last_cell == g.table.seats[0]:
				g.coat_state = ""
				g.coat_left = true
				moment(g, "abrigo")


## Al irse, quien dejó los abrigos pasa a recogerlos antes de salir.
func _update_coat_pickup(g: CustomerGroup, dt: float) -> void:
	var leader := g.members[0]
	match g.coat_state:
		"recogiendo":
			if leader.arrived() and leader.last_cell == g.coat_cell:
				g.coat_state = "cogiendo"
				g.coat_timer = COAT_TIME
		"cogiendo":
			g.coat_timer -= dt
			if g.coat_timer <= 0.0:
				g.coat_state = ""
				g.coat_left = false
				leader.go_to(sim.layout, sim.layout.spawn_cell)


# --- Baños ----------------------------------------------------------------------------------

## Alguien tiene que ir al baño (lo decide su vejiga): se pone en marcha el viaje.
func request_wc(g: CustomerGroup, member: int) -> void:
	if g.wc_state != "" or member >= g.members.size():
		return
	g.wc_need = true
	g.wc_member = member
	g.wc_done = false
	g.wc_wait = 0.0


## Uno del grupo va al baño: va a un puesto libre, tarda un rato y vuelve. Si los puestos
## están ocupados espera (y se impacienta); sin baños utilizables se queja, y eso cuenta en
## la valoración. Cada uso ensucia los baños; si están sucios, se nota.
func update_wc(g: CustomerGroup, dt: float) -> void:
	if g.table == null or g.wc_member >= g.members.size() or g.wc_member >= g.table.seats.size():
		return
	var member := g.members[g.wc_member]
	var seat: Vector2i = g.table.seats[g.wc_member]
	match g.wc_state:
		"":
			if not g.wc_need or g.wc_done or g.coat_state != "" or not g.at_table() or g.state == CustomerGroup.State.PAGANDO:
				return
			if not member.arrived() or member.last_cell != seat:
				return
			var who := Bathrooms.public_for(g, g.wc_member)
			var rooms := sim.usable_bathrooms().filter(func(r): return Bathrooms.admits(Bathrooms.public_of(sim.layout, r), who))
			if rooms.is_empty():
				g.wc_done = true
				g.wc_need = false
				_relieve(g, g.wc_member, 40.0)
				if g.wc_denied:
					return
				g.wc_denied = true
				moment(g, "sin_bano")
				sim.day_stats["sin_banos"] += 1
				sim.announcement.emit(_no_bathroom_text(who), seat)
				return
			var taken := sim.cells_taken_by_others("")
			var options: Array = []
			for room in rooms:
				for s in Bathrooms.free_stalls(sim.layout, room, who, _stalls_in_use(room["id"])):
					if not taken.has(s["celda"]):
						options.append([s["celda"], room, s["tipo"]])
			if options.is_empty():
				# Todos los puestos ocupados: esperan su turno, pero no eternamente.
				g.wc_wait += dt
				if g.wc_wait > WC_PATIENCE and not g.marks.has("cola_bano"):
					g.wc_denied = true
					moment(g, "cola_bano")
					sim.announcement.emit("Hay cola para el baño", seat)
				return
			var urinals := options.filter(func(o): return o[2] == "urinario")
			if not urinals.is_empty() and sim.rng.randf() < float(_wc_cfg()["prefiere_urinario"]):
				options = urinals
			var pick: Array = options[sim.rng.randi() % options.size()]
			if member.go_to(sim.layout, pick[0]):
				g.wc_state = "yendo"
				g.wc_cell = pick[0]
				g.wc_stall = pick[0]
				g.wc_room = pick[1]["id"]
				g.wc_kind = pick[2]
				# Unos baños con varios puestos para mujeres y hombres a la vez incomodan un poco.
				if Bathrooms.public_of(sim.layout, pick[1]) == Bathrooms.EVERYONE \
						and Bathrooms.capacity(sim.layout, pick[1]) > 1 and not g.marks.has("bano_mixto"):
					moment(g, "bano_mixto", g.wc_member)
		"yendo":
			if member.arrived() and member.last_cell == g.wc_cell:
				g.wc_state = "dentro"
				g.wc_timer = _wc_time("urinario" if g.wc_kind == "urinario" else "cabina")
		"dentro":
			g.wc_timer -= dt
			if g.wc_timer <= 0.0:
				_go_wash(g, member, seat)
				var before: int = sim.wc_dirt.get(g.wc_room, 0)
				sim.wc_dirt[g.wc_room] = before + 1
				if before + 1 == RestaurantSim.WC_CLEAN_AT or before + 1 == RestaurantSim.WC_MAX_DIRT:
					sim.rooms_changed.emit()
				_relieve(g, g.wc_member, 100.0)
				if before >= RestaurantSim.WC_CLEAN_AT:
					moment(g, "bano_sucio", g.wc_member)
				elif g.wc_wait <= 0.0:
					moment(g, "bano_ok", g.wc_member)
		"al_lavabo":
			g.wc_timer -= dt
			if member.arrived() and member.last_cell == g.wc_cell:
				g.wc_state = "lavando"
				g.wc_timer = _wc_time("lavarse")
			elif g.wc_timer <= 0.0:
				# No le dejan llegar al lavabo: se vuelve a la mesa.
				_leave_wc(g, member, seat)
		"lavando":
			g.wc_timer -= dt
			if g.wc_timer <= 0.0:
				_leave_wc(g, member, seat)
		"volviendo":
			if member.arrived() and member.last_cell == seat:
				g.wc_state = ""
				g.wc_need = false
				g.wc_done = true
				g.wc_wait = 0.0
				g.wc_cell = NONE


## Números de los baños (clientes_ia.json, "banos").
func _wc_cfg() -> Dictionary:
	return ai.cfg["banos"]


func _wc_time(kind: String) -> float:
	var span: Array = _wc_cfg()[kind]
	return sim.rng.randf_range(float(span[0]), float(span[1]))


## Puestos de esta habitación que alguien usa o va a usar (y quien se está lavando las manos,
## que sigue dentro aunque ya haya dejado el suyo).
func _stalls_in_use(room_id: int) -> Array:
	var out := []
	for g in sim.groups:
		if g.wc_room == room_id and g.wc_state in ["yendo", "dentro", "al_lavabo", "lavando"]:
			out.append(g.wc_stall if g.wc_state in ["yendo", "dentro"] else g.wc_cell)
	return out


## Al salir, se lava las manos si hay un lavabo libre; si no, vuelve a la mesa.
func _go_wash(g: CustomerGroup, member: Mover, seat: Vector2i) -> void:
	var reserved := reserved_use_cells()
	reserved.erase(g.wc_cell)
	var taken := sim.cells_taken_by_others("")
	for room in sim.layout.rooms_of("aseos"):
		if room["id"] != g.wc_room:
			continue
		for c in Bathrooms.basins(sim.layout, room):
			if not reserved.has(c) and not taken.has(c) and member.go_to(sim.layout, c):
				g.wc_state = "al_lavabo"
				g.wc_cell = c
				g.wc_timer = WASH_PATIENCE
				return
	_leave_wc(g, member, seat)


func _leave_wc(g: CustomerGroup, member: Mover, seat: Vector2i) -> void:
	member.go_to(sim.layout, seat)
	g.wc_state = "volviendo"


func _no_bathroom_text(who: String) -> String:
	var rooms := sim.layout.rooms_of("aseos")
	if rooms.is_empty():
		return "Alguien pregunta por los baños… ¡y no hay!"
	if rooms.any(func(r): return Bathrooms.admits(Bathrooms.public_of(sim.layout, r), who)):
		return "Los baños están fuera de servicio"
	return "No hay baños de %s: alguien se queda sin ir" % who


func _relieve(g: CustomerGroup, member: int, value: float) -> void:
	var mind := g.mind_of(member)
	if mind != null and mind.needs.has("vejiga"):
		mind.needs.set_value("vejiga", maxf(mind.needs.value("vejiga"), value))


# --- Salir un momento (a llamar, a fumar) ---------------------------------------------------

func start_trip(g: CustomerGroup, member: int, minutes: float) -> void:
	if g.trip_state != "" or g.table == null or member >= g.members.size():
		return
	if g.members[member].go_to(sim.layout, sim.layout.spawn_cell):
		g.trip_member = member
		g.trip_state = "yendo"
		g.trip_cell = sim.layout.spawn_cell
		g.trip_timer = minutes


func _update_trip(g: CustomerGroup, dt: float) -> void:
	if g.trip_state == "" or g.trip_member >= g.members.size():
		return
	var who := g.members[g.trip_member]
	if g.table == null:
		g.trip_state = ""
		return
	var seat := g.table.seats[g.trip_member]
	match g.trip_state:
		"yendo":
			if who.arrived():
				g.trip_state = "fuera"
		"fuera":
			g.trip_timer -= dt
			if g.trip_timer <= 0.0:
				who.go_to(sim.layout, seat)
				g.trip_state = "volviendo"
		"volviendo":
			if who.arrived() and who.last_cell == seat:
				g.trip_state = ""
				g.trip_member = -1


# --- Niños, quejas y ruido -----------------------------------------------------------------

## Un niño que se aburre se levanta a corretear y luego vuelve (lo pide su IA; un grupo sin
## IA, como en las pruebas antiguas, se aburre al azar esperando la comida).
func update_child(g: CustomerGroup, dt: float) -> void:
	if g.child_member < 0 or g.table == null or g.child_member >= g.members.size():
		return
	var kid := g.members[g.child_member]
	var seat := g.table.seats[g.child_member]
	var waiting := g.state in [CustomerGroup.State.ESPERANDO_PEDIR, CustomerGroup.State.ESPERANDO_COMIDA, CustomerGroup.State.SOBREMESA]
	match g.child_state:
		"":
			if not waiting or not kid.arrived() or kid.last_cell != seat:
				return
			var go := g.child_wants_play
			if g.minds.is_empty():
				g.child_timer += dt
				go = g.state == CustomerGroup.State.ESPERANDO_COMIDA and g.child_timer > 6.0 and sim.rng.randf() < dt * 0.15
			if go:
				g.child_wants_play = false
				var spot := random_free_cell_near(g.table.cell, 3)
				if spot != NONE:
					kid.go_to(sim.layout, spot)
					g.child_state = "jugando"
					g.child_timer = 0.0
		"jugando":
			g.child_timer += dt
			if not waiting or (kid.arrived() and g.child_timer > 2.5):
				kid.go_to(sim.layout, seat)
				g.child_state = "volviendo"
		"volviendo":
			if kid.arrived() and kid.last_cell == seat:
				g.child_state = ""
				g.child_timer = 0.0


func random_free_cell_near(center: Vector2i, radius: int) -> Vector2i:
	var options: Array[Vector2i] = []
	var taken := sim.cells_taken_by_others("")
	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			var c := center + Vector2i(dx, dy)
			if not taken.has(c) and not sim.stains.has(c) and sim.layout.reachable_floor(c):
				options.append(c)
	return options[sim.rng.randi() % options.size()] if not options.is_empty() else NONE


## Un grupo muy enfadado se queja en voz alta y molesta a las mesas de al lado.
func maybe_complain(g: CustomerGroup) -> void:
	if g.complained or g.table == null or not CustomerGroup.PATIENCE.has(g.state):
		return
	# Se quejan cuando la espera pasa de vez y media su paciencia (poco antes de irse).
	if g.state_time < 1.5 * g.patience_limit() and g.mood() > 0.3:
		return
	g.complained = true
	# La gente educada casi nunca monta un numerito.
	if sim.rng.randf() > g.factor("quejas"):
		return
	g.shout_until = sim.minutes + 4.0
	bother_neighbors(g, "queja_otra_mesa", 3.5)


## Un grupo ruidoso molesta un poco a las mesas de al lado mientras está sentado.
func bother_neighbors_if_noisy(g: CustomerGroup) -> void:
	if g.has_trait("ruidoso"):
		bother_neighbors(g, "ruido_mesa", 3.0)


## Las mesas a menos de `radius` casillas viven un momento malo (ruido, gritos, llantos).
func bother_neighbors(g: CustomerGroup, moment_id: String, radius: float) -> void:
	if g.table == null:
		return
	for other in sim.groups:
		if other != g and other.table != null and Vector2(other.table.cell).distance_to(Vector2(g.table.cell)) <= radius:
			moment(other, moment_id)


# --- Pedir, servir, comer --------------------------------------------------------------------

## En la ronda principal quieren comer o tomar algo. Si no queda nada que puedan
## pedir, se marchan. Las rondas de postre y de copas son opcionales.
func take_order(g: CustomerGroup) -> void:
	sim.dishware.next_round(g)
	ai.ensure(g)
	g.dishes.clear()
	g.items.clear()
	g.dishes_ready = 0
	g.poured = 0
	g.food_quality_sum = 0.0
	g.ready_since = -1.0
	var list := orders.order_round(g)
	if g.round == "bebidas" and list.is_empty():
		# Nadie quiere beber (o no hay bebidas): piden directamente la comida.
		g.round = "comida"
		list = orders.order_round(g)
	var unmet := g.round == "comida" and orders.note_unmet(g)
	if g.round == "comida" and list.is_empty():
		# La carta puede haber cambiado después de servir la primera ronda.
		if g.served_any and (unmet or not orders.has_mains()):
			start_sobremesa(g)
			return
		leave_angry(g, "La carta no se adaptaba a su dieta" if unmet else "No quedaba comida")
		return
	if list.is_empty():
		if g.round == "postre":
			moment(g, "sin_postre")
		g.rounds_done.append(g.round)
		after_round(g)
		return
	var longest_prep := 0.0
	var treated := g.talked.has("invitar") and g.round == "postre"
	for it in list:
		var recipe_id: String = it["receta"]
		var recipe: Dictionary = sim.recipes[recipe_id]
		var price := float(sim.menu[recipe_id])
		g.dishes.append(recipe_id)
		g.items.append(it)
		# El postre al que invita el gestor no se cobra.
		if treated and orders.category(recipe_id) == "postre":
			price = 0.0
		else:
			g.bill += price
			g.fair_bill += float(recipe["precio_sugerido"]) * sim.price_level
		var who := g.mind_of(int(it["quien"]))
		if who != null:
			who.spent += price
		else:
			for mind in g.minds:
				mind.spent += price / g.minds.size()
		if orders.direct(recipe_id) or orders.from_display(it):
			# La ración de la vitrina se descontó de su tanda al reservarla.
			# Conserva la calidad de quien la cocinó y sale sin esperar al fuego.
			g.dishes_ready += 1
			if orders.poured(recipe_id):
				g.poured += 1
			elif it.has("calidad"):
				g.food_quality_sum += float(it["calidad"])
			else:
				g.food_quality_sum += clampf(_service(g) + float(it.get("genero", 0.0)), 0.0, 100.0)
			sim.day_stats["platos"][recipe_id] = sim.day_stats["platos"].get(recipe_id, 0) + 1
			continue
		var ticket: Dictionary = it.duplicate()
		it.erase("reserva")  # Solo la cola de cocina puede devolverla.
		ticket.erase("quien")
		ticket["grupo"] = g
		longest_prep = maxf(longest_prep, sim.prepared.base_minutes(ticket))
		sim.kitchen_queue.append(ticket)
	g.food_patience_extra = longest_prep
	g.set_state(CustomerGroup.State.ESPERANDO_COMIDA)


## Elige un plato principal de la carta (ver CustomerOrders.choose).
func choose_dish(who: Neighbor = null) -> String:
	return orders.choose("principal", who)


## Llega a la mesa lo de esta ronda: cada uno recibe lo suyo, empieza a comer o a beber a su
## ritmo y vive el momento (plato buenísimo, flojo, frío si se quedó esperando en el pase).
func serve(g: CustomerGroup) -> void:
	if not sim.dishware.deliver(g):
		return
	if g.waiter != null:
		ServiceLog.served(sim, g.waiter, g)
	ai.ensure(g)
	sim.kitchen.clear_pass(g)
	var now := sim.minutes
	var v := ai.cfg.get("visita", {}) as Dictionary
	var c := ai.cfg.get("comer", {}) as Dictionary
	if g.items.is_empty():
		# Grupos sin IA (pruebas antiguas): cada plato es de un miembro, por orden.
		for i in g.dishes.size():
			g.items.append({ "receta": g.dishes[i], "quien": i % maxi(1, g.size) })
	var cold := g.ready_since >= 0.0 and now - g.ready_since > float(v.get("plato_frio_tras", 5.0)) * sim.layout.pass_warmth
	var quality := g.food_quality_sum / maxf(1.0, float(g.dishes_ready - g.poured))
	var shared := 0
	var has_food := false
	for it in g.items:
		var recipe_id: String = it["receta"]
		sim.forecast.served(recipe_id)
		var cat := orders.category(recipe_id)
		var recipe: Dictionary = sim.recipes[recipe_id]
		var mind := g.mind_of(int(it["quien"]))
		var cooled := cold and cat != "postre" and not orders.direct(recipe_id)
		if cat in CustomerOrders.FOOD:
			has_food = true
			var q := quality - (float(v.get("plato_frio_calidad", 10.0)) if cooled else 0.0)
			g.meal_quality_sum += q
			g.meal_quality_count += 1
		if cat == "entrante" and mind == null:
			shared += 1
			continue
		if mind == null:
			continue
		mind.served_at = now
		match cat:
			"bebida":
				mind.drink_left = 1.0
			"cafe":
				_start_eating(g, mind, float(recipe.get("minutos_comer", 5.0)), 0.0, "cafe")
			_:
				var minutes := float(recipe.get("minutos_comer", c.get("minutos_por_defecto", 18.0)))
				_start_eating(g, mind, minutes, float(c.get("hambre", {}).get(cat, 0.0)), "plato")
				_food_moment(g, mind, quality, cooled)
	if shared > 0:
		# Lo de compartir alarga un poco la comida de todos y les quita algo de hambre.
		var starter_hunger := float(c.get("hambre", {}).get("entrante", 12.0))
		for mind in g.minds:
			_start_eating(g, mind, float(c.get("minutos_entrante", 4.0)) * shared, starter_hunger * shared, "plato")
	g.served_any = true
	g.rounds_done.append(g.round)
	g.eat_time_left = 0.0
	for mind in g.minds:
		g.eat_time_left = maxf(g.eat_time_left, mind.eat_left)
	if g.minds.is_empty():
		g.eat_time_left = (sim.rng.randf_range(20.0, 35.0) + 2.0 * g.size) * g.factor("estancia")
	if has_food or g.eat_time_left > 0.0:
		g.set_state(CustomerGroup.State.COMIENDO)
	else:
		after_round(g)


## Empieza (o alarga) lo que tiene en el plato: el ritmo depende del plato, de cómo sea (los
## que se alargan en la mesa comen más despacio) y del hambre que traiga.
func _start_eating(g: CustomerGroup, mind: CustomerMind, minutes: float, hunger: float, kind: String) -> void:
	var c := ai.cfg.get("comer", {}) as Dictionary
	var spread: Array = c.get("variacion", [0.8, 1.2])
	var pace := sim.rng.randf_range(float(spread[0]), float(spread[1]))
	pace *= mind.who.factor("estancia") if mind.who != null else g.factor("estancia")
	if mind.needs.has("hambre"):
		pace *= 0.9 + 0.2 * mind.needs.value("hambre") / 100.0
	var total := minutes * pace
	mind.eat_left += total
	mind.eat_rate = hunger / maxf(0.1, mind.eat_left)
	if mind.eat_kind != "plato":
		mind.eat_kind = kind


## Lo bueno o malo que le parece su plato, según lo exigente que es.
func _food_moment(g: CustomerGroup, mind: CustomerMind, quality: float, cold: bool) -> void:
	var v := ai.cfg.get("visita", {}) as Dictionary
	var picky := (mind.who.factor("exigencia") if mind.who != null else 1.0) - 1.0
	var felt := quality - picky * 30.0
	if felt >= float(v.get("plato_bueno", 80.0)):
		moment(g, "plato_buenisimo", mind.member)
	elif felt <= float(v.get("plato_flojo", 45.0)):
		moment(g, "plato_flojo", mind.member)
	if cold:
		moment(g, "plato_frio", mind.member)


# --- Pagar y salir ---------------------------------------------------------------------------

## Cobran: la valoración sale de la fórmula del GDD 5.7 más lo que les ha marcado la visita
## (momentos); luego se reparten la cuenta (si son varios y la dividen, tarda más) y se van.
func charge(g: CustomerGroup) -> void:
	g.set_state(CustomerGroup.State.PAGANDO)
	var service := _service(g)
	var parts := satisfaction_parts(g, service)
	g.satisfaction = Satisfaction.score(parts)
	# Lo que han vivido (el gestor, los baños, el ruido...) y lo que haya hecho el gestor sin
	# momento concreto.
	g.satisfaction = clampf(g.satisfaction + ai.moments_bonus(g) + g.mood_bonus * CustomerGroup.MOMENT_SCALE, 0.0, 100.0)
	if g.is_critic:
		# La reseña de un crítico pesa como la de muchos clientes.
		sim.reputation = clampf(sim.reputation + (g.satisfaction / 100.0 - sim.reputation) * 0.3, 0.0, 1.0)
		sim.announcement.emit("¡Era un crítico gastronómico! Su reseña: %.1f/5" % (1.0 + g.satisfaction / 25.0), g.members[0].last_cell)
	# Las propinas son del personal, no entran en la caja del restaurante.
	var tip := g.bill * maxf(0.0, (g.satisfaction - 70.0) / 300.0) * g.factor("propina")
	sim.finances.earn("ventas", g.bill)
	sim.service_event.emit("cobro", g.members[0].last_cell if not g.members.is_empty() else sim.layout.spawn_cell)
	sim.day_stats["propinas_personal"] += tip
	sim.day_stats["grupos_servidos"] += 1
	sim.day_stats["clientes_servidos"] += g.size
	sim.day_stats["satisfaccion_total"] += g.satisfaction
	sim._update_reputation(g.satisfaction)
	remember_visit(g, visit_note(g, parts))
	var v := ai.cfg.get("visita", {}) as Dictionary
	var span: Array = v.get("pagar_min", [0.3, 0.6])
	if g.size >= 3 and g.child_member < 0 and sim.rng.randf() < float(v.get("dividir_cuenta_prob", 0.5)):
		span = v.get("dividir_cuenta_min", [1.5, 3.0])
	g.pay_left = sim.rng.randf_range(float(span[0]), float(span[1]))


func _service(g: CustomerGroup) -> float:
	if g.service_scores.is_empty():
		return 50.0
	var total := 0.0
	for s in g.service_scores:
		total += s
	return total / g.service_scores.size()


func fed_up_reason(g: CustomerGroup) -> String:
	match g.state:
		CustomerGroup.State.EN_COLA: return "No había sitio" if sim.has_counter_service() else "No había mesa"
		CustomerGroup.State.ESPERANDO_PEDIR: return "Nadie les tomó nota"
		CustomerGroup.State.ESPERANDO_COMIDA: return "La comida tardó demasiado"
		CustomerGroup.State.ESPERANDO_CUENTA: return "Se fueron sin pagar"
	return "Se cansaron de esperar"


## Se van enfadados: la valoración sale de cómo estaban de verdad (lo que llevaban de visita,
## con la espera por los suelos), muy rebajada y con un tope.
func leave_angry(g: CustomerGroup, reason: String) -> void:
	var v := ai.cfg.get("visita", {}) as Dictionary
	g.left_angry = true
	g.leave_reason = reason
	if g.state in CustomerGroup.PATIENCE:
		g.set_state(g.state)  # Lo que han esperado de más cuenta en la valoración.
	var parts := satisfaction_parts(g, _service(g))
	if g.meal_quality_count == 0 and g.dishes_ready == 0:
		parts["comida"] = 0.0  # Se van sin comer.
	var felt := Satisfaction.score(parts) * float(v.get("enfadado_factor", 0.4)) + ai.moments_bonus(g)
	g.satisfaction = clampf(felt, float(v.get("enfadado_min", 3.0)), float(v.get("enfadado_max", 25.0)))
	sim.day_stats["grupos_perdidos"] += 1
	sim.day_stats["motivos_perdida"][reason] = sim.day_stats["motivos_perdida"].get(reason, 0) + 1
	sim._update_reputation(g.satisfaction)
	remember_visit(g, "Se fue sin comer: %s" % reason.to_lower() if g.meal_quality_count == 0 else "Se fue enfadado: %s" % reason.to_lower())
	leave(g)


func leave(g: CustomerGroup) -> void:
	sim.dishware.leave(g)
	if g.table != null:
		# Si han llegado a tomar algo, dejan la mesa con platos sucios (y a veces alguna mancha).
		if not g.dishes.is_empty() or g.served_any:
			if g.table.counter:
				sim.bar_dirty += g.size
			else:
				g.table.dirty = true
			if sim.rng.randf() < 0.25:
				sim._add_stain_near(g.table.cell)
		g.table.group = null
		g.table = null
	for t in sim.kitchen_queue:
		if t["grupo"] != g or t.get("empezado", false):
			continue
		if t.get("hecho", false):
			sim.prepared.add(t["receta"], 1, float(t["calidad"]), int(t["dia"]))
		else:
			sim.pantry.release(t)
	sim.kitchen_queue = sim.kitchen_queue.filter(func(t: Dictionary): return t["grupo"] != g)
	g.wc_state = ""
	g.trip_state = ""
	g.at_bar = false
	g.bar_cells.clear()
	g.set_state(CustomerGroup.State.SALIENDO)
	for m in g.members:
		m.go_to(sim.layout, sim.layout.spawn_cell)
	g.coat_state = ""
	if g.coat_left and g.coat_cell != NONE and g.members[0].go_to(sim.layout, g.coat_cell):
		g.coat_state = "recogiendo"
	for mind in g.minds:
		mind.activity = ""
		mind.gesture = ""
		mind.icon = ""
		mind.eat_left = 0.0
	sim.group_left.emit(g)


# --- Valoración y recuerdo ---------------------------------------------------------------------

## Cómo valora cada parte de la visita este grupo: lo exigente que es con la comida, lo
## que le importa el ambiente o la limpieza y lo que mira el precio dependen de quiénes son.
## La comida es la media de lo que han comido en toda la visita (sin bebidas ni cafés).
func satisfaction_parts(g: CustomerGroup, service: float) -> Dictionary:
	var food := g.food_quality_sum / maxi(1, g.dishes.size() - g.poured)
	if g.meal_quality_count > 0:
		food = g.meal_quality_sum / g.meal_quality_count
	elif g.served_any and g.poured == g.dishes.size():
		food = service  # Si solo han tomado algo, valoran cómo se lo han servido.
	return {
		"comida": food - (g.factor("exigencia") - 1.0) * 30.0,
		"tiempo": clampf(100.0 - g.wait_penalty * 50.0, 0.0, 100.0),
		"trato": service,
		"ambiente": ambience_score(g),
		"limpieza": 100.0 - (100.0 - sim.cleanliness()) * g.factor("limpieza"),
		"calidad_precio": Satisfaction.value_for_money(g.bill, g.fair_bill, g.factor("sensibilidad_precio")),
	}


## Calidad media de lo que han comido hasta ahora (0-100), o -1 si aún nada.
func meal_quality(g: CustomerGroup) -> float:
	if g.meal_quality_count > 0:
		return g.meal_quality_sum / g.meal_quality_count
	var cooked := g.dishes_ready - g.poured
	return g.food_quality_sum / float(cooked) if cooked > 0 else -1.0


## Cómo valora el grupo el sitio donde se ha sentado: el ambiente de su mesa (70 %) y lo
## cómodas que son las sillas (30 %), más o menos según lo que le importe y si le gusta el
## estilo que domina alrededor.
func ambience_score(g: CustomerGroup) -> float:
	var amb := sim.layout.ambiente
	var comfort := g.comfort
	var style := ""
	if g.table != null:
		amb = g.table.ambience
		comfort = g.table.comfort
		style = g.table.style
	var place := 0.7 * amb + 0.3 * comfort
	if g.exposure_time > 0.0:
		place -= g.exposure_loss / g.exposure_time
	var weight := g.factor("valor_ambiente") * style_affinity(g, style)
	return clampf(50.0 + (place - 50.0) * weight, 0.0, 100.0)


## ×1,15 si al grupo le gusta la colección, ×0,9 si no (media de sus miembros).
func style_affinity(g: CustomerGroup, style: String) -> float:
	var col: Dictionary = sim.layout.collections.get(style, {})
	if col.is_empty():
		return 1.0
	var total := 0.0
	var count := 0
	for p in g.people:
		if p == null:
			continue
		var id: String = p.profile.get("id", "")
		total += 1.15 if col.get("gusta", []).has(id) else (0.9 if col.get("disgusta", []).has(id) else 1.0)
		count += 1
	return total / count if count > 0 else 1.0


## Lo que se lleva en la memoria: el momento más fuerte de la visita (el peor si les fue mal,
## el mejor si les fue bien). Sin momentos, lo mejor o lo peor de la fórmula.
func visit_note(g: CustomerGroup, parts: Dictionary) -> String:
	var wanted := 0
	if g.satisfaction < 55.0:
		wanted = -1
	elif g.satisfaction >= 75.0:
		wanted = 1
	var best := {}
	for m in ai.all_moments(g):
		if wanted != 0 and signf(m["valor"]) != float(wanted):
			continue
		if best.is_empty() or absf(m["valor"]) > absf(best["valor"]):
			best = m
	if not best.is_empty() and absf(best["valor"]) >= 2.0:
		return ai.memory_of(best)
	return _parts_note(g, parts)


func _parts_note(g: CustomerGroup, parts: Dictionary) -> String:
	const PHRASES := {
		"comida": ["La comida estaba floja", "La comida, buenísima"],
		"tiempo": ["Esperó demasiado", "Le atendieron rápido"],
		"trato": ["El servicio fue frío", "Le trataron de maravilla"],
		"ambiente": ["El local no tenía ambiente", "Le encantó el ambiente"],
		"limpieza": ["El local estaba sucio", "Todo estaba muy limpio"],
		"calidad_precio": ["Le pareció caro", "Muy buen precio"],
	}
	var worst := ""
	var best := ""
	for k in parts:
		if worst == "" or parts[k] < parts[worst]:
			worst = k
		if best == "" or parts[k] > parts[best]:
			best = k
	if g.satisfaction < 55.0 or parts[worst] < 35.0:
		return PHRASES[worst][0]
	return PHRASES[best][1]


## Cada vecino del grupo recuerda cómo le fue (y eso decide si vuelve).
func remember_visit(g: CustomerGroup, note: String) -> void:
	for p in g.people:
		if p != null:
			p.remember(sim.day(), g.satisfaction, note)
