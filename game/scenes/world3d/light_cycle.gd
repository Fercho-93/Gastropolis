class_name LightCycle
extends RefCounted
## Cómo es la luz a cada hora del día, a partir de las claves de data/iluminacion.json.
## Es lógica pura (sin nodos): DayLight lo aplica al sol, al cielo y a las lámparas.
## Entre dos claves se mezcla con una curva suave (no en línea recta), para que el paso
## de una luz a otra no tenga "codos": así el atardecer se dora poco a poco y la noche
## cae sin saltos.

## Campos numéricos de cada clave (el resto son colores).
const NUMBERS := ["sol_energia", "sol_altura", "relleno_energia", "ambiente_energia", "exposicion",
		"saturacion", "contraste", "resplandor", "lamparas", "noche"]
const COLORS := ["sol_color", "relleno_color", "cielo", "ambiente_color"]

## Claves ordenadas por hora, con los colores ya convertidos.
var keys: Array = []


func _init(data: Dictionary = {}) -> void:
	for raw in data.get("claves", []):
		var k := {}
		k["hora"] = float(raw["hora"])
		k["sol_rumbo"] = float(raw["sol_rumbo"])
		for f in NUMBERS:
			k[f] = float(raw[f])
		for f in COLORS:
			k[f] = Color(raw[f])
		keys.append(k)
	keys.sort_custom(func(a, b): return a["hora"] < b["hora"])


## La luz a esa hora (0-24, con decimales). Mismos campos que una clave.
func sample(hour: float) -> Dictionary:
	hour = fposmod(hour, 24.0)
	if keys.is_empty():
		return {}
	var i := 0
	while i < keys.size() - 1 and keys[i + 1]["hora"] <= hour:
		i += 1
	var a: Dictionary = keys[i]
	var b: Dictionary = keys[mini(i + 1, keys.size() - 1)]
	var span: float = b["hora"] - a["hora"]
	var t := 0.0 if span <= 0.0 else clampf((hour - a["hora"]) / span, 0.0, 1.0)
	t = smoothstep(0.0, 1.0, t)
	var out := { "hora": hour }
	for f in NUMBERS:
		out[f] = lerpf(a[f], b[f], t)
	for f in COLORS:
		out[f] = (a[f] as Color).lerp(b[f], t)
	# El rumbo es un ángulo: se gira por el camino corto (de 170 a -170 hay 20 grados, no 340).
	out["sol_rumbo"] = rad_to_deg(lerp_angle(deg_to_rad(a["sol_rumbo"]), deg_to_rad(b["sol_rumbo"]), t))
	return out


## Cuánto está encendida (0-1) una lámpara que está en `where` cuando el conjunto va por
## `lamps`. Cada casilla tiene su umbral (las piezas de una misma lámpara van a la vez) y,
## al llegar a él, se enciende deprisa: así se encienden una a una, no todas de golpe.
static func switch_at(lamps: float, where: Vector3) -> float:
	var threshold := 0.1 + 0.6 * float(absi(hash(Vector2i(roundi(where.x), roundi(where.z)))) % 1000) / 1000.0
	return smoothstep(threshold, threshold + 0.06, lamps)


## Lo que hay mal en los datos (vacío si están bien).
static func validate(data: Dictionary) -> Array:
	var errors := []
	var claves: Array = data.get("claves", [])
	if claves.size() < 2:
		return ["iluminacion: hacen falta al menos dos claves"]
	for raw in claves:
		for f in NUMBERS + COLORS + ["hora", "sol_rumbo"]:
			if not raw.has(f):
				errors.append("iluminacion: a la clave de las %s le falta '%s'" % [str(raw.get("hora", "?")), f])
	if not errors.is_empty():
		return errors
	var cycle := LightCycle.new(data)
	var first: Dictionary = cycle.keys[0]
	var last: Dictionary = cycle.keys[cycle.keys.size() - 1]
	if first["hora"] != 0.0 or last["hora"] != 24.0:
		errors.append("iluminacion: la primera clave debe ser a las 0 y la última a las 24")
	for f in NUMBERS + COLORS + ["sol_rumbo"]:
		if first[f] != last[f]:
			errors.append("iluminacion: '%s' no es igual a las 0 que a las 24" % f)
	for k in cycle.keys:
		if k["lamparas"] < 0.0 or k["lamparas"] > 1.0 or k["noche"] < 0.0 or k["noche"] > 1.0:
			errors.append("iluminacion: 'lamparas' y 'noche' van de 0 a 1 (%s h)" % str(k["hora"]))
	return errors
