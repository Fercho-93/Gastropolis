class_name Moodlets
extends RefCounted
## "Momentos": cosas concretas que le han pasado a una persona y le alegran o le fastidian
## durante un rato ("Plato buenísimo" +12, "La mesa de al lado grita" −4). Explican el
## ánimo y lo que recordará. Lógica pura.

## Cada momento: { id, texto, valor (puntos de ánimo, ±), hasta (minuto de juego, INF = toda
## la visita), cuando (minuto en que pasó) }.
var items: Array[Dictionary] = []


## Añade un momento. Si ya tiene uno con el mismo id, lo renueva (no se acumulan), salvo
## que `stack` sea true: entonces suma el valor hasta `max_abs`.
func add(id: String, text: String, value: float, now: float, duration: float = INF, stack := false, max_abs := 30.0) -> void:
	for m in items:
		if m["id"] == id:
			m["texto"] = text
			m["valor"] = clampf(float(m["valor"]) + value, -max_abs, max_abs) if stack else value
			m["hasta"] = now + duration
			m["cuando"] = now
			return
	items.append({ "id": id, "texto": text, "valor": value, "hasta": now + duration, "cuando": now })


func has(id: String, now: float) -> bool:
	for m in items:
		if m["id"] == id and float(m["hasta"]) > now:
			return true
	return false


func remove(id: String) -> void:
	items = items.filter(func(m: Dictionary): return m["id"] != id)


## Quita los que ya han caducado.
func expire(now: float) -> void:
	items = items.filter(func(m: Dictionary): return float(m["hasta"]) > now)


## Los que siguen vivos, del más fuerte (en valor absoluto) al más flojo.
func active(now: float) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for m in items:
		if float(m["hasta"]) > now:
			list.append(m)
	list.sort_custom(func(a: Dictionary, b: Dictionary): return absf(a["valor"]) > absf(b["valor"]))
	return list


## Suma de los momentos vivos (puntos de ánimo).
func total(now: float) -> float:
	var sum := 0.0
	for m in items:
		if float(m["hasta"]) > now:
			sum += float(m["valor"])
	return sum


## El momento más fuerte (positivo o negativo) o vacío. `sign`: 1 solo buenos, −1 solo malos.
func strongest(now: float, sign := 0) -> Dictionary:
	for m in active(now):
		if sign == 0 or signf(m["valor"]) == float(sign):
			return m
	return {}


## Frases para la ficha: "+12 Plato buenísimo".
func describe(now: float, limit := 5) -> Array[String]:
	var lines: Array[String] = []
	for m in active(now).slice(0, limit):
		lines.append("%+d %s" % [roundi(m["valor"]), m["texto"]])
	return lines


func serialize() -> Array:
	return items.duplicate(true)


static func restore(data: Array) -> Moodlets:
	var m := Moodlets.new()
	for d in data:
		m.items.append(d)
	return m
