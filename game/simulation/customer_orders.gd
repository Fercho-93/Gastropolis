class_name CustomerOrders
extends RefCounted
## Qué pide cada cliente en cada ronda de la visita: bebidas al sentarse, el principal (y un
## entrante para compartir si son bastantes), postre, café u otra ronda. Cada receta tiene su
## categoría en recipes.json ("bebida", "entrante", "principal", "postre", "cafe"). Lo que se
## pide se saca de la despensa en el momento, como hacía la cocina con los principales.

const CATEGORIES := ["bebida", "entrante", "principal", "postre", "cafe"]
## Lo que cuenta como comida para la valoración (las bebidas y el café no).
const FOOD := ["entrante", "principal", "postre"]

var sim: RestaurantSim


func _init(restaurant: RestaurantSim) -> void:
	sim = restaurant


func category(recipe_id: String) -> String:
	return String(sim.recipes[recipe_id].get("categoria", "principal"))


## Bebidas y cafés: los pone el camarero, no pasan por los fogones.
func poured(recipe_id: String) -> bool:
	var cat := category(recipe_id)
	return cat == "bebida" or cat == "cafe"


## Una tapa fría, igual que una bebida, se puede servir sin pasar por la cocina.
func direct(recipe_id: String) -> bool:
	return poured(recipe_id) or sim.recipes[recipe_id].get("en_barra", false)


## Carta sugerida para abrir sin fogones.
func bar_menu() -> Array[String]:
	var ids: Array[String] = []
	for id in sim.recipes:
		if direct(id):
			ids.append(id)
	return ids


## El tipo de servicio depende de la carta. Agotar las existencias de un plato
## principal durante la jornada no convierte un restaurante en un bar.
func bar_service() -> bool:
	for id in sim.menu:
		if not direct(id):
			return false
	return not sim.menu.is_empty()


func has_mains() -> bool:
	for id in sim.menu:
		if category(id) == "principal":
			return true
	return false


## ¿Se puede servir ahora? (en la carta, con equipo e ingredientes).
func available(recipe_id: String) -> bool:
	return sim.menu.has(recipe_id) and sim.can_cook(recipe_id) \
			and (sim.prepared.count(recipe_id) > 0 or sim.inventory.can_make(sim.recipes[recipe_id]))


## ¿Hay algo de esa categoría en la carta que se pueda servir ahora?
func offers(cat: String) -> bool:
	for recipe_id in sim.menu:
		if category(recipe_id) == cat and available(recipe_id):
			return true
	return false


func average_price(cat: String) -> float:
	var total := 0.0
	var n := 0
	for recipe_id in sim.menu:
		if category(recipe_id) == cat:
			total += float(sim.menu[recipe_id])
			n += 1
	return total / n if n > 0 else 0.0


## Elige un plato de una categoría. Los caros respecto a su valor se piden menos; cada vecino
## prefiere sus favoritos y evita lo que se sale de su presupuesto (solo en el principal: una
## bebida o un café no se miran tanto). Los niños no beben alcohol; de noche se bebe más vino
## y cerveza. Devuelve "" si no hay nada.
func choose(cat: String, who: Neighbor = null, child := false) -> String:
	var options: Array[String] = []
	var weights: Array[float] = []
	var total := 0.0
	var night := sim.hour() >= 20
	for recipe_id in sim.menu:
		if category(recipe_id) != cat or not available(recipe_id):
			continue
		var recipe: Dictionary = sim.recipes[recipe_id]
		if child and recipe.get("alcohol", false):
			continue
		var price := float(sim.menu[recipe_id])
		var value: float = float(recipe["precio_sugerido"]) * sim.price_level / price
		var sensitivity := 2.0
		if who != null:
			sensitivity *= who.factor("sensibilidad_precio")
		var weight := pow(clampf(value, 0.3, 2.0), sensitivity)
		if who != null:
			if who.favorites.has(recipe_id):
				weight *= 3.0
			if cat == "principal" and price > who.budget:
				weight *= pow(who.budget / price, 3.0)
		if recipe.get("alcohol", false):
			weight *= 1.4 if night else 0.9
		options.append(recipe_id)
		weights.append(weight)
		total += weight
	if options.is_empty():
		return ""
	var roll := sim.rng.randf() * total
	for i in options.size():
		roll -= weights[i]
		if roll <= 0.0:
			return options[i]
	return options[-1]


## Lo que pide el grupo en la ronda actual (g.round): [{receta, quien}]. Lo elegido ya sale
## de la despensa. Vacío si nadie quiere (o no queda) nada.
func order_round(g: CustomerGroup) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var ai := sim.customers.ai
	match g.round:
		"bebidas":
			_drinks(g, list, float(ai.visit("bebida_al_sentarse", 0.85)))
		"comida":
			if not has_mains():
				return _snacks(g)
			for mind in g.minds:
				var dish := _take("principal", mind.who, mind.is_child, mind.member)
				if not dish.is_empty():
					mind.main_dish = dish["receta"]
					list.append(dish)
			if list.is_empty():
				return list
			# Un entrante para compartir si son bastantes y tienen hambre (uno por cada cuatro).
			var hungry := 0.0
			for mind in g.minds:
				hungry += mind.needs.urgency("hambre")
			hungry /= maxf(1.0, g.minds.size())
			if g.size >= int(ai.visit("entrante_desde", 3)) and sim.rng.randf() < float(ai.visit("entrante_prob", 0.55)) * (0.6 + hungry):
				for i in ceili(g.size / 4.0):
					var starter := _take("entrante", null, false, -1)
					if not starter.is_empty():
						list.append(starter)
			# Si no pidieron antes las bebidas, las piden ahora con la comida.
			if not g.rounds_done.has("bebidas"):
				_drinks(g, list, float(ai.visit("bebida_al_sentarse", 0.85)))
		"postre":
			for mind in g.minds:
				for cat in ["postre", "cafe", "bebida"]:
					if mind.wants.get(cat, false):
						var item := _take(cat, mind.who, mind.is_child, mind.member)
						if not item.is_empty():
							list.append(item)
				mind.wants.clear()
		"copas":
			_drinks(g, list, 0.8)
	return list


## Sin principales se pide todo junto. Cada persona puede venir a tomar solo
## una bebida o café, o acompañarlo con una tapa. También admite una merienda.
func _snacks(g: CustomerGroup) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for mind in g.minds:
		var snack := _take("entrante", mind.who, mind.is_child, mind.member)
		if snack.is_empty():
			snack = _take("postre", mind.who, mind.is_child, mind.member)
		if not snack.is_empty():
			mind.main_dish = snack["receta"]
			list.append(snack)
		if g.rounds_done.has("bebidas"):
			continue
		var coffee := not mind.is_child and sim.rng.randf() < float(sim.customers.ai.visit("cafe_prob", 0.15))
		var drink := _take("cafe" if coffee else "bebida", mind.who, mind.is_child, mind.member)
		if drink.is_empty() and not mind.is_child:
			drink = _take("bebida" if coffee else "cafe", mind.who, false, mind.member)
		if not drink.is_empty():
			list.append(drink)
	return list


func _drinks(g: CustomerGroup, list: Array[Dictionary], chance: float) -> void:
	for mind in g.minds:
		# Con más sed, más seguro que piden algo.
		if sim.rng.randf() < chance + 0.3 * mind.needs.urgency("sed"):
			var drink := _take("bebida", mind.who, mind.is_child, mind.member)
			if not drink.is_empty():
				list.append(drink)


## Elige y lo saca de la despensa (así dos del mismo grupo no cuentan con el mismo huevo) o de
## los platos ya hechos, si queda alguno. Devuelve la línea del pedido: {receta, quien} y, si ya
## estaba hecho, {hecho, calidad, dia}; si no, los puntos que da el género {genero}. {} = nada.
func _take(cat: String, who: Neighbor, child: bool, member: int) -> Dictionary:
	var recipe_id := choose(cat, who, child)
	if recipe_id == "":
		return {}
	var line := { "receta": recipe_id, "quien": member }
	var portion: Dictionary = sim.prepared.take(recipe_id)
	if not portion.is_empty():
		line["hecho"] = true
		line.merge(portion)
		return line
	line["genero"] = sim.pantry.quality(sim.recipes[recipe_id])
	sim.inventory.consume(sim.recipes[recipe_id])
	return line
