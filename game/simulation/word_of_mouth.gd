class_name WordOfMouth
extends RefCounted
## Boca a boca: al acabar el día, cada vecino que vino cuenta su visita a algunos de sus
## allegados (pareja, familia, amigos, compañeros). Su opinión del restaurante se acerca un
## poco a la de quien vino, más si la visita fue muy buena o muy mala y más si se fían de
## él (la pareja más que un compañero), y se quedan con un recuerdo de oídas. Así un mal día
## se nota después en todo ese círculo. Parámetros en vida_barrio.json ("boca_a_boca").
## Lógica pura.
##
## Fórmula, por cada oyente:
##   fuerza = fuerza_base × confianza(tipo de vínculo) × (1 + extremo × |satisfacción − 50| / 50)
##   opinión ← opinión + (satisfacción / 100 − opinión) × fuerza   (como mucho, la mitad)
## Quien también vino ese día no escucha: ya tiene su propia experiencia.


## Corre el boca a boca de las visitas de `day`. Devuelve un resumen para el informe:
## {contadas: visitas que se han contado, oyentes, mejor: oyentes que ahora opinan mejor,
## peor: oyentes que opinan peor}.
static func spread(population: Population, day: int, rng: RandomNumberGenerator) -> Dictionary:
	var summary := { "contadas": 0, "oyentes": 0, "mejor": 0, "peor": 0 }
	if population == null:
		return summary
	var p: Dictionary = population.social.get("boca_a_boca", {})
	var listeners_per_visit := int(p.get("oyentes", 2))
	for n in population.neighbors:
		if n.last_visit_day != day or n.ties.is_empty() or n.last_satisfaction < 0.0:
			continue
		var heard := 0
		for pair in _listeners(population, n, day, listeners_per_visit, rng):
			var before: float = pair[0].opinion
			tell(n, pair[0], pair[1], p)
			heard += 1
			if pair[0].opinion > before + 0.001:
				summary["mejor"] += 1
			elif pair[0].opinion < before - 0.001:
				summary["peor"] += 1
		if heard > 0:
			summary["contadas"] += 1
			summary["oyentes"] += heard
	return summary


## `speaker` le cuenta su última visita a `listener`, con quien tiene un vínculo de tipo `tipo`.
static func tell(speaker: Neighbor, listener: Neighbor, tipo: String, p: Dictionary) -> void:
	var sat := clampf(speaker.last_satisfaction / 100.0, 0.0, 1.0)
	var extreme := absf(sat - 0.5) * 2.0
	var strength := float(p.get("fuerza", 0.12)) * float(p.get("confianza", {}).get(tipo, 1.0)) \
			* (1.0 + float(p.get("extremo", 1.0)) * extreme)
	listener.opinion = clampf(lerpf(listener.opinion, sat, minf(strength, 0.5)), 0.0, 1.0)
	var note: String = speaker.memories[0] if not speaker.memories.is_empty() else ("Le gustó" if sat >= 0.5 else "No le gustó")
	var template: String = p.get("frases", {}).get(tipo, "{nombre} dice: «{nota}»")
	listener.hear(template.format({ "nombre": speaker.first_name(), "nota": note }), int(p.get("recuerdos_de_oidas", 3)))


## A quién se lo cuenta: hasta `count` allegados distintos que no vinieron ese día.
## [[Neighbor, tipo de vínculo], ...]
static func _listeners(population: Population, n: Neighbor, day: int, count: int, rng: RandomNumberGenerator) -> Array:
	var candidates: Array = []
	var seen := {}
	for t in population.ties.of(n):
		for member_id in t["miembros"]:
			var other := population.by_id(int(member_id))
			if other == null or other == n or seen.has(other.id) or other.last_visit_day == day:
				continue
			seen[other.id] = true
			candidates.append([other, t["tipo"]])
	for i in range(candidates.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = tmp
	return candidates.slice(0, count)
