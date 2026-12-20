class_name UtilityAI
extends RefCounted
## Elegir qué hacer "por utilidad", como los Sims: cada acción posible anuncia cuánto cubre
## de cada necesidad; se puntúa según lo que le apriete a la persona y su personalidad, y se
## escoge al azar entre las mejores (con peso) para que dos personas iguales no hagan lo
## mismo a la vez. Lógica pura.

## Cuántas de las mejores opciones entran en el sorteo.
const TOP_N := 3
## Por debajo de esta fracción de la mejor puntuación, una opción no entra en el sorteo.
const MIN_SHARE := 0.4


## Puntuación de una acción: Σ urgencia(necesidad) × lo que la cubre, × gusto, − coste.
## `advert`: necesidad -> cuánto la cubre (0-1, o más si la cubre mucho).
## `base`: interés que tiene aunque no cubra ninguna necesidad (costumbre, obligación).
static func score(needs: Needs, advert: Dictionary, liking := 1.0, cost := 0.0, base := 0.0) -> float:
	var s := base
	for id in advert:
		s += needs.urgency(id) * float(advert[id])
	return maxf(0.0, s * liking - cost)


## Escoge una opción entre `options` ([{id, puntos, ...}]): sorteo con peso entre las TOP_N
## mejores que lleguen al MIN_SHARE de la mejor. Devuelve la opción elegida o vacío si
## ninguna tiene puntos.
static func pick(options: Array, rng: RandomNumberGenerator, top_n := TOP_N) -> Dictionary:
	var valid: Array = options.filter(func(o: Dictionary): return float(o.get("puntos", 0.0)) > 0.0)
	if valid.is_empty():
		return {}
	valid.sort_custom(func(a: Dictionary, b: Dictionary): return float(a["puntos"]) > float(b["puntos"]))
	var best := float(valid[0]["puntos"])
	var pool: Array = valid.slice(0, top_n).filter(func(o: Dictionary): return float(o["puntos"]) >= best * MIN_SHARE)
	var total := 0.0
	for o in pool:
		total += float(o["puntos"])
	var roll := rng.randf() * total
	for o in pool:
		roll -= float(o["puntos"])
		if roll <= 0.0:
			return o
	return pool[-1]


## Las `n` mejores opciones ordenadas (para el menú de pruebas: "por qué decide esto").
static func ranking(options: Array, n := 3) -> Array:
	var sorted := options.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary): return float(a.get("puntos", 0.0)) > float(b.get("puntos", 0.0)))
	return sorted.slice(0, n)


## Primer momento en que le toca "pensar" a quien tiene este id: así no piensan todos en el
## mismo fotograma (la decisión se reparte en el tiempo).
static func first_think(id: int, period: float, now: float) -> float:
	return now + fposmod(float(id) * 0.618034 * period, period)
