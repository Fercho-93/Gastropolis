class_name StreetCrowd
extends RefCounted
## Quién pasa por la acera del restaurante y si entra. Algunos de los que se ven por la calle
## son vecinos de verdad (los que a esa hora suelen salir, según su rutina), a veces con su
## pareja o un amigo; quien se para a mirar el local puede decidir entrar.
## La escena (street_life.gd) solo pregunta y dibuja: la decisión es esta, lógica pura.
## Usa su propio generador de azar, así lo que pase en la calle (que depende de la pantalla)
## no cambia el resto de la simulación. Parámetros en vida_barrio.json ("calle").
##
## Probabilidad de entrar de quien se para a mirar:
##   entrar × (0,3 a 1,6 según su opinión) × ganas de salir a esta hora (0,2-1,5)
##   × precio (como en Competition.appeal, según su sensibilidad) / (1 + cola × grupos esperando)
##   y, si va con prisa y hay cola, × prisa. 0 si está cerrado o vino hace muy poco.

var rng := RandomNumberGenerator.new()


func _init(random_seed: int) -> void:
	rng.seed = random_seed


## Gente que pasa ahora por la acera: [] (alguien de fuera, anónimo) o [vecino] o
## [vecino, pareja o amigo]. Se eligen al azar los que, por su rutina, suelen salir a esta hora.
func passersby(population: Population, day: int, hour: int) -> Array[Neighbor]:
	var out: Array[Neighbor] = []
	if population == null or population.neighbors.is_empty():
		return out
	var p: Dictionary = population.social.get("calle", {})
	if rng.randf() >= float(p.get("vecinos", 0.5)):
		return out
	var willing := Routines.willingness(population.barrio["poblacion"].keys(), population.profiles, day, hour)
	for attempt in 20:
		var n: Neighbor = population.neighbors[rng.randi() % population.neighbors.size()]
		if n.outing_day == day or rng.randf() > float(willing.get(n.profile["id"], 1.0)):
			continue
		out.append(n)
		break
	if out.is_empty() or rng.randf() >= float(p.get("acompanado", 0.35)):
		return out
	for t in population.ties.of(out[0]):
		if t["tipo"] in ["pareja", "amigos", "familia"]:
			for member_id in t["miembros"]:
				var other := population.by_id(int(member_id))
				if other != null and other != out[0] and other.outing_day != day:
					out.append(other)
					return out
	return out


## Probabilidad (0-1) de que este grupo de la calle entre, sabiendo lo que ve:
## ctx: {abierto: bool, dia: int, hora: int, cola: grupos esperando mesa, precio: lo que
## cobras respecto a lo normal del barrio (1 = normal)}. p: vida_barrio.json["calle"].
static func entry_chance(people: Array, ctx: Dictionary, p: Dictionary) -> float:
	if people.is_empty() or not ctx.get("abierto", false):
		return 0.0
	var head: Neighbor = people[0]
	var day := int(ctx.get("dia", 0))
	for n in people:
		if n != null and n.went_recently(day, Population.MIN_DAYS_BETWEEN_VISITS):
			return 0.0
	var chance := float(p.get("entrar", 0.35))
	chance *= lerpf(0.3, 1.6, head.opinion)
	chance *= clampf(Routines.activity(head.profile, day, int(ctx.get("hora", 14))), 0.2, 1.5)
	var sensitivity := head.factor("sensibilidad_precio")
	chance *= clampf(1.0 - sensitivity * (float(ctx.get("precio", 1.0)) - 1.0) * 1.5, 0.1, 1.5)
	var queue := int(ctx.get("cola", 0))
	chance /= 1.0 + float(p.get("cola", 0.4)) * queue
	var hurry := Routines.hurry(head.profile, day, int(ctx.get("hora", 14)))
	if queue > 0 and hurry < 1.0:
		chance *= hurry
	return clampf(chance, 0.0, 0.95)


## ¿Entran? (tira el dado con el generador de la calle).
func decide(people: Array, ctx: Dictionary, p: Dictionary) -> bool:
	return rng.randf() < entry_chance(people, ctx, p)
