class_name ServiceLog
extends RefCounted
## Tiempos de una ronda, desde que está lista hasta que llega al cliente.

static func empty() -> Dictionary:
	return { "bandejas": 0, "pasos": 0, "previstos": 0, "espera": 0.0, "transporte": 0.0,
			"pico": {}, "destinos": {}, "minutos": 0.0, "ruido": 0.0, "temperatura": 0.0 }


## En una comanda mixta solo se inicia el contador en la primera recogida.
static func pickup(worker, now: float) -> void:
	if not worker.task.has("recogida"):
		worker.task["recogida"] = now
		worker.task["pasos_inicio"] = worker.mover.steps_walked
		worker.task["previstos"] = 0


static func planned_leg(worker) -> void:
	worker.task["previstos"] += worker.mover.path.size()


## El tiempo de atención en mesa no forma parte del trayecto.
static func arrival(worker, now: float) -> void:
	if worker.task.has("recogida"):
		worker.task["llegada"] = now
		worker.task["pasos_reales"] = worker.mover.steps_walked - worker.task.pasos_inicio


## Solo cuentan rondas entregadas. Una caída, interrupción o cancelación
## nunca infla el número de bandejas.
static func served(sim: RestaurantSim, worker, g: CustomerGroup) -> void:
	var task: Dictionary = worker.task
	if not task.has("llegada") or g.table == null:
		return
	var log: Dictionary = sim.day_stats.servicio
	var waiting := maxf(0.0, float(task.recogida) - g.ready_since) if g.ready_since >= 0.0 else 0.0
	var walk := maxf(0.0, float(task.llegada) - float(task.recogida))
	log.bandejas += 1
	log.pasos += task.pasos_reales
	log.previstos += task.previstos
	log.espera += waiting
	log.transporte += walk
	var key := "Barra" if g.table.counter else "Mesa %d" % (g.table.id + 1)
	var dest: Dictionary = log.destinos.get(key, { "n": 0, "pasos": 0, "previstos": 0, "tiempo": 0.0 })
	dest.n += 1
	dest.pasos += task.pasos_reales
	dest.previstos += task.previstos
	dest.tiempo += walk
	log.destinos[key] = dest
	var hour := sim.hour()
	var slot: Dictionary = log.pico.get(hour, { "n": 0, "espera": 0.0, "transporte": 0.0 })
	slot.n += 1
	slot.espera += waiting
	slot.transporte += walk
	log.pico[hour] = slot


static func busiest(log: Dictionary) -> int:
	var hour := -1
	for h in log.pico:
		if hour == -1 or log.pico[h].n > log.pico[hour].n:
			hour = h
	return hour


static func slowest(log: Dictionary) -> String:
	var result := ""
	var longest := -1.0
	for key in log.destinos:
		var dest: Dictionary = log.destinos[key]
		var average: float = float(dest.tiempo) / dest.n
		if average > longest:
			longest = average
			result = key
	return result
