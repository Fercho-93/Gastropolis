class_name ServiceReviewPanel
extends ColorRect
## La obra está en pausa. Cada atajo abre el catálogo o señala el camino en el plano.

signal selected(tab: String)

const TABS := { "mesas": "Mesas", "equipo": "Equipo", "habitaciones": "Habitaciones",
		"cocina": "Cocina", "tabiques": "Muros", "recorrido": "Ver recorrido",
		"ruido": "Ver ruido", "temperatura": "Ver clima" }

var report: ServiceReview


func setup(sim: RestaurantSim, can_edit: bool) -> void:
	report = ServiceReview.new(sim)
	color = Color(UiStyle.NAVY, 0.53)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	panel.custom_minimum_size = Vector2(1140, 0)
	panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PAPER, 34, 30, true))
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	panel.add_child(body)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	body.add_child(top)
	top.add_child(UiStyle.icon_badge("cloche", UiStyle.BLUE_SOFT, UiStyle.BLUE_DARK, 64))
	var title := UiStyle.label("Antes de abrir", 38, UiStyle.NAVY, 900)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	if report.required > 0:
		top.add_child(UiStyle.chip("Falta completar el montaje", UiStyle.RED, "warning", 21, Color("ffefec")))
	else:
		top.add_child(UiStyle.chip("Montaje completo", Color("277243"), "check", 21, UiStyle.GREEN_SOFT))
	top.add_child(UiStyle.button("", "claro", selected.emit.bind(""), Vector2(64, 64), 28, "close"))
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 12)
	body.add_child(stats)
	_stat(stats, "table", "En mesas", str(report.table_seats))
	_stat(stats, "glass", "En barra", str(report.counter_seats))
	_stat(stats, "people", "Grupo máximo", str(report.largest))
	_stat(stats, "fork_knife", "Carta disponible", "%d de %d" % [report.available, report.menu_size])
	if not can_edit:
		body.add_child(UiStyle.label("Se revisa lo ya colocado. Confirma o cancela la edición para usar los atajos.", 22, UiStyle.INK))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = clampf(report.rows.size() * 120.0, 110.0, 560.0)
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for i in report.rows.size():
		_row(list, report.rows[i], i < report.required, can_edit)
	if report.rows.is_empty():
		_row(list, { "titulo": "Todo preparado", "detalle": "Comprueba el horario de apertura en el Planificador.", "tab": "" }, false, false)


func _stat(parent: Control, icon: String, caption: String, value: String) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.SOFT, 20, 15))
	parent.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	row.add_child(UiStyle.icon_badge(icon, Color.WHITE, UiStyle.BLUE_DARK, 54))
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 0)
	row.add_child(lines)
	lines.add_child(UiStyle.label(value, 31, UiStyle.NAVY, 900))
	lines.add_child(UiStyle.label(caption, 20, UiStyle.INK, 700))


func _row(parent: Control, entry: Dictionary, required: bool, can_edit: bool) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.box(Color("fff4ee") if required else UiStyle.CREAM, 18, 14))
	parent.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)
	row.add_child(UiStyle.icon_badge("warning" if required else "info", Color.WHITE, UiStyle.RED if required else UiStyle.BLUE_DARK, 48))
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lines)
	lines.add_child(UiStyle.label(entry.titulo, 24, UiStyle.NAVY, 900))
	lines.add_child(UiStyle.label(entry.detalle, 21, UiStyle.INK, 700, true))
	if can_edit and entry.tab != "":
		var button := UiStyle.button(TABS[entry.tab], "azul", selected.emit.bind(entry.tab), Vector2(186, 60), 21, "chevron_right")
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(button)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		selected.emit("")
