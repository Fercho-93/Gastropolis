class_name LocalSelect
extends Control
## Segundo paso de la partida: con el barrio elegido, se compra el local donde abrir.
## Se parte de un presupuesto (como en los Sims): lo que cuesta el local sale de ahí y
## lo que sobra es el dinero para amueblar, decorar y contratar.
## Estilo editorial (ver Editorial), como «Elige tu barrio»: la lista de locales a la
## izquierda y la ficha del elegido, con su plano y la cuenta, a la derecha.

## Si sobra menos que esto, se avisa de que no llega para equipar el local.
const LOW_MONEY := 12000
const START_SCENE := "res://scenes/start/start_screen.tscn"

var _barrio: Dictionary
var _ids: Array = []
var _rows: Array = []
var _selected := -1
var _detail: VBoxContainer
var _plan_box: MarginContainer
var _d_kicker: Label
var _d_name: Label
var _d_text: Label
var _d_figures: Array = []  # valores de Tamaño, Mesas, Visibilidad y Tasas
var _price_value: Label
var _remaining_value: Label
var _note: Label
var _buy: Button

# --- Plano de un local -------------------------------------------------------------------

## Plano del local visto desde arriba, todos a la misma escala para comparar tamaños.
class PlanView extends Control:
	const STREET := 3.0  # casillas que ocupa la calle en el dibujo
	## Lo que mide el local más grande a la venta (con la calle): todos se dibujan a esa misma
	## escala, para que se compare su tamaño de un vistazo.
	var extent := Vector2.ONE
	var zones: Array = []
	var grid := Vector2i.ZERO

	func _init(local: Dictionary) -> void:
		grid = Vector2i(int(local["tamano"][0]), int(local["tamano"][1]))
		zones = local["zonas"]
		for other in GameData.locales.values():
			extent = extent.max(Vector2(float(other["comedor"][0]) + LocalFactory.BACK_WIDTH + STREET, float(other["comedor"][1])))
		custom_minimum_size = Vector2(0, 330)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var cell := minf(size.x / extent.x, size.y / extent.y)
		var total := Vector2(cell * (grid.x + STREET), cell * grid.y)
		var origin := Vector2(0.0, size.y - total.y)
		var ink := Editorial.INK
		# La calle, por donde entra la gente: solo su eje, a trazos.
		var y := 0.0
		while y < total.y:
			draw_line(origin + Vector2(cell * 1.5, y), origin + Vector2(cell * 1.5, minf(y + cell * 0.6, total.y)), Editorial.FAINT, 1.5)
			y += cell * 1.1
		var base := origin + Vector2(cell * STREET, 0)
		for z in zones:
			var r: Array = z["rect"]
			var rect := Rect2(base + Vector2(float(r[0]), float(r[1])) * cell, Vector2(float(r[2]), float(r[3])) * cell)
			draw_rect(rect, Color("fbf9f5") if z["nombre"] == "Comedor" else Color("ebe6dc"))
			draw_rect(rect, Color(ink, 0.35), false, 1.0)
		draw_rect(Rect2(base, Vector2(grid.x, grid.y) * cell), ink, false, 2.0)
		# La puerta, en la pared que da a la calle.
		var door_y := base.y + cell * (grid.y - 2.5)
		draw_rect(Rect2(base.x - 3.0, door_y, 6.0, cell * 1.4), Editorial.PAPER)
		var font := Editorial.sans(500, 1)
		for z in zones:
			if z["nombre"] == "Comedor":
				var r: Array = z["rect"]
				var center := base + Vector2(float(r[0]) + float(r[2]) / 2.0, float(r[1]) + float(r[3]) / 2.0) * cell
				var label := "Espacio diáfano" if zones.size() == 1 else "Comedor"
				var label_w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				draw_string(font, center + Vector2(-label_w / 2.0, 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Editorial.MUTED)
			elif z["nombre"] == "Cocina":
				var r2: Array = z["rect"]
				var c2 := base + Vector2(float(r2[0]) + float(r2[2]) / 2.0, float(r2[1]) + float(r2[3]) / 2.0) * cell
				draw_string(font, c2 + Vector2(-16, 4), "Cocina", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Editorial.MUTED)


# --- Montaje -----------------------------------------------------------------------------

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_barrio = GameData.barrios.get(Game.pending_barrio, {})
	if _barrio.is_empty():
		# Sin barrio elegido (por ejemplo, al abrir esta escena directamente): vuelve a la portada.
		get_tree().change_scene_to_file.call_deferred(START_SCENE)
		return
	Editorial.add_paper(self)
	var page := Editorial.add_page(self)
	Editorial.add_header(page, "Cambiar de barrio", _back, "Presupuesto  %s €" % HUD.format_money(GameData.NEW_GAME_MONEY))

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 0)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(columns)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(520, 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.8
	left.add_theme_constant_override("separation", 0)
	columns.add_child(left)
	var kicker := HBoxContainer.new()
	kicker.add_theme_constant_override("separation", 14)
	left.add_child(kicker)
	kicker.add_child(Editorial.caps("Nueva partida  ·  2 de 2  ·  "))
	var dot := ColorRect.new()
	dot.color = Editorial.accent(_barrio["id"])
	dot.custom_minimum_size = Vector2(10, 10)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kicker.add_child(dot)
	kicker.add_child(Editorial.caps(_barrio["nombre"], Editorial.INK))
	Editorial.space(left, 10)
	left.add_child(Editorial.label("Elige tu local", Editorial.serif(), 104, Editorial.INK))
	Editorial.space(left, 34)
	left.add_child(Editorial.hairline())
	var first_affordable := -1
	var i := 0
	for local_id in GameData.locales:
		var price := _price(local_id)
		var row := Editorial.ListRow.new(i, GameData.locales[local_id]["nombre"], "%s €" % HUD.format_money(price),
				Editorial.accent(_barrio["id"]), 84, 42)
		row.set_unavailable(price > GameData.NEW_GAME_MONEY)
		row.chosen.connect(_select)
		row.confirmed.connect(func(_index: int): _purchase())
		left.add_child(row)
		left.add_child(Editorial.hairline())
		_rows.append(row)
		_ids.append(local_id)
		if first_affordable < 0 and price <= GameData.NEW_GAME_MONEY:
			first_affordable = i
		i += 1
	Editorial.space(left, 22)
	left.add_child(Editorial.label("Próximamente: locales con terraza, con doble planta y solares para construir desde cero.",
			Editorial.sans(400), 18, Editorial.FAINT, true))

	Editorial.space(columns, 0, 100)
	columns.add_child(Editorial.hairline(Editorial.LINE, true))
	Editorial.space(columns, 0, 90)

	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 0)
	columns.add_child(_detail)
	_build_detail()
	_select(maxi(first_affordable, 0))
	Editorial.fade_in(self, 0.5)


func _build_detail() -> void:
	_d_kicker = Editorial.caps("")
	_detail.add_child(_d_kicker)
	Editorial.space(_detail, 8)
	_d_name = Editorial.label("", Editorial.serif(), 72, Editorial.INK)
	_detail.add_child(_d_name)
	Editorial.space(_detail, 6)
	_d_text = Editorial.label("", Editorial.sans(400), 22, Editorial.MUTED, true)
	_d_text.custom_minimum_size = Vector2(0, 60)
	_detail.add_child(_d_text)
	Editorial.space(_detail, 28)
	# Vienen vacíos: el plano muestra el espacio, todos a la misma escala para comparar.
	_plan_box = MarginContainer.new()
	_detail.add_child(_plan_box)
	Editorial.space(_detail, 22)
	var figures := HBoxContainer.new()
	figures.add_theme_constant_override("separation", 36)
	_detail.add_child(figures)
	for caption in ["Tamaño", "Mesas", "Visibilidad", "Tasas"]:
		var fig := Editorial.figure(caption)
		(fig[1] as Label).add_theme_font_size_override("font_size", 36)
		figures.add_child(fig[0])
		_d_figures.append(fig[1])
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_child(fill)
	_detail.add_child(Editorial.hairline())
	Editorial.space(_detail, 20)

	# La cuenta: presupuesto − local = lo que queda, con el botón de comprar.
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 26)
	_detail.add_child(foot)
	_amount(foot, "Presupuesto", "%s €" % HUD.format_money(GameData.NEW_GAME_MONEY))
	foot.add_child(_operator("−"))
	_price_value = _amount(foot, "Local", "—")
	foot.add_child(_operator("="))
	_remaining_value = _amount(foot, "Te quedan", "—")
	var push := Control.new()
	push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(push)
	_buy = Editorial.primary_button("Comprar y abrir   →", _purchase, Vector2(300, 84))
	foot.add_child(_buy)
	Editorial.space(_detail, 10)
	_note = Editorial.label("", Editorial.sans(400), 18, Editorial.MUTED, true)
	_detail.add_child(_note)


## Cifra de la cuenta: rótulo pequeño y cantidad en serif. Devuelve la cantidad.
func _amount(parent: Control, caption: String, value: String) -> Label:
	var box := VBoxContainer.new()
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_theme_constant_override("separation", 2)
	parent.add_child(box)
	box.add_child(Editorial.caps(caption, Editorial.MUTED, 15))
	var v := Editorial.label(value, Editorial.serif(), 44, Editorial.INK)
	box.add_child(v)
	return v


## «−» e «=» entre las cifras.
func _operator(sign: String) -> Control:
	var l := Editorial.label(sign, Editorial.serif(), 40, Editorial.FAINT)
	l.size_flags_vertical = Control.SIZE_SHRINK_END
	return l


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
	if i == _selected or i < 0 or i >= _rows.size():
		return
	if _selected >= 0:
		_rows[_selected].set_selected(false)
	_selected = i
	_rows[i].set_selected(true)
	var local_id: String = _ids[i]
	var local: Dictionary = GameData.locales[local_id]
	var plan := LocalFactory.build(int(local["comedor"][0]), int(local["comedor"][1]))
	var tables := LocalFactory.table_estimate(int(local["comedor"][0]), int(local["comedor"][1]))
	var price := _price(local_id)
	_d_kicker.text = ("%02d  ·  %s" % [i + 1, local.get("calle", "")]).to_upper()
	_d_name.text = local["nombre"]
	_d_text.text = local["descripcion"]
	for child in _plan_box.get_children():
		child.queue_free()
	_plan_box.add_child(PlanView.new(plan))
	_d_figures[0].text = "%d × %d" % [plan["tamano"][0], plan["tamano"][1]]
	_d_figures[1].text = "unas %d" % tables
	_d_figures[2].text = _capitalized(_visibility_word(float(local.get("visibilidad", 1.0))))
	_d_figures[3].text = "%d €/día" % roundi(price / GameData.TAX_DIVISOR)
	var remaining := GameData.NEW_GAME_MONEY - price
	_price_value.text = "%s €" % HUD.format_money(price)
	_remaining_value.text = "%s €" % HUD.format_money(remaining)
	var can_buy := remaining >= 0
	_buy.disabled = not can_buy
	var color := Editorial.INK
	if not can_buy:
		color = Editorial.RED
		_note.text = "Este local no te llega. Elige uno más barato."
	elif remaining < LOW_MONEY:
		color = Editorial.AMBER
		_note.text = "Te quedará muy poco para muebles, decoración y personal."
	else:
		_note.text = "Vienen vacíos: con lo que sobre construirás la cocina y las salas, amueblarás y contratarás."
	_remaining_value.add_theme_color_override("font_color", color)
	Editorial.fade_in(_detail)


func _purchase() -> void:
	if _selected < 0 or _buy.disabled:
		return
	Game.start(Game.pending_barrio, _ids[_selected])


func _back() -> void:
	get_tree().change_scene_to_file(START_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if _rows.is_empty():
		return
	var n := _rows.size()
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
