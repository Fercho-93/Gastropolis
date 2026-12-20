extends RefCounted
## Pruebas de la base de la IA (necesidades, momentos, elección por utilidad).
## `t` es el ejecutor (run_tests.gd): t.check(...), t.load_data(...).


static func run(t) -> void:
	_needs(t)
	_moodlets(t)
	_utility(t)


static func _needs(t) -> void:
	var n := Needs.new({ "hambre": 80, "sed": 100 })
	n.decay(10.0, { "hambre": 1.0, "sed": 0.5, "energia": 3.0 })
	t.check(is_equal_approx(n.value("hambre"), 70.0), "la necesidad baja a su ritmo")
	t.check(is_equal_approx(n.value("sed"), 95.0), "cada necesidad a su ritmo")
	t.check(not n.has("energia"), "no aparecen necesidades que no tiene")
	t.check(n.urgency("hambre") > n.urgency("sed"), "la más baja es la más urgente")
	t.check(n.most_urgent() == "hambre", "sabe cuál es la más urgente")
	n.change("hambre", 500.0)
	t.check(n.value("hambre") == 100.0, "no pasa de 100")
	t.check(Needs.restore(n.serialize()).value("sed") == n.value("sed"), "se guarda y se carga")


static func _moodlets(t) -> void:
	var m := Moodlets.new()
	m.add("plato", "Plato buenísimo", 12.0, 0.0, 30.0)
	m.add("ruido", "La mesa de al lado grita", -4.0, 0.0)
	m.add("plato", "Plato buenísimo", 12.0, 5.0, 30.0)
	t.check(m.active(10.0).size() == 2, "el mismo momento no se repite")
	t.check(is_equal_approx(m.total(10.0), 8.0), "los momentos se suman")
	t.check(m.strongest(10.0)["id"] == "plato", "el más fuerte manda")
	t.check(m.strongest(10.0, -1)["id"] == "ruido", "el peor momento")
	t.check(is_equal_approx(m.total(40.0), -4.0), "los momentos caducan")
	m.add("espera", "Esperó mucho", -3.0, 0.0, INF, true)
	m.add("espera", "Esperó mucho", -3.0, 1.0, INF, true)
	t.check(is_equal_approx(m.strongest(2.0, -1)["valor"], -6.0), "los acumulables suman")


static func _utility(t) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var n := Needs.new({ "sed": 10, "social": 90 })
	var drink := UtilityAI.score(n, { "sed": 1.0 })
	var chat := UtilityAI.score(n, { "social": 1.0 })
	t.check(drink > chat, "lo que más aprieta puntúa más")
	var picks := {}
	for i in 200:
		var o := UtilityAI.pick([{ "id": "a", "puntos": 1.0 }, { "id": "b", "puntos": 0.9 }, { "id": "c", "puntos": 0.01 }], rng)
		picks[o["id"]] = picks.get(o["id"], 0) + 1
	t.check(picks.has("a") and picks.has("b"), "se sortea entre las mejores (variedad)")
	t.check(not picks.has("c"), "las opciones malas no salen")
	t.check(UtilityAI.pick([{ "id": "x", "puntos": 0.0 }], rng).is_empty(), "sin puntos no se elige nada")
	var firsts := {}
	for id in 10:
		firsts[snappedf(UtilityAI.first_think(id, 1.0, 0.0), 0.01)] = true
	t.check(firsts.size() >= 8, "cada uno piensa en un momento distinto")
