class_name FxStage
extends Node3D
## El escenario de los efectos visuales: escucha los sucesos de la simulación (service_event,
## la misma señal que usa el sonido) y lanza el efecto que toca en la casilla donde pasan.
## También enciende el vapor de las ollas mientras los cocineros cocinan. Qué efecto sale y
## cuántos a la vez lo decide FxMix (lógica probada) con data/efectos.json; aquí solo se
## ponen los nodos. La simulación no sabe nada de esto.

var sim: RestaurantSim
var cfg := {}
## Efecto -> cuándo se lanzó por última vez (segundos reales).
var _last := {}
## Efectos de un solo disparo que siguen vivos.
var _active: Array[CPUParticles3D] = []
## Un vapor por cada cocinero (id del empleado -> emisor continuo).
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


## El vapor de las ollas: uno por cocinero que está cocinando, sobre su puesto.
func _update_steam() -> void:
	var ids := FxMix.continuous(cfg, "cocinando")
	if ids.is_empty():
		return
	var quality := FxSettings.quality()
	var speed: int = Game.clock.speed if Game.has_game() else 1
	var seen := {}
	for s in sim.cooks():
		seen[s.id] = true
		var cooking: bool = s.task.get("tipo", "") == "cocinar"
		var on := FxMix.continuous_on(cfg, quality, speed, cooking)
		var p: CPUParticles3D = _steam.get(s.id)
		if p == null and on:
			var recipe: Dictionary = cfg["efectos"][ids[0]]
			p = FxLibrary.make(ids[0], FxMix.amount(recipe, cfg, quality))
			add_child(p)
			_steam[s.id] = p
		if p != null:
			p.position = Vector3(s.mover.pos.x, float(cfg["efectos"][ids[0]].get("altura", 1.0)), s.mover.pos.y)
			p.emitting = on
	# Cocineros que ya no están: su vapor se va con ellos.
	for key in _steam.keys():
		if not seen.has(key):
			_steam[key].queue_free()
			_steam.erase(key)


## Cuántos efectos hay vivos ahora (para el menú de pruebas y las pruebas).
func active_count() -> int:
	var n := _active.size()
	for p in _steam.values():
		if p.emitting:
			n += 1
	return n
