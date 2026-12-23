class_name KitchenView
extends Node3D
## La cocina en marcha: lo que se está haciendo en cada fogón, horno, plancha y freidora aunque
## el cocinero esté en otra cosa, y los platos terminados que esperan en el pase. Los muebles
## van limpios y apagados; esto les pone encima lo que dice la simulación (Kitchen).

## Los dos fuegos de un fogón: la olla a la izquierda del cocinero y la sartén a la derecha
## (donde las usa BotCooking).
const SLOTS := { "olla": Vector3(-0.21, 0, 0.03), "sarten": Vector3(0.21, 0, 0.04) }
const REFRESH := 0.12
const MAX_ON_PASS := 6

var sim: RestaurantSim
## Lo que se ve: clave -> nodo.
var shown := {}
var _wait := 0.0
var _bar_slots: Array[Node3D] = []


func setup(restaurant_sim: RestaurantSim, slots: Array[Node3D] = []) -> void:
	sim = restaurant_sim
	_bar_slots = slots
	_refresh_tapas()
	sim.layout_changed.connect(refresh)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0 and sim != null:
		_wait = REFRESH
		refresh()


## Pone lo que falte y quita lo que ya no está.
func refresh() -> void:
	_refresh_tapas()
	var wanted := {}
	for c in sim.cooks():
		_add_owner(wanted, c.id, c.home, c.tickets, c.kitchen_step if c.personal.is_empty() else {}, c.mover)
	var m := sim.manager
	if not m.tickets.is_empty():
		_add_owner(wanted, ManagerCooking.KEY, sim.manager_cook_cell(), m.tickets, m.cooking, m.mover)
	_add_pass(wanted)
	_add_counter_orders(wanted)
	for key in shown.keys():
		if not wanted.has(key):
			shown[key].queue_free()
			shown.erase(key)
	for key in wanted:
		if shown.has(key):
			continue
		var w: Dictionary = wanted[key]
		var spot := Node3D.new()
		spot.position = w["en"]
		spot.rotation.y = w["giro"]
		var model: Node3D = DishModels.served(w["receta"]) if w["tipo"] == "plato" else DishModels.cooking(w["receta"], w["tipo"])
		model.position += w["hueco"]
		spot.add_child(model)
		add_child(spot)
		shown[key] = spot


## Se reparten las raciones entre todas las vitrinas. Las tapas cocinadas tienen
## preferencia y cada hueco conserva su plato mientras no cambie lo expuesto.
func _refresh_tapas() -> void:
	if _bar_slots.is_empty():
		return
	var recipes: Array[String] = []
	var left := {}
	for id in sim.menu:
		if not sim.customers.orders.bar_snack(id):
			continue
		left[id] = sim.customers.orders.display_portions(id)
		if left[id] > 0:
			if sim.customers.orders.hot_snack(id):
				recipes.push_front(id)
			else:
				recipes.append(id)
	for i in _bar_slots.size():
		var slot := _bar_slots[i]
		var recipe := ""
		if not recipes.is_empty():
			var id := recipes[i % recipes.size()]
			if left[id] > 0:
				recipe = id
				left[id] -= 1
		if slot.get_child_count() > 0:
			var plate := slot.get_child(0)
			if plate.get_meta("receta") == recipe:
				continue
			plate.free()
		if recipe != "":
			var dish := DishModels.served(recipe)
			dish.set_meta("receta", recipe)
			slot.add_child(dish)


## Cada consumición se queda delante de su taburete, incluso si el cliente se
## vuelve para conversar. El plato y el vaso pueden acabarse por separado.
func _add_counter_orders(wanted: Dictionary) -> void:
	for g in sim.groups:
		if g.table == null or not g.table.counter or g.state not in [CustomerGroup.State.COMIENDO, CustomerGroup.State.SOBREMESA]:
			continue
		for item in g.items:
			var i := int(item.get("quien", -1))
			if i < 0 or i >= g.table.counter_cells.size():
				continue
			var id: String = item["receta"]
			var drink := DishModels.is_drink(id)
			var mind := g.mind_of(i)
			if mind != null:
				var left := mind.drink_left if drink and id != "cafe" else mind.eat_left
				if left <= 0.0:
					continue
			var cell := g.table.counter_cells[i]
			var out := g.table.seats[i] - cell
			var key := "barra|%s|%s|%s" % [cell, out, id]
			wanted[key] = { "tipo": "plato", "receta": id, "hueco": Vector3(0.19 if drink else 0.0, 0, 0.34),
					"en": Vector3(cell.x, RoomModels.COUNTER_TOP, cell.y), "giro": atan2(out.x, out.y) }


## Los platos que lleva este cocinero (o el gestor, con `id` ManagerCooking.KEY).
func _add_owner(wanted: Dictionary, id: int, home: Vector2i, tickets: Array, step: Dictionary, mover: Mover) -> void:
	var busy: bool = not step.is_empty() and mover.arrived() and mover.last_cell == step["celda"]
	for t in tickets:
		var at := {}
		var kind := "plato"
		var gestor := id == ManagerCooking.KEY
		if t.get("listo", false):
			at = sim.kitchen.appliance("fuego", id, home)
		else:
			var done := clampf(1.0 - float(t["tiempo"]) / maxf(0.01, float(t.get("total", t["tiempo"]))), 0.0, 1.0)
			if gestor:
				done = RestaurantSim.PREP_SHARE + done * (1.0 - RestaurantSim.PREP_SHARE)
			var heat := RecipeSteps.heat_step(t["receta"], done, gestor)
			# El que tiene entre manos ya lo dibuja BotCooking.
			if heat.is_empty() or (busy and is_same(step.get("plato"), t) and step["sitio"] in RecipeSteps.HEAT):
				continue
			at = sim.kitchen.appliance(heat["sitio"], id, home)
			kind = at["sitio"]
			if kind == "fuego":
				kind = "olla" if heat["actividad"] == "remover" else "sarten"
		var hueco := Vector3.ZERO
		var slot := kind
		if at["sitio"] == "fuego":
			slot = _free_slot(wanted, at["celda"], "sarten" if kind == "plato" else kind, step if busy else {})
			if slot == "":
				continue
			hueco = SLOTS[slot] + (Vector3(0, KitchenModels.TOP + 0.025, 0) if kind == "plato" else Vector3.ZERO)
		var key := "%s|%s|%s|%s" % [at["celda"], slot, kind, t["receta"]]
		wanted[key] = { "tipo": kind, "receta": t["receta"], "hueco": hueco,
				"en": Vector3(at["celda"].x, 0, at["celda"].y), "giro": atan2(at["hacia"].x, at["hacia"].y) }


## El fuego que queda libre en este fogón, mejor el que se pide ("" si no hay ninguno).
static func _free_slot(wanted: Dictionary, cell: Vector2i, best: String, step: Dictionary) -> String:
	var used := ""
	if step.get("sitio", "") == "fuego" and step["celda"] + step["mira"] == cell:
		used = "olla" if step["actividad"] == "remover" else "sarten"
	for slot in [best, "olla" if best == "sarten" else "sarten"]:
		if slot != used and not wanted.keys().any(func(k: String): return k.begins_with("%s|%s|" % [cell, slot])):
			return slot
	return ""


## Casilla del mostrador donde se dejan los platos (NONE si no hay pase).
static func pass_surface(layout: RestaurantLayout) -> Vector2i:
	for f in layout.furniture:
		if layout.catalog.get(f["tipo"], {}).get("pase", false):
			return f["celda"]
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if layout.counter_cells.has(layout.pass_cell + d):
			return layout.pass_cell + d
	return RestaurantLayout.NONE


func _add_pass(wanted: Dictionary) -> void:
	var cell := pass_surface(sim.layout)
	if cell == RestaurantLayout.NONE:
		return
	var out: Vector2i = sim.layout.pass_cell - cell
	var n := 0
	for d in sim.kitchen.pass_dishes:
		if n >= MAX_ON_PASS:
			return
		var g: CustomerGroup = d["grupo"]
		if g.state != CustomerGroup.State.ESPERANDO_COMIDA or _being_carried(g):
			continue
		var hueco := Vector3(-0.31 + (n % 3) * 0.25, 0.915, 0.24 - (n / 3) * 0.26)
		wanted["pase|%s|%d|%s" % [cell, n, d["receta"]]] = { "tipo": "plato", "receta": d["receta"], "hueco": hueco,
				"en": Vector3(cell.x, 0, cell.y), "giro": atan2(out.x, out.y) }
		n += 1


func _being_carried(g: CustomerGroup) -> bool:
	for s in sim.staff:
		if s.task.get("grupo") == g and s.is_carrying_food():
			return true
	var task := sim.manager.task
	return task.get("grupo") == g and task.get("tipo", "") == "servir" and task.get("fase", "") == "ir_mesa"
