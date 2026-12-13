class_name GameMenu
extends Control
## Menú de la partida (botón ☰ de arriba a la izquierda): seguir jugando, guardar,
## cargar otra y salir al menú principal. Mientras está abierto, el tiempo se para.

var _info: Label
var _speed_before := 1
var _browser: SaveBrowser


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.09, 0.14, 0.24, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			close())
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(660, 0)
	panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.CREAM, 34, 34, true, UiStyle.LINE, 2))
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)
	var title := UiStyle.label("Partida", 44, UiStyle.NAVY, 900)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	_info = UiStyle.label("", 22, UiStyle.MUTED, 700, true)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_info)
	column.add_child(UiStyle.button("Seguir jugando", "amarillo", close, Vector2(0, 90), 32, "play"))
	column.add_child(UiStyle.button("Guardar partida", "blanco", _save, Vector2(0, 90), 32, "save"))
	column.add_child(UiStyle.button("Cargar partida", "blanco", _open_browser, Vector2(0, 90), 32, "layers"))
	column.add_child(UiStyle.button("Salir al menú principal", "blanco", func(): Game.quit_to_menu(), Vector2(0, 90), 32, "door_out"))


func open() -> void:
	_speed_before = Game.clock.speed
	Game.clock.set_speed(0)
	_info.text = "%s\nSe guarda sola cada hora de juego y al salir." % Game.game_name
	visible = true


func close() -> void:
	if is_instance_valid(_browser):
		_browser.close()
	visible = false
	Game.clock.set_speed(_speed_before)


func _save() -> void:
	if Game.save_manual():
		_info.text = "Guardada: Día %d · %02d:%02d\nLa encontrarás en «Cargar partida»." % [Game.clock.get_day(), Game.clock.get_hour(), Game.clock.get_minute()]
	else:
		_info.text = "No se ha podido guardar. Prueba otra vez."


func _open_browser() -> void:
	if is_instance_valid(_browser):
		return
	_browser = SaveBrowser.new()
	add_child(_browser)
