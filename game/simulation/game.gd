extends Node
## Autoload "Game": el reloj y la simulación del restaurante en marcha.
## Las escenas leen Game.sim y escuchan las señales de Game.clock y Game.sim.
## La partida empieza al elegir barrio (Game.start).

## Paso máximo de simulación en minutos de juego (para que x4 sea igual de preciso).
const MAX_STEP := 0.25
const MAIN_SCENE := "res://scenes/main/main.tscn"
const LOCAL_SCENE := "res://scenes/start/local_select.tscn"
## Barrio si se abre el restaurante directamente sin pasar por la pantalla de inicio.
const DEFAULT_BARRIO := "alternativo"
## Partida guardada por la versión anterior (un solo archivo): se pasa a la biblioteca.
const LEGACY_SAVE_PATH := "user://partida.save"
const MENU_SCENE := "res://scenes/start/main_menu.tscn"
const NEW_GAME_SCENE := "res://scenes/start/start_screen.tscn"
## Tiempo real mínimo entre dos guardados seguidos por cambios (obras, compras...).
const SAVE_COOLDOWN := 2.0
const BUILT_LOCAL_MESSAGE := "Dibuja una sala y coloca dentro los cuartos que necesites. La sala cede el espacio automáticamente."
const EMPTY_LOCAL_MESSAGE := "Dibuja el edificio desde la flecha de entrada. Puedes reservar terreno para una terraza."

var clock := SimClock.new(1, 11, 30)
var sim: RestaurantSim:
	get:
		if _sim == null:
			_sim = RestaurantSim.new(GameData.sim_data(DEFAULT_BARRIO), clock.total_minutes)
		return _sim
var _sim: RestaurantSim
## Barrio elegido en la portada, a la espera de elegir local.
var pending_barrio := ""
## Al rehacer la escena tras una obra: volver al modo construcción en esta pestaña.
var resume_build: Dictionary = {}
## Las partidas guardadas (en la web, user:// vive en el almacenamiento del navegador).
var library := SaveLibrary.new()
## La partida en marcha: su carpeta en la biblioteca y su nombre («Local pequeño · Barrio
## alternativo»). Cada partida nueva tiene los suyos; al cargar se sigue en la misma.
var game_id := ""
var game_name := ""
## Guardado automático: hora de juego del último guardado, si hay cambios por guardar y
## cuándo (en tiempo real) se guardó por última vez.
var _saved_hour := -1
var _save_pending := false
var _last_save_time := -1000.0


## Paso 1: se elige barrio y se pasa a elegir el local.
func choose_barrio(barrio_id: String) -> void:
	pending_barrio = barrio_id
	get_tree().change_scene_to_file(LOCAL_SCENE)


## Empieza una partida nueva en el barrio elegido (y con el local comprado, si lo hay)
## y abre el restaurante.
## start_day: día del calendario en que empieza (1 = lunes 1 de septiembre; el menú de
## pruebas empieza otros días para ver las rutinas del barrio).
func start(barrio_id: String, local_id: String = "", start_day: int = 1) -> void:
	clock = SimClock.new(start_day, 11, 30)
	_sim = RestaurantSim.new(GameData.sim_data(barrio_id, local_id), clock.total_minutes)
	game_id = SaveLibrary.new_game_id()
	game_name = SaveGame.game_name(_sim)
	if _sim.layout.open_plan and _sim.layout.rooms.is_empty():
		# Local recién comprado y diáfano: se empieza en Construir, dibujando las habitaciones.
		resume_build = _first_build_step()
	if _sim.staff.is_empty():
		# Sin personal, el gestor empieza encargándose de todo (puede dejarlo cuando quiera).
		_sim.set_manager_covering("todo")
	_open_game()


## Abre el restaurante con la partida en marcha y empieza a guardarla sola.
func _open_game() -> void:
	_watch_for_saving()
	save_game()
	get_tree().change_scene_to_file(MAIN_SCENE)


# --- Guardar y cargar ---------------------------------------------------------------------
# Cada partida tiene tres clases de guardado (ver SaveLibrary):
#  - autoguardado: cada hora de juego, tras obras y compras, al salir de la app o al menú;
#  - inicio del día: al cerrar cada día se guarda aparte (quedan los 3 últimos);
#  - manual: desde el menú de la partida; no se sobrescribe nunca.

## Guarda la partida en marcha (por defecto, el autoguardado). Devuelve la ruta o "".
func save_game(kind: String = SaveLibrary.TYPE_AUTO) -> String:
	if _sim == null:
		return ""
	if game_id == "":
		game_id = SaveLibrary.new_game_id()
		game_name = SaveGame.game_name(_sim)
	var path := library.write(game_id, game_name, kind, SaveGame.serialize(_sim, clock.total_minutes))
	if path == "":
		push_warning("No se pudo guardar la partida")
		return ""
	if kind == SaveLibrary.TYPE_AUTO:
		_saved_hour = int(clock.total_minutes) / 60
		_save_pending = false
		_last_save_time = Time.get_ticks_msec() / 1000.0
	return path


## Guardado manual (menú de la partida): queda aparte y no se sobrescribe.
func save_manual() -> bool:
	return save_game(SaveLibrary.TYPE_MANUAL) != ""


## ¿Hay alguna partida guardada? (para «Continuar» y «Cargar partida»)
func has_saved_game() -> bool:
	_migrate_legacy_save()
	return not library.latest().is_empty()


## El guardado más reciente (su cabecera, con «ruta»), o {}.
func latest_save() -> Dictionary:
	_migrate_legacy_save()
	return library.latest()


## «Continuar»: sigue por el guardado más reciente.
func load_saved_game() -> bool:
	var latest := latest_save()
	return not latest.is_empty() and load_save(latest["ruta"])


## Carga un guardado concreto y sigue la partida desde ahí (en la misma partida: los
## guardados siguientes van a su carpeta).
func load_save(path: String) -> bool:
	var meta := library.read_meta(path)
	var state := library.read_state(path)
	if meta.is_empty() or state.is_empty():
		return false
	if _sim != null and game_id != "":
		save_game()  # Antes de cambiar de partida, se guarda la que estaba en marcha.
	clock = SimClock.new(1, 0, 0)
	clock.total_minutes = float(state["reloj"])
	_sim = SaveGame.restore(GameData.sim_data(state["barrio"], state["local"]), state)
	game_id = meta["partida"]
	game_name = meta["nombre"]
	if _sim.layout.open_plan and _sim.layout.rooms.is_empty():
		resume_build = _first_build_step()
	_open_game()
	return true


## Sale de la partida al menú principal (se guarda antes).
func quit_to_menu() -> void:
	save_game()
	clock.set_speed(0)
	resume_build = {}
	get_tree().change_scene_to_file(MENU_SCENE)
	# La partida se suelta cuando la escena del restaurante ya no está (hasta entonces
	# aún la lee).
	await get_tree().scene_changed
	_sim = null
	game_id = ""
	game_name = ""


## Menú de pruebas: borra todas las partidas guardadas (la que está en marcha sigue).
func delete_saved_game() -> void:
	library.delete_all()


## La versión anterior guardaba una sola partida en user://partida.save: pasa a ser una
## partida de la biblioteca, para no perderla.
func _migrate_legacy_save() -> void:
	if not FileAccess.file_exists(LEGACY_SAVE_PATH):
		return
	var state := SaveGame.from_bytes(FileAccess.get_file_as_bytes(LEGACY_SAVE_PATH))
	if not state.is_empty():
		var local_name: String = GameData.locales.get(state["local"], {}).get("nombre", "Restaurante") if state["local"] != "" else "Restaurante"
		var barrio_name: String = GameData.barrios.get(state["barrio"], {}).get("nombre", "")
		library.write(SaveLibrary.new_game_id(), "%s · %s" % [local_name, barrio_name], SaveLibrary.TYPE_AUTO, state)
	DirAccess.remove_absolute(LEGACY_SAVE_PATH)


## Cambios que no esperan a la siguiente hora: obras, muebles, el cierre del día.
func _watch_for_saving() -> void:
	var soon := func(_a = null): _save_pending = true
	for signal_name in ["layout_changed", "rooms_changed", "finishes_changed", "local_resized"]:
		_sim.connect(signal_name, soon)
	# Al cerrar el día: el guardado del inicio del día siguiente (y el autoguardado).
	_sim.day_closed.connect(func(_report): _save_day.call_deferred())


func _save_day() -> void:
	save_game(SaveLibrary.TYPE_DAY)
	save_game()


func _notification(what: int) -> void:
	# Al salir de la app, cambiar de pestaña o cerrar: guardar ya.
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST]:
		save_game()


func _autosave() -> void:
	if _sim == null:
		return
	var hour := int(clock.total_minutes) / 60
	var now := Time.get_ticks_msec() / 1000.0
	if hour != _saved_hour or (_save_pending and now - _last_save_time >= SAVE_COOLDOWN):
		save_game()


## ¿Hay una partida en marcha?
func has_game() -> bool:
	return _sim != null


## Menú de pruebas: adelanta la partida unos minutos de juego de golpe, simulándolos
## igual que si pasaran a velocidad normal (mismos pasos, mismas señales).
func fast_forward(game_minutes: float) -> void:
	if _sim == null:
		return
	var pending := game_minutes
	while pending > 0.0:
		var step := minf(pending, MAX_STEP)
		clock.skip(step)
		_sim.update(step)
		pending -= step


## Menú de pruebas: adelanta hasta la próxima vez que el reloj marque esa hora (0-24, con
## decimales: 13.25 = 13:15).
func fast_forward_to(hour: float) -> void:
	var now := fposmod(clock.total_minutes, SimClock.MINUTES_PER_DAY)
	var target := hour * 60.0
	var wait := fposmod(target - now, SimClock.MINUTES_PER_DAY)
	fast_forward(wait if wait > 0.0 else float(SimClock.MINUTES_PER_DAY))


## Menú de pruebas: empieza una partida preparada para probar algo concreto.
## "montado": restaurante ya montado, con personal y carta (el de siempre, sin comprar local);
## "vacio": local recién comprado, para construir; "cocina_nueva": ese local ya montado, sin
## carta ni género (el camino de la comida desde el principio); "cocina_completa": local nuevo con
## la cocina hecha más grande y el gestor solo; "cocinas_tu": el montado, sin cocineros y con toda
## la carta; "habitaciones": un salón con todas las habitaciones hechas y el despacho estropeado;
## "bar_tapas" y "bar_fogoncillo": bar con terraza y mirador, con o sin tapas calientes.
## "comida" y "cena": el montado, ya en hora
## punta; "quiebra": el montado, casi sin dinero; "oficinistas": distrito de oficinas un
## martes a la hora de comer; "familias": barrio acomodado un domingo a mediodía.
func start_scenario(scenario: String) -> void:
	var barrio_id: String = _sim.barrio.get("id", DEFAULT_BARRIO) if _sim != null else DEFAULT_BARRIO
	if scenario == "vacio":
		start(barrio_id, GameData.locales.keys()[0])
		return
	if scenario == "solo_barra":
		start(barrio_id, "pequeno")
		resume_build = {}
		DebugActions.counter_bar(_sim)
		fast_forward_to(12.0)
		for size in [2, 1]:
			DebugActions.spawn_group(_sim, size)
		fast_forward(20.0)
		return
	if scenario in ["bar_tapas", "bar_fogoncillo"]:
		start(barrio_id, "mediano")
		resume_build = {}
		DebugActions.tapas_bar(_sim, scenario == "bar_fogoncillo")
		fast_forward_to(12.0)
		for size in [2, 4, 2]:
			DebugActions.spawn_group(_sim, size)
		fast_forward(10.0)
		return
	if scenario == "cocina_completa":
		start(barrio_id, "mediano")
		resume_build = {}
		DebugActions.open_new_kitchen(_sim)
		fast_forward_to(13.0)
		return
	if scenario == "cocina_nueva":
		start(barrio_id, GameData.locales.keys()[0])
		DebugActions.new_kitchen(_sim)
		resume_build = {}
		return
	if scenario == "habitaciones":
		start(barrio_id, GameData.locales.keys()[-1])
		DebugActions.all_rooms(_sim)
		resume_build = {}
		return
	if scenario == "vacio_grande":
		start(barrio_id, GameData.locales.keys()[-1])
		return
	if scenario == "oficinistas":
		start("oficinas", "", 2)
		fast_forward_to(13.5)
		return
	if scenario == "familias":
		start("acomodado", "", 7)
		fast_forward_to(14.0)
		return
	if scenario == "sobremesa":
		# Domingo (día 7) después de comer: todas las mesas de charla.
		start(barrio_id, "", 7)
		fast_forward_to(15.5)
		DebugActions.sunday_sobremesa(_sim)
		return
	if scenario == "cola":
		start(barrio_id)
		fast_forward_to(14.0)
		DebugActions.scary_queue(_sim)
		return
	start(barrio_id)
	match scenario:
		"comida":
			fast_forward_to(14.5)
		"cena":
			fast_forward_to(21.5)
		"quiebra":
			DebugActions.set_money(_sim, 150.0)
		"cocinas_tu":
			# A mediodía, sin cocineros y con todos los platos en la carta: cocina el gestor.
			fast_forward_to(13.5)
			DebugActions.cook_yourself(_sim)
		"agotado":
			# Cena con el personal reventado: descansos que se cortan, bostezos, «Zzz».
			fast_forward_to(20.5)
			DebugActions.tire_staff(_sim)
		"roces":
			# Tarde tranquila con dos que no se soportan: discusión y opción de mediar.
			fast_forward_to(17.0)
			DebugActions.staff_feud(_sim)


## En el navegador, el primer toque pone el juego a pantalla completa (el navegador solo
## lo permite como respuesta a un toque). Si instalas la web como app, ya va a pantalla
## completa y esto no hace nada.
func _input(event: InputEvent) -> void:
	if _fullscreen_tried or not OS.has_feature("web"):
		return
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed):
		_fullscreen_tried = true
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		# En pantalla completa, Android deja bloquear la orientación en horizontal.
		get_tree().create_timer(0.4).timeout.connect(func():
			JavaScriptBridge.eval("try { screen.orientation.lock('landscape').catch(function(){}); } catch (e) {}"))


var _fullscreen_tried := false
var _rotate_layer: CanvasLayer


## Aviso a pantalla completa, en cualquier pantalla (portada incluida), mientras el móvil
## esté en vertical: el juego solo se juega en horizontal.
func _build_rotate_overlay() -> void:
	_rotate_layer = CanvasLayer.new()
	_rotate_layer.layer = 100
	_rotate_layer.visible = false
	add_child(_rotate_layer)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.CREAM, 0, 0))
	_rotate_layer.add_child(panel)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 30)
	panel.add_child(box)
	var icon := UiStyle.icon_rect("rotate", UiStyle.BLUE, 220)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(icon)
	var text := UiStyle.label("Gira el móvil\npara jugar en horizontal", 72, UiStyle.NAVY, 900, true)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.custom_minimum_size = Vector2(900, 0)
	text.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(text)


func _ready() -> void:
	_build_rotate_overlay()
	# La estética del juego (fuente, botones, tarjetas) para todas las pantallas.
	var theme := ThemeDB.get_project_theme()
	if theme != null:
		UiStyle.fill_theme(theme)


func _process(delta: float) -> void:
	var window := get_viewport().get_visible_rect().size
	_rotate_layer.visible = window.x < window.y
	if _sim == null:
		return
	var pending := clock.advance(delta)
	while pending > 0.0:
		var step := minf(pending, MAX_STEP)
		_sim.update(step)
		pending -= step
	_autosave()


## Por dónde se sigue en Construir con un local sin habitaciones: levantar el edificio si
## aún es un solar; si no, hacer las habitaciones.
func _first_build_step() -> Dictionary:
	if not LotPlan.missing(_sim.layout).is_empty():
		return { "tab": "tabiques", "message": EMPTY_LOCAL_MESSAGE }
	return { "tab": "habitaciones", "message": BUILT_LOCAL_MESSAGE }
