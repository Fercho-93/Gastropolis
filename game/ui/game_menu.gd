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
	column.add_child(_volume_controls())


## Volumen de la música, el ambiente y los efectos (se guarda en el móvil).
func _volume_controls() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(UiStyle.label("Sonido", 26, UiStyle.NAVY, 900))
	var audio: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Audio") if Engine.get_main_loop() is SceneTree else null
	for key in [["musica", "Música"], ["ambiente", "Ambiente"], ["efectos", "Efectos"]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var caption := UiStyle.label(key[1], 24, UiStyle.INK, 800)
		caption.custom_minimum_size = Vector2(150, 0)
		row.add_child(caption)
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.custom_minimum_size = Vector2(0, 56)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.focus_mode = Control.FOCUS_NONE
		_style_slider(slider)
		if audio != null:
			slider.value = audio.volumes.get(key[0], 0.7)
			var k: String = key[0]
			slider.value_changed.connect(func(v: float): audio.set_volume(k, v))
		row.add_child(slider)
		box.add_child(row)
	return box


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


## Deslizador grande, para el dedo: barra gruesa y redondeada y un tirador de 44 px.
static func _style_slider(slider: HSlider) -> void:
	var track := UiStyle.box(UiStyle.LINE, 8, 0)
	track.content_margin_top = 7
	track.content_margin_bottom = 7
	slider.add_theme_stylebox_override("slider", track)
	var filled := UiStyle.box(UiStyle.BLUE, 8, 0)
	filled.content_margin_top = 7
	filled.content_margin_bottom = 7
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", filled)
	var knob := _knob_texture(44)
	slider.add_theme_icon_override("grabber", knob)
	slider.add_theme_icon_override("grabber_highlight", knob)


static func _knob_texture(size: int) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := size / 2.0
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - c, y + 0.5 - c).length()
			var a := clampf(c - d, 0.0, 1.0)
			var col := UiStyle.NAVY if d > c - 4.0 else Color.WHITE
			img.set_pixel(x, y, Color(col, a))
	return ImageTexture.create_from_image(img)
