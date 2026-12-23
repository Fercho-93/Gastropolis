class_name PreparedDishes
extends RefCounted
## Los platos hechos por adelantado (GDD 5.5): el gestor dice cuántas raciones de cada plato
## quiere tener listas (objetivos) o encarga una tanda suelta, y la cocina las prepara en los
## ratos en que no hay comandas. Se guardan en la nevera, duran unos días según el plato y, al
## pedirlas, solo hay que darles el último toque. Lo que da cada tanda está en "tanda" de
## recipes.json; los platos que no lo tienen (un entrecot) se hacen siempre al momento.
##
## Un plato pasa por tres formas en la cola y los fogones (los "tickets"):
## - {grupo, receta}: hacerlo entero para una mesa.
## - {grupo, receta, hecho: true, calidad}: ya estaba hecho; solo hay que acabarlo.
## - {grupo: null, receta, tanda: n}: preparar n raciones para guardarlas.

var sim: RestaurantSim
var cfg: Dictionary
## Raciones que se quieren tener siempre hechas: receta -> cantidad.
var targets: Dictionary = {}
## Raciones encargadas sueltas ("cocinar una tanda"), por hacer: receta -> cantidad.
var requests: Dictionary = {}
## Lo que hay hecho, de lo más antiguo a lo más nuevo: receta -> [{cantidad, dia, calidad}].
var ready: Dictionary = {}
## Raciones que se venden al día, de media (los últimos días pesan más): receta -> raciones.
var sold: Dictionary = {}


func _init(restaurant: RestaurantSim, config: Dictionary) -> void:
	sim = restaurant
	cfg = config


## Datos de la tanda de un plato, o {} si se hace siempre al momento.
func batch_data(recipe_id: String) -> Dictionary:
	return sim.recipes[recipe_id].get("tanda", {})


func can_prepare(recipe_id: String) -> bool:
	return not batch_data(recipe_id).is_empty()


# --- Lo que hay -------------------------------------------------------------------------------

func count(recipe_id: String) -> int:
	var n := 0
	for lot in ready.get(recipe_id, []):
		n += int(lot["cantidad"])
	return n


func total() -> int:
	var n := 0
	for recipe_id in ready:
		n += count(recipe_id)
	return n


## Raciones que caben hechas (en las neveras).
func capacity() -> int:
	return sim.pantry.plan()["platos"]


func add(recipe_id: String, amount: int, quality: float, cooked_day: int = -1) -> void:
	_store(ready, recipe_id, amount, quality, sim.day() if cooked_day < 0 else cooked_day)


## Una ración devuelta debe salir antes que una tanda más reciente.
static func _store(shelves: Dictionary, recipe_id: String, amount: int, quality: float, cooked_day: int) -> void:
	if amount <= 0:
		return
	var list: Array = shelves.get(recipe_id, [])
	var lot := { "cantidad": amount, "dia": cooked_day, "calidad": quality }
	var at := list.bsearch_custom(lot, func(a, b): return a["dia"] < b["dia"], false)
	list.insert(at, lot)
	shelves[recipe_id] = list


## Saca una ración (de las más antiguas). Devuelve {calidad, dia}, o {} si no hay.
func take(recipe_id: String) -> Dictionary:
	var list: Array = ready.get(recipe_id, [])
	if list.is_empty():
		return {}
	var lot: Dictionary = list[0]
	lot["cantidad"] -= 1
	if lot["cantidad"] <= 0:
		list.pop_front()
	if list.is_empty():
		ready.erase(recipe_id)
	return { "calidad": lot["calidad"], "dia": lot["dia"] }


## Días que le quedan a lo más antiguo que hay hecho (-1 si no hay). 1 = esta noche se tira.
func days_left(recipe_id: String) -> int:
	var list: Array = ready.get(recipe_id, [])
	return -1 if list.is_empty() else maxi(1, int(list[0]["dia"]) + int(batch_data(recipe_id).get("dura_dias", 1)) - sim.day())


## Raciones que se están preparando ahora mismo para guardar (de un plato, o de todos).
func cooking(recipe_id: String = "") -> int:
	var n := 0
	for ticket in _tickets_under_way():
		if ticket.has("tanda") and (recipe_id == "" or ticket["receta"] == recipe_id):
			n += int(ticket["tanda"])
	return n


## Platos de este tipo que han pedido las mesas y aún no han salido.
func ordered(recipe_id: String) -> int:
	var n := 0
	for ticket in sim.kitchen_queue + _tickets_under_way():
		if ticket["receta"] == recipe_id and not ticket.has("tanda"):
			n += 1
	return n


func _tickets_under_way() -> Array:
	var out: Array = sim.manager.tickets.duplicate() if sim.manager != null else []
	for c in sim.cooks():
		out.append_array(c.tickets)
	if sim.manager != null and sim.manager.task.has("tanda"):
		out.append(sim.manager.task["tanda"])
	return out


# --- Lo que se quiere tener --------------------------------------------------------------------

func set_target(recipe_id: String, amount: int) -> void:
	if amount <= 0 or not can_prepare(recipe_id):
		targets.erase(recipe_id)
	else:
		targets[recipe_id] = mini(amount, 99)


## Encarga una tanda suelta. Devuelve "" o el motivo de que no se pueda.
func request_batch(recipe_id: String) -> String:
	if not can_prepare(recipe_id):
		return "Este plato se hace al momento"
	if not sim.can_cook(recipe_id):
		return "Falta equipo en la cocina"
	if not sim.inventory.can_make(sim.recipes[recipe_id]):
		return "Faltan ingredientes. Pídelos en Pedidos." if sim.pantry.plan()["barra"] else "Faltan ingredientes. Pídelos en Despensa."
	if free_room() - _sum(requests) <= 0:
		return "No caben más raciones. Amplía la barra o añade una nevera."
	requests[recipe_id] = int(requests.get(recipe_id, 0)) + int(batch_data(recipe_id)["raciones"])
	return ""


func cancel_request(recipe_id: String) -> void:
	requests.erase(recipe_id)


## Quita todo lo previsto de un plato (al sacarlo de la carta). Lo ya hecho se queda.
func forget(recipe_id: String) -> void:
	targets.erase(recipe_id)
	requests.erase(recipe_id)


## Lo reservado para una mesa sigue en frío hasta que lo coge quien cocina.
func occupied() -> int:
	var used := total() + cooking()
	for ticket in sim.kitchen_queue:
		if ticket.get("hecho", false) and not ticket.get("empezado", false):
			used += 1
	return used


func free_room() -> int:
	return maxi(0, capacity() - occupied())


static func _sum(amounts: Dictionary) -> int:
	var n := 0
	for k in amounts:
		n += int(amounts[k])
	return n


## Raciones que recomienda tener hechas: lo que se vende al día o, si aún no se sabe, una tanda.
func suggest(recipe_id: String) -> int:
	if not can_prepare(recipe_id):
		return 0
	return ceili(float(sold[recipe_id])) if sold.has(recipe_id) else int(batch_data(recipe_id)["raciones"])


## Al añadir una tapa, respeta el espacio reservado para las otras tandas.
func suggest_for_bar(recipe_id: String) -> void:
	set_target(recipe_id, mini(suggest(recipe_id), capacity() - _sum(targets)))


## Pone de objetivo lo recomendado en toda la carta. Si no cabe todo, se reparte el sitio.
func apply_suggestions() -> void:
	var wanted := {}
	for recipe_id in sim.menu:
		if can_prepare(recipe_id):
			wanted[recipe_id] = suggest(recipe_id)
	var share := minf(1.0, capacity() / maxf(1.0, _sum(wanted)))
	for recipe_id in wanted:
		set_target(recipe_id, floori(wanted[recipe_id] * share))


# --- Qué hay que cocinar --------------------------------------------------------------------------

## Raciones que faltan por preparar de un plato: las encargadas o las que falten para llegar
## al objetivo (sin contar si es buena hora para hacerlas).
func pending(recipe_id: String) -> int:
	var missing := int(targets.get(recipe_id, 0)) - count(recipe_id) - cooking(recipe_id)
	return maxi(int(requests.get(recipe_id, 0)), maxi(0, missing))


## ¿Es buena hora para cocinar hacia los objetivos? Desde por la mañana hasta el final del
## servicio; lo que solo dura un día deja de hacerse un rato antes, para no tirarlo.
func _good_time(recipe_id: String) -> bool:
	if not sim.open_today:
		return false
	var h := sim.hour()
	var stop := sim.last_entry_hour
	if int(batch_data(recipe_id)["dura_dias"]) <= 1:
		stop -= int(cfg.get("parar_antes_de_cerrar", 2))
	return h >= int(cfg.get("desde_hora", 8)) and h < stop


## Lo siguiente que conviene preparar: {receta, raciones}, o {} si no hay nada (o no se puede).
## Primero lo encargado; luego, el plato que esté más lejos de su objetivo.
func next_batch() -> Dictionary:
	if targets.is_empty() and requests.is_empty():
		return {}
	var room := free_room()
	if room <= 0:
		return {}
	var best := {}
	var best_score := INF
	for recipe_id in sim.menu:
		var asked := int(requests.get(recipe_id, 0))
		if asked <= 0 and (not targets.has(recipe_id) or not _good_time(recipe_id)):
			continue
		var amount := pending(recipe_id)
		if amount <= 0 or not sim.can_cook(recipe_id):
			continue
		# Por una ración suelta no se enciende el fuego: se espera a que falte media tanda.
		if asked <= 0 and amount < ceili(minf(float(batch_data(recipe_id)["raciones"]), float(targets[recipe_id])) * 0.5):
			continue
		amount = mini(mini(amount, int(batch_data(recipe_id)["raciones"])), room)
		amount = mini(amount, portions_in_stock(recipe_id))
		if amount <= 0:
			continue
		var score := -1.0 if asked > 0 else float(count(recipe_id) + cooking(recipe_id)) / float(targets[recipe_id])
		if score < best_score:
			best = { "receta": recipe_id, "raciones": amount }
			best_score = score
	return best


func has_work() -> bool:
	return not next_batch().is_empty()


## Raciones que se pueden hacer con lo que hay en la despensa.
func portions_in_stock(recipe_id: String) -> int:
	var n := 999
	var parts: Dictionary = sim.recipes[recipe_id]["ingredientes"]
	for ingredient_id in parts:
		n = mini(n, floori((sim.inventory.amount(ingredient_id) + Inventory.EPSILON) / float(parts[ingredient_id])))
	return n


## Empieza la siguiente tanda: gasta los ingredientes y devuelve su ticket ({} si no hay nada).
func start_next() -> Dictionary:
	var batch := next_batch()
	if batch.is_empty():
		return {}
	var recipe_id: String = batch["receta"]
	var recipe: Dictionary = sim.recipes[recipe_id]
	var ticket := sim.pantry.reserve(recipe, int(batch["raciones"]))
	if requests.has(recipe_id):
		requests[recipe_id] -= batch["raciones"]
		if requests[recipe_id] <= 0:
			requests.erase(recipe_id)
	ticket.merge({ "grupo": null, "receta": recipe_id, "tanda": batch["raciones"] })
	return ticket


## Una tanda que se deja a medias (quien la hacía cambia de puesto): los ingredientes vuelven.
func abandon(ticket: Dictionary) -> void:
	sim.pantry.release(ticket)


## Minutos de trabajo de un ticket antes de contar lo rápido que es quien cocina: una tanda
## cunde mucho más que hacer los platos de uno en uno, y acabar un plato hecho es un momento.
func base_minutes(ticket: Dictionary) -> float:
	var recipe: Dictionary = sim.recipes[ticket["receta"]]
	var minutes := float(recipe["tiempo_prep_min"])
	if ticket.has("tanda"):
		return minutes * (1.0 + float(cfg.get("tiempo_por_racion_extra", 0.15)) * (int(ticket["tanda"]) - 1))
	if ticket.get("hecho", false):
		return minf(minutes, float(recipe.get("tanda", {}).get("acabado_min", minutes)))
	return minutes


## Puntos que pierde un plato hecho respecto a uno recién cocinado.
func reheat_penalty() -> float:
	return float(cfg.get("recalentado", 3.0))


# --- Cierre del día ---------------------------------------------------------------------------------

## Al cerrar (ya es el día siguiente): se tira lo pasado y se apunta lo que se ha vendido.
func close_day(served: Dictionary, was_open: bool) -> void:
	for recipe_id in ready.keys():
		var limit := int(batch_data(recipe_id).get("dura_dias", 1))
		var keep := []
		for lot in ready[recipe_id]:
			if sim.day() - int(lot["dia"]) >= limit:
				sim.day_stats["platos_caducados"] += int(lot["cantidad"])
				var counts: Dictionary = sim.day_stats["raciones_caducadas"]
				counts[recipe_id] = int(counts.get(recipe_id, 0)) + int(lot["cantidad"])
				sim.day_stats["merma"] += int(lot["cantidad"]) * RecipeCosting.cost(sim.recipes[recipe_id], sim.ingredients)
			else:
				keep.append(lot)
		if keep.is_empty():
			ready.erase(recipe_id)
		else:
			ready[recipe_id] = keep
	if not was_open:
		return
	var weight := float(cfg.get("peso_ultimo_dia", 0.5))
	for recipe_id in sim.menu:
		var today := float(served.get(recipe_id, 0))
		sold[recipe_id] = lerpf(float(sold[recipe_id]), today, weight) if sold.has(recipe_id) else today


# --- Partidas guardadas ---------------------------------------------------------------------

## Al cargar no se conservan las tareas ni las mesas. Solo en la copia guardada
## deshacemos las tandas pendientes y las comandas que siguen intactas en cola.
func return_pending(stock: Dictionary, lots: Dictionary, shelves: Dictionary) -> void:
	for ticket in _tickets_under_way():
		if ticket.has("tanda"):
			Pantry.return_lots(ticket.get("reserva", {}), stock, lots)
	for ticket in sim.kitchen_queue:
		if ticket.get("empezado", false):
			continue
		if ticket.get("hecho", false):
			_store(shelves, ticket["receta"], 1, float(ticket["calidad"]), int(ticket["dia"]))
		else:
			Pantry.return_lots(ticket.get("reserva", {}), stock, lots)


func serialize() -> Dictionary:
	return { "objetivos": targets.duplicate(), "encargos": requests.duplicate(),
			"hechos": ready.duplicate(true), "vendidos": sold.duplicate() }


func restore(state: Dictionary) -> void:
	targets = state.get("objetivos", {}).duplicate()
	requests = state.get("encargos", {}).duplicate()
	ready = state.get("hechos", {}).duplicate(true)
	sold = state.get("vendidos", {}).duplicate()
