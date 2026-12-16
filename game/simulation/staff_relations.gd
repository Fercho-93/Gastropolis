class_name StaffRelations
extends RefCounted
## Cómo se llevan los empleados entre sí (docs/IA_PERSONAJES.md, fase 5): una afinidad de −100
## (no se soportan) a 100 (íntimos) por cada pareja. Sube trabajando juntos y charlando, baja
## con los roces. Lógica pura: StaffLife decide cuándo cambia y qué efecto tiene.

const MIN := -100.0
const MAX := 100.0

## "idA:idB" (el id menor primero) -> afinidad.
var affinity: Dictionary = {}
## "idA:idB" -> minuto de la última discusión (para que no discutan sin parar).
var last_fight: Dictionary = {}


static func key(a: int, b: int) -> String:
	return "%d:%d" % [mini(a, b), maxi(a, b)]


func value(a: int, b: int) -> float:
	return float(affinity.get(key(a, b), 0.0))


func change(a: int, b: int, amount: float) -> void:
	if a == b:
		return
	affinity[key(a, b)] = clampf(value(a, b) + amount, MIN, MAX)


func set_value(a: int, b: int, v: float) -> void:
	if a != b:
		affinity[key(a, b)] = clampf(v, MIN, MAX)


## Con quién se lleva mejor (o peor, con `worst`) de `others`: [StaffMember, afinidad] o [].
func extreme(who: StaffMember, others: Array, worst := false) -> Array:
	var best: Array = []
	for o in others:
		if o == who:
			continue
		var v := value(who.id, o.id)
		if best.is_empty() or (v < best[1] if worst else v > best[1]):
			best = [o, v]
	return best


## Se olvida de alguien que ya no trabaja aquí.
func forget(staff_id: int) -> void:
	for k in affinity.keys():
		var parts: PackedStringArray = String(k).split(":")
		if int(parts[0]) == staff_id or int(parts[1]) == staff_id:
			affinity.erase(k)
			last_fight.erase(k)


static func describe(v: float) -> String:
	if v >= 60.0:
		return "Íntimos"
	if v >= 35.0:
		return "Amigos"
	if v >= 10.0:
		return "Se llevan bien"
	if v > -10.0:
		return "Compañeros"
	if v > -35.0:
		return "Algún roce"
	return "No se soportan"


func serialize() -> Dictionary:
	return { "afinidad": affinity.duplicate(), "discusiones": last_fight.duplicate() }


static func restore(data: Dictionary) -> StaffRelations:
	var r := StaffRelations.new()
	r.affinity = data.get("afinidad", {}).duplicate()
	r.last_fight = data.get("discusiones", {}).duplicate()
	return r
