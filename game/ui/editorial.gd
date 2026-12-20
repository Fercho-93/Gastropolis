class_name Editorial
extends RefCounted
## Estilo «editorial» de las pantallas de inicio (menú principal, elegir barrio y elegir
## local): papel claro, tinta casi negra, solo tipografía y líneas finas, sin dibujos ni
## iconos. Aquí están la paleta, las tipografías y las piezas que comparten las tres, para
## que se vean iguales y no se repita el código.
## Tipografías con licencia OFL (ui/fonts): Instrument Serif para nombres y títulos, Inter
## para el texto.

const PAPER := Color("f5f2ec")
const INK := Color("1d1c1a")
const MUTED := Color("77736b")
const FAINT := Color("b4afa5")
const LINE := Color("dcd7cd")
const RED := Color("a8443a")
const GREEN := Color("4d7a52")
const AMBER := Color("a07030")
## Un toque de color por barrio, apagado, solo en un punto junto al nombre.
const ACCENTS := {
	"universitario": Color("4f6d8f"),
	"oficinas": Color("6d6787"),
	"alternativo": Color("9a5f6f"),
	"acomodado": Color("a07444"),
	"casco_historico": Color("a68a3c"),
	"residencial": Color("5f8060"),
	"paseo_maritimo": Color("4a8588"),
	"obrero": Color("9a5444"),
}
const SERIF_PATH := "res://ui/fonts/instrument-serif-400.woff2"
const SANS_PATH := "res://ui/fonts/inter-variable.woff2"
## Márgenes de la página (en píxeles de la pantalla de 1920 × 1080).
const MARGIN_X := 120
const MARGIN_TOP := 56
const MARGIN_BOTTOM := 64

static var _fonts := {}


static func accent(barrio_id: String) -> Color:
	return ACCENTS.get(barrio_id, INK)


## Serif fina para los nombres y los títulos.
static func serif() -> Font:
	if not _fonts.has("serif"):
		_fonts["serif"] = load(SERIF_PATH)
	return _fonts["serif"]


## Sans neutra para el texto (fuente variable: se elige el grosor y el espaciado).
static func sans(weight: int = 400, spacing: int = 0) -> Font:
	var key := "sans_%d_%d" % [weight, spacing]
	if not _fonts.has(key):
		var f := FontVariation.new()
		f.base_font = load(SANS_PATH)
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		f.spacing_glyph = spacing
		_fonts[key] = f
	return _fonts[key]


static func label(text: String, font: Font, size: int, color: Color, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Rótulo pequeño en mayúsculas y espaciado (como «LOCALES»).
static func caps(text: String, color: Color = MUTED, size: int = 17) -> Label:
	return label(text.to_upper(), sans(600, 3), size, color)


static func hairline(color: Color = LINE, vertical: bool = false) -> ColorRect:
	var line := ColorRect.new()
	line.color = color
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size = Vector2(2, 0) if vertical else Vector2(0, 1.5)
	return line


static func space(parent: Control, height: float, width: float = 0.0) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(width, height)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gap)
	return gap


## Fondo de papel a toda pantalla.
static func add_paper(parent: Control) -> void:
	var paper := ColorRect.new()
	paper.color = PAPER
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(paper)


## Página con los márgenes de siempre. Devuelve la columna donde poner el contenido.
static func add_page(parent: Control) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, MARGIN_X)
	margin.add_theme_constant_override("margin_top", MARGIN_TOP)
	margin.add_theme_constant_override("margin_bottom", MARGIN_BOTTOM)
	parent.add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 0)
	margin.add_child(page)
	return page


## Botón de solo texto (como «← Menú»): gris y en tinta al tocarlo.
static func text_button(text: String, action: Callable, size: int = 21) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", sans(500))
	b.add_theme_font_size_override("font_size", size)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		var c := MUTED
		if state in ["font_hover_color", "font_pressed_color"]:
			c = INK
		elif state == "font_disabled_color":
			c = FAINT
		b.add_theme_color_override(state, c)
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, empty)
	b.pressed.connect(action)
	return b


## Botón principal: rectángulo de tinta con el texto en papel y esquinas apenas redondeadas.
static func primary_button(text: String, action: Callable, min_size: Vector2 = Vector2(380, 84)) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_size
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override("font", sans(500, 1))
	b.add_theme_font_size_override("font_size", 24)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, PAPER)
	b.add_theme_color_override("font_disabled_color", Color(PAPER, 0.8))
	var styles := {"normal": INK, "hover": Color("33312d"), "pressed": Color("000000"), "focus": INK, "disabled": FAINT}
	for state in styles:
		var sb := StyleBoxFlat.new()
		sb.bg_color = styles[state]
		sb.set_corner_radius_all(4)
		b.add_theme_stylebox_override(state, sb)
	b.pressed.connect(action)
	return b


## Cabecera de las pantallas de partida nueva: volver a la izquierda, la marca en el centro
## y un dato a la derecha (el presupuesto), sobre una línea fina.
static func add_header(page: Control, back_text: String, back_action: Callable, right_text: String) -> void:
	var top := HBoxContainer.new()
	page.add_child(top)
	var back := text_button("←  " + back_text, back_action)
	back.custom_minimum_size = Vector2(300, 0)
	back.alignment = HORIZONTAL_ALIGNMENT_LEFT
	top.add_child(back)
	var brand := caps("Gastrópolis", INK, 17)
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(brand)
	var right := label(right_text, sans(500), 21, MUTED)
	right.custom_minimum_size = Vector2(300, 0)
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(right)
	space(page, 22)
	page.add_child(hairline())
	space(page, 52)


## Fila de una lista (barrios, locales, opciones del menú): número, nombre en serif y un
## dato a la derecha. La elegida va en tinta y con su punto de color; las demás, en gris.
## Un toque la elige y un doble toque la confirma. Con `unavailable`, el nombre va tachado
## en gris claro (por ejemplo, un local que no llega con el presupuesto).
class ListRow extends Control:
	signal chosen(index: int)
	signal confirmed(index: int)
	var index := 0
	var unavailable := false
	var _dot: ColorRect
	var _num: Label
	var _name: Label
	var _right: Label

	func _init(i: int, title: String, right_text: String, dot_color: Color, height: float = 104.0, title_size: int = 50, numbered: bool = true) -> void:
		index = i
		custom_minimum_size = Vector2(0, height)
		mouse_filter = Control.MOUSE_FILTER_STOP
		var row := HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.add_theme_constant_override("separation", 0)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(row)
		_num = Editorial.label("%02d" % (i + 1) if numbered else "", Editorial.sans(500, 1), 18, Editorial.FAINT)
		_num.custom_minimum_size = Vector2(62 if numbered else 0, 0)
		_num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(_num)
		_name = Editorial.label(title, Editorial.serif(), title_size, Editorial.MUTED)
		_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(_name)
		_dot = ColorRect.new()
		_dot.color = dot_color
		_dot.custom_minimum_size = Vector2(10, 10)
		_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dot.modulate.a = 0.0
		row.add_child(_dot)
		Editorial.space(row, 0, 18)
		_right = Editorial.label(right_text, Editorial.sans(400), 19, Editorial.FAINT)
		_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(_right)
		gui_input.connect(_on_gui_input)

	func set_unavailable(on: bool) -> void:
		unavailable = on
		_name.add_theme_color_override("font_color", Editorial.FAINT if on else Editorial.MUTED)

	func _on_gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			chosen.emit(index)
			if e.double_click:
				confirmed.emit(index)

	func set_selected(on: bool) -> void:
		var rest := Editorial.FAINT if unavailable else Editorial.MUTED
		var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(_name, "theme_override_colors/font_color", Editorial.INK if on else rest, 0.25)
		t.tween_property(_num, "theme_override_colors/font_color", Editorial.INK if on else Editorial.FAINT, 0.25)
		t.tween_property(_right, "theme_override_colors/font_color", Editorial.MUTED if on else Editorial.FAINT, 0.25)
		t.tween_property(_dot, "modulate:a", 1.0 if on else 0.0, 0.25)


## Cifra de una ficha: rótulo pequeño, palabra en serif y, si se da `level`, un medidor de
## rayas. Devuelve [caja, valor, medidor o null].
static func figure(caption: String, segments: int = 0) -> Array:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	box.add_child(caps(caption, MUTED, 15))
	var value := label("", serif(), 42, INK)
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(value)
	var meter: HBoxContainer = null
	if segments > 0:
		meter = HBoxContainer.new()
		meter.add_theme_constant_override("separation", 6)
		for s in segments:
			var tick := ColorRect.new()
			tick.custom_minimum_size = Vector2(26, 3)
			meter.add_child(tick)
		box.add_child(meter)
	return [box, value, meter]


static func set_meter(meter: HBoxContainer, level: int) -> void:
	for s in meter.get_child_count():
		(meter.get_child(s) as ColorRect).color = INK if s < level else LINE


## Línea de texto con su rótulo a la izquierda, entre líneas finas. Devuelve el texto.
static func info_line(parent: Control, caption: String) -> Label:
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 16)
	pad.add_theme_constant_override("margin_bottom", 16)
	parent.add_child(pad)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	pad.add_child(row)
	var cap := caps(caption, MUTED, 15)
	cap.custom_minimum_size = Vector2(170, 0)
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(cap)
	var text := label("", sans(400), 21, INK, true)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("line_spacing", 4)
	row.add_child(text)
	parent.add_child(hairline())
	return text


## Aparición suave de un nodo (al cambiar de ficha o al entrar en la pantalla).
static func fade_in(node: CanvasItem, seconds: float = 0.3) -> Tween:
	node.modulate.a = 0.0
	var t := node.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(node, "modulate:a", 1.0, seconds)
	return t
