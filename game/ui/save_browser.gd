class_name SaveBrowser
extends Control
## «Cargar partida»: a la izquierda, las partidas (cada restaurante); a la derecha, los
## guardados de la elegida (autoguardado, inicios de día y manuales), cada uno con su día,
## hora, dinero y cuándo se guardó. Se abre desde el menú principal y desde el menú de la
## partida. Borrar pide un segundo toque.

signal closed

## Tipo de guardado -> [texto, icono, color].
const KINDS := {
	SaveLibrary.TYPE_AUTO: ["Autoguardado", "clock", UiStyle.BLUE],
	SaveLibrary.TYPE_DAY: ["Inicio del día %d", "sun", UiStyle.ORANGE],
	SaveLibrary.TYPE_MANUAL: ["Guardado manual", "save", UiStyle.GREEN],
}

var _games: Array[Dictionary] = []
var _selected := 0
var _game_list: VBoxContainer
var _save_list: VBoxContainer
var _save_title: Label
## Botón de borrar que espera el segundo toque.
var _armed: Button


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.09, 0.14, 0.24, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 70
	panel.offset_right = -70
	panel.offset_top = 50
	panel.offset_bottom = -50
	panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.CREAM, 34, 30, true, UiStyle.LINE, 2))
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	panel.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	column.add_child(head)
	head.add_child(UiStyle.icon_badge("save", UiStyle.BLUE_SOFT, UiStyle.BLUE_DARK, 64))
	var title := UiStyle.label("Cargar partida", 44, UiStyle.NAVY, 900)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiStyle.button("Volver", "blanco", close, Vector2(200, 66), 26, "close"))

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 26)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(560, 0)
	left.add_theme_constant_override("separation", 10)
	body.add_child(left)
	left.add_child(UiStyle.label("Tus restaurantes", 24, UiStyle.MUTED, 800))
	_game_list = _scroll_list(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	body.add_child(right)
	_save_title = UiStyle.label("", 24, UiStyle.MUTED, 800)
	right.add_child(_save_title)
	_save_list = _scroll_list(right)


func _ready() -> void:
	refresh()


func close() -> void:
	closed.emit()
	queue_free()


## Vuelve a leer las partidas del disco y redibuja.
func refresh() -> void:
	_games = Game.library.games()
	_selected = clampi(_selected, 0, maxi(_games.size() - 1, 0))
	_armed = null
	_fill_games()
	_fill_saves()


func _scroll_list(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	scroll.add_child(list)
	return list


func _fill_games() -> void:
	for child in _game_list.get_children():
		child.queue_free()
	if _games.is_empty():
		var empty := UiStyle.label("Aún no hay partidas guardadas. Empieza una con «Nueva partida»: se guarda sola.", 24, UiStyle.MUTED, 700, true)
		_game_list.add_child(empty)
		return
	for i in _games.size():
		_game_list.add_child(_game_card(i))


## Tarjeta de una partida: nombre, en qué día va y cuándo se jugó.
func _game_card(i: int) -> Control:
	var game: Dictionary = _games[i]
	var last: Dictionary = game["ultimo"]
	var selected := i == _selected
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 118)
	UiStyle.style_button(b, "claro" if selected else "blanco")
	if selected:
		var style: StyleBoxFlat = b.get_theme_stylebox("normal").duplicate()
		style.border_color = UiStyle.BLUE
		style.set_border_width_all(4)
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(state, style)
	b.pressed.connect(func():
		_selected = i
		_armed = null
		_fill_games()
		_fill_saves())
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 18
	row.offset_right = -18
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var col := StartScreen.DISTRICT_COLORS.get(last.get("barrio", ""), UiStyle.BLUE) as Color
	row.add_child(UiStyle.icon_badge(StartScreen.DISTRICT_ICONS.get(last.get("barrio", ""), "pin"), col.lightened(0.78), col.darkened(0.1), 70))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texts.add_theme_constant_override("separation", 0)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(texts)
	var name_label := UiStyle.label(game["nombre"], 27, UiStyle.NAVY, 900)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(name_label)
	var line := UiStyle.label("Día %d · %s €  ·  %s" % [last["dia"], HUD.format_money(last["dinero"]), SaveLibrary.when_text(last["guardado"])], 21, UiStyle.MUTED, 700)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(line)
	if game["partida"] == Game.game_id and Game.has_game():
		row.add_child(UiStyle.chip("Jugando", UiStyle.GREEN, "play", 18))
	return b


func _fill_saves() -> void:
	for child in _save_list.get_children():
		child.queue_free()
	if _games.is_empty():
		_save_title.text = ""
		return
	var game: Dictionary = _games[_selected]
	_save_title.text = "Guardados de %s" % game["nombre"]
	for meta in game["guardados"]:
		_save_list.add_child(_save_row(meta))
	var forget := UiStyle.button("Borrar esta partida entera", "fantasma", Callable(), Vector2(0, 58), 22, "trash")
	forget.size_flags_horizontal = Control.SIZE_SHRINK_END
	forget.pressed.connect(_confirm_delete.bind(forget, func(): Game.library.delete_game(game["partida"])))
	_save_list.add_child(forget)


## Fila de un guardado: tipo, día y hora de juego, dinero, cuándo; Cargar y Borrar.
func _save_row(meta: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.card(20, 24))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)
	var kind: Array = KINDS.get(meta["tipo"], KINDS[SaveLibrary.TYPE_AUTO])
	row.add_child(UiStyle.icon_badge(kind[1], (kind[2] as Color).lightened(0.8), (kind[2] as Color).darkened(0.1), 60))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	texts.add_child(UiStyle.label(SaveLibrary.kind_text(meta), 26, UiStyle.NAVY, 900))
	texts.add_child(UiStyle.label("Día %d · %s  ·  %s €  ·  %s" % [meta["dia"], meta["hora"], HUD.format_money(meta["dinero"]), SaveLibrary.when_text(meta["guardado"])], 21, UiStyle.MUTED, 700))
	var delete := UiStyle.button("", "blanco", Callable(), Vector2(66, 66), 26, "trash")
	delete.pressed.connect(_confirm_delete.bind(delete, func(): Game.library.delete(meta["ruta"])))
	row.add_child(delete)
	var load_button := UiStyle.button("Cargar", "amarillo", func(): Game.load_save(meta["ruta"]), Vector2(190, 66), 26, "play")
	row.add_child(load_button)
	return panel


## Primer toque: el botón se pone rojo y pregunta; segundo toque: se borra.
func _confirm_delete(button: Button, action: Callable) -> void:
	if _armed == button:
		action.call()
		refresh()
		return
	if _armed != null and is_instance_valid(_armed):
		_disarm(_armed)
	_armed = button
	button.set_meta("antes", [button.text, button.custom_minimum_size])
	UiStyle.style_button(button, "rojo")
	button.text = "¿Borrar?" if button.text == "" else "Toca otra vez para borrar"
	button.custom_minimum_size.x = maxf(button.custom_minimum_size.x, 150)


func _disarm(button: Button) -> void:
	var before: Array = button.get_meta("antes")
	button.text = before[0]
	button.custom_minimum_size = before[1]
	UiStyle.style_button(button, "blanco" if before[0] == "" else "fantasma")
