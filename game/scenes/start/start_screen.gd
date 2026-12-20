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
	"casco_historico": UiStyle.YELLOW_DARK,
	"residencial": UiStyle.GREEN,
	"paseo_maritimo": Color("2fb0bf"),
	"obrero": UiStyle.RED,
}
const DISTRICT_ICONS := {
	"universitario": "cap",
	"oficinas": "building",
	"alternativo": "music",
	"acomodado": "fork_knife",
	"casco_historico": "eye",
	"residencial": "home",
	"paseo_maritimo": "sun",
	"obrero": "soup",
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


# --- Piezas dibujadas a mano -------------------------------------------------------------

## Ciudad plana en dos capas, nubes a la deriva y un poco de parallax con el ratón.
class Skyline extends Control:
	var _layers: Array = []
	var _clouds: Array = []
	var _time := 0.0
	var _par := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		resized.connect(_build)

	func _build() -> void:
		_layers.clear()
		_clouds.clear()
		if size.x < 10.0:
			return
		var rng := RandomNumberGenerator.new()
		rng.seed = 7741
		var specs: Array = [
			{"hmin": 0.20, "hmax": 0.42, "wmin": 70.0, "wmax": 140.0, "par": 12.0, "body": Color("d3e2f2"), "win": Color("e9f1fa")},
			{"hmin": 0.09, "hmax": 0.27, "wmin": 90.0, "wmax": 190.0, "par": 30.0, "body": Color("bccfe5"), "win": Color("dae6f3")},
		]
		for spec in specs:
			var buildings: Array = []
			var x := -220.0
			while x < size.x + 220.0:
				var w: float = rng.randf_range(spec["wmin"], spec["wmax"])
				var h: float = rng.randf_range(spec["hmin"], spec["hmax"]) * size.y
				var wins: Array = []
				var cols: int = int(w / 20.0)
				var rows: int = int(h / 28.0)
				for cx in cols:
					for ry in rows:
						if rng.randf() < 0.55:
							wins.append(Vector2(cx * 20.0 + 8.0, ry * 28.0 + 14.0))
				buildings.append({"x": x, "w": w, "h": h, "wins": wins})
				x += w + rng.randf_range(0.0, 12.0)
			_layers.append({"par": float(spec["par"]), "body": spec["body"], "win": spec["win"], "b": buildings})
		for i in 6:
			_clouds.append({
				"x": rng.randf_range(0.0, size.x),
				"y": rng.randf_range(0.05, 0.38) * size.y,
				"s": rng.randf_range(0.7, 1.4),
				"v": rng.randf_range(6.0, 16.0),
			})
		queue_redraw()

	func _process(delta: float) -> void:
		_time += delta
		if size.x > 0.0:
			var target := clampf(get_local_mouse_position().x / size.x - 0.5, -0.5, 0.5)
			_par = lerpf(_par, target, minf(1.0, delta * 3.0))
		queue_redraw()

	func _draw() -> void:
		for c in _clouds:
			var cx: float = fposmod(float(c["x"]) + _time * float(c["v"]), size.x + 400.0) - 200.0
			var s: float = c["s"]
			var p := Vector2(cx, c["y"])
			var white := Color(1, 1, 1, 0.85)
			draw_circle(p, 26.0 * s, white)
			draw_circle(p + Vector2(30, 6) * s, 32.0 * s, white)
			draw_circle(p + Vector2(66, 8) * s, 24.0 * s, white)
			draw_rect(Rect2(p + Vector2(-20, 8) * s, Vector2(104, 22) * s), white)
		var base_y := size.y
		for layer in _layers:
			var off: float = -_par * float(layer["par"])
			var body: Color = layer["body"]
			var win: Color = layer["win"]
			for b in layer["b"]:
				var bx: float = float(b["x"]) + off
				var bh: float = b["h"]
				var top := base_y - bh
				draw_rect(Rect2(bx, top, b["w"], bh + 2.0), body)
				for w in b["wins"]:
					var v: Vector2 = w
					draw_rect(Rect2(bx + v.x, top + v.y, 6.0, 10.0), win)
		draw_rect(Rect2(0, base_y - 26.0, size.x, 26.0), Color("e6eef7"))


## Tarjeta blanca que se puede elegir: la elegida se levanta con un borde amarillo.
## La usan también las tarjetas de local (LocalSelect).
class SelectCard extends PanelContainer:
	signal chosen(index: int)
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

	func _init(i: int, padding: int = 14) -> void:
		index = i
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_normal = UiStyle.box(UiStyle.PAPER, 28, padding, true, UiStyle.LINE, 2)
		_normal.content_margin_top = padding
		_normal.content_margin_bottom = padding + 6
		_active = _normal.duplicate()
		_active.border_color = UiStyle.BLUE
		_active.set_border_width_all(4)
		_active.shadow_color = Color(UiStyle.BLUE, 0.35)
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
	parent.add_child(Skyline.new())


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

	var max_flow := 1.0
	for barrio_id in GameData.barrios:
		max_flow = maxf(max_flow, _flow(GameData.barrios[barrio_id]))
	var i := 0
	for barrio_id in GameData.barrios:
		var card := _card(GameData.barrios[barrio_id], i, max_flow)
		_grid.add_child(card)
		_cards.append(card)
		_ids.append(barrio_id)
		card.chosen.connect(_select)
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
	var enough := 0
	for barrio_id in GameData.barrios:
		if _cheapest_local(barrio_id) <= GameData.NEW_GAME_MONEY:
			enough += 1
	var reach := VBoxContainer.new()
	reach.add_theme_constant_override("separation", -2)
	reach.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reach.add_child(UiStyle.label("Suficiente para abrir en:", 19, SOFT_INK, 700))
	var reach_row := HBoxContainer.new()
	reach_row.add_theme_constant_override("separation", 10)
	reach_row.add_child(UiStyle.icon_badge("check", UiStyle.GREEN, Color.WHITE, 34))
	reach_row.add_child(UiStyle.label("%d de %d barrios" % [enough, GameData.barrios.size()], 28, INK, 800))
	reach.add_child(reach_row)
	row.add_child(reach)
	row.add_child(footer_divider())
	_tip = UiStyle.label("", 18, SOFT_INK, 700, true)
	_tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_tip)
	_choose = UiStyle.button("Elegir barrio", "amarillo", _confirm, Vector2(330, 76), 30, "chevron_right")
	_choose.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_choose.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_choose)


## El local más barato del barrio, para saber si llega el presupuesto.
static func _cheapest_local(barrio_id: String) -> int:
	var best := 1 << 30
	for local_id in GameData.locales:
		best = mini(best, GameData.local_price(local_id, barrio_id))
	return best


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

func _card(b: Dictionary, index: int, max_flow: float) -> Control:
	var col: Color = DISTRICT_COLORS.get(b["id"], DEFAULT_COLOR)
	var card := SelectCard.new(index)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	box.add_child(card_art(ART_PATH % b["id"], col, 118))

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
	head.add_child(UiStyle.icon_badge(DISTRICT_ICONS.get(b["id"], "pin"), col.lightened(0.78), col.darkened(0.1), 62))
	var name_label := UiStyle.label(b["nombre"], 29, INK, 900, true)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	inner.add_child(UiStyle.label(b["descripcion"], 19, SOFT_INK, 600, true))
	inner.add_child(_divider())

	var price := float(b["nivel_precios"])
	var rent := float(b["alquiler_dia"])
	var flow := _flow(b) / max_flow
	var rivalry := 1.0 - _share(b)
	_stat(inner, "coins", "Locales", clampf(rent / 160.0, 0.0, 1.0), col, _land_word(rent))
	_stat(inner, "people", "Afluencia", clampf(flow, 0.0, 1.0), col, _flow_word(flow))
	_stat(inner, "trophy", "Competencia", clampf(rivalry, 0.0, 1.0), col, _rivalry_word(rivalry))
	_stat(inner, "receipt", "Ticket medio", clampf(price / 1.5, 0.0, 1.0), col, _price_word(price).capitalize())

	var facts := HFlowContainer.new()
	facts.add_theme_constant_override("h_separation", 6)
	facts.add_theme_constant_override("v_separation", 6)
	inner.add_child(facts)
	var chip_bg := col.lightened(0.86)
	facts.add_child(UiStyle.chip(_rush_word(b["grupos_por_hora"]), col.darkened(0.25), "clock", 16, chip_bg))
	var weekend := _weekend_word(b)
	if weekend != "":
		facts.add_child(UiStyle.chip(weekend, col.darkened(0.25), "calendar", 16, chip_bg))
	var season := _season_word(b)
	if season != "":
		facts.add_child(UiStyle.chip(season, col.darkened(0.25), "sun", 16, chip_bg))
	var rules: Dictionary = b.get("normativa", {})
	if b.has("de_paso"):
		var outsiders := roundi(float(b["de_paso"]["proporcion"]) * float(b.get("transporte", {}).get("factor", 1.0)) * 100.0)
		facts.add_child(UiStyle.chip("%d %% viene de fuera" % outsiders, col.darkened(0.25), "pin", 16, chip_bg))
	if not rules.is_empty():
		facts.add_child(UiStyle.chip("Licencia hasta las %02d:00" % (int(rules["ultima_entrada_max"]) % 24), col.darkened(0.25), "moon", 16, chip_bg))
		facts.add_child(UiStyle.chip(_neighbors_word(float(rules.get("quejas_ruido", 0.0))), col.darkened(0.25), "bell", 16, chip_bg))

	var population: Dictionary = b["poblacion"]
	var ids := population.keys()
	ids.sort_custom(func(x, y): return population[x] > population[y])
	var parts: PackedStringArray = []
	for profile_id in ids.slice(0, 3):
		var profile: Dictionary = GameData.perfiles[profile_id]
		parts.append("%s %d%%" % [profile["nombre"], roundi(population[profile_id] * 100.0)])
	inner.add_child(_fact_line("Gente", "  ·  ".join(parts)))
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


func _fact_line(caption: String, text: String) -> Label:
	var l := UiStyle.label("%s: %s" % [caption, text], 17, SOFT_INK, 600, true)
	return l


## Fila de atributo: icono, nombre, barra por segmentos y valor.
func _stat(parent: Control, icon_name: String, caption: String, value: float, col: Color, value_text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	row.add_child(UiStyle.icon_rect(icon_name, FAINT_INK, 24))
	var name_label := UiStyle.label(caption, 19, INK, 700)
	name_label.custom_minimum_size = Vector2(122, 0)
	row.add_child(name_label)
	var bar := UiStyle.segments(clampi(roundi(value * 6.0), 1, 6), 6, col, 15, 13)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(bar)
	var val := UiStyle.label(value_text, 19, INK, 800)
	val.custom_minimum_size = Vector2(84, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val)


## Lo caro que es comprar un local en el barrio.
static func _land_word(rent: float) -> String:
	if rent < 80.0:
		return "Baratos"
	if rent < 120.0:
		return "Medios"
	if rent < 140.0:
		return "Caros"
	return "Muy caros"


static func _price_word(level: float) -> String:
	if level < 0.9:
		return "bajos"
	if level > 1.2:
		return "altos"
	return "medios"


## Total de grupos de clientes que pasan en un día típico.
static func _flow(b: Dictionary) -> float:
	var total := 0.0
	var per_hour: Dictionary = b["grupos_por_hora"]
	for h in per_hour:
		total += float(per_hour[h])
	return total


## Parte de la clientela que se llevaría un restaurante normal (3★, precios normales).
static func _share(b: Dictionary) -> float:
	var competition := Competition.new(b.get("competencia", []), GameData.perfiles)
	return competition.plan(b["poblacion"], 3.0, 1.0)["share"]


static func _rivalry_word(rivalry: float) -> String:
	if rivalry < 0.55:
		return "Baja"
	if rivalry < 0.78:
		return "Media"
	return "Alta"


## Cómo cambia el fin de semana respecto a entre semana.
static func _weekend_word(b: Dictionary) -> String:
	var week: Dictionary = b.get("semana", {})
	if week.is_empty():
		return ""
	var weekday := 0.0
	var weekend := 0.0
	for meal in week:
		for i in 7:
			if i < 5:
				weekday += float(week[meal][i]) / 5.0
			else:
				weekend += float(week[meal][i]) / 2.0
	if weekend < weekday * 0.5:
		return "Vacío el fin de semana"
	if weekend > weekday * 1.2:
		return "Lleno el fin de semana"
	return ""


## El mes más flojo, si se nota mucho (o el pico, si es un barrio de temporada).
static func _season_word(b: Dictionary) -> String:
	var months: Array = b.get("meses", [])
	if months.is_empty():
		return ""
	var low := 0
	for i in months.size():
		if float(months[i]) < float(months[low]):
			low = i
	var high := 0
	for i in months.size():
		if float(months[i]) > float(months[high]):
			high = i
	# Un barrio de temporada (la playa) se define por su pico, no por su mes flojo.
	if (high == 6 or high == 7) and float(months[high]) >= 1.6:
		return "Lleno en verano, vacío en invierno" if float(months[low]) < 0.5 else "Lleno en verano"
	if float(months[low]) > 0.7:
		return "Estable todo el año"
	if low == 6 or low == 7:
		return "Muerto en verano" if float(months[low]) < 0.4 else "Flojo en verano"
	return "Flojo en %s" % Calendar.MONTHS[low]


static func _neighbors_word(complaints: float) -> String:
	if complaints >= 0.8:
		return "Vecinos quisquillosos"
	if complaints >= 0.4:
		return "Quejas por ruido"
	return "Vecinos tolerantes"


static func _flow_word(ratio: float) -> String:
	if ratio > 0.85:
		return "Muy alta"
	if ratio > 0.62:
		return "Alta"
	return "Media" if ratio > 0.35 else "Baja"


## Cuándo hay más gente: a mediodía, por la noche o en los dos.
static func _rush_word(per_hour: Dictionary) -> String:
	var lunch := float(per_hour.get("13", 0)) + float(per_hour.get("14", 0))
	var dinner := float(per_hour.get("21", 0)) + float(per_hour.get("22", 0))
	if lunch > dinner * 1.6:
		return "Fuerte a mediodía"
	if dinner > lunch * 1.2:
		return "Fuerte por la noche"
	return "Comidas y cenas"
