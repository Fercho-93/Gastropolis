class_name FxMix
extends RefCounted
## Qué efectos visuales se lanzan y cuántos, según el suceso, la calidad elegida y la
## velocidad del juego. Lógica pura (sin nodos), para probarla sin pantalla; FxStage la usa
## y FxLibrary fabrica las partículas. Los números de diseño están en data/efectos.json.

## Ajuste «Efectos»: todos, la mitad de las partículas, o ninguno (para medir o para móviles
## justos de potencia).
const QUALITIES := ["todos", "pocos", "ninguno"]
const QUALITY_NAMES := { "todos": "Todos", "pocos": "Pocos", "ninguno": "Ninguno" }
## Campos que debe tener toda receta (ver la nota de efectos.json).
const REQUIRED := ["cantidad", "vida_s", "tamano", "velocidad", "color_inicio", "color_fin"]


## Efectos (ids) que se lanzan con un suceso de la simulación (service_event).
static func effects_for(cfg: Dictionary, kind: String) -> Array[String]:
	var out: Array[String] = []
	var all: Dictionary = cfg.get("efectos", {})
	for id in all:
		if String(all[id].get("evento", "")) == kind:
			out.append(id)
	return out


## Efectos que duran mientras pasa algo (el vapor de las ollas): los de «continuo».
static func continuous(cfg: Dictionary, while_what: String) -> Array[String]:
	var out: Array[String] = []
	var all: Dictionary = cfg.get("efectos", {})
	for id in all:
		if all[id].get("continuo", false) and String(all[id].get("mientras", "")) == while_what:
			out.append(id)
	return out


## Partículas de un efecto con esta calidad (0 = no se lanza).
static func amount(recipe: Dictionary, cfg: Dictionary, quality: String) -> int:
	var full := int(recipe.get("cantidad", 0))
	match quality:
		"ninguno":
			return 0
		"pocos":
			return maxi(2, roundi(full * float(cfg.get("calidad_pocos", 0.5)))) if full > 0 else 0
	return full


## ¿Se lanza ahora este efecto? No si la calidad es «ninguno», si el juego va muy deprisa
## (a x8 serían una nube continua), si acaba de lanzarse otro igual o si ya hay demasiados.
## `now` en segundos reales; `last`: id -> cuándo se lanzó; `active`: efectos vivos ahora.
static func can_spawn(id: String, now: float, speed: int, last: Dictionary, active: int, cfg: Dictionary, quality: String) -> bool:
	var recipe: Dictionary = cfg.get("efectos", {}).get(id, {})
	if recipe.is_empty() or amount(recipe, cfg, quality) <= 0:
		return false
	if speed >= int(cfg.get("velocidad_sin_efectos", 8)):
		return false
	if active >= int(cfg.get("maximo_a_la_vez", 20)):
		return false
	return not last.has(id) or now - float(last[id]) >= float(recipe.get("pausa_s", 0.0))


## ¿Sale ahora el efecto continuo? Mientras pasa lo que lo causa, con el tiempo en marcha
## (parado se queda quieto, como todo) y no demasiado deprisa.
static func continuous_on(cfg: Dictionary, quality: String, speed: int, happening: bool) -> bool:
	return happening and quality != "ninguno" and speed > 0 and speed < int(cfg.get("velocidad_sin_efectos", 8))


static func next_quality(quality: String) -> String:
	var i := QUALITIES.find(quality)
	return QUALITIES[(i + 1) % QUALITIES.size()]


## Comprueba que efectos.json es coherente. Devuelve la lista de errores.
static func validate(cfg: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var all: Dictionary = cfg.get("efectos", {})
	if all.is_empty():
		errors.append("efectos.json no tiene efectos")
	for id in all:
		var r: Dictionary = all[id]
		for key in REQUIRED:
			if not r.has(key):
				errors.append("Efecto '%s': falta '%s'" % [id, key])
		if not r.has("evento") and not r.get("continuo", false):
			errors.append("Efecto '%s': no tiene 'evento' ni es 'continuo'" % id)
		if r.get("continuo", false) and not r.has("mientras"):
			errors.append("Efecto '%s': continuo sin 'mientras'" % id)
		for key in ["tamano", "velocidad"]:
			if r.has(key) and (not r[key] is Array or r[key].size() != 2 or float(r[key][0]) > float(r[key][1])):
				errors.append("Efecto '%s': '%s' debe ser [mínimo, máximo]" % [id, key])
		for key in ["color_inicio", "color_fin"]:
			if r.has(key) and not Color.html_is_valid(String(r[key])):
				errors.append("Efecto '%s': '%s' no es un color" % [id, key])
		for c in r.get("colores", []):
			if not Color.html_is_valid(String(c)):
				errors.append("Efecto '%s': el color '%s' de 'colores' no es válido" % [id, c])
		if int(r.get("cantidad", 1)) < 1 or float(r.get("vida_s", 1.0)) <= 0.0:
			errors.append("Efecto '%s': 'cantidad' y 'vida_s' deben ser positivas" % id)
		if not String(r.get("forma", "suave")) in ["suave", "duro"]:
			errors.append("Efecto '%s': 'forma' debe ser suave o duro" % id)
		if not String(r.get("mezcla", "mezcla")) in ["mezcla", "suma"]:
			errors.append("Efecto '%s': 'mezcla' debe ser mezcla o suma" % id)
	return errors
