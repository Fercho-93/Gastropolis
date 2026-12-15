class_name SocialTies
extends RefCounted
## Los vínculos entre vecinos: parejas, familias (con su hijo o hija), pandillas de amigos y
## compañeros de trabajo. Se crean una vez con el barrio y duran toda la partida, para que
## vuelvan las mismas caras juntas y para que el boca a boca corra por esos círculos.
## Parámetros en vida_barrio.json ("vinculos"). Lógica pura.
##
## Cada vínculo: { id, tipo, miembros: [ids de vecino], hijos: [nombres] }.
## Los niños no son vecinos (no deciden ni recuerdan): solo tienen nombre, para que el niño
## de una familia sea siempre el mismo.

const TYPE_NAMES := { "pareja": "Pareja", "familia": "Familia", "amigos": "Amigos", "companeros": "Compañeros de trabajo" }
const CHILD_NAMES := ["Lucas", "Martina", "Leo", "Vega", "Mateo", "Daniela", "Nico", "Valeria", "Bruno",
	"Carla", "Izan", "Olivia", "Gael", "Emma", "Marcos", "Alma", "Pau", "Aitana", "Thiago", "Lara"]

var ties: Array[Dictionary] = []


## Crea los vínculos del barrio. params: vida_barrio.json["vinculos"].
func generate(neighbors: Array[Neighbor], params: Dictionary, rng: RandomNumberGenerator) -> void:
	ties.clear()
	var order: Array[Neighbor] = neighbors.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp := order[i]
		order[i] = order[j]
		order[j] = tmp
	var afines: Dictionary = params.get("afines", {})
	var partnered := {}
	_make_families(order, params.get("familia", {}), partnered, rng)
	_make_couples(order, params.get("pareja", {}), afines, partnered, rng)
	_make_friends(order, params.get("amigos", {}), afines, rng)
	_make_coworkers(order, params.get("companeros", {}), rng)
	link(neighbors)


## Apunta en cada vecino los vínculos a los que pertenece (tras crearlos o cargarlos).
func link(neighbors: Array[Neighbor]) -> void:
	var by_id := {}
	for n in neighbors:
		n.ties.clear()
		by_id[n.id] = n
	for t in ties:
		for member_id in t["miembros"]:
			if by_id.has(member_id):
				by_id[member_id].ties.append(int(t["id"]))


func get_tie(tie_id: int) -> Dictionary:
	return ties[tie_id] if tie_id >= 0 and tie_id < ties.size() else {}


## Vínculos de un vecino.
func of(n: Neighbor) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for tie_id in n.ties:
		out.append(get_tie(tie_id))
	return out


## Con quién sale hoy: uno de sus vínculos, con más peso los que pegan con el momento
## (compañeros a mediodía entre semana, familia el fin de semana...) y con el tamaño de grupo
## que toca (para 4 personas, mejor la pandilla que la pareja; la familia sale entera).
## {} si no tiene.
## moments: tipo -> {momento -> peso}; hour < 0: todos igual.
func choose_for(n: Neighbor, day_index: int, hour: int, moments: Dictionary, rng: RandomNumberGenerator, size: int = 2) -> Dictionary:
	if n.ties.is_empty():
		return {}
	var moment := Routines.moment(day_index, hour) if hour >= 0 else ""
	var weights := {}
	for tie_id in n.ties:
		var t := get_tie(tie_id)
		var w := float(moments.get(t["tipo"], {}).get(moment, 1.0)) if moment != "" else 1.0
		# La familia sale tal cual es; el resto, mejor si su tamaño pega con el del grupo.
		if t["tipo"] != "familia":
			w /= 1.0 + absf(float(natural_size(t, size) - size))
		weights[tie_id] = w
	var total := 0.0
	for k in weights:
		total += weights[k]
	if total <= 0.0:
		return {}
	var roll := rng.randf() * total
	for k in weights:
		roll -= weights[k]
		if roll <= 0.0:
			return get_tie(k)
	return get_tie(weights.keys()[-1])


## Cuántos serían si salen juntos: la pareja, dos; la familia, con su hijo; la pandilla o el
## equipo, los que hagan falta (si son bastantes).
static func natural_size(t: Dictionary, wanted: int) -> int:
	var members := (t["miembros"] as Array).size()
	match t["tipo"]:
		"pareja":
			return 2
		"familia":
			return members + (t["hijos"] as Array).size()
	return mini(members, wanted)


## Cuántos vínculos hay de cada tipo (para el menú de pruebas y las pruebas).
func count_by_type() -> Dictionary:
	var out := {}
	for t in ties:
		out[t["tipo"]] = int(out.get(t["tipo"], 0)) + 1
	return out


func serialize() -> Array:
	return ties.duplicate(true)


func restore(saved: Array, neighbors: Array[Neighbor]) -> void:
	ties.clear()
	for t in saved:
		ties.append((t as Dictionary).duplicate(true))
	link(neighbors)


func _add(tipo: String, members: Array, children: Array = []) -> void:
	ties.append({ "id": ties.size(), "tipo": tipo, "miembros": members, "hijos": children })


## Cada vecino con perfil de familia es madre o padre: con su pareja (si la tiene) y un hijo.
func _make_families(order: Array[Neighbor], p: Dictionary, partnered: Dictionary, rng: RandomNumberGenerator) -> void:
	var family_profiles: Array = p.get("perfiles", ["familia"])
	var parents := order.filter(func(n: Neighbor): return family_profiles.has(n.profile.get("id", "")))
	var i := 0
	while i < parents.size():
		var members := [parents[i].id]
		partnered[parents[i].id] = true
		if i + 1 < parents.size() and rng.randf() < float(p.get("con_pareja", 0.75)):
			members.append(parents[i + 1].id)
			partnered[parents[i + 1].id] = true
			i += 1
		i += 1
		_add("familia", members, [CHILD_NAMES[rng.randi() % CHILD_NAMES.size()]])


## Parejas entre vecinos de perfiles afines que aún no tienen pareja.
func _make_couples(order: Array[Neighbor], p: Dictionary, afines: Dictionary, partnered: Dictionary, rng: RandomNumberGenerator) -> void:
	var share := float(p.get("parte", 0.3))
	for i in order.size():
		var a := order[i]
		if partnered.has(a.id) or rng.randf() >= share:
			continue
		var start := rng.randi() % order.size()
		for k in order.size():
			var b := order[(start + k) % order.size()]
			if b == a or partnered.has(b.id) or not _compatible(a, b, afines):
				continue
			partnered[a.id] = true
			partnered[b.id] = true
			_add("pareja", [a.id, b.id])
			break


## Pandillas de amigos de perfiles afines (cada uno, como mucho, en una).
func _make_friends(order: Array[Neighbor], p: Dictionary, afines: Dictionary, rng: RandomNumberGenerator) -> void:
	var share := float(p.get("parte", 0.5))
	var size_range: Array = p.get("tamano", [3, 5])
	var in_gang := {}
	for a in order:
		if in_gang.has(a.id) or rng.randf() >= share:
			continue
		var wanted := rng.randi_range(int(size_range[0]), int(size_range[1]))
		var members := [a.id]
		var start := rng.randi() % order.size()
		for k in order.size():
			if members.size() >= wanted:
				break
			var b := order[(start + k) % order.size()]
			if b == a or in_gang.has(b.id) or not _compatible(a, b, afines):
				continue
			members.append(b.id)
		if members.size() >= 2:
			for id in members:
				in_gang[id] = true
			_add("amigos", members)


## Compañeros de trabajo: los que trabajan en el mismo sitio (oficina, colegio...) se reparten
## en equipos que salen juntos a comer.
func _make_coworkers(order: Array[Neighbor], p: Dictionary, rng: RandomNumberGenerator) -> void:
	var jobs: Dictionary = p.get("trabajos", {})
	var share := float(p.get("parte", 0.85))
	var size_range: Array = p.get("tamano", [3, 6])
	for job in jobs:
		var workers: Array = []
		for n in order:
			if (jobs[job] as Array).has(n.profile.get("id", "")) and rng.randf() < share:
				workers.append(n.id)
		var i := 0
		while workers.size() - i >= 2:
			var team := mini(rng.randi_range(int(size_range[0]), int(size_range[1])), workers.size() - i)
			# Que no quede nadie solo al final: se une al último equipo.
			if workers.size() - i - team == 1:
				team += 1
			_add("companeros", workers.slice(i, i + team))
			i += team


static func _compatible(a: Neighbor, b: Neighbor, afines: Dictionary) -> bool:
	var pa: String = a.profile.get("id", "")
	var pb: String = b.profile.get("id", "")
	return pa == pb or (afines.get(pa, []) as Array).has(pb)
