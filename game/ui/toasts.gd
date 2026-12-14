class_name Toasts
extends VBoxContainer
## Avisos que aparecen un momento (un plato que se cae, un cliente habitual...). Tocar uno
## lleva la cámara al sitio donde ha pasado.

signal pressed(cell: Vector2i)

const LIFETIME := 6.0
const MAX_SHOWN := 3


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func add(text: String, cell: Vector2i) -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var style := UiStyle.box(Color(1, 1, 1, 0.93), 24, 12, true, UiStyle.LINE, 2)
	style.content_margin_left = 8
	style.content_margin_right = 16
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	var hover := style.duplicate() as StyleBoxFlat
	hover.bg_color = UiStyle.CREAM
	for state in ["normal", "focus"]:
		b.add_theme_stylebox_override(state, style)
	for state in ["hover", "pressed"]:
		b.add_theme_stylebox_override(state, hover)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	row.add_child(UiStyle.icon_badge("bell", UiStyle.BLUE_SOFT, UiStyle.BLUE, 36))
	var label := UiStyle.label(text, 19, UiStyle.NAVY, 800)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	row.add_child(UiStyle.icon_rect("chevron_right", UiStyle.FAINT, 20))
	# El botón no calcula el tamaño de lo que lleva dentro: se lo damos.
	var fit := func():
		b.custom_minimum_size = row.get_combined_minimum_size() + Vector2(style.content_margin_left + style.content_margin_right,
				style.content_margin_top + style.content_margin_bottom)
		row.position = Vector2(style.content_margin_left, style.content_margin_top)
	row.minimum_size_changed.connect(fit)
	fit.call()
	b.pressed.connect(func():
		pressed.emit(cell)
		b.queue_free())
	add_child(b)
	while get_child_count() > MAX_SHOWN:
		var oldest := get_child(0)
		remove_child(oldest)
		oldest.queue_free()
	var tween := create_tween()
	tween.tween_interval(LIFETIME)
	tween.tween_property(b, "modulate:a", 0.0, 0.6)
	tween.tween_callback(b.queue_free)


## ¿Hay un aviso bajo ese punto de la pantalla?
func covers(screen_pos: Vector2) -> bool:
	for child in get_children():
		if child is Control and child.get_global_rect().has_point(screen_pos):
			return true
	return false
