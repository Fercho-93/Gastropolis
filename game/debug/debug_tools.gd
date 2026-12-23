extends Node
## Autoload "DebugTools": la versión del juego en una esquina y, en las versiones de prueba
## (y en Godot), el menú de pruebas para llegar enseguida a la situación que se quiere
## probar: adelantar el tiempo, dinero, clientes, inspecciones y partidas preparadas.
## En la versión estable (la web principal) solo se ve la versión, sin el menú.

const PANEL_WIDTH := 640.0

var _layer: CanvasLayer
var _version: Label
var _toggle: Button
var _panel: PanelContainer
var _stats: Label
var _status: Label
## Botones que necesitan una partida en marcha (en la portada se desactivan).
var _needs_game: Array[Button] = []
## Medidor de rendimiento (fps, llamadas de dibujo...), oculto hasta que se pide.
var _meter: PerfMeter


func _ready() -> void:
	_layer = CanvasLayer.new()
	# Por encima del juego y de la interfaz, por debajo del aviso de girar el móvil.
	_layer.layer = 90
	add_child(_layer)
	_build_version_label()
	if not BuildInfo.is_stable():
		_meter = PerfMeter.new()
		_meter.visible = false
		_meter.measured.connect(_on_measured)
		_layer.add_child(_meter)
		_build_toggle()
		_build_panel()


func _process(_delta: float) -> void:
	if _panel == null or not _panel.visible:
		return
	var playing := Game.has_game()
	for b in _needs_game:
		b.disabled = not playing
	if playing:
		var lines := ["%s · velocidad x%d" % [Game.clock.get_time_text(), Game.clock.speed]]
		lines.append_array(DebugActions.stats(Game.sim))
		_stats.text = "\n".join(lines)
	else:
		_stats.text = "Sin partida en marcha: elige una situación preparada o empieza desde la portada."


# --- Versión ---------------------------------------------------------------------------

func _build_version_label() -> void:
	_version = UiStyle.label(BuildInfo.short_text(), 17, Color.WHITE, 700)
	_version.add_theme_stylebox_override("normal", UiStyle.box(Color(0.14, 0.2, 0.3, 0.55), 10, 6))
	_version.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 6)
	_version.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_layer.add_child(_version)


# --- Menú de pruebas -------------------------------------------------------------------

func _build_toggle() -> void:
	# Pequeño, pegado al borde izquierdo a media altura: ahí no hay botones del juego.
	_toggle = Button.new()
	_toggle.text = "Pruebas"
	_toggle.focus_mode = Control.FOCUS_NONE
	_toggle.add_theme_font_override("font", UiStyle.font(800))
	_toggle.add_theme_font_size_override("font_size", 24)
	for state in ["normal", "hover", "pressed"]:
		_toggle.add_theme_stylebox_override(state, UiStyle.box(Color(0.14, 0.2, 0.3, 0.75), 12, 14))
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		_toggle.add_theme_color_override(state, Color.WHITE)
	_toggle.pressed.connect(_toggle_panel)
	_toggle.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 0)
	_layer.add_child(_toggle)


func _toggle_panel() -> void:
	_panel.visible = not _panel.visible
	_toggle.visible = not _panel.visible
	_status.text = ""


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PAPER, 0, 20, true))
	_panel.anchor_bottom = 1.0
	_panel.offset_right = PANEL_WIDTH
	_layer.add_child(_panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	_panel.add_child(outer)

	var header := HBoxContainer.new()
	var title := UiStyle.label("Menú de pruebas", 32, UiStyle.NAVY, 900)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(UiStyle.button("Cerrar", "blanco", _toggle_panel, Vector2(130, 52), 20))
	outer.add_child(header)
	outer.add_child(UiStyle.label(BuildInfo.short_text(), 17, UiStyle.MUTED, 700, true))

	_stats = UiStyle.label("", 18, UiStyle.INK, 700, true)
	_stats.add_theme_stylebox_override("normal", UiStyle.box(UiStyle.SOFT, 12, 12))
	outer.add_child(_stats)
	_status = UiStyle.label("", 18, UiStyle.BLUE_DARK, 800, true)
	outer.add_child(_status)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)

	var row := _section(body, "Tiempo")
	_add(row, "x8", func(): Game.clock.set_speed(8), "Velocidad x8")
	_add(row, "x16", func(): Game.clock.set_speed(16), "Velocidad x16")
	_add(row, "+1 hora", func(): Game.fast_forward(60), "Una hora más tarde")
	_add(row, "+3 horas", func(): Game.fast_forward(180), "Tres horas más tarde")
	_add(row, "Ir a la comida", func(): Game.fast_forward_to(14.5), "Son las 14:30")
	_add(row, "Ir a la cena", func(): Game.fast_forward_to(21.5), "Son las 21:30")
	_add(row, "Día siguiente", func(): Game.fast_forward_to(11.5), "Día siguiente, 11:30")
	# Luz del día: justo antes de la hora dorada y del anochecer, para verlos cambiar (con x16).
	_add(row, "Hora dorada", func(): Game.fast_forward_to(19.0), "Son las 19:00: el sol empieza a dorarse")
	_add(row, "Anochecer", func(): Game.fast_forward_to(20.5), "Son las 20:30: se pone el sol y se encienden las luces")
	_add(row, "Noche", func(): Game.fast_forward_to(22.5), "Son las 22:30: noche cerrada")

	row = _section(body, "Rendimiento")
	_add(row, "Medidor sí/no", func(): _meter.visible = not _meter.visible, "", false)
	_add(row, "Medir 10 s", _measure, "", false)
	_add(row, "Aparato y ajustes", func(): _say("\n".join(_meter.device_lines())), "", false)

	row = _section(body, "Sonido")
	_add(row, "Qué suena", func(): _say("\n".join(Audio.debug_lines())), "", false)
	_add(row, "Música de servicio", func(): Audio.forced_music = "servicio", "Música de servicio forzada", false)
	_add(row, "Música de planificar", func(): Audio.forced_music = "planificar", "Música de planificar forzada", false)
	_add(row, "Música automática", func(): Audio.forced_music = "", "La música sigue a la partida", false)
	_add(row, "Probar efectos", func(): Audio.play_all_effects(), "Suenan todos los efectos, uno tras otro", false)

	row = _section(body, "Efectos visuales")
	var quality_button := _add(row, "Efectos: %s" % FxMix.QUALITY_NAMES[FxSettings.quality()], func(): pass, "", false)
	quality_button.pressed.connect(func():
		FxSettings.set_quality(FxMix.next_quality(FxSettings.quality()))
		quality_button.text = "Efectos: %s" % FxMix.QUALITY_NAMES[FxSettings.quality()]
		_status.text = "Efectos: %s (vale para todas las partidas)" % FxMix.QUALITY_NAMES[FxSettings.quality()].to_lower())
	_add(row, "Plato listo (vapor)", func(): _say(DebugActions.fx_event(Game.sim, "plato_listo")), "")
	_add(row, "Quemar un plato", func(): _say(DebugActions.fx_event(Game.sim, "plato_quemado")), "")
	_add(row, "Romper un plato", func(): _say(DebugActions.fx_event(Game.sim, "plato_caido")), "")
	_add(row, "Lanzar confeti", func(): _say(DebugActions.fx_event(Game.sim, "tarta")), "")
	_add(row, "Cobro (chispas)", func(): _say(DebugActions.fx_event(Game.sim, "cobro")), "")
	_add(row, "Todos a la vez", func(): _say(DebugActions.fx_storm(Game.sim)), "")

	row = _section(body, "Acabados (suelos y paredes, gratis)")
	_add(row, "Madera y ladrillo", func(): _say(DebugActions.showcase_finishes(Game.sim, "madera_natural", ["ladrillo"])), "")
	_add(row, "Gres y azulejo", func(): _say(DebugActions.showcase_finishes(Game.sim, "gres", ["azulejo", "crema"])), "")
	_add(row, "Tarima y friso", func(): _say(DebugActions.showcase_finishes(Game.sim, "tarima", ["madera", "salvia"])), "")
	_add(row, "Microcemento y bloque", func(): _say(DebugActions.showcase_finishes(Game.sim, "microcemento", ["obra"])), "")

	row = _section(body, "Dinero y estado")
	_add(row, "+1.000 €", func(): DebugActions.add_money(Game.sim, 1000), "1.000 € más en caja")
	_add(row, "+10.000 €", func(): DebugActions.add_money(Game.sim, 10000), "10.000 € más en caja")
	_add(row, "Caja a 100 €", func(): DebugActions.set_money(Game.sim, 100), "Caja a 100 €")
	_add(row, "Reputación máx.", func(): DebugActions.set_reputation(Game.sim, 1.0), "Reputación al máximo")
	_add(row, "Reputación mín.", func(): DebugActions.set_reputation(Game.sim, 0.0), "Reputación al mínimo")
	_add(row, "Gestor descansado", func(): DebugActions.rest_manager(Game.sim), "Energía del gestor al 100 %")
	_add(row, "Llenar despensa", func(): DebugActions.fill_pantry(Game.sim), "Despensa llena para la carta")

	row = _section(body, "Cocina y despensa")
	_add(row, "Llega el pedido", func(): _say(DebugActions.delivery(Game.sim)), "")
	_add(row, "Nevera con platos hechos", func(): _say(DebugActions.ready_dishes(Game.sim)), "")
	_add(row, "Género a punto de caducar", func(): _say(DebugActions.expiring_goods(Game.sim)), "")

	row = _section(body, "Clientes y sucesos")
	_add(row, "Grupo de 2", func(): DebugActions.spawn_group(Game.sim, 2), "Llega un grupo de 2")
	_add(row, "Grupo de 4", func(): DebugActions.spawn_group(Game.sim, 4), "Llega un grupo de 4")
	_add(row, "Crítico", func(): DebugActions.spawn_group(Game.sim, 1, "critico"), "Llega un crítico de incógnito")
	_add(row, "Cumpleaños", func(): DebugActions.spawn_group(Game.sim, 4, "cumple"), "Llega un cumpleaños")
	_add(row, "Inspección", func(): DebugActions.inspect_now(Game.sim), "Ha pasado un inspector")

	row = _section(body, "IA de los clientes")
	_add(row, "Ver/ocultar IA de clientes", func(): _say("IA de clientes visible: acción y 3 mejores opciones" if DebugActions.toggle_customer_ai(Game.sim) else "IA de clientes oculta"), "")
	_add(row, "Sobremesa en las mesas", func(): _say(DebugActions.sunday_sobremesa(Game.sim)), "")
	_add(row, "Cola que asusta", func(): _say(DebugActions.scary_queue(Game.sim)), "")

	row = _section(body, "Barrio vivo")
	_add(row, "Grupo con vínculo", func(): _say(_tie_group_text()), "")
	_add(row, "Entra uno de la calle", func(): _say(DebugActions.walk_in_now(Game.sim)), "")
	_add(row, "Forzar boca a boca", func(): _say(DebugActions.word_of_mouth_now(Game.sim)), "")
	_add(row, "Ver vínculos", func(): _say(DebugActions.ties_summary(Game.sim)), "")

	row = _section(body, "Personal")
	_add(row, "Agotar al personal", func(): _say(DebugActions.tire_staff(Game.sim)), "")
	_add(row, "Provocar una discusión", func(): _say(DebugActions.staff_feud(Game.sim)), "")
	_add(row, "Ver decisiones", func(): _say(DebugActions.staff_decisions(Game.sim)), "")
	_add(row, "Decisiones en bocadillos", func(): _say(DebugActions.toggle_staff_debug()), "")

	row = _section(body, "Partidas guardadas")
	_add(row, "Autoguardar ahora", func(): Game.save_game(), "Autoguardado hecho")
	_add(row, "Guardado manual", func(): Game.save_manual(), "Guardado manual hecho")
	_add(row, "Cargar la última", func(): _reload(), "", false)
	_add(row, "Menú principal", func(): _to_menu(), "")
	_add(row, "Borrar todas", func(): Game.delete_saved_game(), "Partidas guardadas borradas (la de ahora sigue)", false)

	row = _section(body, "Situaciones preparadas (empiezan partida nueva)")
	_add(row, "Restaurante montado", func(): _scenario("montado"), "", false)
	_add(row, "Solo barra", func(): _scenario("solo_barra"), "", false)
	_add(row, "Bar de tapas con terraza", func(): _scenario("bar_tapas"), "", false)
	_add(row, "Bar con fogoncillo", func(): _scenario("bar_fogoncillo"), "", false)
	_add(row, "Local vacío", func(): _scenario("vacio"), "", false)
	_add(row, "Cocina recién montada", func(): _scenario("cocina_nueva"), "", false)
	_add(row, "Todas las habitaciones", func(): _scenario("habitaciones"), "", false)
	_add(row, "Gran salón vacío", func(): _scenario("vacio_grande"), "", false)
	_add(row, "Hora punta: comida", func(): _scenario("comida"), "", false)
	_add(row, "Hora punta: cena", func(): _scenario("cena"), "", false)
	_add(row, "Al borde de la quiebra", func(): _scenario("quiebra"), "", false)
	_add(row, "Cocinas tú", func(): _scenario("cocinas_tu"), "", false)
	_add(row, "Cocina completa", func(): _scenario("cocina_completa"), "", false)
	_add(row, "Oficinistas un martes", func(): _scenario("oficinistas"), "", false)
	_add(row, "Domingo de familias", func(): _scenario("familias"), "", false)
	_add(row, "Sobremesa de domingo", func(): _scenario("sobremesa"), "", false)
	_add(row, "Cola que asusta", func(): _scenario("cola"), "", false)
	_add(row, "Personal agotado", func(): _scenario("agotado"), "", false)
	_add(row, "Equipo con roces", func(): _scenario("roces"), "", false)
	TouchList.prepare(scroll)


func _section(parent: Control, title: String) -> HFlowContainer:
	var l := UiStyle.label(title, 22, UiStyle.NAVY, 900)
	parent.add_child(l)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	parent.add_child(flow)
	return flow


## Para los botones que cuentan algo que solo se sabe al pulsarlos (con done = "").
func _say(text: String) -> void:
	# _add escribe después su texto (vacío): este se pone al final del fotograma.
	_status.set_deferred("text", text)


func _tie_group_text() -> String:
	var g := DebugActions.spawn_tie_group(Game.sim)
	if g == null:
		return "Ahora no sale nadie del barrio"
	var who := g.person(0).nombre if g.person(0) != null else "Un grupo"
	if g.tie_id < 0:
		return "Llega %s con gente sin vínculo" % who
	var tipo: String = Game.sim.population.ties.get_tie(g.tie_id)["tipo"]
	var kid := " y su hijo/a %s" % g.child_name if g.child_name != "" else ""
	return "Llega %s (%s)%s" % [who, SocialTies.TYPE_NAMES.get(tipo, tipo).to_lower(), kid]


## Un botón del menú. done: lo que se cuenta al pulsarlo.
func _add(parent: Control, text: String, action: Callable, done: String, needs_game := true) -> Button:
	var b := UiStyle.button(text, "blanco", func():
		if needs_game and not Game.has_game():
			return
		action.call()
		_status.text = done, Vector2(0, 54), 20)
	parent.add_child(b)
	if needs_game:
		_needs_game.append(b)
	return b


## Vuelve a la partida guardada, como al abrir la app y pulsar «Continuar».
func _reload() -> void:
	if not Game.has_saved_game():
		_status.text = "No hay partida guardada"
		return
	_toggle_panel()
	Game.load_saved_game()


func _to_menu() -> void:
	_toggle_panel()
	Game.quit_to_menu()


## Mide 10 segundos con el menú cerrado (el propio menú también cuesta dibujarlo) y enseña
## el medidor mientras tanto; al acabar, el resultado sale en el menú.
func _measure() -> void:
	_meter.visible = true
	_meter.start_measuring(10.0)
	_toggle_panel()


func _on_measured(lines: Array[String]) -> void:
	_status.text = "\n".join(lines)
	if not _panel.visible:
		_toggle_panel()
		_status.text = "\n".join(lines)


func _scenario(scenario: String) -> void:
	_toggle_panel()
	Game.start_scenario(scenario)
