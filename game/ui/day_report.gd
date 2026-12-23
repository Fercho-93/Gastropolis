class_name DayReport
extends PanelContainer
## Informe de cierre del día: caja, clientes, satisfacción y platos vendidos.

signal closed

const CATEGORY_NAMES := {
	"ventas": "Ventas",
	"materia_prima": "Materia prima",
	"personal": "Personal",
	"alquiler": "Alquiler",
	"tasas": "Tasas e impuestos",
	"suministros": "Suministros",
	"invitaciones": "Invitaciones de la casa",
	"muebles": "Muebles y decoración",
	"venta_muebles": "Venta de muebles",
	"suelos": "Suelos",
	"obras": "Obras de habitaciones",
	"barra": "Copas de espera",
	"paredes": "Paredes y ventanas",
	"multas": "Multas",
}

var _body: VBoxContainer
var _scroll: ScrollContainer
var _service: VBoxContainer
var _tabs: Array[Button] = []


func _ready() -> void:
	custom_minimum_size = Vector2(1120, 0)
	add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PAPER, 36, 36, true, UiStyle.LINE, 2))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	add_child(column)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 12)
	column.add_child(tabs)
	var group := ButtonGroup.new()
	for i in 2:
		var tab := UiStyle.button(["Balance", "Servicio"][i], "blanco", _select.bind(i), Vector2(0, 64), 25, ["wallet", "cloche"][i])
		tab.toggle_mode = true
		tab.button_group = group
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiStyle.style_tab(tab)
		_tabs.append(tab)
		tabs.add_child(tab)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size.y = 680
	column.add_child(_scroll)
	var pages := VBoxContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(pages)
	_body = VBoxContainer.new()
	_service = VBoxContainer.new()
	for page in [_body, _service]:
		page.add_theme_constant_override("separation", 14)
		pages.add_child(page)
	var button := UiStyle.button("Continuar", "amarillo", func(): hide(); closed.emit(), Vector2(0, 80), 30, "chevron_right")
	button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(button)
	hide()


func _select(i: int) -> void:
	_tabs[i].button_pressed = true
	_body.visible = i == 0
	_service.visible = i == 1
	_scroll.scroll_vertical = 0


func show_report(r: Dictionary) -> void:
	for page in [_body, _service]:
		for child in page.get_children():
			page.remove_child(child)
			child.queue_free()
	_select(0)
	var profit: float = r["beneficio"]
	# Cabecera: luna, título y beneficio del día.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	_body.add_child(head)
	head.add_child(UiStyle.icon_badge("moon", UiStyle.BLUE, Color.WHITE, 64))
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", -4)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_child(UiStyle.label("Cierre del día %d" % r["dia"], 36, UiStyle.NAVY, 900))
	titles.add_child(UiStyle.label("%s · así ha ido la jornada" % r.get("dia_semana", ""), 20, UiStyle.MUTED, 700))
	head.add_child(titles)
	head.add_child(UiStyle.chip("%s%s €" % ["+" if profit >= 0.0 else "", _money(profit)],
			UiStyle.GREEN.darkened(0.15) if profit >= 0.0 else UiStyle.RED, "wallet", 26,
			UiStyle.GREEN_SOFT if profit >= 0.0 else Color("fde8e8")))

	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 12)
	_body.add_child(tiles)
	tiles.add_child(_tile("people", UiStyle.BLUE, "Clientes", "%d" % r["clientes_servidos"], "en %d grupos" % r["grupos_servidos"]))
	tiles.add_child(_tile("smile", UiStyle.GREEN, "Satisfacción", "%d / 100" % roundi(r["satisfaccion_media"]), ""))
	tiles.add_child(_tile("star", UiStyle.YELLOW_DARK, "Reputación", ("%.1f / 5" % r["reputacion"]).replace(".", ","), ""))
	var lost: int = r["grupos_perdidos"]
	tiles.add_child(_tile("door_out", UiStyle.RED if lost > 0 else UiStyle.FAINT, "Perdidos", "%d" % lost, "grupos"))

	# Lo que ha salido mal.
	var problems: Array = []
	if lost > 0:
		var reasons: Array[String] = []
		for reason in r["motivos_perdida"]:
			reasons.append("%s: %d" % [reason, r["motivos_perdida"][reason]])
		problems.append(["Grupos perdidos (%s)" % ", ".join(reasons), UiStyle.RED])
	if r["platos_tirados"] > 0:
		problems.append(["Platos tirados: %d" % r["platos_tirados"], UiStyle.RED])
	if r.get("merma", 0.0) >= 0.5:
		var thrown: Array[String] = []
		for id in r.get("merma_detalle", {}):
			thrown.append(String(Game.sim.ingredients[id]["nombre"]).to_lower())
		if r.get("platos_caducados", 0) > 0:
			thrown.append("%d plato(s) hechos" % r["platos_caducados"])
		problems.append(["Género a la basura: %s € (%s)" % [_money(r["merma"]), ", ".join(thrown)], UiStyle.ORANGE])
	for text in r.get("incidencias", []):
		problems.append([text, UiStyle.ORANGE])
	if r.get("sin_banos", 0) > 0:
		problems.append(["Clientes que buscaron los baños y no había: %d" % r["sin_banos"], UiStyle.RED])
	for p in problems:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(UiStyle.icon_rect("warning", p[1], 26))
		var l := UiStyle.label(p[0], 21, p[1].darkened(0.15), 800, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		_body.add_child(row)

	# Caja: ingresos y gastos lado a lado.
	var money := HBoxContainer.new()
	money.add_theme_constant_override("separation", 14)
	_body.add_child(money)
	var income := _money_column("Ingresos", "trend_up", UiStyle.GREEN)
	for k in r["ingresos"]:
		_money_line(income, _category(k), "+%s €" % _money(r["ingresos"][k]), UiStyle.GREEN.darkened(0.15))
	money.add_child(income.get_parent())
	var costs := _money_column("Gastos", "receipt", UiStyle.RED)
	for k in r["gastos"]:
		_money_line(costs, _category(k), "−%s €" % _money(r["gastos"][k]), UiStyle.RED)
	money.add_child(costs.get_parent())

	var foot := PackedStringArray(["Propinas para el personal: %s €" % _money(r["propinas_personal"])])
	var dishes: Dictionary = r.get("raciones_servidas", r["platos"])
	if not dishes.is_empty():
		var keys := dishes.keys()
		keys.sort_custom(func(a, b): return dishes[a] > dishes[b])
		var best: Array[String] = []
		for k in keys.slice(0, 3):
			best.append("%s (%d)" % [GameData.recipes[k]["nombre"], dishes[k]])
		foot.append("Más vendidos: " + ", ".join(best))
	_body.add_child(UiStyle.label("  ·  ".join(foot), 19, UiStyle.MUTED, 700, true))
	_service_page(r)
	TouchList.prepare(_scroll)
	show()


func _service_page(r: Dictionary) -> void:
	var log: Dictionary = r.get("servicio", ServiceLog.empty())
	_service.add_child(UiStyle.label("Servicio del día %d" % r.dia, 34, UiStyle.NAVY, 900))
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 12)
	_service.add_child(tiles)
	tiles.add_child(_tile("cloche", UiStyle.BLUE, "Entregas", str(log.bandejas), "rondas servidas"))
	tiles.add_child(_tile("clock", UiStyle.ORANGE, "Espera media", ShiftSection._mean(log.espera, log.bandejas), "hasta recoger"))
	tiles.add_child(_tile("pin", UiStyle.GREEN, "Trayecto medio", ShiftSection._mean(log.transporte, log.bandejas), "hasta el cliente"))
	for line in ShiftSection.highlights(r):
		_service.add_child(UiStyle.label(line, 22, UiStyle.NAVY, 700, true))
	if not log.pico.is_empty():
		_service.add_child(UiStyle.label("Entregas por hora", 26, UiStyle.NAVY, 900))
		var hours: Array = log.pico.keys()
		hours.sort()
		for h in hours:
			var slot: Dictionary = log.pico[h]
			var line := "%02d–%02d h     ·     %s     ·     %s de espera     ·     %s en camino" % [
					h, (h + 1) % 24, ShiftSection.deliveries(slot.n), ShiftSection._mean(slot.espera, slot.n), ShiftSection._mean(slot.transporte, slot.n)]
			_service.add_child(UiStyle.label(line, 21, UiStyle.MUTED, 700, true))


## Recuadro de una cifra: icono, rótulo, valor y nota.
func _tile(icon_name: String, color: Color, caption: String, value: String, note: String) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.SOFT, 22, 18))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	row.add_child(UiStyle.icon_rect(icon_name, color, 36))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -4)
	row.add_child(box)
	box.add_child(UiStyle.label(caption, 18, UiStyle.MUTED, 700))
	box.add_child(UiStyle.label(value, 30, UiStyle.NAVY, 900))
	if note != "":
		box.add_child(UiStyle.label(note, 16, UiStyle.FAINT, 700))
	return panel


## Columna de ingresos o de gastos. Devuelve la caja donde van las líneas.
func _money_column(title: String, icon_name: String, color: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PAPER, 22, 20, false, UiStyle.LINE, 2))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(UiStyle.icon_rect(icon_name, color, 26))
	head.add_child(UiStyle.label(title, 22, UiStyle.NAVY, 900))
	box.add_child(head)
	return box


func _money_line(box: VBoxContainer, text: String, value: String, color: Color) -> void:
	var row := HBoxContainer.new()
	var name_label := UiStyle.label(text, 20, UiStyle.INK, 700)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	row.add_child(UiStyle.label(value, 20, color, 800))
	box.add_child(row)


static func _category(key: String) -> String:
	return CATEGORY_NAMES.get(key, key.capitalize())


static func _money(value: float) -> String:
	return ("%.2f" % value).replace(".", ",")
