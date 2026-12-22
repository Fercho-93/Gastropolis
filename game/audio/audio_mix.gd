class_name AudioMix
extends RefCounted
## Qué debe sonar y a qué volumen, según lo que pasa en la partida. Lógica pura (sin nodos
## de audio), para probarla sin pantalla; el autoload Audio la aplica a los reproductores.
## Los números de diseño están en data/audio.json.

## Capas que suenan en bucle: las dos músicas y los tres ambientes.
const LAYERS := ["planificar", "servicio", "calle", "sala", "cocina"]
## Grupo de volumen (bus) de cada capa.
const LAYER_BUS := { "planificar": "musica", "servicio": "musica", "calle": "ambiente", "sala": "ambiente", "cocina": "ambiente" }


## Lo que el audio necesita saber de la partida (de un vistazo, para no depender de la
## simulación entera): en_partida, velocidad, abierto, personas (clientes dentro) y cocinando
## (platos al fuego).
static func state_of(sim: RestaurantSim, speed: int) -> Dictionary:
	var people := 0
	for g in sim.groups:
		people += g.size
	var cooking := 0
	for t in sim.manager.tickets:
		if not t.get("listo", false):
			cooking += 1
	for s in sim.staff:
		if s.task.get("tipo", "") == "cocinar":
			cooking += 1
		for t in s.tickets:
			if not t.get("listo", false):
				cooking += 1
	return { "en_partida": true, "velocidad": speed, "abierto": sim.is_open_for_new_customers(), "personas": people, "cocinando": cooking }


## ¿Música de servicio o de planificar? De servicio con el tiempo en marcha y el local abierto
## o con gente dentro; con el tiempo parado (construir, menú, pausa) o cerrado, la tranquila.
## `forced`: "servicio" o "planificar" desde el menú de pruebas ("" = según la partida).
static func music_mode(state: Dictionary, forced: String = "") -> String:
	if forced != "":
		return forced
	if not state.get("en_partida", false):
		return "planificar"
	if int(state.get("velocidad", 0)) > 0 and (state.get("abierto", false) or int(state.get("personas", 0)) > 0):
		return "servicio"
	return "planificar"


## Volumen (0-1) al que debe sonar cada capa, antes de los volúmenes del jugador.
static func targets(state: Dictionary, cfg: Dictionary, forced: String = "") -> Dictionary:
	var out := {}
	var music: Dictionary = cfg.get("musica", {})
	var mode := music_mode(state, forced)
	for m in ["planificar", "servicio"]:
		out[m] = float(music.get(m, {}).get("volumen", 0.5)) if m == mode else 0.0
	var amb: Dictionary = cfg.get("ambientes", {})
	var in_game: bool = state.get("en_partida", false)
	out["calle"] = float(amb.get("calle", {}).get("volumen", 0.3)) if in_game else 0.0
	# La sala suena según la gente que hay (raíz: con pocos ya se nota algo de murmullo).
	var sala: Dictionary = amb.get("sala", {})
	var full_room := maxf(1.0, float(sala.get("personas_llena", 24)))
	var room := sqrt(clampf(float(state.get("personas", 0)) / full_room, 0.0, 1.0))
	out["sala"] = float(sala.get("volumen", 0.5)) * room if in_game else 0.0
	var cocina: Dictionary = amb.get("cocina", {})
	var full_kitchen := maxf(1.0, float(cocina.get("platos_llena", 3)))
	out["cocina"] = float(cocina.get("volumen", 0.35)) * clampf(float(state.get("cocinando", 0)) / full_kitchen, 0.0, 1.0) if in_game else 0.0
	return out


## Acerca `current` a `target` a la velocidad de un fundido de `fade_s` segundos (de 0 a 1).
static func approach(current: float, target: float, delta: float, fade_s: float) -> float:
	var step := delta / maxf(0.01, fade_s)
	if current < target:
		return minf(target, current + step)
	return maxf(target, current - step)


## ¿Suena este efecto ahora? No si sonó hace menos de su pausa (diez cobros a la vez serían
## un estruendo) ni, los del servicio, a velocidades muy altas. `last`: clave -> segundo en
## que sonó por última vez.
static func can_play(kind: String, now: float, speed: int, last: Dictionary, cfg: Dictionary) -> bool:
	var fx: Dictionary = cfg.get("efectos", {}).get(kind, {})
	if fx.is_empty():
		return false
	if not fx.get("interfaz", false) and speed >= int(cfg.get("velocidad_sin_efectos", 8)):
		return false
	return not last.has(kind) or now - float(last[kind]) >= float(fx.get("pausa_s", 0.1))
