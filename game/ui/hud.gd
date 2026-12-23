class_name HUD
extends CanvasLayer
## HUD con la estética del juego: arriba, píldoras blancas (fecha y hora, velocidad,
## dinero, reputación, energía); debajo, el estado del servicio y lo que hace el gestor;
## abajo, la barra de navegación (Construir, Personal, Carta, Oficina, Barrio).
## En un bar, la carta, los pedidos y la vitrina se gestionan desde el mostrador.
## Para las demás gestiones el gestor se acerca al ordenador del despacho.

@onready var time_label: Label = %TimeLabel
@onready var money_label: Label = %MoneyLabel
@onready var rating_label: Label = %RatingLabel
@onready var info_label: Label = %InfoLabel
@onready var stats_label: Label = %StatsLabel
@onready var day_report: DayReport = %DayReport
@onready var rotate_hint: Control = %RotateHint
@onready var computer: ComputerScreen = %Computer
@onready var dialogue: DialogueBox = %Dialogue
@onready var toasts: Toasts = %Toasts
@onready var top_bar: Control = $TopBar
@onready var bottom_bar: Control = $BottomBar
## Modo construcción: botón de la barra de abajo y panel con el catálogo.
var build_button: Button
var wall_view: WallView
var build_panel: BuildPanel
@onready var speed_buttons := {
	0: %PauseButton,
	1: %Speed1Button,
	2: %Speed2Button,
	4: %Speed4Button,
}

## Barra de abajo: id -> [texto, icono, sección del ordenador ("" = Construir)].
const NAV := [
	["construir", "Construir", "hammer", ""],
	["personal", "Personal", "people", "personal"],
	["carta", "Carta", "cloche", "carta"],
	["cocina", "Cocina", "chef", "cocina"],
	["oficina", "Oficina", "chart", "resumen"],
	["barrio", "Barrio", "pin", "barrio"],
]

var _energy_label: Label
var _status_row: HBoxContainer
var _service_chip: PanelContainer
var _manager_pill: PanelContainer
var _nav_buttons := {}
var _kitchen_label: Label
var _bar_navigation := false
var _office_badge: Label
## Sección del ordenador que se abrirá cuando el gestor llegue a él.
var _pending_module := ""
var _badge_left := 0.0
## Menú de la partida (guardar, cargar, salir) y su botón ☰.
var game_menu: GameMenu
var _menu_button: Button


func _ready() -> void:
	top_bar.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_build_top_row()
	_build_status_row()
	_build_nav()
	Game.sim.layout_changed.connect(_refresh_bar_navigation)
	_refresh_bar_navigation()
	for speed in speed_buttons:
		speed_buttons[speed].pressed.connect(Game.clock.set_speed.bind(speed))
	Game.clock.speed_changed.connect(_on_speed_changed)
	Game.sim.day_closed.connect(_on_day_closed)
	day_report.closed.connect(func(): Game.clock.set_speed(1))
	Game.sim.manager_started_using.connect(_on_manager_started_using)
	Game.sim.manager_started_talking.connect(_on_manager_started_talking)
	Game.sim.announcement.connect(toasts.add)
	computer.closed.connect(_on_panel_closed)
	dialogue.closed.connect(_on_dialogue_closed)
	_on_speed_changed(Game.clock.speed)
	build_panel = BuildPanel.new()
	build_panel.visible = false
	add_child(build_panel)
	# Paredes subidas, cortadas o bajadas, siempre a mano en el borde derecho (como en los Sims).
	wall_view = WallView.new()
	wall_view.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	wall_view.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	wall_view.offset_left = -96
	wall_view.offset_right = -14
	wall_view.offset_top = -110
	wall_view.offset_bottom = -110
	wall_view.grow_vertical = Control.GROW_DIRECTION_END
	add_child(wall_view)
	move_child(build_panel, top_bar.get_index())
	game_menu = GameMenu.new()
	add_child(game_menu)
	move_child(game_menu, rotate_hint.get_index())
	rotate_hint.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.CREAM, 0, 0))
	rotate_hint.get_node("Label").add_theme_color_override("font_color", UiStyle.NAVY)


## Fila de arriba: fecha, velocidades, dinero, reputación y energía en píldoras.
func _build_top_row() -> void:
	var row: HBoxContainer = %Row
	_menu_button = UiStyle.button("", "blanco", func(): game_menu.open(), Vector2(62, 62), 26, "menu")
	_menu_button.add_theme_constant_override("icon_max_width", 30)
	_menu_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_menu_button)
	row.move_child(_menu_button, 0)
	_pillify(time_label, "calendar", UiStyle.BLUE)
	# Las cuatro velocidades, juntas en una sola píldora (como un selector).
	var icons := { 0: "pause", 1: "play", 2: "ff", 4: "fff" }
	var speed_pill := PanelContainer.new()
	speed_pill.add_theme_stylebox_override("panel", UiStyle.box(Color(1, 1, 1, 0.94), 26, 4, true, UiStyle.LINE, 2))
	speed_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var speed_row := HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 2)
	speed_pill.add_child(speed_row)
	row.add_child(speed_pill)
	row.move_child(speed_pill, speed_buttons[0].get_index())
	for speed in speed_buttons:
		var b: Button = speed_buttons[speed]
		b.get_parent().remove_child(b)
		speed_row.add_child(b)
		b.text = ""
		b.icon = UiStyle.icon(icons[speed])
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.expand_icon = false
		b.custom_minimum_size = Vector2(58, 50)
		b.add_theme_constant_override("icon_max_width", 26)
		UiStyle.style_tab(b, UiStyle.BLUE, Color.WHITE, Color(0, 0, 0, 0), UiStyle.BLUE_DARK)
	# Lo que hace el gestor baja a la segunda fila.
	row.remove_child(info_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	row.move_child(spacer, money_label.get_index())
	_pillify(money_label, "money", UiStyle.GREEN)
	_pillify(rating_label, "star", UiStyle.YELLOW_DARK)
	_energy_label = Label.new()
	row.add_child(_energy_label)
	_pillify(_energy_label, "bolt", UiStyle.ORANGE)


## Mete una etiqueta de la barra en una píldora blanca con su icono.
func _pillify(label: Label, icon_name: String, color: Color) -> void:
	var row := label.get_parent()
	var index := label.get_index()
	row.remove_child(label)
	var pill := PanelContainer.new()
	var style := UiStyle.box(Color(1, 1, 1, 0.94), 26, 16, true, UiStyle.LINE, 2)
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	pill.add_theme_stylebox_override("panel", style)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var inner := HBoxContainer.new()
	inner.add_theme_constant_override("separation", 8)
	pill.add_child(inner)
	inner.add_child(UiStyle.icon_rect(icon_name, color, 28))
	label.add_theme_font_override("font", UiStyle.font(800))
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", UiStyle.NAVY)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inner.add_child(label)
	row.add_child(pill)
	row.move_child(pill, index)


## Segunda fila: cómo va el servicio (izquierda) y qué hace el gestor (derecha, se toca
## para darle órdenes).
func _build_status_row() -> void:
	_status_row = HBoxContainer.new()
	_status_row.add_theme_constant_override("separation", 14)
	_status_row.anchor_right = 1.0
	_status_row.offset_left = 24.0
	_status_row.offset_right = -24.0
	_status_row.offset_top = 92.0
	_status_row.offset_bottom = 152.0
	_status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status_row)
	move_child(_status_row, top_bar.get_index() + 1)
	var service := PanelContainer.new()
	var service_style := UiStyle.box(Color(1, 1, 1, 0.9), 22, 14, true, UiStyle.LINE, 2)
	service_style.content_margin_top = 6
	service_style.content_margin_bottom = 6
	service.add_theme_stylebox_override("panel", service_style)
	service.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 10)
	service.add_child(srow)
	_service_chip = UiStyle.chip("Cerrado", UiStyle.MUTED, "", 18)
	srow.add_child(_service_chip)
	stats_label.get_parent().remove_child(stats_label)
	stats_label.visible = true
	stats_label.add_theme_font_override("font", UiStyle.font(700))
	stats_label.add_theme_font_size_override("font_size", 20)
	stats_label.add_theme_color_override("font_color", UiStyle.INK)
	srow.add_child(stats_label)
	_status_row.add_child(service)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_row.add_child(spacer)
	_manager_pill = PanelContainer.new()
	var manager_style := UiStyle.box(Color(1, 1, 1, 0.9), 28, 10, true, UiStyle.LINE, 2)
	manager_style.content_margin_right = 16
	manager_style.content_margin_top = 6
	manager_style.content_margin_bottom = 6
	_manager_pill.add_theme_stylebox_override("panel", manager_style)
	_manager_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_manager_pill.custom_minimum_size = Vector2(380, 0)
	_manager_pill.tooltip_text = "Toca para decirle al gestor qué hacer"
	_manager_pill.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not computer.visible:
			open_self_dialogue())
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 12)
	mrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_manager_pill.add_child(mrow)
	mrow.add_child(UiStyle.icon_badge("chef", UiStyle.BLUE_SOFT, UiStyle.BLUE, 40))
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", -4)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mrow.add_child(texts)
	texts.add_child(UiStyle.label("Gestor", 15, UiStyle.MUTED, 800))
	info_label.add_theme_font_override("font", UiStyle.font(800))
	info_label.add_theme_font_size_override("font_size", 19)
	info_label.add_theme_color_override("font_color", UiStyle.NAVY)
	info_label.custom_minimum_size = Vector2(290, 0)
	info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(info_label)
	mrow.add_child(UiStyle.icon_rect("chevron_down", UiStyle.MUTED, 20))
	_status_row.add_child(_manager_pill)


## Barra de navegación de abajo: un dock flotante con iconos de app (baldosa de color con
## el dibujo en blanco, ui/icons/app_*.svg) y su nombre debajo. Al tocar, el icono se
## hunde y rebota.
func _build_nav() -> void:
	var dock := UiStyle.box(Color(1, 1, 1, 0.9), 36, 0, true, Color(1, 1, 1, 1), 2)
	dock.content_margin_left = 18
	dock.content_margin_right = 18
	dock.content_margin_top = 10
	dock.content_margin_bottom = 8
	dock.shadow_color = Color(0.1, 0.16, 0.3, 0.22)
	dock.shadow_size = 18
	dock.shadow_offset = Vector2(0, 6)
	bottom_bar.add_theme_stylebox_override("panel", dock)
	# Se ajusta a lo que mide: centrado abajo y separado del borde.
	bottom_bar.offset_left = -DOCK_WIDTH / 2.0
	bottom_bar.offset_right = DOCK_WIDTH / 2.0
	bottom_bar.offset_top = -132.0
	bottom_bar.offset_bottom = -12.0
	var nav: HBoxContainer = %Nav
	nav.add_theme_constant_override("separation", 6)
	for entry in NAV:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(124, 112)
		b.tooltip_text = entry[1]
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		var column := VBoxContainer.new()
		column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_theme_constant_override("separation", 4)
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(column)
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(TILE, TILE)
		holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.pivot_offset = Vector2(TILE, TILE) / 2.0
		column.add_child(holder)
		var tile := TextureRect.new()
		tile.texture = load("res://ui/icons/app_%s.svg" % entry[0])
		tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tile.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(tile)
		var label := UiStyle.label(entry[1], 20, UiStyle.NAVY, 800)
		if entry[0] == "cocina":
			_kitchen_label = label
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(label)
		b.button_down.connect(func(): _bounce(holder, 0.86, 0.08))
		b.button_up.connect(func(): _bounce(holder, 1.0, 0.25))
		nav.add_child(b)
		_nav_buttons[entry[0]] = b
		_nav_tiles[entry[0]] = holder
		if entry[0] == "construir":
			build_button = b
		else:
			b.pressed.connect(_open_office.bind(entry[3]))
	# Aviso de cosas pendientes en la esquina del icono de la Oficina.
	_office_badge = Label.new()
	_office_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_office_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_office_badge.offset_left = -18.0
	_office_badge.offset_right = 14.0
	_office_badge.offset_top = -10.0
	_office_badge.offset_bottom = 22.0
	_office_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_office_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_office_badge.add_theme_font_override("font", UiStyle.font(900))
	_office_badge.add_theme_font_size_override("font_size", 18)
	_office_badge.add_theme_color_override("font_color", Color.WHITE)
	_office_badge.add_theme_stylebox_override("normal", UiStyle.box(UiStyle.RED, 16, 0, false, Color.WHITE, 3))
	_office_badge.hide()
	_nav_tiles["oficina"].add_child(_office_badge)


## Tamaño de los iconos del dock y ancho del dock.
const TILE := 64.0
const DOCK_WIDTH := 850.0
var _nav_tiles := {}


func _bounce(node: Control, to: float, time: float) -> void:
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector2(to, to), time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Abre una sección del ordenador: si ya está abierto, al momento; si no, el gestor va al
## despacho y se abre al llegar.
func _open_office(module: String) -> void:
	if computer.visible:
		computer.show_module(module)
		return
	if _bar_navigation and ComputerScreen.BAR_MODULES.has(module):
		open_bar(module)
		return
	dialogue.close()
	if not Game.sim.layout.objects.has("ordenador"):
		# El aviso de gestión debe verse en el editor, donde los avisos flotantes se ocultan.
		var desk_space := not Game.sim.layout.cells_for("ordenador").is_empty()
		computer.build_requested.emit("equipo" if desk_space else "habitaciones")
		if desk_space:
			build_panel.build.choose("ordenador")
			build_panel.build.message = "Para gestionar el local, coloca el ordenador y deja espacio para la silla."
		else:
			build_panel.build.message = "Para gestionar el local, dibuja una zona libre fuera de la entrada y añade el ordenador en Decorar → Equipo."
		build_panel.build.refresh()
		return
	_pending_module = module
	Game.sim.order_manager_use("ordenador")
	show_info("Yendo al despacho…")


## Consultar el mostrador no interrumpe una tanda ni la atención a una mesa.
func open_bar(module := "cocina") -> void:
	dialogue.close()
	if Game.sim.manager.target_object == "ordenador":
		Game.sim.stop_manager()
	_pending_module = ""
	computer.open(module, true)


## Conecta el modo construcción (lo crea la escena principal).
func setup_build(build: BuildMode) -> void:
	build_panel.setup(build)
	build.changed.connect(_on_build_changed)
	_on_build_changed()


func _on_build_changed() -> void:
	var building := build_panel.build != null and build_panel.build.active
	bottom_bar.visible = not building
	_status_row.visible = not building
	build_button.disabled = building
	for s in speed_buttons:
		speed_buttons[s].disabled = building
	_menu_button.disabled = building
	if building:
		show_info("Modo construcción · el tiempo está parado")
	else:
		follow_manager()


## Se puede encargar el género desde que hay mostrador, incluso antes de poner taburetes.
func _refresh_bar_navigation() -> void:
	var sim := Game.sim
	_bar_navigation = sim.pantry.plan()["barra"] and (not sim.layout.kitchen_works() or not sim.layout.objects.has("ordenador"))
	_kitchen_label.text = "Barra" if _bar_navigation else "Cocina"
	_nav_buttons["cocina"].tooltip_text = _kitchen_label.text


func _process(delta: float) -> void:
	# En el navegador del móvil no se puede forzar la horizontal: avisamos.
	var window := get_viewport().get_visible_rect().size
	rotate_hint.visible = window.x < window.y
	wall_view.visible = not (computer.visible or day_report.is_visible_in_tree() or game_menu.visible or dialogue.visible)
	var sim := Game.sim
	# Si la conversación se corta (la persona se va, o mandas al gestor a otro sitio).
	if dialogue.visible and not dialogue.is_self() and sim.manager.state != Manager.State.HABLANDO:
		dialogue.hide()
		dialogue.target = {}
		follow_manager()
	if _follow_manager:
		info_label.text = sim.manager.describe()
	time_label.text = "%s · %02d:%02d" % [Calendar.short_text(Game.clock.get_day() - 1), Game.clock.get_hour(), Game.clock.get_minute()]
	money_label.text = "%s €" % format_money(sim.finances.money)
	rating_label.text = ("%.1f / 5" % sim.average_stars()).replace(".", ",")
	_energy_label.text = "%d %%" % roundi(sim.manager.energy)
	var open := sim.is_open_for_new_customers()
	var chip_label: Label = _service_chip.get_child(0).get_child(0)
	chip_label.text = "Abierto" if open else "Cerrado"
	chip_label.add_theme_color_override("font_color", UiStyle.GREEN.darkened(0.2) if open else UiStyle.MUTED)
	_service_chip.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.GREEN_SOFT if open else UiStyle.SOFT, 16, 14))
	var idle := not open and sim.customers_inside() == 0
	var missing: Array[String] = []
	if idle:
		missing = sim.missing_essentials()
	if not missing.is_empty() and not LotPlan.missing(sim.layout).is_empty():
		stats_label.text = "Obra en curso · En Muros puedes completar el edificio o el patio"
	elif idle and (not missing.is_empty() or sim.menu.is_empty()):
		if sim.menu.is_empty():
			if missing.has("Cocina"):
				missing.erase("Despensa")
				missing[missing.find("Cocina")] = "Barra con taburete o cocina con despensa"
			missing.append("Carta")
		stats_label.text = "Para abrir · " + " · ".join(missing)
	else:
		var stats := "En el local %d · Atendidos %d · Perdidos %d" % [
			sim.customers_inside(), sim.day_stats["clientes_servidos"], sim.day_stats["grupos_perdidos"]]
		if not _bar_navigation:
			stats += " · En cocina %d" % (sim.kitchen_queue.size() + _dishes_cooking())
		elif sim.layout.bar_stove():
			stats += " · En vitrina %d" % sim.prepared.total()
		stats_label.text = stats
	# Las cosas pendientes del ordenador, en la Oficina de la barra de abajo.
	_badge_left -= delta
	if _badge_left <= 0.0:
		_badge_left = 1.0
		var pending: int = computer.pending_count()
		_office_badge.visible = pending > 0
		_office_badge.text = str(pending)
	var building := build_panel.build != null and build_panel.build.active
	bottom_bar.visible = not building and not dialogue.visible and not computer.visible and not day_report.visible
	_status_row.visible = not building and not computer.visible
	toasts.visible = not building


## Si es true, el texto de arriba muestra en directo lo que hace el gestor.
var _follow_manager := false


func show_info(text: String) -> void:
	info_label.text = text
	_follow_manager = false


## Muestra en directo lo que está haciendo el gestor.
func follow_manager() -> void:
	_follow_manager = true


## ¿Hay interfaz bajo ese punto de la pantalla? (para no mover al gestor al tocar botones)
func blocks_point(screen_pos: Vector2) -> bool:
	if computer.visible or day_report.is_visible_in_tree() or rotate_hint.visible or game_menu.visible:
		return true
	if dialogue.visible and dialogue.get_global_rect().has_point(screen_pos):
		return true
	if toasts.visible and toasts.covers(screen_pos):
		return true
	if build_panel != null and build_panel.covers(screen_pos):
		return true
	if wall_view != null and wall_view.visible and wall_view.get_global_rect().has_point(screen_pos):
		return true
	if _status_row.visible:
		for child in _status_row.get_children():
			if child is PanelContainer and child.get_global_rect().has_point(screen_pos):
				return true
	if bottom_bar.visible and bottom_bar.get_global_rect().has_point(screen_pos):
		return true
	return top_bar.get_global_rect().has_point(screen_pos)


func _on_manager_started_talking(target: Dictionary) -> void:
	dialogue.open(target)
	follow_manager()


func _on_panel_closed() -> void:
	if Game.sim.manager.using == "ordenador":
		Game.sim.stop_manager()
	follow_manager()


## Al terminar de hablar, el gestor queda libre (salvo que se haya puesto a trabajar).
func _on_dialogue_closed() -> void:
	if Game.sim.manager.state == Manager.State.HABLANDO:
		Game.sim.stop_manager()
	follow_manager()


## Tocar al gestor: ¿qué hago ahora?
func open_self_dialogue() -> void:
	dialogue.open({ "entity": Game.sim.manager, "member": 0 })
	follow_manager()


func _on_manager_started_using(object_id: String) -> void:
	if object_id == "ordenador":
		computer.open(_pending_module)
		_pending_module = ""
		follow_manager()


func _dishes_cooking() -> int:
	var n: int = Game.sim.manager.tickets.size()
	for c in Game.sim.cooks():
		n += c.tickets.size()
	return n


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and event.keycode == KEY_ESCAPE and not build_panel.visible and not computer.visible:
		if game_menu.visible:
			game_menu.close()
		else:
			game_menu.open()
	if event.is_pressed() and event.keycode == KEY_SPACE and not build_panel.visible and not game_menu.visible:
		Game.clock.toggle_pause()


func _on_speed_changed(speed: int) -> void:
	for s in speed_buttons:
		speed_buttons[s].button_pressed = s == speed


func _on_day_closed(report: Dictionary) -> void:
	Game.clock.set_speed(0)
	day_report.show_report(report)


## 25000 -> "25.000"
static func format_money(value: float) -> String:
	var prefix := "-" if value < 0.0 else ""
	var digits := str(int(absf(value)))
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += "."
		out += digits[i]
	return prefix + out
