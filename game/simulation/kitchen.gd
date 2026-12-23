class_name Kitchen
extends RefCounted
## La cocina: los cocineros cogen los platos de la cola (kitchen_queue) y los hacen; el gestor,
## cuando cocina, prepara, pone al fuego y recoge. Sacado de RestaurantSim (regla 4 de
## CLAUDE.md), que conserva los mismos nombres públicos como envoltorios finos.
##
## Los cocineros se mueven por la cocina según cómo va el plato (docs/IA_PERSONAJES.md, 3.5):
## cada receta tiene sus pasos (RecipeSteps): nevera, encimera, fogón, horno, plancha, pase. El tiempo de cada plato
## no cambia por moverse (el equilibrio es el de siempre): lo que cambia es que se ve qué hacen
## y, cuando la cocina no da abasto, se nota (van con prisa, avisan y se agobian).
## Los platos que llegan a la cola (comidas, bebidas, postres, cafés...) se tratan todos igual:
## cada receta trae su tiempo y su equipo.

## Muebles que sirven para cada sitio de una receta.
const PIECES := {
	"nevera": ["nevera", "nevera_bajo", "isla_tapas"], "encimera": ["mesa_acero", "mesa_acero_balda", "nevera_bajo", "isla_tapas"], "horno": ["horno"],
	"plancha": ["plancha"], "freidora": ["freidora"], "pase": ["pase", "pase_caliente"], "cafetera": ["cafetera"],
}

var sim: RestaurantSim
## Platos terminados que esperan en el pase a que los recojan: [{grupo, receta}]. Solo es para
## verlos: cuántos hay listos lo lleva cada grupo.
var pass_dishes: Array[Dictionary] = []
## Por dónde va el gestor cuando cocina él.
var manager_cooking: ManagerCooking
## Parámetros de "cocina" de personal_ia.json.
var cfg: Dictionary
## Sitios de la cocina (nevera, encimera, pase, horno, plancha) de cada cocinero, calculados
## para este plano: id -> {sitio: [puesto del cocinero, casilla]}.
var _spots: Dictionary = {}
var _spots_layout: RestaurantLayout = null
var _spots_furniture := -1
var _spots_cooks := -1
## Hacia dónde se mira en cada sitio de la cocina y qué mueble es: sitio+casilla -> [hacia, tipo].
var _look: Dictionary = {}
## Pasos de una receta que no tenga los suyos (RecipeSteps) y cuándo está desbordada (de personal_ia.json).
var _steps: Array = []
var _swamp_limit := 2.5
## Último minuto en que se avisó de que la cocina no da abasto.
var _warned_at := -1000.0


func _init(restaurant: RestaurantSim, config: Dictionary) -> void:
	sim = restaurant
	cfg = config
	manager_cooking = ManagerCooking.new(sim)
	_steps = cfg.get("pasos", [])
	_swamp_limit = float(cfg.get("desbordada", 2.5))
	# Si se mueven muebles, los sitios de la cocina pueden cambiar.
	sim.layout_changed.connect(func(): _spots.clear(); _look.clear())


# --- Cocineros ----------------------------------------------------------------------------

func update_cooks(dt: float) -> void:
	var cooks := sim.cooks()
	if cooks.is_empty():
		return
	var swamped := float(sim.kitchen_queue.size()) > _swamp_limit * cooks.size()
	if swamped and sim.minutes - _warned_at > 60.0:
		_warned_at = sim.minutes
		sim.announcement.emit("¡La cocina no da abasto! %d platos esperando" % sim.kitchen_queue.size(), cooks[0].home)
	for c in cooks:
		var key := "s%d" % c.id
		sim._walk(c.mover, key, dt)
		if c.is_resting():
			sim.staff_life.progress_personal(c, dt)
		else:
			# Coge platos de la cola hasta llenar sus fuegos (deja lo que hiciera en su rato libre).
			var slots: int = c.cooking_capacity() + sim.layout.kitchen_capacity
			while c.tickets.size() < slots and not sim.kitchen_queue.is_empty():
				_start_ticket(c, sim.kitchen_queue.pop_front())
			# Sin comandas esperando, adelanta platos (dejando un fuego libre por si entra alguna).
			while c.tickets.size() < maxi(1, slots - 1) and sim.kitchen_queue.is_empty():
				var batch: Dictionary = sim.prepared.start_next()
				if batch.is_empty():
					break
				_start_ticket(c, batch)
			if c.tickets.is_empty():
				c.kitchen_step = {}
				if sim.minutes >= c.next_think:
					sim.staff_life.think_cook(c)
				if not c.personal.is_empty():
					sim.staff_life.progress_personal(c, dt)
				elif c.mover.arrived() and c.mover.last_cell != c.home and sim.cell_free_for(c.home, key):
					c.mover.go_to(sim.layout, c.home)
			else:
				_follow_recipe(c, swamped)
		var done := false
		for ticket in c.tickets:
			ticket["tiempo"] -= dt
			done = done or ticket["tiempo"] <= 0.0
		if done:
			for ticket in c.tickets.filter(func(t: Dictionary): return t["tiempo"] <= 0.0):
				finish_dish(c, ticket)
			c.tickets = c.tickets.filter(func(t: Dictionary): return t["tiempo"] > 0.0)


## Un cocinero se pone con un plato (o una tanda), dejando lo que hiciera en su rato libre.
func _start_ticket(c: StaffMember, ticket: Dictionary) -> void:
	ticket["tiempo"] = _minutes_for(sim.prepared.base_minutes(ticket), c.velocidad)
	ticket["total"] = ticket["tiempo"]
	c.tickets.append(ticket)
	if not c.personal.is_empty():
		sim.staff_life.stop_personal(c)


## Devuelve a la cola lo que alguien tenía al fuego (cambia de puesto, le despiden...). Las
## tandas para guardar se dejan: sus ingredientes vuelven a la despensa.
func requeue(tickets: Array[Dictionary]) -> void:
	for t in tickets:
		if t.has("tanda"):
			sim.prepared.abandon(t)
			continue
		var again := { "grupo": t.get("grupo"), "receta": t["receta"], "empezado": true }
		for key in ["hecho", "calidad", "dia", "genero"]:
			if t.has(key):
				again[key] = t[key]
		sim.kitchen_queue.push_front(again)
	tickets.clear()


## ¿Hay más platos en cola de los que pueden llevar los cocineros? (se nota: van con prisa)
func is_swamped() -> bool:
	var n := sim.cooks().size()
	return n > 0 and float(sim.kitchen_queue.size()) > _swamp_limit * n


## Lleva al cocinero al sitio de la cocina que toca según cómo va su plato más avanzado.
func _follow_recipe(c: StaffMember, swamped: bool) -> void:
	var ticket: Dictionary = c.tickets[0]
	for t in c.tickets:
		if float(t["tiempo"]) < float(ticket["tiempo"]):
			ticket = t
	var total := maxf(0.01, float(ticket.get("total", ticket["tiempo"])))
	var done := clampf(1.0 - float(ticket["tiempo"]) / total, 0.0, 1.0)
	var step := step_for(ticket, ticket["receta"], done, c.id, c.home, c.kitchen_step, swamped)
	# Mientras siga en el mismo paso del mismo plato, no hay nada que recalcular.
	if is_same(step, c.kitchen_step):
		return
	if c.kitchen_step.get("celda", RestaurantLayout.NONE) != step["celda"]:
		c.mover.go_to(sim.layout, step["celda"])
	c.kitchen_step = step


## Qué paso toca con esta fracción del plato hecha: {paso, plato, sitio, celda, mira, mueble,
## actividad, texto, receta, prisa}. `key` y `home`: quién cocina y su fogón. Si es el mismo
## paso que `now`, devuelve ese mismo diccionario.
func step_for(ticket: Dictionary, recipe_id: String, done: float, key: int, home: Vector2i, now: Dictionary, swamped := false) -> Dictionary:
	var steps := RecipeSteps.of(recipe_id, _steps)
	var index := RecipeSteps.index_at(steps, done)
	if now.get("paso", -1) == index and is_same(now.get("plato"), ticket) and now.get("prisa") == swamped and now.get("puesto") == home:
		return now
	var step: Dictionary = steps[index] if index >= 0 else {}
	var place: String = step.get("sitio", "fuego")
	var activity: String = step.get("actividad", "remover")
	var cell := home if place == "fuego" else spot_at(place, key, home)
	if cell == RestaurantLayout.NONE:
		for other in RecipeSteps.INSTEAD.get(place, []):
			cell = spot_at(other, key, home)
			if cell != RestaurantLayout.NONE:
				place = other
				break
	if cell == RestaurantLayout.NONE:
		cell = home
		place = "fuego"
		activity = RecipeSteps.AT_STOVE.get(activity, "remover")
	if cell != home and _claimed(cell, key):
		# Lo está usando otro: mientras, sigue en su fogón en vez de hacer cola en medio.
		cell = home
		place = "fuego"
		if not activity in ["emplatar", "servir"]:
			activity = "vigilar"
	var look: Array = station_look(home) if place == "fuego" else _look.get(_look_key(place, cell), [Vector2i(1, 0), "", ""])
	return { "paso": index, "plato": ticket, "sitio": place, "celda": cell, "actividad": activity, "texto": step.get("texto", ""),
			"receta": recipe_id, "prisa": swamped, "puesto": home, "mira": look[0], "mueble": look[1], "acabado": look[2] }


## ¿Hay otro cocinando en esta casilla, o yendo a ella?
func _claimed(cell: Vector2i, key: int) -> bool:
	if key != ManagerCooking.KEY and sim.manager.cooking.get("celda", RestaurantLayout.NONE) == cell:
		return true
	for c in sim.cooks():
		if c.id != key and c.kitchen_step.get("celda", RestaurantLayout.NONE) == cell:
			return true
	return false


## Hacia dónde está el fogón de un puesto de cocina: los que se compran pueden estar girados.
func station_look(home: Vector2i) -> Array:
	var layout := sim.layout
	for f in layout.furniture:
		var def: Dictionary = layout.catalog.get(f["tipo"], {})
		if def.get("puesto", false) and not f.get("auxiliar", false) and RoomReview.use_cell(layout, f["tipo"], f["celda"], f["rot"]) == home:
			return [f["celda"] - home, f["tipo"], f.get("variante", "")]
	return [Vector2i(1, 0), "fogon", ""]


## El aparato que usa este cocinero para un sitio de la receta: {celda, hacia} (hacia = donde
## se pone él), o {} si la cocina no lo tiene. Un gesto al calor sin su aparato va al fogón.
func appliance(place: String, key: int, home: Vector2i) -> Dictionary:
	var cell := home if place == "fuego" else spot_at(place, key, home)
	var at_stove := place == "fuego" or cell == RestaurantLayout.NONE
	var look: Vector2i = station_look(home)[0] if at_stove else _look[_look_key(place, cell)][0]
	return { "sitio": "fuego" if at_stove else place, "celda": (home if at_stove else cell) + look, "hacia": -look }


## Quita del pase los platos de este grupo (o solo `count` de ellos).
func clear_pass(g: CustomerGroup, count := 1000) -> void:
	for i in range(pass_dishes.size() - 1, -1, -1):
		if count > 0 and pass_dishes[i]["grupo"] == g:
			pass_dishes.remove_at(i)
			count -= 1


static func _look_key(place: String, cell: Vector2i) -> String:
	return "%s%s" % [place, cell]


## Casilla desde la que se usa un sitio de la cocina ("nevera", "encimera", "pase", "horno",
## "plancha", "cafetera") para este cocinero, o NONE si la cocina no lo tiene o no se llega.
## Se guarda hasta que cambie el plano.
func spot(place: String, c: StaffMember) -> Vector2i:
	return spot_at(place, c.id, c.home)


func spot_at(place: String, key: int, home: Vector2i) -> Vector2i:
	var cooks := sim.cooks().size()
	if _spots_layout != sim.layout or _spots_furniture != sim.layout.furniture.size() or _spots_cooks != cooks:
		_spots_cooks = cooks
		_spots_layout = sim.layout
		_spots_furniture = sim.layout.furniture.size()
		_spots.clear()
		_look.clear()
	if not _spots.has(key):
		_spots[key] = {}
	var mine: Dictionary = _spots[key]
	if not mine.has(place) or mine[place][0] != home:
		mine[place] = [home, _find_spot(place, home)]
	return mine[place][1]


func _find_spot(place: String, home: Vector2i) -> Vector2i:
	var layout := sim.layout
	# Cada mueble que vale: [casilla, qué es, hacia dónde da su frente].
	var anchors: Array = []
	for f in layout.furniture:
		if PIECES.get(place, []).has(f["tipo"]):
			for cell in layout.footprint(f["tipo"], f["celda"], f["rot"])["solid"]:
				anchors.append([cell, f["tipo"], RestaurantLayout.rotate_cell(Vector2i(0, 1), f["rot"]), f.get("variante", "")])
	# La cocina de fábrica: la encimera es su barra, y el pase está al otro lado de ella.
	if anchors.is_empty() and place == "encimera":
		for c in layout.counter_cells:
			anchors.append([c, "barra", Vector2i.ZERO])
	if anchors.is_empty() and place == "pase" and layout.pass_cell != RestaurantLayout.NONE:
		for c in layout.counter_cells:
			if absi(c.x - layout.pass_cell.x) <= 1 and absi(c.y - layout.pass_cell.y) <= 1:
				anchors.append([c, "barra", Vector2i.ZERO])
	# No vale un sitio al que solo se llega pasando por el puesto de otro cocinero: en una
	# cocina estrecha se quedaría atascado detrás de él.
	var others: Array[Vector2i] = []
	for c in sim.cooks():
		if c.home != home:
			others.append(c.home)
	var best := RestaurantLayout.NONE
	var best_d := INF
	for a in anchors:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var cell: Vector2i = a[0] + d
			if not _in_kitchen(cell) or not layout.can_stand(cell) or cell == layout.pass_cell or layout.wall_between(a[0], cell):
				continue
			if others.has(cell):
				continue  # El puesto de otro cocinero.
			var dist := Vector2(cell - home).length()
			if a[1] == "barra" and layout._fixed_objects.get("cafetera", {}).get("celda", RestaurantLayout.NONE) == a[0]:
				dist += 5.0  # Con la cafetera encima no queda sitio para trabajar.
			# La nevera y el horno se abren por delante: por detrás o de lado, solo si no hay otra.
			if place in ["nevera", "horno", "plancha", "freidora", "cafetera"] and d != a[2]:
				dist += 20.0
			if dist < best_d and (cell == home or not layout.find_path(home, cell, others).is_empty()):
				best = cell
				best_d = dist
				_look[_look_key(place, cell)] = [a[0] - cell, a[1], a[3] if a.size() > 3 else ""]
	return best


func _in_kitchen(cell: Vector2i) -> bool:
	var layout := sim.layout
	if layout.kitchen_buildable.has(cell) or layout.cook_stations.has(cell):
		return true
	return layout.room_at(cell).get("tipo", "") == "cocina"


## Minutos que tarda en hacerse un plato: según lo rápido que sea quien cocina y el equipo.
func cooking_time(recipe: Dictionary, velocidad: float) -> float:
	return _minutes_for(float(recipe["tiempo_prep_min"]), velocidad)


func _minutes_for(base: float, velocidad: float) -> float:
	return base * lerpf(1.4, 0.7, velocidad / 100.0) * (1.0 - minf(sim.layout.kitchen_speed, RestaurantSim.MAX_KITCHEN_SPEED))


## ¿Hay en la cocina el equipo que pide este plato?
func can_cook(recipe_id: String) -> bool:
	return missing_for(recipe_id).is_empty()


## El fogoncillo solo sustituye al fuego para las tapas que admite la barra.
func missing_for(recipe_id: String) -> Array:
	if not sim.layout.kitchen_works() and not sim.customers.orders.direct(recipe_id):
		if sim.customers.orders.hot_snack(recipe_id) and sim.layout.has_bar():
			return [] if sim.layout.bar_stove() else ["fogoncillo de barra"]
		return ["cocina"]
	return sim.layout.missing_equipment(sim.recipes[recipe_id].get("equipo", []))


## Platos de la carta que no se pueden hacer por falta de equipo: [{receta, falta}].
func dishes_without_equipment() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for recipe_id in sim.menu:
		var missing := missing_for(recipe_id)
		if not missing.is_empty():
			list.append({ "receta": recipe_id, "falta": missing })
	return list


func finish_dish(cook, ticket: Dictionary, penalty := 0.0) -> void:
	var recipe_id: String = ticket["receta"]
	if ticket.has("tanda"):
		sim.prepared.add(recipe_id, int(ticket["tanda"]), clampf(_dish_quality(cook, ticket) - penalty, 0.0, 100.0))
		sim.day_stats["platos_preparados"] += int(ticket["tanda"])
		sim.service_event.emit("plato_listo", cook.mover.last_cell)
		return
	var g: CustomerGroup = ticket["grupo"]
	if g.state != CustomerGroup.State.ESPERANDO_COMIDA:
		sim.day_stats["platos_tirados"] += 1
		return
	# Lo hecho por adelantado sale como quedó aquel día, menos lo que pierde al recalentarlo.
	var quality: float = float(ticket["calidad"]) - sim.prepared.reheat_penalty() if ticket.get("hecho", false) else _dish_quality(cook, ticket)
	g.food_quality_sum += clampf(quality - penalty, 0.0, 100.0)
	g.dishes_ready += 1
	pass_dishes = pass_dishes.filter(func(d): return d["grupo"].state == CustomerGroup.State.ESPERANDO_COMIDA)
	pass_dishes.append({ "grupo": g, "receta": recipe_id })
	sim.day_stats["platos"][recipe_id] = sim.day_stats["platos"].get(recipe_id, 0) + 1
	sim.service_event.emit("plato_listo", cook.mover.last_cell)


## Cómo sale un plato: lo que sabe quien cocina, lo difícil que es, un poco de suerte y la
## calidad del género que mandó el proveedor.
func _dish_quality(cook, ticket: Dictionary) -> float:
	var difficulty := float(sim.recipes[ticket["receta"]]["dificultad"])
	return cook.effective_skill() + 15.0 - difficulty * 5.0 + sim.rng.randf_range(-8.0, 8.0) + float(ticket.get("genero", 0.0))


# --- El gestor en la cocina -----------------------------------------------------------------
# Cuando cocina el gestor, cada plato pasa por tres pasos: preparar (cortar, sofreír: con él
# delante), hacerse solo en el fuego/horno/plancha y recogerlo al terminar.

## Cuántos platos más puede tener el gestor al fuego a la vez (según habilidad y equipo).
func manager_free_slots() -> int:
	return sim.manager.cooking_capacity() + sim.layout.kitchen_capacity - sim.manager.tickets.size()


## Minutos que le lleva preparar un plato (con el mismo plato seguido, menos).
func prep_time(recipe_id: String, batch: bool) -> float:
	return _prep_minutes(float(sim.recipes[recipe_id]["tiempo_prep_min"]), batch)


func _prep_minutes(base: float, batch: bool) -> float:
	var t := maxf(0.5, base * RestaurantSim.PREP_SHARE * lerpf(1.4, 0.7, sim.manager.velocidad / 100.0))
	return t * (RestaurantSim.BATCH_PREP_FACTOR if batch else 1.0) / sim.manager.speed_factor()


## ¿Puede el gestor adelantar platos ahora? Sin comandas esperando y dejando un fuego libre.
func manager_can_batch() -> bool:
	return sim.kitchen_queue.is_empty() and manager_free_slots() >= 2 and sim.prepared.has_work()


## Si hay algo que preparar y sitio al fuego, empieza a preparar el siguiente plato (o, si no
## hay comandas, la siguiente tanda para guardar).
func manager_next_prep(w) -> bool:
	var ticket: Dictionary = {}
	if not sim.kitchen_queue.is_empty() and manager_free_slots() > 0:
		ticket = sim.kitchen_queue[0]
		ticket["empezado"] = true
		w.task["comanda"] = ticket
	elif manager_can_batch():
		ticket = sim.prepared.start_next()
		if not ticket.is_empty():
			w.task["tanda"] = ticket
	if ticket.is_empty():
		return false
	var recipe_id: String = ticket["receta"]
	var dish := String(sim.recipes[recipe_id]["nombre"]).to_lower()
	w.task["fase"] = "atender"
	w.task["tiempo"] = _prep_minutes(sim.prepared.base_minutes(ticket), recipe_id == sim.manager.last_prepared)
	w.task["total"] = w.task["tiempo"]
	w.task["receta"] = recipe_id
	w.task["texto"] = "Preparando " + dish
	if ticket.has("tanda"):
		w.task["texto"] = "Adelantando %d de %s" % [ticket["tanda"], dish]
	elif ticket.get("hecho", false):
		w.task["texto"] = "Terminando " + dish
	return true


## Termina de preparar el plato que tenía entre manos y lo pone en el fuego.
func manager_put_on_fire() -> void:
	var ticket: Dictionary = sim.manager.task.get("tanda", {})
	sim.manager.task.erase("tanda")
	if ticket.is_empty():
		if sim.kitchen_queue.is_empty() or manager_free_slots() <= 0:
			return
		# Si la mesa se fue durante la preparación, no se ha cocinado la
		# siguiente comanda por el mero hecho de ocupar su puesto en la cola.
		if not is_same(sim.manager.task.get("comanda"), sim.kitchen_queue[0]):
			return
		ticket = sim.kitchen_queue.pop_front()
	ticket["tiempo"] = _minutes_for(sim.prepared.base_minutes(ticket), sim.manager.velocidad) * (1.0 - RestaurantSim.PREP_SHARE)
	ticket["total"] = ticket["tiempo"]
	ticket["listo"] = false
	ticket["espera"] = 0.0
	sim.manager.last_prepared = ticket["receta"]
	sim.manager.tickets.append(ticket)


## Los platos se hacen solos; al terminar esperan a que el gestor los recoja (si pasa cerca
## los recoge él), y si se dejan mucho se pasan y acaban quemándose.
func update_manager_dishes(dt: float) -> void:
	var manager := sim.manager
	if manager.tickets.is_empty():
		return
	for ticket in manager.tickets:
		if ticket["listo"]:
			ticket["espera"] += dt
			if ticket["espera"] >= RestaurantSim.COOK_GRACE and not ticket.get("avisado", false):
				ticket["avisado"] = true
				sim.announcement.emit("¡Se te pasa un plato en la cocina!", manager_cook_cell())
		else:
			ticket["tiempo"] -= dt
			if ticket["tiempo"] <= 0.0:
				ticket["listo"] = true
				ticket["espera"] = 0.0
	for ticket in manager.tickets.filter(func(t: Dictionary): return t["listo"] and t["espera"] >= RestaurantSim.BURN_AFTER):
		burn_dish(ticket)
	if Vector2(manager.mover.last_cell).distance_to(Vector2(manager_cook_cell())) <= RestaurantSim.COLLECT_DISTANCE:
		manager_collect_ready()


## El gestor saca del fuego los platos terminados: los que se han pasado salen peor.
func manager_collect_ready() -> void:
	for ticket in sim.manager.tickets.filter(func(t: Dictionary): return t["listo"]):
		var late := maxf(0.0, float(ticket["espera"]) - RestaurantSim.COOK_GRACE)
		finish_dish(sim.manager, ticket, late * RestaurantSim.OVERDONE_PENALTY)
		sim.manager.tickets.erase(ticket)


## Un plato olvidado en el fuego se quema: se tira (y se pierde la comida) y hay que repetirlo.
func burn_dish(ticket: Dictionary) -> void:
	sim.manager.tickets.erase(ticket)
	var batch := int(ticket.get("tanda", 0))
	sim.day_stats["platos_tirados"] += maxi(1, batch)
	sim.announcement.emit("¡Se te ha quemado una tanda entera!" if batch > 1 else "¡Se te ha quemado un plato!", manager_cook_cell())
	sim.service_event.emit("plato_quemado", manager_cook_cell())
	if batch > 0:
		return
	var g: CustomerGroup = ticket["grupo"]
	if g.state != CustomerGroup.State.ESPERANDO_COMIDA:
		return
	repeat_dish(g, ticket["receta"])


## Reponer una ración perdida cuesta otra ración, sin volver a cobrarla.
func repeat_dish(g: CustomerGroup, recipe_id: String) -> void:
	var repeat := { "grupo": g, "receta": recipe_id }
	var portion := sim.prepared.take(recipe_id)
	if not portion.is_empty():
		repeat.merge(portion)
		repeat["hecho"] = true
	elif sim.inventory.can_make(sim.recipes[recipe_id]):
		repeat.merge(sim.pantry.reserve(sim.recipes[recipe_id]))
	else:
		sim._leave_angry(g, "No quedaba género para repetir un plato")
		return
	sim.kitchen_queue.push_front(repeat)


## Fogón donde cocina el gestor: uno que no sea el puesto de un cocinero, si hay.
func manager_cook_cell() -> Vector2i:
	var layout := sim.layout
	var cooks := sim.cooks()
	for c in layout.cook_stations:
		if not cooks.any(func(s: StaffMember): return s.home == c):
			return c
	return layout.cook_stations[0] if not layout.cook_stations.is_empty() else layout.manager_home
