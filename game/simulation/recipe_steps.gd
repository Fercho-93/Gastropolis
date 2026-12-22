class_name RecipeSteps
extends RefCounted
## Los pasos de cada receta (data/cocina_pasos.json): dónde se pone quien cocina y qué hace
## según cómo va el plato. Los siguen igual los cocineros (Kitchen) y el gestor (ManagerCooking).

const PATH := "res://data/cocina_pasos.json"
const PLACES := ["nevera", "encimera", "fuego", "horno", "plancha", "cafetera", "pase"]
## Gestos que sabe hacer un personaje (BotCooking).
const ACTIVITIES := ["nevera", "cortar", "batir", "mezclar", "alinar", "amasar", "decorar", "remover", "sofreir", "freir",
	"voltear", "echar", "vigilar", "flambear", "plancha", "hornear", "vigilar_horno", "sacar_horno", "servir", "cafe_maquina", "emplatar"]
## Si la cocina no tiene ese sitio, dónde se hace lo mismo (en orden); al final, en el fogón.
const INSTEAD := { "nevera": ["encimera", "pase"], "encimera": ["pase"], "cafetera": ["encimera", "pase"], "pase": ["encimera"] }

static var _recipes := {}


static func recipes() -> Dictionary:
	if _recipes.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_recipes = parsed.get("recetas", {}) if parsed is Dictionary else {}
	return _recipes


## Pasos de una receta; `fallback` si no tiene los suyos.
static func of(recipe_id: String, fallback: Array = []) -> Array:
	return recipes().get(recipe_id, fallback)


## En qué paso está un plato con esta fracción hecha (0-1).
static func index_at(steps: Array, done: float) -> int:
	for i in steps.size():
		if done < float(steps[i]["hasta"]):
			return i
	return steps.size() - 1


## Comprueba que todas las recetas tienen pasos coherentes. Devuelve la lista de errores.
static func validate(all_recipes: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for id in all_recipes:
		var steps := of(id)
		if steps.is_empty():
			errors.append("cocina_pasos.json: falta la receta '%s'" % id)
			continue
		var last := 0.0
		for s in steps:
			if float(s["hasta"]) <= last:
				errors.append("cocina_pasos.json: '%s' no va en orden" % id)
			last = float(s["hasta"])
			if not PLACES.has(s["sitio"]) or not ACTIVITIES.has(s["actividad"]) or String(s.get("texto", "")) == "":
				errors.append("cocina_pasos.json: '%s' tiene un paso que no existe (%s, %s)" % [id, s["sitio"], s["actividad"]])
		if last != 1.0:
			errors.append("cocina_pasos.json: '%s' debe acabar en 1" % id)
	for id in recipes():
		if not all_recipes.has(id):
			errors.append("cocina_pasos.json: receta desconocida '%s'" % id)
	return errors
