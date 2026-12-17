extends RefCounted
## Pruebas del sonido (qué suena y cuándo: AudioMix y la señal service_event) y del medidor
## de rendimiento (PerfSampler).
## `t` es el ejecutor (run_tests.gd): t.check(...), t.load_data(...).


static func run(t) -> void:
	_audio_config(t)
	_music_and_ambience(t)
	_effects_rules(t)
	_service_events(t)
	_perf_sampler(t)


static func _cfg() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/audio.json"))


## Cada sonido de audio.json existe.
static func _audio_config(t) -> void:
	var cfg := _cfg()
	t.check(cfg != null and cfg.has("efectos") and cfg.has("musica") and cfg.has("ambientes"), "audio.json se lee")
	var files: Array[String] = []
	for m in ["planificar", "servicio"]:
		files.append(str(cfg["musica"][m]["archivo"]))
	for a in ["calle", "sala", "cocina"]:
		files.append(str(cfg["ambientes"][a]["archivo"]))
	for e in cfg["efectos"]:
		files.append(str(cfg["efectos"][e]["archivo"]))
	var missing := files.filter(func(f: String): return not ResourceLoader.exists("res://audio/sonidos/%s.ogg" % f))
	t.check(missing.is_empty(), "están todos los sonidos (faltan: %s)" % str(missing))
	for kind in ["llegada", "cobro", "plato_listo", "plato_caido", "plato_quemado", "clic", "colocar", "quitar", "error"]:
		t.check(cfg["efectos"].has(kind), "hay sonido para «%s»" % kind)
	# Los grupos de volumen tienen que existir desde el arranque (default_bus_layout.tres):
	# crearlos con el juego en marcha deja mudo el audio en la web.
	for bus in ["Musica", "Ambiente", "Efectos"]:
		t.check(AudioServer.get_bus_index(bus) != -1, "el bus «%s» existe desde el arranque" % bus)


static func _music_and_ambience(t) -> void:
	var cfg := _cfg()
	var menu := { "en_partida": false, "velocidad": 0 }
	var closed := { "en_partida": true, "velocidad": 1, "abierto": false, "personas": 0, "cocinando": 0 }
	var service := { "en_partida": true, "velocidad": 1, "abierto": true, "personas": 12, "cocinando": 2 }
	var paused := service.duplicate()
	paused["velocidad"] = 0
	t.check(AudioMix.music_mode(menu) == "planificar", "en los menús, música tranquila")
	t.check(AudioMix.music_mode(closed) == "planificar", "con el local cerrado, música de planificar")
	t.check(AudioMix.music_mode(service) == "servicio", "abierto y con gente, música de servicio")
	t.check(AudioMix.music_mode(paused) == "planificar", "con el tiempo parado (construir, menú), la tranquila")
	t.check(AudioMix.music_mode(closed, "servicio") == "servicio", "el menú de pruebas puede forzarla")
	var tm := AudioMix.targets(menu, cfg)
	t.check(tm["planificar"] > 0.0 and tm["servicio"] == 0.0, "solo suena una música")
	t.check(tm["calle"] == 0.0 and tm["sala"] == 0.0 and tm["cocina"] == 0.0, "en los menús no hay ambiente")
	var tc := AudioMix.targets(closed, cfg)
	t.check(tc["calle"] > 0.0 and tc["sala"] == 0.0 and tc["cocina"] == 0.0, "local vacío: solo la calle")
	var ts := AudioMix.targets(service, cfg)
	t.check(ts["servicio"] > 0.0 and ts["planificar"] == 0.0, "en servicio suena la música de servicio")
	t.check(ts["sala"] > 0.0 and ts["cocina"] > 0.0, "con gente y platos al fuego se oyen la sala y la cocina")
	var full := service.duplicate()
	full["personas"] = 60
	t.check(AudioMix.targets(full, cfg)["sala"] > ts["sala"], "más gente, más murmullo")
	t.check(AudioMix.targets(full, cfg)["sala"] <= float(cfg["ambientes"]["sala"]["volumen"]) + 0.001, "sin pasar de su volumen")
	# Fundidos.
	t.check(is_equal_approx(AudioMix.approach(0.0, 1.0, 0.5, 2.0), 0.25), "el fundido sube poco a poco")
	t.check(AudioMix.approach(0.9, 1.0, 1.0, 2.0) == 1.0, "y no se pasa")
	t.check(is_equal_approx(AudioMix.approach(1.0, 0.0, 0.5, 2.0), 0.75), "y baja igual")
	# Con una partida de verdad.
	var sim := RestaurantSim.new(t.load_data(), 11 * 60 + 30, 7)
	var st := AudioMix.state_of(sim, 1)
	t.check(st["en_partida"] and st["personas"] == 0, "al abrir aún no hay nadie dentro")
	DebugActions.spawn_group(sim, 4)
	t.check(AudioMix.state_of(sim, 1)["personas"] == 4, "cuenta la gente que entra")


static func _effects_rules(t) -> void:
	var cfg := _cfg()
	var last := {}
	t.check(AudioMix.can_play("cobro", 10.0, 1, last, cfg), "suena un cobro")
	last["cobro"] = 10.0
	t.check(not AudioMix.can_play("cobro", 10.1, 1, last, cfg), "dos cobros seguidos no se pisan")
	t.check(AudioMix.can_play("cobro", 11.0, 1, last, cfg), "pasada su pausa, vuelve a sonar")
	t.check(not AudioMix.can_play("cobro", 20.0, 8, {}, cfg), "a x8 se callan los efectos del servicio")
	t.check(AudioMix.can_play("clic", 20.0, 16, {}, cfg), "los botones suenan a cualquier velocidad")
	t.check(not AudioMix.can_play("no_existe", 0.0, 1, {}, cfg), "un efecto desconocido no suena")


## La simulación avisa de llegadas, cobros y platos listos (lo que el audio hace sonar).
static func _service_events(t) -> void:
	var sim := RestaurantSim.new(t.load_data(), 11 * 60 + 30, 4)
	var seen := {}
	sim.service_event.connect(func(kind: String, _cell: Vector2i): seen[kind] = int(seen.get(kind, 0)) + 1)
	while sim.minutes < 16 * 60:
		sim.update(0.25)
	for kind in ["llegada", "plato_listo", "cobro"]:
		t.check(int(seen.get(kind, 0)) > 0, "la simulación avisa de «%s» (%s)" % [kind, str(seen)])
	t.check(int(seen.get("cobro", 0)) <= int(seen.get("llegada", 0)), "no se cobra más veces que grupos llegan")


static func _perf_sampler(t) -> void:
	var s := PerfSampler.new(1.0)
	t.check(s.summary().is_empty() and s.summary_lines().is_empty(), "sin muestras no hay resumen")
	s.add(0.25, { "fps": 60, "ms": 16.6, "llamadas": 400, "objetos": 200, "triangulos": 50000 })
	s.add(0.25, { "fps": 30, "ms": 33.3, "llamadas": 600, "objetos": 300, "triangulos": 70000 })
	t.check(not s.done(), "aún no ha acabado de medir")
	s.add(0.5, { "fps": 45, "ms": 22.2, "llamadas": 500, "objetos": 250, "triangulos": 60000 })
	t.check(s.done() and s.count() == 3, "mide el tiempo pedido")
	s.add(0.5, { "fps": 1, "ms": 999, "llamadas": 9999, "objetos": 9999, "triangulos": 9999999 })
	t.check(s.count() == 3, "acabada la medición no suma más")
	var r := s.summary()
	t.check(is_equal_approx(r["fps"]["media"], 45.0), "media de fps")
	t.check(r["fps"]["peor"] == 30.0 and r["fps"]["mejor"] == 60.0, "en fps lo peor es lo más bajo")
	t.check(r["llamadas"]["peor"] == 600.0 and r["llamadas"]["mejor"] == 400.0, "en llamadas lo peor es lo más alto")
	t.check(s.summary_lines().size() == 1 + PerfSampler.FIELDS.size(), "una línea por dato")
	t.check(PerfMeter._thousands(282000) == "282.000" and PerfMeter._thousands(950) == "950", "miles con punto")
