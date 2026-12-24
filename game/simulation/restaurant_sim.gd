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
## Ha pasado algo en el servicio que se puede oír o ver (sonidos, efectos): "llegada",
## "cobro", "plato_listo", "plato_caido", "plato_quemado". `cell`: dónde.
signal service_event(kind: String, cell: Vector2i)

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
	"recoger_mesa": 4, "fregar": 5, "barra": 2, "limpiar_barra": 6, "limpiar_bano": 5.5, "guardar": 4.5, "lavar": 5 }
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
const CLEANING_TASKS := ["recoger_mesa", "fregar", "limpiar_barra", "limpiar_bano", "lavar"]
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
## Casillas de más que se acepta andar para rodear a alguien.
const MAX_DETOUR := 8
## Minutos parado a partir de los que sí compensa un rodeo largo (si el otro no viene de frente).
const LONG_DETOUR_AFTER := 3.0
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
## La visita de los clientes y su IA (customers.gd, customer_ai.gd).
var customers: Customers
var dishware: Dishware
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
## Gente que busca trabajo (se renueva cada día): {nombre, velocidad, trato, habilidad, salario_dia, rasgos}.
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
## Cantidades fijadas por el jugador, aunque coincidan con la propuesta de la carta.
## Al quitar la última receta dejamos de pedir el producto, pero recordamos el ajuste.
var fixed_stock_targets := {}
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
## Quién pasa por la acera y si entra (null si la partida no usa barrios).
var street: StreetCrowd = null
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
var _manager_origin := RestaurantLayout.NONE
var _next_group_id := 1
## IA del personal (docs/IA_PERSONAJES.md, fases 4 y 5): tareas de los camareros, vida propia
## (necesidades, descansos, relaciones) y cocina. Datos en personal_ia.json y rasgos_personal.json.
var staff_ai: StaffAI
var conditions: RoomConditions
var staff_life: StaffLife
var kitchen: Kitchen
## El camino de la comida (GDD 5.5): a quién se compra, cómo se guarda y lo que hay ya hecho.
## Datos en proveedores.json y despensa.json.
var suppliers: Suppliers
var pantry: Pantry
var forecast: PurchaseForecast
var prepared: PreparedDishes
## Rasgos de carácter del personal: id -> datos.
var staff_traits: Dictionary = {}


## data: {ingredients, recipes, start, demand} tal y como los carga GameData.
func _init(data: Dictionary, start_minutes: float, random_seed: int = -1) -> void:
	if random_seed >= 0:
		rng.seed = random_seed
	else:
		rng.randomize()
	ingredients = data["ingredients"]
	recipes = data["recipes"]
	customers = Customers.new(self, data.get("clientes_ia", {}), data.get("acciones_clientes", []))
	var start: Dictionary = data["start"]
	layout = RestaurantLayout.new(start["local"], data.get("muebles", {}), data.get("acabados", {}))
	conditions = RoomConditions.new(self, data.get("ambiente_local", {}))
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
		population = Population.new(barrio, data["perfiles"], data["rasgos"], rng, data.get("vida_barrio", {}), customers.orders.diets)
		street = StreetCrowd.new(hash([rng.seed, "calle"]))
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
	staff_traits = data.get("rasgos_personal", {})
	var staff_cfg: Dictionary = data.get("personal_ia", {})
	staff_ai = StaffAI.new(self, staff_cfg.get("tareas", {}))
	staff_life = StaffLife.new(self, staff_cfg)
	kitchen = Kitchen.new(self, staff_cfg.get("cocina", {}))
	suppliers = Suppliers.new(self, data.get("proveedores", {}))
	pantry = Pantry.new(self, data.get("despensa", {}))
	dishware = Dishware.new(self, data.get("despensa", {}).get("vajilla", {}))
	forecast = PurchaseForecast.new(self)
	prepared = PreparedDishes.new(self, data.get("despensa", {}).get("tandas", {}))
	for d in start["personal"]:
		var member := StaffMember.new(d, staff.size() + 1, layout.waiter_homes[0])
		staff_life.setup_member(member, d.get("rasgos", null))
		staff.append(member)
	assign_homes(true)
	refresh_candidates()
	manager = Manager.new(layout.manager_home)
	minutes = start_minutes
	_reset_day_stats()
	_apply_today_schedule()
	_plan_inspection()
	if not data.get("pedidos_manuales", false):
		suppliers.deliver(false)  # En un local nuevo la despensa empieza vacía.


func update(dt: float) -> void:
	var previous := minutes
	minutes += dt
	if _crossed(previous, minutes, ORDER_REMINDER_HOUR * 60) and not ordering_automatic() and not order_placed and _stock_is_low():
		announcement.emit("Falta hacer el pedido a los proveedores: llegan a las %02d:00" % RESTOCK_HOUR, manager.mover.last_cell)
	if _crossed(previous, minutes, RESTOCK_HOUR * 60):
		_deliver_order()
	pantry.update_boxes()
	_spawn_customers(dt)
	conditions.update(dt)
	_update_groups(dt)
	dishware.update(dt)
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
			and missing_essentials().is_empty()


## Plazas para pedir de la carta. No dependen de que haya copas de espera,
## un empleado dedicado a la barra o algún asiento libre en este instante.
func has_counter_service() -> bool:
	return not layout.counter_seats().is_empty() and customers.orders.bar_service()


## Sin puestos disponibles todavía se debe reconocer la barra a medio montar.
func uses_bar_setup() -> bool:
	return customers.orders.bar_service(true) and (not layout.kitchen_works() or pantry.plan()["barra"])


## El grupo tiene que caber junto, aunque de momento tenga que esperar.
func bar_group_limit() -> int:
	var limit := layout.counter_seating.largest
	for table in layout.tables:
		limit = maxi(limit, table.capacity())
	return limit


## En un bar, los bajos del mostrador y la vitrina hacen de despensa.
## La cocina de restaurante sigue necesitando su almacén para una carta completa.
func missing_essentials() -> Array[String]:
	# Hasta elegir la carta sirven los dos montajes. No exigir una cocina
	# de restaurante a quien acaba de empezar un bar.
	if menu.is_empty():
		return LotPlan.missing(layout)
	var use_bar := uses_bar_setup()
	var missing := layout.missing_essentials(use_bar)
	if use_bar and not customers.orders.bar_service():
		missing.append("fogoncillo de barra para las tapas calientes")
	# Un restaurante puede estar terminado y aun así no tener dónde sentar a nadie.
	if not use_bar and layout.tables.is_empty():
		missing.append("una mesa")
	return missing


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
	object_id = layout.select_object(object_id)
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
	if not manager.task.is_empty():
		_end_waiter_task(manager)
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


## Trabajo continuo del gestor (ver Manager.covering) o "" (dejarlo).
func set_manager_covering(mode: String) -> void:
	if mode != "" and manager.exhausted():
		announcement.emit("Estás demasiado cansado para trabajar: tómate un café", manager.mover.last_cell)
		return
	var before := manager.covering_after if manager.covering == "almacen" else manager.covering
	_end_talk()
	_stop_manager_work()
	manager.stop()
	manager.covering = mode
	manager.covering_after = before if mode == "almacen" else ""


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
## (dos personas que se encuentran de frente se intercambian el sitio) si `forced` o si es el
## otro quien se está colando: si uno pasa, los dos se mueven a la vez y nadie queda encima.
func cell_free_for(cell: Vector2i, key: String, swap_from: Variant = null, forced := false) -> bool:
	if cell == layout.spawn_cell or _is_street_door(cell):
		return true
	for a in agents():
		if a[1] == key:
			continue
		var other: Mover = a[0]
		if not other.occupied_cells().has(cell):
			continue
		if swap_from != null and (forced or (other.ghost and not other.at_center())) and other.is_moving() and other.last_cell == cell and other.path[0] == swap_from:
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
			return cell_free_for(c, key, m.last_cell, m.ghost) and not crosses_diagonal(m.last_cell, c, key))
	if m.count_visit() >= LOOP_GHOST_AT and not m.ghost:
		# A su sitio de verdad, no a la casilla de al lado donde esperaba: si no, creería haber
		# llegado y se quedaría ahí para siempre (se veía al recoger el abrigo).
		m.go_to(layout, m.detour_to if m.detour_to != Mover.NO_DETOUR else m.goal)
		m.ghost = true
		m.reset_visits()
		forced_passes += 1
	if m.pos != before:
		# Avanzar hacia su destino cuenta como moverse; ir y venir en un pasillo (dos que se
		# esquivan a la vez sin fin) sigue contando como espera, para que acabe cediendo.
		var goal := Vector2(m.goal)
		if m.pos.distance_to(goal) < before.distance_to(goal):
			m.wait_time = 0.0
		else:
			m.wait_time += dt * 0.5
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
		# La paciencia vuelve a empezar: si no, al paso siguiente seguiría pasado de espera y
		# volvería a colarse (y a contar como otro cruce forzado) por el mismo atasco.
		m.wait_time = 0.0
		forced_passes += 1
		return
	if _detour_is_sensible(m, key, goal, others) and m.try_go_to(layout, goal, others) and (m.path.is_empty() or cell_free_for(m.path[0], key)):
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
		m.detour_to = real if goal != real else Mover.NO_DETOUR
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
			if layout.can_step(m.last_cell, c) and cell_free_for(c, key) and not others.has(c) and not layout.find_path(c, m.goal).is_empty():
				m.path.clear()
				m.path.append(c)
				return


## ¿Merece la pena rodear a quien le corta el paso? Si viene alguien de frente y el rodeo es
## mucho más largo que el camino directo, mejor esperar a que uno ceda: si no, los dos dan
## la vuelta entera al comedor en sentidos contrarios y se vuelven a encontrar de frente en el
## mismo pasillo, una y otra vez (se veía con dos camareros y el pasillo del pase). Si no
## vienen de frente (o acaba de ceder el paso), el otro suele seguir su camino enseguida: solo
## se da el rodeo largo tras un buen rato parado (se veía a clientes a dos pasos de la puerta
## dar la vuelta al comedor porque alguien se les cruzaba un momento).
func _detour_is_sensible(m: Mover, key: String, goal: Vector2i, others: Array[Vector2i]) -> bool:
	var head_on := false
	if not m.path.is_empty():
		var blocker := _agent_in(m.path[0], key)
		if blocker.is_empty():
			return true
		head_on = _head_on(m, blocker[0])
	if m.wait_time >= LONG_DETOUR_AFTER and not head_on:
		return true
	var direct := layout.find_path(m.last_cell, goal).size()
	var around := layout.find_path(m.last_cell, goal, others).size()
	return around > 0 and around <= direct + MAX_DETOUR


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
		drain *= conditions.manager_effort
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
	_update_manager_work(dt)
	kitchen.manager_cooking.update()


func _update_manager_work(dt: float) -> void:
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
		# Guardar el pedido se acaba: cuando no quedan cajas, vuelve a lo que hacía.
		if manager.covering == "almacen" and manager.task.is_empty() and pantry.boxes.is_empty():
			manager.covering = manager.covering_after
			manager.covering_after = ""
			manager.state = Manager.State.LIBRE
			manager.notice = "Pedido guardado"
		if manager.task.is_empty() and manager.state == Manager.State.TRABAJANDO and manager.covering == "":
			manager.state = Manager.State.LIBRE
		return
	# Al ceder el paso puede quedarse sin ruta en un hueco provisional.
	# Debe seguir buscando su destino hasta llegar o bloqueará el pasillo.
	if manager.state == Manager.State.LIBRE and not manager.mover.arrived():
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
			return CLEANING_TASKS + ["guardar"]
		"cocina":
			return ["cocinar", "guardar"]
		"almacen":
			return ["guardar"]
		"todo":
			return ["servir", "cobrar", "acomodar", "pedido", "cocinar", "barra", "guardar"] + CLEANING_TASKS
	return ["servir", "cobrar", "acomodar", "pedido", "limpiar_barra", "recoger_mesa", "lavar"]


func _end_talk() -> void:
	var who = manager.talking_to.get("entity")
	if who is StaffMember:
		who.talking = false


# --- Construcción ------------------------------------------------------------

## Empieza una reforma (al entrar en el modo construcción).
func begin_build_session() -> void:
	_bought_this_session.clear()
	stop_manager()
	# En un local aún vacío el gestor espera en el paso ya reservado, sin
	# ocupar la primera mesa o el lugar donde se va a abrir una puerta.
	if _manager_origin == RestaurantLayout.NONE and layout.open_plan and staff.is_empty() and groups.is_empty() and kitchen_queue.is_empty():
		_manager_origin = manager.mover.last_cell
		manager.mover = Mover.new(layout.reception_cell, manager.mover.speed)


func end_build_session() -> void:
	if _manager_origin == RestaurantLayout.NONE:
		return
	var home := layout.manager_home
	if _manager_origin != layout.reception_cell and layout.reachable_floor(_manager_origin):
		home = _manager_origin
	manager.mover = Mover.new(home, manager.mover.speed)
	_manager_origin = RestaurantLayout.NONE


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
	if dishware.busy(uid):
		return "Espera a que termine el lavado"
	var item := layout.furniture_by_uid(uid)
	var def: Dictionary = layout.catalog.get(item.get("tipo", ""), {})
	if def.has("objeto") and def["objeto"] in [manager.using, manager.target_object] \
			and layout.objects.get(def["objeto"], {}).get("celda") == item["celda"]:
		return "El gestor está usando este mueble o va de camino"
	if item.get("tipo") == "perchero":
		var spot := RoomReview.use_cell(layout, item["tipo"], item["celda"], item["rot"])
		for g in groups:
			if g.coat_cell == spot and (g.coat_state != "" or g.coat_left):
				return "Espera a que recojan los abrigos del perchero"
	if def.get("solo_en") == "aseos":
		var room_id: int = layout.room_at(item["celda"]).get("id", -1)
		if wc_cleaning.has(room_id) or groups.any(func(g): return g.wc_room == room_id and g.wc_state != ""):
			return "Espera a que terminen de usar o limpiar estos baños"
	if def.get("solo_en", "") == "barra" and layout.bar_stove() and not layout.kitchen_works() and prepared.cooking() > 0:
		return "Espera a que termine la tanda de tapas"
	if (def.get("puesto", false) or def.get("pase", false)) and (not groups.is_empty() or not kitchen_queue.is_empty()):
		return "No se puede tocar la cocina con clientes dentro"
	if def.get("solo_en", "") == "barra" and not groups.is_empty() and (not layout.kitchen_works() \
			or groups.any(func(g: CustomerGroup): return g.at_bar or (g.table != null and g.table.counter))):
		return "La barra está en uso. Espera a que se marchen los clientes"
	if item.get("tipo") == "barra_bar":
		for g in groups:
			if g.waiter != null and g.waiter.task.get("tipo") == "servir" and staff_ai.pickup_for(g) != StaffAI.Pickup.PASE:
				return "Espera a que se entregue la bandeja de la barra"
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
	if layout.table_for(uid) != null and layout.tables.size() == 1 and not groups.is_empty() and not has_counter_service():
		return "Espera a que se marchen los clientes para retirar la última mesa"
	return storage_sale_problem([uid])


## Antes de vender una nevera o derribar una barra entera se comprueba la
## capacidad que queda, incluyendo las raciones que siguen al fuego.
func storage_sale_problem(uids: Array) -> String:
	var lost := 0
	for uid in uids:
		var f := layout.furniture_by_uid(uid)
		lost += int(layout.catalog.get(f.get("tipo", ""), {}).get("guarda_platos", 0))
	if lost > 0 and lost > prepared.free_room():
		var extra := prepared.occupied() + lost - prepared.capacity()
		return "Falta sitio para %d %s. Sirve las raciones o añade otra nevera o barra" % [extra, "ración" if extra == 1 else "raciones"]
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
func paint_floor(cells: Array, material: String, room: Dictionary = {}) -> Dictionary:
	if not layout.floor_catalog.has(material):
		return { "problema": "Material desconocido", "casillas": 0, "coste": 0.0 }
	var changes := layout.floor_changes(cells, material)
	if changes.is_empty():
		return { "problema": "Ahí ya está puesto o no se puede pintar", "casillas": 0, "coste": 0.0 }
	var cost := 0.0 if free_build else floor_paint_cost(changes, material)
	if cost > 0.0 and cost > finances.money:
		return { "problema": "No hay dinero suficiente (cuesta %d €)" % int(cost), "casillas": 0, "coste": cost }
	if cost > 0.0:
		finances.spend("suelos", cost)
	layout.set_floor(changes, material, room)
	finishes_changed.emit()
	return { "problema": "", "casillas": changes.size(), "coste": cost }


func wall_part_price(part: String, id: String) -> float:
	if id == "":
		return 0.0
	var group: String = { "estilo": "estilos", "abertura": "aberturas", "adorno": "adornos", "puerta": "puertas" }[part]
	return float(layout.wall_catalog.get(group, {}).get(id, {}).get("precio", 0))


## Cambia el estilo, la ventana o el adorno de un segmento de pared. "" si se hizo, o el motivo.
func change_wall(key: Vector2i, part: String, id: String) -> String:
	return change_walls([key], part, id)["problema"]


## Una mano de pintura solo cobra los tramos que cambian. Antes de empezar
## comprueba la caja para no dejar una pared a medias ni reconstruirla por tramo.
func change_walls(keys: Array, part: String, id: String) -> Dictionary:
	var changes: Array[Vector2i] = []
	var first := ""
	for key in keys:
		var reason := layout.wall_problem(key, part, id)
		if reason == "" and not changes.has(key):
			changes.append(key)
		elif first == "":
			first = reason
	if changes.is_empty():
		return { "tramos": 0, "coste": 0.0, "problema": first if first != "" else "No hay tramos para cambiar" }
	var price := 0.0 if free_build else wall_part_price(part, id) * changes.size()
	if price > 0.0 and price > finances.money:
		return { "tramos": 0, "coste": price, "problema": "No hay dinero suficiente (cuesta %d €)" % int(price) }
	if price > 0.0:
		finances.spend("paredes", price)
	for key in changes:
		if part == "puerta":
			DoorStyles.apply(layout, key, id)
		else:
			layout.walls[key][part] = id
	layout._recompute_finish_effects()
	finishes_changed.emit()
	return { "tramos": changes.size(), "coste": price, "problema": "" }


## Avisa de una obra hecha desde fuera (LotBuilder): rehace caminos y acabados.
func notify_layout_changed() -> void:
	_check_open_rooms()
	_after_layout_change()
	finishes_changed.emit()


## Tras una reforma, quien iba andando recalcula su camino con los muebles nuevos (y el
## personal va a su puesto, que puede haber cambiado: un fogón nuevo, el pase movido...).
func _after_layout_change() -> void:
	conditions.invalidate()
	# Al reformar se limpia el suelo que ha quedado cubierto o sin acceso.
	# La tarea de fregar termina en cuanto desaparece la mancha.
	for c in stains.keys():
		if not layout.reachable_floor(c):
			stains.erase(c)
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
	# En un bar pequeño puede bastar una sola persona para la barra y las mesas.
	var solo_bar: bool = w.rol == "barra" and not _has_role("sala") \
			and (not layout.kitchen_works() or customers.orders.bar_service())
	if solo_bar:
		tasks.append_array(StaffMember.ROLE_TASKS["sala"])
	if w.rol == "sala" or solo_bar:
		if not _has_role("acomodador"):
			tasks.append("acomodar")
		if not _has_role("limpieza"):
			tasks.append_array(["recoger_mesa", "fregar", "limpiar_bano"])
			if not tasks.has("lavar"):
				tasks.append("lavar")
			if not _has_role("barra") and (has_counter_service() or dishware.bar_waiting()):
				tasks.append("limpiar_barra")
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
	staff_life.stop_personal(s)
	s.kitchen_step = {}
	if s.rol == "cocina":
		# Lo que estaba cocinando vuelve a la cola.
		kitchen.requeue(s.tickets)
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
		# Su carácter, con su propio azar (para no cambiar el resto del candidato).
		var traits_rng := RandomNumberGenerator.new()
		traits_rng.seed = hash([day(), i, name, "rasgos"])
		c["rasgos"] = StaffLife.random_traits(traits_rng, staff_traits)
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
	staff_life.setup_member(member, c.get("rasgos", []))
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
	staff_life.stop_personal(s)
	kitchen.requeue(s.tickets)
	finances.spend("personal", s.salario_dia)
	staff.erase(s)
	staff_life.relations.forget(s.id)
	assign_homes()
	return ""


# --- Habitaciones -------------------------------------------------------------

## Delimita una zona sin tabiques. Su primer equipo decide el uso. Solo se
## pone solera donde sigue habiendo hierba, respetando los acabados del local.
func plan_open_room(rect: Rect2i, commit := false) -> Dictionary:
	var cells: Array[Vector2i] = []
	var plan := { "problema": "", "coste": 0.0, "suelo": cells }
	if not rect.has_area() or not Rect2i(Vector2i.ZERO, layout.size).encloses(rect):
		plan["problema"] = "Dibuja la zona dentro del local"
		return plan
	plan["problema"] = layout.room_problem(RoomUsage.DEFAULT, rect, true, true)
	if plan["problema"] != "":
		return plan
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var c := Vector2i(x, y)
			if layout.floors.get(c, "") == LotPlan.GRASS:
				cells.append(c)
	if not free_build:
		plan["coste"] = room_cost(RoomUsage.DEFAULT, rect) + floor_paint_cost(cells, LotPlan.SLAB)
		if plan["coste"] > finances.money:
			plan["problema"] = "No hay dinero suficiente (cuesta %d €)" % int(plan["coste"])
			return plan
	if commit:
		layout.add_room(RoomUsage.DEFAULT, rect, true)
		var room := layout.room_at(rect.position)
		room["abierta"] = true
		layout.set_floor(cells, LotPlan.SLAB, room)
		if plan["coste"] > 0.0:
			finances.spend("obras", plan["coste"])
		notify_layout_changed()
	return plan


## El jugador también puede cerrar a mano una zona marcada como abierta.
func _check_open_rooms() -> void:
	for room in layout.rooms:
		if room.get("abierta", false) and room["rect"].size != layout.size and RoomReview.gaps(layout, room["rect"]).is_empty():
			room.erase("abierta")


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
		plan["paredes"] = WallPlan.border_cost(WallPlan.room_border(layout, rect))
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
		paint_floor(cells, layout.room_types[tipo].get("suelo", "vinilico"), room)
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
	for f in layout.furniture_in(room):
		if layout.catalog[f["tipo"]].get("pase", false):
			placed_groups["pase"] = true
	for item in layout.plan_equipment(room["tipo"], room["rect"]):
		if not layout.room_contains(room, item["celda"]):
			continue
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
	if free_build:
		return 0.0
	if _moves_entrance(edges, kind):
		return door_cost()
	return WallPlan.changes(layout, edges, kind) * (DOOR_PRICE if kind == "puerta" else WALL_PRICE)


func _moves_entrance(edges: Array, kind: String) -> bool:
	return kind == "puerta" and edges.size() == 1 and LotPlan.is_lot(layout) and WallPlan.is_facade(edges[0]) \
			and not LotPlan.is_entrance(layout, edges[0]) and layout.walls.has(edges[0])


## Construye paredes o una puerta en estos bordes (ver EdgeGrid). "" si se hizo, o el motivo.
func build_inner(edges: Array, kind: String) -> String:
	# Una puerta en la fachada de un solar es la entrada de los clientes: se lleva ahí.
	if _moves_entrance(edges, kind):
		return move_door(int(edges[0].y) / 2)
	var problem := WallPlan.build_problem(layout, edges, kind, people_cells())
	if problem != "":
		return problem
	var cost := inner_cost(edges, kind)
	if cost > 0.0 and cost > finances.money:
		return "No hay dinero suficiente (cuesta %d €)" % int(cost)
	if cost > 0.0:
		finances.spend("obras", cost)
	WallPlan.build(layout, edges, kind)
	notify_layout_changed()
	return ""


## Tira tramos sueltos o un trazo completo.
func demolish_inner(edges: Array) -> String:
	return _apply_demolition(WallPlan.demolition_plan(self, edges))


## Solo se quitan las divisiones propias de una zona de atención al público.
## Se conservan la fachada, el fondo y las medianeras de los otros cuartos.
func open_surround_plan(cell: Vector2i) -> Dictionary:
	var room := layout.room_at(cell)
	var edges: Array[Vector2i] = []
	var problem := ""
	if room.is_empty():
		problem = "Toca dentro de la sala que quieras abrir"
	elif room.tipo == "terraza":
		problem = "La terraza ya está al aire libre"
	elif room.tipo == "galeria":
		problem = "Usa Reformar para convertir el mirador en comedor o terraza"
	elif room.tipo not in ["comedor", "barra", "ropero"]:
		problem = "Solo puedes abrir de una vez un comedor, una barra o un ropero"
	else:
		edges = WallPlan.own_border(layout, room)
		if edges.is_empty():
			problem = "No hay tabiques propios. Se conservan el exterior y los muros compartidos"
	var plan := WallPlan.demolition_plan(self, edges)
	plan["rect"] = room.get("rect", Rect2i())
	if problem != "":
		plan.problema = problem
	return plan


func open_surround(cell: Vector2i) -> String:
	return _apply_demolition(open_surround_plan(cell), layout.room_at(cell))


func _apply_demolition(plan: Dictionary, opened: Dictionary = {}) -> String:
	if plan.problema != "":
		return plan.problema
	var gone := WallPlan.demolish(layout, plan.bordes)
	if plan.reembolso > 0.0:
		finances.earn("venta_muebles", plan.reembolso)
	# Las medianeras conservadas pueden sumar más de medio contorno.
	if not opened.is_empty():
		opened["abierta"] = true
	# Al desmontar los tabiques de un cuarto libre queda una zona abierta.
	# Una reforma posterior no debe levantar otra vez las paredes retiradas.
	for room in layout.rooms:
		if not room.get("libre", false) or room.get("abierta", false):
			continue
		var rect: Rect2i = room["rect"]
		if EdgeGrid.rect_border(rect).any(func(e): return gone.has(e)) and not RoomReview.is_walled(layout, rect):
			room["abierta"] = true
	_after_layout_change()
	finishes_changed.emit()
	return ""


## «Rodear» conserva la zona, el género, el equipo y los acabados del suelo.
## La puerta puede elegirse en el plano antes de pagar por la obra.
func surround_plan(cell: Vector2i, wish := RoomDoor.NONE) -> Dictionary:
	var room := layout.room_at(cell)
	var rect: Rect2i = room.get("rect", Rect2i())
	var exterior: bool = room.get("tipo", "") == "terraza"
	var plan := LotBuilder.room_plan(self, Rect2i() if exterior else rect, wish, true)
	plan["rect"] = rect
	if room.is_empty():
		plan.problema = "Toca dentro de una habitación o marca antes una zona abierta"
	elif exterior:
		plan.problema = "La terraza es exterior. Usa Reformar para convertirla en comedor o mirador"
	return plan


func surround_room(cell: Vector2i, wish := RoomDoor.NONE) -> String:
	return _apply_surround(surround_plan(cell, wish))


## Levanta las paredes que le faltan al contorno de un rectángulo, con una puerta.
func surround_rect(rect: Rect2i) -> String:
	return _apply_surround(LotBuilder.room_plan(self, rect, RoomDoor.NONE, true))


func _apply_surround(border: Dictionary) -> String:
	if border["problema"] != "":
		return border["problema"]
	WallPlan.build_border(layout, border)
	if border["coste"] > 0.0:
		finances.spend("obras", border["coste"])
	notify_layout_changed()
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
	if not free_build and float(expansion_quote(dw, dh)["precio"]) > finances.money:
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
	conditions.invalidate()
	stains.clear()
	for b in pantry.boxes:
		b["quien"] = null
	for s in staff:
		s.task = {}
		kitchen.requeue(s.tickets)  # Solo pueden ser tandas: con comandas no se hacen obras.
	assign_homes(true)
	manager.stop()
	if manager.task.has("tanda"):
		prepared.abandon(manager.task["tanda"])
	manager.mover = Mover.new(layout.reception_cell if _manager_origin != RestaurantLayout.NONE else layout.manager_home, manager.mover.speed)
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
	if price > refund and price - refund > finances.money:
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
	if not layout.coverage.is_empty() and not LotPlan.in_use(layout, Vector2i(0, row)):
		return "Dibuja primero el acceso al edificio o a la terraza en ese lado"
	if door_cost() > 0.0 and door_cost() > finances.money:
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
		"coverage": layout.coverage.duplicate(), "surface_edges": layout.surface_edges.duplicate(true),
		"entrance": layout.entrance_door, "stains": stains.duplicate(),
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
	layout.coverage = snap.get("coverage", {}).duplicate()
	layout.surface_edges = snap.get("surface_edges", {}).duplicate(true)
	layout.entrance_door = snap.get("entrance", layout.entrance_door)
	stains = snap.get("stains", stains).duplicate()
	_bought_this_session = snap["bought"].duplicate()
	layout._next_uid = snap["next_uid"]
	layout._next_room_id = snap["next_room"]
	facade.restore(snap.get("facade", facade.serialize()))
	layout._rebuild()
	_after_layout_change()
	finishes_changed.emit()


## Envoltorio: ver Customers.reserved_use_cells.
func _reserved_use_cells() -> Dictionary:
	return customers.reserved_use_cells()


## Envoltorio: ver Customers.update_bar.
func _update_bar(g: CustomerGroup, dt: float) -> void:
	customers.update_bar(g, dt)


## Envoltorio: ver Customers.seated_at_bar.
func _seated_at_bar(g: CustomerGroup) -> bool:
	return customers.seated_at_bar(g)


## ¿Funciona la barra? Hace falta alguien que la sirva, bebidas y que no esté hecha un asco.
func bar_open() -> bool:
	if layout.bar_stools().is_empty() or layout.bar_posts().is_empty() or not _has_role("barra"):
		return false
	return inventory.amount("bebidas") >= 2.0 and bar_dirty < BAR_MAX_DIRT


## Envoltorio: ver Customers.serve_bar.
func _serve_bar(g: CustomerGroup) -> void:
	customers.serve_bar(g)


## Envoltorio: ver Customers.update_coat.
func _update_coat(g: CustomerGroup, dt: float) -> void:
	customers.update_coat(g, dt)


## Baños que se pueden usar: funcionan (tienen inodoro y lavabo) y no están hechos un asco.
func usable_bathrooms() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for room in layout.rooms_of("aseos"):
		if layout.room_ready(room) and wc_dirt.get(room["id"], 0) < WC_MAX_DIRT:
			out.append(room)
	return out


## Cuántos pueden estar a la vez en los baños (ver Bathrooms.capacity).
func bathroom_capacity() -> int:
	var n := 0
	for room in usable_bathrooms():
		n += Bathrooms.capacity(layout, room)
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
		# Delante de un puesto, no dentro de la cabina.
		for f in layout.furniture_in(room):
			if Bathrooms.STALLS.has(f["tipo"]):
				return Bathrooms.front_of(layout, f)
		return layout.nearest_free_cell(room["rect"].position, from)
	return from


## Envoltorio: ver Customers.update_wc.
func _update_wc(g: CustomerGroup, dt: float) -> void:
	customers.update_wc(g, dt)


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
		if people > 0.0:
			_noise += (people + conditions.music_noise()) * dt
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
	elif Bathrooms.missing_public(layout, usable_bathrooms()) != "":
		problems.append("Faltan baños de %s" % Bathrooms.missing_public(layout, usable_bathrooms()))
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
			_add_group(_arrival_size(), [])
		return
	_update_market()
	var near: Dictionary = market["vecinos"]
	# Quien vive cerca conoce el sitio aunque esté escondido; aun así, verlo ayuda.
	var neighbor_rate := multiplier * (1.0 - visitor_base_share()) * lerpf(1.0, street_visibility(), 0.3) * float(near["factor"])
	for i in demand.arrivals(hour(), dt, neighbor_rate, rng):
		# Quien viene son vecinos de verdad (si a nadie le apetece venir, no viene nadie): los
		# que a esta hora suelen salir, casi siempre con su pareja, su familia o sus amigos.
		var outing := population.form_group(_arrival_size(), day(), hour(), rng, near["accept"])
		if not outing["personas"].is_empty() and _fits_party(outing["personas"].size()):
			_add_group(outing["personas"].size(), outing["personas"], outing)
	var far: Dictionary = market["de_paso"]
	for i in demand.arrivals(hour(), dt, multiplier * visitor_rate() * float(far["rate"]), rng):
		var visitors := population.visitor_group(_arrival_size(), rng, far["accept"], day(), hour())
		if not visitors.is_empty() and _fits_party(visitors.size()):
			_add_group(visitors.size(), visitors)


## Un local de una sola plaza atrae visitas individuales. No se separan
## familias ni grupos ya formados que se acercan desde la calle.
func _arrival_size() -> int:
	var size := demand.random_size(rng)
	return mini(size, bar_group_limit()) if uses_bar_setup() else size


func _fits_party(size: int) -> bool:
	return not uses_bar_setup() or size <= bar_group_limit()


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


## people: Neighbor de cada miembro (null para niños o anónimos). outing: lo que devuelve
## Population.form_group ({vinculo, nino}) si vienen con un vínculo.
func _add_group(size: int, people: Array, outing: Dictionary = {}) -> void:
	var g := CustomerGroup.new()
	g.id = _next_group_id
	_next_group_id += 1
	g.size = size
	g.tie_id = int(outing.get("vinculo", -1))
	if outing.get("nino", "") != "":
		# El hijo de la familia: siempre el mismo, en el sitio que le guardan (el último).
		g.child_member = people.rfind(null)
		g.child_name = outing["nino"]
	for p in people:
		if p != null:
			p.outing_day = day()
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
	service_event.emit("llegada", layout.spawn_cell)


## Algunos grupos son especiales: habituales, críticos, cumpleaños, familias con niños.
func _give_personality(g: CustomerGroup) -> void:
	# Con barrio, los niños vienen con su familia (form_group); sin él, en cualquier grupo grande.
	var head_profile: String = g.person(0).profile.get("id", "") if g.person(0) != null else ""
	var may_bring_child := g.child_member < 0 and (population == null or head_profile == "familia")
	if may_bring_child and g.size >= 3 and rng.randf() < 0.45:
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


## Al cerrar el día, quien vino se lo cuenta a sus allegados (WordOfMouth). Va al informe.
func _word_of_mouth() -> void:
	if population != null:
		day_stats["boca_a_boca"] = WordOfMouth.spread(population, day() - 1, rng)


## Lo que ve desde la acera quien se para a mirar el local (para StreetCrowd).
func street_view() -> Dictionary:
	var queue := 0
	for g in groups:
		if g.table == null:
			queue += 1
	return { "abierto": is_open_for_new_customers(), "dia": day(), "hora": hour(), "cola": queue,
			"precio": menu_price_ratio() if not menu.is_empty() else 1.0 }


## Alguien de la calle se ha parado a mirar: ¿entra? Si entra, llega como cualquier grupo.
## La escena de la calle lo pregunta; la decisión es de StreetCrowd (lógica pura).
func consider_entering(people: Array) -> bool:
	if street == null or population == null:
		return false
	if not street.decide(people, street_view(), population.social.get("calle", {})):
		return false
	return walk_in(people)


## Entran en el local unos vecinos que pasaban por la calle (por la misma vía que el resto
## de grupos). false si está cerrado o no hay nadie.
func walk_in(people: Array) -> bool:
	if people.is_empty() or not is_open_for_new_customers() or not _fits_party(people.size()):
		return false
	_add_group(people.size(), people)
	day_stats["de_la_calle"] = int(day_stats.get("de_la_calle", 0)) + 1
	var head: Neighbor = people[0]
	announcement.emit("%s pasaba por la calle y ha entrado" % head.nombre, layout.spawn_cell)
	return true


## Envoltorio: ver Customers.update.
func _update_groups(dt: float) -> void:
	customers.update(dt)


## Envoltorio: ver Customers.update_child.
func _update_child(g: CustomerGroup, dt: float) -> void:
	customers.update_child(g, dt)


## Envoltorio: ver Customers.random_free_cell_near.
func _random_free_cell_near(center: Vector2i, radius: int) -> Vector2i:
	return customers.random_free_cell_near(center, radius)


## Envoltorio: ver Customers.maybe_complain.
func _maybe_complain(g: CustomerGroup) -> void:
	customers.maybe_complain(g)


## Envoltorio: ver Customers.bother_neighbors_if_noisy.
func _bother_neighbors_if_noisy(g: CustomerGroup) -> void:
	customers.bother_neighbors_if_noisy(g)


## Envoltorio: ver Customers.update_queue_positions.
func _update_queue_positions() -> void:
	customers.update_queue_positions()


## Quien llega solo prefiere la barra. Los grupos se sientan en una mesa
## si hay sitio y, si no, en tantos taburetes juntos como necesiten.
func free_table_for(g: CustomerGroup) -> RestaurantLayout.Table:
	if g.table != null and g.table.counter and g.state == CustomerGroup.State.EN_COLA:
		return g.table
	var best: RestaurantLayout.Table = null
	for table in layout.tables:
		if table.group == null and not table.dirty and table.capacity() >= g.size:
			# La del tamaño justo; entre iguales, la que tiene más ambiente.
			if best == null or table.capacity() < best.capacity() \
					or (table.capacity() == best.capacity() and table.ambience > best.ambience + 0.5):
				best = table
	if (best == null or g.size == 1) and has_counter_service():
		var place := layout.counter_seating.find_place(self, g)
		if place != null:
			return place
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


## Envoltorio: ver Customers.seat.
func _seat(g: CustomerGroup) -> void:
	customers.seat(g)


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
			if not stains.has(c) and layout.reachable_floor(c):
				options.append(c)
	if not options.is_empty():
		stains[options[rng.randi() % options.size()]] = null


## Envoltorio: ver Customers.fed_up_reason.
func _fed_up_reason(g: CustomerGroup) -> String:
	return customers.fed_up_reason(g)


## Envoltorio: ver Customers.leave_angry.
func _leave_angry(g: CustomerGroup, reason: String) -> void:
	customers.leave_angry(g, reason)


## Envoltorio: ver Customers.leave.
func _leave(g: CustomerGroup) -> void:
	customers.leave(g)


func _update_reputation(satisfaction: float) -> void:
	reputation = clampf(reputation + (satisfaction / 100.0 - reputation) * 0.03, 0.0, 1.0)


# --- Camareros (y el gestor cuando echa una mano) ---------------------------------
# La lógica está en StaffAI (staff_ai.gd); aquí quedan los nombres de siempre.

func _update_waiters(dt: float) -> void:
	staff_ai.update_waiters(dt)


## Busca la tarea más urgente para `w` (camarero o gestor). `allowed`: si no está vacío,
## solo esas tareas. Devuelve si ha cogido alguna.
func _assign_waiter_task(w, allowed: Array = []) -> bool:
	return staff_ai.assign_task(w, allowed)


## La tarea pendiente más urgente (sin cogerla todavía), o vacío si no hay.
func _find_task(allowed: Array = []) -> Dictionary:
	return staff_ai.find_task(allowed)


func _preempt_for_dishes(w) -> void:
	staff_ai.preempt_for_dishes(w)


func _preempt_cleaning(w) -> void:
	staff_ai.preempt_cleaning(w)


func _better_task(current: Dictionary, candidate: Dictionary, allowed: Array) -> Dictionary:
	return staff_ai.better_task(current, candidate, allowed)


## Empieza una tarea {tipo, grupo|mesa|celda} para un camarero o el gestor.
func start_task(w, task: Dictionary) -> void:
	staff_ai.start_task(w, task)


func _progress_waiter_task(w, dt: float) -> void:
	staff_ai.progress(w, dt)


func _finish_task(w) -> void:
	staff_ai.finish(w)


func _end_waiter_task(w) -> void:
	staff_ai.end_task(w)


## Envoltorio: ver Customers.take_order.
func _take_order(g: CustomerGroup) -> void:
	customers.take_order(g)


## Envoltorio: ver Customers.choose_dish.
func _choose_dish(who: Neighbor = null) -> String:
	return customers.choose_dish(who)


## ¿Se le cae el plato a quien sirve? (StaffAI.drops_plate)
func _drops_plate(w) -> bool:
	return staff_ai.drops_plate(w)


## Envoltorio: ver Customers.serve.
func _serve(g: CustomerGroup) -> void:
	customers.serve(g)


## Envoltorio: ver Customers.charge.
func _charge(g: CustomerGroup) -> void:
	customers.charge(g)


## Envoltorio: ver Customers.satisfaction_parts.
func satisfaction_parts(g: CustomerGroup, service: float) -> Dictionary:
	return customers.satisfaction_parts(g, service)


## Envoltorio: ver Customers.ambience_score.
func ambience_score(g: CustomerGroup) -> float:
	return customers.ambience_score(g)


## Envoltorio: ver Customers.style_affinity.
func style_affinity(g: CustomerGroup, style: String) -> float:
	return customers.style_affinity(g, style)


## Envoltorio: ver Customers.visit_note.
func _visit_note(g: CustomerGroup, parts: Dictionary) -> String:
	return customers.visit_note(g, parts)


## Envoltorio: ver Customers.remember_visit.
func _remember_visit(g: CustomerGroup, note: String) -> void:
	customers.remember_visit(g, note)


# --- Ánimo del personal ------------------------------------------------------------

## Necesidades, momentos, moral, relaciones y descansos del personal (StaffLife).
func _update_staff_mood(dt: float) -> void:
	staff_life.update(dt)


# --- Cocina -----------------------------------------------------------------
# La lógica está en Kitchen (kitchen.gd); aquí quedan los nombres de siempre.

func _update_cooks(dt: float) -> void:
	kitchen.update_cooks(dt)


## Minutos que tarda en hacerse un plato: según lo rápido que sea quien cocina y el equipo.
func _cooking_time(recipe: Dictionary, velocidad: float) -> float:
	return kitchen.cooking_time(recipe, velocidad)


## ¿Hay en la cocina el equipo que pide este plato?
func can_cook(recipe_id: String) -> bool:
	return kitchen.can_cook(recipe_id)


## Platos de la carta que no se pueden hacer por falta de equipo: [{receta, falta}].
func dishes_without_equipment() -> Array[Dictionary]:
	return kitchen.dishes_without_equipment()


## Cuántos platos más puede tener el gestor al fuego a la vez (según habilidad y equipo).
func manager_free_slots() -> int:
	return kitchen.manager_free_slots()


func _prep_time(recipe_id: String, batch: bool) -> float:
	return kitchen.prep_time(recipe_id, batch)


func _manager_next_prep(w) -> bool:
	return kitchen.manager_next_prep(w)


func _manager_put_on_fire() -> void:
	kitchen.manager_put_on_fire()


func _update_manager_dishes(dt: float) -> void:
	kitchen.update_manager_dishes(dt)


func _manager_collect_ready() -> void:
	kitchen.manager_collect_ready()


func _burn_dish(ticket: Dictionary) -> void:
	kitchen.burn_dish(ticket)


## Fogón donde cocina el gestor: uno que no sea el puesto de un cocinero, si hay.
func manager_cook_cell() -> Vector2i:
	return kitchen.manager_cook_cell()


func _finish_dish(cook, ticket: Dictionary, penalty := 0.0) -> void:
	kitchen.finish_dish(cook, ticket, penalty)


# --- Día --------------------------------------------------------------------

## Llena la despensa sin pasar por la entrega (la abre ya guardada).
func _restock() -> void:
	suppliers.deliver(false)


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
	return suppliers.quote(suppliers.needed())["total"]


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


## La carta rápida conserva los platos que siguen en ella, con su precio.
func use_bar_menu() -> void:
	var dishes := customers.orders.bar_menu()
	_change_menu(dishes.filter(func(id): return not menu.has(id)),
			menu.keys().filter(func(id): return not dishes.has(id)))


## Pone un plato en la carta. Devuelve "" o el motivo de que no se pueda.
func add_dish(recipe_id: String, price: float = -1.0) -> String:
	if not recipes.has(recipe_id):
		return "Ese plato no existe"
	if menu.has(recipe_id):
		return "Ya está en la carta"
	_change_menu([recipe_id], [], price)
	return ""


## Quita un plato de la carta; los ingredientes que ya no usa ningún plato salen de la lista
## de la compra (lo que quede en la despensa se conserva).
func remove_dish(recipe_id: String) -> void:
	if menu.has(recipe_id):
		_change_menu([], [recipe_id])


## Recalcula la compra una vez cambiada toda la carta. Así se redondea la suma
## de cada ingrediente y se conservan las cantidades fijadas por el jugador.
func _change_menu(added: Array, removed: Array, price := -1.0) -> void:
	for id in removed:
		menu.erase(id)
		prepared.forget(id)
	for id in added:
		menu[id] = price if price > 0.0 else roundf(float(recipes[id]["precio_sugerido"]) * price_level * 2.0) / 2.0
	# Las tandas retiradas ya han dejado sitio para las nuevas tapas.
	if pantry.plan()["barra"] and customers.orders.bar_service(true):
		for id in added:
			if customers.orders.hot_snack(id):
				prepared.suggest_for_bar(id)
	_refresh_stock_targets()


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


## Platos de la carta que ahora mismo no se pueden servir: ni ingredientes ni ninguno hecho.
func dishes_without_stock() -> Array[String]:
	var list: Array[String] = []
	for recipe_id in menu:
		if prepared.count(recipe_id) == 0 and not inventory.can_make(recipes[recipe_id]):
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
	_refresh_stock_targets()


func _refresh_stock_targets() -> void:
	forecast.reset()
	var suggested := _menu_targets()
	for id in stock_targets.keys():
		if id != "bebidas" and not suggested.has(id):
			stock_targets.erase(id)
	for id in suggested:
		stock_targets[id] = fixed_stock_targets.get(id, suggested[id])


func _menu_targets() -> Dictionary:
	var needed := {}
	for recipe_id in menu:
		var parts: Dictionary = recipes[recipe_id]["ingredientes"]
		for ingredient_id in parts:
			needed[ingredient_id] = float(needed.get(ingredient_id, 0.0)) + float(parts[ingredient_id]) * portions
	for ingredient_id in needed:
		needed[ingredient_id] = _suggested_target(ingredient_id, needed[ingredient_id])
	return needed


## ¿Hace falta pedir? (los pedidos son manuales, no está hecho y falta género)
func needs_order() -> bool:
	return not ordering_automatic() and not order_placed and not menu.is_empty() \
			and (_stock_is_low() or not dishes_without_stock().is_empty())


## Cantidad que se quiere tener de un ingrediente tras cada pedido.
func set_stock_target(ingredient_id: String, amount: float) -> void:
	if stock_targets.has(ingredient_id):
		forecast.previous.erase(ingredient_id)
		stock_targets[ingredient_id] = maxf(0.0, amount)
		# Las bebidas de espera tienen un objetivo propio, independiente de la carta.
		if ingredient_id != "bebidas":
			fixed_stock_targets[ingredient_id] = stock_targets[ingredient_id]


func reset_stock_target(ingredient_id: String) -> void:
	if fixed_stock_targets.erase(ingredient_id):
		var suggested := _menu_targets()
		if suggested.has(ingredient_id):
			stock_targets[ingredient_id] = suggested[ingredient_id]


func _deliver_order() -> void:
	if ordering_automatic() or order_placed:
		suppliers.deliver(true)
	forecast.reset()
	order_placed = false


## ¿Falta mucho de algún ingrediente? (para el aviso de que hay que pedir)
func _stock_is_low() -> bool:
	for ingredient_id in stock_targets:
		var target := float(stock_targets[ingredient_id])
		if target > 0.0 and inventory.amount(ingredient_id) < 0.4 * target:
			return true
	return false


func _close_day() -> void:
	var was_open := open_today
	refresh_candidates()
	_warned_no_drinks = false
	bar_dirty = 0  # El servicio de limpieza de la noche también deja la barra impecable.
	dishware.close_day()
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
	_word_of_mouth()
	# Lo caducado y lo que no cabe se tira: se ve en el informe del día.
	prepared.close_day(day_stats["platos"], was_open)
	pantry.close_day()
	forecast.close_day()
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
		"servicio": ServiceLog.empty(),
		"grupos_servidos": 0,
		"clientes_servidos": 0,
		"grupos_perdidos": 0,
		"motivos_perdida": {},
		"satisfaccion_total": 0.0,
		"propinas_personal": 0.0,
		"platos": {},
		"platos_tirados": 0,
		"piezas_lavadas": 0,
		"minutos_sin_vajilla": 0.0,
		"coste_lavado": 0.0,
		# Género y platos hechos que se han echado a perder (en euros y qué ha sido).
		"merma": 0.0,
		"merma_detalle": {},
		"raciones_caducadas": {},
		"raciones_servidas": {},
		"faltas_genero": 0,
		"agotados": {},
		"platos_caducados": 0,
		"platos_preparados": 0,
		"invitaciones": 0.0,
		"sin_banos": 0,
		"incidencias": [],
	}


## ¿Se ha pasado por el minuto `minute_of_day` entre `a` y `b`?
static func _crossed(a: float, b: float, minute_of_day: int) -> bool:
	return floori((a - minute_of_day) / MINUTES_PER_DAY) != floori((b - minute_of_day) / MINUTES_PER_DAY)
