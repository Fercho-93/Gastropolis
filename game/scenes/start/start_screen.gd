class_name StartScreen
extends Control
## Pantalla de inicio: el jugador elige en qué barrio abre su restaurante. Cada barrio
## tiene su gente, sus precios, su alquiler y sus horas fuertes.
## Estética del juego: cielo claro con la ciudad al fondo, tarjetas blancas muy redondeadas
## con una ilustración arriba, barras por segmentos del color del barrio y, abajo, una barra
## con el presupuesto y el botón amarillo.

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
const ART_PATH := "res://ui/art/barrio_%s.png"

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

var _cards: Array = []
var _ids: Array = []
var _selected := -1
var _grid: GridContainer
var _tip: Label
var _choose: Button
var _from: Label
var _summaries: Dictionary = {}  # barrio -> DistrictSummary.build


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
	add_backdrop(self)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_bottom = -140
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 44)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 24)
	scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(column)

	var brand := UiStyle.label("GASTRÓPOLIS", 26, UiStyle.BLUE_DARK, 900)
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.add_theme_constant_override("outline_size", 0)
	column.add_child(brand)
	add_title(column, "Elige tu barrio",
			"Cada barrio atrae un tipo de clientela, tiene un precio de local distinto y un nivel de competencia diferente.")
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 18)
	column.add_child(gap)

	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 20)
	_grid.add_theme_constant_override("v_separation", 24)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_grid)

	var max_flow := DistrictSummary.max_flow(GameData.barrios)
	var i := 0
	for barrio_id in GameData.barrios:
		var card := _card(barrio_id, i, max_flow)
		_grid.add_child(card)
		_cards.append(card)
		_ids.append(barrio_id)
		card.chosen.connect(_select)
		card.confirmed.connect(func(_index: int): _confirm())
		card.intro(0.15 + 0.1 * i)
		i += 1

	_build_footer()
	var back := UiStyle.button("Menú", "blanco", func(): get_tree().change_scene_to_file(Game.MENU_SCENE), Vector2(0, 58), 22, "chevron_left")
	back.position = Vector2(28, 24)
	add_child(back)
	resized.connect(_on_resized)
	_on_resized()
	_select(0)


func _on_resized() -> void:
	_grid.columns = 4 if size.x >= 1500.0 else 2


func _build_footer() -> void:
	var row := add_footer(self)
	var budget := footer_block("wallet", INK, "Tu presupuesto", "%s €" % HUD.format_money(GameData.NEW_GAME_MONEY))
	row.add_child(budget[0])
	row.add_child(footer_divider())
	# Lo que cuesta como mínimo abrir en el barrio elegido (su local más barato).
	var cheapest := footer_block("home", INK, "Locales desde", "—")
	row.add_child(cheapest[0])
	_from = cheapest[1]
	row.add_child(footer_divider())
	_tip = UiStyle.label("", 18, SOFT_INK, 700, true)
	_tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_tip)
	_choose = UiStyle.button("Elegir barrio", "amarillo", _confirm, Vector2(330, 76), 30, "chevron_right")
	_choose.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_choose.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_choose)


# --- Selección --------------------------------------------------------------------------

func _select(i: int) -> void:
	if i == _selected or i < 0 or i >= _cards.size():
		return
	if _selected >= 0:
		_cards[_selected].set_selected(false)
	_selected = i
	_cards[i].set_selected(true)
	var b: Dictionary = GameData.barrios[_ids[i]]
	_tip.text = "%s: %s" % [b["nombre"], b["consejo"]]
	var rival_names: PackedStringArray = []
	for r in b.get("competencia", []):
		rival_names.append("%s (%s)" % [r["nombre"], String(r["tipo"]).to_lower()])
	if not rival_names.is_empty():
		_tip.text += "\nRivales: " + ", ".join(rival_names)
	var from: int = _summaries[_ids[i]]["desde"]
	_from.text = "%s €" % HUD.format_money(from)
	_from.add_theme_color_override("font_color", INK if from <= GameData.NEW_GAME_MONEY else UiStyle.RED)


func _confirm() -> void:
	if _selected < 0:
		return
	Game.choose_barrio(_ids[_selected])


func _unhandled_input(event: InputEvent) -> void:
	if _cards.is_empty():
		return
	var n := _cards.size()
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"):
		_select((maxi(_selected, 0) - 1 + n) % n)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down"):
		_select((maxi(_selected, 0) + 1) % n)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		get_tree().change_scene_to_file(Game.MENU_SCENE)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") and _selected >= 0:
		_confirm()
		get_viewport().set_input_as_handled()


# --- Tarjeta de barrio ------------------------------------------------------------------

func _card(barrio_id: String, index: int, max_flow: float) -> Control:
	var b: Dictionary = GameData.barrios[barrio_id]
	var summary := DistrictSummary.build(GameData, barrio_id, max_flow)
	_summaries[barrio_id] = summary
	var col: Color = DISTRICT_COLORS.get(barrio_id, DEFAULT_COLOR)
	var card := SelectCard.new(index, 14, col)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	box.add_child(card_art(ART_PATH % barrio_id, col, 118))

	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 10)
	var pad := MarginContainer.new()
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 10)
	pad.add_child(inner)
	box.add_child(pad)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	inner.add_child(head)
	head.add_child(UiStyle.icon_badge(DISTRICT_ICONS.get(barrio_id, "pin"), col.lightened(0.78), col.darkened(0.1), 62))
	var name_label := UiStyle.label(b["nombre"], 29, INK, 900, true)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	inner.add_child(UiStyle.label(b["descripcion"], 19, SOFT_INK, 600, true))
	inner.add_child(_divider())

	for bar in summary["barras"]:
		_stat(inner, bar["icono"], bar["nombre"], bar["nivel"], col, bar["texto"])

	var facts := HFlowContainer.new()
	facts.add_theme_constant_override("h_separation", 6)
	facts.add_theme_constant_override("v_separation", 6)
	inner.add_child(facts)
	var chip_bg := col.lightened(0.86)
	for tag in summary["etiquetas"]:
		facts.add_child(UiStyle.chip(tag[1], col.darkened(0.25), tag[0], 16, chip_bg))
	inner.add_child(UiStyle.label("Gente: " + summary["gente"], 17, SOFT_INK, 600, true))
	return card


## Ilustración de cabecera de una tarjeta, con las esquinas redondeadas.
## Si no hay dibujo, un degradado del color de la tarjeta.
static func card_art(path: String, col: Color, height: float) -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(0, height)
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.add_theme_stylebox_override("panel", UiStyle.box(col.lightened(0.6), 20, 0))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(path):
		var art := TextureRect.new()
		art.texture = load(path)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(art)
	return frame


func _divider() -> Control:
	var line := ColorRect.new()
	line.color = UiStyle.LINE
	line.custom_minimum_size = Vector2(0, 2)
	return line


## Fila de atributo: icono, nombre, barra por segmentos y valor.
func _stat(parent: Control, icon_name: String, caption: String, level: int, col: Color, value_text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	row.add_child(UiStyle.icon_rect(icon_name, FAINT_INK, 24))
	var name_label := UiStyle.label(caption, 19, INK, 700)
	name_label.custom_minimum_size = Vector2(122, 0)
	row.add_child(name_label)
	var bar := UiStyle.segments(level, DistrictSummary.SEGMENTS, col, 15, 13)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(bar)
	var val := UiStyle.label(value_text, 19, INK, 800)
	val.custom_minimum_size = Vector2(84, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val)
