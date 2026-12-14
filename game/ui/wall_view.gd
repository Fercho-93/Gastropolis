class_name WallView
extends PanelContainer
## Cómo se ven las paredes, como el control de los Sims: tres botones siempre a mano (también
## jugando, no solo al construir) con paredes subidas, cortadas (se bajan las que tapan la
## vista) o bajadas. Va pegado al borde derecho de la pantalla.

signal changed(mode: String)

const MODES := [["subidas", "Paredes subidas"], ["cortadas", "Paredes cortadas: se bajan las que tapan"], ["bajadas", "Paredes bajadas"]]

var _buttons := {}


func _init() -> void:
	add_theme_stylebox_override("panel", UiStyle.box(Color(1, 1, 1, 0.9), 24, 5, true, UiStyle.LINE, 2))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	for entry in MODES:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(58, 54)
		b.tooltip_text = entry[1]
		b.pressed.connect(_choose.bind(entry[0]))
		var glyph := Glyph.new(entry[0])
		glyph.set_anchors_preset(Control.PRESET_FULL_RECT)
		b.add_child(glyph)
		column.add_child(b)
		_buttons[entry[0]] = b
	_restyle()


func _choose(mode: String) -> void:
	RoomFinishes.wall_mode = mode
	_restyle()
	changed.emit(mode)


## Vuelve a pintar los botones (por si el modo se cambió desde otro sitio).
func refresh() -> void:
	_restyle()


func _restyle() -> void:
	for mode in _buttons:
		var on: bool = mode == RoomFinishes.wall_mode
		var b: Button = _buttons[mode]
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(state, UiStyle.box(UiStyle.BLUE if on else Color(0, 0, 0, 0), 20, 0))
		(b.get_child(0) as Glyph).on = on
		b.get_child(0).queue_redraw()


## Dibujo del botón: un rincón de pared en perspectiva, entero, cortado o bajado.
class Glyph extends Control:
	var mode := ""
	var on := false

	func _init(m: String) -> void:
		mode = m
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var ink := Color.WHITE if on else UiStyle.NAVY
		var floor_c := Color(ink, 0.25)
		var c := size / 2.0 + Vector2(0, 5)
		# Suelo en rombo.
		var floor_pts := PackedVector2Array([c + Vector2(0, -12), c + Vector2(22, 0), c + Vector2(0, 12), c + Vector2(-22, 0)])
		draw_colored_polygon(floor_pts, floor_c)
		# Dos paredes del fondo (izquierda y derecha) con la altura del modo.
		var back_h := 24.0 if mode != "bajadas" else 5.0
		var left := PackedVector2Array([c + Vector2(-22, 0), c + Vector2(0, -12), c + Vector2(0, -12 - back_h), c + Vector2(-22, -back_h)])
		var right := PackedVector2Array([c + Vector2(0, -12), c + Vector2(22, 0), c + Vector2(22, -back_h), c + Vector2(0, -12 - back_h)])
		draw_colored_polygon(left, Color(ink, 0.85))
		draw_colored_polygon(right, Color(ink, 0.6))
		# Pared de delante: entera solo con las paredes subidas.
		if mode == "subidas":
			var front := PackedVector2Array([c + Vector2(-22, 0), c + Vector2(0, 12), c + Vector2(0, -8), c + Vector2(-22, -20)])
			draw_colored_polygon(front, Color(ink, 0.45))
		else:
			var stub := PackedVector2Array([c + Vector2(-22, 0), c + Vector2(0, 12), c + Vector2(0, 7), c + Vector2(-22, -5)])
			draw_colored_polygon(stub, Color(ink, 0.45))
