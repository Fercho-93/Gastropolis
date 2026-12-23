class_name Pantry
extends RefCounted
## La despensa por dentro (GDD 5.5): los lotes de cada ingrediente con su día de llegada y su
## calidad, lo que cabe en la nevera y en el almacén, las cajas del pedido que hay que guardar
## y lo que se tira al cerrar el día. Las cantidades siguen en Inventory.stock, que es lo que
## mira el resto del juego: aquí se sabe además de cuándo son. Datos: despensa.json,
## ingredients.json (caducidad, almacenaje, ocupa) y muebles.json (guarda_frio, guarda_seco,
## guarda_platos, conserva_dias).

const DRY_ROOM := "almacen"
const DRY_ZONE := "Almacén"
const EPSILON := 0.0001
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var sim: RestaurantSim
var cfg: Dictionary
## Lotes de cada ingrediente, del más antiguo al más nuevo: id -> [{cantidad, dia, calidad}].
var lots: Dictionary = {}
## Cajas del último pedido por guardar: [{llegada, frio, productos: {id: cantidad}, quien, avisada}].
var boxes: Array[Dictionary] = []
## Capacidad y casillas de este plano ({} = hay que calcularlas).
var _plan: Dictionary = {}
var _plan_layout: RestaurantLayout = null
var _plan_furniture := -1


func _init(restaurant: RestaurantSim, config: Dictionary) -> void:
	sim = restaurant
	cfg = config
	sim.layout_changed.connect(func(): _plan = {})


static func kind_of(ingredient: Dictionary) -> String:
	return "frio" if ingredient.get("almacenaje", "seco") == "refrigerado" else "seco"


## Las botellas se enfrían en la barra si la hay. Ocupan sitio en la nevera,
## pero su caducidad sigue siendo la de una bebida que se conserva en seco.
func storage_kind(ingredient_id: String) -> String:
	var ingredient: Dictionary = sim.ingredients[ingredient_id]
	if ingredient.get("frio_en_barra", false) and plan()["barra"]:
		return "frio"
	return kind_of(ingredient)


## Lo que ocupa una unidad de este ingrediente (kg o litros de almacén).
func volume_of(ingredient_id: String) -> float:
	return float(sim.ingredients[ingredient_id].get("ocupa", 1.0))


# --- Lotes ------------------------------------------------------------------------------------

## Cuadra los lotes con las existencias: lo gastado sale del lote más antiguo y lo que haya
## aparecido sin pasar por un pedido (menú de pruebas, partidas antiguas) cuenta como de hoy.
func sync() -> void:
	for ingredient_id in sim.inventory.stock:
		_sync_one(ingredient_id)
	for ingredient_id in lots.keys():
		if not sim.inventory.stock.has(ingredient_id):
			lots.erase(ingredient_id)


func _sync_one(ingredient_id: String, removed = null) -> void:
	var list: Array = lots.get(ingredient_id, [])
	var extra := sim.inventory.amount(ingredient_id)
	for lot in list:
		extra -= float(lot["cantidad"])
	if extra > EPSILON:
		list.append({ "cantidad": extra, "dia": sim.day(), "calidad": 0.0 })
	while extra < -EPSILON and not list.is_empty():
		var used_now := minf(float(list[0]["cantidad"]), -extra)
		if removed != null:
			removed.append({ "cantidad": used_now, "dia": list[0]["dia"], "calidad": list[0]["calidad"] })
		list[0]["cantidad"] -= used_now
		extra += used_now
		if list[0]["cantidad"] <= EPSILON:
			list.pop_front()
	lots[ingredient_id] = list


## Al tomar nota se aparta el género de los lotes más antiguos. La reserva
## solo viaja en el ticket, por si se cancela antes de empezar a cocinar.
func reserve(recipe: Dictionary, portions := 1) -> Dictionary:
	var goods := quality(recipe)  # Sincroniza antes de descontar esta comanda.
	for i in portions:
		sim.inventory.consume(recipe)
	var reserved := {}
	for id in recipe["ingredientes"]:
		reserved[id] = []
		_sync_one(id, reserved[id])
	return { "genero": goods, "reserva": reserved }


func release(ticket: Dictionary) -> void:
	var reserved: Dictionary = ticket.get("reserva", {})
	for id in reserved:
		_sync_one(id)
	return_lots(reserved, sim.inventory.stock, lots)
	ticket.erase("reserva")


## Sirve tanto para la despensa en juego como para la copia que se guarda.
## Reunimos las fracciones del mismo lote sin cambiar su caducidad ni calidad.
static func return_lots(reserved: Dictionary, stock: Dictionary, stored: Dictionary) -> void:
	for id in reserved:
		var list: Array = stored.get(id, [])
		var parts: Array = reserved[id]
		for i in range(parts.size() - 1, -1, -1):
			var lot: Dictionary = parts[i]
			var at := list.bsearch_custom(lot, func(a, b): return a["dia"] < b["dia"])
			if at < list.size() and list[at]["dia"] == lot["dia"] and list[at]["calidad"] == lot["calidad"]:
				list[at]["cantidad"] += lot["cantidad"]
			else:
				list.insert(at, lot.duplicate())
			stock[id] = float(stock.get(id, 0.0)) + float(lot["cantidad"])
		stored[id] = list


## Entra género nuevo (las existencias suben a la vez).
func add_lot(ingredient_id: String, amount: float, quality_points: float) -> void:
	_sync_one(ingredient_id)
	sim.inventory.stock[ingredient_id] = sim.inventory.amount(ingredient_id) + amount
	lots[ingredient_id].append({ "cantidad": amount, "dia": sim.day(), "calidad": quality_points })


## Puntos que suma o resta a un plato la calidad de sus ingredientes (media de todos ellos,
## según el lote del que van a salir).
func quality(recipe: Dictionary) -> float:
	var total := 0.0
	var parts: Dictionary = recipe["ingredientes"]
	for ingredient_id in parts:
		_sync_one(ingredient_id)
		var list: Array = lots[ingredient_id]
		if not list.is_empty():
			total += float(list[0]["calidad"])
	return total / maxf(1.0, parts.size())


## Días que aguanta un ingrediente en este restaurante (una nevera industrial alarga lo fresco).
func shelf_days(ingredient_id: String) -> int:
	var ingredient: Dictionary = sim.ingredients[ingredient_id]
	return int(ingredient["caducidad_dias"]) + (int(plan()["conserva"]) if kind_of(ingredient) == "frio" else 0)


## Días que le quedan a lo más antiguo que hay de un ingrediente (-1 si no hay nada).
## 1 = esta noche se tira.
func days_left(ingredient_id: String) -> int:
	_sync_one(ingredient_id)
	var list: Array = lots[ingredient_id]
	return -1 if list.is_empty() else maxi(1, int(list[0]["dia"]) + shelf_days(ingredient_id) - sim.day())


## Lo que se estropeará esta noche si no se gasta: id -> cantidad.
func expiring_tonight() -> Dictionary:
	sync()
	var out := {}
	for ingredient_id in lots:
		for lot in lots[ingredient_id]:
			if int(lot["dia"]) + shelf_days(ingredient_id) - sim.day() <= 1:
				out[ingredient_id] = float(out.get(ingredient_id, 0.0)) + float(lot["cantidad"])
	return out


## Menú de pruebas: lo fresco que hay pasa a caducar esta misma noche.
func age_fresh_goods() -> void:
	sync()
	for ingredient_id in lots:
		if kind_of(sim.ingredients[ingredient_id]) != "frio":
			continue
		for lot in lots[ingredient_id]:
			lot["dia"] = mini(int(lot["dia"]), sim.day() + 1 - shelf_days(ingredient_id))


## Al cerrar el día (ya es el día siguiente): se tira lo caducado y lo que no cabe.
func close_day() -> void:
	sync()
	var expired := {}
	for ingredient_id in lots:
		var limit := shelf_days(ingredient_id)
		for lot in lots[ingredient_id]:
			if sim.day() - int(lot["dia"]) >= limit:
				expired[ingredient_id] = float(expired.get(ingredient_id, 0.0)) + float(lot["cantidad"])
	_throw(expired)
	# Lo que no ha cabido en su sitio pasa la noche fuera y se estropea.
	for kind in ["frio", "seco"]:
		var stored := used(kind)
		var excess := stored - capacity(kind)
		if excess <= 0.01:
			continue
		var spoiled := {}
		for ingredient_id in sim.inventory.stock:
			if storage_kind(ingredient_id) == kind:
				spoiled[ingredient_id] = sim.inventory.amount(ingredient_id) * excess / stored
		_throw(spoiled)


func _throw(what: Dictionary) -> void:
	for ingredient_id in what:
		var amount := minf(what[ingredient_id], sim.inventory.amount(ingredient_id))
		if amount <= EPSILON:
			continue
		sim.inventory.stock[ingredient_id] = maxf(0.0, sim.inventory.amount(ingredient_id) - amount)
		_sync_one(ingredient_id)
		sim.day_stats["merma"] += amount * float(sim.ingredients[ingredient_id]["precio_base"])
		var detail: Dictionary = sim.day_stats["merma_detalle"]
		detail[ingredient_id] = float(detail.get(ingredient_id, 0.0)) + amount


# --- Lo que cabe --------------------------------------------------------------------------------

## Capacidad y sitios de este plano. Se guarda hasta que cambie: se consulta muy a menudo.
func plan() -> Dictionary:
	var layout := sim.layout
	if not _plan.is_empty() and _plan_layout == layout and _plan_furniture == layout.furniture.size():
		return _plan
	_plan_layout = layout
	_plan_furniture = layout.furniture.size()
	var base: Dictionary = cfg.get("capacidad_base", {})
	var out := { "frio": float(base.get("frio", INF)), "seco": float(base.get("seco", INF)),
			"platos": int(base.get("platos", 0)), "conserva": 0, "barra": false }
	for f in layout.furniture:
		var def: Dictionary = layout.catalog.get(f["tipo"], {})
		if f["tipo"] == "barra_bar":
			out["barra"] = true
		out["frio"] += float(def.get("guarda_frio", 0.0))
		out["seco"] += float(def.get("guarda_seco", 0.0))
		out["platos"] += int(def.get("guarda_platos", 0))
		out["conserva"] = maxi(out["conserva"], int(def.get("conserva_dias", 0)))
	out["seco"] += _storage_cells().size() * float(cfg.get("seco_por_casilla_de_almacen", 0.0))
	_plan = out
	return _plan


func capacity(kind: String) -> float:
	return plan()[kind]


## Lo que ocupa ahora el género de un tipo ("frio" o "seco").
func used(kind: String) -> float:
	var total := 0.0
	for ingredient_id in sim.inventory.stock:
		if storage_kind(ingredient_id) == kind:
			total += sim.inventory.amount(ingredient_id) * volume_of(ingredient_id)
	return total


## Lo que ocuparía la despensa llena, con todo lo que se quiere tener.
func used_when_full(kind: String) -> float:
	var total := 0.0
	for ingredient_id in sim.ingredients:
		if storage_kind(ingredient_id) == kind:
			total += maxf(sim.inventory.amount(ingredient_id), float(sim.stock_targets.get(ingredient_id, 0.0))) * volume_of(ingredient_id)
	return total


## Casillas de las habitaciones y zonas de almacén.
func _storage_cells() -> Array[Vector2i]:
	var rects: Array[Rect2i] = []
	for room in sim.layout.rooms_of(DRY_ROOM):
		rects.append(room["rect"])
	for zone in sim.layout.zones:
		if zone["nombre"] == DRY_ZONE:
			rects.append(zone["rect"])
	var out: Array[Vector2i] = []
	for rect in rects:
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				out.append(Vector2i(x, y))
	return out


# --- Las cajas del pedido -------------------------------------------------------------------------

## Reparte el pedido en cajas y las deja en la entrada (el género ya se puede usar: quien
## cocina abre la caja y listo; pero hasta que se guarda estorba, y lo fresco se calienta).
func leave_boxes(order: Dictionary) -> void:
	var box_cfg: Dictionary = cfg.get("cajas", {})
	var limit := int(box_cfg.get("maximo", 6))
	# Lo que quedase de otro pedido se da por guardado: no se amontonan días y días.
	boxes.clear()
	var volume := { "frio": 0.0, "seco": 0.0 }
	for ingredient_id in order:
		volume[storage_kind(ingredient_id)] += float(order[ingredient_id]) * volume_of(ingredient_id)
	var size := maxf(float(box_cfg.get("volumen", 18.0)), (volume["frio"] + volume["seco"]) / maxf(1.0, limit - 1.0))
	for kind in ["frio", "seco"]:
		var mine := order.keys().filter(func(i: String): return storage_kind(i) == kind)
		var count := mini(ceili(volume[kind] / size), mine.size())
		for i in count:
			var box := { "llegada": sim.minutes, "frio": kind == "frio", "productos": {}, "quien": null, "avisada": false }
			for j in range(i, mine.size(), count):
				box["productos"][mine[j]] = float(order[mine[j]])
			boxes.append(box)
	if boxes.is_empty():
		return
	var text := "Ha llegado el pedido: %s por guardar" % ("1 caja" if boxes.size() == 1 else "%d cajas" % boxes.size())
	if overflowing():
		text = "¡Ha llegado más género del que cabe! Lo que sobre se estropeará esta noche"
	sim.announcement.emit(text, boxes_cell())


func overflowing() -> bool:
	return used("frio") > capacity("frio") + 0.01 or used("seco") > capacity("seco") + 0.01


## La primera caja que nadie ha cogido ({} si no queda ninguna): antes las de frío.
func free_box() -> Dictionary:
	for b in boxes:
		if b["quien"] == null:
			return b
	return {}


func put_away(box: Dictionary) -> void:
	for i in boxes.size():
		if is_same(boxes[i], box):
			boxes.remove_at(i)
			return


func has_box(box: Dictionary) -> bool:
	for b in boxes:
		if is_same(b, box):
			return true
	return false


## Lo más que se tarda en llevar una caja: si alguien corta el paso, se la dan a quien esté allí.
func carry_limit() -> float:
	return float(cfg.get("cajas", {}).get("minutos_llevar_max", 12.0))


func store_minutes() -> float:
	return float(cfg.get("cajas", {}).get("minutos_guardar", 0.5))


## Las cajas frías que llevan demasiado rato en la entrada pierden un día de vida (una vez).
func update_boxes() -> void:
	var limit := float(cfg.get("cajas", {}).get("minutos_sin_frio", 180.0))
	var warm := false
	for b in boxes:
		if not b["frio"] or b["avisada"] or sim.minutes - float(b["llegada"]) < limit:
			continue
		b["avisada"] = true
		for ingredient_id in b["productos"]:
			if kind_of(sim.ingredients[ingredient_id]) != "frio":
				continue
			warm = true
			_sync_one(ingredient_id)
			for lot in lots[ingredient_id]:
				if int(lot["dia"]) == sim.day():
					lot["dia"] = sim.day() - 1
	if warm:
		sim.announcement.emit("El género fresco lleva horas en la entrada: durará un día menos", boxes_cell())


## Dónde se dejan las cajas: un rincón cerca de la recepción, sin tapar el paso.
func boxes_cell() -> Vector2i:
	var p := plan()
	if not p.has("cajas"):
		p["cajas"] = _find_boxes_cell()
	return p["cajas"]


func _find_boxes_cell() -> Vector2i:
	var layout := sim.layout
	var from := layout.reception_cell
	var best := from
	var best_score := -INF
	for dx in range(-4, 5):
		for dy in range(-4, 5):
			var cell := from + Vector2i(dx, dy)
			var far := absi(dx) + absi(dy)
			if far == 0 or far > 5 or not layout.inside(cell) or not layout.can_stand(cell) or layout.queue_cells.has(cell):
				continue
			var corner := 0
			for d in SIDES:
				if not layout.can_step(cell, cell + d):
					corner += 1
			var score := corner * 1.5 - far
			if score > best_score and not layout.find_path(from, cell).is_empty():
				best = cell
				best_score = score
	return best


## Dónde se guardan las cajas del pedido según el equipo instalado.
func storage_cell(cold: bool) -> Vector2i:
	var p := plan()
	var key := "guardar_frio" if cold else "guardar_seco"
	if not p.has(key):
		p[key] = _find_storage_cell(cold)
	return p[key]


func _find_storage_cell(cold: bool) -> Vector2i:
	var layout := sim.layout
	var storage := _storage_cells()
	var fridges: Array[Vector2i] = []
	var counters: Array[Vector2i] = []
	for f in layout.furniture:
		if f["tipo"] == "barra_bar":
			counters.append(f["celda"])
		elif layout.catalog.get(f["tipo"], {}).has("guarda_frio"):
			fridges.append_array(layout.footprint(f["tipo"], f["celda"], f["rot"])["solid"])
	if storage.is_empty() or (cold and fridges.is_empty()):
		# El personal de barra suele estar en el primer puesto. Se descarga
		# por el otro extremo, sin pasar por delante del fogoncillo.
		var posts := layout.bar_posts().duplicate()
		posts.reverse()
		for c in posts:
			if not layout.cook_stations.has(c) and not layout.find_path(layout.reception_cell, c, layout.cook_stations).is_empty():
				return c
		# En una barra estrecha el único camino puede cruzar el puesto de cocina.
		for c in posts:
			if layout.reachable_floor(c):
				return c
		# La nevera y el armario sirven desde que se instala el mostrador,
		# incluso antes de colocar la primera mesa o el primer taburete.
		var counter := _reachable_near(counters)
		if counter != RestaurantLayout.NONE:
			return counter
	for cells in ([fridges, storage] if cold else [storage, fridges]):
		var spot := _reachable_near(cells)
		if spot != RestaurantLayout.NONE:
			return spot
	return layout.pass_cell if layout.pass_cell != RestaurantLayout.NONE else boxes_cell()


## La casilla más cercana a la recepción, de estas o pegada a ellas, a la que se puede llegar
## sin pasar por el puesto de un cocinero (en una cocina estrecha, uno se quedaría detrás de él).
func _reachable_near(cells: Array) -> Vector2i:
	var layout := sim.layout
	var best := RestaurantLayout.NONE
	var best_d := INF
	for cell in cells:
		for d in [Vector2i.ZERO] + SIDES:
			var c: Vector2i = cell + d
			var far := Vector2(c - layout.reception_cell).length() + (0.0 if d == Vector2i.ZERO else 3.0)
			if far >= best_d or not layout.inside(c) or not layout.can_stand(c) or layout.cook_stations.has(c):
				continue
			if d != Vector2i.ZERO and layout.wall_between(cell, c):
				continue
			if not layout.find_path(layout.reception_cell, c, layout.cook_stations).is_empty():
				best = c
				best_d = far
	return best


# --- Partidas guardadas ---------------------------------------------------------------------

func serialize() -> Dictionary:
	sync()
	var pending := []
	for b in boxes:
		pending.append({ "llegada": b["llegada"], "frio": b["frio"], "productos": b["productos"].duplicate(), "avisada": b["avisada"] })
	return { "lotes": lots.duplicate(true), "cajas": pending }


## En las partidas de antes no hay lotes: lo que hubiera cuenta como recién llegado.
func restore(state: Dictionary) -> void:
	lots = state.get("lotes", {}).duplicate(true)
	boxes.clear()
	for b in state.get("cajas", []):
		var box: Dictionary = b.duplicate(true)
		box["quien"] = null
		boxes.append(box)
	sync()
