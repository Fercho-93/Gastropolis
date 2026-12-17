extends Node
## Autoload "Audio": la música, los ambientes y los efectos del juego.
##
## - Música: «planificar» (tiempo parado o local cerrado) y «servicio» (abierto, con gente),
##   con fundido entre las dos.
## - Ambiente: calle de fondo, murmullo de la sala según la gente que hay y cocina según los
##   platos al fuego.
## - Efectos: los botones (todos, al pulsarlos), el modo construir y lo que avisa la
##   simulación con su señal service_event (cobrar, llegar, plato listo, caído o quemado).
## - Tres grupos de volumen (música, ambiente, efectos) que el jugador ajusta en el menú de
##   la partida y se guardan en el móvil.
##
## Qué suena y cuánto lo decide AudioMix (lógica probada) con data/audio.json. En el
## navegador no suena nada hasta el primer toque (lo exige el navegador) y en un iPhone con
## el modo silencio no se oye: nada importante del juego depende solo del sonido.

const SOUND_DIR := "res://audio/sonidos/"
const CONFIG_PATH := "res://data/audio.json"
const SETTINGS_PATH := "user://ajustes.cfg"
## Grupos de volumen: clave -> nombre del bus.
const BUSES := { "musica": "Musica", "ambiente": "Ambiente", "efectos": "Efectos" }
## Efectos que pueden sonar a la vez.
const SFX_VOICES := 6
## Cada cuánto se recalcula la mezcla (no hace falta en cada imagen).
const MIX_EVERY := 0.1

var cfg: Dictionary = {}
## Volúmenes del jugador (0-1) por grupo.
var volumes: Dictionary = {}
## Menú de pruebas: "servicio" o "planificar" fuerzan la música ("" = según la partida).
var forced_music := ""
## Volumen actual (0-1) de cada capa, camino de su objetivo.
var levels: Dictionary = {}
var targets: Dictionary = {}

var _layers: Dictionary = {}
var _sfx_streams: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _last_played: Dictionary = {}
var _sim: RestaurantSim
var _wait := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cfg = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH)) if FileAccess.file_exists(CONFIG_PATH) else {}
	if cfg == null:
		cfg = {}
	_make_buses()
	_load_settings()
	for layer in AudioMix.LAYERS:
		var file := _layer_file(layer)
		var player := AudioStreamPlayer.new()
		player.bus = _bus(AudioMix.LAYER_BUS[layer])
		player.stream = _load_stream(file, true)
		player.volume_db = -80.0
		add_child(player)
		_layers[layer] = player
		levels[layer] = 0.0
	for kind in cfg.get("efectos", {}):
		_sfx_streams[kind] = _load_stream(str(cfg["efectos"][kind].get("archivo", kind)), false)
	for i in SFX_VOICES:
		var v := AudioStreamPlayer.new()
		v.bus = _bus("efectos")
		add_child(v)
		_voices.append(v)
	# Todos los botones del juego suenan al pulsarlos.
	get_tree().node_added.connect(_on_node_added)


func _bus(key: String) -> String:
	return BUSES[key] if AudioServer.get_bus_index(BUSES[key]) != -1 else "Master"


func _layer_file(layer: String) -> String:
	if layer in ["planificar", "servicio"]:
		return str(cfg.get("musica", {}).get(layer, {}).get("archivo", ""))
	return str(cfg.get("ambientes", {}).get(layer, {}).get("archivo", ""))


func _load_stream(file: String, loop: bool) -> AudioStream:
	var path := SOUND_DIR + file + ".ogg"
	if file == "" or not ResourceLoader.exists(path):
		push_warning("Falta el sonido %s" % path)
		return null
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = loop
	return stream


## Los grupos de volumen vienen de default_bus_layout.tres. No se crean aquí al arrancar:
## en la web (Godot 4.5), añadir buses con el juego en marcha deja mudo todo el audio. Si
## faltara alguno, sus sonidos van al bus principal.
func _make_buses() -> void:
	for key in BUSES:
		if AudioServer.get_bus_index(BUSES[key]) == -1:
			push_warning("Falta el bus de audio %s en default_bus_layout.tres" % BUSES[key])


# --- Volúmenes del jugador -----------------------------------------------------------------

func _load_settings() -> void:
	var defaults: Dictionary = cfg.get("volumenes_por_defecto", { "musica": 0.6, "ambiente": 0.7, "efectos": 0.8 })
	var file := ConfigFile.new()
	var ok := file.load(SETTINGS_PATH) == OK
	for key in BUSES:
		volumes[key] = clampf(float(file.get_value("sonido", key, defaults.get(key, 0.7)) if ok else defaults.get(key, 0.7)), 0.0, 1.0)
		_apply_volume(key)


## Cambia el volumen de un grupo (0-1) y lo guarda.
func set_volume(key: String, value: float) -> void:
	if not BUSES.has(key):
		return
	volumes[key] = clampf(value, 0.0, 1.0)
	_apply_volume(key)
	var file := ConfigFile.new()
	file.load(SETTINGS_PATH)
	file.set_value("sonido", key, volumes[key])
	file.save(SETTINGS_PATH)


func _apply_volume(key: String) -> void:
	var i := AudioServer.get_bus_index(BUSES[key])
	if i == -1:
		return
	var v: float = volumes[key]
	AudioServer.set_bus_mute(i, v <= 0.001)
	# El oído no es lineal: con el cuadrado, la mitad del deslizador suena a «la mitad».
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.0001, v * v)))


# --- Mezcla ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_watch_sim()
	_wait -= delta
	if _wait <= 0.0:
		_wait = MIX_EVERY
		var state := { "en_partida": false, "velocidad": 0 }
		if _sim != null:
			state = AudioMix.state_of(_sim, Game.clock.speed)
		targets = AudioMix.targets(state, cfg, forced_music)
	for layer in _layers:
		var fade := float(cfg.get("musica", {}).get("fundido_s", 2.5)) if layer in ["planificar", "servicio"] \
				else float(cfg.get("ambientes", {}).get("fundido_s", 1.5))
		var level := AudioMix.approach(float(levels[layer]), float(targets.get(layer, 0.0)), delta, fade)
		levels[layer] = level
		var player: AudioStreamPlayer = _layers[layer]
		if player.stream == null:
			continue
		if level > 0.001:
			player.volume_db = linear_to_db(level)
			if not player.playing:
				player.play()
		elif player.playing:
			player.stop()


## Se engancha a la simulación en marcha (cambia al empezar o cargar una partida).
func _watch_sim() -> void:
	var current: RestaurantSim = Game._sim if Game.has_game() else null
	if current == _sim:
		return
	if _sim != null and _sim.service_event.is_connected(_on_service_event):
		_sim.service_event.disconnect(_on_service_event)
	_sim = current
	if _sim != null:
		_sim.service_event.connect(_on_service_event)


func _on_service_event(kind: String, _cell: Vector2i) -> void:
	play(kind)


## Hace sonar un efecto (si toca: ver AudioMix.can_play).
func play(kind: String) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var speed: int = Game.clock.speed if Game.has_game() else 1
	if not AudioMix.can_play(kind, now, speed, _last_played, cfg):
		return
	var stream: AudioStream = _sfx_streams.get(kind)
	if stream == null:
		return
	_last_played[kind] = now
	var v := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	v.stream = stream
	v.volume_db = linear_to_db(float(cfg["efectos"][kind].get("volumen", 0.5)))
	# Un poco de variación de tono para que repetido no suene a máquina.
	v.pitch_scale = randf_range(0.95, 1.05)
	v.play()


func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.has_meta("sin_sonido"):
		(node as BaseButton).pressed.connect(func(): play("clic"))


## Al salir de la app (o cambiar de pestaña) se calla todo; al volver, sigue.
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			AudioServer.set_bus_mute(0, true)
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			AudioServer.set_bus_mute(0, false)


## Para el menú de pruebas: qué suena y a qué volumen.
func debug_lines() -> Array[String]:
	var lines: Array[String] = []
	var mode := AudioMix.music_mode(AudioMix.state_of(_sim, Game.clock.speed) if _sim != null else {}, forced_music)
	lines.append("Música: %s%s" % [mode, " (forzada)" if forced_music != "" else ""])
	var parts: Array[String] = []
	for layer in AudioMix.LAYERS:
		parts.append("%s %d %%" % [layer, roundi(float(levels.get(layer, 0.0)) * 100.0)])
	lines.append("Capas: " + " · ".join(parts))
	lines.append("Volúmenes: música %d %% · ambiente %d %% · efectos %d %%" % [
			roundi(volumes["musica"] * 100), roundi(volumes["ambiente"] * 100), roundi(volumes["efectos"] * 100)])
	return lines


## Para el menú de pruebas: todos los efectos seguidos, uno cada medio segundo.
func play_all_effects() -> void:
	var kinds: Array = cfg.get("efectos", {}).keys()
	for i in kinds.size():
		get_tree().create_timer(0.5 * i, true).timeout.connect(func():
			_last_played.erase(kinds[i])
			var v := _voices[_next_voice]
			_next_voice = (_next_voice + 1) % _voices.size()
			v.stream = _sfx_streams.get(kinds[i])
			v.volume_db = linear_to_db(float(cfg["efectos"][kinds[i]].get("volumen", 0.5)))
			v.pitch_scale = 1.0
			v.play())
