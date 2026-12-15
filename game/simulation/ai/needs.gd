class_name Needs
extends RefCounted
## Necesidades de una persona (cliente o empleado), al estilo de los Sims: cada una va de
## 0 (desesperado) a 100 (cubierta del todo). Bajan con el tiempo a su ritmo y suben al
## hacer algo que las cubre. Lógica pura: los ritmos vienen de los JSON de cada área.

## Necesidades conocidas: id -> [nombre, descripción]. Las áreas pueden usar solo algunas.
const CATALOG := {
	"hambre": ["Hambre", "Ganas de comer: baja con el tiempo y sube al comer."],
	"sed": ["Sed", "Ganas de beber: baja con el tiempo, más rápido con calor o comida salada."],
	"vejiga": ["Vejiga", "Baja al beber y con el tiempo: hay que ir al baño."],
	"comodidad": ["Comodidad", "Estar a gusto: de pie o en sillas malas baja; en butacas sube."],
	"social": ["Compañía", "Ganas de hablar con alguien."],
	"diversion": ["Entretenimiento", "Aburrimiento: baja esperando sin nada que hacer."],
	"energia": ["Energía", "Cansancio: baja trabajando y sube descansando."],
}

## id -> valor actual (0-100).
var values: Dictionary = {}


func _init(initial: Dictionary = {}) -> void:
	for id in initial:
		values[id] = clampf(float(initial[id]), 0.0, 100.0)


func has(id: String) -> bool:
	return values.has(id)


func value(id: String) -> float:
	return float(values.get(id, 100.0))


func set_value(id: String, v: float) -> void:
	values[id] = clampf(v, 0.0, 100.0)


## Cambia una necesidad (positivo = la cubre, negativo = la gasta). Si no la tiene, no hace nada.
func change(id: String, amount: float) -> void:
	if values.has(id):
		values[id] = clampf(float(values[id]) + amount, 0.0, 100.0)


## Pasa el tiempo: `rates` es id -> puntos por minuto que se pierden (negativo = se recupera).
## `multipliers`: id -> factor (perfil, rasgos, situación).
func decay(dt: float, rates: Dictionary, multipliers: Dictionary = {}) -> void:
	for id in rates:
		if values.has(id):
			change(id, -float(rates[id]) * float(multipliers.get(id, 1.0)) * dt)


## Lo que aprieta una necesidad, de 0 (nada) a 1 (desesperado). Crece despacio al
## principio y deprisa al final, para que lo urgente mande de verdad.
func urgency(id: String) -> float:
	if not values.has(id):
		return 0.0
	return pow(1.0 - float(values[id]) / 100.0, 2.0)


## La necesidad más urgente ("" si no tiene ninguna).
func most_urgent() -> String:
	var best := ""
	for id in values:
		if best == "" or float(values[id]) < float(values[best]):
			best = id
	return best


## Bienestar general (0-1): media de las necesidades, pesando más las peores.
func wellbeing() -> float:
	if values.is_empty():
		return 1.0
	var total := 0.0
	var weights := 0.0
	for id in values:
		var v := float(values[id]) / 100.0
		var w := 1.0 + 2.0 * (1.0 - v)
		total += v * w
		weights += w
	return total / weights


func label(id: String) -> String:
	return CATALOG[id][0] if CATALOG.has(id) else id.capitalize()


func serialize() -> Dictionary:
	return values.duplicate()


static func restore(data: Dictionary) -> Needs:
	return Needs.new(data)
