class_name LocalSelect
extends Control
## Segundo paso de la partida: con el barrio elegido, se compra el local donde abrir.
## Se parte de un presupuesto (como en los Sims): lo que cuesta el local sale de ahí y
## lo que sobra es el dinero para amueblar, decorar y contratar.

const INK := StartScreen.INK
const SOFT_INK := StartScreen.SOFT_INK
const FAINT_INK := StartScreen.FAINT_INK
const PAPER := StartScreen.PAPER
const GOOD := UiStyle.GREEN
const WARN := UiStyle.ORANGE
const BAD := UiStyle.RED
## Si sobra menos que esto, se avisa de que no llega para equipar el local.
const LOW_MONEY := 12000
const START_SCENE := "res://scenes/start/start_screen.tscn"

var _barrio: Dictionary
var _color := UiStyle.BLUE
var _ids: Array = []
var _cards: Array = []
var _selected := -1
var _grid: GridContainer
var _price_value: Label
var _remaining_value: Label
var _note: Label
var _buy: Button

# --- Plano de un local -------------------------------------------------------------------

## Plano del local visto desde arriba, todos a la misma escala para comparar tamaños.
class PlanView extends Control:
	const MAX_W := 19.0  # calle (3) + el local más ancho (16)
	const MAX_H := 14.0
	var zones: Array = []
	var grid := Vector2i.ZERO
	var tint := Color.WHITE

	func _init(local: Dictionary, c: Color) -> void:
		tint = c
		grid = Vector2i(int(local["tamano"][0]), int(local["tamano"][1]))
		zones = local["zonas"]
		custom_minimum_size = Vector2(0, 190)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var cell := minf(size.x / MAX_W, size.y / MAX_H)
		var total := Vector2(cell * (grid.x + 3), cell * grid.y)
		var origin := Vector2((size.x - total.x) / 2.0, size.y - total.y)
		var ink := UiStyle.NAVY
		# La calle, por donde entra la gente.
		draw_rect(Rect2(origin, Vector2(cell * 3, total.y)), Color("e6ecf4"))
		draw_line(origin + Vector2(cell * 1.5, 0), origin + Vector2(cell * 1.5, total.y), Color("cdd8e6"), 2.0)
		var base := origin + Vector2(cell * 3, 0)
		for z in zones:
			var r: Array = z["rect"]
			var rect := Rect2(base + Vector2(float(r[0]), float(r[1])) * cell, Vector2(float(r[2]), float(r[3])) * cell)
			var fill := Color(z["color"])
			if z["nombre"] == "Comedor":
				fill = tint.lightened(0.55)
			draw_rect(rect, fill)
			draw_rect(rect, Color(ink, 0.55), false, 1.5)
		draw_rect(Rect2(base, Vector2(grid.x, grid.y) * cell), ink, false, 2.5)
		# La puerta, en la pared que da a la calle.
		var door_y := base.y + cell * (grid.y - 2.5)
		draw_rect(Rect2(base.x - 3.0, door_y, 6.0, cell * 1.4), UiStyle.PAPER)
		var font := UiStyle.font(800)
		for z in zones:
			if z["nombre"] == "Comedor":
				var r: Array = z["rect"]
				var center := base + Vector2(float(r[0]) + float(r[2]) / 2.0, float(r[1]) + float(r[3]) / 2.0) * cell
				var label := "Espacio diáfano" if zones.size() == 1 else "Comedor"
				var label_w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				draw_string(font, center + Vector2(-label_w / 2.0, 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(ink, 0.75))
			elif z["nombre"] == "Cocina":
				var r2: Array = z["rect"]
				var c2 := base + Vector2(float(r2[0]) + float(r2[2]) / 2.0, float(r2[1]) + float(r2[3]) / 2.0) * cell
				draw_string(font, c2 + Vector2(-16, 4), "Cocina", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(ink, 0.75))


# --- Montaje -----------------------------------------------------------------------------

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_barrio = GameData.barrios.get(Game.pending_barrio, {})
	if _barrio.is_empty():
		# Sin barrio elegido (por ejemplo, al abrir esta escena directamente): vuelve a la portada.
		get_tree().change_scene_to_file.call_deferred(START_SCENE)
		return
	_color = StartScreen.DISTRICT_COLORS.get(_barrio["id"], StartScreen.DEFAULT_COLOR)
	StartScreen.add_backdrop(self)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_bottom = -140
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 56)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 24)
	scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(column)

	column.add_child(_header())
	StartScreen.add_title(column, "Elige tu local",
			"%s · Vienen vacíos: tú decides dónde van la cocina, la despensa y el despacho." % _barrio["nombre"])
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 18)
	column.add_child(gap)

	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 22)
	_grid.add_theme_constant_override("v_separation", 22)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_grid)
	var first_affordable := -1
	var i := 0
	for local_id in GameData.locales:
		var card := _card(local_id, i)
		_grid.add_child(card)
		_cards.append(card)
		_ids.append(local_id)
		card.chosen.connect(_select)
		card.intro(0.15 + 0.1 * i)
		if first_affordable < 0 and _price(local_id) <= GameData.NEW_GAME_MONEY:
			first_affordable = i
		i += 1

	var soon := UiStyle.label("Próximamente: locales con terraza, con doble planta y solares vacíos para construir desde cero.", 19, FAINT_INK, 700, true)
	soon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(gap.duplicate())
	column.add_child(soon)
	_budget_bar()

	resized.connect(_on_resized)
	_on_resized()
	_select(maxi(first_affordable, 0))


func _on_resized() -> void:
	_grid.columns = 5 if size.x >= 1700.0 else 3


func _header() -> Control:
	var row := HBoxContainer.new()
	var back := UiStyle.button("Cambiar de barrio", "blanco", _back, Vector2(0, 58), 22, "chevron_left")
	row.add_child(back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	row.add_child(UiStyle.chip(_barrio["nombre"], _color.darkened(0.2),
			StartScreen.DISTRICT_ICONS.get(_barrio["id"], "pin"), 22, Color(1, 1, 1, 0.92)))
	return row


## Barra inferior: presupuesto, precio del local y lo que queda, con el botón de comprar.
func _budget_bar() -> void:
	var row := StartScreen.add_footer(self)
	var money := StartScreen.footer_block("wallet", INK, "Tu presupuesto", "%s €" % HUD.format_money(GameData.NEW_GAME_MONEY))
	row.add_child(money[0])
	row.add_child(_operator("−"))
	var price := StartScreen.footer_block("home", INK, "Local", "—")
	_price_value = price[1]
	row.add_child(price[0])
	row.add_child(_operator("="))
	var left := StartScreen.footer_block("coins", GOOD, "Te quedan", "—", GOOD)
	_remaining_value = left[1]
	row.add_child(left[0])
	row.add_child(StartScreen.footer_divider())
	_note = UiStyle.label("", 19, SOFT_INK, 700, true)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_note)
	_buy = UiStyle.button("Comprar y abrir", "amarillo", _purchase, Vector2(340, 76), 30, "chevron_right")
	_buy.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_buy)


## «−» e «=» entre las cifras.
func _operator(sign: String) -> Control:
	return UiStyle.label(sign, 44, FAINT_INK, 900)


func _card(local_id: String, index: int) -> Control:
	var local: Dictionary = GameData.locales[local_id]
	var price := _price(local_id)
	var can_buy := price <= GameData.NEW_GAME_MONEY
	var card := StartScreen.SelectCard.new(index, 18, _color)
	card.dimmed = not can_buy
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.add_child(UiStyle.icon_badge("home", _color.lightened(0.78), _color.darkened(0.1), 52))
	var name_label := UiStyle.label(local["nombre"], 26, INK, 900, true)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	box.add_child(head)
	var plan := LocalFactory.build(int(local["comedor"][0]), int(local["comedor"][1]))
	var plan_frame := PanelContainer.new()
	plan_frame.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.SOFT, 18, 12))
	plan_frame.add_child(PlanView.new(plan, _color))
	box.add_child(plan_frame)

	var layout := RestaurantLayout.new(plan, GameData.muebles)
	# Lo que queda para mesas tras la cocina, la despensa y el despacho (unas 4 columnas).
	var tables := int((layout.dining_cells() - LocalFactory.BACK_WIDTH * layout.size.y) / 5.0)
	var facts := HFlowContainer.new()
	facts.add_theme_constant_override("h_separation", 8)
	facts.add_theme_constant_override("v_separation", 8)
	box.add_child(facts)
	var chip_bg := _color.lightened(0.86)
	facts.add_child(UiStyle.chip("%d × %d" % [plan["tamano"][0], plan["tamano"][1]], _color.darkened(0.25), "grid", 17, chip_bg))
	facts.add_child(UiStyle.chip("unas %d mesas" % tables, _color.darkened(0.25), "table", 17, chip_bg))
	if local.has("calle"):
		facts.add_child(UiStyle.chip(local["calle"], _color.darkened(0.25), "pin", 17, chip_bg))
		facts.add_child(UiStyle.chip(_capitalized(_visibility_word(float(local.get("visibilidad", 1.0)))), _color.darkened(0.25), "eye", 17, chip_bg))
	box.add_child(UiStyle.label(local["descripcion"], 18, SOFT_INK, 600, true))
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(push)
	box.add_child(UiStyle.label("%s €" % HUD.format_money(price), 34, INK if can_buy else BAD, 900))
	box.add_child(UiStyle.label("Tasas: %d €/día" % roundi(price / GameData.TAX_DIVISOR) if can_buy else "Fuera de tu presupuesto",
			18, FAINT_INK if can_buy else BAD, 700))
	return card


## Lo que se ve el local desde la calle: atrae a la gente de fuera del barrio.
static func _visibility_word(v: float) -> String:
	if v >= 1.2:
		return "lo ve todo el que pasa"
	if v >= 1.0:
		return "se ve bien"
	return "poco visible"


func _price(local_id: String) -> int:
	return GameData.local_price(local_id, Game.pending_barrio)


# --- Selección y compra ------------------------------------------------------------------

func _select(i: int) -> void:
	if i == _selected or i < 0 or i >= _cards.size():
		return
	if _selected >= 0:
		_cards[_selected].set_selected(false)
	_selected = i
	_cards[i].set_selected(true)
	var price := _price(_ids[i])
	var remaining := GameData.NEW_GAME_MONEY - price
	_price_value.text = "%s €" % HUD.format_money(price)
	_remaining_value.text = "%s €" % HUD.format_money(remaining)
	var can_buy := remaining >= 0
	_buy.disabled = not can_buy
	var color := GOOD
	if not can_buy:
		color = BAD
		_note.text = "Este local no te llega. Elige uno más barato."
	elif remaining < LOW_MONEY:
		color = WARN
		_note.text = "Te quedará muy poco para muebles, decoración y personal."
	else:
		_note.text = "Con lo que sobre construirás la cocina y las salas, amueblarás y contratarás."
	_remaining_value.add_theme_color_override("font_color", color)


func _purchase() -> void:
	if _selected < 0 or _buy.disabled:
		return
	Game.start(Game.pending_barrio, _ids[_selected])


func _back() -> void:
	get_tree().change_scene_to_file(START_SCENE)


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
	elif event.is_action_pressed("ui_accept"):
		_purchase()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()


static func _capitalized(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)
