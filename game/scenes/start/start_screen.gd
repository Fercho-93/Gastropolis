class_name StartScreen
extends Control
## Pantalla «Elige tu barrio»: el jugador elige en qué barrio abre su restaurante. Cada
## barrio tiene su gente, sus precios, su alquiler y sus horas fuertes.
## Estética editorial y sobria: papel claro, solo tipografía y líneas finas, sin dibujos ni
## iconos. A la izquierda la lista de barrios; a la derecha, la ficha del elegido.
## Las piezas estáticas de abajo (SelectCard, add_backdrop, add_footer...) las usan también el
## menú principal y «Elige tu local», que siguen con el estilo de siempre.

const INK := UiStyle.NAVY
const SOFT_INK := UiStyle.MUTED
const FAINT_INK := UiStyle.FAINT
const PAPER := UiStyle.PAPER
const DEFAULT_COLOR := UiStyle.BLUE

## Color, icono e ilustración de cada barrio.
const DISTRICT_COLORS := {
	"universitario": UiStyle.BLUE,
	"oficinas": UiStyle.PURPLE,
	"alternativo": UiStyle.PINK,
	"acomodado": UiStyle.ORANGE,
}
const DISTRICT_ICONS := {
	"universitario": "cap",
	"oficinas": "building",
	"alternativo": "music",
	"acomodado": "fork_knife",
}

## Paleta de esta pantalla: papel cálido, tinta casi negra y grises templados.
const ED_PAPER := Color("f5f2ec")
const ED_INK := Color("1d1c1a")
const ED_MUTED := Color("77736b")
const ED_FAINT := Color("b4afa5")
const ED_LINE := Color("dcd7cd")
## Un toque de color por barrio, apagado, solo en un punto junto al nombre.
const ED_ACCENTS := {
	"universitario": Color("4f6d8f"),
	"oficinas": Color("6d6787"),
	"alternativo": Color("9a5f6f"),
	"acomodado": Color("a07444"),
}
const SERIF_PATH := "res://ui/fonts/instrument-serif-400.woff2"
const SANS_PATH := "res://ui/fonts/inter-variable.woff2"

const BG_SHADER := """
shader_type canvas_item;
void fragment() {
	vec3 top = vec3(0.74, 0.86, 0.97);
	vec3 low = vec3(0.93, 0.96, 0.99);
	vec3 col = mix(top, low, smoothstep(0.0, 0.85, UV.y));
	float d = distance(UV * vec2(1.78, 1.0), vec2(1.45, 0.2));
	col = mix(col, vec3(1.0, 0.98, 0.92), smoothstep(0.34, 0.0, d) * 0.5);
	COLOR = vec4(col, 1.0);
}
"""

var _rows: Array = []  # una DistrictRow por barrio, en el orden de GameData.barrios
var _ids: Array = []
var _selected := -1
var _summaries: Dictionary = {}  # barrio -> DistrictSummary.build
var _detail: VBoxContainer
var _d_dot: ColorRect
var _d_index: Label
var _d_name: Label
var _d_text: Label
var _d_figures: Array = []  # [valor, medidor] de cada cifra
var _d_lines: Array = []  # textos de Horario, Clientela y Rivales
var _d_from: Label
var _choose: Button
var _detail_tw: Tween


# --- Tipografía ---------------------------------------------------------------------------

static var _ed_fonts := {}


## Serif fina para los nombres y los títulos (Instrument Serif).
static func serif() -> Font:
	if not _ed_fonts.has("serif"):
		_ed_fonts["serif"] = load(SERIF_PATH)
	return _ed_fonts["serif"]


## Sans neutra para el texto (Inter, fuente variable: se elige el grosor y el espaciado).
static func sans(weight: int = 400, spacing: int = 0) -> Font:
	var key := "sans_%d_%d" % [weight, spacing]
	if not _ed_fonts.has(key):
		var f := FontVariation.new()
		f.base_font = load(SANS_PATH)
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		f.spacing_glyph = spacing
		_ed_fonts[key] = f
	return _ed_fonts[key]


static func ed_label(text: String, font: Font, size: int, color: Color, wrap: bool = false) -> Label:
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
static func caps(text: String, color: Color = ED_MUTED, size: int = 17) -> Label:
	return ed_label(text.to_upper(), sans(600, 3), size, color)


static func hairline(color: Color = ED_LINE, vertical: bool = false) -> ColorRect:
	var line := ColorRect.new()
	line.color = color
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size = Vector2(2, 0) if vertical else Vector2(0, 1.5)
	return line


## Fila de la lista de barrios: número, nombre en serif y «desde» a la derecha. El nombre de
## la elegida va en tinta y con su punto de color; las demás, en gris. Un toque la elige y
## un doble toque la confirma.
class DistrictRow extends Control:
	signal chosen(index: int)
	signal confirmed(index: int)
	var index := 0
	var _dot: ColorRect
	var _num: Label
	var _name: Label
	var _from: Label

	func _init(i: int, title: String, from_text: String, accent: Color) -> void:
		index = i
		custom_minimum_size = Vector2(0, 104)
		mouse_filter = Control.MOUSE_FILTER_STOP
		var row := HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.add_theme_constant_override("separation", 0)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(row)
		_num = StartScreen.ed_label("%02d" % (i + 1), StartScreen.sans(500, 1), 18, StartScreen.ED_FAINT)
		_num.custom_minimum_size = Vector2(62, 0)
		_num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(_num)
		_name = StartScreen.ed_label(title, StartScreen.serif(), 50, StartScreen.ED_MUTED)
		_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(_name)
		_dot = ColorRect.new()
		_dot.color = accent
		_dot.custom_minimum_size = Vector2(10, 10)
		_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dot.modulate.a = 0.0
		row.add_child(_dot)
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(18, 0)
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(gap)
		_from = StartScreen.ed_label(from_text, StartScreen.sans(400), 19, StartScreen.ED_FAINT)
		_from.custom_minimum_size = Vector2(150, 0)
		_from.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_from.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(_from)
		gui_input.connect(_on_gui_input)

	func _on_gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			chosen.emit(index)
			if e.double_click:
				confirmed.emit(index)

	func set_selected(on: bool) -> void:
		var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(_name, "theme_override_colors/font_color", StartScreen.ED_INK if on else StartScreen.ED_MUTED, 0.25)
		t.tween_property(_num, "theme_override_colors/font_color", StartScreen.ED_INK if on else StartScreen.ED_FAINT, 0.25)
		t.tween_property(_from, "theme_override_colors/font_color", StartScreen.ED_MUTED if on else StartScreen.ED_FAINT, 0.25)
		t.tween_property(_dot, "modulate:a", 1.0 if on else 0.0, 0.25)


# --- Piezas dibujadas a mano -------------------------------------------------------------

## Tarjeta blanca que se puede elegir: la elegida se levanta con un borde del color de su
## barrio (azul si no se dice otro). Con un doble toque se confirma sin buscar el botón.
## La usan también las tarjetas de local (LocalSelect).
class SelectCard extends PanelContainer:
	signal chosen(index: int)
	signal confirmed(index: int)
	var index := 0
	var dimmed := false
	var _normal: StyleBoxFlat
	var _active: StyleBoxFlat
	var _tw: Tween
	var _alpha := 0.0:
		set(v):
			_alpha = v
			var shade := 0.88 if dimmed else 1.0
			modulate = Color(shade, shade, shade, _alpha)

	func _init(i: int, padding: int = 14, accent: Color = UiStyle.BLUE) -> void:
		index = i
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_normal = UiStyle.box(UiStyle.PAPER, 28, padding, true, UiStyle.LINE, 2)
		_normal.content_margin_top = padding
		_normal.content_margin_bottom = padding + 6
		_active = _normal.duplicate()
		_active.border_color = accent
		_active.set_border_width_all(4)
		_active.shadow_color = Color(accent, 0.35)
		_active.shadow_size = 22
		_active.shadow_offset = Vector2(0, 6)
		add_theme_stylebox_override("panel", _normal)
		modulate = Color(1, 1, 1, 0.0)
		resized.connect(func(): pivot_offset = size / 2.0)
		mouse_entered.connect(func(): chosen.emit(index))
		gui_input.connect(_on_gui_input)

	func _on_gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			chosen.emit(index)
			if e.double_click:
				confirmed.emit(index)

	func set_selected(on: bool) -> void:
		if _tw and _tw.is_valid():
			_tw.kill()
		_tw = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tw.tween_property(self, "scale", Vector2.ONE * (1.025 if on else 1.0), 0.25)
		add_theme_stylebox_override("panel", _active if on else _normal)
		z_index = 2 if on else 0

	func intro(delay: float) -> void:
		var t := create_tween()
		t.tween_interval(delay)
		t.tween_property(self, "_alpha", 1.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# --- Montaje de la pantalla --------------------------------------------------------------

## Fondo común de las pantallas de inicio: cielo, nubes y ciudad.
static func add_backdrop(parent: Control) -> void:
	var base := ColorRect.new()  # color base por si el shader no se dibuja
	base.color = Color("e3eef9")
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(base)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg_mat := ShaderMaterial.new()
	var bg_shader := Shader.new()
	bg_shader.code = BG_SHADER
	bg_mat.shader = bg_shader
	bg.material = bg_mat
	parent.add_child(bg)
	parent.add_child(CitySkyline.new())


## Título grande centrado con su subtítulo (como «Elige tu próximo barrio»).
static func add_title(parent: Control, title: String, subtitle: String) -> void:
	var t := UiStyle.label(title, 60, INK, 900)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(t)
	var s := UiStyle.label(subtitle, 25, SOFT_INK, 700, true)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(s)
	for n in [t, s]:
		n.modulate.a = 0.0
		n.create_tween().tween_property(n, "modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_CUBIC)


## Barra blanca de abajo, fija sobre la pantalla. Devuelve la fila donde poner las piezas.
static func add_footer(parent: Control) -> HBoxContainer:
	var panel := PanelContainer.new()
	var style := UiStyle.box(Color(1, 1, 1, 0.96), 30, 30, true, UiStyle.LINE, 2)
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", style)
	panel.anchor_left = 0.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 48
	panel.offset_right = -48
	panel.offset_top = -132
	panel.offset_bottom = -22
	parent.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	panel.add_child(row)
	return row


## Bloque «icono + rótulo pequeño + valor grande» de la barra de abajo. Devuelve [bloque, valor].
static func footer_block(icon_name: String, icon_color: Color, caption: String, value: String, value_color: Color = INK) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	if icon_name != "":
		row.add_child(UiStyle.icon_rect(icon_name, icon_color, 52))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -4)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(box)
	box.add_child(UiStyle.label(caption, 19, SOFT_INK, 700))
	var v := UiStyle.label(value, 36, value_color, 900)
	box.add_child(v)
	return [row, v]


static func footer_divider() -> Control:
	var line := ColorRect.new()
	line.color = UiStyle.LINE
	line.custom_minimum_size = Vector2(2, 64)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return line


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var paper := ColorRect.new()
	paper.color = ED_PAPER
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(paper)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 120)
	margin.add_theme_constant_override("margin_top", 56)
	margin.add_theme_constant_override("margin_bottom", 64)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 0)
	margin.add_child(page)

	# Cabecera: volver, marca y presupuesto, en una línea fina.
	var top := HBoxContainer.new()
	page.add_child(top)
	var back := Button.new()
	back.text = "←  Menú"
	back.flat = true
	back.focus_mode = Control.FOCUS_NONE
	back.add_theme_font_override("font", sans(500))
	back.add_theme_font_size_override("font_size", 21)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		back.add_theme_color_override(state, ED_MUTED if state == "font_color" else ED_INK)
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus"]:
		back.add_theme_stylebox_override(state, empty)
	back.pressed.connect(_go_back)
	top.add_child(back)
	var brand := caps("Gastrópolis", ED_INK, 17)
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(brand)
	var budget := ed_label("Presupuesto  %s €" % HUD.format_money(GameData.NEW_GAME_MONEY), sans(500), 21, ED_MUTED)
	budget.custom_minimum_size = Vector2(back.get_minimum_size().x, 0)
	budget.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(budget)
	_space(page, 22)
	page.add_child(hairline())
	_space(page, 52)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 0)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(columns)

	# Columna izquierda: título y lista.
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(640, 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.85
	left.add_theme_constant_override("separation", 0)
	columns.add_child(left)
	left.add_child(caps("Nueva partida  ·  1 de 2"))
	_space(left, 10)
	left.add_child(ed_label("Elige tu barrio", serif(), 104, ED_INK))
	_space(left, 34)
	left.add_child(hairline())
	var max_flow := DistrictSummary.max_flow(GameData.barrios)
	var i := 0
	for barrio_id in GameData.barrios:
		var summary := DistrictSummary.build(GameData, barrio_id, max_flow)
		_summaries[barrio_id] = summary
		var row := DistrictRow.new(i, GameData.barrios[barrio_id]["nombre"],
				"desde %s €" % HUD.format_money(summary["desde"]), ED_ACCENTS.get(barrio_id, ED_INK))
		row.chosen.connect(_select)
		row.confirmed.connect(func(_index: int): _confirm())
		left.add_child(row)
		left.add_child(hairline())
		_rows.append(row)
		_ids.append(barrio_id)
		i += 1

	var gutter := Control.new()
	gutter.custom_minimum_size = Vector2(110, 0)
	columns.add_child(gutter)
	columns.add_child(hairline(ED_LINE, true))
	var gutter2 := Control.new()
	gutter2.custom_minimum_size = Vector2(90, 0)
	columns.add_child(gutter2)

	# Columna derecha: la ficha del barrio elegido.
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 0)
	columns.add_child(_detail)
	_build_detail()

	_select(0)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.5).set_trans(Tween.TRANS_CUBIC)


func _space(parent: Control, height: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, height)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gap)


func _build_detail() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	_detail.add_child(head)
	_d_dot = ColorRect.new()
	_d_dot.custom_minimum_size = Vector2(10, 10)
	_d_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_d_dot)
	_d_index = caps("")
	head.add_child(_d_index)
	_space(_detail, 8)
	_d_name = ed_label("", serif(), 76, ED_INK)
	_detail.add_child(_d_name)
	_space(_detail, 10)
	_d_text = ed_label("", sans(400), 24, ED_MUTED, true)
	_d_text.custom_minimum_size = Vector2(0, 66)
	_detail.add_child(_d_text)
	_space(_detail, 40)

	# Cuatro cifras en fila: rótulo, palabra en serif y un medidor de cinco rayas.
	var figures := HBoxContainer.new()
	figures.add_theme_constant_override("separation", 36)
	_detail.add_child(figures)
	for caption in ["Locales", "Afluencia", "Competencia", "Ticket medio"]:
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 6)
		figures.add_child(box)
		box.add_child(caps(caption, ED_MUTED, 15))
		var value := ed_label("", serif(), 42, ED_INK)
		box.add_child(value)
		var meter := HBoxContainer.new()
		meter.add_theme_constant_override("separation", 6)
		for s in DistrictSummary.SEGMENTS:
			var tick := ColorRect.new()
			tick.custom_minimum_size = Vector2(26, 3)
			meter.add_child(tick)
		box.add_child(meter)
		_d_figures.append([value, meter])
	_space(_detail, 44)
	_detail.add_child(hairline())

	# Tres líneas de texto: horario, clientela y rivales.
	for caption in ["Horario", "Clientela", "Rivales"]:
		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_top", 16)
		pad.add_theme_constant_override("margin_bottom", 16)
		_detail.add_child(pad)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		pad.add_child(row)
		var cap := caps(caption, ED_MUTED, 15)
		cap.custom_minimum_size = Vector2(170, 0)
		cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(cap)
		var text := ed_label("", sans(400), 21, ED_INK, true)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_constant_override("line_spacing", 4)
		row.add_child(text)
		_d_lines.append(text)
		_detail.add_child(hairline())

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_child(fill)

	# Pie: lo que cuesta abrir aquí y el botón, sobrio, en tinta.
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 28)
	_detail.add_child(foot)
	var cost := VBoxContainer.new()
	cost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cost.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cost.add_theme_constant_override("separation", 2)
	foot.add_child(cost)
	cost.add_child(caps("Locales desde", ED_MUTED, 15))
	_d_from = ed_label("", serif(), 46, ED_INK)
	cost.add_child(_d_from)
	_choose = Button.new()
	_choose.text = "Abrir en este barrio   →"
	_choose.focus_mode = Control.FOCUS_NONE
	_choose.custom_minimum_size = Vector2(380, 84)
	_choose.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_choose.add_theme_font_override("font", sans(500, 1))
	_choose.add_theme_font_size_override("font_size", 24)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_choose.add_theme_color_override(state, ED_PAPER)
	var styles := {"normal": ED_INK, "hover": Color("33312d"), "pressed": Color("000000"), "focus": ED_INK}
	for state in styles:
		var sb := StyleBoxFlat.new()
		sb.bg_color = styles[state]
		sb.set_corner_radius_all(4)
		_choose.add_theme_stylebox_override(state, sb)
	_choose.pressed.connect(_confirm)
	foot.add_child(_choose)


# --- Selección --------------------------------------------------------------------------

func _select(i: int) -> void:
	if i == _selected or i < 0 or i >= _rows.size():
		return
	if _selected >= 0:
		_rows[_selected].set_selected(false)
	_selected = i
	_rows[i].set_selected(true)
	var barrio_id: String = _ids[i]
	var b: Dictionary = GameData.barrios[barrio_id]
	var summary: Dictionary = _summaries[barrio_id]
	var accent: Color = ED_ACCENTS.get(barrio_id, ED_INK)
	_d_dot.color = accent
	_d_index.text = ("%02d  ·  %s" % [i + 1, String(b.get("consejo", "")).get_slice(".", 0)]).to_upper()
	_d_name.text = b["nombre"]
	_d_text.text = b["descripcion"]
	var bars: Array = summary["barras"]
	for k in _d_figures.size():
		var bar: Dictionary = bars[k]
		_d_figures[k][0].text = bar["texto"]
		var meter: HBoxContainer = _d_figures[k][1]
		for s in meter.get_child_count():
			(meter.get_child(s) as ColorRect).color = ED_INK if s < int(bar["nivel"]) else ED_LINE
	var hours: PackedStringArray = []
	for tag in summary["etiquetas"]:
		hours.append(tag[1])
	_d_lines[0].text = "  ·  ".join(hours)
	_d_lines[1].text = summary["gente"]
	var rival_names: PackedStringArray = []
	for r in b.get("competencia", []):
		rival_names.append("%s, %s" % [r["nombre"], String(r["tipo"]).to_lower()])
	_d_lines[2].text = "  ·  ".join(rival_names) if not rival_names.is_empty() else "Ninguno"
	var from: int = summary["desde"]
	_d_from.text = "%s €" % HUD.format_money(from)
	_d_from.add_theme_color_override("font_color", ED_INK if from <= GameData.NEW_GAME_MONEY else UiStyle.RED)
	# Cambio suave de ficha: aparece desde un poco más abajo.
	if _detail_tw and _detail_tw.is_valid():
		_detail_tw.kill()
	_detail.modulate.a = 0.0
	_detail_tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_detail_tw.tween_property(_detail, "modulate:a", 1.0, 0.3)


func _confirm() -> void:
	if _selected < 0:
		return
	Game.choose_barrio(_ids[_selected])


func _go_back() -> void:
	get_tree().change_scene_to_file(Game.MENU_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if _rows.is_empty():
		return
	var n := _rows.size()
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left"):
		_select((maxi(_selected, 0) - 1 + n) % n)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_down") or event.is_action_pressed("ui_right"):
		_select((maxi(_selected, 0) + 1) % n)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		_go_back()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") and _selected >= 0:
		_confirm()
		get_viewport().set_input_as_handled()
