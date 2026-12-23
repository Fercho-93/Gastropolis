class_name StaffAI
extends RefCounted
## Camareros (y el gestor cuando echa una mano): qué tarea coge cada uno y cómo la hace.
## Sacado de RestaurantSim (regla 4 de CLAUDE.md); RestaurantSim conserva los mismos nombres
## públicos (_find_task, start_task...) como envoltorios finos.
##
## Cómo eligen (docs/IA_PERSONAJES.md, 3.5 y 3.7):
## - Lo pendiente (mesas que llaman, platos listos, mesas sucias, manchas...) se calcula UNA
##   vez por actualización y lo comparten todos, en vez de que cada uno recorra todo el local.
## - Cada camarero "piensa" cada 0,5-1 min, escalonado; si hay algo urgente de clientes
##   piensan en el acto, para que nadie espere más que antes.
## - Puntúa cada tarea: urgencia (prioridad + lo que lleva esperando) × lo que le gusta según
##   su carácter − lo lejos que está − lo cansado que va (más en las tareas pesadas). Si un
##   compañero libre está bastante más cerca de una tarea, se la deja a él.
## - El gestor sigue eligiendo por prioridad pura (_find_task), como siempre.

## Las duraciones y prioridades de cada tarea siguen en RestaurantSim (WAITER_ACTION_TIME,
## WAITER_PRIORITY, CLEANING_TASKS), donde las usan también el gestor y la interfaz.
const WAITER_ACTION_TIME := RestaurantSim.WAITER_ACTION_TIME
const WAITER_PRIORITY := RestaurantSim.WAITER_PRIORITY
const CLEANING_TASKS := RestaurantSim.CLEANING_TASKS
## Lo que es atender a un cliente (lo demás es limpiar o cocinar).
const CLIENT_TASKS := ["servir", "cobrar", "acomodar", "pedido", "barra"]
## Una tarea con esta prioridad o menos es urgente: todos piensan en el acto.
const URGENT_PRIORITY := 3.0
## Cada cuántos minutos de juego se rehace la lista de lo pendiente (unos 6 segundos).
const REFRESH_EVERY := 0.1

## Menú de pruebas: enseñar sobre cada empleado lo que ha decidido.
static var debug_show := false

var sim: RestaurantSim
## Parámetros de "tareas" de personal_ia.json.
var cfg: Dictionary
## Lo pendiente en esta actualización: [{tipo, grupo|mesa|celda|sala_id, edad, prioridad?, sitio}].
var _pending: Array[Dictionary] = []
var _pending_tick := -1
## Cuándo toca rehacer la lista de lo pendiente.
var _next_refresh := -1.0
var _tick := 0
## ¿Hay alguna tarea urgente libre ahora?
var _urgent := false
## id del empleado -> tareas que puede hacer (se calcula una vez por actualización).
var _allowed: Dictionary = {}


func _init(restaurant: RestaurantSim, config: Dictionary) -> void:
	sim = restaurant
	cfg = config


# --- Lo pendiente, calculado una vez ------------------------------------------------------

## Rehace la lista de lo pendiente (una vez por actualización de la simulación).
func refresh_pending() -> void:
	_tick += 1
	_pending_tick = _tick
	_pending.clear()
	_urgent = false
	_allowed.clear()
	var layout := sim.layout
	var queue_head := sim.first_in_queue()
	for g in sim.groups:
		if g.waiter != null:
			continue
		var kind := ""
		if g.is_food_ready():
			kind = "servir"
		elif g.state == CustomerGroup.State.ESPERANDO_CUENTA:
			kind = "cobrar"
		elif g.state == CustomerGroup.State.ESPERANDO_PEDIR:
			kind = "pedido"
		elif g.state == CustomerGroup.State.EN_COLA and sim.free_table_for(g) != null:
			kind = "acomodar"
		elif g.state == CustomerGroup.State.EN_COLA and g.at_bar and not g.bar_paid and sim._seated_at_bar(g):
			kind = "barra"
		if kind != "":
			_add({ "tipo": kind, "grupo": g, "edad": g.state_time }, _group_spot(g, kind))
	var manager := sim.manager
	if manager.ready_count() > 0:
		# Un plato terminado se pasa si no se recoge: tiene prisa.
		_add({ "tipo": "cocinar", "edad": manager.longest_wait(), "prioridad": 0.5 }, sim.manager_cook_cell())
	elif not sim.kitchen_queue.is_empty() and sim.manager_free_slots() > 0:
		_add({ "tipo": "cocinar", "edad": 0.0 }, sim.manager_cook_cell())
	elif sim.kitchen.manager_can_batch():
		# Adelantar platos es para los ratos tranquilos.
		_add({ "tipo": "cocinar", "edad": 0.0, "prioridad": 5.2 }, sim.manager_cook_cell())
	for b in sim.pantry.boxes:
		if b["quien"] == null:
			_add({ "tipo": "guardar", "caja": b, "edad": 0.0 }, sim.pantry.boxes_cell())
	var posts := layout.bar_posts()
	var waiting := sim.dishware.blocked()
	var clear_bar := sim.bar_dirty >= RestaurantSim.BAR_CLEAN_AT or sim.dishware.bar_waiting()
	if clear_bar and sim.bar_cleaner == null and not posts.is_empty():
		var urgent_bar := sim.bar_dirty >= RestaurantSim.BAR_MAX_DIRT or waiting
		_add({ "tipo": "limpiar_barra", "edad": float(sim.bar_dirty), "prioridad": 1.5 if urgent_bar else 6.0,
				"solo_retirar": sim.bar_dirty < RestaurantSim.BAR_CLEAN_AT }, posts[0])
	var wash := sim.dishware.next_wash()
	if not wash.is_empty():
		_add(wash, wash.estacion.sitio)
	# Los baños urgen cuando les quedan dos usos para quedar fuera de servicio: con las rondas de
	# bebida se usan mucho más y, si se espera a que estén inservibles, ya hay quejas.
	for room in layout.rooms_of("aseos"):
		var dirt: int = sim.wc_dirt.get(room["id"], 0)
		if dirt >= RestaurantSim.WC_CLEAN_AT and not sim.wc_cleaning.has(room["id"]) and layout.room_ready(room):
			_add({ "tipo": "limpiar_bano", "sala_id": room["id"], "edad": float(dirt),
					"prioridad": 1.5 if dirt >= RestaurantSim.WC_MAX_DIRT - 2 else 5.5 }, room["rect"].get_center())
	# Si hay gente esperando mesa, recoger las mesas sucias corre prisa.
	var queue_waiting := queue_head != null and sim.free_table_for(queue_head) == null
	for table in layout.tables:
		if table.dirty and table.cleaner == null:
			var cleanup := { "tipo": "recoger_mesa", "mesa": table, "edad": 0.0 }
			if waiting or (queue_waiting and table.capacity() >= queue_head.size):
				cleanup["prioridad"] = 1.5
			_add(cleanup, table.service_cell)
	for cell in sim.stains:
		if sim.stains[cell] == null:
			_add({ "tipo": "fregar", "celda": cell, "edad": 0.0 }, cell)


func _add(task: Dictionary, spot: Vector2i) -> void:
	task["sitio"] = spot
	_pending.append(task)
	if priority(task) <= URGENT_PRIORITY and task["tipo"] != "cocinar":
		_urgent = true


enum Pickup { BARRA, PASE, AMBOS }


## Se recoge lo de esta ronda. En una bandeja mixta el plato caliente
## sale del pase al final, para que pase menos tiempo fuera de cocina.
func pickup_for(g: CustomerGroup) -> Pickup:
	if not sim.layout.kitchen_works():
		return Pickup.BARRA
	if sim.layout.bar_posts().is_empty():
		return Pickup.PASE
	var bar := false
	var kitchen := false
	var orders := sim.customers.orders
	for i in g.dishes.size():
		if orders.direct(g.dishes[i]) or (i < g.items.size() and orders.from_display(g.items[i])):
			bar = true
		else:
			kitchen = true
	if bar:
		return Pickup.AMBOS if kitchen else Pickup.BARRA
	return Pickup.PASE


## Dónde hay que ir para atender a un grupo (para medir la distancia).
func _group_spot(g: CustomerGroup, kind: String) -> Vector2i:
	if kind == "servir" and pickup_for(g) == Pickup.PASE:
		return sim.layout.pass_cell
	if g.table != null and g.table.counter and kind in ["servir", "pedido", "cobrar"]:
		# La comanda se toma, se entrega y se cobra desde la misma barra.
		if g.waiter == null:
			return g.table.service_cell
		var local := sim.layout.counter_seating.posts_at(g.table.cell)
		return _bar_pickup(g, local) if not local.is_empty() else g.table.service_cell
	match kind:
		"servir", "barra":
			# En el bar las bandejas salen del mostrador. Si la cocina está
			# completa también puede sacarse una carta de bar desde su pase.
			var posts := sim.layout.bar_posts()
			if posts.is_empty():
				return sim.layout.pass_cell if kind == "servir" and sim.layout.kitchen_works() else sim.layout.reception_cell
			if kind == "barra":
				return posts[0]
			return _bar_pickup(g, posts, pickup_for(g) == Pickup.AMBOS)
		"acomodar":
			return sim.layout.reception_cell
	return g.table.service_cell if g.table != null else sim.layout.reception_cell


## Se recoge por el extremo más cercano a la mesa. Quien atiende la barra se
## queda en su puesto entre rondas, por eso no se cita al camarero en ese sitio.
func _bar_pickup(g: CustomerGroup, posts: Array[Vector2i], via_pass := false) -> Vector2i:
	var origin := g.table.service_cell if g.table != null else sim.layout.reception_cell
	if via_pass:
		origin = sim.layout.pass_cell
	return bar_handoff(origin, posts, g.waiter, g.waiter == null, g.table != null and g.table.counter)


func bar_handoff(origin: Vector2i, posts: Array[Vector2i], waiter = null, estimate := false, counter := false) -> Vector2i:
	var reserved: Array[Vector2i] = []
	for worker in sim.staff:
		if worker != waiter and worker.rol == "barra":
			reserved.append(worker.home)
	var candidates := posts.filter(func(c): return not reserved.has(c))
	if candidates.is_empty():
		if counter:
			return origin
		# Si todos los puestos tienen dueño, la bandeja se pasa de mano
		# en mano. La casilla contigua debe quedar al mismo lado del muro.
		for post in posts:
			for dir in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var c: Vector2i = post + dir
				if not reserved.has(c) and sim.layout.can_step(post, c):
					candidates.append(c)
	var best := posts[0]
	var nearest := INF
	for c in candidates:
		# Al asignar la ruta se miden también los rodeos por los tabiques.
		var d := distance(origin, c)
		if not estimate:
			var path := sim.layout.find_path(origin, c)
			if path.is_empty():
				continue
			d = path.size()
		if d < nearest:
			nearest = d
			best = c
	return best


## Con personal de sala, el de barra sigue tomando las comandas de sus
## taburetes. No tiene que salir al comedor para atender las demás mesas.
func _can_serve(w: StaffMember, task: Dictionary, allowed: Array) -> bool:
	if allowed.has(task["tipo"]):
		return true
	if w.rol != "barra" or task["tipo"] not in ["pedido", "servir", "cobrar"]:
		return false
	var g: CustomerGroup = task["grupo"]
	return g.table != null and g.table.counter


func _ensure_pending() -> void:
	if _pending_tick < 0:
		refresh_pending()


## ¿Sigue libre esta tarea de la lista? (otro puede haberla cogido en esta misma actualización)
func task_free(t: Dictionary) -> bool:
	match t["tipo"]:
		"servir", "cobrar", "pedido", "barra":
			var g: CustomerGroup = t["grupo"]
			if t["tipo"] in ["servir", "barra"] and not sim.dishware.can_serve(g, t["tipo"] == "barra"):
				return false
			return g.waiter == null and g.state != CustomerGroup.State.SALIENDO and g.state != CustomerGroup.State.FUERA
		"lavar":
			return sim.dishware.can_start(t)
		"acomodar":
			var g: CustomerGroup = t["grupo"]
			return g.waiter == null and g.state == CustomerGroup.State.EN_COLA and sim.free_table_for(g) != null
		"recoger_mesa":
			return t["mesa"].dirty and t["mesa"].cleaner == null
		"fregar":
			return sim.stains.has(t["celda"]) and sim.stains[t["celda"]] == null
		"limpiar_barra":
			return sim.bar_cleaner == null
		"limpiar_bano":
			return not sim.wc_cleaning.has(t["sala_id"])
		"cocinar":
			return sim.manager.ready_count() > 0 or (not sim.kitchen_queue.is_empty() and sim.manager_free_slots() > 0) \
					or sim.kitchen.manager_can_batch()
		"guardar":
			return t["caja"]["quien"] == null and sim.pantry.has_box(t["caja"])
	return true


static func priority(t: Dictionary) -> float:
	return float(t.get("prioridad", WAITER_PRIORITY[t["tipo"]]))


## Tareas que puede hacer este empleado (calculado una vez por actualización).
func allowed_for(w) -> Array:
	if not (w is StaffMember):
		return sim._allowed_for(w)
	if not _allowed.has(w.id):
		_allowed[w.id] = sim._allowed_for(w)
	return _allowed[w.id]


## ¿Hay algo urgente de clientes que podría hacer este empleado?
func has_urgent_for(w) -> bool:
	if not _urgent:
		return false
	var allowed := allowed_for(w)
	for t in _pending:
		if priority(t) <= URGENT_PRIORITY and t["tipo"] != "cocinar" and _can_serve(w, t, allowed) and task_free(t):
			return true
	return false


## Tareas de clientes esperando ahora mismo (para saber si hay calma).
func urgent_count() -> int:
	var n := 0
	for t in _pending:
		if CLIENT_TASKS.has(t["tipo"]) and task_free(t):
			n += 1
	return n


# --- Elegir tarea ---------------------------------------------------------------------------

## La tarea pendiente más urgente por prioridad pura (sin cogerla todavía), o vacío si no hay.
## La usa el gestor y para decidir si se deja de limpiar.
func find_task(allowed: Array = []) -> Dictionary:
	_ensure_pending()
	var best := {}
	for t in _pending:
		if task_free(t):
			best = better_task(best, t, allowed)
	if best.is_empty():
		return best
	var chosen := best.duplicate()
	chosen.erase("sitio")
	return chosen


func better_task(current: Dictionary, candidate: Dictionary, allowed: Array) -> Dictionary:
	if not allowed.is_empty() and not allowed.has(candidate["tipo"]):
		return current
	if current.is_empty():
		return candidate
	var a := priority(candidate)
	var b := priority(current)
	if a < b or (a == b and candidate["edad"] > current["edad"]):
		return candidate
	return current


## Busca la tarea más urgente para `w` (gestor) y la empieza. Devuelve si ha cogido alguna.
func assign_task(w, allowed: Array = []) -> bool:
	var best := find_task(allowed)
	if best.is_empty():
		return false
	start_task(w, best)
	return true


## Opciones de trabajo de un empleado, puntuadas: [{id, puntos, tarea, distancia}].
func work_options(w: StaffMember) -> Array:
	var options := []
	var allowed := allowed_for(w)
	var mates := _free_mates(w)
	var dist_cost := float(cfg.get("coste_distancia", 0.22))
	var tired_cost := float(cfg.get("coste_cansancio", 2.0))
	var max_wait := float(cfg.get("espera_max", 10.0))
	var wait_weight := float(cfg.get("peso_espera", 0.15))
	var margin := int(cfg.get("companero_mas_cerca", 2))
	var effort: Dictionary = cfg.get("esfuerzo", {})
	var tiredness := 1.0 - w.needs.value("energia") / 100.0
	for t in _pending:
		if not _can_serve(w, t, allowed) or not task_free(t):
			continue
		var d := distance(w.mover.last_cell, t["sitio"])
		# Coordinación: si un compañero libre que puede hacerla está bastante más cerca, va él.
		var closer := false
		for m in mates:
			if _can_serve(m, t, allowed_for(m)) and distance(m.mover.last_cell, t["sitio"]) + margin <= d:
				closer = true
				break
		if closer:
			continue
		var urgency := 10.0 - priority(t)
		if CLIENT_TASKS.has(t["tipo"]):
			urgency += minf(float(t["edad"]), max_wait) * wait_weight
		var pts: float = urgency * w.liking(t["tipo"]) - dist_cost * d - tired_cost * tiredness * float(effort.get(t["tipo"], 0.4))
		# Cualquier tarea es mejor que nada (como siempre): como mucho puntúa poco.
		options.append({ "id": t["tipo"], "puntos": maxf(pts, 0.05), "tarea": t, "distancia": d })
	return options


## Compañeros libres (sin tarea, sin descansar ni escaquearse) que podrían coger una tarea.
func _free_mates(w: StaffMember) -> Array:
	var out := []
	for m in sim.waiters():
		if m != w and m.task.is_empty() and not m.talking and not m.is_resting() and not m.personal.get("escaqueo", false):
			out.append(m)
	return out


## Distancia en casillas andando (sin diagonales: aproxima el camino sin calcularlo).
static func distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## Decide qué hace un camarero libre: cuidarse si lo necesita, la mejor tarea o, si no hay
## nada, algo en su rato libre.
func think(w: StaffMember) -> void:
	var scheduled := sim.minutes >= w.next_think
	if scheduled:
		w.next_think = sim.minutes + sim.staff_life.think_period(w)
	# Discutiendo no atiende a nada más, ni a los clientes: ese es el precio de los roces.
	if w.personal.get("tipo", "") == "discutir":
		return
	var life := sim.staff_life
	var options := work_options(w)
	var care := ""
	var on_shift := sim.staff_life.in_shift()
	if scheduled and on_shift and not w.is_resting():
		care = life.wanted_care(w)
	var best := {}
	for o in options:
		if best.is_empty() or o["puntos"] > best["puntos"]:
			best = o
	var shown := options.duplicate()
	if care != "":
		shown.append({ "id": care, "puntos": 20.0 })
	w.last_options = UtilityAI.ranking(shown, 3)
	if care != "" and (best.is_empty() or not CLIENT_TASKS.has(best["id"]) or life.care_is_urgent(w, care)):
		life.start_care(w, care)
		return
	if not best.is_empty():
		var t: Dictionary = best["tarea"]
		# El perezoso, si el jefe no le ve, deja para luego lo que no corre prisa.
		if scheduled and priority(t) > URGENT_PRIORITY and life.slacks_off(w):
			life.start_idle(w, "movil", true)
			return
		life.stop_personal(w)
		var chosen := t.duplicate()
		chosen.erase("sitio")
		start_task(w, chosen)
		return
	if scheduled and on_shift and w.personal.is_empty():
		life.start_idle(w)


# --- Actualización de los camareros -----------------------------------------------------

func update_waiters(dt: float) -> void:
	# En el juego la simulación avanza a trocitos (un fotograma son segundos de juego): la lista
	# se rehace cada REFRESH_EVERY minutos y, entre medias, task_free descarta lo ya cogido.
	if sim.minutes >= _next_refresh or _pending_tick < 0:
		_next_refresh = sim.minutes + REFRESH_EVERY
		refresh_pending()
	for w in sim.waiters():
		if w.talking:
			continue
		var key := "s%d" % w.id
		sim._walk(w.mover, key, dt)
		if w.task.is_empty():
			if w.is_resting():
				sim.staff_life.progress_personal(w, dt)
				continue
			if sim.minutes >= w.next_think or (_urgent and has_urgent_for(w)):
				think(w)
			if w.task.is_empty():
				if not w.personal.is_empty():
					sim.staff_life.progress_personal(w, dt)
				elif w.mover.arrived() and w.mover.last_cell != w.home and sim.cell_free_for(w.home, key):
					# Vuelve a su sitio, si no se lo ha ocupado nadie.
					w.mover.go_to(sim.layout, w.home)
		else:
			preempt_cleaning(w)
		if not w.task.is_empty():
			progress(w, dt)


## Si está limpiando (o yendo a por una caja) y un cliente necesita algo, lo deja y atiende al cliente (salvo que haya
## un compañero libre que pueda ir).
func preempt_cleaning(w) -> void:
	if w.task.is_empty() or not (CLEANING_TASKS.has(w.task["tipo"]) or w.task["tipo"] == "guardar") or w.task.get("prioridad", 9.0) < 2.0:
		return
	if w.task["fase"] in ["atender", "llevar_caja"]:
		return
	var urgent_kinds := ["servir", "cobrar", "acomodar", "pedido"]
	var mine := allowed_for(w)
	if not mine.is_empty():
		urgent_kinds = urgent_kinds.filter(func(k: String): return mine.has(k))
	if urgent_kinds.is_empty():
		return
	var urgent := find_task(urgent_kinds)
	if urgent.is_empty():
		return
	if w is StaffMember:
		for m in _free_mates(w):
			if allowed_for(m).has(urgent["tipo"]):
				return
	end_task(w)
	start_task(w, urgent)


## Con un plato listo esperando en el fuego, deja lo que esté yendo a hacer (menos servir
## o cobrar, que ya lleva en la mano) y va a recogerlo.
func preempt_for_dishes(w) -> void:
	if w.task.is_empty() or w.task["tipo"] in ["cocinar", "servir", "cobrar"] or w.task["fase"] in ["atender", "llevar_caja"]:
		return
	if w.longest_wait() < 1.0:
		return
	end_task(w)
	start_task(w, { "tipo": "cocinar", "edad": w.longest_wait(), "prioridad": 0.5 })


# --- Hacer la tarea -----------------------------------------------------------------------

## Empieza una tarea {tipo, grupo|mesa|celda} para un camarero o el gestor.
func start_task(w, task: Dictionary) -> void:
	var layout := sim.layout
	w.task = task
	w.task["tiempo"] = 0.0
	if task["tipo"] in ["servir", "barra"] and not sim.dishware.reserve(task["grupo"], task["tipo"] == "barra"):
		end_task(w)
		return
	match task["tipo"]:
		"servir":
			task["grupo"].waiter = w
			task["fase"] = "ir_pase"
			task["falta_pase"] = pickup_for(task["grupo"]) == Pickup.AMBOS
			w.mover.go_to(layout, _group_spot(task["grupo"], "servir"))
		"cobrar", "pedido":
			task["grupo"].waiter = w
			task["fase"] = "ir_mesa"
			w.mover.go_to(layout, _group_spot(task["grupo"], task["tipo"]))
		"acomodar":
			var g: CustomerGroup = task["grupo"]
			g.waiter = w
			g.table = sim.free_table_for(g)
			if g.table == null:
				end_task(w)
				return
			g.table.group = g
			task["fase"] = "ir_recepcion"
			w.mover.go_to(layout, layout.reception_cell)
		"cocinar":
			task["fase"] = "ir_cocina"
			w.mover.go_to(layout, sim.manager_cook_cell())
		"guardar":
			task["caja"]["quien"] = w
			task["fase"] = "ir_caja"
			w.mover.go_to(layout, sim.pantry.boxes_cell())
		"recoger_mesa":
			task["mesa"].cleaner = w
			task["fase"] = "ir_mesa"
			w.mover.go_to(layout, task["mesa"].service_cell)
		"lavar":
			if not sim.dishware.can_start(task) or not w.mover.go_to(layout, task.estacion.sitio):
				w.task = {}
				return
			sim.dishware.start(task)
			task["fase"] = "ir_lavado"
		"fregar":
			sim.stains[task["celda"]] = w
			task["fase"] = "ir_mesa"
			w.mover.go_to(layout, task["celda"])
		"limpiar_bano":
			sim.wc_cleaning[task["sala_id"]] = w
			task["fase"] = "ir_bano"
			w.mover.go_to(layout, sim._bathroom_cell(task["sala_id"], w.mover.last_cell))
		"barra", "limpiar_barra":
			if task["tipo"] == "barra":
				task["grupo"].waiter = w
			else:
				sim.bar_cleaner = w
			task["fase"] = "ir_barra"
			var posts := layout.bar_posts()
			# El gestor (cuando cubre la barra) no tiene puesto propio: va al primero de la barra.
			var home: Vector2i = w.home if w is StaffMember else layout.manager_home
			w.mover.go_to(layout, home if posts.has(home) or posts.is_empty() else posts[0])


func progress(w, dt: float) -> void:
	var g: CustomerGroup = w.task.get("grupo")
	if g != null and (g.state == CustomerGroup.State.SALIENDO or g.state == CustomerGroup.State.FUERA):
		end_task(w)
		return
	if w.task["tipo"] == "fregar" and not sim.stains.has(w.task["celda"]):
		end_task(w)
		return
	if w.task["tipo"] == "barra" and (not g.at_bar or sim.layout.bar_posts().is_empty()):
		end_task(w)
		return
	if w.task["tipo"] == "limpiar_barra" and sim.layout.bar_posts().is_empty():
		end_task(w)
		return
	# Una reforma puede cambiar el acceso a un fregadero o el lugar de lavado manual.
	if w.task["tipo"] == "lavar" and not sim.dishware.stations().has(w.task.estacion):
		end_task(w)
		return
	if w.task["tipo"] == "guardar" and not sim.pantry.has_box(w.task["caja"]):
		end_task(w)
		return
	if w.task["tipo"] == "cocinar" and sim.kitchen_queue.is_empty() and sim.manager.ready_count() == 0 \
			and not w.task.has("tanda") and not sim.prepared.has_work():
		end_task(w)
		return
	match w.task["fase"]:
		"ir_lavado":
			if w.mover.arrived():
				w.task["fase"] = "atender"
				w.task["tiempo"] = w.task["trabajo"] / w.speed_factor()
		"ir_cocina":
			if w.mover.arrived():
				sim.kitchen.manager_collect_ready()
				if not sim.kitchen.manager_next_prep(w):
					end_task(w)
		"ir_caja":
			if w.mover.arrived():
				w.task["fase"] = "llevar_caja"
				w.mover.go_to(sim.layout, sim.pantry.storage_cell(w.task["caja"]["frio"]))
		"llevar_caja":
			w.task["tiempo"] += dt
			if w.mover.arrived() or w.task["tiempo"] > sim.pantry.carry_limit():
				w.mover.halt()
				w.task["fase"] = "atender"
				w.task["tiempo"] = sim.pantry.store_minutes() / w.speed_factor()
		"ir_pase":
			if w.mover.arrived():
				w.task["fase"] = "recoger"
				w.task["tiempo"] = WAITER_ACTION_TIME["recoger"] / w.speed_factor()
		"recoger":
			w.task["tiempo"] -= dt
			if w.task["tiempo"] <= 0.0:
				ServiceLog.pickup(w, sim.minutes)
				if w.task.get("falta_pase", false):
					w.task.erase("falta_pase")
					w.task["fase"] = "ir_pase"
					w.mover.go_to(sim.layout, sim.layout.pass_cell)
				else:
					w.task["fase"] = "ir_mesa"
					w.mover.go_to(sim.layout, _group_spot(g, "pedido"))
				# El plan de cada tramo aún no tiene desvíos por el tráfico.
				ServiceLog.planned_leg(w)
		"ir_barra":
			if w.mover.arrived():
				w.task["fase"] = "atender"
				w.task["tiempo"] = (RestaurantSim.BAR_SERVE_TIME if w.task["tipo"] == "barra" else RestaurantSim.BAR_CLEAN_TIME) / w.speed_factor()
				if w.task.get("solo_retirar", false):
					w.task["tiempo"] = WAITER_ACTION_TIME["recoger"] / w.speed_factor()
		"ir_bano":
			if w.mover.arrived():
				w.task["fase"] = "atender"
				w.task["tiempo"] = RestaurantSim.WC_CLEAN_TIME / w.speed_factor()
		"ir_recepcion":
			if w.mover.arrived():
				w.task["fase"] = "atender"
				w.task["tiempo"] = WAITER_ACTION_TIME["acomodar"] / w.speed_factor()
		"ir_mesa":
			if w.mover.arrived():
				var action: String = w.task["tipo"]
				if action == "servir":
					ServiceLog.arrival(w, sim.minutes)
				if action == "recoger_mesa":
					action = "limpiar_mesa"
				w.task["fase"] = "atender"
				w.task["tiempo"] = WAITER_ACTION_TIME[action] / w.speed_factor()
		"atender":
			w.task["tiempo"] -= dt
			if w.task["tiempo"] <= 0.0:
				finish(w)
		"llevar":
			if w.mover.arrived():
				end_task(w)


func finish(w) -> void:
	var g: CustomerGroup = w.task.get("grupo")
	match w.task["tipo"]:
		"pedido":
			g.service_scores.append(w.effective_trato())
			sim._take_order(g)
		"servir":
			# Solo se manda repetir a cocina un plato que de verdad se cocine.
			if drops_plate(w) and not sim.customers.orders.direct(g.dishes[0]) \
					and (g.items.is_empty() or not sim.customers.orders.from_display(g.items[0])):
				# Se repite el plato: vuelve a la cocina y el suelo queda manchado.
				var who: String = w.nombre if w is StaffMember else "ti"
				sim.announcement.emit("¡A %s se le ha caído un plato!" % who if who != "ti" else "¡Se te ha caído un plato!", w.mover.last_cell)
				g.food_quality_sum -= g.food_quality_sum / maxf(1.0, float(g.dishes_ready))
				g.dishes_ready -= 1
				g.ready_since = -1.0
				sim.kitchen.clear_pass(g, 1)
				sim.dishware.cancel_tray(g, true)
				sim.day_stats["platos_tirados"] += 1
				sim.kitchen.repeat_dish(g, g.dishes[0])
				g.mood_bonus -= 0.08
				sim._add_stain_near(w.mover.last_cell)
				sim.service_event.emit("plato_caido", w.mover.last_cell)
				if w is StaffMember:
					sim.staff_life.add_moment(w, "plato_caido")
			else:
				g.service_scores.append(w.effective_trato())
				sim._serve(g)
		"cobrar":
			g.service_scores.append(w.effective_trato())
			sim._charge(g)
		"acomodar":
			g.service_scores.append(w.effective_trato())
			sim._seat(g)
		"recoger_mesa":
			sim.dishware.collect_table(w.task["mesa"].uid)
			w.task["mesa"].dirty = false
		"lavar":
			sim.dishware.finish(w.task)
		"fregar":
			sim.stains.erase(w.task["celda"])
		"guardar":
			sim.pantry.put_away(w.task["caja"])
		"cocinar":
			sim.kitchen.manager_put_on_fire()
			if sim.kitchen.manager_next_prep(w):
				return
		"barra":
			g.service_scores.append(w.effective_trato())
			sim._serve_bar(g)
		"limpiar_barra":
			sim.dishware.collect_bar()
			if not w.task.get("solo_retirar", false):
				sim.bar_dirty = 0
		"limpiar_bano":
			sim.wc_dirt[w.task["sala_id"]] = 0
			sim.rooms_changed.emit()
	if w is StaffMember and CLIENT_TASKS.has(w.task["tipo"]):
		sim.staff_life.on_client_contact(w)
	end_task(w)


func end_task(w) -> void:
	var g: CustomerGroup = w.task.get("grupo")
	if w.task.get("tipo") == "lavar":
		sim.dishware.cancel(w.task)
	if g != null and g.waiter == w:
		sim.dishware.cancel_tray(g)
		g.waiter = null
		# Si iba a acompañarles y no llegó a hacerlo, la mesa vuelve a quedar libre.
		if w.task["tipo"] == "acomodar" and g.state in [CustomerGroup.State.LLEGANDO, CustomerGroup.State.EN_COLA] and g.table != null:
			g.table.group = null
			g.table = null
	if sim.bar_cleaner == w:
		sim.bar_cleaner = null
	for room_id in sim.wc_cleaning.keys():
		if sim.wc_cleaning[room_id] == w:
			sim.wc_cleaning.erase(room_id)
	var table = w.task.get("mesa")
	if table != null and table.cleaner == w:
		table.cleaner = null
	var cell = w.task.get("celda")
	if cell != null and sim.stains.has(cell) and sim.stains[cell] == w:
		sim.stains[cell] = null
	if w.task.has("caja") and is_same(w.task["caja"]["quien"], w):
		w.task["caja"]["quien"] = null
	if w.task.has("tanda"):
		sim.prepared.abandon(w.task["tanda"])  # La deja a medias: los ingredientes vuelven.
	w.task = {}
	if w is StaffMember:
		# Al terminar, piensa enseguida qué hacer después.
		w.next_think = minf(w.next_think, sim.minutes)


## ¿Se le cae el plato a quien sirve? Más probable con prisa, desanimado o agotado, y según su
## carácter (el torpe, más; el perfeccionista, mucho menos).
func drops_plate(w) -> bool:
	var chance := 0.03
	if w is StaffMember:
		if w.now < w.rushed_until:
			chance += 0.05
		if w.moral < 40.0:
			chance += 0.03
		if w.needs.value("energia") < 20.0:
			chance += 0.02
		chance *= w.trait_factor("caidas")
	return sim.rng.randf() < chance
