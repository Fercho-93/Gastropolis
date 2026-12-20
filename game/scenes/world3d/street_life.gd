extends Node3D
## Vida en la calle: gente del barrio que pasa por la acera de fuera. Hay más gente a las
## horas fuertes y en los barrios con más ambiente. Algunos son vecinos de verdad (los que a
## esa hora suelen salir, a veces con su pareja o un amigo): si se paran a mirar el local,
## pueden decidir entrar. Quién pasa y si entra lo decide la simulación (StreetCrowd); aquí
## solo se dibuja.

## Carril de la acera por donde pasan (lejos de la puerta y de la cola).
const LANE_X := -2.85
## Celdas por minuto de juego.
const WALK_SPEED := 2.2
## Probabilidad por minuto de juego de que aparezca alguien, según la hora.
const BASE_RATE := 0.16

var sim: RestaurantSim
## [{bots, people, y, dir, pause_at, pause_left, x, decided}]
var _walkers: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _length := 10.0


func setup(restaurant_sim: RestaurantSim) -> void:
	sim = restaurant_sim
	_length = float(sim.layout.size.y)
	_rng.randomize()


func _process(delta: float) -> void:
	if sim == null:
		return
	var minutes := delta * Game.clock.speed * SimClock.MINUTES_PER_SECOND
	if minutes <= 0.0:
		for w in _walkers:
			for bot in w["bots"]:
				bot.pose = Bot.Pose.DE_PIE
		return
	if _rng.randf() < minutes * BASE_RATE * _busyness():
		_spawn()
	for w in _walkers:
		_step(w, minutes)
	for w in _walkers.filter(func(x: Dictionary): return x["y"] < -2.0 or x["y"] > _length + 1.0):
		for bot in w["bots"]:
			bot.queue_free()
	_walkers = _walkers.filter(func(x: Dictionary): return x["y"] >= -2.0 and x["y"] <= _length + 1.0)


## Cuánta gente hay en la calle ahora (0 de madrugada, más a las horas de comer y cenar).
func _busyness() -> float:
	var h := sim.hour()
	var street := float(sim.barrio.get("ambiente_calle", 1.0))
	if h < 8:
		return 0.1 * street
	var per_hour: Dictionary = sim.demand.groups_per_hour
	return street * (0.6 + 0.25 * float(per_hour.get(h, 0.5)))


func _spawn() -> void:
	if _walkers.size() >= 6:
		return
	# ¿Es un vecino de verdad (o una pareja, o dos amigos)? Si no, alguien de fuera.
	var people: Array[Neighbor] = []
	if sim.street != null:
		people = sim.street.passersby(sim.population, sim.day(), sim.hour())
	var stops := float(sim.population.social.get("calle", {}).get("se_para", 0.4)) if not people.is_empty() else 0.25
	var dir := 1.0 if _rng.randf() < 0.5 else -1.0
	var w := {
		"bots": [],
		"people": people,
		"y": -1.5 if dir > 0.0 else _length + 0.5,
		"dir": dir,
		# Algunos se paran un momento a mirar el restaurante (los vecinos, más).
		"pause_at": _rng.randf_range(2.0, _length - 2.0) if _rng.randf() < stops else -100.0,
		"pause_left": _rng.randf_range(1.0, 2.5),
		"x": LANE_X + _rng.randf_range(-0.12, 0.12),
		"decided": false,
	}
	for i in maxi(1, people.size()):
		var bot := Bot.new()
		bot.setup(Bot.Role.CLIENTE, 5000 + (people[i].id * 7 if i < people.size() else _rng.randi() % 5000))
		add_child(bot)
		w["bots"].append(bot)
	_place(w)
	_walkers.append(w)


## Coloca a los del grupo uno al lado del otro.
func _place(w: Dictionary) -> void:
	var bots: Array = w["bots"]
	for i in bots.size():
		bots[i].position = Vector3(w["x"] + 0.35 * i, 0, w["y"])


func _step(w: Dictionary, minutes: float) -> void:
	var bots: Array = w["bots"]
	if w["pause_at"] > -50.0 and absf(w["y"] - w["pause_at"]) < 0.1 and w["pause_left"] > 0.0:
		# Se ha parado a mirar el local (mira hacia dentro).
		w["pause_left"] -= minutes
		for bot in bots:
			bot.pose = Bot.Pose.DE_PIE
			bot.face_direction(Vector3(1, 0, 0))
		if w["pause_left"] <= 0.0 and not w["decided"]:
			w["decided"] = true
			if not w["people"].is_empty() and sim.consider_entering(w["people"]):
				# Entran: desde ahora son un grupo de clientes como los demás.
				w["y"] = -100.0
		return
	var before: float = w["y"]
	w["y"] += w["dir"] * WALK_SPEED * minutes
	if w["pause_at"] > -50.0 and w["pause_left"] > 0.0 and signf(w["pause_at"] - before) != signf(w["pause_at"] - w["y"]):
		w["y"] = w["pause_at"]
	_place(w)
	for bot in bots:
		bot.pose = Bot.Pose.ANDANDO
		bot.face_direction(Vector3(0, 0, w["dir"]))
