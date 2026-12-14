class_name RestaurantSim
extends RefCounted
## Simulación del restaurante: clientes, sala, cocina, inventario y caja.
## Lógica pura: no dibuja nada. Las escenas leen su estado y escuchan sus señales.

signal day_closed(report: Dictionary)
signal group_left(group: CustomerGroup)
## El gestor ha llegado a un objeto y empieza a usarlo (p. ej. "ordenador").
signal manager_started_using(object_id: String)
## El gestor ha llegado junto a alguien y empieza a hablar: {entity, member}.
signal manager_started_talking(target: Dictionary)
## Algo que merece un aviso en pantalla (un plato que se cae, un crítico...).
signal announcement(text: String, cell: Vector2i)
## Se han comprado, movido o vendido muebles.
signal layout_changed
## Cambia el estado de una habitación (por ejemplo, unos baños se ensucian o se limpian).
signal rooms_changed
## Cambian los suelos o las paredes (solo hay que redibujar el escenario).
signal finishes_changed
## El local ha cambiado de tamaño (se ha ampliado): hay que rehacer el escenario entero.
signal local_resized

const MINUTES_PER_DAY := 24 * 60
## Hora a la que llega el pedido diario de materia prima.
const RESTOCK_HOUR := 11
## Duración (minutos, a velocidad normal) de cada acción del camarero.
const WAITER_ACTION_TIME := { "pedido": 1.5, "servir": 0.5, "cobrar": 1.5, "recoger": 0.5,
	"acomodar": 0.3, "limpiar_mesa": 1.0, "fregar": 1.5 }
## Tareas de sala y su prioridad (menor = antes).
const CANDIDATE_NAMES := ["Carmen", "Javier", "Rocío", "Álvaro", "Nuria", "Hugo", "Elena", "Iván", "Marta", "Raúl", "Irene", "Sergio", "Paula", "Diego", "Laura", "Adrián"]
const CANDIDATES_PER_DAY := 3
## Tareas de sala que se reparten entre el personal y su prioridad (menos = antes).
const WAITER_PRIORITY := { "servir": 0, "cobrar": 1, "acomodar": 2, "cocinar": 2.5, "pedido": 3,
	"recoger_mesa": 4, "fregar": 5, "barra": 2, "limpiar_barra": 6, "limpiar_bano": 5.5 }
## Cuando cocina el gestor, cada plato pasa por tres pasos: preparar (cortar, sofreír: con
## él delante), hacerse solo en el fuego/horno/plancha y recogerlo al terminar.
## Parte del tiempo de un plato que es de preparación (el resto se hace solo).
const PREP_SHARE := 0.15
## Preparar seguido el mismo plato va más rápido (todo a mano y los ingredientes sacados).
const BATCH_PREP_FACTOR := 0.6
## Minutos que aguanta un plato terminado en el fuego antes de empezar a pasarse...
const COOK_GRACE := 4.0
## ...puntos de calidad que pierde por cada minuto de más...
const OVERDONE_PENALTY := 3.0
## ...y minutos tras terminar en los que se quema y hay que repetirlo.
const BURN_AFTER := 14.0
## Distancia (casillas) al fogón desde la que el gestor recoge un plato terminado.
const COLLECT_DISTANCE := 2.0
## Los pedidos a proveedores llegan a esta hora; una hora antes se avisa si falta hacerlo.
const ORDER_REMINDER_HOUR := RESTOCK_HOUR - 1
## Lo máximo que se puede ahorrar de tiempo de cocina con equipo.
const MAX_KITCHEN_SPEED := 0.25
const CLEANING_TASKS := ["recoger_mesa", "fregar", "limpiar_barra", "limpiar_bano"]
## Manchas en el suelo como mucho (y cuánto restan a la limpieza cada una).
const MAX_STAINS := 12
const REGULAR_NAMES := ["Don Ramón", "Doña Encarna", "Pepe el del quiosco", "Sofía", "Tomás", "Luisa"]
## Lo que cuesta la tarta de cumpleaños que invita la casa.
const CAKE_COST := 6.0
## Energía del gestor: lo que gasta por minuto según lo que hace, y lo que da un café.
const ENERGY_DRAIN := { "base": 0.025, "andando": 0.025, "trabajando": 0.045 }
const COFFEE_MINUTES := 2.0
const COFFEE_ENERGY := 35.0
## Tráfico: si alguien no puede avanzar, cada tanto busca otro camino; si sigue
## atascado, se aparta a un lado; y como último recurso pasa igualmente.
const REPLAN_EVERY := 0.5
const SIDESTEP_AFTER := 1.5
const GHOST_AFTER := 4.0
## Veces que alguien vuelve a la misma casilla de camino a su destino (cediendo el paso una y
## otra vez) tras las que pasa como en un cruce forzado.
const LOOP_GHOST_AT := 8
## Lo que se recupera al vender un mueble (lo comprado en la misma reforma se devuelve entero).
const RESALE_FRACTION := 0.5
## Habitaciones: lo que se paga por una copa en la barra, minutos en el ropero y en el baño.
const BAR_DRINK_PRICE := 3.2
## Barra: lo que tarda en servir y en limpiarse, y cuánto ensucian las copas.
const BAR_SERVE_TIME := 1.0
const BAR_CLEAN_TIME := 1.5
const BAR_CLEAN_AT := 6
const BAR_MAX_DIRT := 12
## Baños: cada uso los ensucia; sucios se limpian y, del todo, quedan fuera de servicio.
const WC_CLEAN_AT := 4
const WC_MAX_DIRT := 8
const WC_CLEAN_TIME := 2.0
## Minutos esperando un puesto libre en los baños antes de enfadarse.
const WC_PATIENCE := 8.0
const COAT_TIME := 0.5
const WC_MIN_TIME := 1.2
const WC_MAX_TIME := 2.4
## Horas de última entrada que puede elegir el gestor (24 = hasta medianoche).
const CLOSING_OPTIONS: Array[int] = [21, 22, 23, 24]
## Lo que pesa el ruido (personas × minutos tras la hora de silencio) en las quejas.
const NOISE_K := 0.00025
## Días sin quejas tras los que la policía olvida los avisos anteriores.
const NOISE_MEMORY_DAYS := 7
## Limpieza por debajo de la cual un inspector pone pegas.
const INSPECTION_MIN_CLEAN := 55.0

var layout: RestaurantLayout
var recipes: Dictionary
var ingredients: Dictionary
## receta_id -> precio de venta
var menu: Dictionary = {}
var staff: Array[StaffMember] = []
var manager: Manager
var groups: Array[CustomerGroup] = []
## Platos pendientes de empezar: [{grupo, receta}]
var kitchen_queue: Array[Dictionary] = []
var inventory := Inventory.new()
var finances: Finances
var demand: Demand
## Reputación de 0 a 1. Hace que venga más o menos gente.
var reputation := 0.5
var opening_hour: int
var last_entry_hour: int
## Planificador semanal: qué días y a qué horas se abre. opening_hour, last_entry_hour y
## open_today son los de hoy.
var schedule: Schedule
var open_today := true
## Pedidos a proveedores: con pedido automático (o alguien de Compras) llegan solos cada día;
## si no, el gestor tiene que hacerlos desde el ordenador antes de la hora de entrega.
var automatic_orders := true
var order_placed := false
var fixed_costs: Dictionary
## Local comprado al empezar ({id, nombre, precio, tasas_dia}); vacío si no se compró.
var property_local: Dictionary = {}
## Licencia de obras para ampliar el local: {estado: "" | "tramite" | "aprobada" | "denegada",
## dia_respuesta, dia_reintento, motivo}.
var license: Dictionary = { "estado": "" }
## Gente que busca trabajo (se renueva cada día): {nombre, velocidad, trato, habilidad, salario_dia}.
var candidates: Array[Dictionary] = []
## Suciedad de la barra (sube con cada copa servida) y quién la está limpiando.
var bar_dirty := 0
var bar_cleaner = null
## Suciedad de cada baño (id de la habitación -> usos desde la última limpieza) y quién lo limpia.
var wc_dirt: Dictionary = {}
var wc_cleaning: Dictionary = {}
var _warned_no_drinks := false
var _next_staff_id := 100
var _hiring_rng := RandomNumberGenerator.new()
var stock_targets: Dictionary
## Raciones de cada plato de la carta para las que se compra en cada pedido.
var portions := DEFAULT_PORTIONS
## Resumen de los últimos días (el más reciente al final): {dia, ingresos, gastos,
## beneficio, clientes, reputacion}.
var history: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
## Reloj absoluto en minutos de juego.
var minutes := 0.0
var day_stats: Dictionary = {}
## Manchas en el suelo: celda -> quien la está limpiando (o null).
var stains: Dictionary = {}
## Veces que alguien ha tenido que "atravesar" a otro por un atasco imposible.
var forced_passes := 0
## Quien está cediendo el paso en un pasillo estrecho: clave -> minuto hasta el que espera.
var _yield_until := {}
## Barrio donde está el local ({} si la partida no usa barrios) y sus vecinos.
var barrio: Dictionary = {}
var population: Population = null
## Cuánto se paga normalmente en el barrio respecto al precio de mercado (1 = normal).
var price_level := 1.0
## Restaurantes rivales del barrio (null si la partida no usa barrios).
var competition: Competition = null
## Lo que se ve el local desde la calle (1 = normal; calle principal o esquina, más).
var visibility := 1.0
## Toldo, cartel y puerta de la calle (ver Facade).
var facade: Facade
## Normativa del barrio: licencia, hora de silencio, quejas, inspecciones y multas.
var rules: Dictionary = {}
## Última hora de entrada que permite la licencia del barrio.
var legal_last_entry := 24
## Quejas por ruido recientes (la primera es solo un aviso) y día de la última.
var noise_strikes := 0
var _last_noise_day := -100
## Ruido acumulado en la hora actual (personas × minutos tras la hora de silencio).
var _noise := 0.0
## Minuto (absoluto) en que pasará hoy un inspector, o -1 si hoy no viene nadie.
var _inspection_minute := -1.0
## Problemas por los que un inspector ya ha avisado (la próxima vez, multa).
var _inspection_warnings: Dictionary = {}
## Reparto de la clientela con los rivales, recalculado cada hora: {vecinos, de_paso}.
var market: Dictionary = {}
var _market_hour := -1
## Modo libre del modo construcción: los muebles no cuestan nada.
var free_build := false
## Muebles comprados en la reforma actual (uid -> precio pagado): se devuelven enteros.
var _bought_this_session := {}
var _next_group_id := 1


## data: {ingredients, recipes, start, demand} tal y como los carga GameData.
func _init(data: Dictionary, start_minutes: float, random_seed: int = -1) -> void:
	if random_seed >= 0:
		rng.seed = random_seed
	else:
		rng.randomize()
	ingredients = data["ingredients"]
	recipes = data["recipes"]
	var start: Dictionary = data["start"]
	layout = RestaurantLayout.new(start["local"], data.get("muebles", {}), data.get("acabados", {}))
	demand = Demand.new(data["demand"])
	finances = Finances.new(float(start["dinero_inicial"]))
	opening_hour = int(start["hora_apertura"])
	last_entry_hour = int(start["ultima_entrada"])
	fixed_costs = start["costes_fijos_dia"].duplicate()
	if data.has("barrio"):
		# El barrio decide quién vive cerca, cuánta gente pasa, el alquiler y los precios normales.
		barrio = data["barrio"]
		demand = Demand.new(barrio)
		fixed_costs["alquiler"] = float(barrio["alquiler_dia"])
		price_level = float(barrio["nivel_precios"])
		population = Population.new(barrio, data["perfiles"], data["rasgos"], rng)
		competition = Competition.new(barrio.get("competencia", []), data["perfiles"])
		rules = barrio.get("normativa", {})
		legal_last_entry = int(rules.get("ultima_entrada_max", 24))
		# Se empieza respetando la licencia; alargar el horario es decisión del gestor.
		last_entry_hour = mini(last_entry_hour, legal_last_entry)
	schedule = Schedule.new(opening_hour, last_entry_hour)
	automatic_orders = not data.get("pedidos_manuales", false)
	if data.has("local_comprado"):
		# Un local en propiedad no paga alquiler, sino tasas e impuestos.
		property_local = data["local_comprado"]
		fixed_costs.erase("alquiler")
		fixed_costs["tasas"] = float(property_local["tasas_dia"])
		visibility = float(property_local.get("visibilidad", 1.0))
	facade = Facade.new(data.get("fachada", {}))
	if not data.has("local_comprado"):
		facade.set_ready_made()  # El restaurante de siempre ya trae toldo y cartel.
	stock_targets = start["stock_objetivo"].duplicate()
	for item in start["carta"]:
		menu[item["receta"]] = float(item["precio"])
	for d in start["personal"]:
		staff.append(StaffMember.new(d, staff.size() + 1, layout.waiter_homes[0]))
	assign_homes(true)
	refresh_candidates()
	manager = Manager.new(layout.manager_home)
	minutes = start_minutes
	_reset_day_stats()
	_apply_today_schedule()
	_plan_inspection()
	if not data.get("pedidos_manuales", false):
		_restock()  # En un local nuevo la despensa empieza vacía.


func update(dt: float) -> void:
	var previous := minutes
	minutes += dt
	if _crossed(previous, minutes, ORDER_REMINDER_HOUR * 60) and not ordering_automatic() and not order_placed and _stock_is_low():
		announcement.emit("Falta hacer el pedido a los proveedores: llegan a las %02d:00" % RESTOCK_HOUR, manager.mover.last_cell)
	if _crossed(previous, minutes, RESTOCK_HOUR * 60):
		_deliver_order()
	_spawn_customers(dt)
	_update_groups(dt)
	_update_waiters(dt)
	_update_cooks(dt)
	_update_manager_dishes(dt)
	_update_staff_mood(dt)
	_update_manager(dt)
	_update_rules(previous, dt)
	groups = groups.filter(func(g: CustomerGroup): return g.state != CustomerGroup.State.FUERA)
	if _crossed(previous, minutes, 0):
		_close_day()


func day() -> int:
	return int(minutes) / MINUTES_PER_DAY


func hour() -> int:
	return (int(minutes) % MINUTES_PER_DAY) / 60


func is_open_for_new_customers() -> bool:
	return open_today and not menu.is_empty() and hour() >= opening_hour and hour() < last_entry_hour \
			and layout.missing_essentials().is_empty()


## Pone en marcha el horario de hoy según el planificador.
func _apply_today_schedule() -> void:
	var d := schedule.day(Calendar.weekday(day()))
	open_today = d["abierto"]
	opening_hour = int(d["desde"])
	last_entry_hour = int(d["hasta"])


## Cambia el horario de un día de la semana (0 = lunes) y lo aplica si es hoy.
func set_schedule_day(weekday: int, open: bool, from_hour: int, last_entry: int) -> void:
	schedule.set_day(weekday, open, from_hour, last_entry)
	_apply_today_schedule()


## Lo que se espera ese día (grupos en reputación media), con el horario del planificador.
func expected_day_flow(day_index: int) -> float:
	var d := schedule.day(Calendar.weekday(day_index))
	if not d["abierto"]:
		return 0.0
	return demand.day_total(day_index, int(d["desde"]), int(d["hasta"]))


func waiters() -> Array[StaffMember]:
	return staff.filter(func(s: StaffMember): return s.puesto == StaffMember.ROLE_WAITER)


func cooks() -> Array[StaffMember]:
	return staff.filter(func(s: StaffMember): return s.puesto == StaffMember.ROLE_COOK)


func customers_inside() -> int:
	var n := 0
	for g in groups:
		if g.state != CustomerGroup.State.SALIENDO:
			n += g.size
	return n


func average_stars() -> float:
	return 1.0 + reputation * 4.0


## Quien está parado sin hacer nada en `cell` se aparta a una casilla libre de al lado
## que no esté en el camino de `requester`.
func _ask_to_move_aside(cell: Vector2i, requester_key: String, requester: Mover) -> void:
	for a in agents():
		var other: Mover = a[0]
		if a[1] == requester_key or other.last_cell != cell or not other.arrived() or not _is_idle(a[1]):
			continue
		var in_the_way := requester.path.slice(0, 4)
		in_the_way.append(requester.last_cell)
		var sides: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
				Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
		for d in sides:
			var c := cell + d
			if layout.can_stand(c) and not in_the_way.has(c) and cell_free_for(c, a[1]) \
					and not layout.find_path(cell, c).is_empty() and layout.find_path(cell, c).size() == 2:
				other.go_to(layout, c)
				return
		# Sin hueco al lado (pasillo estrecho): busca uno más lejos, fuera de su camino.
		if _step_aside_from(other, a[1], requester):
			other.goal = other.path.back()
		return


## ¿Está esa persona parada sin nada que hacer (y por tanto puede apartarse)?
func _is_idle(key: String) -> bool:
	if key == "m":
		return manager.state == Manager.State.LIBRE
	if key.begins_with("s"):
		for s in staff:
			if "s%d" % s.id == key:
				return s.puesto == StaffMember.ROLE_WAITER and s.task.is_empty() and not s.talking
	return false


# --- Gestor -----------------------------------------------------------------

func order_manager_walk(cell: Vector2i) -> void:
	_end_talk()
	_stop_manager_work()
	# Si se toca un mueble, va a la casilla libre más cercana.
	if not layout.can_stand(cell) and cell.x >= 0:
		cell = layout.nearest_free_cell(cell, manager.mover.last_cell)
	manager.walk_to(layout, cell, cells_taken_by_others("m"))


func order_manager_use(object_id: String) -> void:
	if not layout.objects.has(object_id):
		announcement.emit("Aquí ya no hay %s" % object_id, manager.mover.last_cell)
		return
	_end_talk()
	_stop_manager_work()
	manager.go_use(layout, object_id, cells_taken_by_others("m"))


## Ir a hablar con alguien: entity es un CustomerGroup (con el índice del miembro) o un
## StaffMember.
func order_manager_talk(entity, member: int = 0) -> void:
	_end_talk()
	_stop_manager_work()
	var target := { "entity": entity, "member": member }
	var cell = person_cell(target)
	if cell != null:
		manager.go_talk(layout, target, cell, cells_taken_by_others("m"))


## El gestor deja lo que estaba haciendo (levantarse, terminar la conversación).
func stop_manager() -> void:
	_end_talk()
	manager.stop()


## El gestor hace él mismo una tarea de sala: {tipo, grupo|mesa|celda}.
func order_manager_task(task: Dictionary) -> void:
	if manager.exhausted():
		announcement.emit("Estás demasiado cansado para trabajar: tómate un café", manager.mover.last_cell)
		return
	_end_talk()
	_stop_manager_work()
	manager.stop()
	start_task(manager, task)
	manager.state = Manager.State.TRABAJANDO


## Trabajo continuo del gestor: "sala" (atender mesas), "limpieza" o "" (dejarlo).
func set_manager_covering(mode: String) -> void:
	if mode != "" and manager.exhausted():
		announcement.emit("Estás demasiado cansado para trabajar: tómate un café", manager.mover.last_cell)
		return
	_end_talk()
	_stop_manager_work()
	manager.stop()
	manager.covering = mode


func order_manager_clean_table(table: RestaurantLayout.Table) -> void:
	if table.dirty and table.cleaner == null:
		order_manager_task({ "tipo": "recoger_mesa", "mesa": table })


func order_manager_mop(cell: Vector2i) -> void:
	if stains.has(cell) and stains[cell] == null:
		order_manager_task({ "tipo": "fregar", "celda": cell })


func _stop_manager_work() -> void:
	if not manager.task.is_empty():
		_end_waiter_task(manager)
	manager.covering = ""


## Celda donde está una persona ({entity, member}), o null si ya no está en el local.
func person_cell(target: Dictionary):
	var e = target["entity"]
	if e is StaffMember:
		return e.mover.last_cell if staff.has(e) else null
	if e is CustomerGroup:
		if not groups.has(e) or e.state == CustomerGroup.State.FUERA:
			return null
		return e.members[target["member"]].last_cell
	return null


# --- Tráfico: nadie atraviesa a nadie ---------------------------------------------

## Todas las personas que se mueven por el local: [mover, clave]. Los miembros de un
## mismo grupo comparten clave y pueden ir juntos.
func agents() -> Array:
	var list := [[manager.mover, "m"]]
	for s in staff:
		list.append([s.mover, "s%d" % s.id])
	for g in groups:
		for m in g.members:
			list.append([m, "g%d" % g.id])
	return list


## Casillas ocupadas (o reservadas al ir de camino) por todos menos `key`.
func cells_taken_by_others(key: String) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for a in agents():
		if a[1] != key:
			cells.append_array(a[0].occupied_cells())
	return cells


## ¿Puede `key` entrar en la casilla? La entrada/salida de la calle no cuenta.
## `swap_from`: si se indica, se permite cruzarse con quien quiere ir justo a esa casilla
## (dos personas que se encuentran de frente se intercambian el sitio).
func cell_free_for(cell: Vector2i, key: String, swap_from: Variant = null) -> bool:
	if cell == layout.spawn_cell or _is_street_door(cell):
		return true
	for a in agents():
		if a[1] == key:
			continue
		var other: Mover = a[0]
		if not other.occupied_cells().has(cell):
			continue
		if swap_from != null and other.is_moving() and other.last_cell == cell and other.path[0] == swap_from:
			continue
		return false
	return true


## ¿Cortaría el paso en diagonal de `from` a `to` al de alguien que hace la diagonal
## contraria? (no pisarían la misma casilla, pero se atravesarían por el medio)
func crosses_diagonal(from: Vector2i, to: Vector2i, key: String) -> bool:
	var d := to - from
	if d.x == 0 or d.y == 0:
		return false
	var corner_a := from + Vector2i(d.x, 0)
	var corner_b := from + Vector2i(0, d.y)
	for a in agents():
		if a[1] == key:
			continue
		var other: Mover = a[0]
		if other.is_moving() and not other.at_center():
			if (other.last_cell == corner_a and other.path[0] == corner_b) or (other.last_cell == corner_b and other.path[0] == corner_a):
				return true
	return false


## ¿Es la casilla de la puerta de la calle? Ahí se puede coincidir con otro: la puerta de
## un solar es de una sola casilla y quien se quede parado en ella no debe cerrar el local.
func _is_street_door(cell: Vector2i) -> bool:
	return layout.open_plan and cell.x == layout.reception_cell.x and layout.door_rows.has(cell.y)


## Hace caminar a alguien respetando a los demás y resolviendo atascos.
func _walk(m: Mover, key: String, dt: float) -> void:
	# Ya está donde iba de verdad (tras esperar al lado de su sitio).
	if m.detour_to == m.last_cell and m.path.is_empty():
		m.detour_to = Mover.NO_DETOUR
		m.goal = m.last_cell
	if m.arrived():
		m.wait_time = 0.0
		m.reset_visits()
		return
	var before := m.pos
	if m.is_moving():
		m.step(dt, func(c: Vector2i) -> bool:
			return cell_free_for(c, key, m.last_cell if m.ghost else null) and not crosses_diagonal(m.last_cell, c, key))
	if m.count_visit() >= LOOP_GHOST_AT and not m.ghost:
		m.go_to(layout, m.goal)
		m.ghost = true
		m.reset_visits()
		forced_passes += 1
	if m.pos != before:
		m.wait_time = 0.0
		return
	var previous := m.wait_time
	m.wait_time += dt
	# Quien esté parado sin hacer nada en medio se aparta en cuanto alguien quiere pasar.
	if m.blocked and not m.path.is_empty():
		_ask_to_move_aside(m.path[0], key, m)
	if floori(m.wait_time / REPLAN_EVERY) != floori(previous / REPLAN_EVERY):
		_unblock(m, key)


func _unblock(m: Mover, key: String) -> void:
	# Está esperando en un hueco a que pase quien venía de frente.
	if _yield_until.get(key, -1.0) > minutes:
		return
	var others := cells_taken_by_others(key)
	# Su destino de verdad (aunque ahora espere al lado).
	var real := m.detour_to if m.detour_to != Mover.NO_DETOUR else m.goal
	var goal := real
	# Si alguien está parado justo en su destino (y no es una silla), vale la de al lado,
	# pero se acuerda de adónde iba para seguir en cuanto quede libre.
	if others.has(goal) and goal != layout.spawn_cell and not layout.is_sittable(goal):
		goal = layout.nearest_free_cell(goal, m.last_cell, others)
	if m.wait_time >= GHOST_AFTER and not m.ghost:
		if m.path.is_empty():
			m.go_to(layout, real)
		m.ghost = true
		forced_passes += 1
		return
	if m.try_go_to(layout, goal, others) and (m.path.is_empty() or cell_free_for(m.path[0], key)):
		m.detour_to = real if goal != real else Mover.NO_DETOUR
		return
	# Cara a cara en un pasillo estrecho: uno cede el paso (si no, los dos retroceden y
	# avanzan a la vez sin fin). Cede quien tiene menos prioridad: se mete en un hueco
	# fuera del camino del otro y espera un poco.
	if m.wait_time >= SIDESTEP_AFTER and m.at_center() and not m.path.is_empty():
		var blocker := _agent_in(m.path[0], key)
		if not blocker.is_empty() and _head_on(m, blocker[0]):
			if not _has_way(key, blocker[1]):
				if _step_aside_from(m, key, blocker[0]):
					_yield_until[key] = minutes + 1.5
				return
			# Tiene preferencia: espera a que el otro se aparte.
			return
	if m.path.is_empty():
		m.go_to(layout, goal)
	# Si quien le corta el paso está parado sin hacer nada, le pide que se aparte.
	if not m.path.is_empty():
		_ask_to_move_aside(m.path[0], key, m)
	if m.wait_time >= SIDESTEP_AFTER and m.at_center():
		# Atasco cara a cara: se aparta a una casilla libre de al lado.
		var sides: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		# Barajadas con el generador de la partida (para que todo sea reproducible).
		for i in range(sides.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp := sides[i]
			sides[i] = sides[j]
			sides[j] = tmp
		for d in sides:
			var c := m.last_cell + d
			if layout.can_stand(c) and cell_free_for(c, key) and not others.has(c) and not layout.find_path(c, m.goal).is_empty():
				m.path.clear()
				m.path.append(c)
				return


## Quién (de los demás) ocupa esa casilla: [mover, clave] o [].
func _agent_in(cell: Vector2i, key: String) -> Array:
	for a in agents():
		if a[1] != key and a[0].occupied_cells().has(cell):
			return a
	return []


## ¿Van de frente? (el otro quiere pasar por donde está `m`)
func _head_on(m: Mover, other: Mover) -> bool:
	return other.path.has(m.last_cell) or (other.blocked and not other.path.is_empty() and other.path[0] == m.last_cell)


## ¿Tiene `key` preferencia de paso sobre `other_key`? Personal > gestor > clientes.
func _has_way(key: String, other_key: String) -> bool:
	var rank := { "s": 3, "m": 2, "g": 1 }
	var a: int = rank.get(key[0], 0)
	var b: int = rank.get(other_key[0], 0)
	return a > b if a != b else key < other_key


## Busca la casilla libre más cercana que no esté en el camino de `other` y va hacia ella.
func _step_aside_from(m: Mover, key: String, other: Mover) -> bool:
	var in_the_way := {}
	for c in other.path:
		in_the_way[c] = true
	in_the_way[other.last_cell] = true
	in_the_way[other.goal] = true
	var came_from := { m.last_cell: m.last_cell }
	var frontier: Array[Vector2i] = [m.last_cell]
	while not frontier.is_empty():
		var c: Vector2i = frontier.pop_front()
		# No vale un rincón sin salida (rodeado de sillas y muebles): se quedaría encerrado.
		if c != m.last_cell and not in_the_way.has(c) and not layout.find_path(c, m.goal).is_empty():
			var route: Array[Vector2i] = []
			while c != m.last_cell:
				route.push_front(c)
				c = came_from[c]
			m.path = route
			m.wait_time = 0.0
			return true
		if Vector2(c - m.last_cell).length() > 8.0:
			continue
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if came_from.has(n) or not layout.can_step(c, n) or n == layout.spawn_cell:
				continue
			if n != other.last_cell and cell_free_for(n, key):
				came_from[n] = c
				frontier.append(n)
	return false


## Cansancio del gestor: se gasta energía, el café la recupera y agotado no puede trabajar.
func _update_manager_energy(dt: float) -> void:
	var m := manager
	var drain: float = ENERGY_DRAIN["base"]
	if m.state == Manager.State.TRABAJANDO:
		drain += ENERGY_DRAIN["trabajando"]
	elif m.mover.is_moving():
		drain += ENERGY_DRAIN["andando"]
	if m.state == Manager.State.USANDO and m.using == "cafetera":
		drain = 0.0
		m.coffee_left -= dt
		if m.coffee_left <= 0.0:
			m.energy = minf(100.0, m.energy + COFFEE_ENERGY)
			m.stop()
	var was_ok := not m.exhausted()
	m.energy = maxf(0.0, m.energy - drain * dt)
	m.mover.speed = Mover.BASE_SPEED * m.speed_factor()
	if was_ok and m.exhausted():
		_stop_manager_work()
		if m.state == Manager.State.TRABAJANDO:
			m.state = Manager.State.LIBRE
		announcement.emit("Estás agotado: tómate un café para recuperarte", m.mover.last_cell)


func _update_manager(dt: float) -> void:
	_update_manager_energy(dt)
	# Trabajando en sala (una tarea suelta o atendiendo/limpiando de continuo).
	if manager.state == Manager.State.TRABAJANDO or (manager.state == Manager.State.LIBRE and manager.covering != ""):
		_walk(manager.mover, "m", dt)
		if manager.task.is_empty() and manager.covering != "":
			manager.state = Manager.State.TRABAJANDO if _assign_waiter_task(manager, _manager_tasks()) else Manager.State.LIBRE
		elif not manager.task.is_empty():
			if manager.covering == "todo":
				_preempt_cleaning(manager)
				_preempt_for_dishes(manager)
			_progress_waiter_task(manager, dt)
		if manager.task.is_empty() and manager.state == Manager.State.TRABAJANDO and manager.covering == "":
			manager.state = Manager.State.LIBRE
		return
	# Si le han pedido paso estando libre, se aparta.
	if manager.state == Manager.State.LIBRE and manager.mover.is_moving():
		_walk(manager.mover, "m", dt)
		return
	var target: Dictionary = manager.talk_target
	if manager.state == Manager.State.HABLANDO:
		target = manager.talking_to
		if person_cell(target) == null:
			stop_manager()
			manager.notice = "Se ha ido"
			return
	var can_enter := func(c: Vector2i) -> bool:
		return cell_free_for(c, "m") and not crosses_diagonal(manager.mover.last_cell, c, "m")
	var event := manager.step(dt, layout, cells_taken_by_others("m"), can_enter,
			person_cell(target) if not target.is_empty() else null)
	if event.has("usar"):
		if event["usar"] == "cafetera":
			manager.coffee_left = COFFEE_MINUTES
		manager_started_using.emit(event["usar"])
	elif event.has("hablar"):
		var who = event["hablar"]["entity"]
		if who is StaffMember:
			who.talking = true
		manager_started_talking.emit(event["hablar"])


## Qué tareas hace el gestor según lo que se haya puesto a hacer.
func _manager_tasks() -> Array:
	match manager.covering:
		"limpieza":
			return CLEANING_TASKS
		"cocina":
			return ["cocinar"]
		"todo":
			return ["servir", "cobrar", "acomodar", "pedido", "cocinar", "barra"] + CLEANING_TASKS
	return ["servir", "cobrar", "acomodar", "pedido"]


func _end_talk() -> void:
	var who = manager.talking_to.get("entity")
	if who is StaffMember:
		who.talking = false


# --- Construcción ------------------------------------------------------------

## Empieza una reforma (al entrar en el modo construcción).
func begin_build_session() -> void:
	_bought_this_session.clear()


func furniture_price(tipo: String) -> float:
	return float(layout.catalog.get(tipo, {}).get("precio", 0.0))


## Celdas con alguien encima (no se puede poner un mueble ahí).
func people_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for a in agents():
		cells.append_array(a[0].occupied_cells())
	return cells


## ¿Se puede comprar este mueble y ponerlo aquí? "" si sí, o el motivo.
func build_problem(tipo: String, cell: Vector2i, rot: int) -> String:
	if not free_build and finances.money < furniture_price(tipo):
		return "No hay dinero suficiente"
	return layout.placement_problem(tipo, cell, rot, -1, people_cells())


func buy_furniture(tipo: String, cell: Vector2i, rot: int, variant: String = "") -> String:
	var problem := build_problem(tipo, cell, rot)
	if problem != "":
		return problem
	var price := 0.0 if free_build else furniture_price(tipo)
	if price > 0.0:
		finances.spend("muebles", price)
	var uid := layout.add_furniture(tipo, cell, rot, variant)
	_bought_this_session[uid] = price
	_after_layout_change()
	return ""


## Un mueble que no se puede tocar ahora mismo (una mesa con gente...): el motivo, o "".
func furniture_locked(uid: int) -> String:
	var def: Dictionary = layout.catalog.get(layout.furniture_by_uid(uid).get("tipo", ""), {})
	if (def.get("puesto", false) or def.get("pase", false)) and (not groups.is_empty() or not kitchen_queue.is_empty()):
		return "No se puede tocar la cocina con clientes dentro"
	var t := layout.table_for(uid)
	if t != null:
		if t.group != null:
			return "Hay clientes en esta mesa"
		if t.cleaner != null:
			return "La están recogiendo"
	return ""


func move_problem(uid: int, cell: Vector2i, rot: int) -> String:
	var f := layout.furniture_by_uid(uid)
	if f.is_empty():
		return "Ese mueble ya no está"
	var locked := furniture_locked(uid)
	if locked != "":
		return locked
	return layout.placement_problem(f["tipo"], cell, rot, uid, people_cells())


func move_furniture(uid: int, cell: Vector2i, rot: int, variant = null) -> String:
	var problem := move_problem(uid, cell, rot)
	if problem != "":
		return problem
	if variant != null:
		layout.furniture_by_uid(uid)["variante"] = String(variant)
	layout.move_furniture(uid, cell, rot)
	_after_layout_change()
	return ""


## Lo que se recupera al vender este mueble.
func resale_value(uid: int) -> float:
	if _bought_this_session.has(uid):
		return _bought_this_session[uid]
	var f := layout.furniture_by_uid(uid)
	if f.is_empty() or free_build:
		return 0.0
	return roundf(furniture_price(f["tipo"]) * RESALE_FRACTION)


func sell_problem(uid: int) -> String:
	var locked := furniture_locked(uid)
	if locked != "":
		return locked
	var f := layout.furniture_by_uid(uid)
	if f.is_empty():
		return "Ese mueble ya no está"
	if layout.catalog[f["tipo"]].get("tipo", "") == "mesa" and layout.tables.size() <= 1:
		return "Necesitas al menos una mesa"
	return ""


func sell_furniture(uid: int) -> String:
	var problem := sell_problem(uid)
	if problem != "":
		return problem
	var value := resale_value(uid)
	if value > 0.0:
		finances.earn("venta_muebles", value)
	_bought_this_session.erase(uid)
	layout.remove_furniture(uid)
	_after_layout_change()
	return ""


## Lo que cuesta pintar estas casillas con este material (solo las que cambian).
func floor_paint_cost(cells: Array, material: String) -> float:
	var price := float(layout.floor_catalog.get(material, {}).get("precio", 0))
	return price * layout.floor_changes(cells, material).size()


## Pinta el suelo. Devuelve {problema, casillas, coste}; sin problema, ya está hecho.
func paint_floor(cells: Array, material: String) -> Dictionary:
	if not layout.floor_catalog.has(material):
		return { "problema": "Material desconocido", "casillas": 0, "coste": 0.0 }
	var changes := layout.floor_changes(cells, material)
	if changes.is_empty():
		return { "problema": "Ahí ya está puesto o no se puede pintar", "casillas": 0, "coste": 0.0 }
	var cost := 0.0 if free_build else floor_paint_cost(changes, material)
	if cost > finances.money:
		return { "problema": "No hay dinero suficiente (cuesta %d €)" % int(cost), "casillas": 0, "coste": cost }
	if cost > 0.0:
		finances.spend("suelos", cost)
	layout.set_floor(changes, material)
	finishes_changed.emit()
	return { "problema": "", "casillas": changes.size(), "coste": cost }


func wall_part_price(part: String, id: String) -> float:
	if id == "":
		return 0.0
	var group: String = { "estilo": "estilos", "abertura": "aberturas", "adorno": "adornos", "puerta": "puertas" }[part]
	return float(layout.wall_catalog.get(group, {}).get(id, {}).get("precio", 0))


## Cambia el estilo, la ventana o el adorno de un segmento de pared. "" si se hizo, o el motivo.
func change_wall(key: Vector2i, part: String, id: String) -> String:
	var problem := layout.wall_problem(key, part, id)
	if problem != "":
		return problem
	var price := 0.0 if free_build else wall_part_price(part, id)
	if price > finances.money:
		return "No hay dinero suficiente (cuesta %d €)" % int(price)
	if price > 0.0:
		finances.spend("paredes", price)
	layout.set_wall_part(key, part, id)
	finishes_changed.emit()
	return ""


## Avisa de una obra hecha desde fuera (LotBuilder): rehace caminos y acabados.
func notify_layout_changed() -> void:
	_after_layout_change()
	finishes_changed.emit()


## Tras una reforma, quien iba andando recalcula su camino con los muebles nuevos (y el
## personal va a su puesto, que puede haber cambiado: un fogón nuevo, el pase movido...).
func _after_layout_change() -> void:
	if (manager.using != "" and not layout.objects.has(manager.using)) \
			or (manager.target_object != "" and not layout.objects.has(manager.target_object)):
		manager.stop()
	assign_homes()
	for a in agents():
		var m: Mover = a[0]
		if not m.path.is_empty():
			m.go_to(layout, m.goal)
	layout_changed.emit()


# --- Personal: roles, contratar y despedir ------------------------------------

## Qué tareas de sala puede coger este empleado según su rol. Si nadie hace de acomodador
## o de limpieza, el personal de sala se ocupa también de eso. Vacío = sin límite (gestor).
func _allowed_for(w) -> Array:
	if not (w is StaffMember):
		return []
	var tasks: Array = StaffMember.ROLE_TASKS[w.rol].duplicate()
	if w.rol == "sala":
		if not _has_role("acomodador"):
			tasks.append("acomodar")
		if not _has_role("limpieza"):
			tasks.append_array(["recoger_mesa", "fregar", "limpiar_bano"])
	if tasks.is_empty():
		tasks = ["__ninguna__"]
	return tasks


func _has_role(rol: String) -> bool:
	return staff.any(func(s: StaffMember): return s.rol == rol)


## Cuántos puestos hay para cada tipo de trabajo: cocina, barra o el resto (sala...).
func staff_capacity(rol: String) -> int:
	match rol:
		"cocina":
			return layout.cook_stations.size()
		"barra":
			return layout.bar_posts().size()
	return layout.waiter_homes.size()


func _group_of(rol: String) -> String:
	return rol if rol == "cocina" or rol == "barra" else "sala"


func staff_count(rol: String, ignoring: StaffMember = null) -> int:
	var n := 0
	for s in staff:
		if s != ignoring and _group_of(s.rol) == _group_of(rol):
			n += 1
	return n


## Por qué este empleado no puede tener ese rol ("" si puede).
func role_problem(s: StaffMember, rol: String) -> String:
	if s.rol == rol:
		return "Ya hace eso"
	if staff_count(rol, s) >= staff_capacity(rol):
		match rol:
			"cocina":
				return "No hay más fogones libres"
			"barra":
				return "No hay sitio libre tras una barra que funcione"
		return "No quedan puestos de sala libres"
	return ""


func set_role(s: StaffMember, rol: String) -> String:
	var problem := role_problem(s, rol)
	if problem != "":
		return problem
	if not s.task.is_empty():
		_end_waiter_task(s)
	if s.rol == "cocina":
		# Lo que estaba cocinando vuelve a la cola.
		for t in s.tickets:
			kitchen_queue.push_front({ "grupo": t["grupo"], "receta": t["receta"] })
		s.tickets.clear()
	s.set_rol(rol)
	assign_homes()
	return ""


## Reparte los puestos: fogones a la cocina, sitios tras la barra al de la barra y
## el resto de sitios al personal de sala. Con `teleport`, aparecen ya en su puesto.
func assign_homes(teleport: bool = false) -> void:
	var idx := { "cocina": 0, "barra": 0, "sala": 0 }
	var posts := layout.bar_posts()
	for s in staff:
		var group := _group_of(s.rol)
		var cells: Array[Vector2i] = layout.cook_stations
		if group == "barra":
			cells = posts
		elif group == "sala":
			cells = layout.waiter_homes
		if cells.is_empty():
			cells = layout.waiter_homes
		s.home = cells[idx[group] % cells.size()]
		idx[group] += 1
		if teleport:
			s.mover = Mover.new(s.home, Mover.BASE_SPEED * s.speed_factor())


func candidate_salary(c: Dictionary) -> float:
	var average := (float(c["velocidad"]) + float(c["trato"]) + float(c["habilidad"])) / 3.0
	return roundf((38.0 + average * 0.85) / 5.0) * 5.0


## Gente nueva que busca trabajo hoy.
func refresh_candidates() -> void:
	candidates.clear()
	# Su propio azar, para no alterar el de la simulación.
	_hiring_rng.seed = hash([day(), staff.size(), _next_staff_id])
	var names := CANDIDATE_NAMES.duplicate()
	for i in CANDIDATES_PER_DAY:
		var name: String = names.pop_at(_hiring_rng.randi() % names.size())
		var c := {
			"nombre": name,
			"velocidad": _hiring_rng.randi_range(30, 90),
			"trato": _hiring_rng.randi_range(30, 90),
			"habilidad": _hiring_rng.randi_range(30, 90),
		}
		c["salario_dia"] = candidate_salary(c)
		candidates.append(c)


## Por qué no se puede contratar a este candidato ("" si sí).
func hire_problem(index: int) -> String:
	if index < 0 or index >= candidates.size():
		return "Ese candidato ya no está"
	var total_slots := layout.cook_stations.size() + layout.waiter_homes.size()
	if staff.size() >= total_slots:
		return "No hay más puestos: el local no da para más personal"
	return ""


## Contrata al candidato con el rol que tenga hueco (luego se cambia a gusto del gestor).
func hire(index: int) -> String:
	var problem := hire_problem(index)
	if problem != "":
		return problem
	var c: Dictionary = candidates[index]
	var rol := "sala" if staff_count("sala") < staff_capacity("sala") else "cocina"
	var member := StaffMember.new({ "nombre": c["nombre"], "puesto": StaffMember.ROLE_WAITER, "rol": rol, "velocidad": c["velocidad"],
			"trato": c["trato"], "habilidad": c["habilidad"], "salario_dia": c["salario_dia"] }, _next_staff_id, layout.spawn_cell)
	_next_staff_id += 1
	member.now = minutes
	staff.append(member)
	candidates.remove_at(index)
	assign_homes()
	member.mover = Mover.new(layout.reception_cell, Mover.BASE_SPEED * member.speed_factor())
	return ""


## Despide a un empleado (se le paga el día de hoy).
func fire(s: StaffMember) -> String:
	if not staff.has(s):
		return "Ya no trabaja aquí"
	if not s.task.is_empty():
		_end_waiter_task(s)
	for t in s.tickets:
		kitchen_queue.push_front({ "grupo": t["grupo"], "receta": t["receta"] })
	finances.spend("personal", s.salario_dia)
	staff.erase(s)
	assign_homes()
	return ""


# --- Habitaciones -------------------------------------------------------------

## Lo que cuesta crear una habitación en este rectángulo (solo la obra de la zona).
func room_cost(tipo: String, rect: Rect2i) -> float:
	return float(layout.room_types.get(tipo, {}).get("precio_casilla", 0)) * rect.size.x * rect.size.y


## Desglose de lo que costaría crear la habitación con estas opciones ({paredes, equipo,
## suelo}): la zona, el suelo a juego, el equipo básico y las paredes con su puerta.
## ¿Se rodea esta habitación con paredes y puerta al construirla? Una barra de bar, por
## ejemplo, es un espacio abierto (dato "paredes": false en habitaciones.json).
func room_has_walls(tipo: String) -> bool:
	return bool(layout.room_types.get(tipo, {}).get("paredes", true))


func room_plan_cost(tipo: String, rect: Rect2i, options: Dictionary = {}) -> Dictionary:
	var plan := { "zona": room_cost(tipo, rect), "suelo": 0.0, "equipo": 0.0, "paredes": 0.0 }
	var def: Dictionary = layout.room_types.get(tipo, {})
	if options.get("suelo", false):
		var cells: Array = []
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				cells.append(Vector2i(x, y))
		plan["suelo"] = floor_paint_cost(cells, def.get("suelo", ""))
	if options.get("equipo", false):
		var seen := {}
		for item in layout.plan_equipment(tipo, rect):
			var group: String = item.get("uno", "")
			if group != "":
				if seen.has(group):
					continue
				seen[group] = true
			plan["equipo"] += furniture_price(item["tipo"])
	if options.get("paredes", false) and room_has_walls(tipo):
		var border := WallPlan.room_border(layout, rect)
		var count: int = border["bordes"].size()
		if count > 0:
			plan["paredes"] = count * WALL_PRICE + (DOOR_PRICE - WALL_PRICE if border["puerta"] != RestaurantLayout.NONE else 0.0)
	plan["total"] = plan["zona"] + plan["suelo"] + plan["equipo"] + plan["paredes"]
	return plan


## Qué ha pasado de más al crear la última habitación (por ejemplo, que no cupieron las paredes).
var last_room_note := ""


## Crea una habitación entre dos esquinas, con lo que se pida: suelo a juego, equipo básico
## y paredes con puerta. "" si se hizo, o el motivo.
func create_room(tipo: String, a: Vector2i, b: Vector2i, options: Dictionary = {}) -> String:
	last_room_note = ""
	var rect := RestaurantLayout.rect_between(a, b)
	var problem := layout.room_problem(tipo, rect)
	if problem != "":
		return problem
	var plan := room_plan_cost(tipo, rect, options)
	if not free_build and plan["total"] > finances.money:
		return "No hay dinero suficiente (cuesta %d €)" % int(plan["total"])
	if not free_build and plan["zona"] > 0.0:
		finances.spend("obras", plan["zona"])
	var id := layout.add_room(tipo, rect)
	var room := layout.room_at(rect.position)
	var notes: Array[String] = []
	if options.get("suelo", false):
		var cells: Array = []
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				cells.append(Vector2i(x, y))
		paint_floor(cells, layout.room_types[tipo].get("suelo", "vinilico"))
	if options.get("equipo", false):
		var left := _equip_room(room)
		if left > 0:
			notes.append("no cabe todo el equipo")
	if options.get("paredes", false) and room_has_walls(tipo):
		var walled := surround_rect(rect)
		if walled != "":
			notes.append("sin paredes: " + walled.to_lower())
	last_room_note = "; ".join(notes)
	if id >= 0:
		finishes_changed.emit()
		_after_layout_change()
	return ""


## Pone el equipo básico que le falta a una habitación. Devuelve cuántas piezas no se
## pudieron poner (sin sitio, sin dinero...).
func _equip_room(room: Dictionary) -> int:
	var missing := 0
	var placed_groups := {}
	for item in layout.plan_equipment(room["tipo"], room["rect"]):
		var group: String = item.get("uno", "")
		if group != "" and (placed_groups.has(group) or not layout.furniture_in(room, item["tipo"]).is_empty()):
			continue
		if group == "" and layout.furniture_at(item["celda"]).get("tipo", "") == item["tipo"]:
			continue
		if buy_furniture(item["tipo"], item["celda"], item["rot"]) == "":
			if group != "":
				placed_groups[group] = true
		elif group == "":
			missing += 1
	return missing


## Equipa una habitación que ya existe con lo básico. "" si se hizo, o el motivo.
func equip_room_at(cell: Vector2i) -> String:
	var room := layout.room_at(cell)
	if room.is_empty():
		return "Toca dentro de una habitación"
	if layout.room_ready(room) and not layout.plan_equipment(room["tipo"], room["rect"]).any(func(i): return layout.furniture_at(i["celda"]).is_empty() and not i.has("uno")):
		return "Ya tiene todo lo básico"
	var missing := _equip_room(room)
	return "No cabe todo: faltan %d piezas" % missing if missing > 0 else ""


## Derriba la habitación que contiene esta casilla. "" si se hizo, o el motivo.
## Derriba la habitación de esta casilla con su equipo y sus paredes (RoomDemolition).
func remove_room_at(cell: Vector2i) -> String:
	var result := RoomDemolition.apply(self, RoomDemolition.plan(self, cell))
	if result == "":
		_after_layout_change()
	return result


## Precio de cada tramo de pared y de cada puerta.
const WALL_PRICE := 18.0
const DOOR_PRICE := 80.0


## Lo que cuesta poner paredes o puertas en estos bordes (solo los que cambian).
func inner_cost(edges: Array, kind: String) -> float:
	return WallPlan.changes(layout, edges, kind) * (WALL_PRICE if kind == "pared" else DOOR_PRICE)


## Construye paredes o una puerta en estos bordes (ver EdgeGrid). "" si se hizo, o el motivo.
func build_inner(edges: Array, kind: String) -> String:
	# Una puerta en la fachada de un solar es la entrada de los clientes: se lleva ahí.
	if kind == "puerta" and edges.size() == 1 and LotPlan.is_lot(layout) and WallPlan.is_facade(edges[0]) \
			and not LotPlan.is_entrance(layout, edges[0]) and layout.walls.has(edges[0]):
		return move_door(int(edges[0].y) / 2)
	var problem := WallPlan.build_problem(layout, edges, kind)
	if problem != "":
		return problem
	var cost := 0.0 if free_build else inner_cost(edges, kind)
	if cost > finances.money:
		return "No hay dinero suficiente (cuesta %d €)" % int(cost)
	if cost > 0.0:
		finances.spend("obras", cost)
	WallPlan.build(layout, edges, kind)
	_after_layout_change()
	finishes_changed.emit()
	return ""


## Tira paredes o puertas (se recupera la mitad de lo que costaron).
func demolish_inner(edges: Array) -> String:
	var gone := WallPlan.demolish(layout, edges)
	if gone.is_empty():
		return "Ahí no hay ninguna pared que se pueda tirar"
	var refund := 0.0
	for e in gone:
		refund += (WALL_PRICE if gone[e] == "pared" else DOOR_PRICE) * RESALE_FRACTION
	if refund > 0.0 and not free_build:
		finances.earn("venta_muebles", refund)
	_after_layout_change()
	finishes_changed.emit()
	return ""


## Rodea la habitación que contiene esta casilla con paredes y le pone una puerta.
func surround_room(cell: Vector2i) -> String:
	var room := layout.room_at(cell)
	if room.is_empty():
		return "Toca dentro de una habitación"
	return surround_rect(room["rect"])


## Levanta las paredes que le faltan al contorno de un rectángulo, con una puerta.
func surround_rect(rect: Rect2i) -> String:
	var border := WallPlan.room_border(layout, rect)
	var edges: Array = border["bordes"]
	if edges.is_empty():
		return "Ya está rodeada"
	var door: Vector2i = border["puerta"]
	var cost := 0.0 if free_build else edges.size() * WALL_PRICE + (DOOR_PRICE - WALL_PRICE if door != RestaurantLayout.NONE else 0.0)
	if cost > finances.money:
		return "No hay dinero suficiente (cuesta %d €)" % int(cost)
	var saved := layout.walls.duplicate(true)
	WallPlan.build(layout, edges, "pared")
	if door != RestaurantLayout.NONE:
		WallPlan.build(layout, [door], "puerta")
	if layout.accessibility_problem() != "":
		layout.walls = saved
		layout._rebuild()
		return "Cerraría el paso a otra parte del local"
	if cost > 0.0:
		finances.spend("obras", cost)
	_after_layout_change()
	finishes_changed.emit()
	return ""


# --- Licencia de obras y ampliación -------------------------------------------------

## Condiciones de la licencia en este barrio (tasa, días, probabilidad, máximos...).
func license_terms() -> Dictionary:
	var terms := LocalExpansion.DEFAULT_LICENSE.duplicate()
	terms.merge(rules.get("licencia_obras", {}), true)
	return terms


## ¿Se puede ampliar este local? Solo los locales comprados (los de LocalFactory).
func can_expand_local() -> bool:
	return not property_local.is_empty()


## Por qué no se puede pedir la licencia ahora ("" si se puede).
func license_request_problem() -> String:
	if not can_expand_local():
		return "Este local no se puede ampliar"
	match String(license.get("estado", "")):
		"tramite":
			return "Ya está pedida: la respuesta llega %s" % when(int(license["dia_respuesta"]))
		"aprobada":
			return "Ya tienes la licencia aprobada"
		"denegada":
			if day() < int(license.get("dia_reintento", 0)):
				return "Podrás volver a pedirla %s" % when(int(license["dia_reintento"]))
	if finances.money < float(license_terms()["tasa"]):
		return "No hay dinero para la tasa"
	return ""


## "mañana" o "en 3 días", hasta ese día.
func when(target_day: int) -> String:
	var n := target_day - day()
	return "mañana" if n <= 1 else "en %d días" % n


## Pide la licencia de obras al ayuntamiento: se paga la tasa y la respuesta llega en unos días.
func request_license() -> String:
	var problem := license_request_problem()
	if problem != "":
		return problem
	var terms := license_terms()
	finances.spend("tasas", float(terms["tasa"]))
	license = { "estado": "tramite", "dia_respuesta": day() + int(terms["dias"]), "motivo": "" }
	return ""


## Al cerrar el día: si toca, el ayuntamiento responde.
func _resolve_license() -> void:
	if license.get("estado", "") != "tramite" or day() < int(license["dia_respuesta"]):
		return
	var terms := license_terms()
	if _license_rng().randf() < float(terms["probabilidad"]):
		license = { "estado": "aprobada", "motivo": "" }
		_incident("¡Licencia de obras aprobada! Ya puedes ampliar el local desde Construir")
	else:
		license = { "estado": "denegada", "motivo": String(terms["denegacion"]), "dia_reintento": day() + 2 }
		_incident("Licencia de obras denegada: %s" % String(terms["denegacion"]).to_lower())


## Azar propio para la licencia (no altera el resto de la simulación).
func _license_rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([day(), "licencia", property_local.get("id", ""), finances.money])
	return r


## Cuánto se puede ampliar todavía: {columnas, filas}.
func expansion_limits() -> Dictionary:
	var terms := license_terms()
	return {
		"columnas": clampi(LocalExpansion.MAX_WIDTH - layout.size.x, 0, int(terms["max_columnas"])),
		"filas": clampi(LocalExpansion.MAX_HEIGHT - layout.size.y, 0, int(terms["max_filas"])),
	}


## Lo que cuesta una casilla más: el terreno (al precio del local) y la obra.
func expansion_cell_price() -> float:
	var area := float(layout.size.x * layout.size.y)
	var land := float(property_local.get("precio", 0)) / area if area > 0.0 else 0.0
	return roundf(land + LocalExpansion.WORK_PER_CELL)


## Casillas nuevas y precio de ampliar `dw` columnas y `dh` filas.
func expansion_quote(dw: int, dh: int) -> Dictionary:
	var cells := (layout.size.x + dw) * (layout.size.y + dh) - layout.size.x * layout.size.y
	return { "casillas": cells, "precio": 0.0 if free_build else cells * expansion_cell_price() }


## Por qué no se puede ampliar así ("" si se puede). No mira los muebles (eso, expand_local).
func expansion_problem(dw: int, dh: int) -> String:
	if not can_expand_local():
		return "Este local no se puede ampliar"
	if license.get("estado", "") != "aprobada":
		return "Necesitas una licencia de obras aprobada"
	if dw <= 0 and dh <= 0:
		return "Arrastra una pared hacia fuera para ampliar"
	var limits := expansion_limits()
	if dw < 0 or dh < 0 or dw > int(limits["columnas"]) or dh > int(limits["filas"]):
		return "La licencia no permite tanto"
	if not groups.is_empty() or not kitchen_queue.is_empty():
		return "Las obras se hacen con el local vacío: espera a que se vaya la clientela"
	if float(expansion_quote(dw, dh)["precio"]) > finances.money:
		return "No hay dinero suficiente"
	return ""


## Amplía el local: compra el terreno, hace la obra y traslada todo. "" si se hizo.
## La licencia se gasta y los impuestos suben con la superficie.
func expand_local(dw: int, dh: int) -> String:
	var problem := expansion_problem(dw, dh)
	if problem != "":
		return problem
	var fresh := LocalExpansion.build(layout, dw, dh)
	var reason := LocalExpansion.problem(layout, fresh)
	if reason != "":
		return reason
	var quote := expansion_quote(dw, dh)
	if float(quote["precio"]) > 0.0:
		finances.spend("obras", float(quote["precio"]))
	var old_area := float(layout.size.x * layout.size.y)
	layout = fresh
	var new_area := float(layout.size.x * layout.size.y)
	if fixed_costs.has("tasas"):
		fixed_costs["tasas"] = roundf(float(fixed_costs["tasas"]) * new_area / old_area)
		property_local["tasas_dia"] = fixed_costs["tasas"]
	license = { "estado": "" }
	_after_rebuilt_local()
	return ""


## Tras cambiar el plano entero (ampliar, mover la puerta): todos a su puesto nuevo y la
## escena se rehace.
func _after_rebuilt_local() -> void:
	stains.clear()
	for s in staff:
		s.task = {}
		s.tickets.clear()
	assign_homes(true)
	manager.stop()
	manager.mover = Mover.new(layout.manager_home)
	manager.task = {}
	_bought_this_session.clear()
	layout_changed.emit()
	rooms_changed.emit()
	finishes_changed.emit()
	local_resized.emit()


# --- Fachada: toldo, cartel y puerta ------------------------------------------------------

## Cuánto se fija la gente que pasa: la del local por lo que luce su fachada.
func street_visibility() -> float:
	return visibility * facade.visibility_factor()


## Pone (o quita, con id "") el toldo o el cartel. Lo que había se vende a la mitad (o se
## devuelve entero si se compró en esta sesión de obras). "" si se hizo, o el motivo.
func set_facade(part: String, id: String) -> String:
	var problem := facade.problem(part, id)
	if problem != "":
		return problem
	var price := 0.0 if free_build or id == "" else float(facade.catalog[id]["precio"])
	var old: String = facade.parts[part]
	var refund := 0.0
	if old != "" and not free_build:
		var key := "fachada:" + old
		refund = float(facade.catalog[old]["precio"]) * (1.0 if _bought_this_session.has(key) else RESALE_FRACTION)
	if price - refund > finances.money:
		return "No hay dinero suficiente (cuesta %d €)" % int(price)
	if refund > 0.0:
		finances.earn("venta_muebles", refund)
	if price > 0.0:
		finances.spend("obras", price)
		_bought_this_session["fachada:" + id] = true
	facade.parts[part] = id
	finishes_changed.emit()
	return ""


## Lo que cuesta mover la puerta de la calle.
func door_cost() -> float:
	return 0.0 if free_build else facade.door_work


## Por qué no se puede llevar la puerta a esa fila ("" si se puede).
func door_problem(row: int) -> String:
	if not groups.is_empty() or not kitchen_queue.is_empty():
		return "Las obras se hacen con el local vacío: espera a que se vaya la clientela"
	var reason := Facade.door_problem(layout, row)
	if reason != "":
		return reason
	if door_cost() > finances.money:
		return "No hay dinero suficiente (cuesta %d €)" % int(door_cost())
	return ""


## Lleva la puerta de la calle (con la recepción y la cola de fuera) a otra fila de la
## fachada. "" si se hizo, o el motivo.
func move_door(row: int) -> String:
	var problem := door_problem(row)
	if problem != "":
		return problem
	if door_cost() > 0.0:
		finances.spend("obras", door_cost())
	layout = Facade.layout_with_door(layout, row)
	_after_rebuilt_local()
	return ""


# --- Deshacer ----------------------------------------------------------------------------

## Foto del estado reformable del local (muebles, habitaciones, paredes, suelos y caja).
func snapshot() -> Dictionary:
	return {
		"money": finances.money, "income": finances.income.duplicate(), "expenses": finances.expenses.duplicate(),
		"rooms": layout.rooms.duplicate(true),
		"furniture": layout.furniture.duplicate(true), "floors": layout.floors.duplicate(),
		"walls": layout.walls.duplicate(true), "bought": _bought_this_session.duplicate(),
		"entrance": layout.entrance_door,
		"next_uid": layout._next_uid, "next_room": layout._next_room_id,
		"facade": facade.serialize(),
	}


## Vuelve a como estaba el local en la foto (y devuelve el dinero gastado desde entonces).
func restore(snap: Dictionary) -> void:
	finances.money = snap["money"]
	finances.income = snap["income"].duplicate()
	finances.expenses = snap["expenses"].duplicate()
	layout.rooms.assign(snap["rooms"].duplicate(true))
	layout.furniture.assign(snap["furniture"].duplicate(true))
	layout.floors = snap["floors"].duplicate()
	layout.walls = snap["walls"].duplicate(true)
	layout.entrance_door = snap.get("entrance", layout.entrance_door)
	_bought_this_session = snap["bought"].duplicate()
	layout._next_uid = snap["next_uid"]
	layout._next_room_id = snap["next_room"]
	facade.restore(snap.get("facade", facade.serialize()))
	layout._rebuild()
	_after_layout_change()
	finishes_changed.emit()


## Casillas donde hay alguien parado o yendo (para no mandar a dos al mismo sitio).
func _reserved_use_cells() -> Dictionary:
	var taken := {}
	for g in groups:
		if g.wc_cell != Vector2i(-999, -999) and g.wc_state != "":
			taken[g.wc_cell] = true
		if g.coat_cell != Vector2i(-999, -999) and g.coat_state in ["yendo", "dejando"]:
			taken[g.coat_cell] = true
		for c in g.bar_cells:
			taken[c] = true
	return taken


## Esperan mesa: si hay una barra con sitio para todos, se sientan a tomar algo.
func _update_bar(g: CustomerGroup, dt: float) -> void:
	if not g.at_bar:
		# Solo van a la barra si no hay mesa para ellos todavía.
		if g.state_time < 0.5 or free_table_for(g) != null or not bar_open():
			return
		var free: Array[Vector2i] = []
		var reserved := _reserved_use_cells()
		for c in layout.bar_stools():
			if not reserved.has(c) and not cells_taken_by_others("").has(c):
				free.append(c)
		if free.size() < g.size:
			return
		var picked: Array[Vector2i] = []
		for i in g.size:
			picked.append(free[i])
		var moved := true
		for i in g.size:
			moved = g.members[i].go_to(layout, picked[i]) and moved
		if not moved:
			return
		g.at_bar = true
		g.bar_cells = picked
		g.queue_cell = Vector2i(-999, -999)
		return


## ¿Están todos los del grupo ya sentados en sus taburetes?
func _seated_at_bar(g: CustomerGroup) -> bool:
	if g.bar_cells.size() < g.size:
		return false
	for i in g.size:
		if not g.members[i].arrived() or g.members[i].last_cell != g.bar_cells[i]:
			return false
	return true


## ¿Funciona la barra? Hace falta alguien que la sirva, bebidas y que no esté hecha un asco.
func bar_open() -> bool:
	if layout.bar_posts().is_empty() or not _has_role("barra"):
		return false
	return inventory.amount("bebidas") >= 2.0 and bar_dirty < BAR_MAX_DIRT


## El camarero de la barra sirve las copas: dinero en caja, menos bebidas, más suciedad
## y más paciencia mientras esperan mesa.
func _serve_bar(g: CustomerGroup) -> void:
	g.bar_paid = true
	if inventory.amount("bebidas") < float(g.size):
		g.mood_bonus -= 0.03
		if not _warned_no_drinks:
			_warned_no_drinks = true
			announcement.emit("¡Se han acabado las bebidas de la barra!", g.bar_cells[0])
		return
	inventory.stock["bebidas"] = inventory.amount("bebidas") - float(g.size)
	finances.earn("barra", BAR_DRINK_PRICE * g.size * price_level)
	bar_dirty += g.size
	g.patience_bonus += CustomerGroup.PATIENCE[CustomerGroup.State.EN_COLA] * 0.8
	g.mood_bonus += 0.03


## Quien deja los abrigos: va al ropero, tarda un momento y se une al grupo en la mesa.
func _update_coat(g: CustomerGroup, dt: float) -> void:
	var leader := g.members[0]
	match g.coat_state:
		"yendo":
			if leader.arrived() and leader.last_cell == g.coat_cell:
				g.coat_state = "dejando"
				g.coat_timer = COAT_TIME
		"dejando":
			g.coat_timer -= dt
			if g.coat_timer <= 0.0:
				leader.go_to(layout, g.table.seats[0])
				g.coat_state = "volviendo"
		"volviendo":
			if leader.arrived() and leader.last_cell == g.table.seats[0]:
				g.coat_state = ""
				g.mood_bonus += 0.05


## Baños que se pueden usar: funcionan (tienen inodoro y lavabo) y no están hechos un asco.
func usable_bathrooms() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for room in layout.rooms_of("aseos"):
		if layout.room_ready(room) and wc_dirt.get(room["id"], 0) < WC_MAX_DIRT:
			out.append(room)
	return out


## Cuántos pueden estar a la vez en los baños (un puesto por inodoro).
func bathroom_capacity() -> int:
	var n := 0
	for room in usable_bathrooms():
		n += layout.stall_cells(room).size()
	return n


func _total_wc_dirt() -> int:
	var total := 0
	for room_id in wc_dirt:
		total += int(wc_dirt[room_id])
	return total


## Una casilla libre dentro de los baños a la que ir a limpiar (mejor delante de un inodoro).
func _bathroom_cell(room_id: int, from: Vector2i) -> Vector2i:
	for room in layout.rooms_of("aseos"):
		if room["id"] != room_id:
			continue
		var stalls := layout.stall_cells(room)
		if not stalls.is_empty():
			return stalls[0]
		return layout.nearest_free_cell(room["rect"].position, from)
	return from


## Uno del grupo necesita ir al baño mientras esperan o comen: va a un puesto libre, tarda
## un rato y vuelve. Si los puestos están ocupados espera (y se impacienta); sin baños
## utilizables se queja, y eso cuenta en la valoración. Cada uso ensucia los baños.
func _update_wc(g: CustomerGroup, dt: float) -> void:
	if g.table == null or g.wc_member >= g.members.size():
		return
	var member := g.members[g.wc_member]
	var seat: Vector2i = g.table.seats[g.wc_member]
	match g.wc_state:
		"":
			if not g.wc_need or g.wc_done or g.coat_state != "":
				return
			if g.state != CustomerGroup.State.ESPERANDO_COMIDA and g.state != CustomerGroup.State.COMIENDO:
				return
			if g.state_time < 2.0 or not member.arrived() or member.last_cell != seat:
				return
			var rooms := usable_bathrooms()
			if rooms.is_empty():
				g.wc_done = true
				g.wc_denied = true
				g.mood_bonus -= 0.15
				day_stats["sin_banos"] += 1
				var broken := not layout.rooms_of("aseos").is_empty()
				announcement.emit("Los baños están fuera de servicio" if broken else "Alguien pregunta por los baños… ¡y no hay!", seat)
				return
			var reserved := _reserved_use_cells()
			var taken := cells_taken_by_others("")
			var options: Array = []
			for room in rooms:
				for c in layout.stall_cells(room):
					if not reserved.has(c) and not taken.has(c):
						options.append([c, room["id"]])
			if options.is_empty():
				# Todos los puestos ocupados: esperan su turno, pero no eternamente.
				g.wc_wait += dt
				if g.wc_wait > WC_PATIENCE and not g.wc_denied:
					g.wc_denied = true
					g.mood_bonus -= 0.06
					announcement.emit("Hay cola para el baño", seat)
				return
			var pick: Array = options[rng.randi() % options.size()]
			if member.go_to(layout, pick[0]):
				g.wc_state = "yendo"
				g.wc_cell = pick[0]
				g.wc_room = pick[1]
		"yendo":
			if member.arrived() and member.last_cell == g.wc_cell:
				g.wc_state = "dentro"
				g.wc_timer = rng.randf_range(WC_MIN_TIME, WC_MAX_TIME)
		"dentro":
			g.wc_timer -= dt
			if g.wc_timer <= 0.0:
				member.go_to(layout, seat)
				g.wc_state = "volviendo"
				var before: int = wc_dirt.get(g.wc_room, 0)
				wc_dirt[g.wc_room] = before + 1
				if before + 1 == WC_CLEAN_AT or before + 1 == WC_MAX_DIRT:
					rooms_changed.emit()
		"volviendo":
			if member.arrived() and member.last_cell == seat:
				g.wc_state = ""
				g.wc_done = true
				g.wc_cell = Vector2i(-999, -999)
				if not g.wc_denied:
					g.mood_bonus += 0.03


# --- Horario y normativa del barrio -------------------------------------------------

## Cambia la hora de última entrada (21-24). Pasarse de la licencia del barrio se puede,
## pero los inspectores lo multan.
func set_last_entry(h: int) -> void:
	schedule.set_all_last_entry(h)
	_apply_today_schedule()


## Hora a partir de la cual el ruido de los clientes molesta a los vecinos.
func silence_hour() -> int:
	return int(rules.get("silencio", 24))


## ¿Es ya hora de silencio? (Después de medianoche, siempre.)
func is_quiet_time() -> bool:
	return hour() >= silence_hour() or hour() < opening_hour


## Probabilidad de que los vecinos se quejen si esta hora hay tanta gente dentro.
func noise_complaint_chance(noise: float) -> float:
	return 1.0 - exp(-noise * float(rules.get("quejas_ruido", 0.0)) * NOISE_K)


func _update_rules(previous: float, dt: float) -> void:
	if rules.is_empty():
		return
	if is_quiet_time():
		# Cuenta la gente que hay dentro o esperando en la puerta (los ruidosos, más).
		var people := 0.0
		for g in groups:
			if g.state != CustomerGroup.State.SALIENDO and g.state != CustomerGroup.State.FUERA:
				people += g.size * (1.8 if g.has_trait("ruidoso") else 1.0)
		_noise += people * dt
	if floori(previous / 60.0) != floori(minutes / 60.0):
		if _noise > 0.0 and rng.randf() < noise_complaint_chance(_noise):
			_noise_complaint()
		_noise = 0.0
	if _inspection_minute >= 0.0 and previous < _inspection_minute and minutes >= _inspection_minute:
		_inspection_minute = -1.0
		_inspect()


## Los vecinos llaman a la policía por el ruido: la primera vez es un aviso; después, multas
## cada vez más altas. Una semana sin quejas y se olvida.
func _noise_complaint() -> void:
	if day() - _last_noise_day > NOISE_MEMORY_DAYS:
		noise_strikes = 0
	_last_noise_day = day()
	noise_strikes += 1
	if noise_strikes == 1:
		_incident("Los vecinos se quejan del ruido: la policía te da un primer aviso")
		return
	var fine := float(rules.get("multa", 300)) * (1.0 + 0.5 * (noise_strikes - 2))
	finances.spend("multas", fine)
	_incident("Quejas por ruido otra vez: multa de %d €" % roundi(fine))


## Cada día puede pasar un inspector durante el servicio (más a menudo en unos barrios).
func _plan_inspection() -> void:
	_inspection_minute = -1.0
	if not open_today or rules.is_empty() or rng.randf() >= float(rules.get("inspecciones", 0.0)):
		return
	var start := day() * MINUTES_PER_DAY + (opening_hour + 1) * 60
	var end := day() * MINUTES_PER_DAY + mini(last_entry_hour, 22) * 60
	_inspection_minute = rng.randf_range(start, maxf(start + 1.0, end))


## Lo que un inspector encontraría mal ahora mismo.
func inspection_problems() -> Array[String]:
	var problems: Array[String] = []
	if cleanliness() < INSPECTION_MIN_CLEAN:
		problems.append("Local sucio")
	if usable_bathrooms().is_empty():
		problems.append("Sin aseos para los clientes")
	if open_today and last_entry_hour > legal_last_entry:
		problems.append("Horario por encima de la licencia")
	return problems


## Inspección: por lo que ya te avisaron, multa; lo nuevo, solo un requerimiento.
func _inspect() -> void:
	var problems := inspection_problems()
	if problems.is_empty():
		_incident("Ha pasado un inspector municipal: todo en regla")
		return
	var fined: Array[String] = []
	var warned: Array[String] = []
	for p in problems:
		if _inspection_warnings.has(p):
			fined.append(p)
		else:
			warned.append(p)
			_inspection_warnings[p] = true
	if not fined.is_empty():
		var fine := float(rules.get("multa", 300)) * fined.size()
		finances.spend("multas", fine)
		_incident("Inspección: multa de %d € (%s)" % [roundi(fine), ", ".join(fined).to_lower()])
	if not warned.is_empty():
		_incident("Inspección: aviso por %s. La próxima vez, multa" % ", ".join(warned).to_lower())


func _incident(text: String) -> void:
	day_stats["incidencias"].append(text)
	announcement.emit(text, layout.spawn_cell)


# --- Clientes ---------------------------------------------------------------

## La gente que llega depende de la hora, del día de la semana y del mes, de la reputación,
## de los rivales del barrio (con quién te repartes la clientela) y de lo visible que es el
## local. Llegan vecinos (que vuelven y recuerdan) y gente de fuera que pasa por aquí.
func _spawn_customers(dt: float) -> void:
	if not is_open_for_new_customers():
		return
	var multiplier := (0.5 + reputation) * demand.calendar_factor(day(), hour())
	if population == null:
		for i in demand.arrivals(hour(), dt, multiplier, rng):
			_add_group(demand.random_size(rng), [])
		return
	_update_market()
	var near: Dictionary = market["vecinos"]
	# Quien vive cerca conoce el sitio aunque esté escondido; aun así, verlo ayuda.
	var neighbor_rate := multiplier * (1.0 - visitor_base_share()) * lerpf(1.0, street_visibility(), 0.3) * float(near["factor"])
	for i in demand.arrivals(hour(), dt, neighbor_rate, rng):
		# Quien viene son vecinos de verdad (si a nadie le apetece venir, no viene nadie).
		var neighbors := population.pick_group(demand.random_size(rng), day(), rng, near["accept"])
		if not neighbors.is_empty():
			_add_group(neighbors.size(), neighbors)
	var far: Dictionary = market["de_paso"]
	for i in demand.arrivals(hour(), dt, multiplier * visitor_rate() * float(far["rate"]), rng):
		var visitors := population.visitor_group(demand.random_size(rng), rng, far["accept"])
		if not visitors.is_empty():
			_add_group(visitors.size(), visitors)


## Parte de la clientela que en un local normal viene de fuera del barrio.
func visitor_base_share() -> float:
	return float(barrio.get("de_paso", {}).get("proporcion", 0.0))


## Cuánta gente de fuera llega respecto a la afluencia normal: depende de lo bien comunicado
## que esté el barrio y de lo que se vea el local desde la calle.
func visitor_rate() -> float:
	return visitor_base_share() * float(barrio.get("transporte", {}).get("factor", 1.0)) * street_visibility()


## Lo que cobras de media respecto a lo normal en el barrio (1 = precios normales).
func menu_price_ratio() -> float:
	var ours := 0.0
	var fair := 0.0
	for recipe_id in menu:
		ours += float(menu[recipe_id])
		fair += float(recipes[recipe_id]["precio_sugerido"]) * price_level
	return ours / fair if fair > 0.0 else 1.0


## Recalcula (una vez por hora) con cuánta clientela te quedas frente a los rivales.
func _update_market(force := false) -> void:
	var now := int(minutes) / 60
	if now == _market_hour and not force:
		return
	_market_hour = now
	var stars := average_stars()
	var ratio := menu_price_ratio()
	market = {
		"vecinos": competition.plan(barrio["poblacion"], stars, ratio),
		"de_paso": competition.plan(population.visitor_profiles(), stars, ratio),
	}


## Clientela que llega frente a la afluencia normal del barrio: vecinos y gente de fuera
## (ya con los rivales y la visibilidad del local). {vecinos, de_paso, parte_de_paso}.
func clientele_mix() -> Dictionary:
	if population == null:
		return {}
	_update_market()
	var near := (1.0 - visitor_base_share()) * lerpf(1.0, street_visibility(), 0.3) * float(market["vecinos"]["factor"])
	var far := visitor_rate() * float(market["de_paso"]["factor"])
	return { "vecinos": near, "de_paso": far, "parte_de_paso": far / maxf(near + far, 0.001) }


func _add_group(size: int, people: Array) -> void:
	var g := CustomerGroup.new()
	g.id = _next_group_id
	_next_group_id += 1
	g.size = size
	if not people.is_empty():
		g.people.assign(people)
		g.patience_factor = g.factor("paciencia") * rng.randf_range(0.85, 1.15)
	else:
		g.patience_factor = rng.randf_range(0.7, 1.3)
	for m in g.size:
		var member := Mover.new(layout.spawn_cell, Mover.BASE_SPEED * rng.randf_range(0.8, 1.0))
		member.jitter = Vector2(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.25, 0.25))
		g.members.append(member)
	_give_personality(g)
	groups.append(g)


## Algunos grupos son especiales: habituales, críticos, cumpleaños, familias con niños.
func _give_personality(g: CustomerGroup) -> void:
	if g.size >= 3 and rng.randf() < 0.45:
		g.child_member = g.size - 1
		if g.child_member < g.people.size():
			g.people[g.child_member] = null
	if g.size >= 3 and rng.randf() < 0.08:
		g.birthday = true
	if g.size == 1 and rng.randf() < 0.06:
		g.is_critic = true
	elif population != null:
		# Los habituales son vecinos que ya han venido varias veces y les gusta el sitio.
		var head := g.person(0)
		if head != null and head.is_regular():
			g.regular_name = head.nombre
			g.mood_bonus += 0.1
			announcement.emit("Ha llegado %s, cliente habitual" % head.nombre, layout.spawn_cell)
	elif reputation > 0.45 and rng.randf() < 0.12:
		g.regular_name = REGULAR_NAMES[rng.randi() % REGULAR_NAMES.size()]
		g.mood_bonus += 0.1
		announcement.emit("Ha llegado %s, cliente habitual" % g.regular_name, layout.spawn_cell)


func _update_groups(dt: float) -> void:
	_update_queue_positions()
	for g in groups:
		g.state_time += dt
		for m in g.members:
			_walk(m, "g%d" % g.id, dt)
		match g.state:
			CustomerGroup.State.LLEGANDO:
				if g.all_arrived():
					g.set_state(CustomerGroup.State.EN_COLA)
			CustomerGroup.State.EN_COLA:
				_update_bar(g, dt)  # Esperan mesa (en la calle o sentados en la barra).
			CustomerGroup.State.YENDO_A_MESA:
				_update_coat(g, dt)
				if g.all_arrived() and g.coat_state == "":
					g.set_state(CustomerGroup.State.ESPERANDO_PEDIR)
					_bother_neighbors_if_noisy(g)
			CustomerGroup.State.COMIENDO:
				g.eat_time_left -= dt
				if g.eat_time_left <= 0.0:
					g.set_state(CustomerGroup.State.ESPERANDO_CUENTA)
			CustomerGroup.State.SALIENDO:
				if g.all_arrived():
					g.set_state(CustomerGroup.State.FUERA)
		_update_wc(g, dt)
		if g.is_fed_up():
			_leave_angry(g, _fed_up_reason(g))


## Un niño que se aburre esperando la comida se levanta a corretear y luego vuelve.
func _update_child(g: CustomerGroup, dt: float) -> void:
	if g.child_member < 0 or g.table == null:
		return
	var kid := g.members[g.child_member]
	var seat := g.table.seats[g.child_member]
	var waiting_food := g.state == CustomerGroup.State.ESPERANDO_COMIDA
	match g.child_state:
		"":
			if waiting_food and kid.arrived() and kid.last_cell == seat:
				g.child_timer += dt
				if g.child_timer > 6.0 and rng.randf() < dt * 0.15:
					var spot := _random_free_cell_near(g.table.cell, 3)
					if spot != Vector2i(-999, -999):
						kid.go_to(layout, spot)
						g.child_state = "jugando"
						g.child_timer = 0.0
		"jugando":
			g.child_timer += dt
			if not waiting_food or (kid.arrived() and g.child_timer > 2.5):
				kid.go_to(layout, seat)
				g.child_state = "volviendo"
		"volviendo":
			if kid.arrived() and kid.last_cell == seat:
				g.child_state = ""
				g.child_timer = 0.0


func _random_free_cell_near(center: Vector2i, radius: int) -> Vector2i:
	var options: Array[Vector2i] = []
	var taken := cells_taken_by_others("")
	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			var c := center + Vector2i(dx, dy)
			if c.x >= 0 and layout.can_stand(c) and not taken.has(c) and not stains.has(c):
				options.append(c)
	return options[rng.randi() % options.size()] if not options.is_empty() else Vector2i(-999, -999)


## Un grupo muy enfadado se queja en voz alta y molesta a las mesas de al lado.
func _maybe_complain(g: CustomerGroup) -> void:
	if g.complained or g.table == null or not CustomerGroup.PATIENCE.has(g.state):
		return
	# Se quejan cuando la espera pasa de vez y media su paciencia (poco antes de irse).
	if g.state_time < 1.5 * g.patience_limit() and g.mood() > 0.3:
		return
	g.complained = true
	# La gente educada casi nunca monta un numerito.
	if rng.randf() > g.factor("quejas"):
		return
	g.shout_until = minutes + 4.0
	for other in groups:
		if other != g and other.table != null and Vector2(other.table.cell).distance_to(Vector2(g.table.cell)) <= 3.5:
			other.mood_bonus -= 0.04


## Un grupo ruidoso molesta un poco a las mesas de al lado mientras está sentado.
func _bother_neighbors_if_noisy(g: CustomerGroup) -> void:
	if not g.has_trait("ruidoso") or g.table == null:
		return
	for other in groups:
		if other != g and other.table != null and Vector2(other.table.cell).distance_to(Vector2(g.table.cell)) <= 3.0:
			other.mood_bonus -= 0.03


## Los grupos que esperan mesa forman cola en la calle, en orden de llegada.
func _update_queue_positions() -> void:
	var index := 0
	var seated_people := 0
	for g in groups:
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


## Mesa libre, limpia y del tamaño justo para el grupo (o null si no hay).
func free_table_for(g: CustomerGroup) -> RestaurantLayout.Table:
	var best: RestaurantLayout.Table = null
	for table in layout.tables:
		if table.group == null and not table.dirty and table.capacity() >= g.size:
			# La del tamaño justo; entre iguales, la que tiene más ambiente.
			if best == null or table.capacity() < best.capacity() \
					or (table.capacity() == best.capacity() and table.ambience > best.ambience + 0.5):
				best = table
	return best


## Mesa sucia (sin nadie recogiéndola) donde cabría el grupo, o null.
func dirty_table_for(g: CustomerGroup) -> RestaurantLayout.Table:
	for table in layout.tables:
		if table.group == null and table.dirty and table.cleaner == null and table.capacity() >= g.size:
			return table
	return null


## ¿Puede el gestor encargarse de este grupo? Sí si nadie les atiende, o si el camarero
## que va a hacerlo aún no ha empezado (el gestor le releva).
func manager_can_take_over(g: CustomerGroup) -> bool:
	if g.waiter == null:
		return true
	return g.waiter is StaffMember and g.waiter.task.get("fase", "") != "atender"


## El gestor releva al camarero que iba a atender al grupo (que queda libre).
func order_manager_take_over(g: CustomerGroup) -> void:
	if g.waiter is StaffMember and manager_can_take_over(g):
		_end_waiter_task(g.waiter)


## El primer grupo de la cola (el que lleva más esperando).
func first_in_queue() -> CustomerGroup:
	for g in groups:
		if g.state == CustomerGroup.State.EN_COLA:
			return g
	return null


## Lleva al grupo a su mesa (ya reservada en g.table).
func _seat(g: CustomerGroup) -> void:
	if g.birthday:
		announcement.emit("¡Hay un cumpleaños en una mesa!", g.table.cell)
	g.at_bar = false
	g.waiting_seated = false
	g.bar_cells.clear()
	g.comfort = g.table.comfort
	for i in g.members.size():
		g.members[i].go_to(layout, g.table.seats[i])
	# A veces hace falta ir al baño durante la comida (un miembro del grupo).
	g.wc_need = rng.randf() < (0.3 if g.size == 1 else 0.5)
	g.wc_member = rng.randi() % g.size
	# Quien lidera el grupo pasa antes por el ropero a dejar los abrigos.
	var coat_spots := layout.working_use_cells("ropero")
	if not coat_spots.is_empty() and rng.randf() < 0.7:
		var spot := coat_spots[rng.randi() % coat_spots.size()]
		if g.members[0].go_to(layout, spot):
			g.coat_state = "yendo"
			g.coat_cell = spot
	g.set_state(CustomerGroup.State.YENDO_A_MESA)


## Limpieza que perciben los clientes: baja con las manchas y las mesas sin recoger.
func cleanliness() -> float:
	var dirty_tables := 0
	for t in layout.tables:
		if t.dirty:
			dirty_tables += 1
	return clampf(layout.limpieza + 20.0 - 7.0 * stains.size() - 5.0 * dirty_tables - 1.5 * bar_dirty - 1.5 * _total_wc_dirt(), 0.0, 100.0)


func _add_stain_near(cell: Vector2i) -> void:
	if stains.size() >= MAX_STAINS:
		return
	var options: Array[Vector2i] = []
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			var c := cell + Vector2i(dx, dy)
			if c.x >= 0 and layout.can_stand(c) and not stains.has(c):
				options.append(c)
	if not options.is_empty():
		stains[options[rng.randi() % options.size()]] = null


func _fed_up_reason(g: CustomerGroup) -> String:
	match g.state:
		CustomerGroup.State.EN_COLA: return "No había mesa"
		CustomerGroup.State.ESPERANDO_PEDIR: return "Nadie les tomó nota"
		CustomerGroup.State.ESPERANDO_COMIDA: return "La comida tardó demasiado"
		CustomerGroup.State.ESPERANDO_CUENTA: return "Se fueron sin pagar"
	return "Se cansaron de esperar"


func _leave_angry(g: CustomerGroup, reason: String) -> void:
	g.left_angry = true
	g.leave_reason = reason
	g.satisfaction = rng.randf_range(5.0, 15.0)
	day_stats["grupos_perdidos"] += 1
	day_stats["motivos_perdida"][reason] = day_stats["motivos_perdida"].get(reason, 0) + 1
	_update_reputation(g.satisfaction)
	_remember_visit(g, "Se fue sin comer: %s" % reason.to_lower())
	_leave(g)


func _leave(g: CustomerGroup) -> void:
	if g.table != null:
		# Si han llegado a comer, dejan la mesa con platos sucios (y a veces alguna mancha).
		if not g.dishes.is_empty():
			g.table.dirty = true
			if rng.randf() < 0.25:
				_add_stain_near(g.table.cell)
		g.table.group = null
		g.table = null
	kitchen_queue = kitchen_queue.filter(func(t: Dictionary): return t["grupo"] != g)
	g.wc_state = ""
	g.coat_state = ""
	g.at_bar = false
	g.bar_cells.clear()
	g.set_state(CustomerGroup.State.SALIENDO)
	for m in g.members:
		m.go_to(layout, layout.spawn_cell)
	group_left.emit(g)


func _update_reputation(satisfaction: float) -> void:
	reputation = clampf(reputation + (satisfaction / 100.0 - reputation) * 0.03, 0.0, 1.0)


# --- Camareros (y el gestor cuando echa una mano) ---------------------------------

func _update_waiters(dt: float) -> void:
	for w in waiters():
		if w.talking:
			continue
		_walk(w.mover, "s%d" % w.id, dt)
		if w.task.is_empty():
			_assign_waiter_task(w, _allowed_for(w))
		else:
			_preempt_cleaning(w)
		if w.task.is_empty():
			# Vuelve a su sitio, si no se lo ha ocupado nadie.
			if w.mover.arrived() and w.mover.last_cell != w.home and cell_free_for(w.home, "s%d" % w.id):
				w.mover.go_to(layout, w.home)
		else:
			_progress_waiter_task(w, dt)


## Busca la tarea más urgente para `w` (camarero o gestor). `allowed`: si no está vacío,
## solo esas tareas. Devuelve si ha cogido alguna.
func _assign_waiter_task(w, allowed: Array = []) -> bool:
	var best := _find_task(allowed)
	if best.is_empty():
		return false
	start_task(w, best)
	return true


## La tarea pendiente más urgente (sin cogerla todavía), o vacío si no hay.
func _find_task(allowed: Array = []) -> Dictionary:
	var best := {}
	var queue_head := first_in_queue()
	for g in groups:
		if g.waiter != null:
			continue
		var kind := ""
		if g.is_food_ready():
			kind = "servir"
		elif g.state == CustomerGroup.State.ESPERANDO_CUENTA:
			kind = "cobrar"
		elif g.state == CustomerGroup.State.ESPERANDO_PEDIR:
			kind = "pedido"
		elif g.state == CustomerGroup.State.EN_COLA and free_table_for(g) != null:
			kind = "acomodar"
		elif g.state == CustomerGroup.State.EN_COLA and g.at_bar and not g.bar_paid and _seated_at_bar(g):
			kind = "barra"
		if kind != "":
			best = _better_task(best, { "tipo": kind, "grupo": g, "edad": g.state_time }, allowed)
	if allowed.has("cocinar"):
		if manager.ready_count() > 0:
			# Un plato terminado se pasa si no se recoge: tiene prisa.
			best = _better_task(best, { "tipo": "cocinar", "edad": manager.longest_wait(), "prioridad": 0.5 }, allowed)
		elif not kitchen_queue.is_empty() and manager_free_slots() > 0:
			best = _better_task(best, { "tipo": "cocinar", "edad": 0.0 }, allowed)
	if bar_dirty >= BAR_CLEAN_AT and bar_cleaner == null and not layout.bar_posts().is_empty():
		var urgent_bar := bar_dirty >= BAR_MAX_DIRT
		best = _better_task(best, { "tipo": "limpiar_barra", "edad": float(bar_dirty), "prioridad": 1.5 if urgent_bar else 6.0 }, allowed)
	for room in layout.rooms_of("aseos"):
		var dirt: int = wc_dirt.get(room["id"], 0)
		if dirt >= WC_CLEAN_AT and not wc_cleaning.has(room["id"]) and layout.room_ready(room):
			best = _better_task(best, { "tipo": "limpiar_bano", "sala_id": room["id"], "edad": float(dirt),
					"prioridad": 1.5 if dirt >= WC_MAX_DIRT else 5.5 }, allowed)
	# Si hay gente esperando mesa, recoger las mesas sucias corre prisa.
	var queue_waiting := queue_head != null and free_table_for(queue_head) == null
	for table in layout.tables:
		if table.dirty and table.cleaner == null:
			var cleanup := { "tipo": "recoger_mesa", "mesa": table, "edad": 0.0 }
			if queue_waiting and table.capacity() >= queue_head.size:
				cleanup["prioridad"] = 1.5
			best = _better_task(best, cleanup, allowed)
	for cell in stains:
		if stains[cell] == null:
			best = _better_task(best, { "tipo": "fregar", "celda": cell, "edad": 0.0 }, allowed)
	return best


## Si está limpiando y un cliente necesita algo, lo deja y atiende al cliente.
## Con un plato listo esperando en el fuego, deja lo que esté yendo a hacer (menos servir
## o cobrar, que ya lleva en la mano) y va a recogerlo.
func _preempt_for_dishes(w) -> void:
	if w.task.is_empty() or w.task["tipo"] in ["cocinar", "servir", "cobrar"] or w.task["fase"] == "atender":
		return
	if w.longest_wait() < 1.0:
		return
	_end_waiter_task(w)
	start_task(w, { "tipo": "cocinar", "edad": w.longest_wait(), "prioridad": 0.5 })


func _preempt_cleaning(w) -> void:
	if w.task.is_empty() or not CLEANING_TASKS.has(w.task["tipo"]) or w.task.get("prioridad", 9.0) < 2.0:
		return
	if w.task["fase"] == "atender":
		return
	var urgent_kinds := ["servir", "cobrar", "acomodar", "pedido"]
	var mine := _allowed_for(w)
	if not mine.is_empty():
		urgent_kinds = urgent_kinds.filter(func(k: String): return mine.has(k))
	if urgent_kinds.is_empty():
		return
	var urgent := _find_task(urgent_kinds)
	if not urgent.is_empty():
		_end_waiter_task(w)
		start_task(w, urgent)


func _better_task(current: Dictionary, candidate: Dictionary, allowed: Array) -> Dictionary:
	if not allowed.is_empty() and not allowed.has(candidate["tipo"]):
		return current
	if current.is_empty():
		return candidate
	var a: float = candidate.get("prioridad", WAITER_PRIORITY[candidate["tipo"]])
	var b: float = current.get("prioridad", WAITER_PRIORITY[current["tipo"]])
	if a < b or (a == b and candidate["edad"] > current["edad"]):
		return candidate
	return current


## Empieza una tarea {tipo, grupo|mesa|celda} para un camarero o el gestor.
func start_task(w, task: Dictionary) -> void:
	w.task = task
	w.task["tiempo"] = 0.0
	match task["tipo"]:
		"servir":
			task["grupo"].waiter = w
			task["fase"] = "ir_pase"
			w.mover.go_to(layout, layout.pass_cell)
		"cobrar", "pedido":
			task["grupo"].waiter = w
			task["fase"] = "ir_mesa"
			w.mover.go_to(layout, task["grupo"].table.service_cell)
		"acomodar":
			var g: CustomerGroup = task["grupo"]
			g.waiter = w
			g.table = free_table_for(g)
			g.table.group = g
			task["fase"] = "ir_recepcion"
			w.mover.go_to(layout, layout.reception_cell)
		"cocinar":
			task["fase"] = "ir_cocina"
			w.mover.go_to(layout, manager_cook_cell())
		"recoger_mesa":
			task["mesa"].cleaner = w
			task["fase"] = "ir_mesa"
			w.mover.go_to(layout, task["mesa"].service_cell)
		"fregar":
			stains[task["celda"]] = w
			task["fase"] = "ir_mesa"
			w.mover.go_to(layout, task["celda"])
		"limpiar_bano":
			wc_cleaning[task["sala_id"]] = w
			task["fase"] = "ir_bano"
			w.mover.go_to(layout, _bathroom_cell(task["sala_id"], w.mover.last_cell))
		"barra", "limpiar_barra":
			if task["tipo"] == "barra":
				task["grupo"].waiter = w
			else:
				bar_cleaner = w
			task["fase"] = "ir_barra"
			var posts := layout.bar_posts()
			# El gestor (cuando cubre la barra) no tiene puesto propio: va al primero de la barra.
			var home: Vector2i = w.home if w is StaffMember else layout.manager_home
			w.mover.go_to(layout, home if posts.has(home) or posts.is_empty() else posts[0])


func _progress_waiter_task(w, dt: float) -> void:
	var g: CustomerGroup = w.task.get("grupo")
	if g != null and (g.state == CustomerGroup.State.SALIENDO or g.state == CustomerGroup.State.FUERA):
		_end_waiter_task(w)
		return
	if w.task["tipo"] == "fregar" and not stains.has(w.task["celda"]):
		_end_waiter_task(w)
		return
	if w.task["tipo"] == "barra" and (not g.at_bar or layout.bar_posts().is_empty()):
		_end_waiter_task(w)
		return
	if w.task["tipo"] == "limpiar_barra" and layout.bar_posts().is_empty():
		_end_waiter_task(w)
		return
	if w.task["tipo"] == "cocinar" and kitchen_queue.is_empty() and manager.ready_count() == 0:
		_end_waiter_task(w)
		return
	match w.task["fase"]:
		"ir_cocina":
			if w.mover.arrived():
				_manager_collect_ready()
				if not _manager_next_prep(w):
					_end_waiter_task(w)
		"ir_pase":
			if w.mover.arrived():
				w.task["fase"] = "recoger"
				w.task["tiempo"] = WAITER_ACTION_TIME["recoger"] / w.speed_factor()
		"recoger":
			w.task["tiempo"] -= dt
			if w.task["tiempo"] <= 0.0:
				w.task["fase"] = "ir_mesa"
				w.mover.go_to(layout, g.table.service_cell)
		"ir_barra":
			if w.mover.arrived():
				w.task["fase"] = "atender"
				w.task["tiempo"] = (BAR_SERVE_TIME if w.task["tipo"] == "barra" else BAR_CLEAN_TIME) / w.speed_factor()
		"ir_bano":
			if w.mover.arrived():
				w.task["fase"] = "atender"
				w.task["tiempo"] = WC_CLEAN_TIME / w.speed_factor()
		"ir_recepcion":
			if w.mover.arrived():
				w.task["fase"] = "atender"
				w.task["tiempo"] = WAITER_ACTION_TIME["acomodar"] / w.speed_factor()
		"ir_mesa":
			if w.mover.arrived():
				var action: String = w.task["tipo"]
				if action == "recoger_mesa":
					action = "limpiar_mesa"
				w.task["fase"] = "atender"
				w.task["tiempo"] = WAITER_ACTION_TIME[action] / w.speed_factor()
		"atender":
			w.task["tiempo"] -= dt
			if w.task["tiempo"] <= 0.0:
				_finish_task(w)
		"llevar":
			if w.mover.arrived():
				_end_waiter_task(w)


func _finish_task(w) -> void:
	var g: CustomerGroup = w.task.get("grupo")
	match w.task["tipo"]:
		"pedido":
			g.service_scores.append(w.effective_trato())
			_take_order(g)
		"servir":
			if _drops_plate(w):
				# Se repite el plato: vuelve a la cocina y el suelo queda manchado.
				var who: String = w.nombre if w is StaffMember else "ti"
				announcement.emit("¡A %s se le ha caído un plato!" % who if who != "ti" else "¡Se te ha caído un plato!", w.mover.last_cell)
				g.food_quality_sum -= g.food_quality_sum / maxf(1.0, float(g.dishes_ready))
				g.dishes_ready -= 1
				kitchen_queue.append({ "grupo": g, "receta": g.dishes[0] })
				g.mood_bonus -= 0.08
				_add_stain_near(w.mover.last_cell)
			else:
				g.service_scores.append(w.effective_trato())
				_serve(g)
		"cobrar":
			g.service_scores.append(w.effective_trato())
			_charge(g)
		"acomodar":
			g.service_scores.append(w.effective_trato())
			_seat(g)
		"recoger_mesa":
			w.task["mesa"].dirty = false
		"fregar":
			stains.erase(w.task["celda"])
		"cocinar":
			_manager_put_on_fire()
			if _manager_next_prep(w):
				return
		"barra":
			g.service_scores.append(w.effective_trato())
			_serve_bar(g)
		"limpiar_barra":
			bar_dirty = 0
		"limpiar_bano":
			wc_dirt[w.task["sala_id"]] = 0
			rooms_changed.emit()
	_end_waiter_task(w)


func _end_waiter_task(w) -> void:
	var g: CustomerGroup = w.task.get("grupo")
	if g != null and g.waiter == w:
		g.waiter = null
		# Si iba a acompañarles y no llegó a hacerlo, la mesa vuelve a quedar libre.
		if w.task["tipo"] == "acomodar" and g.state in [CustomerGroup.State.LLEGANDO, CustomerGroup.State.EN_COLA] and g.table != null:
			g.table.group = null
			g.table = null
	if bar_cleaner == w:
		bar_cleaner = null
	for room_id in wc_cleaning.keys():
		if wc_cleaning[room_id] == w:
			wc_cleaning.erase(room_id)
	var table = w.task.get("mesa")
	if table != null and table.cleaner == w:
		table.cleaner = null
	var cell = w.task.get("celda")
	if cell != null and stains.has(cell) and stains[cell] == w:
		stains[cell] = null
	w.task = {}


func _take_order(g: CustomerGroup) -> void:
	var longest_prep := 0.0
	for i in g.size:
		var recipe_id := _choose_dish(g.person(i))
		if recipe_id == "":
			_leave_angry(g, "No quedaba comida")
			return
		var recipe: Dictionary = recipes[recipe_id]
		inventory.consume(recipe)
		g.dishes.append(recipe_id)
		g.bill += menu[recipe_id]
		g.fair_bill += float(recipe["precio_sugerido"]) * price_level
		longest_prep = maxf(longest_prep, float(recipe["tiempo_prep_min"]))
		kitchen_queue.append({ "grupo": g, "receta": recipe_id })
	g.food_patience_extra = longest_prep
	g.set_state(CustomerGroup.State.ESPERANDO_COMIDA)


## Elige un plato de la carta. Los platos caros respecto a su valor se piden menos; cada
## vecino además prefiere sus platos favoritos y evita lo que se sale de su presupuesto.
func _choose_dish(who: Neighbor = null) -> String:
	var options: Array[String] = []
	var weights: Array[float] = []
	var total := 0.0
	for recipe_id in menu:
		if not can_cook(recipe_id) or not inventory.can_make(recipes[recipe_id]):
			continue
		var value: float = float(recipes[recipe_id]["precio_sugerido"]) * price_level / menu[recipe_id]
		var sensitivity := 2.0
		if who != null:
			sensitivity *= who.factor("sensibilidad_precio")
		var weight := pow(clampf(value, 0.3, 2.0), sensitivity)
		if who != null:
			if who.favorites.has(recipe_id):
				weight *= 3.0
			if menu[recipe_id] > who.budget:
				weight *= pow(who.budget / menu[recipe_id], 3.0)
		options.append(recipe_id)
		weights.append(weight)
		total += weight
	if options.is_empty():
		return ""
	var roll := rng.randf() * total
	for i in options.size():
		roll -= weights[i]
		if roll <= 0.0:
			return options[i]
	return options[-1]


## ¿Se le cae el plato a quien sirve? Más probable con prisa o desanimado.
func _drops_plate(w) -> bool:
	var chance := 0.03
	if w is StaffMember:
		if w.now < w.rushed_until:
			chance += 0.05
		if w.moral < 40.0:
			chance += 0.03
	return rng.randf() < chance


func _serve(g: CustomerGroup) -> void:
	g.eat_time_left = (rng.randf_range(20.0, 35.0) + 2.0 * g.size) * g.factor("estancia")
	g.set_state(CustomerGroup.State.COMIENDO)


func _charge(g: CustomerGroup) -> void:
	g.set_state(CustomerGroup.State.SALIENDO)
	var service := 50.0
	if not g.service_scores.is_empty():
		service = 0.0
		for s in g.service_scores:
			service += s
		service /= g.service_scores.size()
	g.satisfaction = Satisfaction.score(satisfaction_parts(g, service))
	# Lo que haya hecho el gestor por ellos (disculpas, invitaciones...) cuenta.
	g.satisfaction = clampf(g.satisfaction + g.mood_bonus * 40.0, 0.0, 100.0)
	if g.is_critic:
		# La reseña de un crítico pesa como la de muchos clientes.
		reputation = clampf(reputation + (g.satisfaction / 100.0 - reputation) * 0.3, 0.0, 1.0)
		announcement.emit("¡Era un crítico gastronómico! Su reseña: %.1f/5" % (1.0 + g.satisfaction / 25.0), g.members[0].last_cell)
	# Las propinas son del personal, no entran en la caja del restaurante.
	var tip := g.bill * maxf(0.0, (g.satisfaction - 70.0) / 300.0) * g.factor("propina")
	finances.earn("ventas", g.bill)
	day_stats["propinas_personal"] += tip
	day_stats["grupos_servidos"] += 1
	day_stats["clientes_servidos"] += g.size
	day_stats["satisfaccion_total"] += g.satisfaction
	_update_reputation(g.satisfaction)
	var note := _visit_note(g, satisfaction_parts(g, service))
	if g.wc_denied and g.satisfaction < 80.0:
		note = "No había baños"
	_remember_visit(g, note)
	_leave(g)


## Cómo valora cada parte de la visita este grupo: lo exigente que es con la comida, lo
## que le importa el ambiente o la limpieza y lo que mira el precio dependen de quiénes son.
func satisfaction_parts(g: CustomerGroup, service: float) -> Dictionary:
	var food := g.food_quality_sum / maxi(1, g.dishes.size())
	return {
		"comida": food - (g.factor("exigencia") - 1.0) * 30.0,
		"tiempo": clampf(100.0 - g.wait_penalty * 50.0, 0.0, 100.0),
		"trato": service,
		"ambiente": ambience_score(g),
		"limpieza": 100.0 - (100.0 - cleanliness()) * g.factor("limpieza"),
		"calidad_precio": Satisfaction.value_for_money(g.bill, g.fair_bill, g.factor("sensibilidad_precio")),
	}


## Cómo valora el grupo el sitio donde se ha sentado: el ambiente de su mesa (70 %) y lo
## cómodas que son las sillas (30 %), más o menos según lo que le importe y si le gusta el
## estilo que domina alrededor.
func ambience_score(g: CustomerGroup) -> float:
	var amb := layout.ambiente
	var comfort := g.comfort
	var style := ""
	if g.table != null:
		amb = g.table.ambience
		comfort = g.table.comfort
		style = g.table.style
	var place := 0.7 * amb + 0.3 * comfort
	var weight := g.factor("valor_ambiente") * style_affinity(g, style)
	return clampf(50.0 + (place - 50.0) * weight, 0.0, 100.0)


## ×1,15 si al grupo le gusta la colección, ×0,9 si no (media de sus miembros).
func style_affinity(g: CustomerGroup, style: String) -> float:
	var col: Dictionary = layout.collections.get(style, {})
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


## Lo que se lleva en la memoria: lo mejor o lo peor de la visita.
func _visit_note(g: CustomerGroup, parts: Dictionary) -> String:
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
func _remember_visit(g: CustomerGroup, note: String) -> void:
	for p in g.people:
		if p != null:
			p.remember(day(), g.satisfaction, note)


# --- Ánimo del personal ------------------------------------------------------------

## El trabajo continuo cansa y desanima poco a poco; los ratos tranquilos lo recuperan.
func _update_staff_mood(dt: float) -> void:
	for s in staff:
		s.now = minutes
		s.mover.speed = Mover.BASE_SPEED * s.speed_factor()
		if s.is_busy():
			s.moral = maxf(0.0, s.moral - dt * 0.015)
		else:
			s.moral = minf(100.0, s.moral + dt * 0.02)


# --- Cocina -----------------------------------------------------------------

func _update_cooks(dt: float) -> void:
	for c in cooks():
		_walk(c.mover, "s%d" % c.id, dt)
		if c.mover.arrived() and c.mover.last_cell != c.home and cell_free_for(c.home, "s%d" % c.id):
			c.mover.go_to(layout, c.home)
		while c.tickets.size() < c.cooking_capacity() + layout.kitchen_capacity and not kitchen_queue.is_empty():
			var ticket: Dictionary = kitchen_queue.pop_front()
			ticket["tiempo"] = _cooking_time(recipes[ticket["receta"]], c.velocidad)
			c.tickets.append(ticket)
		for ticket in c.tickets:
			ticket["tiempo"] -= dt
		for ticket in c.tickets.filter(func(t: Dictionary): return t["tiempo"] <= 0.0):
			_finish_dish(c, ticket)
		c.tickets = c.tickets.filter(func(t: Dictionary): return t["tiempo"] > 0.0)


## Minutos que tarda en hacerse un plato: según lo rápido que sea quien cocina y el equipo.
func _cooking_time(recipe: Dictionary, velocidad: float) -> float:
	return float(recipe["tiempo_prep_min"]) * lerpf(1.4, 0.7, velocidad / 100.0) * (1.0 - minf(layout.kitchen_speed, MAX_KITCHEN_SPEED))


## ¿Hay en la cocina el equipo que pide este plato?
func can_cook(recipe_id: String) -> bool:
	return layout.has_equipment(recipes[recipe_id].get("equipo", []))


## Platos de la carta que no se pueden hacer por falta de equipo: [{receta, falta}].
func dishes_without_equipment() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for recipe_id in menu:
		var missing := layout.missing_equipment(recipes[recipe_id].get("equipo", []))
		if not missing.is_empty():
			list.append({ "receta": recipe_id, "falta": missing })
	return list


## Cuántos platos más puede tener el gestor al fuego a la vez (según habilidad y equipo).
func manager_free_slots() -> int:
	return manager.cooking_capacity() + layout.kitchen_capacity - manager.tickets.size()


## Minutos que le lleva preparar un plato (con el mismo plato seguido, menos).
func _prep_time(recipe_id: String, batch: bool) -> float:
	var recipe: Dictionary = recipes[recipe_id]
	var t := maxf(0.5, float(recipe["tiempo_prep_min"]) * PREP_SHARE * lerpf(1.4, 0.7, manager.velocidad / 100.0))
	return t * (BATCH_PREP_FACTOR if batch else 1.0) / manager.speed_factor()


## Si hay algo que preparar y sitio al fuego, empieza a preparar el siguiente plato.
func _manager_next_prep(w) -> bool:
	if kitchen_queue.is_empty() or manager_free_slots() <= 0:
		return false
	var recipe_id: String = kitchen_queue[0]["receta"]
	w.task["fase"] = "atender"
	w.task["tiempo"] = _prep_time(recipe_id, recipe_id == manager.last_prepared)
	w.task["texto"] = "Preparando " + String(recipes[recipe_id]["nombre"]).to_lower()
	return true


## Termina de preparar el plato que tenía entre manos y lo pone en el fuego.
func _manager_put_on_fire() -> void:
	if kitchen_queue.is_empty() or manager_free_slots() <= 0:
		return
	var ticket: Dictionary = kitchen_queue.pop_front()
	var recipe: Dictionary = recipes[ticket["receta"]]
	ticket["tiempo"] = _cooking_time(recipe, manager.velocidad) * (1.0 - PREP_SHARE)
	ticket["listo"] = false
	ticket["espera"] = 0.0
	manager.last_prepared = ticket["receta"]
	manager.tickets.append(ticket)


## Los platos se hacen solos; al terminar esperan a que el gestor los recoja (si pasa cerca
## los recoge él), y si se dejan mucho se pasan y acaban quemándose.
func _update_manager_dishes(dt: float) -> void:
	if manager.tickets.is_empty():
		return
	for ticket in manager.tickets:
		if ticket["listo"]:
			ticket["espera"] += dt
			if ticket["espera"] >= COOK_GRACE and not ticket.get("avisado", false):
				ticket["avisado"] = true
				announcement.emit("¡Se te pasa un plato en la cocina!", manager_cook_cell())
		else:
			ticket["tiempo"] -= dt
			if ticket["tiempo"] <= 0.0:
				ticket["listo"] = true
				ticket["espera"] = 0.0
	for ticket in manager.tickets.filter(func(t: Dictionary): return t["listo"] and t["espera"] >= BURN_AFTER):
		_burn_dish(ticket)
	if Vector2(manager.mover.last_cell).distance_to(Vector2(manager_cook_cell())) <= COLLECT_DISTANCE:
		_manager_collect_ready()


## El gestor saca del fuego los platos terminados: los que se han pasado salen peor.
func _manager_collect_ready() -> void:
	for ticket in manager.tickets.filter(func(t: Dictionary): return t["listo"]):
		var late := maxf(0.0, float(ticket["espera"]) - COOK_GRACE)
		_finish_dish(manager, ticket, late * OVERDONE_PENALTY)
		manager.tickets.erase(ticket)


## Un plato olvidado en el fuego se quema: se tira (y se pierde la comida) y hay que repetirlo.
func _burn_dish(ticket: Dictionary) -> void:
	manager.tickets.erase(ticket)
	day_stats["platos_tirados"] += 1
	var g: CustomerGroup = ticket["grupo"]
	announcement.emit("¡Se te ha quemado un plato!", manager_cook_cell())
	if g.state != CustomerGroup.State.ESPERANDO_COMIDA:
		return
	var recipe: Dictionary = recipes[ticket["receta"]]
	if inventory.can_make(recipe):
		inventory.consume(recipe)
		kitchen_queue.push_front({ "grupo": g, "receta": ticket["receta"] })
	else:
		g.mood_bonus -= 0.1  # Sin ingredientes para repetirlo: el plato no llega.


## Fogón donde cocina el gestor: uno que no sea el puesto de un cocinero, si hay.
func manager_cook_cell() -> Vector2i:
	for c in layout.cook_stations:
		if not cooks().any(func(s: StaffMember): return s.home == c):
			return c
	return layout.cook_stations[0] if not layout.cook_stations.is_empty() else layout.manager_home


func _finish_dish(cook, ticket: Dictionary, penalty := 0.0) -> void:
	var g: CustomerGroup = ticket["grupo"]
	var recipe_id: String = ticket["receta"]
	if g.state != CustomerGroup.State.ESPERANDO_COMIDA:
		day_stats["platos_tirados"] += 1
		return
	var difficulty := float(recipes[recipe_id]["dificultad"])
	g.food_quality_sum += clampf(cook.effective_skill() + 15.0 - difficulty * 5.0 + rng.randf_range(-8.0, 8.0) - penalty, 0.0, 100.0)
	g.dishes_ready += 1
	day_stats["platos"][recipe_id] = day_stats["platos"].get(recipe_id, 0) + 1


# --- Día --------------------------------------------------------------------

func _restock() -> void:
	var cost := inventory.restock_to(stock_targets, ingredients) * (1.0 - purchase_discount())
	if cost > 0.0:
		finances.spend("materia_prima", cost)


# --- Proveedores -------------------------------------------------------------------

## ¿Los pedidos se hacen solos? Sí en el modo clásico o si hay alguien en Compras.
func ordering_automatic() -> bool:
	return automatic_orders or _has_role("compras")


## Lo que se ahorra al comprar (0-1): solo si hay alguien en Compras, según lo bueno que sea.
func purchase_discount() -> float:
	var best := 0.0
	for s in staff:
		if s.rol == "compras":
			best = maxf(best, s.aptitude("compras"))
	return 0.0 if best <= 0.0 else 0.03 + best / 100.0 * 0.09


## Lo que costaría el pedido de hoy: completar las existencias hasta lo que se quiere tener.
func order_cost() -> float:
	return inventory.order_cost(stock_targets, ingredients) * (1.0 - purchase_discount())


## Cuándo llega el próximo pedido: hoy si aún no han dado las 11:00, y si no, mañana.
func next_delivery_text() -> String:
	var today := hour() < RESTOCK_HOUR
	return "%s a las %02d:00" % ["hoy" if today else "mañana", RESTOCK_HOUR]


## Hace el pedido a los proveedores para la próxima entrega.
func place_order() -> String:
	if ordering_automatic():
		return "Tu gente de Compras ya hace el pedido cada día"
	if order_placed:
		return "Ya has hecho el pedido: llega %s" % next_delivery_text()
	order_placed = true
	return ""


func cancel_order() -> void:
	order_placed = false


## Raciones de cada plato que se quieren tener preparadas al pedir por primera vez.
const DEFAULT_PORTIONS := 20


## Pone un plato en la carta (al precio recomendado) y añade a la lista de la compra los
## ingredientes que aún no se pedían. Devuelve "" o el motivo de que no se pueda.
func add_dish(recipe_id: String, price: float = -1.0) -> String:
	if not recipes.has(recipe_id):
		return "Ese plato no existe"
	if menu.has(recipe_id):
		return "Ya está en la carta"
	menu[recipe_id] = price if price > 0.0 else roundf(float(recipes[recipe_id]["precio_sugerido"]) * price_level * 2.0) / 2.0
	var parts: Dictionary = recipes[recipe_id]["ingredientes"]
	for ingredient_id in parts:
		if not stock_targets.has(ingredient_id):
			stock_targets[ingredient_id] = _suggested_target(ingredient_id, float(parts[ingredient_id]) * portions)
	return ""


## Quita un plato de la carta; los ingredientes que ya no usa ningún plato salen de la lista
## de la compra (lo que quede en la despensa se conserva).
func remove_dish(recipe_id: String) -> void:
	if not menu.erase(recipe_id):
		return
	for ingredient_id in recipes[recipe_id]["ingredientes"]:
		if not ingredient_is_needed(ingredient_id):
			stock_targets.erase(ingredient_id)


func set_dish_price(recipe_id: String, price: float) -> void:
	if menu.has(recipe_id):
		menu[recipe_id] = clampf(roundf(price * 2.0) / 2.0, 0.5, 200.0)


## ¿Lo usa algún plato de la carta? (las bebidas de la barra se piden siempre)
func ingredient_is_needed(ingredient_id: String) -> bool:
	if ingredient_id == "bebidas":
		return true
	for recipe_id in menu:
		if recipes[recipe_id]["ingredientes"].has(ingredient_id):
			return true
	return false


## Platos de la carta que usan un ingrediente.
func dishes_using(ingredient_id: String) -> Array[String]:
	var list: Array[String] = []
	for recipe_id in menu:
		if recipes[recipe_id]["ingredientes"].has(ingredient_id):
			list.append(recipes[recipe_id]["nombre"])
	return list


## Platos de la carta para los que ahora mismo no hay ingredientes en la despensa.
func dishes_without_stock() -> Array[String]:
	var list: Array[String] = []
	for recipe_id in menu:
		if not inventory.can_make(recipes[recipe_id]):
			list.append(recipe_id)
	return list


## Cuánto se pide de golpe de un ingrediente: de 10 en 10 los que se cuentan por unidades.
func stock_step(ingredient_id: String) -> float:
	return 10.0 if ingredients[ingredient_id]["unidad"] == "ud" else 0.5


func _suggested_target(ingredient_id: String, amount: float) -> float:
	var step := stock_step(ingredient_id)
	return maxf(step, ceilf(amount / step) * step)


## Cambia para cuántas raciones de cada plato se compra y recalcula la lista de la compra
## de los ingredientes de la carta (las bebidas no cambian).
func set_portions(amount: int) -> void:
	portions = clampi(amount, 5, 200)
	var needed := {}
	for recipe_id in menu:
		var parts: Dictionary = recipes[recipe_id]["ingredientes"]
		for ingredient_id in parts:
			needed[ingredient_id] = float(needed.get(ingredient_id, 0.0)) + float(parts[ingredient_id]) * portions
	for ingredient_id in needed:
		stock_targets[ingredient_id] = _suggested_target(ingredient_id, needed[ingredient_id])


## ¿Hace falta pedir? (los pedidos son manuales, no está hecho y falta género)
func needs_order() -> bool:
	return not ordering_automatic() and not order_placed and not menu.is_empty() \
			and (_stock_is_low() or not dishes_without_stock().is_empty())


## Cantidad que se quiere tener de un ingrediente tras cada pedido.
func set_stock_target(ingredient_id: String, amount: float) -> void:
	if stock_targets.has(ingredient_id):
		stock_targets[ingredient_id] = maxf(0.0, amount)


func _deliver_order() -> void:
	if ordering_automatic() or order_placed:
		_restock()
	order_placed = false


## ¿Falta mucho de algún ingrediente? (para el aviso de que hay que pedir)
func _stock_is_low() -> bool:
	for ingredient_id in stock_targets:
		var target := float(stock_targets[ingredient_id])
		if target > 0.0 and inventory.amount(ingredient_id) < 0.4 * target:
			return true
	return false


func _close_day() -> void:
	refresh_candidates()
	_warned_no_drinks = false
	bar_dirty = 0  # El servicio de limpieza de la noche también deja la barra impecable.
	wc_dirt.clear()
	rooms_changed.emit()
	# Por la noche el gestor descansa.
	manager.energy = 100.0
	# El servicio de limpieza de la noche deja el local impecable para mañana.
	for t in layout.tables:
		t.dirty = false
		t.cleaner = null
	stains.clear()
	var wages := 0.0
	for s in staff:
		wages += s.salario_dia
		# Una noche de descanso: el ánimo vuelve en parte a lo normal.
		s.moral = lerpf(s.moral, 70.0, 0.4)
	finances.spend("personal", wages)
	for k in fixed_costs:
		finances.spend(k, float(fixed_costs[k]))
	_apply_today_schedule()
	_plan_inspection()
	_resolve_license()
	var report := finances.close_day()
	var served: int = day_stats["grupos_servidos"]
	report.merge(day_stats)
	report["dia"] = int(minutes) / MINUTES_PER_DAY
	report["satisfaccion_media"] = day_stats["satisfaccion_total"] / served if served > 0 else 0.0
	report["reputacion"] = average_stars()
	report["dia_semana"] = Calendar.long_text(report["dia"] - 1)
	history.append({ "dia": report["dia"], "ingresos": finances.total(report["ingresos"]), "gastos": finances.total(report["gastos"]),
			"beneficio": report["beneficio"], "clientes": report.get("clientes_servidos", 0), "reputacion": report["reputacion"] })
	if history.size() > 30:
		history.pop_front()
	_reset_day_stats()
	day_closed.emit(report)


func _reset_day_stats() -> void:
	day_stats = {
		"grupos_servidos": 0,
		"clientes_servidos": 0,
		"grupos_perdidos": 0,
		"motivos_perdida": {},
		"satisfaccion_total": 0.0,
		"propinas_personal": 0.0,
		"platos": {},
		"platos_tirados": 0,
		"invitaciones": 0.0,
		"sin_banos": 0,
		"incidencias": [],
	}


## ¿Se ha pasado por el minuto `minute_of_day` entre `a` y `b`?
static func _crossed(a: float, b: float, minute_of_day: int) -> bool:
	return floori((a - minute_of_day) / MINUTES_PER_DAY) != floori((b - minute_of_day) / MINUTES_PER_DAY)
