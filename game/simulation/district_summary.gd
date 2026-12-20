class_name DistrictSummary
extends RefCounted
## Resumen de un barrio para la pantalla «Elige tu barrio»: cuatro barras (locales,
## afluencia, competencia y ticket medio), las etiquetas con lo más llamativo y la gente que
## vive en él. Es lógica pura, sin interfaz, para poder probarla sin pantalla: la tarjeta
## (StartScreen) solo pinta lo que sale de aquí.
##
## Cada barra y su palabra salen de la misma escala, para que no se contradigan (antes un
## barrio «Barato» tenía la barra a medias porque la barra empezaba en 0 € y la palabra no).

## Segmentos de cada barra.
const SEGMENTS := 6

## Escala de las barras de precio: [mínimo, máximo] del dato del barrio. Por debajo del
## mínimo, un segmento; por encima del máximo, la barra llena.
const RENT_RANGE := Vector2(50.0, 160.0)  # alquiler_dia (€)
const PRICE_RANGE := Vector2(0.6, 1.5)  # nivel_precios (1 = precios normales)

## Nota y nivel de precios de un restaurante «normal», con el que se mide la competencia.
const REFERENCE_RATING := 3.0
const REFERENCE_PRICE := 1.0


## Todo lo que enseña la tarjeta de un barrio. `max_flow` es la afluencia del barrio con más
## gente (la afluencia se compara entre barrios). `data` es GameData (o una copia en pruebas).
static func build(data: Object, barrio_id: String, max_flow: float) -> Dictionary:
	var b: Dictionary = data.barrios[barrio_id]
	var rent := float(b["alquiler_dia"])
	var price := float(b["nivel_precios"])
	var flow_ratio := flow(b) / maxf(max_flow, 1.0)
	var rivalry := 1.0 - share(b, data.perfiles)
	return {
		"barras": [
			{"icono": "coins", "nombre": "Locales", "nivel": level(_in_range(rent, RENT_RANGE)), "texto": land_word(rent)},
			{"icono": "people", "nombre": "Afluencia", "nivel": level(flow_ratio), "texto": flow_word(flow_ratio)},
			{"icono": "trophy", "nombre": "Competencia", "nivel": level(rivalry), "texto": rivalry_word(rivalry)},
			{"icono": "receipt", "nombre": "Ticket medio", "nivel": level(_in_range(price, PRICE_RANGE)), "texto": price_word(price).capitalize()},
		],
		"etiquetas": tags(b),
		"gente": people_line(b, data.perfiles),
		"desde": cheapest_local(data, barrio_id),
	}


## Afluencia del barrio que más gente mueve, para comparar los demás con él.
static func max_flow(barrios: Dictionary) -> float:
	var best := 1.0
	for barrio_id in barrios:
		best = maxf(best, flow(barrios[barrio_id]))
	return best


## Segmentos encendidos de una barra (siempre al menos uno, para que se vea el color).
static func level(value: float) -> int:
	return clampi(roundi(value * SEGMENTS), 1, SEGMENTS)


static func _in_range(value: float, bounds: Vector2) -> float:
	return clampf((value - bounds.x) / (bounds.y - bounds.x), 0.0, 1.0)


## Total de grupos de clientes que pasan en un día típico.
static func flow(b: Dictionary) -> float:
	var total := 0.0
	var per_hour: Dictionary = b["grupos_por_hora"]
	for h in per_hour:
		total += float(per_hour[h])
	return total


## Parte de la clientela que se llevaría un restaurante normal (3★, precios normales).
static func share(b: Dictionary, perfiles: Dictionary) -> float:
	var competition := Competition.new(b.get("competencia", []), perfiles)
	return competition.plan(b["poblacion"], REFERENCE_RATING, REFERENCE_PRICE)["share"]


## El local más barato del barrio: es lo mínimo que hace falta para abrir en él.
static func cheapest_local(data: Object, barrio_id: String) -> int:
	var best := 1 << 30
	for local_id in data.locales:
		best = mini(best, data.local_price(local_id, barrio_id))
	return best


## Etiquetas de la tarjeta: [icono, texto]. Solo lo que distingue al barrio.
static func tags(b: Dictionary) -> Array:
	var out: Array = [["clock", rush_word(b["grupos_por_hora"])]]
	var weekend := weekend_word(b)
	if weekend != "":
		out.append(["calendar", weekend])
	var season := season_word(b)
	if season != "":
		out.append(["sun", season])
	if b.has("de_paso"):
		var outsiders := roundi(float(b["de_paso"]["proporcion"]) * float(b.get("transporte", {}).get("factor", 1.0)) * 100.0)
		out.append(["pin", "%d %% viene de fuera" % outsiders])
	var rules: Dictionary = b.get("normativa", {})
	if not rules.is_empty():
		out.append(["moon", license_word(int(rules["ultima_entrada_max"]))])
		out.append(["bell", neighbors_word(float(rules.get("quejas_ruido", 0.0)))])
	return out


## Los tres perfiles que más abundan, con su porcentaje.
static func people_line(b: Dictionary, perfiles: Dictionary) -> String:
	var population: Dictionary = b["poblacion"]
	var ids := population.keys()
	ids.sort_custom(func(x, y): return population[x] > population[y])
	var parts: PackedStringArray = []
	for profile_id in ids.slice(0, 3):
		var profile_name: String = perfiles[profile_id]["nombre"] if perfiles.has(profile_id) else String(profile_id)
		parts.append("%s %d%%" % [profile_name, roundi(float(population[profile_id]) * 100.0)])
	return "  ·  ".join(parts)


## Lo caro que es comprar un local en el barrio.
static func land_word(rent: float) -> String:
	if rent < 80.0:
		return "Baratos"
	if rent < 120.0:
		return "Medios"
	if rent < 140.0:
		return "Caros"
	return "Muy caros"


static func price_word(price_level: float) -> String:
	if price_level < 0.9:
		return "bajos"
	if price_level > 1.2:
		return "altos"
	return "medios"


static func rivalry_word(rivalry: float) -> String:
	if rivalry < 0.55:
		return "Baja"
	if rivalry < 0.78:
		return "Media"
	return "Alta"


static func flow_word(ratio: float) -> String:
	if ratio > 0.85:
		return "Muy alta"
	if ratio > 0.62:
		return "Alta"
	return "Media" if ratio > 0.35 else "Baja"


## Cuándo hay más gente: a mediodía, por la noche o en los dos.
static func rush_word(per_hour: Dictionary) -> String:
	var lunch := float(per_hour.get("13", 0)) + float(per_hour.get("14", 0))
	var dinner := float(per_hour.get("21", 0)) + float(per_hour.get("22", 0))
	if lunch > dinner * 1.6:
		return "Fuerte a mediodía"
	if dinner > lunch * 1.2:
		return "Fuerte por la noche"
	return "Comidas y cenas"


## Cómo cambia el fin de semana respecto a entre semana.
static func weekend_word(b: Dictionary) -> String:
	var week: Dictionary = b.get("semana", {})
	if week.is_empty():
		return ""
	var weekday := 0.0
	var weekend := 0.0
	for meal in week:
		for i in 7:
			if i < 5:
				weekday += float(week[meal][i]) / 5.0
			else:
				weekend += float(week[meal][i]) / 2.0
	if weekend < weekday * 0.5:
		return "Vacío el fin de semana"
	if weekend > weekday * 1.2:
		return "Lleno el fin de semana"
	return ""


## El mes más flojo, si se nota mucho (o el pico, si es un barrio de temporada).
static func season_word(b: Dictionary) -> String:
	var months: Array = b.get("meses", [])
	if months.is_empty():
		return ""
	var low := 0
	var high := 0
	for i in months.size():
		if float(months[i]) < float(months[low]):
			low = i
		if float(months[i]) > float(months[high]):
			high = i
	# Un barrio de temporada (la playa) se define por su pico, no por su mes flojo.
	if (high == 6 or high == 7) and float(months[high]) >= 1.6:
		return "Lleno en verano, vacío en invierno" if float(months[low]) < 0.5 else "Lleno en verano"
	if float(months[low]) > 0.7:
		return "Estable todo el año"
	if low == 6 or low == 7:
		return "Muerto en verano" if float(months[low]) < 0.4 else "Flojo en verano"
	return "Flojo en %s" % Calendar.MONTHS[low]


## Hasta cuándo deja la licencia que entre gente. Corto, para que quepa en una etiqueta, y
## «medianoche» se lee mejor que «00:00».
static func license_word(last_entry: int) -> String:
	var hour := last_entry % 24
	if hour == 0:
		return "Cierra a medianoche"
	return "Cierra a las %02d:00" % hour


static func neighbors_word(complaints: float) -> String:
	if complaints >= 0.8:
		return "Vecinos quisquillosos"
	if complaints >= 0.4:
		return "Quejas por ruido"
	return "Vecinos tolerantes"
