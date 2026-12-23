class_name DietaryMenu
extends RefCounted
## Las restricciones se contrastan con los ingredientes de cada receta.
## El juego no modela la composición de otras marcas ni las trazas.

var profiles: Dictionary
var _allergens := {}
var _excluded := {}
var _mains: Array[String] = []


static func validate(config: Dictionary, ingredients: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var tags := { "carne": true }
	for ingredient in ingredients.values():
		for tag in ingredient.get("alergenos", []):
			tags[tag] = true
	var sum := 0.0
	for diet in config:
		var profile: Dictionary = config[diet]
		if profile.get("nombre", "") == "" or profile.get("evita", []).is_empty():
			errors.append("Faltan el nombre o los ingredientes que evita la dieta '%s'" % diet)
		var weight := float(profile.get("parte", -1.0))
		if weight < 0.0:
			errors.append("Falta una proporción válida para la dieta '%s'" % diet)
		sum += weight
		for tag in profile.get("evita", []):
			if not tags.has(tag):
				errors.append("La dieta '%s' evita '%s', que no figura en ningún ingrediente" % [diet, tag])
	if sum > 1.0 and not is_equal_approx(sum, 1.0):
		errors.append("Las proporciones de las dietas suman más del 100 %")
	return errors


func _init(config: Dictionary, recipes: Dictionary, ingredients: Dictionary) -> void:
	profiles = config
	for id in recipes:
		if recipes[id].get("categoria", "principal") == "principal":
			_mains.append(id)
		var allergens: Array[String] = []
		var meat := false
		for food in recipes[id]["ingredientes"]:
			var ingredient: Dictionary = ingredients.get(food, {})
			meat = meat or ingredient.get("carne", false)
			for name in ingredient.get("alergenos", []):
				if not allergens.has(name):
					allergens.append(name)
		_allergens[id] = allergens
		var excludes := {}
		for diet in profiles:
			for tag in profiles[diet]["evita"]:
				if (tag == "carne" and meat) or allergens.has(tag):
					excludes[diet] = true
					break
		_excluded[id] = excludes


func name_of(diet: String) -> String:
	return profiles.get(diet, {}).get("nombre", "")


func allows(id: String, diet: String) -> bool:
	return diet.is_empty() or (_excluded.has(id) and not _excluded[id].has(diet))


## Un vecino conserva su dieta y sus gustos sin cambiar los sorteos que
## deciden sus vínculos, horarios o las visitas posteriores de la partida.
func assign(who: Neighbor, draw: float) -> void:
	for id in profiles:
		draw -= float(profiles[id]["parte"])
		if draw < 0.0:
			who.diet = id
			break
	if who.diet == "":
		return
	who.favorites = who.favorites.filter(func(id): return allows(id, who.diet))
	if who.favorites.is_empty():
		for id in who.profile.get("gustos", []) + _mains:
			if allows(id, who.diet):
				who.favorites.append(id)
				break


func description(id: String, food: bool) -> String:
	var words: Array[String] = []
	if food and allows(id, "vegana"):
		words.append("Vegetal")
	elif food and allows(id, "vegetariana"):
		words.append("Vegetariano")
	var tags: Array = _allergens.get(id, [])
	if not tags.is_empty():
		words.append("Contiene " + ", ".join(tags))
	return " · ".join(words)
