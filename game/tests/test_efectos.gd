extends RefCounted
## Pruebas de los efectos visuales: las recetas de data/efectos.json, cuándo se lanza cada
## efecto y cuántos (FxMix), cómo se fabrican (FxLibrary) y que el escenario (FxStage) los
## lanza con los sucesos de la simulación y respeta los límites.
## `t` es el ejecutor (run_tests.gd): t.check(...), t.load_data(...), t.root.


static func run(t) -> void:
	_recipes(t)
	_mix_rules(t)
	_library(t)
	_stage(t)
	_cake_event(t)


static func _cfg() -> Dictionary:
	return FxLibrary.config()


## Las recetas son coherentes y cada suceso de la simulación con efecto tiene el suyo.
static func _recipes(t) -> void:
	var cfg := _cfg()
	t.check(FxMix.validate(cfg).is_empty(), "efectos.json es coherente (%s)" % str(FxMix.validate(cfg)))
	for kind in ["plato_listo", "plato_quemado", "plato_caido", "cobro", "tarta"]:
		t.check(not FxMix.effects_for(cfg, kind).is_empty(), "hay efecto para «%s»" % kind)
	t.check(FxMix.effects_for(cfg, "plato_caido").size() >= 2, "un plato caído suelta migas y polvo")
	t.check(FxMix.effects_for(cfg, "inventado").is_empty(), "un suceso sin efecto no lanza nada")
	t.check(FxMix.continuous(cfg, "cocinando") == ["vapor_olla"], "las ollas echan vapor mientras se cocina")
	# Un error en una receta se detecta.
	var bad := { "efectos": { "roto": { "evento": "x", "cantidad": 0, "vida_s": 1.0, "tamano": [0.5, 0.1], "velocidad": [0, 1], "color_inicio": "zzz", "color_fin": "ffffff00", "forma": "cuadrada" } } }
	var errors := FxMix.validate(bad)
	t.check(errors.size() >= 4, "se detectan recetas mal escritas (%d errores)" % errors.size())
	t.check(not FxMix.validate({}).is_empty(), "sin efectos es un error")


## Calidad, velocidad, pausas y límite.
static func _mix_rules(t) -> void:
	var cfg := _cfg()
	var steam: Dictionary = cfg["efectos"]["vapor"]
	t.check(FxMix.amount(steam, cfg, "todos") == int(steam["cantidad"]), "con «todos» salen todas las partículas")
	var few := FxMix.amount(steam, cfg, "pocos")
	t.check(few >= 2 and few < int(steam["cantidad"]), "con «pocos» salen menos (%d)" % few)
	t.check(FxMix.amount(steam, cfg, "ninguno") == 0, "con «ninguno» no sale nada")
	t.check(FxMix.next_quality("todos") == "pocos" and FxMix.next_quality("pocos") == "ninguno" and FxMix.next_quality("ninguno") == "todos", "el ajuste da la vuelta")
	t.check(FxMix.can_spawn("vapor", 10.0, 1, {}, 0, cfg, "todos"), "el vapor sale")
	t.check(not FxMix.can_spawn("vapor", 10.0, 1, {}, 0, cfg, "ninguno"), "no con «ninguno»")
	t.check(not FxMix.can_spawn("vapor", 10.0, 8, {}, 0, cfg, "todos"), "a x8 no hay efectos de servicio")
	t.check(not FxMix.can_spawn("vapor", 10.0, 16, {}, 0, cfg, "todos"), "ni a x16")
	t.check(FxMix.can_spawn("vapor", 10.0, 4, {}, 0, cfg, "todos"), "a x4 sí")
	t.check(not FxMix.can_spawn("vapor", 10.1, 1, { "vapor": 10.0 }, 0, cfg, "todos"), "dos iguales seguidos no")
	t.check(FxMix.can_spawn("vapor", 11.0, 1, { "vapor": 10.0 }, 0, cfg, "todos"), "pasada la pausa, sí")
	t.check(not FxMix.can_spawn("vapor", 10.0, 1, {}, int(cfg["maximo_a_la_vez"]), cfg, "todos"), "con el límite de efectos vivos no sale otro")
	t.check(not FxMix.can_spawn("no_existe", 10.0, 1, {}, 0, cfg, "todos"), "un efecto desconocido no sale")
	t.check(FxMix.continuous_on(cfg, "todos", 1, true), "el vapor de la olla sale cocinando")
	t.check(not FxMix.continuous_on(cfg, "todos", 1, false), "y no sin cocinar")
	t.check(not FxMix.continuous_on(cfg, "todos", 0, true), "con el tiempo parado se queda quieto")
	t.check(not FxMix.continuous_on(cfg, "todos", 16, true), "a x16 se apaga")
	t.check(not FxMix.continuous_on(cfg, "ninguno", 1, true), "con «ninguno» tampoco")


## Cada receta fabrica unas partículas con lo que dice el JSON.
static func _library(t) -> void:
	var cfg := _cfg()
	for id in cfg["efectos"]:
		var r: Dictionary = cfg["efectos"][id]
		var p := FxLibrary.make(id, int(r["cantidad"]))
		t.check(p.amount == int(r["cantidad"]) and is_equal_approx(p.lifetime, float(r["vida_s"])), "%s: cantidad y vida" % id)
		t.check(p.one_shot == not r.get("continuo", false), "%s: los de un disparo y los continuos" % id)
		t.check(p.mesh != null and p.mesh.material != null and p.color_ramp != null, "%s: tiene malla, material y color" % id)
		t.check(not p.emitting, "%s: nace apagado hasta que se coloca" % id)
		t.check(p.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s: no echa sombra" % id)
		t.check(r.has("colores") == (p.color_initial_ramp != null), "%s: colores al azar solo si los pide" % id)
		p.free()
	var smoke := FxLibrary.make("humo_negro", 16)
	t.check(smoke.gravity.y > 0.0, "el humo sube")
	var crumbs := FxLibrary.make("migas", 12)
	t.check(crumbs.gravity.y < 0.0, "las migas caen")
	var soft := FxLibrary.make("vapor", 10)
	var hard := FxLibrary.make("confeti", 28)
	t.check(soft.mesh.material.albedo_texture != null and hard.mesh.material.albedo_texture == null, "las nubes son suaves y el confeti, duro")
	t.check(FxLibrary.make("vapor", 4).mesh == soft.mesh, "las mallas se comparten entre efectos iguales")
	t.check(FxLibrary._mesh("suave", "suma").material.blend_mode == BaseMaterial3D.BLEND_MODE_ADD, "la mezcla «suma» da brillo")
	t.check(FxLibrary._mesh("suave", "mezcla").material.blend_mode == BaseMaterial3D.BLEND_MODE_MIX, "y la normal, mezcla")
	var unknown := FxLibrary.make("no_existe", 5)
	t.check(unknown != null and unknown.mesh == null, "una receta desconocida da un emisor vacío y no rompe")
	for p in [smoke, crumbs, soft, hard, unknown]:
		p.free()


## El escenario lanza el efecto del suceso donde ocurre, y respeta calidad y límite.
static func _stage(t) -> void:
	var previous := FxSettings._quality
	FxSettings._quality = "todos"
	var sim := RestaurantSim.new(t.load_data("universitario"), 11 * 60, 5)
	var stage := FxStage.new()
	t.root.add_child(stage)
	stage.setup(sim)
	t.check(stage.active_count() == 0, "al empezar no hay efectos")
	sim.service_event.emit("plato_quemado", Vector2i(3, 4))
	t.check(stage.active_count() == 1, "un plato quemado echa humo")
	var smoke := stage.get_child(0) as CPUParticles3D
	t.check(smoke.name == "humo_negro" and smoke.emitting, "el humo está saliendo")
	t.check(is_equal_approx(smoke.position.x, 3.0) and is_equal_approx(smoke.position.z, 4.0), "en la casilla donde se quema")
	t.check(smoke.position.y > 0.5, "por encima de los fogones")
	sim.service_event.emit("plato_quemado", Vector2i(3, 4))
	t.check(stage.active_count() == 1, "otro seguido no se apila")
	sim.service_event.emit("plato_caido", Vector2i(5, 5))
	t.check(stage.active_count() == 3, "un plato caído suelta migas y polvo (%d)" % stage.active_count())
	sim.service_event.emit("llegada", Vector2i(0, 0))
	t.check(stage.active_count() == 3, "una llegada no tiene efecto")
	# Con el límite bajo, no salen más.
	stage.cfg = stage.cfg.duplicate(true)
	stage.cfg["maximo_a_la_vez"] = 3
	sim.service_event.emit("tarta", Vector2i(5, 5))
	t.check(stage.active_count() == 3, "con el límite lleno no sale confeti")
	stage.cfg["maximo_a_la_vez"] = 20
	sim.service_event.emit("tarta", Vector2i(5, 5))
	t.check(stage.active_count() == 4, "con sitio, sale el confeti")
	# Sin efectos.
	FxSettings._quality = "ninguno"
	sim.service_event.emit("cobro", Vector2i(2, 2))
	t.check(stage.active_count() == 4, "con «ninguno» el cobro no hace chispas")
	# Vapor de las ollas: un cocinero cocinando lo enciende y al dejar de cocinar se apaga.
	FxSettings._quality = "todos"
	var cook := sim.cooks()[0]
	cook.mover = Mover.new(cook.home)
	cook.tickets = [{ "grupo": null, "receta": "tortilla_patatas", "tiempo": 6.0, "total": 10.0 }]
	cook.kitchen_step = sim.kitchen.step_for(cook.tickets[0], "tortilla_patatas", 0.4, cook.id, cook.home, {})
	stage._update_steam()
	var steam: CPUParticles3D = stage._steam.get("s%d|vapor_olla" % cook.id)
	t.check(stage._steam.has("s%d|chisporroteo" % cook.id), "y friendo, el aceite chisporrotea")
	t.check(steam != null and steam.emitting and not steam.one_shot, "el cocinero cocinando echa vapor")
	var tickets := cook.tickets.duplicate()
	cook.tickets.clear()
	stage._update_steam()
	t.check(not steam.emitting, "y deja de echarlo al acabar")
	cook.tickets.assign(tickets)
	FxSettings._quality = "ninguno"
	stage._update_steam()
	t.check(not stage._steam.has("s%d|vapor_olla" % cook.id), "con «ninguno» no hay vapor aunque cocine")
	sim.fire(cook)
	stage._update_steam()
	t.check(stage._steam.is_empty(), "si despiden al cocinero, su vapor desaparece")
	FxSettings._quality = previous
	t.root.remove_child(stage)
	stage.free()


## La tarta de cumpleaños avisa para el confeti.
static func _cake_event(t) -> void:
	var sim := RestaurantSim.new(t.load_data("universitario"), 11 * 60, 5)
	var g := DebugActions.spawn_group(sim, 4, "cumple")
	# Aquí se comprueba el confeti de una invitación aceptada. El rechazo
	# cuando la tarta es incompatible se comprueba en test_dietas.
	for person in g.people:
		person.diet = ""
	t.check(sim.customers.orders.can_invite(g, true), "Todos pueden probar la tarta del cumpleaños")
	var seen: Array = []
	sim.service_event.connect(func(kind: String, cell: Vector2i): seen.append([kind, cell]))
	Conversation.choose({ "entity": g, "member": 0 }, "tarta", sim)
	t.check(seen.size() == 1 and seen[0][0] == "tarta", "dar la tarta avisa a lo visual (%s)" % str(seen))
	var event := DebugActions.fx_event(sim, "plato_quemado")
	t.check(event.contains("plato_quemado") and seen.back()[0] == "plato_quemado", "el menú de pruebas lanza sucesos")
	t.check(seen.back()[1] == sim.manager_cook_cell(), "los de cocina, en el fogón")
