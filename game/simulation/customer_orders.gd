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
var diets: DietaryMenu


func _init(restaurant: RestaurantSim, profiles: Dictionary = {}) -> void:
	sim = restaurant
	diets = DietaryMenu.new(profiles, sim.recipes, sim.ingredients)


func category(recipe_id: String) -> String:
	var cat: String = sim.recipes[recipe_id].get("categoria", "principal")
	# La tortilla también se puede pedir de pincho junto con otras tapas.
	if cat == "principal" and hot_snack(recipe_id) and bar_service():
		return "entrante"
	return cat


## Bebidas y cafés: los pone el camarero, no pasan por los fogones.
func poured(recipe_id: String) -> bool:
	var cat: String = sim.recipes[recipe_id].get("categoria", "principal")
	return cat == "bebida" or cat == "cafe"


## Una tapa fría, igual que una bebida, se puede servir sin pasar por la cocina.
func direct(recipe_id: String) -> bool:
	return poured(recipe_id) or sim.recipes[recipe_id].get("en_barra", false)


func hot_snack(recipe_id: String) -> bool:
	return sim.recipes[recipe_id].get("tapa_caliente", false)


func bar_snack(recipe_id: String) -> bool:
	return sim.recipes[recipe_id].get("en_barra", false) or hot_snack(recipe_id)


## Las bebidas y los aperitivos se porcionan al pedirlos. En la vitrina solo
## se cuentan las raciones cocinadas, sin sumar las que aún están al fuego.
func display_portions(recipe_id: String) -> int:
	if not sim.menu.has(recipe_id):
		return 0
	if direct(recipe_id):
		return sim.prepared.portions_in_stock(recipe_id)
	return sim.prepared.count(recipe_id)


## Si ya hay cocina, se puede aprovechar su fuego sin comprar otro para la barra.
func can_heat_tapas() -> bool:
	return sim.layout.bar_stove() or (sim.layout.kitchen_works() and sim.pantry.plan()["barra"])


## Carta sugerida según el equipo que hay en la barra.
func bar_menu() -> Array[String]:
	var ids: Array[String] = []
	for id in sim.recipes:
		if direct(id) or (hot_snack(id) and can_heat_tapas()):
			ids.append(id)
	return ids


## El tipo de servicio depende de la carta. También podemos comprobar si
## bastaría con instalar un fogoncillo para completar el bar.
func bar_service(assume_stove := false) -> bool:
	for id in sim.menu:
		if not direct(id) and not (hot_snack(id) and (assume_stove or can_heat_tapas())):
			return false
	return not sim.menu.is_empty()


func from_display(item: Dictionary) -> bool:
	return item.get("hecho", false) and hot_snack(item["receta"]) and bar_service()


func has_mains() -> bool:
	for id in sim.menu:
		if category(id) == "principal":
			return true
	return false


## Para identificar una falta de género comprobamos si, con existencias,
## habría sido posible servir el plato con el mismo equipo y personal.
func available(recipe_id: String, ignore_stock := false) -> bool:
	if not sim.menu.has(recipe_id) or not sim.can_cook(recipe_id):
		return false
	if sim.prepared.count(recipe_id) > 0:
		return true
	# El camarero puede servir la vitrina él solo. Para hacer más tapas al
	# momento tiene que haber alguien atendiendo el fogoncillo.
	if hot_snack(recipe_id) and not sim.layout.kitchen_works() and sim.cooks().is_empty() \
			and sim.manager.covering not in ["cocina", "todo"]:
		return false
	return ignore_stock or sim.inventory.can_make(sim.recipes[recipe_id])


## ¿Hay algo de esa categoría en la carta que se pueda servir ahora?
func offers(cat: String, who: Neighbor = null, child := false) -> bool:
	for recipe_id in sim.menu:
		if category(recipe_id) == cat and compatible(recipe_id, who, child) and available(recipe_id):
			return true
	return false


## Se revisa la receta incluso si ya está hecha. Toda la mesa debe poder
## probar un entrante compartido antes de pedirlo.
func compatible(id: String, who: Neighbor = null, child := false, shared: Array = []) -> bool:
	if not sim.recipes.has(id) or (child and sim.recipes[id].get("alcohol", false)):
		return false
	if who != null and not diets.allows(id, who.diet):
		return false
	for mind in shared:
		if not compatible(id, mind.who, mind.is_child):
			return false
	return true


## Se compara la misma ronda que pedirán. Una bebida no sustituye al plato,
## pero si el local solo ofrece bebidas, esas son las opciones que cuentan.
func meal_categories() -> Array[String]:
	if has_mains():
		return ["principal", "entrante"]
	for id in sim.menu:
		if category(id) in FOOD:
			return ["entrante", "postre"]
	return ["bebida", "cafe"]


func meal_options(diet: String, ready_only := false) -> Array[String]:
	var options: Array[String] = []
	var categories := meal_categories()
	for id in sim.menu:
		if category(id) in categories and diets.allows(id, diet) and (not ready_only or available(id)):
			options.append(id)
	return options


func diet_summary() -> String:
	var missing: Array[String] = []
	if not sim.menu.is_empty():
		for diet in diets.profiles:
			if meal_options(diet).is_empty():
				missing.append(diets.name_of(diet).to_lower())
	return "" if missing.is_empty() else "Faltan opciones en la carta · " + ", ".join(missing)


func person_options(mind: CustomerMind) -> String:
	if mind == null or mind.who == null or mind.who.diet == "":
		return ""
	var diet := mind.who.diet
	var head := diets.name_of(diet) + " · "
	if mind.marks.has("sin_opcion"):
		return head + "No encontró una opción en la carta"
	if mind.main_dish != "":
		return head + "Ha pedido " + String(sim.recipes[mind.main_dish]["nombre"]).to_lower()
	var options := meal_options(diet, true)
	if options.is_empty():
		return head + ("Sin opciones en la carta" if meal_options(diet).is_empty() else "Sin opciones disponibles ahora")
	var names: Array[String] = []
	for id in options:
		names.append(sim.recipes[id]["nombre"])
	return head + "Puede pedir " + ", ".join(names).to_lower()


## El género agotado se registra aparte en la previsión de compras.
func note_unmet(g: CustomerGroup) -> bool:
	var unmet := false
	for mind in g.minds:
		if mind.who == null or mind.who.diet == "" or mind.main_dish != "" or sim.menu.is_empty():
			continue
		if not meal_options(mind.who.diet).is_empty():
			continue
		unmet = true
		if mind.marks.has("sin_opcion"):
			continue
		sim.customers.moment(g, "sin_opcion", mind.member)
		var missed: Dictionary = sim.day_stats.get("sin_opcion", {})
		var name := diets.name_of(mind.who.diet)
		missed[name] = int(missed.get(name, 0)) + 1
		sim.day_stats["sin_opcion"] = missed
	return unmet


func can_invite(g: CustomerGroup, birthday := false) -> bool:
	for who in g.people:
		if who == null or who.diet == "":
			continue
		if birthday:
			# La tarta de celebración se compra aparte y es para toda la mesa.
			if not compatible(sim.customers.ai.visit("tarta_cumple", ""), who):
				return false
		elif not offers("postre", who):
			return false
	return true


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
func choose(cat: String, who: Neighbor = null, child := false, shared: Array = []) -> String:
	var options: Array[String] = []
	var weights: Array[float] = []
	var total := 0.0
	var night := sim.hour() >= 20
	for recipe_id in sim.menu:
		if category(recipe_id) != cat or not compatible(recipe_id, who, child, shared) or not available(recipe_id):
			continue
		var recipe: Dictionary = sim.recipes[recipe_id]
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
				var alternative := "entrante" if mind.who != null and mind.who.diet != "" else ""
				var dish := _take("principal", mind.who, mind.is_child, mind.member, alternative)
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
					var starter := _take("entrante", null, false, -1, "", g.minds)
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
		var snack := _take("entrante", mind.who, mind.is_child, mind.member, "postre")
		if not snack.is_empty():
			mind.main_dish = snack["receta"]
			list.append(snack)
		if g.rounds_done.has("bebidas"):
			# Sus acompañantes ya tienen bebida. Si no había ninguna para
			# este comensal, aún puede pedir su café con la tapa.
			if mind.served_at < 0.0 and not mind.is_child and mind.who != null and mind.who.diet != "" \
					and not offers("bebida", mind.who) and offers("cafe", mind.who):
				list.append(_take("cafe", mind.who, false, mind.member))
			continue
		var coffee := not mind.is_child and sim.rng.randf() < float(sim.customers.ai.visit("cafe_prob", 0.15))
		var other := "" if mind.is_child else ("bebida" if coffee else "cafe")
		var drink := _take("cafe" if coffee else "bebida", mind.who, mind.is_child, mind.member, other)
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
func _take(cat: String, who: Neighbor, child: bool, member: int, alternative := "", shared: Array = []) -> Dictionary:
	var recipe_id := choose(cat, who, child, shared)
	if recipe_id == "" and alternative != "":
		recipe_id = choose(alternative, who, child, shared)
	if recipe_id == "":
		var categories: Array[String] = [cat]
		if alternative != "":
			categories.append(alternative)
		sim.forecast.shortage(categories, who, child, member, shared)
		return {}
	var line := { "receta": recipe_id, "quien": member }
	var portion: Dictionary = sim.prepared.take(recipe_id)
	if not portion.is_empty():
		line["hecho"] = true
		line.merge(portion)
		return line
	var recipe: Dictionary = sim.recipes[recipe_id]
	if direct(recipe_id):
		line["genero"] = sim.pantry.quality(recipe)
		sim.inventory.consume(recipe)
	else:
		line.merge(sim.pantry.reserve(recipe))
	return line
