class_name ShiftSection
extends RefCounted
## La oficina y el mostrador consultan el mismo servicio, incluso en un bar sin mesas.

var ui: ComputerScreen
var _peak := false


func _init(screen: ComputerScreen) -> void:
	ui = screen


func build() -> void:
	var sim := Game.sim
	var day := sim.day_stats
	var log: Dictionary = day.servicio
	var row := ui._row()
	var n := int(log.bandejas)
	ui._stat(row, "cloche", ComputerScreen.ACCENT, "Entregas", str(n), "rondas servidas")
	ui._stat(row, "clock", ComputerScreen.WARN, "Espera", _mean(log.espera, n), "hasta recoger")
	ui._stat(row, "pin", ComputerScreen.GOOD, "Trayecto", _mean(log.transporte, n), "hasta el cliente")
	ui._stat(row, "grid", ComputerScreen.ACCENT, "Pasos por ronda", str(roundi(float(log.pasos) / n)) if n else "—",
			"%d previstos" % roundi(float(log.previstos) / n) if n else "según el plano")
	ui._card("Servicio de hoy", "Los tiempos son medias por ronda desde que el pedido está listo.", "chart")
	for line in highlights(day):
		ui._line(line, 22)
	if sim.dishware.blocked():
		ui._line("Hay pedidos esperando a que se lave la vajilla.", 22, ComputerScreen.BAD)
	var missing := sim.customers.orders.diet_summary()
	if missing != "":
		ui._line(missing, 21, ComputerScreen.WARN)
	ui._card_action("Ver carta", "fork_knife", ui._show.bind("carta"))
	_conditions(sim.conditions)
	_routes(log)
	_team(sim)


static func _mean(total: float, n: int) -> String:
	return ("%.1f min" % (total / n)).replace(".", ",") if n else "—"


## El cierre y la lectura en directo se calculan con las mismas entregas.
static func highlights(day: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var log: Dictionary = day.get("servicio", ServiceLog.empty())
	var hour := ServiceLog.busiest(log)
	if hour < 0:
		lines.append("La primera entrega abrirá el registro de tiempos y recorridos.")
	else:
		var peak: Dictionary = log.pico[hour]
		lines.append("Hora punta · %02d–%02d h · %s · %s de espera media" % [
				hour, (hour + 1) % 24, deliveries(peak.n), _mean(peak.espera, peak.n)])
		var key := ServiceLog.slowest(log)
		var dest: Dictionary = log.destinos[key]
		lines.append("Trayecto más lento · %s · %s · %d pasos de media" % [
				key, _mean(dest.tiempo, dest.n), roundi(float(dest.pasos) / dest.n)])
	if log.minutos > 0.0:
		lines.append("Tiempo de los clientes con molestias · %d %% por ruido · %d %% por frío o calor" % [
				roundi(100.0 * log.ruido / log.minutos), roundi(100.0 * log.temperatura / log.minutos)])
	var washing := "Lavado · %d piezas · %.2f €" % [day.get("piezas_lavadas", 0), day.get("coste_lavado", 0.0)]
	if day.get("minutos_sin_vajilla", 0.0) > 0:
		washing += " · %.1f min sin vajilla" % day.minutos_sin_vajilla
	lines.append(washing.replace(".", ","))
	if day.get("faltas_genero", 0) > 0:
		lines.append("Peticiones sin existencias · %d" % day.faltas_genero)
	var lost := PackedStringArray()
	for diet in day.get("sin_opcion", {}):
		lost.append("%s (%d)" % [diet, day.sin_opcion[diet]])
	if not lost.is_empty():
		lines.append("Sin opción de comida · " + ", ".join(lost))
	return lines


static func deliveries(n: int) -> String:
	return "1 entrega" if n == 1 else "%d entregas" % n


func _conditions(env: RoomConditions) -> void:
	ui._card("Ambiente por puesto", "Escala de 0 a 100. Con el local lleno se estiman todas las plazas y máquinas en uso a esta hora.", "sun")
	var row := ui._row()
	for full in [false, true]:
		row.add_child(ui._button("Local lleno" if full else "Ahora", "primario" if _peak == full else "secundario",
				_select.bind(full), Vector2(185, 60)))
	if env.has_piece("gramola"):
		row = ui._row()
		row.add_child(ui._fixed_label("Gramola", 22, ComputerScreen.TEXT, 170))
		for i in 3:
			row.add_child(ui._button(["Apagada", "Suave", "Alta"][i], "primario" if env.volume == i else "secundario",
					_volume.bind(i), Vector2(175, 60)))
	if env.has_piece("chimenea"):
		row = ui._row()
		row.add_child(ui._fixed_label("Chimenea", 22, ComputerScreen.TEXT, 170))
		row.add_child(ui._button("Apagar" if env.fire else "Encender", "secundario", _fire, Vector2(175, 60)))
		row.add_child(ui._fixed_label("Encendida" if env.fire else "Apagada", 21, ComputerScreen.MUTED, 165))
	var snapshot := env.frame(_peak)
	var places := env.places()
	if places.is_empty():
		ui._line("Coloca mesas o taburetes junto al mostrador para ver el ambiente.", 21, ComputerScreen.MUTED)
		return
	var problems := {}
	for key in places:
		var value := env.sense(snapshot, places[key])
		var warning := env.warnings(value)
		row = ui._row()
		row.add_child(ui._fixed_label(key, 22, ComputerScreen.TEXT, 180))
		row.add_child(ui._fixed_label("Ruido   %d" % roundi(value.x), 21, ComputerScreen.MUTED, 182))
		row.add_child(ui._fixed_label("Temperatura   %d" % roundi(value.y), 21, ComputerScreen.MUTED, 238))
		row.add_child(ui._chip("A gusto" if warning == "" else warning.capitalize(), ComputerScreen.GOOD if warning == "" else ComputerScreen.BAD))
		for problem in warning.split(" y ", false):
			problems[problem] = true
	if problems.has("ruido"):
		ui._line("Separa las mesas de las máquinas, baja la música o intercala un biombo.", 21, ComputerScreen.WARN)
	if problems.has("calor"):
		ui._line("Coloca una campana sobre el fogón o una sombrilla junto a las mesas al sol.", 21, ComputerScreen.WARN)
	if problems.has("frío"):
		ui._line("Acerca las mesas a una chimenea o pásalas al interior.", 21, ComputerScreen.WARN)


func _team(sim: RestaurantSim) -> void:
	ui._card("Equipo en servicio", "El calor aumenta la sed y el esfuerzo del personal.", "people")
	ui._line("Tu energía · %d %%" % roundi(sim.manager.energy), 22)
	for s in sim.staff:
		var row := ui._row()
		row.add_child(ui._fixed_label(s.nombre, 21, ComputerScreen.TEXT, 245))
		row.add_child(ui._fixed_label("Energía %d %%" % roundi(s.needs.value("energia")), 20, ComputerScreen.MUTED, 165))
		row.add_child(ui._fixed_label("Sed %d %%" % roundi(100.0 - s.needs.value("sed")), 20, ComputerScreen.MUTED, 130))
		var status := ui._label(s.describe_task(), 20, ComputerScreen.TEXT)
		status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(status)
		if sim.conditions.heat_at(s.mover.last_cell) > 0.0:
			row.add_child(ui._chip("Calor", ComputerScreen.WARN))


func _routes(log: Dictionary) -> void:
	if log.bandejas == 0:
		return
	ui._card("Recorridos por destino", "Compara los pasos previstos al recoger cada bandeja con los que da el personal al esquivar a otras personas.", "pin")
	for key in log.destinos:
		var dest: Dictionary = log.destinos[key]
		var row := ui._row()
		row.add_child(ui._fixed_label(key, 22, ComputerScreen.TEXT, 175))
		row.add_child(ui._fixed_label(deliveries(dest.n), 21, ComputerScreen.MUTED, 165))
		row.add_child(ui._fixed_label(_mean(dest.tiempo, dest.n) + " de media", 21, ComputerScreen.MUTED, 235))
		var color := ComputerScreen.WARN if dest.pasos > dest.previstos else ComputerScreen.GOOD
		row.add_child(ui._chip("%d pasos · %d previstos" % [dest.pasos, dest.previstos], color))


func _select(full: bool) -> void:
	_peak = full
	ui._show.call_deferred("turno")


func _volume(level: int) -> void:
	Game.sim.conditions.volume = level
	ui._show.call_deferred("turno")


func _fire() -> void:
	Game.sim.conditions.fire = not Game.sim.conditions.fire
	ui._show.call_deferred("turno")
