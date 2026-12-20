class_name StartScreen
extends Control
## Pantalla «Elige tu barrio»: el jugador elige en qué barrio abre su restaurante. Cada
## barrio tiene su gente, sus precios, su alquiler y sus horas fuertes.
## Estilo editorial (ver Editorial): a la izquierda la lista de barrios con lo que cuesta su
## local más barato; a la derecha, la ficha del elegido.

## Color e icono de cada barrio en el resto del juego (lista de partidas guardadas...).
const DEFAULT_COLOR := UiStyle.BLUE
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
const FIGURES := ["Locales", "Afluencia", "Competencia", "Ticket medio"]

var _rows: Array = []  # una Editorial.ListRow por barrio, en el orden de GameData.barrios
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


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Editorial.add_paper(self)
	var page := Editorial.add_page(self)
	Editorial.add_header(page, "Menú", _go_back, "Presupuesto  %s €" % HUD.format_money(GameData.NEW_GAME_MONEY))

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
	left.add_child(Editorial.caps("Nueva partida  ·  1 de 2"))
	Editorial.space(left, 10)
	left.add_child(Editorial.label("Elige tu barrio", Editorial.serif(), 104, Editorial.INK))
	Editorial.space(left, 34)
	left.add_child(Editorial.hairline())
	var max_flow := DistrictSummary.max_flow(GameData.barrios)
	# Con muchos barrios, filas más bajas para que la lista quepa entera sin desplazarse
	# (en la pantalla de 1920 × 1080 quedan unos 650 px bajo el título).
	var compact := GameData.barrios.size() > 5
	var row_height := 74.0 if compact else 104.0
	var title_size := 40 if compact else 50
	var i := 0
	for barrio_id in GameData.barrios:
		var summary := DistrictSummary.build(GameData, barrio_id, max_flow)
		_summaries[barrio_id] = summary
		var row := Editorial.ListRow.new(i, GameData.barrios[barrio_id]["nombre"],
				"desde %s €" % HUD.format_money(summary["desde"]), Editorial.accent(barrio_id),
				row_height, title_size)
		row.chosen.connect(_select)
		row.confirmed.connect(func(_index: int): _confirm())
		left.add_child(row)
		left.add_child(Editorial.hairline())
		_rows.append(row)
		_ids.append(barrio_id)
		i += 1

	Editorial.space(columns, 0, 110)
	columns.add_child(Editorial.hairline(Editorial.LINE, true))
	Editorial.space(columns, 0, 90)

	# Columna derecha: la ficha del barrio elegido.
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 0)
	columns.add_child(_detail)
	_build_detail()

	_select(0)
	Editorial.fade_in(self, 0.5)


func _build_detail() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	_detail.add_child(head)
	_d_dot = ColorRect.new()
	_d_dot.custom_minimum_size = Vector2(10, 10)
	_d_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_d_dot)
	_d_index = Editorial.caps("")
	head.add_child(_d_index)
	Editorial.space(_detail, 8)
	_d_name = Editorial.label("", Editorial.serif(), 76, Editorial.INK)
	_detail.add_child(_d_name)
	Editorial.space(_detail, 10)
	_d_text = Editorial.label("", Editorial.sans(400), 24, Editorial.MUTED, true)
	_d_text.custom_minimum_size = Vector2(0, 66)
	_detail.add_child(_d_text)
	Editorial.space(_detail, 40)

	# Cuatro cifras en fila: rótulo, palabra en serif y un medidor de rayas.
	var figures := HBoxContainer.new()
	figures.add_theme_constant_override("separation", 36)
	_detail.add_child(figures)
	for caption in FIGURES:
		var fig := Editorial.figure(caption, DistrictSummary.SEGMENTS)
		figures.add_child(fig[0])
		_d_figures.append([fig[1], fig[2]])
	Editorial.space(_detail, 44)
	_detail.add_child(Editorial.hairline())
	for caption in ["Horario", "Clientela", "Rivales"]:
		_d_lines.append(Editorial.info_line(_detail, caption))

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_child(fill)

	# Pie: lo que cuesta abrir aquí y el botón.
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 28)
	_detail.add_child(foot)
	var cost := VBoxContainer.new()
	cost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cost.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cost.add_theme_constant_override("separation", 2)
	foot.add_child(cost)
	cost.add_child(Editorial.caps("Locales desde", Editorial.MUTED, 15))
	_d_from = Editorial.label("", Editorial.serif(), 46, Editorial.INK)
	cost.add_child(_d_from)
	foot.add_child(Editorial.primary_button("Abrir en este barrio   →", _confirm))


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
	_d_dot.color = Editorial.accent(barrio_id)
	# Debajo del número, lo que funciona en el barrio (la primera frase del consejo).
	_d_index.text = ("%02d  ·  %s" % [i + 1, String(b.get("consejo", "")).get_slice(".", 0)]).to_upper()
	_d_name.text = b["nombre"]
	_d_text.text = b["descripcion"]
	var bars: Array = summary["barras"]
	for k in _d_figures.size():
		_d_figures[k][0].text = bars[k]["texto"]
		Editorial.set_meter(_d_figures[k][1], int(bars[k]["nivel"]))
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
	_d_from.add_theme_color_override("font_color", Editorial.INK if from <= GameData.NEW_GAME_MONEY else Editorial.RED)
	Editorial.fade_in(_detail)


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
