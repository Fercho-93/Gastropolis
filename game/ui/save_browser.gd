class_name SaveBrowser
extends Control
## «Cargar partida»: a la izquierda, las partidas (cada restaurante); a la derecha, los
## guardados de la elegida (autoguardado, inicios de día y manuales), cada uno con su día,
## hora, dinero y cuándo se guardó. Se abre desde el menú principal y desde el menú de la
## partida, a pantalla completa. Borrar pide un segundo toque.
## Estilo editorial (ver Editorial), como las pantallas de inicio.

signal closed

var _games: Array[Dictionary] = []
var _selected := 0
var _game_list: VBoxContainer
var _count: Label
var _detail: VBoxContainer
var _d_kicker: Label
var _d_name: Label
var _d_line: Label
var _save_list: VBoxContainer
## Botón de borrar que espera el segundo toque.
var _armed: Button


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Editorial.add_paper(self)
	var page := Editorial.add_page(self)
	Editorial.add_header(page, "Volver", close, "")
	# El dato de la derecha de la cabecera: cuántas partidas hay.
	var top := page.get_child(0) as HBoxContainer
	_count = top.get_child(top.get_child_count() - 1) as Label

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 0)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(columns)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(520, 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.8
	left.add_theme_constant_override("separation", 0)
	columns.add_child(left)
	left.add_child(Editorial.caps("Tus restaurantes"))
	Editorial.space(left, 10)
	left.add_child(Editorial.label("Cargar partida", Editorial.serif(), 104, Editorial.INK))
	Editorial.space(left, 34)
	left.add_child(Editorial.hairline())
	_game_list = _scroll_list(left)

	Editorial.space(columns, 0, 100)
	columns.add_child(Editorial.hairline(Editorial.LINE, true))
	Editorial.space(columns, 0, 90)

	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 0)
	columns.add_child(_detail)
	_d_kicker = Editorial.caps("")
	_detail.add_child(_d_kicker)
	Editorial.space(_detail, 8)
	_d_name = Editorial.label("", Editorial.serif(), 72, Editorial.INK)
	_d_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_detail.add_child(_d_name)
	_d_line = Editorial.label("", Editorial.sans(400), 22, Editorial.MUTED)
	_detail.add_child(_d_line)
	Editorial.space(_detail, 30)
	_detail.add_child(Editorial.hairline())
	_save_list = _scroll_list(_detail)


func _ready() -> void:
	refresh()
	Editorial.fade_in(self, 0.3)


func close() -> void:
	closed.emit()
	queue_free()


## Vuelve a leer las partidas del disco y redibuja.
func refresh() -> void:
	_games = Game.library.games()
	_selected = clampi(_selected, 0, maxi(_games.size() - 1, 0))
	_armed = null
	_count.text = "%d %s" % [_games.size(), "partida" if _games.size() == 1 else "partidas"]
	_fill_games()
	_fill_saves()


func _scroll_list(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 0)
	scroll.add_child(list)
	return list


func _fill_games() -> void:
	for child in _game_list.get_children():
		child.queue_free()
	if _games.is_empty():
		Editorial.space(_game_list, 24)
		_game_list.add_child(Editorial.label("Aún no hay partidas guardadas. Empieza una con «Nueva partida»: se guarda sola.",
				Editorial.sans(400), 22, Editorial.MUTED, true))
		return
	for i in _games.size():
		var game: Dictionary = _games[i]
		var playing: bool = game["partida"] == Game.game_id and Game.has_game()
		var row := Editorial.ListRow.new(i, game["nombre"],
				"Jugando" if playing else "Día %d" % game["ultimo"]["dia"],
				Editorial.accent(game["ultimo"].get("barrio", "")), 96, 42)
		row.chosen.connect(_select)
		_game_list.add_child(row)
		_game_list.add_child(Editorial.hairline())
		if i == _selected:
			row.set_selected(true)
	TouchList.prepare(_game_list.get_parent())


func _select(i: int) -> void:
	if i == _selected:
		return
	var rows := _game_list.get_children().filter(func(n): return n is Editorial.ListRow)
	if _selected < rows.size():
		rows[_selected].set_selected(false)
	_selected = i
	rows[i].set_selected(true)
	_armed = null
	_fill_saves()
	Editorial.fade_in(_detail)


func _fill_saves() -> void:
	for child in _save_list.get_children():
		child.queue_free()
	_detail.visible = not _games.is_empty()
	if _games.is_empty():
		return
	var game: Dictionary = _games[_selected]
	var last: Dictionary = game["ultimo"]
	var barrio: Dictionary = GameData.barrios.get(last.get("barrio", ""), {})
	_d_kicker.text = ("%02d  ·  %s" % [_selected + 1, barrio.get("nombre", "Restaurante")]).to_upper()
	_d_name.text = game["nombre"]
	_d_line.text = "Día %d  ·  %s €  ·  jugada %s" % [last["dia"], HUD.format_money(last["dinero"]), SaveLibrary.when_text(last["guardado"])]
	for meta in game["guardados"]:
		_save_list.add_child(_save_row(meta))
		_save_list.add_child(Editorial.hairline())
	Editorial.space(_save_list, 24)
	var forget := Editorial.text_button("Borrar esta partida entera", Callable(), 19)
	forget.size_flags_horizontal = Control.SIZE_SHRINK_END
	forget.pressed.connect(_confirm_delete.bind(forget, func(): Game.library.delete_game(game["partida"])))
	_save_list.add_child(forget)
	TouchList.prepare(_save_list.get_parent())


## Fila de un guardado: tipo, día y hora de juego, dinero, cuándo; Borrar y Cargar.
func _save_row(meta: Dictionary) -> Control:
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 18)
	pad.add_theme_constant_override("margin_bottom", 18)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	pad.add_child(row)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texts.add_theme_constant_override("separation", 2)
	row.add_child(texts)
	texts.add_child(Editorial.label(SaveLibrary.kind_text(meta), Editorial.serif(), 36, Editorial.INK))
	texts.add_child(Editorial.label("Día %d  ·  %s  ·  %s €  ·  %s" % [meta["dia"], meta["hora"], HUD.format_money(meta["dinero"]), SaveLibrary.when_text(meta["guardado"])],
			Editorial.sans(400), 19, Editorial.MUTED))
	var delete := Editorial.text_button("Borrar", Callable(), 19)
	delete.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	delete.pressed.connect(_confirm_delete.bind(delete, func(): Game.library.delete(meta["ruta"])))
	row.add_child(delete)
	row.add_child(Editorial.primary_button("Cargar   →", func(): Game.load_save(meta["ruta"]), Vector2(190, 66)))
	return pad


## Primer toque: el botón se pone rojo y pregunta; segundo toque: se borra.
func _confirm_delete(button: Button, action: Callable) -> void:
	if _armed == button:
		action.call()
		refresh()
		return
	if _armed != null and is_instance_valid(_armed):
		_disarm(_armed)
	_armed = button
	button.set_meta("antes", button.text)
	button.text = "Toca otra vez para borrar"
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, Editorial.RED)


func _disarm(button: Button) -> void:
	button.text = button.get_meta("antes")
	button.add_theme_color_override("font_color", Editorial.MUTED)
	for state in ["font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, Editorial.INK)
