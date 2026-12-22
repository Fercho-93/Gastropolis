class_name FxStage
extends Node3D
## El escenario de los efectos visuales: escucha los sucesos de la simulación (service_event,
## la misma señal que usa el sonido) y lanza el efecto que toca en la casilla donde pasan.
## También enciende los de la cocina (vapor, chisporroteo, llamas...) mientras alguien cocina. Qué efecto sale y
## cuántos a la vez lo decide FxMix (lógica probada) con data/efectos.json; aquí solo se
## ponen los nodos. La simulación no sabe nada de esto.

var sim: RestaurantSim
var cfg := {}
## Efecto -> cuándo se lanzó por última vez (segundos reales).
var _last := {}
## Efectos de un solo disparo que siguen vivos.
var _active: Array[CPUParticles3D] = []
## Los continuos de quien cocina: "quién|efecto" -> emisor.
var _steam := {}


func setup(restaurant_sim: RestaurantSim) -> void:
	sim = restaurant_sim
	cfg = FxLibrary.config()
	sim.service_event.connect(_on_service_event)


func _on_service_event(kind: String, cell: Vector2i) -> void:
	play(kind, Vector3(cell.x, 0.0, cell.y))


## Lanza los efectos de un suceso en una posición del mundo. Devuelve cuántos ha lanzado.
func play(kind: String, at: Vector3) -> int:
	var quality := FxSettings.quality()
	var now := Time.get_ticks_msec() / 1000.0
	var speed: int = Game.clock.speed if Game.has_game() else 1
	var launched := 0
	for id in FxMix.effects_for(cfg, kind):
		if not FxMix.can_spawn(id, now, speed, _last, _active.size(), cfg, quality):
			continue
		var recipe: Dictionary = cfg["efectos"][id]
		var p := FxLibrary.make(id, FxMix.amount(recipe, cfg, quality))
		p.position = at + Vector3(0.0, float(recipe.get("altura", 0.0)), 0.0)
		add_child(p)
		p.finished.connect(func():
			_active.erase(p)
			p.queue_free())
		p.emitting = true
		_active.append(p)
		_last[id] = now
		launched += 1
	return launched


func _process(_delta: float) -> void:
	if sim == null:
		return
	_update_steam()


## Los efectos de quien está cocinando (vapor, chisporroteo, llamas, frío de la nevera...),
## según lo que hace en cada paso de la receta. Con platos del gestor al fuego y él en otra
## cosa, su fogón sigue echando vapor.
func _update_steam() -> void:
	var wanted := {}
	for s in sim.cooks():
		if not s.tickets.is_empty() and s.personal.is_empty():
			_want(wanted, "s%d" % s.id, s.kitchen_step, s.mover)
	var m := sim.manager
	if not m.cooking.is_empty():
		_want(wanted, "m", m.cooking, m.mover)
	elif m.tickets.any(func(t): return not t["listo"]):
		var home := sim.manager_cook_cell()
		var side: Vector2i = sim.kitchen._station_look(home)[0]
		wanted["m|vapor_olla"] = Vector2(home) + Vector2(side) * 0.97
	var quality := FxSettings.quality()
	var speed: int = Game.clock.speed if Game.has_game() else 1
	for key in wanted:
		var id: String = key.get_slice("|", 1)
		var p: CPUParticles3D = _steam.get(key)
		var on := FxMix.continuous_on(cfg, quality, speed, true)
		if p == null and on:
			p = FxLibrary.make(id, FxMix.amount(cfg["efectos"][id], cfg, quality))
			add_child(p)
			_steam[key] = p
		if p != null:
			p.position = Vector3(wanted[key].x, float(cfg["efectos"][id].get("altura", 1.0)), wanted[key].y)
			p.emitting = on
	# Lo que ya no se hace deja de echar humo y, cuando se disipa, se retira.
	for key in _steam.keys():
		if wanted.has(key):
			continue
		var p: CPUParticles3D = _steam[key]
		_steam.erase(key)
		p.emitting = false
		if is_inside_tree():
			get_tree().create_timer(p.lifetime).timeout.connect(p.queue_free)
		else:
			p.queue_free()


## Apunta los efectos de este paso, en la cazuela (a un lado del fogón) o en el mueble.
func _want(wanted: Dictionary, who: String, step: Dictionary, mover: Mover) -> void:
	if step.is_empty() or not mover.arrived() or mover.last_cell != step["celda"]:
		return
	var look := Vector2(step["mira"])
	var right := Vector2(-look.y, look.x)
	var at := Vector2(mover.last_cell) + look * 0.96
	if step["sitio"] == "fuego":
		at += right * (-0.21 if step["actividad"] == "remover" else 0.21)
	elif step["sitio"] in ["nevera", "horno"]:
		at = Vector2(mover.last_cell) + look * 0.5
	for id in cfg.get("cocina", {}).get(step["actividad"], []):
		wanted["%s|%s" % [who, id]] = at


## Cuántos efectos hay vivos ahora (para el menú de pruebas y las pruebas).
func active_count() -> int:
	var n := _active.size()
	for p in _steam.values():
		if p.emitting:
			n += 1
	return n
