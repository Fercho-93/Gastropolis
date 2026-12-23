class_name Suppliers
extends RefCounted
## Los proveedores: a quién se compra cada tipo de género (GDD 5.5). Cada reparto (huerta,
## fresco, despensa, bebidas) tiene varios, con su precio, su calidad, lo que cumplen y su
## pedido mínimo. Los datos están en proveedores.json; el primero de cada reparto es «el de
## siempre» (precio base, sin sorpresas) y con él todo cuesta lo mismo que antes de existir.

## Menos que esto no es una falta, sino redondeo: no se pide.
const MIN_AMOUNT := 0.001

var sim: RestaurantSim
var cfg: Dictionary
## Proveedor elegido en cada reparto: id del reparto -> id del proveedor.
var chosen: Dictionary = {}


func _init(restaurant: RestaurantSim, config: Dictionary) -> void:
	sim = restaurant
	cfg = config
	for c in categories():
		chosen[c["id"]] = c["proveedores"][0]["id"]


## Los repartos, tal y como vienen en los datos.
func categories() -> Array:
	return cfg.get("repartos", [])


func category_of(ingredient_id: String) -> String:
	return sim.ingredients[ingredient_id].get("reparto", "")


## Datos del proveedor elegido en un reparto ({} si no hay proveedores, como en algunas pruebas).
func supplier(category: String) -> Dictionary:
	for c in categories():
		if c["id"] == category:
			for s in c["proveedores"]:
				if s["id"] == chosen.get(category, ""):
					return s
			return c["proveedores"][0]
	return {}


## Cambia de proveedor. Devuelve "" o el motivo de que no se pueda.
func set_supplier(category: String, supplier_id: String) -> String:
	for c in categories():
		if c["id"] == category:
			for s in c["proveedores"]:
				if s["id"] == supplier_id:
					chosen[category] = supplier_id
					return ""
	return "Ese proveedor no existe"


## Precio de una unidad con el proveedor elegido (sin el descuento de Compras).
func price_of(ingredient_id: String) -> float:
	return float(sim.ingredients[ingredient_id]["precio_base"]) * float(supplier(category_of(ingredient_id)).get("precio", 1.0))


## Lo que cuestan los ingredientes de un plato con los proveedores elegidos.
func dish_cost(recipe: Dictionary) -> float:
	var total := 0.0
	for ingredient_id in recipe["ingredientes"]:
		total += float(recipe["ingredientes"][ingredient_id]) * price_of(ingredient_id)
	return total


## Puntos que suma o resta a los platos el género de su proveedor.
func quality_of(ingredient_id: String) -> float:
	return float(supplier(category_of(ingredient_id)).get("calidad", 0.0))


## Lo que falta para llegar a lo que se quiere tener: id -> cantidad. Si los pedidos se hacen
## solos, no se pide más de lo que cabe: quien compra sabe lo que hay en el almacén.
func needed(targets = null) -> Dictionary:
	if targets == null:
		targets = sim.stock_targets
	var out := {}
	var volume := { "frio": 0.0, "seco": 0.0 }
	for ingredient_id in targets:
		var missing := float(targets[ingredient_id]) - sim.inventory.amount(ingredient_id)
		if missing > MIN_AMOUNT:
			out[ingredient_id] = missing
			volume[sim.pantry.storage_kind(ingredient_id)] += missing * sim.pantry.volume_of(ingredient_id)
	if not sim.ordering_automatic():
		return out
	for kind in volume:
		var room := maxf(0.0, sim.pantry.capacity(kind) - sim.pantry.used(kind))
		if volume[kind] <= room:
			continue
		for ingredient_id in out:
			if sim.pantry.storage_kind(ingredient_id) == kind:
				out[ingredient_id] *= room / volume[kind]
	return out


## Lo que costaría un pedido: {genero, portes, total, repartos: {id: {genero, portes, minimo}}}.
func quote(order: Dictionary) -> Dictionary:
	var parts := {}
	var discount := 1.0 - sim.purchase_discount()
	var goods := 0.0
	for ingredient_id in order:
		var category := category_of(ingredient_id)
		if not parts.has(category):
			parts[category] = { "genero": 0.0, "portes": 0.0, "minimo": float(supplier(category).get("pedido_minimo", 0.0)) }
		var cost := float(order[ingredient_id]) * price_of(ingredient_id) * discount
		parts[category]["genero"] += cost
		goods += cost
	var shipping := 0.0
	for category in parts:
		var part: Dictionary = parts[category]
		if part["genero"] > 0.01 and part["genero"] < part["minimo"]:
			part["portes"] = float(cfg.get("portes", 0.0))
			shipping += part["portes"]
	return { "genero": goods, "portes": shipping, "total": goods + shipping, "repartos": parts }


## Trae el pedido y lo cobra. `with_boxes`: deja las cajas en la entrada para guardarlas (el
## género con el que abre un restaurante ya montado está en su sitio desde el principio).
func deliver(with_boxes: bool) -> void:
	var order := needed()
	if order.is_empty():
		return
	if with_boxes:
		_shortages(order)
	var cost: float = quote(order)["total"]
	for ingredient_id in order:
		sim.pantry.add_lot(ingredient_id, order[ingredient_id], quality_of(ingredient_id))
	if cost > 0.0:
		sim.finances.spend("materia_prima", cost)
	if with_boxes:
		sim.pantry.leave_boxes(order)


## Los que no siempre cumplen traen a veces un producto a medias (y se cobra a medias).
## Azar propio, por día y reparto: no cambia lo que pasa en el resto del restaurante.
func _shortages(order: Dictionary) -> void:
	for c in categories():
		var who := supplier(c["id"])
		var mine := order.keys().filter(func(i: String): return category_of(i) == c["id"])
		var luck := RandomNumberGenerator.new()
		luck.seed = hash([sim.rng.seed, sim.day(), c["id"]])
		if mine.is_empty() or luck.randf() < float(who.get("fiabilidad", 1.0)):
			continue
		var missing: String = mine[luck.randi_range(0, mine.size() - 1)]
		order[missing] *= float(cfg.get("llega_a_medias", 0.5))
		sim.announcement.emit("%s ha traído menos de lo pedido: %s, la mitad" % [who["nombre"],
				String(sim.ingredients[missing]["nombre"]).to_lower()], sim.pantry.boxes_cell())


# --- Partidas guardadas ---------------------------------------------------------------------

func serialize() -> Dictionary:
	return chosen.duplicate()


## Si un proveedor ya no existe, se queda el de siempre.
func restore(state: Dictionary) -> void:
	for category in state:
		set_supplier(category, state[category])
