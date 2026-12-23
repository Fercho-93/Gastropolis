class_name Population
extends RefCounted
## Los vecinos del barrio donde está el restaurante. Se generan al empezar la partida y
## persisten: son siempre los mismos, con sus gustos y su memoria. Cada grupo que llega
## al restaurante está formado por vecinos de verdad.

const FIRST_NAMES := ["Carmen", "Javier", "Lucía", "Manuel", "Elena", "Pablo", "Rosa", "Andrés",
	"Marta", "Diego", "Isabel", "Sergio", "Nuria", "Raúl", "Pilar", "Óscar", "Laura", "Hugo",
	"Alba", "Iván", "Teresa", "Rubén", "Sara", "Álvaro", "Inés", "Mario", "Clara", "Jorge",
	"Paula", "Adrián", "Noelia", "Víctor", "Irene", "Daniel", "Lola", "Gonzalo", "Marina",
	"Tomás", "Beatriz", "Fernando", "Silvia", "Alberto", "Julia", "Ramón", "Celia", "Luis",
	"Ana", "Carlos", "Eva", "Miguel", "Rocío", "Marcos", "Sofía", "Héctor", "Lidia", "Pedro"]
const LAST_NAMES := ["García", "López", "Martín", "Sánchez", "Pérez", "Gómez", "Ruiz", "Díaz",
	"Moreno", "Muñoz", "Álvarez", "Romero", "Navarro", "Torres", "Domínguez", "Vázquez",
	"Ramos", "Gil", "Serrano", "Blanco", "Molina", "Ortega", "Delgado", "Castro", "Rubio"]
## Mínimo de días entre dos visitas de un mismo vecino.
const MIN_DAYS_BETWEEN_VISITS := 2

var barrio: Dictionary
var neighbors: Array[Neighbor] = []
## perfil_id -> diccionario del perfil.
var profiles: Dictionary
var traits: Dictionary
## Vida del barrio (vida_barrio.json): vínculos, cómo se forman los grupos, boca a boca, calle.
var social: Dictionary = {}
var diets: DietaryMenu
## Parejas, familias, pandillas y compañeros de trabajo.
var ties := SocialTies.new()


## barrio: de barrios.json. profiles/traits: id -> diccionario. social: vida_barrio.json.
func _init(barrio_data: Dictionary, profile_data: Dictionary, trait_data: Dictionary, rng: RandomNumberGenerator, social_data: Dictionary = {}, dietary_menu: DietaryMenu = null) -> void:
	barrio = barrio_data
	profiles = profile_data
	traits = trait_data
	social = social_data
	diets = dietary_menu
	for i in int(barrio["vecinos"]):
		neighbors.append(_make_neighbor(i, rng))
	# Los vínculos salen de su propio generador (derivado de la semilla) para no alterar el
	# resto de la partida.
	var tie_rng := RandomNumberGenerator.new()
	tie_rng.seed = hash([rng.seed, "vinculos"])
	ties.generate(neighbors, social.get("vinculos", {}), tie_rng)


## Rehace los vínculos de unos vecinos que no los tenían (partidas guardadas antes de que
## existieran). Siempre igual para el mismo barrio y los mismos vecinos.
func regenerate_ties() -> void:
	var tie_rng := RandomNumberGenerator.new()
	tie_rng.seed = hash([barrio.get("id", ""), neighbors.size(), "vinculos"])
	ties.generate(neighbors, social.get("vinculos", {}), tie_rng)


func _make_neighbor(index: int, rng: RandomNumberGenerator, profile_weights: Dictionary = {}) -> Neighbor:
	var n := Neighbor.new()
	n.id = index
	n.nombre = "%s %s" % [FIRST_NAMES[rng.randi() % FIRST_NAMES.size()], LAST_NAMES[rng.randi() % LAST_NAMES.size()]]
	n.profile = profiles[_weighted_pick(barrio["poblacion"] if profile_weights.is_empty() else profile_weights, rng)]
	for trait_id in n.profile["rasgos"]:
		if rng.randf() < float(n.profile["rasgos"][trait_id]) and n.traits.size() < 2:
			n.traits.append(traits[trait_id])
	var b: Array = n.profile["presupuesto"]
	n.budget = rng.randf_range(float(b[0]), float(b[1]))
	var likes: Array = n.profile["gustos"].duplicate()
	while n.favorites.size() < 2 and not likes.is_empty():
		n.favorites.append(likes.pop_at(rng.randi() % likes.size()))
	if diets != null:
		diets.assign(n, float(hash([rng.seed, index, n.nombre, "dieta"]) & 0x7fffffff) / 2147483648.0)
	return n


func by_id(id: int) -> Neighbor:
	if id >= 0 and id < neighbors.size() and neighbors[id].id == id:
		return neighbors[id]
	for n in neighbors:
		if n.id == id:
			return n
	return null


## Forma un grupo de vecinos que quiere venir hoy: [cabeza, acompañantes...]. Quien no
## soporta el sitio o vino hace muy poco no viene; quien está contento, viene más.
## accept: perfil -> probabilidad de que alguien de ese perfil venga aquí y no a un rival
## (solo para quien encabeza el grupo; vacío = todos por igual).
## Con `hour` (0-23), quien sale depende de la rutina de su perfil y suele venir con sus
## vínculos (ver form_group); sin ella, cualquiera a cualquier hora y con cualquiera.
## Solo devuelve adultos (vecinos): los niños de las familias, en form_group.
func pick_group(size: int, day: int, rng: RandomNumberGenerator, accept: Dictionary = {}, hour: int = -1) -> Array[Neighbor]:
	var group: Array[Neighbor] = []
	if hour >= 0:
		for p in form_group(size, day, hour, rng, accept)["personas"]:
			if p != null:
				group.append(p)
		return group
	var head := _pick_head(day, rng, accept, {})
	if head != null:
		group.append(head)
		_fill(group, size, day, rng)
	return group


## El grupo que sale ahora hacia el restaurante:
##   personas: [Neighbor, ...] y null por cada niño (el niño de la familia va al final);
##   vinculo: id del vínculo con el que vienen (pareja, familia...) o -1;
##   nino: nombre del niño que viene con su familia o "".
## Quien encabeza el grupo sale según la rutina de su perfil a esta hora; luego, casi
## siempre, viene con alguno de sus vínculos (el que pega con el momento). Si no, se forma
## como siempre: acompañantes al azar, casi siempre del mismo perfil.
func form_group(size: int, day: int, hour: int, rng: RandomNumberGenerator, accept: Dictionary = {}) -> Dictionary:
	var out := { "personas": [], "vinculo": -1, "nino": "" }
	var willing := Routines.willingness(barrio["poblacion"].keys(), profiles, day, hour)
	var head := _pick_head(day, rng, accept, willing)
	if head == null:
		return out
	var people: Array = [head]
	var rules: Dictionary = social.get("formar_grupo", {})
	if size >= 2 and not head.ties.is_empty() and rng.randf() < float(rules.get("con_vinculo", 0.8)):
		var t := ties.choose_for(head, day, hour, rules.get("momento", {}), rng, size)
		if not t.is_empty():
			var companions := _available_in(t, head, day, rng)
			if t["tipo"] in ["pareja", "familia"]:
				people.append_array(companions)
			else:
				var adults: Array[Neighbor] = [head]
				for c in companions:
					if adults.size() >= size:
						break
					adults.append(c)
				# Si de la pandilla no pueden todos, alguno se trae a otro amigo.
				if adults.size() > 1:
					_fill(adults, size, day, rng)
				people.assign(adults)
			var kids: Array = t.get("hijos", [])
			if t["tipo"] == "familia" and not kids.is_empty() and rng.randf() < float(rules.get("familia_con_ninos", 0.85)):
				people.append(null)
				out["nino"] = kids[0]
			if people.size() > 1:
				out["vinculo"] = int(t["id"])
	if out["vinculo"] < 0:
		var adults: Array[Neighbor] = [head]
		_fill(adults, size, day, rng)
		people.assign(adults)
	for p in people:
		if p != null:
			p.hurry = Routines.hurry(p.profile, day, hour)
	out["personas"] = people
	return out


## Quien encabeza un grupo: un vecino al azar que no haya venido hace poco, que no prefiera
## a un rival (accept), que a esta hora tenga ganas de salir (willing: perfil -> 0-1; vacío =
## siempre) y al que le guste el sitio. null si no sale nadie.
func _pick_head(day: int, rng: RandomNumberGenerator, accept: Dictionary, willing: Dictionary) -> Neighbor:
	for attempt in 40:
		var n: Neighbor = neighbors[rng.randi() % neighbors.size()]
		if n.went_recently(day, MIN_DAYS_BETWEEN_VISITS):
			continue
		if rng.randf() > float(accept.get(n.profile["id"], 1.0)):
			continue
		if not willing.is_empty() and rng.randf() > float(willing.get(n.profile["id"], 1.0)):
			continue
		# Cuanto mejor opinión tiene del sitio, más probable es que quiera venir.
		if rng.randf() > lerpf(0.05, 1.0, n.opinion):
			continue
		return n
	return null


## Completa el grupo hasta `size` con vecinos al azar (como antes de haber vínculos).
func _fill(group: Array[Neighbor], size: int, day: int, rng: RandomNumberGenerator) -> void:
	for attempt in 40:
		if group.size() >= size:
			break
		var n: Neighbor = neighbors[rng.randi() % neighbors.size()]
		if group.has(n) or n.went_recently(day, MIN_DAYS_BETWEEN_VISITS):
			continue
		if rng.randf() > lerpf(0.05, 1.0, n.opinion):
			continue
		# Los acompañantes suelen ser del mismo perfil que quien les invita.
		if n.profile["id"] != group[0].profile["id"] and rng.randf() < 0.7:
			continue
		group.append(n)


## Miembros de un vínculo que pueden acompañar hoy a `head` (en orden al azar): no han
## venido hace poco y no odian el sitio (a quien no le gusta, le cuesta más dejarse llevar).
func _available_in(t: Dictionary, head: Neighbor, day: int, rng: RandomNumberGenerator) -> Array[Neighbor]:
	var out: Array[Neighbor] = []
	for member_id in t["miembros"]:
		var n := by_id(int(member_id))
		if n == null or n == head or n.went_recently(day, MIN_DAYS_BETWEEN_VISITS):
			continue
		if rng.randf() > lerpf(0.6, 1.0, n.opinion):
			continue
		out.append(n)
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp := out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


## Perfiles de la gente de fuera del barrio que pasa por aquí (perfil -> peso).
func visitor_profiles() -> Dictionary:
	return barrio.get("de_paso", {}).get("perfiles", {})


## Un grupo de gente de fuera (oficinistas que vienen a trabajar, turistas, gente que sale
## de noche...). No son vecinos: no se guardan ni vuelven, pero tienen su perfil y sus rasgos.
## accept: como en pick_group. Con `hour`, el perfil depende de la rutina (turistas en
## verano, oficinistas a mediodía...).
func visitor_group(size: int, rng: RandomNumberGenerator, accept: Dictionary = {}, day: int = -1, hour: int = -1) -> Array[Neighbor]:
	var group: Array[Neighbor] = []
	var weights := visitor_profiles()
	if weights.is_empty():
		return group
	if hour >= 0:
		weights = Routines.mix(weights, profiles, day, hour)
	var head := _make_neighbor(-1, rng, weights)
	if rng.randf() > float(accept.get(head.profile["id"], 1.0)):
		return group
	head.de_paso = true
	group.append(head)
	while group.size() < size:
		# Los acompañantes suelen ser del mismo tipo que quien les trae.
		var w := { head.profile["id"]: 1.0 } if rng.randf() < 0.7 else weights
		var n := _make_neighbor(-1, rng, w)
		n.de_paso = true
		group.append(n)
	if hour >= 0:
		for n in group:
			n.hurry = Routines.hurry(n.profile, day, hour)
	return group


## Opinión media del barrio sobre el restaurante (para el boca a boca).
func average_opinion() -> float:
	var total := 0.0
	for n in neighbors:
		total += n.opinion
	return total / maxf(1.0, float(neighbors.size()))


static func _weighted_pick(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var roll := rng.randf() * total
	for k in weights:
		roll -= float(weights[k])
		if roll <= 0.0:
			return k
	return weights.keys()[-1]
