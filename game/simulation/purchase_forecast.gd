class_name PurchaseForecast
extends RefCounted
## En cada servicio se registran raciones entregadas, peticiones agotadas y
## pérdidas. Al consultar Pedidos se convierten en género para la carta actual.

var sim: RestaurantSim
var history: Array[Dictionary] = []
## Solo para la siguiente entrega. Tras ella se recupera el cálculo por carta.
var previous := {}


func _init(restaurant: RestaurantSim) -> void:
	sim = restaurant


func served(recipe_id: String) -> void:
	var counts: Dictionary = sim.day_stats["raciones_servidas"]
	counts[recipe_id] = int(counts.get(recipe_id, 0)) + 1


## Solo al fallar una petición real, incluidas sus alternativas. Consultar
## la carta, probar un plato o no tener cocinero no genera ventas perdidas.
func shortage(categories: Array, who: Neighbor, child: bool, _member: int, shared: Array = []) -> void:
	var orders := sim.customers.orders
	var missing: Array[String] = []
	for id in sim.menu:
		if not categories.has(orders.category(id)):
			continue
		if not orders.compatible(id, who, child, shared) or not orders.available(id, true):
			continue
		if not orders.available(id):
			missing.append(id)
	if missing.is_empty():
		return
	sim.day_stats["faltas_genero"] += 1
	# Si se agotó toda una categoría no sabemos qué plato habría elegido.
	if missing.size() == 1:
		var lost: Dictionary = sim.day_stats["agotados"]
		lost[missing[0]] = int(lost.get(missing[0], 0)) + 1


func close_day() -> void:
	var stats := sim.day_stats
	var days := int(sim.pantry.cfg.get("dias_prevision", 28))
	var date := sim.day() - 1
	while not history.is_empty() and history[0].dia <= date - days:
		history.pop_front()
	if stats.raciones_servidas.is_empty() and stats.faltas_genero == 0:
		return
	var waste: Dictionary = stats.merma_detalle.duplicate()
	for id in stats.raciones_caducadas:
		_add_ingredients(waste, id, stats.raciones_caducadas[id])
	history.append({ "dia": date, "carta": sim.menu.keys(), "raciones": stats.raciones_servidas.duplicate(),
			"agotados": stats.agotados.duplicate(), "faltas": stats.faltas_genero,
			"ventas": sim.finances.income.get("ventas", 0.0), "merma": stats.merma, "desecho": waste })


func _add_ingredients(amounts: Dictionary, id: String, portions: float) -> void:
	var parts: Dictionary = sim.recipes[id]["ingredientes"]
	for product in parts:
		amounts[product] = float(amounts.get(product, 0.0)) + float(parts[product]) * portions


## Solo descontamos raciones hechas que seguirán en buen estado el día de entrega.
func _ready(id: String, date: int) -> int:
	var life := int(sim.prepared.batch_data(id).get("dura_dias", 1))
	var count := 0
	for lot in sim.prepared.ready.get(id, []):
		if date - int(lot.dia) < life:
			count += int(lot.cantidad)
	return count


## Los platos recién incorporados conservan su número de raciones por carta.
## Para los demás se compra la media y una reserva por la variación observada.
## Cada producto que acabó en la basura reduce primero esa reserva.
func preview() -> Dictionary:
	var date := sim.day() + int(sim.hour() >= RestaurantSim.RESTOCK_HOUR)
	var weekday := Calendar.weekday(date)
	var sample := history.filter(func(row): return Calendar.weekday(row.dia) == weekday)
	var exact := not sample.is_empty()
	if not exact:
		sample = history
	var next := sim.stock_targets.duplicate()
	var changes := {}
	var result := { "dia": date, "muestras": sample.size(), "mismo_dia": exact, "objetivos": next,
			"faltas": 0, "merma": 0.0, "ventas": 0.0, "coste": 0.0, "cambios": changes,
			"cerrado": not sim.schedule.day(weekday)["abierto"], "pedido": {}, "consumo": {}, "sin_servir": {}, "desecho": {} }
	if sample.is_empty() or result.cerrado:
		return result
	for row in sample:
		result.ventas += float(row.ventas)
		result.merma += float(row.merma)
		result.faltas += int(row.faltas)
		for product in row.desecho:
			result.desecho[product] = float(result.desecho.get(product, 0.0)) + float(row.desecho[product]) / sample.size()
	var base := {}
	var reserve := {}
	for id in sim.menu:
		var demand: Array[float] = []
		var delivered := 0.0
		for row in sample:
			var served_count := int(row.raciones.get(id, 0))
			var amount := served_count + int(row.agotados.get(id, 0))
			if row.carta.has(id) or amount > 0:
				demand.append(amount)
				delivered += served_count
		if demand.is_empty():
			_add_ingredients(base, id, sim.portions)
			continue
		var mean: float = demand.reduce(func(a, b): return a + b, 0.0) / demand.size()
		var deviation := 0.0
		for amount in demand:
			deviation += absf(amount - mean) / demand.size()
		# Una receta en carta tiene que poder ofrecerse incluso tras un día sin pedidos.
		var needed := maxf(1.0, mean) - _ready(id, date)
		_add_ingredients(base, id, maxf(0.0, needed))
		_add_ingredients(reserve, id, minf(deviation, maxf(0.0, needed + deviation)))
		_add_ingredients(result.consumo, id, delivered / demand.size())
		_add_ingredients(result.sin_servir, id, mean - delivered / demand.size())
	for product in result.consumo:
		if sim.fixed_stock_targets.has(product) or not next.has(product) or product == "bebidas":
			continue
		var extra := maxf(0.0, float(reserve[product]) - float(result.desecho.get(product, 0.0)))
		var total := float(base[product]) + extra
		var step := sim.stock_step(product)
		var target := step * ceilf(maxf(0.0, total - Inventory.EPSILON) / step)
		if not is_equal_approx(target, float(next[product])):
			changes[product] = target
			next[product] = target
	result.pedido = sim.suppliers.needed(next)
	result.coste = sim.suppliers.quote(result.pedido)["total"]
	return result


## Modifica únicamente los objetivos. El pedido sigue pendiente de confirmación,
## salvo cuando la compra automática está habilitada o ya se había encargado.
func apply() -> bool:
	if not previous.is_empty():
		return false
	var plan := preview()
	for id in plan.cambios:
		previous[id] = sim.stock_targets[id]
		sim.stock_targets[id] = plan.cambios[id]
	return not previous.is_empty()


func reset() -> void:
	for id in previous:
		if not sim.fixed_stock_targets.has(id) and sim.stock_targets.has(id):
			sim.stock_targets[id] = previous[id]
	previous.clear()


func serialize() -> Dictionary:
	return { "historial": history.duplicate(true), "anteriores": previous.duplicate() }


func restore(state: Dictionary) -> void:
	history.assign(state.get("historial", []).duplicate(true))
	previous = state.get("anteriores", {}).duplicate()
