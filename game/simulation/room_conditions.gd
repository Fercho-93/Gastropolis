class_name RoomConditions
extends RefCounted
## Índices de sala para el juego. La intensidad del sonido y la sensación
## térmica usan escalas de 0 a 100 y no representan unidades físicas.

signal music_changed(on: bool)
signal fire_changed(on: bool)

var sim: RestaurantSim
var cfg: Dictionary
var manager_effort := 1.0
var volume := 1:
	set(level):
		volume = clampi(level, 0, 2)
		music_changed.emit(volume > 0)
var fire := false:
	set(on):
		fire = on
		fire_changed.emit(on)
var _residual := {}
var _elapsed := 0.0
var _live := {}
var _geometry := {}
var _paths := {}
const COOKING := ["fogon", "fogon_4", "fogoncillo_bar", "plancha", "horno", "freidora"]
const WASHING := ["lavavajillas", "lavavajillas_capota", "lavavasos"]


func _init(restaurant: RestaurantSim, settings: Dictionary) -> void:
	sim = restaurant
	cfg = settings


func invalidate() -> void:
	_live.clear()
	_geometry.clear()
	_paths.clear()
	manager_effort = 1.0


func serialize() -> Dictionary:
	return { "volumen": volume, "chimenea": fire, "calor": _residual.duplicate(), "intervalo": _elapsed }


func restore(state: Dictionary) -> void:
	volume = clampi(int(state.get("volumen", 1)), 0, 2)
	fire = state.get("chimenea", false)
	_residual = state.get("calor", {}).duplicate()
	_elapsed = state.get("intervalo", 0.0)
	invalidate()


func extra_thirst(heat: float) -> float:
	return heat * float(cfg.get("sed_calor", 0))


func effort(heat: float) -> float:
	return 1.0 + heat * float(cfg.get("fatiga_calor", 0))


func heat_at(cell: Vector2i) -> float:
	if _live.is_empty() or not _live.caliente:
		return 0.0
	return _hot(sense(_live, cell).y)


func _hot(temperature: float) -> float:
	return maxf(0.0, inverse_lerp(cfg.umbral_calor, 100.0, temperature))


func _geometry_for_layout() -> Dictionary:
	if not _geometry.is_empty():
		return _geometry
	var layout := sim.layout
	var geo := { "fuentes": [], "campanas": [], "sombra": [], "biombos": {}, "instalado": {}, "patio": false }
	for f in layout.furniture:
		geo.instalado[f.tipo] = true
		match f.tipo:
			"sombrilla": geo.sombra.append(f.celda)
			"biombo":
				for c in layout.footprint(f.tipo, f.celda, f.rot).solid:
					geo.biombos[c] = true
			"campana": geo.campanas.append(f.celda)
			_:
				if cfg.get("fuentes", {}).has(f.tipo):
					geo.fuentes.append(f)
	if LotPlan.is_lot(layout):
		var rail := 0
		var edges := LotPlan.perimeter(layout)
		for edge in edges:
			if layout.walls.get(edge, {}).get("barandilla", false):
				rail += 1
		geo.patio = rail > edges.size() / 2
	_geometry = geo
	return geo


func has_piece(id: String) -> bool:
	return _geometry_for_layout().instalado.has(id)


## A la hora del silencio la música se suma al bullicio mientras hay público.
func music_noise() -> float:
	if volume == 0 or cfg.is_empty() or not has_piece("gramola"):
		return 0.0
	return float(cfg.volumen[volume]) * float(cfg.musica_vecinos)


func _burners(active: Dictionary, key: int, home: Vector2i, tickets: Array) -> void:
	for ticket in tickets:
		if not ticket.has("receta"):
			continue
		var step := RecipeSteps.ticket_heat(ticket, key == ManagerCooking.KEY)
		if ticket.get("listo", false):
			step = { "sitio": "fuego" }
		if not step.is_empty():
			active[sim.kitchen.appliance(step.sitio, key, home).celda] = true


func _sources(full: bool, geo: Dictionary) -> Dictionary:
	var sources := {}
	var active := {}
	var extracting := {}
	if not full:
		for c in sim.cooks():
			_burners(active, c.id, c.home, c.tickets)
		if not sim.manager.tickets.is_empty():
			_burners(active, ManagerCooking.KEY, sim.manager_cook_cell(), sim.manager.tickets)
	for f in geo.fuentes:
		var cell: Vector2i = f.celda
		var level: Array = cfg.fuentes[f.tipo]
		var amount := Vector2(level[0], level[1])
		if f.tipo in COOKING:
			if not full and not active.has(cell):
				continue
			for hood: Vector2i in geo.campanas:
				if hood.distance_squared_to(cell) <= 1 and (hood == cell or not sim.layout.astar.wall_near(hood, cell)):
					amount.y *= cfg.extraccion
					extracting[hood] = true
					break
		elif f.tipo in WASHING and not full and not sim.dishware.busy(f.uid):
			continue
		elif f.tipo == "chimenea" and not fire:
			continue
		elif f.tipo == "gramola":
			amount *= float(cfg.volumen[volume])
		if amount != Vector2.ZERO:
			sources[cell] = sources.get(cell, Vector2.ZERO) + amount
	for hood in extracting:
		sources[hood] = sources.get(hood, Vector2.ZERO) + Vector2(cfg.fuentes.campana[0], 0)
	return sources


func _voices(sources: Dictionary, cell: Vector2i, count: float) -> void:
	sources[cell] = sources.get(cell, Vector2.ZERO) + Vector2(count * float(cfg.voces), 0)


## El plano lleno no adelanta el reloj ni recalienta los fogones del turno.
func frame(full := false, elapsed := 0.0) -> Dictionary:
	if cfg.is_empty():
		return {}
	var geo := _geometry_for_layout()
	var sources := _sources(full, geo)
	if full:
		for table in sim.layout.tables:
			_voices(sources, table.cell, table.capacity())
		for seat in sim.layout.counter_seats():
			_voices(sources, seat, 1)
	else:
		for g in sim.groups:
			if g.at_table():
				var voices := 1.8 if g.has_trait("ruidoso") else 1.0
				if g.table.counter:
					for seat in g.table.seats:
						_voices(sources, seat, voices)
				else:
					_voices(sources, g.table.cell, g.size * voices)
		# Disipación exponencial, independiente de la velocidad de juego.
		var blend := 1.0 - exp(-elapsed / float(cfg.inercia_minutos))
		for cell in _residual:
			if not sources.has(cell):
				sources[cell] = Vector2.ZERO
		for cell in sources:
			var amount: Vector2 = sources[cell]
			amount.y = lerpf(_residual.get(cell, 0.0), amount.y, blend)
			if elapsed > 0.0:
				if amount.y < 0.01:
					_residual.erase(cell)
				else:
					_residual[cell] = amount.y
			sources[cell] = amount
	var outside := float(cfg.exterior_mes[Calendar.month(sim.day()) - 1])
	var sun := maxf(0.0, sin(PI * (float(sim.hour()) - 7.0) / 13.0)) * float(cfg.sol)
	var warm := outside + sun > float(cfg.umbral_calor)
	for value: Vector2 in sources.values():
		if value.y > 1.0:
			warm = true
	return { "fuentes": sources, "exterior": outside, "sol": sun, "caliente": warm, "lecturas": {} }


## Se guarda el recorrido de cada par mientras no cambie el plano.
func _attenuation(cell: Vector2i, source: Vector2i) -> Vector2:
	if cell == source:
		return Vector2.ONE
	var key := Vector4i(cell.x, cell.y, source.x, source.y)
	if _paths.has(key):
		return _paths[key]
	var delta := (source - cell).abs()
	var steps := maxi(delta.x, delta.y)
	var gain := Vector2.ONE / (1.0 + 0.28 * cell.distance_squared_to(source))
	var previous := cell
	for i in range(1, steps + 1):
		var next := Vector2i(Vector2(cell).lerp(Vector2(source), float(i) / steps).round())
		if sim.layout.astar.wall_near(previous, next) and not sim.layout.walls.get(previous + next, {}).get("barandilla", false):
			gain *= float(cfg.atenuacion_muro)
		if _geometry.biombos.has(next):
			gain.x *= cfg.atenuacion_biombo
		previous = next
	_paths[key] = gain
	return gain


func sense(snapshot: Dictionary, cell: Vector2i) -> Vector2:
	if snapshot.is_empty():
		return Vector2(0, 50)
	if snapshot.lecturas.has(cell):
		return snapshot.lecturas[cell]
	var geo := _geometry_for_layout()
	var value := Vector2(0, 50)
	var room := sim.layout.room_at(cell)
	if room.get("tipo", "") == "terraza" or (room.is_empty() and geo.patio):
		var solar: float = snapshot.sol
		for shade: Vector2i in geo.sombra:
			if cell.distance_to(shade) <= float(cfg.radio_sombra) and sim.layout.room_at(shade) == room:
				solar *= cfg.sombra
				break
		value.y = snapshot.exterior + solar
	var radius := int(cfg.radio)
	for source in snapshot.fuentes:
		if cell.distance_squared_to(source) <= radius * radius:
			value += snapshot.fuentes[source] * _attenuation(cell, source)
	value = value.clampf(0.0, 100.0)
	snapshot.lecturas[cell] = value
	return value


func warnings(value: Vector2) -> String:
	var issues := PackedStringArray()
	if value.x > float(cfg.get("umbral_ruido", 50)):
		issues.append("ruido")
	if value.y > float(cfg.get("umbral_calor", 68)):
		issues.append("calor")
	if value.y < float(cfg.get("umbral_frio", 32)):
		issues.append("frío")
	return " y ".join(issues)


func places() -> Dictionary:
	var result := {}
	for t in sim.layout.tables:
		result["Mesa %d" % (t.id + 1)] = t.cell
	var n := 0
	for c in sim.layout.counter_seats():
		n += 1
		result["Barra %d" % n] = c
	return result


func update(dt: float) -> void:
	if cfg.is_empty():
		return
	_elapsed += dt
	if _elapsed < float(cfg.intervalo):
		return
	var elapsed := _elapsed
	_elapsed = 0.0
	_live = frame(false, elapsed)
	manager_effort = effort(heat_at(sim.manager.mover.last_cell))
	var log: Dictionary = sim.day_stats.servicio
	for g in sim.groups:
		if not g.at_table():
			g.heat_stress = 0.0
			continue
		var seats: Array = g.table.seats if g.table.counter else [g.table.cell]
		if seats.is_empty():
			continue
		var weight := elapsed * g.size / seats.size()
		g.heat_stress = 0.0
		for cell in seats:
			var v := sense(_live, cell)
			var noise := maxf(0.0, inverse_lerp(cfg.umbral_ruido, 100.0, v.x))
			var cold := maxf(0.0, inverse_lerp(cfg.umbral_frio, 0.0, v.y))
			var hot := _hot(v.y)
			g.heat_stress += hot / seats.size()
			g.exposure_time += weight
			g.exposure_loss += weight * (noise * cfg.penalizacion_ruido + (hot + cold) * cfg.penalizacion_termica)
			log.minutos += weight
			if noise > 0.0:
				log.ruido += weight
			if hot + cold > 0.0:
				log.temperatura += weight
