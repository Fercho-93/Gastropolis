class_name ComputerScreen
extends PanelContainer
## Ordenador del despacho: se abre cuando el gestor se sienta a usarlo y reúne los
## módulos de gestión. El tiempo sigue corriendo mientras está abierto (se puede pausar).
##
## El Resumen dice qué queda por hacer y lleva a cada sitio con un botón; las pestañas
## avisan con un número cuando algo necesita atención. Teclas: 1-9 cambian de sección,
## Esc cierra.

signal closed
## Pide abrir el modo Construir en una pestaña del catálogo ("mesas", "cocina"...).
signal build_requested(tab: String)

## Secciones en el orden en que se suelen necesitar: id -> [título, para qué sirve].
const MODULES := {
	"resumen": ["Resumen", "Cómo va el día y qué te queda por hacer."],
	"carta": ["Carta y precios", "Qué platos ofreces y a qué precio."],
	"pedidos": ["Despensa", "A quién compras, qué tienes guardado y cuánto te dura."],
	"cocina": ["Cocina", "Qué platos hay hechos, cuáles faltan y quién los prepara."],
	"planificador": ["Planificador", "Qué días abres y a qué horas."],
	"personal": ["Personal", "Tu equipo y la gente que busca trabajo."],
	"barrio": ["Barrio", "Licencia, competencia y clientela de la zona."],
	"finanzas": ["Finanzas", "Ingresos, gastos y cómo van los últimos días."],
	"turno": ["Turno", "Tiempos de servicio, equipo y ambiente de cada mesa."],
}
## El mostrador da acceso a las gestiones del servicio sin mandar al gestor al despacho.
const BAR_MODULES := {
	"carta": ["Carta y precios", "Con la carta de bar, los clientes pueden comer y beber en los taburetes del mostrador."],
	"pedidos": ["Pedidos", "Compra género y consulta el espacio que queda bajo la barra."],
	"cocina": ["Vitrina y tandas", "Consulta las existencias durante el servicio y prepara más raciones."],
	"turno": ["Turno", "Tiempos de servicio, equipo y ambiente de cada puesto."],
}
## Secciones que cambian solas con el tiempo y se refrescan mientras se miran.
const LIVE_MODULES := ["resumen", "pedidos", "cocina", "finanzas", "turno"]

const DESK := UiStyle.DESK
const CARD := UiStyle.DESK_CARD
const CARD_HI := UiStyle.DESK_CARD_HI
const TEXT := UiStyle.DESK_TEXT
const MUTED := Color("51607a")
const DIM := UiStyle.DESK_MUTED
const FAINT := Color("9aa8bd")
const GOOD := Color("2f9e58")
const WARN := Color("d9861a")
const BAD := Color("d94c4c")
const ACCENT := UiStyle.BLUE_DARK
const BLUE := UiStyle.BLUE
## Icono de cada sección.
const MODULE_ICONS := {
	"resumen": "home", "carta": "fork_knife", "pedidos": "box", "cocina": "chef", "planificador": "calendar",
	"personal": "people", "barrio": "pin", "finanzas": "coins", "turno": "cloche",
}

var _tabs := {}
var _badges := {}
var _sections := MODULES
var _heading: Label
var _office_chip: PanelContainer
var _keys: Label
var _content: VBoxContainer
## Dónde se añaden las líneas: el contenido o la tarjeta abierta.
var _target: Container
var _scroll: ScrollContainer
var _title: Label
var _subtitle: Label
var _time_hint: Label
var _pause: Button
var _message: Label
var _message_tween: Tween
var _current := "resumen"
var _refresh_left := 0.0
## La lista se está deslizando (con el dedo o por la inercia).
var _sliding := false
## Secciones con archivo propio.
var _pantry := PantrySection.new(self)
var _kitchen := KitchenSection.new(self)
var _service := ShiftSection.new(self)


func _ready() -> void:
	add_theme_stylebox_override("panel", UiStyle.box(DESK, 34, 0, true, Color("d6e4f7"), 3))
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 26)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	margin.add_child(column)

	# Cabecera: «Oficina · Sede de gestión», si el tiempo corre, pausa y volver al local.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	column.add_child(header)
	header.add_child(UiStyle.icon_badge("chart", UiStyle.BLUE, Color.WHITE, 76))
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_constant_override("separation", -2)
	header.add_child(heading)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 14)
	heading.add_child(title_row)
	_heading = UiStyle.label("Oficina", 42, TEXT, 900)
	title_row.add_child(_heading)
	_office_chip = UiStyle.chip("Sede de gestión", UiStyle.BLUE_DARK, "", 20, UiStyle.BLUE_SOFT)
	title_row.add_child(_office_chip)
	_time_hint = UiStyle.label("", 20, DIM, 700)
	heading.add_child(_time_hint)
	_pause = _button("Pausar", "secundario", func(): Game.clock.toggle_pause(), Vector2(190, 68), 24)
	_pause.icon = UiStyle.icon("pause")
	_pause.add_theme_constant_override("icon_max_width", 26)
	header.add_child(_pause)
	header.add_child(UiStyle.button("Volver al local", "blanco", close, Vector2(270, 68), 24, "chevron_left"))

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 22)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)

	# Menú lateral: una pestaña por sección (la elegida, amarilla), con aviso si algo
	# necesita atención.
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 8)
	body.add_child(menu)
	var group := ButtonGroup.new()
	for id in MODULES:
		var b := Button.new()
		b.text = MODULES[id][0]
		b.icon = UiStyle.icon(MODULE_ICONS[id])
		b.add_theme_constant_override("icon_max_width", 34)
		b.add_theme_constant_override("h_separation", 14)
		b.toggle_mode = true
		b.button_group = group
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(340, 64)
		b.add_theme_font_size_override("font_size", 25)
		UiStyle.style_tab(b, UiStyle.BLUE, Color.WHITE, CARD, MUTED)
		b.pressed.connect(_show.bind(id))
		var badge := Label.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.anchor_left = 1.0
		badge.anchor_right = 1.0
		badge.anchor_top = 0.5
		badge.anchor_bottom = 0.5
		badge.offset_left = -50.0
		badge.offset_right = -12.0
		badge.offset_top = -19.0
		badge.offset_bottom = 19.0
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_theme_font_override("font", UiStyle.font(900))
		badge.add_theme_font_size_override("font_size", 20)
		badge.hide()
		b.add_child(badge)
		menu.add_child(b)
		_tabs[id] = b
		_badges[id] = badge
	_keys = UiStyle.label("", 18, FAINT, 700)
	_keys.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_keys.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	menu.add_child(_keys)

	# Contenido: título de la sección, para qué sirve y lo que tiene.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 2)
	body.add_child(right)
	_title = UiStyle.label("", 34, TEXT, 900)
	right.add_child(_title)
	_subtitle = _label("", 21, DIM)
	right.add_child(_subtitle)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	right.add_child(gap)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_started.connect(func(): _sliding = true)
	_scroll.scroll_ended.connect(func(): _sliding = false)
	right.add_child(_scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 14)
	_scroll.add_child(_content)
	_target = _content

	# Pie: lo que acaba de pasar.
	_message = UiStyle.label("", 22, GOOD, 800)
	_message.clip_text = true
	column.add_child(_message)
	hide()


## Abre una sección concreta (desde la barra de abajo del juego).
func show_module(id: String) -> void:
	if _sections.has(id):
		_show(id)


## Cuántas cosas urgentes o avisos hay pendientes (para el aviso de la barra de abajo).
func pending_count() -> int:
	return _todo_items().filter(func(i: Dictionary): return i["nivel"] != "info").size()


func open(id := "", from_bar := false) -> void:
	if at_bar() != from_bar:
		_scroll.scroll_vertical = 0
	_sections = BAR_MODULES if from_bar else MODULES
	_heading.text = "Barra" if from_bar else "Oficina"
	_office_chip.visible = not from_bar
	_keys.text = "1–%d  Cambiar de sección\nEsc  Volver al local" % _sections.size()
	for key in _tabs:
		_tabs[key].visible = _sections.has(key)
		if _sections.has(key):
			_tabs[key].text = _sections[key][0]
	_sliding = false
	show()
	_message.text = ""
	if not _sections.has(id):
		id = _current if _sections.has(_current) else _sections.keys()[0]
	_show(id)


func at_bar() -> bool:
	return _sections == BAR_MODULES


func close() -> void:
	if visible:
		hide()
		closed.emit()


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
		return
	var index: int = event.keycode - KEY_1
	if index >= 0 and index < _sections.size():
		_show(_sections.keys()[index])
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	_refresh_left -= delta
	if _refresh_left > 0.0:
		return
	_refresh_left = 1.0
	_update_header()
	_update_badges()
	# Lo que cambia solo con el tiempo se actualiza en directo (sin perder la posición), pero
	# no a mitad de un deslizamiento: rehacer la lista lo cortaría.
	if LIVE_MODULES.has(_current) and not _sliding and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_show(_current)


func _show(id: String) -> void:
	var saved := _scroll.scroll_vertical if id == _current else 0
	_current = id
	_tabs[id].button_pressed = true
	_title.text = _sections[id][0]
	_subtitle.text = _sections[id][1]
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_target = _content
	match id:
		"resumen": _summary()
		"carta": _menu_module()
		"pedidos": _pantry.build()
		"cocina": _kitchen.build()
		"planificador": _planner_module()
		"personal": _staff_module()
		"barrio": _district_module()
		"finanzas": _finances_module()
		"turno": _service.build()
	_target = _content
	TouchList.prepare(_scroll)
	_update_header()
	_update_badges()
	if saved > 0:
		await get_tree().process_frame
	_scroll.scroll_vertical = saved


func _update_header() -> void:
	var paused := Game.clock.is_paused()
	_pause.text = "Reanudar" if paused else "Pausar"
	_pause.icon = UiStyle.icon("play" if paused else "pause")
	_time_hint.text = "%s · %02d:%02d · %s" % [Calendar.short_text(Game.clock.get_day() - 1), Game.clock.get_hour(), Game.clock.get_minute(),
			"tiempo en pausa" if paused else "el tiempo sigue corriendo"]
	_time_hint.add_theme_color_override("font_color", ACCENT if paused else DIM)


## Número en cada pestaña con lo que pide atención (rojo si es urgente).
func _update_badges() -> void:
	var counts := {}
	var urgent := {}
	for item in _todo_items():
		if item["nivel"] == "info" or item["modulo"] == "":
			continue
		counts[item["modulo"]] = counts.get(item["modulo"], 0) + 1
		if item["nivel"] == "urgente":
			urgent[item["modulo"]] = true
	for id in _badges:
		var badge: Label = _badges[id]
		badge.visible = counts.has(id)
		if badge.visible:
			badge.text = str(counts[id])
			badge.add_theme_stylebox_override("normal", _box(BAD if urgent.has(id) else UiStyle.BLUE, 20, 0))
			badge.add_theme_color_override("font_color", Color.WHITE)


## Un mensaje abajo con lo que acaba de pasar; se desvanece solo.
func _notify(text: String, color: Color = GOOD) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", color)
	_message.modulate.a = 1.0
	if _message_tween != null:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_interval(5.0)
	_message_tween.tween_property(_message, "modulate:a", 0.0, 1.0)


func _go_build(tab: String) -> void:
	close()
	build_requested.emit(tab)


func _place_order() -> void:
	var problem := Game.sim.place_order()
	if problem == "":
		_notify("Pedido hecho: llega %s." % Game.sim.next_delivery_text())
	else:
		_notify(problem, WARN)
	_show(_current)


## Sale del ordenador y se pone a guardar las cajas del pedido.
func _store_boxes() -> void:
	close()
	Game.sim.set_manager_covering("almacen")


# --- Qué hacer ahora ------------------------------------------------------------

## Lo que necesita atención: {nivel: urgente|aviso|info, texto, detalle, modulo, boton, accion}.
func _todo_items() -> Array[Dictionary]:
	var sim := Game.sim
	var items: Array[Dictionary] = []
	if sim.finances.money < 0.0:
		items.append(_todo("urgente", "Estás en números rojos", "Revisa los gastos y los precios de la carta.", "finanzas", "Ver finanzas", _show.bind("finanzas")))
	var building := LotPlan.missing(sim.layout)
	if not building.is_empty():
		items.append(_todo("urgente", "Completa el local", "En Construir → Muros elige Edificio entero o Patio al aire libre para completar el perímetro y el suelo.",
				"", "Ir a Construir", _go_build.bind("tabiques")))
	var to_build := sim.missing_essentials().filter(func(t: String): return not building.has(t))
	var bar_menu := sim.uses_bar_setup()
	if to_build.has("una mesa"):
		items.append(_todo("urgente", "Pon una mesa en el comedor", "Necesitas una mesa para servir esta carta de restaurante.", "", "Ir a Construir", _go_build.bind("mesas")))
		to_build.erase("una mesa")
	if not to_build.is_empty():
		var tip := "El restaurante necesita una despensa equipada y una cocina con fogón y pase."
		if bar_menu:
			tip = "Coloca la barra en la sala y deja espacio para servir. Puedes usar una mesa o un taburete junto al mostrador."
		var tab := "equipo" if bar_menu else "habitaciones"
		items.append(_todo("urgente", "Te falta construir: %s" % ", ".join(to_build), tip,
				"", "Ir a Construir", _go_build.bind(tab)))
	if sim.menu.is_empty():
		items.append(_todo("urgente", "Haz la carta", "Elige al menos una bebida o un plato para abrir.", "carta", "Elegir carta", _show.bind("carta")))
	var blocked := sim.dishes_without_equipment()
	if not blocked.is_empty():
		var missing: Array[String] = []
		for entry in blocked:
			for tag in entry["falta"]:
				if not missing.has(tag):
					missing.append(tag)
		var hot_bar: bool = sim.pantry.plan()["barra"] and not sim.layout.kitchen_works() \
				and blocked.all(func(d): return sim.customers.orders.hot_snack(d["receta"]))
		var detail := "Coloca un fogoncillo en la barra." if hot_bar else "Necesitas: %s." % ", ".join(missing)
		items.append(_todo("aviso", "Falta equipo para %d plato(s)" % blocked.size(), detail,
				"carta", "Comprar equipo", _go_build.bind("equipo" if hot_bar else "cocina")))
	if sim.needs_order():
		var level := "urgente" if not sim.dishes_without_stock().is_empty() else "aviso"
		items.append(_todo(level, "Haz el pedido a los proveedores", "Unos %d €. Llega %s." % [roundi(sim.order_cost()), sim.next_delivery_text()],
				"pedidos", "Pedir ahora", _place_order))
	elif sim.order_placed and not sim.ordering_automatic():
		items.append(_todo("info", "Pedido en camino", "Llega %s." % sim.next_delivery_text(), "pedidos", "Ver despensa", _show.bind("pedidos")))
	_kitchen_todos(items)
	if not sim.open_today:
		items.append(_todo("info", "Hoy no abres", "Los días y las horas se cambian en el Planificador.", "planificador", "Ver planificador", _show.bind("planificador")))
	elif sim.last_entry_hour > sim.legal_last_entry:
		items.append(_todo("aviso", "Hoy cierras más tarde de lo que permite la licencia", "Si pasa un inspector, te multará.",
				"planificador", "Ver planificador", _show.bind("planificador")))
	if not sim.barrio.is_empty():
		var problems := sim.inspection_problems()
		if not problems.is_empty():
			items.append(_todo("aviso", "Un inspector encontraría problemas", ", ".join(problems) + ".", "barrio", "Ver barrio", _show.bind("barrio")))
	if sim.manager.energy < 30.0:
		items.append(_todo("aviso", "Estás muy cansado", "Tómate un café en la cafetera o contrata a alguien que te ayude.", "", "", Callable()))
	if sim.staff.is_empty() and not sim.candidates.is_empty() and not sim.menu.is_empty():
		items.append(_todo("info", "Lo haces todo tú", "Hoy buscan trabajo %d persona(s)." % sim.candidates.size(), "personal", "Ver candidatos", _show.bind("personal")))
	return items


## Lo pendiente de la comida: guardar el pedido, lo que se estropea y los platos por adelantar.
func _kitchen_todos(items: Array[Dictionary]) -> void:
	var sim := Game.sim
	if not sim.pantry.free_box().is_empty():
		items.append(_todo("aviso", "Hay %d caja(s) del pedido por guardar" % sim.pantry.boxes.size(), "Están en la entrada. Lo fresco pierde un día si se queda al calor.",
				"pedidos", "Guardarlo yo", _store_boxes))
	var expiring := sim.pantry.expiring_tonight()
	if not expiring.is_empty():
		var names: Array[String] = []
		for id in expiring:
			names.append(String(sim.ingredients[id]["nombre"]).to_lower())
		items.append(_todo("info", "Género que se estropea esta noche", "Gástalo hoy: %s." % ", ".join(names), "pedidos", "Ver despensa", _show.bind("pedidos")))
	for kind in ["frio", "seco"]:
		if sim.pantry.used_when_full(kind) > sim.pantry.capacity(kind) + 0.5:
			items.append(_todo("aviso", "No te cabe lo que compras %s" % ("en la nevera" if kind == "frio" else "en el almacén"), "Lo que no quepa se tirará al cerrar.",
					"pedidos", "Ver despensa", _show.bind("pedidos")))
	var made := sim.prepared
	var waiting := 0
	var could := false
	for id in sim.menu:
		waiting += made.pending(id)
		could = could or (made.can_prepare(id) and sim.can_cook(id) and made.portions_in_stock(id) > 0)
	if waiting > 0 and sim.open_today and not KitchenSection.someone_cooks():
		items.append(_todo("aviso", "Faltan %d plato(s) por adelantar y nadie cocina" % waiting, "Ponte a cocinar o contrata a un cocinero.",
				"cocina", "Ver cocina", _show.bind("cocina")))
	elif could and made.targets.is_empty() and made.requests.is_empty() and made.total() == 0 and made.capacity() > 0:
		items.append(_todo("info", "Puedes adelantar platos", "Los que dejes hechos antes de abrir salen en un momento.", "cocina", "Ver cocina", _show.bind("cocina")))


func _todo(level: String, text: String, detail: String, module: String, button: String, action: Callable) -> Dictionary:
	return { "nivel": level, "texto": text, "detalle": detail, "modulo": module, "boton": button, "accion": action }


func _todo_row(item: Dictionary) -> void:
	var colors := { "urgente": BAD, "aviso": WARN, "info": UiStyle.BLUE }
	var words := { "urgente": "Urgente", "aviso": "Aviso", "info": "Info" }
	var panel := _sub_panel()
	var row := panel.get_child(0) as HBoxContainer
	var chip := _chip(words[item["nivel"]], colors[item["nivel"]])
	chip.custom_minimum_size = Vector2(110, 0)
	row.add_child(chip)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	text.add_child(_label(item["texto"], 24, TEXT))
	text.add_child(_label(item["detalle"], 20, DIM))
	row.add_child(text)
	if item["boton"] != "":
		row.add_child(_button(item["boton"], "primario" if item["nivel"] == "urgente" else "secundario", item["accion"], Vector2(230, 56)))


# --- Resumen ------------------------------------------------------------------

func _summary() -> void:
	var sim := Game.sim
	var f := sim.finances
	var yesterday: Dictionary = sim.history.back() if not sim.history.is_empty() else {}
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 14)
	_content.add_child(stats)
	var sales := float(f.income.get("ventas", 0.0)) + float(f.income.get("barra", 0.0))
	var served: int = sim.day_stats["clientes_servidos"]
	_stat(stats, "coins", GOOD, "Ventas hoy", HUD.format_money(sales) + " €", _delta(sales, yesterday.get("ingresos", -1.0)))
	_stat(stats, "people", UiStyle.BLUE, "Clientes hoy", str(served), _delta(served, yesterday.get("clientes", -1.0)))
	_stat(stats, "star", ACCENT, "Reputación", ("%.1f / 5" % sim.average_stars()).replace(".", ","),
			_delta(sim.average_stars(), yesterday.get("reputacion", -1.0), true))
	_stat(stats, "bolt", UiStyle.ORANGE, "Energía", "%d %%" % roundi(sim.manager.energy), sim.manager.energy_word())

	_card("Qué hacer ahora", "", "target")
	var items := _todo_items()
	var order := { "urgente": 0, "aviso": 1, "info": 2 }
	items.sort_custom(func(a: Dictionary, b: Dictionary): return order[a["nivel"]] < order[b["nivel"]])
	if not items.any(func(i: Dictionary): return i["nivel"] != "info"):
		_line("Todo listo para el servicio.", 24, GOOD)
	for item in items:
		_todo_row(item)

	_card("Planificador de apertura", "Define qué días abres y tu horario. Toca un interruptor para abrir o cerrar.", "calendar")
	_card_action("Editar semana", "pencil", _show.bind("planificador"))
	_week_strip()

	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 14)
	_content.add_child(pair)
	var chart_card := _card("Ventas (últimos 7 días)", "", "chart", pair)
	chart_card.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chart_card.get_parent().size_flags_stretch_ratio = 1.1
	var days := sim.history.slice(maxi(0, sim.history.size() - 6))
	var values: Array[float] = []
	var labels: Array[String] = []
	for h in days:
		values.append(float(h["ingresos"]))
		labels.append(Calendar.short_text(int(h["dia"]) - 1).get_slice(" ", 0))
	values.append(f.total(f.income))
	labels.append("Hoy")
	var week_total := 0.0
	for v in values:
		week_total += v
	_line("%s €" % HUD.format_money(week_total), 34, TEXT)
	var chart := BarChart.new()
	chart.values = values
	chart.labels = labels
	chart.custom_minimum_size = Vector2(0, 230)
	_target.add_child(chart)
	if sim.history.is_empty():
		_line("Cada día que cierres aparecerá aquí.", 18, FAINT)

	var team_card := _card("Estado del equipo", "", "people", pair)
	team_card.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if sim.staff.is_empty():
		_team_row("chef", "Tú, el gestor", "Lo haces todo: cocina, sala y pedidos", sim.manager.energy, "energía")
		_line("Contrata a alguien para quitarte trabajo.", 20, DIM)
	for s in sim.staff.slice(0, 4):
		_team_row("chef" if s.rol == "cocina" else "user", s.nombre, s.rol_name(), s.moral, "ánimo")
	if sim.staff.size() > 4:
		_line("y %d más en Personal" % (sim.staff.size() - 4), 18, DIM)

	if not sim.candidates.is_empty():
		_card("Contratación recomendada", "Amplía tu equipo y mejora el servicio.", "user_plus")
		_card_action("Ver candidatos", "chevron_right", _show.bind("personal"))
		var cards := HBoxContainer.new()
		cards.add_theme_constant_override("separation", 14)
		_target.add_child(cards)
		var ranked := range(sim.candidates.size())
		ranked.sort_custom(func(a: int, b: int): return _best_role(sim.candidates[a])[1] > _best_role(sim.candidates[b])[1])
		for i in ranked.slice(0, 2):
			cards.add_child(_candidate_card(i))


## "+8 %" frente a ayer (o "" si no hay con qué comparar).
func _delta(now: float, before: float, absolute: bool = false) -> String:
	if before < 0.0:
		return ""
	if absolute:
		var diff := now - before
		return ("%s%.1f frente a ayer" % ["↑ +" if diff >= 0.0 else "↓ ", diff]).replace(".", ",")
	if before <= 0.0:
		return ""
	var pct := (now - before) / before * 100.0
	return "%s%d %% frente a ayer" % ["↑ +" if pct >= 0.0 else "↓ ", roundi(pct)]


## Los siete días de la semana con su interruptor y su horario.
func _week_strip() -> void:
	var sim := Game.sim
	var today := Calendar.weekday(sim.day())
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 10)
	_target.add_child(strip)
	for wd in 7:
		var d := sim.schedule.day(wd)
		var col := PanelContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_stylebox_override("panel", UiStyle.box(CARD_HI if wd != today else Color("cfe2fb"), 16, 10))
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_child(box)
		var name := UiStyle.label(Calendar.WEEKDAYS[wd].capitalize().substr(0, 3), 22, TEXT if d["abierto"] else FAINT, 900)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(name)
		var toggle := CheckButton.new()
		toggle.button_pressed = d["abierto"]
		toggle.focus_mode = Control.FOCUS_NONE
		toggle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		toggle.toggled.connect(func(_on: bool):
			sim.schedule.toggle(wd)
			_refresh_today()
			_show("resumen"))
		box.add_child(toggle)
		var hours := UiStyle.label("%02d:00\n–\n%02d:00" % [int(d["desde"]), int(d["hasta"]) % 24] if d["abierto"] else "Cerrado", 20,
				MUTED if d["abierto"] else FAINT, 800)
		hours.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(hours)
		strip.add_child(col)


func _team_row(icon_name: String, name: String, role: String, value: float, what: String) -> void:
	var row := _sub_panel().get_child(0) as HBoxContainer
	row.add_child(UiStyle.icon_badge(icon_name, UiStyle.BLUE_SOFT, UiStyle.BLUE_DARK, 54))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", -2)
	info.add_child(UiStyle.label(name, 24, TEXT, 800))
	info.add_child(UiStyle.label(role, 18, DIM, 700))
	row.add_child(info)
	var face := "smile" if value >= 60.0 else ("neutral" if value >= 40.0 else "sad")
	var color := GOOD if value >= 60.0 else (WARN if value >= 40.0 else BAD)
	row.add_child(UiStyle.icon_rect(face, color, 34))
	var bar := UiStyle.bar(value, 100.0, color, 110, 14, Color("dce8f8"))
	bar.tooltip_text = "%s %d" % [what, roundi(value)]
	row.add_child(bar)
	row.add_child(_fixed_label(str(roundi(value)), 22, TEXT, 40))


## El puesto que mejor le iría a un candidato y su aptitud: [rol, aptitud].
func _best_role(c: Dictionary) -> Array:
	var probe := StaffMember.new({ "nombre": c["nombre"], "puesto": StaffMember.ROLE_WAITER, "velocidad": c["velocidad"], "trato": c["trato"],
			"habilidad": c["habilidad"], "salario_dia": c["salario_dia"] }, 0, Vector2i.ZERO)
	var best := "sala"
	for rol in StaffMember.ROLES:
		if probe.aptitude(rol) > probe.aptitude(best):
			best = rol
	return [best, probe.aptitude(best)]


## Tarjeta blanca de un candidato (como en la maqueta).
func _candidate_card(index: int) -> Control:
	var sim := Game.sim
	var c: Dictionary = sim.candidates[index]
	var best := _best_role(c)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PAPER, 22, 20, true))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	box.add_child(top)
	top.add_child(UiStyle.icon_badge("chef" if best[0] == "cocina" else "user", Color("e7f0fc"), UiStyle.BLUE_DARK, 60))
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", -4)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(UiStyle.label(c["nombre"], 28, UiStyle.NAVY, 900))
	names.add_child(UiStyle.label(StaffMember.ROLES[best[0]][0], 20, UiStyle.MUTED, 700))
	top.add_child(names)
	top.add_child(UiStyle.chip(str(roundi(best[1])), UiStyle.BLUE_DARK, "star_outline", 22, UiStyle.BLUE_SOFT))
	box.add_child(UiStyle.label("Velocidad %d · Trato %d · Habilidad %d" % [c["velocidad"], c["trato"], c["habilidad"]], 19, UiStyle.INK, 700))
	var character := StaffLife.candidate_traits_text(c.get("rasgos", []), sim.staff_traits)
	if character != "":
		box.add_child(UiStyle.label(character, 18, UiStyle.MUTED, 700, true))
	var bottom := HBoxContainer.new()
	box.add_child(bottom)
	var pay := UiStyle.label("%d €/día" % int(c["salario_dia"]), 26, UiStyle.NAVY, 900)
	pay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(pay)
	var problem := sim.hire_problem(index)
	var hire := UiStyle.button("Contratar", "amarillo", func():
		var result := sim.hire(index)
		_notify(result if result != "" else "%s se incorpora al equipo." % c["nombre"], WARN if result != "" else GOOD)
		_show(_current), Vector2(170, 56), 22)
	hire.disabled = problem != ""
	hire.tooltip_text = problem
	bottom.add_child(hire)
	return panel


func _stat(parent: Container, icon_name: String, color: Color, title: String, value: String, note: String) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UiStyle.box(CARD, 20, 18))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	row.add_child(UiStyle.icon_rect(icon_name, color, 44))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -4)
	row.add_child(box)
	box.add_child(UiStyle.label(title, 19, DIM, 800))
	box.add_child(UiStyle.label(value, 32, TEXT, 900))
	if note != "":
		var good := not note.begins_with("↓")
		box.add_child(UiStyle.label(note, 16, (GOOD if good else BAD) if note.begins_with("↑") or note.begins_with("↓") else FAINT, 800))
	parent.add_child(panel)


## Gráfica de barras sencilla (ventas por día): la barra más alta, en amarillo.
class BarChart extends Control:
	var values: Array[float] = []
	var labels: Array[String] = []

	func _draw() -> void:
		var font := UiStyle.font(800)
		var bottom := size.y - 30.0
		var top := 10.0
		var top_value := 1.0
		for v in values:
			top_value = maxf(top_value, v)
		var n := maxi(values.size(), 1)
		var slot := size.x / n
		var best := values.find(top_value) if not values.is_empty() else -1
		draw_line(Vector2(0, bottom), Vector2(size.x, bottom), Color(1, 1, 1, 0.12), 2.0)
		for i in values.size():
			var h := (bottom - top) * values[i] / top_value
			var w := minf(54.0, slot * 0.55)
			var x := slot * i + (slot - w) / 2.0
			var style := UiStyle.box(UiStyle.BLUE if i == best and values[i] > 0.0 else Color("a9cdf5"), 8, 0)
			style.corner_radius_bottom_left = 2
			style.corner_radius_bottom_right = 2
			if h > 2.0:
				draw_style_box(style, Rect2(x, bottom - h, w, h))
			var text: String = labels[i] if i < labels.size() else ""
			var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			draw_string(font, Vector2(slot * i + (slot - tw) / 2.0, size.y - 6.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiStyle.DESK_MUTED)


# --- Carta --------------------------------------------------------------------

## La carta: qué platos ofreces y a qué precio. Lo que pones decide qué ingredientes compras.
func _menu_module() -> void:
	var sim := Game.sim
	var on_menu: Array = sim.recipes.keys().filter(func(id: String): return sim.menu.has(id))
	var others: Array = sim.recipes.keys().filter(func(id: String): return not sim.menu.has(id))

	var orders := sim.customers.orders
	var service := "Restaurante" if orders.has_mains() else "Tapeo con cocina"
	if orders.bar_service():
		service = "Bar de tapas" if on_menu.any(orders.hot_snack) else "Bebidas y tapas frías"
	if sim.menu.is_empty():
		service = "Elige el servicio"
	var detail := "Cambia los precios con − y +. El margen descuenta los ingredientes."
	if at_bar() or not sim.layout.kitchen_works():
		detail = "La barra guarda las bebidas y las tapas. Para servir tortilla, croquetas o bravas, añade un fogoncillo en Decorar → Equipo."
		if orders.can_heat_tapas():
			detail = "Puedes cocinar tortilla, croquetas y bravas por tandas. Ajusta las raciones en la vitrina."
	if at_bar() and (sim.menu.is_empty() or orders.bar_service(true)):
		var seats := sim.layout.counter_seats().size()
		if seats == 0:
			if not sim.layout.bar_posts().is_empty() and not sim.layout.tables.is_empty():
				detail = "Sirves en las mesas. Para añadir plazas de barra, pega taburetes al mostrador."
			else:
				detail = "Deja sitio para servir y coloca una mesa o un taburete pegado al mostrador."
		else:
			detail = ("1 plaza en barra. " if seats == 1 else "%d plazas en barra. " % seats) + detail
	_card("Tu carta · %d %s · %s" % [on_menu.size(), "opción" if on_menu.size() == 1 else "opciones", service], detail, "fork_knife")
	if at_bar():
		_card_action("Pedir género", "cart", _show.bind("pedidos"))
	if not orders.bar_service() or on_menu.size() < orders.bar_menu().size():
		var quick := _row()
		var launch := _button("Carta de bar", "secundario", func(): _confirm_bar_menu(quick), Vector2(214, 54))
		quick.add_child(launch)
		var list := "Bebidas, café, pinchos, aceitunas y frutos secos"
		if orders.can_heat_tapas():
			list += ", con tortilla, croquetas y bravas"
		var offer := _label(list, 20, DIM)
		offer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quick.add_child(offer)
	if on_menu.is_empty():
		_line("Elige al menos una bebida o un plato para abrir.", 22, WARN)
	else:
		var head := _row()
		for col in [["Plato", 320], ["Precio", 230], ["Coste", 100], ["Margen", 170], ["Estado", 0]]:
			head.add_child(_fixed_label(col[0], 18, FAINT, col[1]))
		for id in on_menu:
			_dish_row(id)
		_diet_options(orders)

	_card("Añadir platos", "Al añadir un plato, sus ingredientes pasan solos a tu lista de la compra.", "plus")
	if others.is_empty():
		_line("Ya tienes todos los platos en la carta.", 22, GOOD)
	for id in others:
		_new_dish_row(id)

	if at_bar() and not sim.layout.kitchen_works():
		_card("Equipo de barra", "Amplía el mostrador para guardar más género o coloca un fogoncillo para cocinar tapas.", "chef")
		_card_action("Ver equipo", "hammer", _go_build.bind("equipo"))
		return
	_card("Equipo de cocina", "Cada plato necesita su equipo (fuego, horno, plancha, nevera). Más equipo = más platos a la vez y más rápido.", "chef")
	var tags: PackedStringArray = []
	for tag in sim.layout.kitchen_tags:
		tags.append("%s ×%d" % [tag, sim.layout.kitchen_tags[tag]])
	_line("Tienes: %s." % (", ".join(tags) if not tags.is_empty() else "nada"), 22, MUTED)
	_line("Más platos a la vez: +%d · Tiempo ahorrado: %d %% · Limpieza: +%d" % [sim.layout.kitchen_capacity,
			roundi(minf(sim.layout.kitchen_speed, RestaurantSim.MAX_KITCHEN_SPEED) * 100.0), roundi(sim.layout.kitchen_cleanliness)], 20, DIM)
	var actions := _row()
	actions.add_child(_button("Comprar equipo de cocina", "secundario", _go_build.bind("cocina"), Vector2(360, 56)))


func _diet_options(orders: CustomerOrders) -> void:
	var kind := "bebidas" if "bebida" in orders.meal_categories() else "platos"
	_card("Dietas y alérgenos", "Toca una dieta para ver los %s que se pueden pedir. El juego usa los ingredientes de cada receta y no simula las trazas." % kind)
	var buttons := HFlowContainer.new()
	buttons.add_theme_constant_override("h_separation", 10)
	buttons.add_theme_constant_override("v_separation", 8)
	_target.add_child(buttons)
	var summary := orders.diet_summary()
	var detail := _label(summary, 20, WARN)
	detail.visible = summary != ""
	_target.add_child(detail)
	for diet in orders.diets.profiles:
		var title := orders.diets.name_of(diet)
		var options := orders.meal_options(diet)
		var caption := "%s · %d" % [title, options.size()]
		var button := _button(caption, "secundario", _show_options.bind(detail, diet), Vector2(0, 52), 20)
		buttons.add_child(button)


func _show_options(detail: Label, diet: String) -> void:
	var sim := Game.sim
	var orders := sim.customers.orders
	var categories := orders.meal_categories()
	var names: Array[String] = []
	var ideas: Array[String] = []
	for id in sim.recipes:
		if orders.category(id) not in categories or not orders.diets.allows(id, diet):
			continue
		var title: String = sim.recipes[id]["nombre"]
		if sim.menu.has(id):
			names.append(title + ("" if orders.available(id) else " (no disponible)"))
		elif ideas.size() < 3 and sim.kitchen.missing_for(id).is_empty():
			ideas.append(title)
	detail.text = orders.diets.name_of(diet) + " · " + (", ".join(names) if not names.is_empty() else "Sin opciones en la carta")
	if not ideas.is_empty():
		detail.text += "\nPuedes añadir " + ", ".join(ideas).to_lower()
	detail.add_theme_color_override("font_color", WARN if names.is_empty() else TEXT)
	detail.show()


func _diet_line(container: VBoxContainer, id: String) -> void:
	var orders := Game.sim.customers.orders
	var tags := orders.diets.description(id, not orders.poured(id))
	if tags != "":
		container.add_child(_label(tags, 18, DIM))


func _dish_row(id: String) -> void:
	var sim := Game.sim
	var recipe: Dictionary = sim.recipes[id]
	var price: float = sim.menu[id]
	var cost := sim.suppliers.dish_cost(recipe)
	var fair := _fair_price(id)
	var row := _row()
	var name := VBoxContainer.new()
	name.custom_minimum_size = Vector2(320, 0)
	name.add_theme_constant_override("separation", 0)
	name.add_child(_label(recipe["nombre"], 24, TEXT, false))
	var price_note := "precio normal" if absf(price - fair) < 0.6 else ("más barato de lo normal" if price < fair else "más caro de lo normal")
	name.add_child(_label("lo normal: %s € · %s" % [_euros(fair), price_note], 17, FAINT, false))
	_diet_line(name, id)
	row.add_child(name)
	row.add_child(_stepper(_euros(price) + " €", 230,
			func():
				sim.set_dish_price(id, price - 0.5)
				_show("carta"),
			func():
				sim.set_dish_price(id, price + 0.5)
				_show("carta")))
	row.add_child(_fixed_label(_euros(cost) + " €", 22, DIM, 100))
	var ratio := RecipeCosting.food_cost_ratio(cost, price)
	var margin_color := GOOD if ratio <= 0.3 else (ACCENT if ratio <= 0.4 else BAD)
	var margin := _fixed_label("%s € · %d %%" % [_euros(price - cost), roundi((1.0 - ratio) * 100.0)], 22, margin_color, 170)
	margin.tooltip_text = "Te queda un %d %% del precio" % roundi((1.0 - ratio) * 100.0)
	row.add_child(margin)
	var missing := sim.kitchen.missing_for(id)
	var status: Label
	if not missing.is_empty():
		status = _chip("Falta " + ", ".join(missing), WARN)
	elif sim.prepared.count(id) > 0:
		status = _chip("%d hecho(s)" % sim.prepared.count(id), GOOD)
	elif not sim.inventory.can_make(recipe):
		status = _chip("Sin ingredientes", WARN)
	elif sim.customers.orders.hot_snack(id) and not sim.customers.orders.available(id):
		status = _chip("Nadie cocina", WARN)
	else:
		status = _chip("Listo", GOOD)
	var holder := HBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.add_child(status)
	row.add_child(holder)
	row.add_child(_button("Quitar", "plano", func():
		sim.remove_dish(id)
		_notify("Has quitado %s de la carta." % String(recipe["nombre"]).to_lower(), MUTED)
		_show("carta"), Vector2(120, 52)))


func _confirm_bar_menu(row: HBoxContainer) -> void:
	if Game.sim.menu.is_empty() or Game.sim.customers.orders.bar_service():
		_use_bar_menu()
		return
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	var note := _label("Se retirarán las recetas que no puedes servir en la barra y sus objetivos de preparación.", 20, WARN)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(note)
	row.add_child(_button("Usar carta de bar", "primario", _use_bar_menu))
	row.add_child(_button("Cancelar", "secundario", _show.bind("carta")))


func _use_bar_menu() -> void:
	Game.sim.use_bar_menu()
	_notify("Carta de bar lista. Revisa las existencias en Pedidos." if at_bar() else "Carta de bar lista. Revisa las existencias en la despensa.")
	_show("carta")


func _new_dish_row(id: String) -> void:
	var sim := Game.sim
	var recipe: Dictionary = sim.recipes[id]
	var row := _row()
	var name := VBoxContainer.new()
	name.custom_minimum_size = Vector2(320, 0)
	name.add_theme_constant_override("separation", 0)
	name.add_child(_label(recipe["nombre"], 24, MUTED, false))
	var needs: Array = recipe.get("equipo", [])
	var equipment := "Se sirve en barra" if sim.customers.orders.direct(id) else ("Necesita " + (", ".join(needs) if not needs.is_empty() else "cocina"))
	if sim.customers.orders.hot_snack(id):
		equipment = "Fogoncillo o cocina"
	name.add_child(_label(equipment + (" · se puede adelantar" if sim.prepared.can_prepare(id) else ""), 17, FAINT, false))
	_diet_line(name, id)
	row.add_child(name)
	row.add_child(_fixed_label("se suele cobrar %s €" % _euros(_fair_price(id)), 20, DIM, 230))
	row.add_child(_fixed_label("coste %s €" % _euros(sim.suppliers.dish_cost(recipe)), 20, DIM, 170))
	var holder := HBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var missing := sim.kitchen.missing_for(id)
	if not missing.is_empty():
		holder.add_child(_chip("Te falta " + ", ".join(missing), WARN))
	row.add_child(holder)
	row.add_child(_button("Añadir", "primario", func():
		sim.add_dish(id)
		_notify("%s, a la carta por %s €. Sus ingredientes ya están en la lista de la compra." % [recipe["nombre"], _euros(sim.menu[id])])
		_show("carta"), Vector2(120, 52)))


func _fair_price(id: String) -> float:
	return roundf(float(Game.sim.recipes[id]["precio_sugerido"]) * Game.sim.price_level * 2.0) / 2.0


# --- Horario ------------------------------------------------------------------

func _planner_module() -> void:
	var sim := Game.sim
	var today := Calendar.weekday(sim.day())
	_card("Esta semana", "", "calendar")
	_line("Abres %d día(s), %d horas en total. Hoy: %s." % [sim.schedule.open_days(), sim.schedule.weekly_hours(),
			sim.schedule.describe(today).to_lower()], 24, TEXT)
	_line("Un día cerrado no trae clientes, pero sigues pagando alquiler o tasas, suministros y sueldos.", 20, DIM)
	if sim.staff.is_empty():
		_line("Ahora lo haces todo tú: cuantas más horas abras, más te cansarás.", 20, ACCENT)
	var over := 0
	for wd in 7:
		var d := sim.schedule.day(wd)
		if d["abierto"] and int(d["hasta"]) > sim.legal_last_entry:
			over += 1
	if over > 0:
		_line("%d día(s) pasan de la hora que permite la licencia (las %02d:00): si viene un inspector, multa." % [over, sim.legal_last_entry % 24], 20, WARN)

	_card("Día a día", "Toca el interruptor para abrir o cerrar un día. «Abre» es la hora de apertura y «Hasta», la última hora a la que entra gente.", "clock")
	var normal := 0.0
	for h in sim.demand.groups_per_hour:
		normal += sim.demand.groups_per_hour[h]
	var head := _row()
	for col in [["Día", 250], ["Abre", 230], ["Hasta", 230], ["Gente esperada", 0]]:
		head.add_child(_fixed_label(col[0], 18, FAINT, col[1]))
	for wd in 7:
		_planner_row(wd, wd == today, normal)

	_card("Horarios rápidos", "Se aplican a todos los días que abres.", "bolt")
	var presets := _row()
	for p in [["Mediodía · 13 a 16", 13, 16], ["Comidas y cenas · 13 a 23", 13, 23], ["Todo el día · 10 a 23", 10, 23]]:
		presets.add_child(_button(p[0], "secundario", _apply_preset.bind(p[1], p[2], p[0]), Vector2(0, 56), 20))
	var copy := _row()
	copy.add_child(_button("Copiar el horario de hoy a toda la semana", "plano", func():
		sim.schedule.copy_to_all(today)
		_refresh_today()
		_notify("Toda la semana tiene ahora el horario de hoy.")
		_show("planificador"), Vector2(0, 52), 20))


func _apply_preset(from_hour: int, last_entry: int, text: String) -> void:
	var sim := Game.sim
	for wd in 7:
		if sim.schedule.is_open(wd):
			sim.schedule.set_day(wd, true, from_hour, last_entry)
	_refresh_today()
	_notify("Horario «%s» puesto en todos los días que abres." % text.get_slice(" · ", 0).to_lower())
	_show("planificador")


func _refresh_today() -> void:
	var sim := Game.sim
	var today := Calendar.weekday(sim.day())
	var d := sim.schedule.day(today)
	sim.set_schedule_day(today, d["abierto"], int(d["desde"]), int(d["hasta"]))


func _planner_row(wd: int, is_today: bool, normal: float) -> void:
	var sim := Game.sim
	var d := sim.schedule.day(wd)
	var open: bool = d["abierto"]
	var row := _row()
	var name := CheckButton.new()
	name.text = Calendar.WEEKDAYS[wd].capitalize() + (" · hoy" if is_today else "")
	name.button_pressed = open
	name.focus_mode = Control.FOCUS_NONE
	name.custom_minimum_size = Vector2(250, 56)
	name.add_theme_font_size_override("font_size", 24)
	name.add_theme_color_override("font_color", TEXT if open else FAINT)
	name.toggled.connect(func(_on: bool):
		sim.schedule.toggle(wd)
		_refresh_today()
		_show("planificador"))
	row.add_child(name)
	for kind in ["open", "close"]:
		var value := int(d["desde"]) if kind == "open" else int(d["hasta"])
		row.add_child(_stepper("%02d:00" % (value % 24 if value < 24 else 0), 230,
				_shift.bind(wd, kind, -1), _shift.bind(wd, kind, 1), open))
	var index := sim.day() + posmod(wd - Calendar.weekday(sim.day()), 7)
	var expected := sim.expected_day_flow(index) / maxf(normal, 0.001)
	row.add_child(_bar(expected if open else 0.0, 1.6, UiStyle.BLUE, 120))
	var over: bool = open and int(d["hasta"]) > sim.legal_last_entry
	var word := "Cerrado" if not open else _demand_word(expected)
	row.add_child(_fixed_label(word + (" · pasa de la licencia" if over else ""), 20, WARN if over else (FAINT if not open else MUTED), 0))


func _shift(wd: int, kind: String, delta: int) -> void:
	var sim := Game.sim
	if kind == "open":
		sim.schedule.shift_open(wd, delta)
	else:
		sim.schedule.shift_close(wd, delta)
	_refresh_today()
	_show("planificador")


# --- Personal -----------------------------------------------------------------

func _staff_module() -> void:
	var sim := Game.sim
	var total := sim.layout.cook_stations.size() + sim.layout.waiter_homes.size()
	_card("Tu equipo · %d de %d puestos" % [sim.staff.size(), total], "Elige a qué se dedica cada uno: la aptitud (0-100) sale de sus características.", "people")
	if sim.staff.is_empty():
		_line("Aún no tienes a nadie: cocinas, atiendes, limpias y pides tú. Contrata a alguien de abajo para quitarte trabajo.", 22, ACCENT)
	for s in sim.staff:
		_staff_row(s)
	_card("Buscan trabajo hoy", "Cada día vienen candidatos nuevos.", "user_plus")
	if sim.candidates.is_empty():
		_line("Hoy no hay nadie. Mañana habrá candidatos nuevos.", 22, DIM)
	for i in sim.candidates.size():
		_candidate_row(i)


func _staff_row(s: StaffMember) -> void:
	var sim := Game.sim
	var row := _sub_panel().get_child(0) as HBoxContainer
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	row.add_child(info)
	info.add_child(_label("%s · %s" % [s.nombre, s.rol_name()], 26, TEXT))
	info.add_child(_label("Velocidad %d · Trato %d · Habilidad %d · Sueldo %d €/día" % [s.velocidad, s.trato, s.habilidad, int(s.salario_dia)], 20, DIM))
	info.add_child(_label("Ánimo: %s (%d)" % [s.moral_word(), roundi(s.moral)], 20, GOOD if s.moral >= 60.0 else (WARN if s.moral >= 40.0 else BAD)))
	var picker := OptionButton.new()
	picker.focus_mode = Control.FOCUS_NONE
	picker.custom_minimum_size = Vector2(380, 60)
	picker.add_theme_font_size_override("font_size", 22)
	var selected := 0
	var i := 0
	for rol in StaffMember.ROLES:
		picker.add_item("%s · aptitud %d" % [StaffMember.ROLES[rol][0], roundi(s.aptitude(rol))], i)
		picker.set_item_metadata(i, rol)
		if rol == s.rol:
			selected = i
		i += 1
	picker.select(selected)
	picker.item_selected.connect(func(index: int):
		var problem := sim.set_role(s, picker.get_item_metadata(index))
		if problem != "":
			_notify(problem, WARN)
		else:
			_notify("%s ahora está en %s." % [s.nombre, s.rol_name().to_lower()])
		_show("personal"))
	row.add_child(picker)
	var fire := _button("Despedir", "plano", Callable(), Vector2(170, 60))
	fire.pressed.connect(func():
		if fire.text == "Despedir":
			fire.text = "¿Seguro?"
			_style_button(fire, "peligro")
			return
		var problem := sim.fire(s)
		_notify(problem if problem != "" else "Has despedido a %s." % s.nombre, WARN if problem != "" else MUTED)
		_show("personal"))
	row.add_child(fire)


func _candidate_row(index: int) -> void:
	var sim := Game.sim
	var c: Dictionary = sim.candidates[index]
	var row := _sub_panel().get_child(0) as HBoxContainer
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	row.add_child(info)
	var best := "sala"
	var probe := StaffMember.new({ "nombre": c["nombre"], "puesto": StaffMember.ROLE_WAITER, "velocidad": c["velocidad"], "trato": c["trato"],
			"habilidad": c["habilidad"], "salario_dia": c["salario_dia"] }, 0, Vector2i.ZERO)
	for rol in StaffMember.ROLES:
		if probe.aptitude(rol) > probe.aptitude(best):
			best = rol
	info.add_child(_label("%s · le iría bien en %s" % [c["nombre"], StaffMember.ROLES[best][0].to_lower()], 26, TEXT))
	info.add_child(_label("Velocidad %d · Trato %d · Habilidad %d · Sueldo %d €/día" % [c["velocidad"], c["trato"], c["habilidad"], int(c["salario_dia"])], 20, DIM))
	var character := StaffLife.candidate_traits_text(c.get("rasgos", []), sim.staff_traits)
	if character != "":
		info.add_child(_label("Carácter: " + character, 18, DIM))
	var problem := sim.hire_problem(index)
	if problem != "":
		info.add_child(_label(problem, 18, WARN))
	var hire := _button("Contratar", "primario", func():
		var result := sim.hire(index)
		_notify(result if result != "" else "%s se incorpora al equipo." % c["nombre"], WARN if result != "" else GOOD)
		_show("personal"), Vector2(190, 60))
	hire.disabled = problem != ""
	row.add_child(hire)


# --- Barrio -------------------------------------------------------------------

func _district_module() -> void:
	var sim := Game.sim
	if sim.barrio.is_empty():
		_card()
		_line("Esta partida no tiene barrio.", 22, DIM)
		return
	var rules := sim.rules
	var mix := sim.clientele_mix()  # También pone al día el reparto frente a los rivales.
	_card("Licencia y vecinos", "", "receipt")
	_line("Hoy: %s. Los días y las horas se cambian en el Planificador." % sim.schedule.describe(Calendar.weekday(sim.day())).to_lower(), 22, MUTED)
	_line(String(rules.get("texto", "")), 22, MUTED)
	if sim.open_today and sim.last_entry_hour > sim.legal_last_entry:
		_line("Hoy abres más tarde de lo que permite la licencia: si pasa un inspector, te multará.", 22, WARN)
	_line("Silencio desde las %02d:00: el ruido de los clientes a partir de esa hora puede acabar en quejas. Multas de %d €." % [sim.silence_hour() % 24, int(rules.get("multa", 0))], 22, MUTED)
	if sim.noise_strikes > 0:
		_line("Quejas recientes por ruido: %d" % sim.noise_strikes, 22, WARN)
	var problems := sim.inspection_problems()
	if not problems.is_empty():
		_line("Si hoy viniera un inspector vería: %s." % ", ".join(problems).to_lower(), 22, WARN)
	else:
		_line("Si hoy viniera un inspector, no encontraría nada.", 22, GOOD)

	_card("Competencia", "", "trophy")
	for r in sim.competition.rivals:
		var row := _row()
		row.add_child(_fixed_label(r["nombre"], 22, TEXT, 330))
		row.add_child(_fixed_label(r["tipo"], 20, DIM, 260))
		row.add_child(_fixed_label("precios " + _price_word(float(r["precio"])), 20, DIM, 200))
		row.add_child(_fixed_label(("%.1f / 5" % float(r["nota"])).replace(".", ","), 22, ACCENT, 0))
	_line("Tú: %.1f / 5 y precios %s. Te eligen un %d %% de los vecinos que salen a comer." % [
			sim.average_stars(), _price_word(sim.menu_price_ratio()), roundi(float(sim.market["vecinos"]["share"]) * 100.0)], 22, MUTED)

	_card("Clientela", "", "people")
	var place := "Local en %s" % sim.property_local.get("calle", "").to_lower() if not sim.property_local.is_empty() else "Tu local"
	_line("%s · visibilidad %d %% · %s." % [place, roundi(sim.visibility * 100.0), sim.barrio.get("transporte", {}).get("texto", "")], 22, MUTED)
	_line("Más o menos %d de cada 10 clientes vienen de fuera del barrio: no repiten, pero su opinión cuenta para la reputación." % roundi(float(mix["parte_de_paso"]) * 10.0), 22, MUTED)

	_card("Próximos días", "", "calendar")
	var normal := 0.0
	for h in sim.demand.groups_per_hour:
		normal += sim.demand.groups_per_hour[h]
	for i in 7:
		var d := sim.day() + i
		var row := _row()
		row.add_child(_fixed_label(Calendar.short_text(d) + (" · hoy" if i == 0 else ""), 22, TEXT, 230))
		var value := sim.expected_day_flow(d) / maxf(normal, 0.001)
		row.add_child(_bar(value, 1.6, UiStyle.BLUE, 300))
		row.add_child(_fixed_label("Cerrado" if not sim.schedule.is_open(Calendar.weekday(d)) else _demand_word(value), 22, MUTED, 0))


static func _price_word(ratio: float) -> String:
	if ratio < 0.85:
		return "bajos"
	if ratio > 1.15:
		return "altos"
	return "normales"


static func _demand_word(ratio: float) -> String:
	if ratio < 0.5:
		return "Muy flojo"
	if ratio < 0.85:
		return "Flojo"
	if ratio < 1.15:
		return "Normal"
	return "Fuerte" if ratio < 1.4 else "Muy fuerte"


# --- Finanzas -----------------------------------------------------------------

func _finances_module() -> void:
	var sim := Game.sim
	var f := sim.finances
	_card("Hoy, hasta ahora", "", "coins")
	var columns := _row(40)
	for side in [[f.income, "Entra", GOOD], [f.expenses, "Sale", BAD]]:
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(box)
		var entries: Dictionary = side[0]
		box.add_child(_label("%s: %s €" % [side[1], _euros(f.total(entries))], 24, side[2], false))
		if entries.is_empty():
			box.add_child(_label("nada todavía", 20, FAINT, false))
		for k in entries:
			var line := HBoxContainer.new()
			line.add_child(_fixed_label(DayReport.CATEGORY_NAMES.get(k, String(k).capitalize()), 20, MUTED, 300))
			line.add_child(_fixed_label(_euros(entries[k]) + " €", 20, MUTED, 0))
			box.add_child(line)
	var balance := f.total(f.income) - f.total(f.expenses)
	_line("Balance del día: %s%s €" % ["+" if balance >= 0.0 else "", _euros(balance)], 26, GOOD if balance >= 0.0 else BAD)

	_card("Gastos fijos de cada día", "Se pagan al cerrar el día, abras o no.", "receipt")
	var fixed := 0.0
	for k in sim.fixed_costs:
		fixed += float(sim.fixed_costs[k])
		var row := _row()
		row.add_child(_fixed_label(DayReport.CATEGORY_NAMES.get(k, String(k).capitalize()), 22, MUTED, 330))
		row.add_child(_fixed_label(_euros(float(sim.fixed_costs[k])) + " €", 22, MUTED, 0))
	var wages := 0.0
	for s in sim.staff:
		wages += s.salario_dia
	var wages_row := _row()
	wages_row.add_child(_fixed_label("Sueldos" if sim.staff.is_empty() else "Sueldos (%d)" % sim.staff.size(), 22, MUTED, 330))
	wages_row.add_child(_fixed_label(_euros(wages) + " €", 22, MUTED, 0))
	_line("Total: %s € al día, sin contar la comida que compras." % _euros(fixed + wages), 22, TEXT)

	_card("Últimos días", "", "chart")
	if sim.history.is_empty():
		_line("Aún no se ha cerrado ningún día. Aquí verás cómo va cada uno.", 22, DIM)
		return
	var head := _row()
	for col in [["Día", 230], ["Entra", 150], ["Sale", 150], ["Beneficio", 170], ["Clientes", 130], ["Reputación", 0]]:
		head.add_child(_fixed_label(col[0], 18, FAINT, col[1]))
	var shown := sim.history.slice(maxi(0, sim.history.size() - 10))
	shown.reverse()
	for h in shown:
		var row := _row()
		row.add_child(_fixed_label(Calendar.short_text(int(h["dia"]) - 1), 22, TEXT, 230))
		row.add_child(_fixed_label(_euros(h["ingresos"]) + " €", 22, MUTED, 150))
		row.add_child(_fixed_label(_euros(h["gastos"]) + " €", 22, MUTED, 150))
		var profit := float(h["beneficio"])
		row.add_child(_fixed_label(("+" if profit >= 0.0 else "") + _euros(profit) + " €", 22, GOOD if profit >= 0.0 else BAD, 170))
		row.add_child(_fixed_label(str(h["clientes"]), 22, MUTED, 130))
		row.add_child(_fixed_label(("%.1f / 5" % float(h["reputacion"])).replace(".", ","), 22, ACCENT, 0))


# --- Piezas de la interfaz ----------------------------------------------------------

func _box(color: Color, radius: int, padding: int) -> StyleBoxFlat:
	return UiStyle.box(color, radius, padding)


var _card_header: HBoxContainer


## Abre una tarjeta (con icono, título y nota opcionales): las líneas siguientes van
## dentro. `parent`: dónde ponerla (por defecto, el contenido).
func _card(title: String = "", note: String = "", icon_name: String = "", parent: Container = null) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.box(CARD, 22, 22))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	(parent if parent != null else _content).add_child(panel)
	_target = box
	_card_header = null
	if title != "":
		_card_header = HBoxContainer.new()
		_card_header.add_theme_constant_override("separation", 12)
		box.add_child(_card_header)
		if icon_name != "":
			_card_header.add_child(UiStyle.icon_rect(icon_name, TEXT, 32))
		var heading := VBoxContainer.new()
		heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.add_theme_constant_override("separation", -2)
		_card_header.add_child(heading)
		heading.add_child(UiStyle.label(title, 27, TEXT, 900))
		if note != "":
			heading.add_child(_label(note, 19, DIM))
	elif note != "":
		box.add_child(_label(note, 19, DIM))
	return box


## Botón a la derecha del título de la última tarjeta.
func _card_action(text: String, icon_name: String, action: Callable) -> void:
	if _card_header == null:
		return
	var b := UiStyle.button(text, "oscuro", action, Vector2(0, 52), 20, icon_name)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_card_header.add_child(b)


## Fila con fondo dentro de la tarjeta (para personas y tareas).
func _sub_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.box(CARD_HI, 16, 16))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	_target.add_child(panel)
	return panel


func _row(separation: int = 12) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", separation)
	_target.add_child(row)
	return row


func _line(text: String, font_size: int = 24, color: Color = TEXT) -> void:
	_target.add_child(_label(text, font_size, color))


func _label(text: String, font_size: int, color: Color, wrap: bool = true) -> Label:
	var label := UiStyle.label(text, font_size, color, 800 if font_size >= 26 else 700, wrap)
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP if wrap else VERTICAL_ALIGNMENT_CENTER
	return label


## Texto de una sola línea con ancho fijo (para filas de varias columnas).
func _fixed_label(text: String, font_size: int, color: Color, width: float) -> Label:
	var label := _label(text, font_size, color, false)
	label.custom_minimum_size = Vector2(width, 0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


## Etiqueta de color (estado de un plato, nivel de un aviso...).
func _chip(text: String, color: Color) -> Label:
	var chip := UiStyle.label(text, 18, color, 800)
	chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := UiStyle.box(Color(color, 0.16), 12, 12)
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	chip.add_theme_stylebox_override("normal", style)
	return chip


## Botón con estilo: primario (amarillo), secundario, plano o peligro.
func _button(text: String, kind: String, action: Callable, min_size: Vector2 = Vector2(0, 52), font_size: int = 22) -> Button:
	var b := UiStyle.button(text, "", action, min_size, font_size)
	_style_button(b, kind)
	return b


func _style_button(b: Button, kind: String) -> void:
	UiStyle.style_button(b, { "primario": "azul", "secundario": "claro", "plano": "oscuro_plano", "peligro": "rojo" }.get(kind, "oscuro"))


## Valor con − y + a los lados.
func _stepper(text: String, width: float, on_minus: Callable, on_plus: Callable, enabled: bool = true) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.custom_minimum_size = Vector2(width, 0)
	box.add_theme_constant_override("separation", 6)
	var minus := _button("−", "plano", on_minus, Vector2(52, 52), 26)
	minus.disabled = not enabled
	box.add_child(minus)
	var value := _fixed_label(text, 22, TEXT if enabled else FAINT, width - 128.0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(value)
	var plus := _button("+", "plano", on_plus, Vector2(52, 52), 26)
	plus.disabled = not enabled
	box.add_child(plus)
	return box


func _bar(value: float, max_value: float, color: Color, width: float) -> ProgressBar:
	return UiStyle.bar(value, max_value, color, width, 16, Color("dce8f8"))


static func _euros(value: float) -> String:
	return ("%.2f" % value).replace(".", ",")


static func _amount(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(roundi(value))
	# Una ración de frutos secos pesa 0,04 kg.
	return ("%.2f" % value).trim_suffix("0").replace(".", ",")
