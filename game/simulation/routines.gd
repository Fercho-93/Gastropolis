class_name Routines
extends RefCounted
## Rutinas de cada perfil: a qué horas, qué días y en qué meses suele salir a comer o a
## cenar (la "rutina" de perfiles.json). No cambian cuánta gente llega (eso es la demanda
## del barrio), sino QUIÉN: a las 14:00 de un martes salen los oficinistas; un sábado, las
## familias. Lógica pura y estática.
##
## rutina: {
##   horas: {"13": peso, ...}   ganas de salir a cada hora (la que falta: HORA_SIN_DATO)
##   comida / cena: [7 pesos]   por día de la semana (0 = lunes) para comidas y cenas
##   meses: [12 pesos]          opcional (estudiantes en época de clases, turistas en verano)
##   prisa: {dias: "laborables"|"todos", desde, hasta, factor}  opcional: a esas horas va con
##          prisa y su paciencia se multiplica por `factor` (<1 = menos paciencia)
## }

## Ganas de salir a una hora que la rutina no menciona (de madrugada, por la mañana...).
const HORA_SIN_DATO := 0.1


## Ganas de salir de alguien con este perfil este día a esta hora (1 = lo normal).
## Sin rutina, 1 siempre.
static func activity(profile: Dictionary, day_index: int, hour: int) -> float:
	var r: Dictionary = profile.get("rutina", {})
	if r.is_empty():
		return 1.0
	var value := float(r.get("horas", {}).get(str(hour), HORA_SIN_DATO))
	var meal := "comida" if hour < Demand.DINNER_FROM else "cena"
	var week: Array = r.get(meal, [])
	if week.size() == 7:
		value *= float(week[Calendar.weekday(day_index)])
	var months: Array = r.get("meses", [])
	if months.size() == 12:
		value *= float(months[Calendar.month(day_index) - 1])
	return value


## Reparto de quién sale ahora: perfil -> peso (población del barrio × ganas de salir).
## Suma lo mismo que `weights`: solo cambia la mezcla, no cuánta gente hay.
static func mix(weights: Dictionary, profiles: Dictionary, day_index: int, hour: int) -> Dictionary:
	var out := {}
	var total_in := 0.0
	var total_out := 0.0
	for p in weights:
		var w := float(weights[p]) * activity(profiles.get(p, {}), day_index, hour)
		out[p] = w
		total_in += float(weights[p])
		total_out += w
	if total_out <= 0.0:
		return weights.duplicate()
	for p in out:
		out[p] = out[p] / total_out * total_in
	return out


## Probabilidad (0-1) de que alguien de cada perfil esté dispuesto a salir ahora, respecto al
## perfil con más ganas (que siempre sale). Sirve para elegir vecinos al azar y quedarse con
## los que encajan en la hora: perfil -> probabilidad.
static func willingness(profile_ids: Array, profiles: Dictionary, day_index: int, hour: int) -> Dictionary:
	var out := {}
	var best := 0.0
	for p in profile_ids:
		out[p] = activity(profiles.get(p, {}), day_index, hour)
		best = maxf(best, out[p])
	for p in out:
		out[p] = out[p] / best if best > 0.0 else 1.0
	return out


## Multiplicador de paciencia por la rutina (oficinista a mediodía entre semana: va con
## prisa). 1 = sin prisa.
static func hurry(profile: Dictionary, day_index: int, hour: int) -> float:
	var p: Dictionary = profile.get("rutina", {}).get("prisa", {})
	if p.is_empty() or hour < int(p.get("desde", 0)) or hour >= int(p.get("hasta", 24)):
		return 1.0
	if p.get("dias", "todos") == "laborables" and Calendar.is_weekend(day_index):
		return 1.0
	return float(p.get("factor", 1.0))


## Momento del día para los vínculos: "comida_laborable", "cena_finde"...
static func moment(day_index: int, hour: int) -> String:
	return "%s_%s" % ["comida" if hour < Demand.DINNER_FROM else "cena", "finde" if Calendar.is_weekend(day_index) else "laborable"]
