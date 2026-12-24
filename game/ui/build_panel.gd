class_name BuildPanel
extends Control
## Interfaz del modo construcción: abajo, el catálogo por pestañas (tarjetas con una
## miniatura 3D, el precio y lo que aporta cada mueble), separado en Decorar y Construir;
## encima, una barra con lo que pasa y el motivo si algo no se puede. Junto al mueble
## levantado (o al plano dibujado) flotan sus botones: girar, aspa roja y tic verde. Al
## ampliar, unas flechas azules en las paredes del local se arrastran para hacerlo crecer.

signal done

const DECOR_TABS := [["mesas", "Mesas", "table"], ["plantas", "Plantas", "leaf"], ["decoracion", "Decoración", "gem"],
		["luces", "Luces", "lamp"], ["servicio", "Servicio", "bell"], ["cocina", "Cocina", "chef"], ["equipo", "Equipo", "rooms"], ["suelos", "Suelos", "floor"], ["paredes", "Paredes", "roller"],
		["ventanas", "Ventanas", "window"], ["puertas", "Puertas", "door"], ["cuadros", "Cuadros", "frame"]]
const BUILD_TABS := [["habitaciones", "Habitaciones", "rooms"], ["salas", "Sala y terrazas", "sun"], ["tabiques", "Muros", "grid"],
		["fachada", "Fachada", "home"], ["ampliar", "Ampliar local", "building"]]
const TABS := DECOR_TABS + BUILD_TABS
const PAPER := UiStyle.PAPER
const INK := UiStyle.NAVY
const GREEN := UiStyle.GREEN
const GOLD := UiStyle.YELLOW
const RED := UiStyle.RED
const BLUE := UiStyle.BLUE
const SURFACES := {"edificio": Color("297fc1"), "patio": Color("27875c")}
## Fondo de la hoja (crema muy claro: las tarjetas blancas resaltan encima).
const SHEET := Color("f7f5f0")
## Fondo de la miniatura de cada tarjeta.
const THUMB_BG := Color("f3eee5")

var build: BuildMode
var _tab := "mesas"
var _tab_buttons := {}
var _cards: HBoxContainer
var _card_buttons := {}
var _walls_free := false
var _bottom: PanelContainer
var _actions: PanelContainer
var _message: Label
var _buttons: HBoxContainer
var _free_toggle: CheckButton
var _finish: Button
var _plan_toggle: Button
var _last_frame_size := 0.0
var _last_frame_target := Vector3.ZERO
var _last_grid := Rect2()
var _header: PanelContainer
var _review: ServiceReviewPanel
var _route: Array[Vector2i] = []
var _section_buttons := {}
const GAMAS := { "B": "Básica", "E": "Estándar", "P": "Premium" }
const GAMA_COLORS := { "B": Color("8e9aab"), "E": Color("2f7fd6"), "P": Color("c9a15a") }
## Botones que flotan junto al mueble o al plano, y las flechas para ampliar el local.
var _float: BoxContainer
var _handles := {}
## Catálogo plegado: solo quedan las pestañas, para ver más local.
var _collapsed := false
var _scroll: ScrollContainer
var _strip: Control
var _swipe: SwipeScroll
## Flechas de la tira de tarjetas: -1 izquierda, 1 derecha.
var _arrows := {}
var _handle_icon: TextureRect
var _ambience_toggle: Button
## Tamaños de habitación (Libre, 2×2... 6×6): en la hoja de abajo, junto a las pestañas de
## Construir, y no flotando sobre el local, donde tapaban la habitación que se pone.
var _size_row: HBoxContainer
## Para encuadrar el local al entrar en el modo (y no cada vez que cambia algo).
var _was_visible := false
var _framed_room := 0
## Altura de la barra de confirmación, bajo la cabecera.
const FLOAT_TOP := 200.0
## Alto del catálogo desplegado y plegado (lo que tapa de la pantalla).
const SHEET_OPEN := 356.0
const SHEET_FOLDED := 160.0


## Habitaciones con algo mal puesto la última vez que se pintó su pestaña.
var _wrong_rooms := 0


func setup(build_mode: BuildMode) -> void:
	build = build_mode
	build.changed.connect(_refresh)
	_build_ui()
	_show_tab(_tab)
	_refresh()


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_build_header()

	# Hoja blanca de abajo: asa, pestañas con icono y el catálogo.
	_bottom = PanelContainer.new()
	_bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom.offset_top = -SHEET_OPEN
	var sheet := UiStyle.box(SHEET, 0, 26, true, UiStyle.LINE, 2)
	sheet.corner_radius_top_left = 40
	sheet.corner_radius_top_right = 40
	sheet.border_width_bottom = 0
	sheet.content_margin_top = 12
	sheet.content_margin_bottom = 16
	sheet.shadow_size = 24
	sheet.shadow_offset = Vector2(0, -2)
	_bottom.add_theme_stylebox_override("panel", sheet)
	add_child(_bottom)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_bottom.add_child(column)
	# El asa pliega y despliega el catálogo (un toque), como la hoja de abajo de los
	# juegos de móvil: así se ve el local entero mientras se coloca.
	var handle_row := Button.new()
	handle_row.flat = true
	handle_row.focus_mode = Control.FOCUS_NONE
	handle_row.custom_minimum_size = Vector2(0, 22)
	handle_row.pressed.connect(_toggle_catalog)
	column.add_child(handle_row)
	var handle_box := HBoxContainer.new()
	handle_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	handle_box.alignment = BoxContainer.ALIGNMENT_CENTER
	handle_box.add_theme_constant_override("separation", 10)
	handle_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	handle_row.add_child(handle_box)
	var handle := Panel.new()
	handle.custom_minimum_size = Vector2(90, 8)
	handle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	handle.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.LINE, 4, 0))
	handle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	handle_box.add_child(handle)
	_handle_icon = UiStyle.icon_rect("chevron_down", UiStyle.FAINT, 22)
	handle_box.add_child(_handle_icon)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 7)
	column.add_child(header)
	# Decorar / Construir: un selector de dos posiciones dentro de una pista gris.
	var track := PanelContainer.new()
	track.add_theme_stylebox_override("panel", UiStyle.box(Color("e9e6df"), 32, 5))
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sections := HBoxContainer.new()
	sections.add_theme_constant_override("separation", 4)
	track.add_child(sections)
	for sec in [["decorar", "Decorar", "palette"], ["construir", "Construir", "hammer"]]:
		var sb := Button.new()
		sb.text = sec[1]
		sb.icon = UiStyle.icon(sec[2])
		sb.add_theme_constant_override("icon_max_width", 26)
		sb.add_theme_constant_override("h_separation", 8)
		sb.custom_minimum_size = Vector2(158, 62)
		sb.add_theme_font_size_override("font_size", 21)
		UiStyle.style_tab(sb, UiStyle.NAVY, Color.WHITE, Color(0, 0, 0, 0), UiStyle.INK)
		var on := UiStyle.box(UiStyle.NAVY, 27, 16, true)
		on.shadow_color = Color(UiStyle.NAVY, 0.3)
		on.shadow_size = 6
		on.shadow_offset = Vector2(0, 2)
		sb.add_theme_stylebox_override("pressed", on)
		sb.add_theme_stylebox_override("hover_pressed", on)
		sb.add_theme_stylebox_override("hover", UiStyle.box(Color(1, 1, 1, 0.6), 27, 16))
		sb.add_theme_stylebox_override("normal", UiStyle.box(Color(0, 0, 0, 0), 27, 16))
		sb.pressed.connect(_show_section.bind(sec[0]))
		sections.add_child(sb)
		_section_buttons[sec[0]] = sb
	header.add_child(track)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(8, 0)
	header.add_child(gap)
	for t in TABS:
		var b := Button.new()
		b.text = t[1]
		b.icon = UiStyle.icon(t[2])
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_constant_override("icon_max_width", 30)
		b.add_theme_constant_override("h_separation", 2)
		b.custom_minimum_size = Vector2(94, 84)
		b.add_theme_font_size_override("font_size", 16)
		UiStyle.style_tab(b, BLUE, Color.WHITE, Color(0, 0, 0, 0), INK)
		var tab_on := UiStyle.box(BLUE, 22, 8, true)
		tab_on.shadow_color = Color(BLUE, 0.35)
		tab_on.shadow_size = 8
		tab_on.shadow_offset = Vector2(0, 3)
		b.add_theme_stylebox_override("pressed", tab_on)
		b.add_theme_stylebox_override("hover_pressed", tab_on)
		b.add_theme_stylebox_override("normal", UiStyle.box(Color(0, 0, 0, 0), 22, 8))
		b.add_theme_stylebox_override("hover", UiStyle.box(Color("ebe7df"), 22, 8))
		b.pressed.connect(_show_tab.bind(t[0]))
		header.add_child(b)
		_tab_buttons[t[0]] = b
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_size_row = HBoxContainer.new()
	_size_row.add_theme_constant_override("separation", 8)
	_size_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_size_row.visible = false
	header.add_child(_size_row)
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(12, 0)
	header.add_child(gap2)
	_finish = UiStyle.button("Listo", "verde", _finish_pressed, Vector2(160, 76), 28, "check")
	_finish.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_finish)

	# Las tarjetas: una tira que se desliza con el dedo, con flechas a los lados cuando hay
	# más tarjetas que no se ven.
	_strip = Control.new()
	_strip.custom_minimum_size = Vector2(0, 184)
	column.add_child(_strip)
	_scroll = ScrollContainer.new()
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Sin barra de desplazamiento (tapaba el pie de las tarjetas): se desliza con el dedo y
	# hay flechas a los lados.
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_strip.add_child(_scroll)
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 14)
	_scroll.add_child(_cards)
	_swipe = SwipeScroll.new(_scroll)
	add_child(_swipe)
	for dir in [-1, 1]:
		var arrow := Button.new()
		arrow.icon = UiStyle.icon("chevron_left" if dir < 0 else "chevron_right")
		arrow.expand_icon = true
		arrow.focus_mode = Control.FOCUS_NONE
		arrow.custom_minimum_size = Vector2(64, 64)
		arrow.add_theme_color_override("icon_normal_color", INK)
		arrow.add_theme_color_override("icon_pressed_color", INK)
		arrow.add_theme_color_override("icon_hover_color", INK)
		arrow.add_theme_constant_override("icon_max_width", 34)
		for state in ["normal", "hover", "pressed"]:
			arrow.add_theme_stylebox_override(state, UiStyle.box(Color(1, 1, 1, 0.94), 32, 0, true))
		arrow.set_anchors_preset(Control.PRESET_CENTER_LEFT if dir < 0 else Control.PRESET_CENTER_RIGHT)
		arrow.offset_top = -40
		arrow.offset_bottom = 24
		arrow.offset_left = 4 if dir < 0 else -68
		arrow.offset_right = 68 if dir < 0 else -4
		arrow.pressed.connect(_page_cards.bind(dir))
		arrow.visible = false
		_strip.add_child(arrow)
		_arrows[dir] = arrow
	_scroll.get_h_scroll_bar().value_changed.connect(func(_v: float): _update_arrows())
	_scroll.get_h_scroll_bar().changed.connect(_update_arrows)

	_actions = PanelContainer.new()
	_actions.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_actions.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_actions.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_actions.offset_bottom = -400
	var bar := UiStyle.box(Color(1, 1, 1, 0.97), 30, 20, true, UiStyle.LINE, 2)
	bar.content_margin_top = 10
	bar.content_margin_bottom = 10
	_actions.add_theme_stylebox_override("panel", bar)
	add_child(_actions)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_actions.add_child(row)
	_message = UiStyle.label("", 25, INK, 800, true)
	_message.custom_minimum_size = Vector2(0, 66)
	row.add_child(_message)
	_buttons = HBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 10)
	row.add_child(_buttons)

	for axis in ["x", "y", "este", "oeste", "norte", "sur"]:
		var h := WallHandle.new()
		h.axis = axis
		if axis not in ["x", "y"]:
			h.custom_minimum_size = Vector2(70, 70)
			h.size = h.custom_minimum_size
		h.visible = false
		add_child(h)
		_handles[axis] = h
	_float = BoxContainer.new()
	_float.add_theme_constant_override("separation", 14)
	_float.visible = false
	add_child(_float)


## Botón redondo de los que flotan junto al mueble.
func _round(icon_name: String, bg: Color, fg: Color, action: Callable, size: float = 92.0) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.icon = UiStyle.icon(icon_name)
	b.expand_icon = false
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", int(size * 0.46))
	b.custom_minimum_size = Vector2(size, size)
	for state in ["normal", "focus", "hover", "pressed", "disabled"]:
		var style := UiStyle.box(bg, int(size / 2.0), 0, true, Color.WHITE, 5)
		style.shadow_color = Color(0.05, 0.12, 0.3, 0.3)
		style.shadow_size = 10
		style.shadow_offset = Vector2(0, 4)
		if state == "pressed":
			style.bg_color = bg.darkened(0.12)
		elif state == "disabled":
			style.bg_color = bg.lerp(Color("c9d3e0"), 0.7)
		b.add_theme_stylebox_override(state, style)
	for key in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(key, fg)
	b.add_theme_color_override("icon_disabled_color", Color(fg, 0.7))
	# La acción reconstruye la fila y retira el botón. Godot aún lo necesita
	# para terminar de propagar la suelta del dedo en la interfaz.
	b.pressed.connect(action, CONNECT_DEFERRED)
	_float.add_child(b)
	return b


## Pone los botones flotantes y las flechas de las paredes en su sitio de la pantalla.
func _exit_tree() -> void:
	RoomFinishes.show_facade = false


func _process(delta: float) -> void:
	RoomFinishes.show_facade = build != null and build.active and is_visible_in_tree() and _tab == "fachada"
	if build == null or not build.active:
		return
	if build.camera.plan_view:
		var grid := _grid_rect()
		if grid != _last_grid:
			_last_grid = grid
			queue_redraw()
	# Mientras se arrastra un mueble o se dibuja, el catálogo se vuelve casi transparente
	# para ver qué hay debajo del dedo (como en los Sims al llevar un objeto).
	var busy := build.carrying or build.dragging
	var alpha := 0.3 if busy else 1.0
	_bottom.modulate.a = move_toward(_bottom.modulate.a, alpha, delta * 5.0)
	_header.modulate.a = _bottom.modulate.a
	_actions.modulate.a = _bottom.modulate.a
	var view := get_viewport().get_visible_rect().size
	if _float.visible:
		var p := build.camera.unproject_position(build.focus_point())
		# En plano caben en el margen lateral de 136 px. Una fila horizontal
		# tapaba las últimas casillas de la despensa en las pantallas cuadradas.
		# En pantallas bajas hay más margen a los lados, pero menos altura
		# antes del selector de paredes que ocupa el centro de la derecha.
		_float.vertical = build.camera.plan_view and view.y >= 1280.0
		_float.reset_size()
		var size := _float.get_combined_minimum_size()
		var margin := 20 if _float.vertical else 42
		var left := p.x > view.x - size.x - margin - 72 and p.y < FLOAT_TOP + size.y + 100
		_float.position = Vector2(margin if left else view.x - size.x - margin, FLOAT_TOP + 6)
	for axis in _handles:
		var h: WallHandle = _handles[axis]
		if not h.visible:
			continue
		var at := build.wall_handle(axis)
		var center := build.camera.unproject_position(at)
		var dir := Vector3.RIGHT if axis in ["x", "este", "oeste"] else Vector3.BACK
		if axis in ["oeste", "norte"]:
			dir = -dir
		h.direction = (build.camera.unproject_position(at + dir) - center).normalized()
		h.position = center - h.size / 2.0
		h.queue_redraw()


## ¿Hay aquí una flecha para arrastrar una pared? Devuelve "x", "y" o "".
func handle_at(screen_pos: Vector2) -> String:
	if _review != null:
		return ""
	for axis in _handles:
		var h: WallHandle = _handles[axis]
		if h.visible and (h.position + h.size / 2.0).distance_to(screen_pos) <= h.size.x * 0.7:
			return axis
	return ""


## Flecha redonda azul que se arrastra para mover una pared del local.
class WallHandle extends Control:
	var axis := "x"
	var direction := Vector2.RIGHT

	func _init() -> void:
		size = Vector2(96, 96)
		custom_minimum_size = size
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2.0
		var radius := c.x - 4.0
		draw_circle(c + Vector2(0, 4), radius, Color(0.05, 0.12, 0.3, 0.25))
		draw_circle(c, radius, Color.WHITE)
		draw_circle(c, radius - 5, UiStyle.BLUE)
		var d := direction
		var n := Vector2(-d.y, d.x)
		for k: float in [-0.12, 0.38]:
			var tip: Vector2 = c + d * (k * radius + 3.0)
			draw_polyline(PackedVector2Array([tip + (n - d) * radius * 0.32, tip, tip - (d + n) * radius * 0.32]), Color.WHITE, 5.0, true)


## Arriba a la izquierda: «Modo Construir y Decorar» y, a la derecha, el modo libre.
func _build_header() -> void:
	_header = PanelContainer.new()
	_header.add_theme_stylebox_override("panel", UiStyle.box(Color(1, 1, 1, 0.96), 30, 22, true, UiStyle.LINE, 2))
	_header.position = Vector2(24, 104)
	add_child(_header)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_header.add_child(row)
	# Una sola línea: qué modo es, que el tiempo está parado y los interruptores. Ocupa poco
	# para dejar ver el local.
	var badge := TextureRect.new()
	badge.texture = load("res://ui/icons/app_construir.svg")
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.custom_minimum_size = Vector2(46, 46)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(badge)
	var title := UiStyle.label("Construir y decorar", 23, INK, 900)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	row.add_child(UiStyle.chip("Pausa", UiStyle.MUTED, "pause", 17, UiStyle.SOFT))
	row.add_child(UiStyle.button("Revisar", "azul", _review_service, Vector2(140, 50), 20, "cloche"))
	var divider := ColorRect.new()
	divider.color = UiStyle.LINE
	divider.custom_minimum_size = Vector2(2, 40)
	divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(divider)
	_plan_toggle = UiStyle.button("Plano", "claro", _switch_view, Vector2(130, 50), 20, "grid")
	_plan_toggle.tooltip_text = "Alternar entre vista en planta y vista 3D"
	row.add_child(_plan_toggle)
	row.add_child(UiStyle.button("Centrar", "claro", _center_view, Vector2(116, 50), 20, "target"))
	_ambience_toggle = Button.new()
	_ambience_toggle.toggle_mode = true
	_ambience_toggle.text = "Ambiente"
	_ambience_toggle.icon = UiStyle.icon("heart")
	_ambience_toggle.focus_mode = Control.FOCUS_NONE
	_ambience_toggle.add_theme_constant_override("icon_max_width", 24)
	_ambience_toggle.add_theme_font_override("font", UiStyle.font(800))
	_ambience_toggle.add_theme_font_size_override("font_size", 20)
	_ambience_toggle.custom_minimum_size = Vector2(0, 50)
	_ambience_toggle.tooltip_text = "Ver ambiente, ruido y temperatura de las mesas y la barra"
	UiStyle.style_tab(_ambience_toggle, UiStyle.PINK, Color.WHITE, UiStyle.SOFT, INK)
	_ambience_toggle.toggled.connect(func(on: bool): build.set_show_ambience(on))
	row.add_child(_ambience_toggle)
	_free_toggle = CheckButton.new()
	_free_toggle.text = "Modo libre (gratis)"
	_free_toggle.focus_mode = Control.FOCUS_NONE
	_free_toggle.add_theme_font_override("font", UiStyle.font(800))
	_free_toggle.add_theme_font_size_override("font_size", 20)
	for key in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]:
		_free_toggle.add_theme_color_override(key, INK)
	_free_toggle.toggled.connect(_on_free_toggled)
	row.add_child(_free_toggle)
	# Las paredes (subidas, cortadas o bajadas) se cambian con WallView, en el borde derecho.


func _on_free_toggled(on: bool) -> void:
	build.sim.free_build = on
	build.refresh_budget()


func _switch_view() -> void:
	if not _route.is_empty():
		_clear_route()
	build.camera.set_plan_view(not build.camera.plan_view)
	_plan_toggle.text = "Vista 3D" if build.camera.plan_view else "Plano"
	_center_view()
	queue_redraw()


func _center_view() -> void:
	if build.editing_room():
		_frame_room()
	elif build.mode == BuildMode.Mode.AMPLIAR:
		_frame_expansion()
	else:
		_frame_local()


func _review_service() -> void:
	if _review != null or build.dragging:
		return
	_review = ServiceReviewPanel.new()
	get_parent().add_child(_review)
	_review.setup(build.sim, not build.pending and not build.editing_room() and build.mode != BuildMode.Mode.COLOCANDO)
	_review.selected.connect(_close_review)


func _clear_route() -> void:
	_route.clear()
	build.message = ""
	_refresh()


func _close_review(tab: String) -> void:
	var report := _review.report
	_review.queue_free()
	_review = null
	if tab == "":
		return
	if tab not in ["recorrido", "ruido", "temperatura"]:
		_show_tab(tab)
		return
	build.cancel()
	_show_tab("mesas")
	_set_collapsed(true)
	build.camera.set_plan_view(true)
	if tab != "recorrido":
		_route.clear()
		build.set_show_ambience(true, tab)
		_frame_local.call_deferred()
		return
	build.set_show_ambience(false)
	_route = report.route
	build.message = "Desde %s hasta la mesa %d · %d pasos" % [report.source, report.far_table, report.longest_walk]
	_refresh()
	_frame_local.call_deferred()


func _grid_rect() -> Rect2:
	var origin := build.camera.unproject_position(Vector3(-0.5, 0, -0.5))
	var cell := build.camera.unproject_position(Vector3(0.5, 0, 0.5)) - origin
	return Rect2(origin, cell * Vector2(build.sim.layout.size))


## La cubierta y las zonas de uso son independientes. En Muros el color
## ayuda a distinguir un patio de una sala aunque tengan la misma baldosa.
func _draw_coverage(origin: Vector2, step: Vector2) -> void:
	var coverage := build.sim.layout.coverage
	for c: Vector2i in coverage:
		var kind: String = coverage[c]
		if not SURFACES.has(kind):
			continue
		var ink: Color = SURFACES[kind]
		var tile := Rect2(origin + Vector2(c) * step, step)
		draw_rect(tile, Color(ink, 0.16))
		for dir: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			if coverage.get(c + dir, "") == kind:
				continue
			var normal := Vector2(dir)
			var middle := tile.get_center() + normal * (step * 0.5 - Vector2.ONE * 3.0)
			var half := normal.orthogonal() * step * 0.45
			draw_line(middle - half, middle + half, ink, 3.0)


func _coverage_legend() -> void:
	var values := build.sim.layout.coverage.values()
	for kind in SURFACES:
		var area := values.count(kind)
		if area == 0:
			continue
		var ink: Color = SURFACES[kind]
		var title := "Edificio" if kind == "edificio" else "Patio"
		var item := UiStyle.label("%s · %d m²" % [title, area], 21, ink.darkened(0.23), 800)
		item.add_theme_stylebox_override("normal", UiStyle.box(Color(ink, 0.13), 12, 12))
		item.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_buttons.add_child(item)


## En planta se distinguen los cruces de la cuadrícula, los límites de las zonas
## abiertas y las puertas, incluso donde hay césped o pintura muy clara.
func _draw() -> void:
	if build == null or not build.active or not build.camera.plan_view:
		return
	var layout := build.sim.layout
	var grid := _grid_rect()
	var step := grid.size / Vector2(layout.size)
	if _tab == "tabiques" and not build.show_ambience:
		_draw_coverage(grid.position, step)
	var line := Color(INK, 0.26)
	for x in range(layout.size.x + 1):
		var p := grid.position + Vector2(x * step.x, 0)
		draw_line(p, p + Vector2(0, grid.size.y), line, 1.5)
	for y in range(layout.size.y + 1):
		var p := grid.position + Vector2(0, y * step.y)
		draw_line(p, p + Vector2(grid.size.x, 0), line, 1.5)
	for room in layout.rooms:
		var parts := RoomFinishes.room_parts(layout, room)
		for side in RoomFinishes.room_outline(parts, room.rect):
			var start := grid.position + Vector2(side.position) * step
			draw_line(start, start + Vector2(side.size) * step, Color(INK, 0.55), 2.0)
		if build.mode == BuildMode.Mode.NADA and _route.is_empty() and not parts.is_empty():
			# Busca una franja ancha que siga perteneciendo a esta sala.
			var span := parts[0]
			var area := 0
			for part in parts:
				area += part.get_area()
				if part.size.x * mini(3, part.size.y) > span.size.x * mini(3, span.size.y):
					span = part
			var bounds := Rect2(grid.position + Vector2(span.position) * step, Vector2(span.size) * step)
			_draw_room_name(room, bounds, span, area)
	var doors: Array[Vector2i] = []
	for e in layout.walls:
		if layout.walls[e]["tipo"] == "puerta":
			doors.append(e)
	for row in layout.door_rows:
		doors.append(WallPlan.front_edge(row))
	# La flecha marca la única casilla reservada para recibir al cliente.
	var entry := grid.position + (Vector2(layout.reception_cell) + Vector2(0.5, 0.5)) * step
	var arm := minf(16.0, step.x * 0.28)
	for direction in [Vector2(1, -1), Vector2(1, 1)]:
		var tip := entry + Vector2.RIGHT * arm * 0.8
		draw_line(tip - direction * arm, tip, INK, 8.0, true)
		draw_line(tip - direction * arm, tip, Color("69edc1"), 4.0, true)
	if build.pending and build._preview_door != RoomFinishes.NONE:
		doors.append(build._preview_door)
	for e in doors:
		var p := grid.position + (EdgeGrid.world_center(e) + Vector2(0.5, 0.5)) * step
		var half := step * (Vector2.RIGHT if EdgeGrid.runs_along_x(e) else Vector2.DOWN) * 0.36
		var color := Color("69edc1")
		if build.pending and e == build._preview_door:
			color = Color("86e4ff") if build.plan_ok() else Color("ff9387")
		draw_line(p - half, p + half, INK, 10.0, true)
		draw_line(p - half, p + half, color, 6.0, true)
	if not _route.is_empty():
		var trail := PackedVector2Array()
		for cell in _route:
			trail.append(grid.position + (Vector2(cell) + Vector2(0.5, 0.5)) * step)
		if trail.size() > 1:
			draw_polyline(trail, INK, 12.0, true)
			draw_polyline(trail, GOLD, 6.0, true)
		for i in [0, -1]:
			draw_circle(trail[i], 14.0, INK, true, -1.0, true)
			draw_circle(trail[i], 10.0, GOLD if i == 0 else Color("69edc1"), true, -1.0, true)


## El nombre desaparece al trabajar para no tapar el mueble que se está colocando.
func _draw_room_name(room: Dictionary, bounds: Rect2, rect: Rect2i, area: int) -> void:
	var layout := build.sim.layout
	var names := {"terraza": "Terraza", "galeria": "Mirador", "barra": "Barra"}
	var label: String = names.get(room["tipo"], layout.room_types.get(room["tipo"], {}).get("nombre", "Sala"))
	if room.get("libre", false) and room["tipo"] == RoomUsage.DEFAULT and not layout.room_has_insets(room):
		label = "Zona libre" if room.get("abierta", false) else "Sala"
	var font := UiStyle.font(800)
	var full := "%s · %d m²" % [label, area]
	if font.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 24 <= bounds.size.x:
		label = full
	var fs := 20
	while fs > 15 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + fs * 1.5 > bounds.size.x:
		fs -= 1
	var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if w + fs * 1.5 > bounds.size.x or bounds.size.y < 42:
		return
	var radius := float(fs) * 0.74
	var center := bounds.get_center()
	# Busca la franja libre más próxima al centro antes de tapar una mesa o la barra.
	var step := bounds.size / Vector2(rect.size)
	var best := INF
	for y in rect.size.y:
		var offset := (y + 0.5) * step.y
		if minf(offset, bounds.size.y - offset) < radius + 1.0:
			continue
		var score := absf(offset - bounds.size.y / 2.0)
		for x in rect.size.x:
			if absf((x + 0.5) * step.x - bounds.size.x / 2.0) < w * 0.5 + radius \
					and not layout.can_stand(rect.position + Vector2i(x, y)):
				score += bounds.size.y
		if score < best:
			best = score
			center.y = bounds.position.y + offset
	center = center.round()
	var bg := INK.lightened(0.08) if layout.room_ready(room) else Color("a33636")
	draw_line(center - Vector2(w / 2, 0), center + Vector2(w / 2, 0), bg, radius * 2)
	draw_circle(center - Vector2(w / 2, 0), radius, bg, true, -1.0, true)
	draw_circle(center + Vector2(w / 2, 0), radius, bg, true, -1.0, true)
	draw_string(font, center + Vector2(-w / 2, fs * 0.34), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


## ¿Tapa la interfaz este punto de la pantalla?
func covers(screen_pos: Vector2) -> bool:
	if _review != null:
		return true
	return visible and (_bottom.get_global_rect().has_point(screen_pos) or (_actions.visible and _actions.get_global_rect().has_point(screen_pos))
			or _header.get_global_rect().has_point(screen_pos) or (_float.visible and _float.get_global_rect().grow(8).has_point(screen_pos)))


## Abre una pestaña del catálogo (por ejemplo, desde el ordenador del despacho).
func show_tab(tab: String) -> void:
	_show_tab(tab)


func _section_of(tab: String) -> String:
	for t in BUILD_TABS:
		if t[0] == tab:
			return "construir"
	return "decorar"


func _show_section(section: String) -> void:
	if section == _section_of(_tab):
		_show_tab(_tab)
		return
	_show_tab(DECOR_TABS[0][0] if section == "decorar" else BUILD_TABS[0][0])


func _show_tab(tab: String) -> void:
	var leaving_expand := _tab == "ampliar" and tab != "ampliar"
	var changing := tab != _tab
	_tab = tab
	if _collapsed:
		_set_collapsed(false)
		_refit_if_centered()
	var section := _section_of(tab)
	for sec in _section_buttons:
		_section_buttons[sec].set_pressed_no_signal(sec == section)
	for t in TABS:
		_tab_buttons[t[0]].set_pressed_no_signal(t[0] == tab)
		_tab_buttons[t[0]].visible = _section_of(t[0]) == section
	if tab == "ampliar":
		build.choose_expand()
		_frame_expansion.call_deferred()
	elif leaving_expand or (build.mode != BuildMode.Mode.NADA and (changing or _section_of(_tab) != _mode_section())):
		# Al cambiar de pestaña se suelta lo que se tenía en la mano: si no, se quedaba el
		# mueble flotando con su mensaje mientras se miraban, por ejemplo, los suelos.
		build.cancel()
	for child in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	_card_buttons.clear()
	if changing:
		_scroll.scroll_horizontal = 0
	var layout := build.sim.layout
	if changing and tab == "salas" and build.mode == BuildMode.Mode.NADA:
		build.message = ""
	match tab:
		"suelos":
			for id in layout.floor_catalog:
				var def: Dictionary = layout.floor_catalog[id]
				if def.get("en_bruto", false):
					continue  # La solera es como viene el local: no se compra.
				var info := "%d € · amb %+d · limp %+d" % [int(def["precio"]), int(def["ambiente"]), int(def["limpieza"])]
				_add_card("f:" + id, def["nombre"], info, _swatch(FinishTextures.floor_texture(id)), build.choose_floor.bind(id))
		"paredes":
			for id in layout.wall_catalog.get("estilos", {}):
				var def: Dictionary = layout.wall_catalog["estilos"][id]
				if def.get("en_bruto", false):
					continue
				var texture := FinishTextures.wall_sample(def)
				var thumb := _swatch(texture) if texture != null else _color_swatch(Color(def["color"]))
				_add_card("p:estilo:" + id, def["nombre"], "%d € por tramo · amb. %+d" % [int(def["precio"]), int(def["ambiente"])], thumb, build.choose_wall.bind("estilo", id))
		"ventanas":
			for id in layout.wall_catalog.get("aberturas", {}):
				var def: Dictionary = layout.wall_catalog["aberturas"][id]
				_add_card("p:abertura:" + id, def["nombre"], "%d € · amb. +%s" % [int(def["precio"]), _num(def["ambiente"])], Icon.new("abertura", id), build.choose_wall.bind("abertura", id))
			_add_card("p:abertura:", "Tapiar ventana", "Cierra el hueco", Icon.new("quitar", ""), build.choose_wall.bind("abertura", ""))
		"puertas":
			# Como las ventanas: se elige el modelo y se toca una puerta (o la entrada de la calle).
			for id in DoorStyles.catalog(layout):
				var def: Dictionary = DoorStyles.catalog(layout)[id]
				var icon := Icon.new("puerta", id)
				icon.door = def
				_add_card("p:puerta:" + id, def["nombre"], "%d € · amb. +%s" % [int(def["precio"]), _num(def["ambiente"])], icon, build.choose_wall.bind("puerta", id))
		"habitaciones":
			# Como en los Sims: la habitación vacía (sus muebles deciden qué es), las ya hechas
			# con todo dentro y el derribo. Si alguna está mal, lo primero es arreglarla.
			_wrong_rooms = RoomReview.pending(build.sim).size()
			if _wrong_rooms > 0:
				_review_card("%d por arreglar" % _wrong_rooms)
			_add_card("h:" + RoomStamp.FREE, "Habitación", "Con muros y puerta", Icon.new("pared", "sala"), build.choose_room.bind(RoomStamp.FREE))
			_add_card("h:" + RoomStamp.OPEN, "Zona abierta", "Reserva espacio sin muros", Icon.new("pared", "zona"), build.choose_room.bind(RoomStamp.OPEN))
			_remodel_card()
			_add_card("h:", "Derribar", "Vende su equipo y paredes", Icon.new("quitar", ""), build.choose_room.bind(""))
			_move_door_card()
			for preset in RoomPresets.catalog():
				if preset["uso"] not in RoomRemodel.DINING:
					_preset_card(preset)
			if _wrong_rooms == 0:
				_review_card("Busca y arregla lo mal puesto")
		"salas":
			_remodel_card()
			for preset in RoomPresets.catalog():
				if preset["uso"] in RoomRemodel.DINING:
					_preset_card(preset)
			for id in RoomRemodel.DINING:
				var def: Dictionary = layout.room_types[id]
				var icon := Icon.new("plano", id, Color(def["color"]))
				_add_card("h:" + id, def["nombre"], "A medida · sin muebles", icon, build.choose_room.bind(id))
			_add_card("h:", "Derribar", "Vende su equipo y paredes", Icon.new("quitar", ""), build.choose_room.bind(""))
		"tabiques":
			_wall_cards()
		"fachada":
			var facade: Facade = build.sim.facade
			if layout.open_plan:
				_add_card("fa:puerta", "Puerta de la calle", "Muévela · %d €" % int(build.sim.door_cost()), Icon.new("pared", "puerta"), build.choose_door)
			for part in Facade.PARTS:
				for def in facade.options(part):
					var icon := Icon.new("fachada", part)
					icon.data = def
					_add_card("fa:%s:%s" % [part, def["id"]], def["nombre"], "%d € · visibilidad +%d %%" % [int(def["precio"]), roundi(float(def["visibilidad"]) * 100.0)],
							icon, build.set_facade.bind(part, def["id"]))
				if facade.parts.get(part, "") != "":
					_add_card("fa:%s:" % part, Facade.PART_NAMES[part][1], "Recuperas la mitad", Icon.new("quitar", ""), build.set_facade.bind(part, ""))
		"ampliar":
			_cards.add_child(_license_card())
		"cuadros", "luces", "decoracion", "plantas", "servicio", "mesas":
			for id in _sorted_ids(layout, tab):
				var def: Dictionary = layout.catalog[id]
				_add_card("m:" + id, def["nombre"], "%d € · %s" % [int(def["precio"]), _benefit(def)], _catalog_thumb(def, _thumbnail(def)), build.choose.bind(id))
			for id in layout.wall_catalog.get("adornos", {}):
				var def: Dictionary = layout.wall_catalog["adornos"][id]
				if def["categoria"] == tab:
					_add_card("p:adorno:" + id, def["nombre"], "%d € · amb +%d (%d)" % [int(def["precio"]), int(def["ambiente"]), int(def.get("radio", 2))], _catalog_thumb(def, Icon.new("adorno", id)), build.choose_wall.bind("adorno", id))
			if tab == "cuadros":
				_add_card("p:adorno:", "Quitar adorno", "Descuelga lo de la pared", Icon.new("quitar", ""), build.choose_wall.bind("adorno", ""))
		"equipo":
			# Lo que necesita cada habitación (se pone dentro de ella).
			for id in layout.catalog:
				var def: Dictionary = layout.catalog[id]
				if def.get("categoria", "") == "equipo":
					var where: String = layout.room_types.get(def["solo_en"], {}).get("nombre", "")
					var info := "en " + where.to_lower()
					if id == "barra_bar":
						info = "Nevera y vitrina"
					elif id == "perchero":
						info = "Sala o ropero"
					elif id == "taburete":
						info = "Junto al mostrador"
					elif id == "fogoncillo_bar":
						info = "Tapas calientes"
					elif id == "lavavasos":
						info = "Lava vasos"
					_add_card("m:" + id, def["nombre"], "%d € · %s" % [int(def["precio"]), info], _catalog_thumb(def, _thumbnail(def)), build.choose.bind(id))
		_:
			for id in layout.catalog:
				var def: Dictionary = layout.catalog[id]
				if def.get("categoria", "") == tab:
					_add_card("m:" + id, def["nombre"], "%d € · %s" % [int(def["precio"]), _benefit(def)], _catalog_thumb(def, _thumbnail(def)), build.choose.bind(id))
	_refresh()


func _remodel_card() -> void:
	_add_card("h:" + BuildMode.EDIT_ROOM, "Reformar", "Ajusta tamaño o cerramiento", Icon.new("plano", "reforma", Color("9bb9e7")), build.choose_room.bind(BuildMode.EDIT_ROOM))


func _preset_card(preset: Dictionary) -> void:
	var layout := build.sim.layout
	var use: Dictionary = layout.room_types[preset["uso"]]
	var size := RoomPresets.size_of(preset)
	var dining: bool = preset["uso"] in RoomRemodel.DINING
	var icon := Icon.new("plano" if dining else "habitacion", preset["uso"], Color(use["color"]))
	icon.data = preset
	icon.badge = "%d×%d" % [size.x, size.y]
	var seats := 0
	for item in preset["equipo"]:
		var def: Dictionary = layout.catalog[item[0]]
		seats += 1 if def.get("taburete", false) else int(def.get("plazas", 0))
	var info := "%d plazas · con mesas" % seats if seats else "Con su equipo"
	if preset["uso"] == "barra":
		info = "%d plazas · nevera y vitrina" % seats
	_add_card("hh:" + preset["id"], preset["nombre"], info, icon, build.choose_preset.bind(preset["id"]))


## Al ampliar se aleja la cámara para ver el local entero y lo que puede crecer.
func _frame_expansion() -> void:
	if not build.active or build.mode != BuildMode.Mode.AMPLIAR:
		return
	var size := build.sim.layout.size
	var limits := build.sim.expansion_limits()
	var ground := Rect2(-1.5, -1.5, size.x + int(limits["columnas"]) + 3.0, size.y + int(limits["filas"]) + 3.0)
	var view := get_viewport().get_visible_rect().size
	var top := _header.get_global_rect().end.y + 20.0
	build.camera.frame_area(ground, Rect2(40.0, top, view.x - 80.0, view.y - _bottom.size.y - 130.0 - top))


## Al empezar a reformar, deja hueco para los cuatro tiradores incluso en una esquina.
func _frame_room() -> void:
	if not build.editing_room():
		return
	var view := get_viewport().get_visible_rect().size
	var rect := Rect2(RestaurantLayout.rect_between(build.drag_from, build.drag_to))
	rect.position -= Vector2(0.5, 0.5)
	var top := _header.get_global_rect().end.y + 48.0
	build.camera.frame_area(rect.grow(1.6), Rect2(90, top, view.x - 180, maxf(200, view.y - SHEET_FOLDED - top - 160)))


## Encuadra el local entero en el hueco que dejan libre la cabecera y el catálogo.
func _frame_local() -> void:
	if not build.active or build.mode == BuildMode.Mode.AMPLIAR:
		return
	var size := build.sim.layout.size
	var view := get_viewport().get_visible_rect().size
	var top := maxf(_header.get_global_rect().end.y, 182.0) + 22.0
	var bottom := view.y - (SHEET_FOLDED if _collapsed else SHEET_OPEN) - 142.0
	build.camera.frame_area(Rect2(-0.5, -0.5, size.x, size.y), Rect2(136.0, top, view.x - 272.0, maxf(200.0, bottom - top)))
	_last_frame_size = build.camera.size
	_last_frame_target = build.camera.target


## Plegar el catálogo gana espacio sin deshacer un zoom elegido por el jugador.
func _refit_if_centered() -> void:
	if is_equal_approx(_last_frame_size, build.camera.size) and _last_frame_target.is_equal_approx(build.camera.target):
		_frame_local.call_deferred()


func _toggle_catalog() -> void:
	_set_collapsed(not _collapsed)
	_refit_if_centered()


## Pliega o despliega el catálogo. Plegado quedan las pestañas y el botón Listo.
func _set_collapsed(on: bool) -> void:
	_collapsed = on
	_strip.visible = not on
	_bottom.offset_top = -(SHEET_FOLDED if on else SHEET_OPEN)
	_handle_icon.texture = UiStyle.icon("chevron_up" if on else "chevron_down")
	_place_actions.call_deferred()


## La pestaña abierta (para volver a ella cuando se rehace la escena tras una obra).
func current_tab() -> String:
	return _tab


## Sección de la herramienta que está en uso.
func _mode_section() -> String:
	match build.mode:
		BuildMode.Mode.HABITACION, BuildMode.Mode.TABIQUE, BuildMode.Mode.AMPLIAR, BuildMode.Mode.PUERTA:
			return "construir"
	return "decorar"


## Tarjeta de la licencia de obras: pedirla, esperar la respuesta o ampliar.
func _license_card() -> Control:
	var sim := build.sim
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(1180, 176)
	card.add_theme_stylebox_override("panel", UiStyle.box(Color.WHITE, 24, 18, false, UiStyle.LINE, 2))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	card.add_child(row)
	var estado: String = sim.license.get("estado", "")
	var badge_color := UiStyle.BLUE
	match estado:
		"aprobada":
			badge_color = UiStyle.GREEN
		"denegada":
			badge_color = UiStyle.RED
	var badge := UiStyle.icon_badge("building", Color(badge_color, 0.14), badge_color, 96)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(badge)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 4)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(texts)
	var terms := sim.license_terms()
	var title := "Licencia de obras"
	var lines: Array[String] = []
	var action := ""
	if not sim.can_expand_local():
		title = "Este local no se puede ampliar"
		lines.append("Es de alquiler: solo se amplían los locales comprados.")
	else:
		match estado:
			"tramite":
				title = "Licencia de obras · en trámite"
				lines.append("El ayuntamiento responde %s." % sim.when(int(sim.license["dia_respuesta"])))
				lines.append("Mientras tanto, sigue con el día: la respuesta llega al cerrar.")
			"aprobada":
				title = "Licencia de obras · aprobada"
				var limits := sim.expansion_limits()
				lines.append("Arrastra las flechas azules de las paredes para agrandar el local.")
				lines.append("Hasta +%d columnas y +%d filas · %d € por casilla (terreno y obra)" % [int(limits["columnas"]), int(limits["filas"]), int(sim.expansion_cell_price())])
			_:
				if estado == "denegada":
					title = "Licencia de obras · denegada"
					lines.append("Motivo: %s." % String(sim.license.get("motivo", "")))
				else:
					lines.append("Para ampliar el local hace falta permiso del ayuntamiento.")
				lines.append("Tasa %d € · respuesta en %d días · se aprueba %d de cada 10 en este barrio" % [int(terms["tasa"]), int(terms["dias"]), roundi(float(terms["probabilidad"]) * 10.0)])
				action = sim.license_request_problem()
				if action == "":
					action = "ok"
	texts.add_child(UiStyle.label(title, 28, INK, 900))
	for line in lines:
		texts.add_child(UiStyle.label(line, 20, UiStyle.MUTED, 700))
	if action == "ok":
		var b := UiStyle.button("Pedir licencia · %d €" % int(terms["tasa"]), "azul", func():
			var result := sim.request_license()
			build.message = "Licencia pedida: la respuesta llega %s." % sim.when(int(sim.license.get("dia_respuesta", 0))) if result == "" else result
			_show_tab("ampliar"), Vector2(300, 76), 24, "receipt")
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
	elif action != "":
		var note := UiStyle.label(action, 20, UiStyle.RED, 800)
		note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(note)
	return card


static func _num(value: Variant) -> String:
	var v := float(value)
	return str(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v


func _review_card(note: String) -> void:
	_add_card("t:revisar", "Revisar habitaciones", note, Icon.new("pared", "revisar"), build.choose_inner.bind("revisar"))


## Tarjeta del catálogo: miniatura, nombre, precio y lo que aporta.
func _move_door_card() -> void:
	_add_card("t:mover", "Mover puerta", "%d € · Mismo modelo" % int(RoomDoor.move_cost(build.sim)), Icon.new("pared", "mover"), build.choose_inner.bind("mover"))


func _wall_cards() -> void:
	_walls_free = build.sim.free_build
	if LotPlan.is_lot(build.sim.layout):
		_add_card("t:edificio", "Edificio", "Cubierta a medida", Icon.new("pared", "edificio"), build.choose_inner.bind("cubrir"))
		_add_card("h:" + RoomStamp.FREE, "Habitación", "Muros y puerta", Icon.new("pared", "sala"), build.choose_room.bind(RoomStamp.FREE))
		_add_card("t:patio", "Patio interior", "Abre la cubierta", Icon.new("pared", "patio"), build.choose_inner.bind("descubrir"))
		_add_card("h:terraza", "Terraza", "Comedor exterior", Icon.new("pared", "terraza"), build.choose_room.bind("terraza"))
	var wall := 0 if _walls_free else int(RestaurantSim.WALL_PRICE)
	var door := 0 if _walls_free else int(RestaurantSim.DOOR_PRICE)
	_add_card("t:pared", "Muro o valla", "%d € · Por tramo" % wall, Icon.new("pared", "pared"), build.choose_inner.bind("pared"))
	_add_card("t:rodear", "Abrir o cerrar", "Reforma una zona", Icon.new("pared", "rodear"), build.choose_inner.bind("rodear"))
	_add_card("t:puerta", "Puerta", "%d € · Abrir paso" % door, Icon.new("pared", "puerta"), build.choose_inner.bind("puerta"))
	_move_door_card()
	_add_card("t:quitar", "Derribar tramos", "Sin devolución" if _walls_free else "Recuperas el 50 %", Icon.new("pared", "quitar"), build.choose_inner.bind("quitar"))


func _wall_choices() -> void:
	var draft := build.wall_draft
	var layout := build.sim.layout
	if layout.walls.is_empty() and build.inner_tool in ["puerta", "quitar", "mover"]:
		_button("Trazar muro", UiStyle.SOFT, INK, build.choose_inner.bind("pared"))
		if build.inner_tool == "mover" and LotPlan.is_lot(layout):
			_button("Mover entrada", UiStyle.SOFT, INK, build.choose_door)
		return
	match build.inner_tool:
		"cubrir", "descubrir":
			# Las obras en todo el perímetro son un atajo explícito. Al
			# arrastrar se modifica solo la superficie marcada por el jugador.
			if not build.pending and not build.dragging:
				if build.inner_tool == "cubrir":
					_button("Todo el solar", UiStyle.SOFT, INK, build.choose_inner.bind("edificio"))
				else:
					_button("Patio exterior", UiStyle.SOFT, INK, build.choose_inner.bind("patio"))
		"edificio", "patio":
			_button("A medida", UiStyle.SOFT, INK, build.choose_inner.bind("descubrir" if build.inner_tool == "patio" else "cubrir"))
			if draft.partial:
				_choice("Completar", not draft.convert, build.wall_option.bind("convert", false))
				_choice("Convertir también", draft.convert, build.wall_option.bind("convert", true))
		"pared":
			_choice("Muro", not draft.railing, build.wall_option.bind("railing", false))
			_choice("Valla", draft.railing, build.wall_option.bind("railing", true))
		"rodear":
			_choice("Cerrar zona", not draft.open_zone, build.wall_option.bind("open_zone", false))
			_choice("Abrir zona", draft.open_zone, build.wall_option.bind("open_zone", true))
			if LotPlan.is_lot(build.sim.layout) and (not build.pending or not build.plan_ok()):
				_button("Dibujar zona", UiStyle.SOFT, INK, build.choose_room.bind(RoomStamp.OPEN))
		"puerta":
			_choice("Abrir paso", not draft.close_door, build.wall_option.bind("close_door", false))
			_choice("Cerrar hueco", draft.close_door, build.wall_option.bind("close_door", true))
		"mover":
			if not build.pending and build._moving_door.is_empty():
				_button("Abrir puerta", UiStyle.SOFT, INK, build.choose_inner.bind("puerta"))
				if LotPlan.is_lot(layout):
					_button("Mover entrada", UiStyle.SOFT, INK, build.choose_door)
		"quitar":
			if build.pending and draft.edge != RoomDoor.NONE:
				_choice("Un tramo", not draft.whole_line, build.wall_option.bind("whole_line", false))
				_choice("Línea entera", draft.whole_line, build.wall_option.bind("whole_line", true))
	if build.pending and build.inner_tool in ["pared", "quitar"] and draft.edge == RoomDoor.NONE \
			and build.drag_from.x != build.drag_to.x and build.drag_from.y != build.drag_to.y:
		for i in 3:
			_choice(["Recto", "L horizontal", "L vertical"][i], draft.bend == i, build.wall_option.bind("bend", i))


func _add_card(key: String, name: String, info: String, thumb: Control, action: Callable) -> void:
	var card := Button.new()
	card.custom_minimum_size = Vector2(236, 182)
	if _tab == "tabiques":
		card.custom_minimum_size.x = clampf(floorf((get_viewport_rect().size.x - 180.0) / 9.0), 180.0, 236.0)
		# Deja libre la última línea de pantalla para el indicador de versión.
		thumb.custom_minimum_size = Vector2(card.custom_minimum_size.x - 16.0, 104)
	card.focus_mode = Control.FOCUS_NONE
	# Si el dedo ha deslizado la tira, no se pulsa la tarjeta en la que se soltó.
	card.pressed.connect(func():
		if not _swipe.just_swiped():
			action.call()
			if (build.is_drag_tool() and build.preset_id == "") or build.mode == BuildMode.Mode.TABIQUE:
				_set_collapsed(true)
				_refit_if_centered())
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 8
	box.offset_right = -8
	box.offset_top = 8
	box.offset_bottom = -8
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 3)
	card.add_child(box)
	# La miniatura, sobre un fondo crema redondeado.
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.box(THUMB_BG, 16, 0))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(thumb)
	box.add_child(frame)
	var title := UiStyle.label(name, 19, INK, 800)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(title)
	# Debajo, el precio en verde (si lo hay) y lo demás en gris.
	var parts := info.split(" · ", true, 1)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 6)
	box.add_child(line)
	var rest := info
	if parts.size() >= 1 and parts[0].ends_with("€"):
		line.add_child(UiStyle.label(parts[0], 15, UiStyle.GREEN.darkened(0.25), 900))
		rest = parts[1] if parts.size() > 1 else ""
	if rest != "":
		var more := UiStyle.label(rest, 15, UiStyle.MUTED, 700)
		more.clip_text = true
		more.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		more.size_flags_horizontal = Control.SIZE_EXPAND_FILL if line.get_child_count() > 0 else Control.SIZE_FILL
		if line.get_child_count() == 0:
			more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			more.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(more)
	for child in [frame, title, line] + line.get_children():
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards.add_child(card)
	_card_buttons[key] = card


## Las flechas se ven solo si hay tarjetas escondidas hacia ese lado.
func _update_arrows() -> void:
	var bar := _scroll.get_h_scroll_bar()
	var hidden_right := bar.max_value - bar.page - _scroll.scroll_horizontal
	_arrows[-1].visible = _scroll.scroll_horizontal > 4
	_arrows[1].visible = hidden_right > 4


## Flecha: pasa casi una pantalla de tarjetas hacia ese lado.
func _page_cards(dir: int) -> void:
	var step := maxf(_scroll.size.x * 0.8, 240.0)
	var tween := create_tween()
	tween.tween_property(_scroll, "scroll_horizontal", int(_scroll.scroll_horizontal + dir * step), 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Muestra de un material: la textura repetida.
func _swatch(texture: Texture2D) -> Control:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.stretch_mode = TextureRect.STRETCH_TILE
	rect.custom_minimum_size = Vector2(216, 108)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _color_swatch(color: Color) -> Control:
	var rect := ColorRect.new()
	rect.color = color
	rect.custom_minimum_size = Vector2(220, 116)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Dibujo de una ventana, un adorno de pared o el borrador, para las tarjetas.
class Icon extends Control:
	const ROOM_ART := "res://ui/art/habitaciones/%s.svg"
	const OPENINGS := { "ventana_pequena": [0.5, 0.95, 1.35], "ventana": [0.7, 0.7, 1.35], "ventanal": [0.9, 0.1, 1.45] }
	var kind := ""
	var id := ""
	var tint := Color.WHITE
	## Ilustración de la habitación; se carga al crear la tarjeta, no al dibujarla.
	var art: Texture2D
	## Etiqueta en la esquina (el tamaño de una habitación hecha), o "".
	var badge := ""
	## Datos del modelo de puerta que se dibuja (kind "puerta").
	var door := {}
	## Datos del elemento de fachada que se dibuja (kind "fachada").
	var data := {}

	func _init(k: String, i: String, c: Color = Color.WHITE) -> void:
		kind = k
		id = i
		tint = c
		if kind == "habitacion":
			art = _room_art(id)
		custom_minimum_size = Vector2(220, 116)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("f3e6d3"))
		var c := size / 2.0
		match kind:
			"plano":
				_draw_plan()
				_draw_badge()
			"abertura":
				var p: Array = OPENINGS[id]
				var wall := Rect2(Vector2(c.x - 50, 8), Vector2(100, 100))
				draw_rect(wall, Color("e6d7bf"))
				var px := 62.5
				var top_y := 8.0 + (1.6 - float(p[2])) * px
				var bottom_y := 8.0 + (1.6 - float(p[1])) * px
				var half := float(p[0]) * 50.0
				var glass := Rect2(Vector2(c.x - half, top_y), Vector2(half * 2.0, bottom_y - top_y))
				draw_rect(glass.grow(3.0), Color.WHITE)
				draw_rect(glass, Color("a9d3f0"))
				draw_line(Vector2(c.x, glass.position.y), Vector2(c.x, glass.end.y), Color.WHITE, 2.0)
			"habitacion":
				if art != null:
					_draw_cover(art)
					_draw_badge()
					return
				draw_rect(Rect2(Vector2.ZERO, size), Color("e9dfcb"))
				draw_rect(Rect2(c - Vector2(70, 40), Vector2(140, 80)), Color(tint, 0.55))
				draw_rect(Rect2(c - Vector2(70, 40), Vector2(140, 80)), tint.darkened(0.3), false, 3.0)
				var room_name: String = String(GameData.habitaciones.get(id, {}).get("nombre", id)).to_upper()
				var font := UiStyle.font(800)
				var font_size := 22 if room_name.length() <= 8 else 17
				var text_w := font.get_string_size(room_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
				draw_string(font, c + Vector2(-text_w / 2.0, 8), room_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint.darkened(0.6))
			"pared":
				var brown := Color("8a5a35")
				var wall := Color("cdbf9f")
				match id:
					"zona":
						var r := Rect2(c - Vector2(56, 35), Vector2(112, 70))
						draw_rect(r, Color("94c7da"))
						for i in 3:
							draw_line(r.position + Vector2(28 * (i + 1), 0), r.position + Vector2(28 * (i + 1), 70), Color.WHITE, 2)
						draw_line(c - Vector2(56, 0), c + Vector2(56, 0), Color.WHITE, 2)
						for p in [r.position, r.end, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y)]:
							draw_circle(p, 6, UiStyle.BLUE)
					"patio":
						# Un jardín con paso desde la sala, rodeado por el edificio.
						var r := Rect2(c - Vector2(63, 39), Vector2(126, 78))
						draw_rect(r, wall)
						draw_rect(r.grow(-6), Color("e4dbc6"))
						var garden := r.grow(-17)
						draw_rect(garden, Color("9bcf9b"))
						draw_rect(garden, Color("61865c"), false, 3)
						draw_rect(Rect2(c + Vector2(-11, 12), Vector2(22, 16)), Color("e4dbc6"))
						for delta in [Vector2(-20, -3), Vector2(21, 3)]:
							draw_circle(c + delta, 13, Color("47794b"), true, -1.0, true)
							draw_circle(c + delta - Vector2(3, 3), 9, Color("73aa54"), true, -1.0, true)
					"terraza":
						# Velador con sombrilla sobre una tarima al aire libre.
						draw_rect(Rect2(c + Vector2(-60, 29), Vector2(120, 9)), Color("b98b60"))
						for x: int in [-42, 42]:
							draw_rect(Rect2(c + Vector2(x - 10, 4), Vector2(20, 7)), Color("488980"))
							for leg in [-7, 7]:
								draw_line(c + Vector2(x + leg, 11), c + Vector2(x + leg, 29), brown, 4)
							var back := x + signi(x) * 9
							draw_line(c + Vector2(back, -12), c + Vector2(back, 9), Color("488980"), 5)
						draw_line(c + Vector2(0, -28), c + Vector2(0, 29), brown, 5)
						draw_rect(Rect2(c + Vector2(-25, -2), Vector2(50, 7)), brown)
						for i in 5:
							var x := i * 18 - 45
							draw_colored_polygon(PackedVector2Array([c + Vector2(0, -40), c + Vector2(x, -16), c + Vector2(x + 18, -16)]), Color("d66950") if i % 2 == 0 else Color("fff7df"))
					"quitar":
						draw_rect(Rect2(c + Vector2(-60, -8), Vector2(120, 16)), wall)
						draw_line(c + Vector2(-30, -30), c + Vector2(30, 30), Color("e57373"), 5.0)
						draw_line(c + Vector2(-30, 30), c + Vector2(30, -30), Color("e57373"), 5.0)
					"puerta":
						draw_rect(Rect2(c + Vector2(-60, -8), Vector2(40, 16)), wall)
						draw_rect(Rect2(c + Vector2(20, -8), Vector2(40, 16)), wall)
						draw_rect(Rect2(c + Vector2(-20, -34), Vector2(6, 52)), brown)
						draw_rect(Rect2(c + Vector2(14, -34), Vector2(6, 52)), brown)
						draw_rect(Rect2(c + Vector2(-20, -34), Vector2(40, 6)), brown)
					"mover":
						# Una puerta y la flecha que la lleva a otra pared.
						draw_rect(Rect2(c + Vector2(-62, 14), Vector2(124, 12)), wall)
						draw_rect(Rect2(c + Vector2(-50, -32), Vector2(30, 58)), brown)
						draw_circle(c + Vector2(-27, -2), 3.0, Color("f2c14e"))
						draw_rect(Rect2(c + Vector2(24, -32), Vector2(30, 58)), Color(brown, 0.35))
						draw_line(c + Vector2(-12, -8), c + Vector2(12, -8), Color("4a90d9"), 6.0)
						draw_colored_polygon(PackedVector2Array([c + Vector2(10, -20), c + Vector2(10, 4), c + Vector2(22, -8)]), Color("4a90d9"))
					"revisar":
						# Una habitación con su puerta y el visto bueno.
						draw_rect(Rect2(c + Vector2(-50, -32), Vector2(100, 64)), Color("d8c7a6"))
						draw_rect(Rect2(c + Vector2(-50, -32), Vector2(100, 64)), wall.darkened(0.15), false, 8.0)
						draw_rect(Rect2(c + Vector2(-38, 24), Vector2(24, 12)), brown)
						draw_polyline(PackedVector2Array([c + Vector2(-18, -2), c + Vector2(-4, 12), c + Vector2(24, -18)]), Color("3fa65a"), 9.0)
					"equipar":
						draw_rect(Rect2(c + Vector2(-50, -30), Vector2(100, 60)), wall, false, 6.0)
						draw_circle(c + Vector2(-18, -4), 9.0, Color("8ec1ec"))
						draw_rect(Rect2(c + Vector2(4, -12), Vector2(28, 16)), brown)
						draw_rect(Rect2(c + Vector2(-34, 8), Vector2(26, 8)), Color("c98a96"))
					"edificio":
						# Solar de césped con el edificio levantado encima.
						draw_rect(Rect2(c + Vector2(-66, -38), Vector2(132, 76)), Color("8cc063"))
						draw_rect(Rect2(c + Vector2(-50, -28), Vector2(100, 56)), Color("bdbdb5"))
						draw_rect(Rect2(c + Vector2(-50, -28), Vector2(100, 56)), wall, false, 8.0)
						draw_rect(Rect2(c + Vector2(-54, -4), Vector2(8, 18)), Color("bdbdb5"))
					"sala":
						draw_rect(Rect2(c + Vector2(-50, -32), Vector2(100, 64)), Color("d8c7a6"))
						draw_rect(Rect2(c + Vector2(-50, -32), Vector2(100, 64)), wall.darkened(0.15), false, 8.0)
						draw_rect(Rect2(c + Vector2(-12, 24), Vector2(24, 12)), Color("d8c7a6"))
						draw_line(c + Vector2(-40, -22), c + Vector2(40, 22), Color(1, 1, 1, 0.6), 3.0)
					"rodear":
						draw_rect(Rect2(c + Vector2(-50, -32), Vector2(100, 64)), wall, false, 8.0)
						draw_rect(Rect2(c + Vector2(-10, 24), Vector2(20, 12)), Color("f3e6d3"))
					_:
						draw_rect(Rect2(c + Vector2(-60, -8), Vector2(120, 16)), wall)
			"quitar":
				draw_rect(Rect2(Vector2(c.x - 40, c.y - 30), Vector2(80, 60)), Color("e0d3bd"), false, 3.0)
				draw_line(c + Vector2(-34, -24), c + Vector2(34, 24), Color("e57373"), 5.0)
				draw_line(c + Vector2(-34, 24), c + Vector2(34, -24), Color("e57373"), 5.0)
			"adorno":
				_draw_ornament(c)
			"puerta":
				_draw_door(c)
			"fachada":
				_draw_facade(c)

	## Un trozo de fachada con su puerta y el elemento puesto, visto de frente.
	func _draw_facade(c: Vector2) -> void:
		var c1 := Color(data.get("color", "8a5a35"))
		var c2 := Color(data.get("color2", data.get("color", "6d4428")))
		var ink := Color(data.get("texto", "f3e6d3"))
		var form: String = data.get("forma", "")
		draw_rect(Rect2(Vector2.ZERO, size), Color("dfe9f0"))
		var ground := size.y - 12.0
		draw_rect(Rect2(Vector2(0, ground), Vector2(size.x, 12)), Color("cfd3d1"))
		var wall := Rect2(Vector2(c.x - 70, 30), Vector2(140, ground - 30))
		draw_rect(wall, Color("efe4d2"))
		var door := Rect2(Vector2(c.x - 16, ground - 52), Vector2(32, 52))
		draw_rect(door, Color("a9c4d6"))
		draw_rect(door, Color("3b4048"), false, 3.0)
		var font := UiStyle.font(800)
		match id:
			"toldo":
				match form:
					"capota":
						draw_circle(Vector2(c.x, door.position.y - 2), 30.0, c1)
						draw_rect(Rect2(Vector2(c.x - 34, door.position.y - 2), Vector2(68, 12)), Color("efe4d2"))
						draw_rect(Rect2(Vector2(c.x - 31, door.position.y - 4), Vector2(62, 4)), Color("c9a15a"))
					"marquesina":
						draw_rect(Rect2(Vector2(c.x - 38, door.position.y - 10), Vector2(76, 6)), Color(c2, 0.8))
						draw_rect(Rect2(Vector2(c.x - 38, door.position.y - 10), Vector2(76, 6)), c1, false, 2.0)
						draw_line(Vector2(c.x - 30, wall.position.y + 4), Vector2(c.x - 36, door.position.y - 8), c1, 2.0)
						draw_line(Vector2(c.x + 30, wall.position.y + 4), Vector2(c.x + 36, door.position.y - 8), c1, 2.0)
					_:
						var half := 62.0 if form == "corrido" else 34.0
						var top := door.position.y - 22
						var n := 1 if form == "corrido" else 7
						var w := half * 2.0 / n
						for k in n:
							var x := c.x - half + k * w
							var col := c1 if k % 2 == 0 or c1 == c2 else c2
							draw_colored_polygon(PackedVector2Array([Vector2(x + 4, top), Vector2(x + w + 4, top), Vector2(x + w, top + 18), Vector2(x, top + 18)]), col)
						for k in int(half * 2.0 / 10.0):
							var x := c.x - half + k * 10.0
							draw_circle(Vector2(x + 5, top + 19), 5.0, c1 if c1 == c2 or k % 2 == 0 else c2)
			"cartel":
				var board := Rect2(Vector2(c.x - 60, 10), Vector2(120, 28))
				match form:
					"letras":
						draw_line(Vector2(c.x - 54, 36), Vector2(c.x + 54, 36), Color("8d7a55"), 2.0)
					"azulejo":
						draw_rect(board.grow(3), Color("2a4f9b"))
						draw_rect(board, c1)
					_:
						draw_rect(board.grow(2), c1.darkened(0.35))
						draw_rect(board, c1)
				var text := "MI RESTAURANTE"
				var fs := 13
				while fs > 8 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > board.size.x - 10.0:
					fs -= 1
				var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				if form == "neon" or data.get("luz", false):
					draw_string(font, Vector2(c.x - tw / 2.0, 30), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(ink, 0.35))
				draw_string(font, Vector2(c.x - tw / 2.0, 29), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
			"banderola":
				var arm := Vector2(c.x + 30, 50)
				draw_line(arm, arm + Vector2(44, 0), Color("2b2b2b"), 3.0)
				var center := arm + Vector2(30, 22)
				match form:
					"disco":
						draw_circle(center, 18.0, c1)
						draw_circle(center, 9.0, Color("f7f4ec"))
						draw_line(center + Vector2(-13, -8), center + Vector2(-13, 8), ink, 2.0)
						draw_line(center + Vector2(13, -8), center + Vector2(13, 8), ink, 2.0)
					_:
						var r := Rect2(center - Vector2(22, 14), Vector2(44, 28))
						draw_rect(r.grow(2), Color("8d959b") if form == "caja" else Color("fbf6ee"))
						draw_rect(r, c1)
						var t := "COMIDAS" if form == "caja" else "CAFÉ"
						var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
						draw_string(font, center + Vector2(-w / 2.0, 4), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ink)
			"pizarra":
				var x := c.x + 34.0
				match form:
					"atril":
						draw_line(Vector2(x + 12, ground), Vector2(x + 12, ground - 34), c1, 3.0)
						draw_rect(Rect2(Vector2(x, ground - 46), Vector2(26, 16)), c2)
						draw_rect(Rect2(Vector2(x, ground - 46), Vector2(26, 16)), c1, false, 2.0)
					"mural":
						draw_rect(Rect2(Vector2(x, ground - 52), Vector2(28, 32)), c2)
						draw_rect(Rect2(Vector2(x + 3, ground - 49), Vector2(22, 26)), c1)
						for k in 3:
							draw_line(Vector2(x + 6, ground - 44 + k * 7), Vector2(x + 22, ground - 44 + k * 7), ink, 1.5)
					_:
						draw_colored_polygon(PackedVector2Array([Vector2(x, ground), Vector2(x + 6, ground - 38), Vector2(x + 26, ground - 38), Vector2(x + 32, ground)]), c2)
						draw_rect(Rect2(Vector2(x + 7, ground - 34), Vector2(18, 26)), c1)
						for k in 3:
							draw_line(Vector2(x + 9, ground - 29 + k * 7), Vector2(x + 23, ground - 29 + k * 7), ink, 1.5)
			"plantas":
				for side in [-1.0, 1.0]:
					var x: float = c.x + side * 30.0
					match form:
						"boj":
							draw_rect(Rect2(Vector2(x - 9, ground - 18), Vector2(18, 18)), c1)
							draw_circle(Vector2(x, ground - 27), 11.0, c2)
						"olivo":
							draw_rect(Rect2(Vector2(x - 8, ground - 20), Vector2(16, 20)), c1)
							draw_line(Vector2(x, ground - 20), Vector2(x, ground - 44), Color("6b5340"), 2.0)
							for k in 4:
								draw_circle(Vector2(x + cos(k * 1.6) * 8.0, ground - 50 + sin(k * 1.6) * 5.0), 7.0, c2.lerp(Color("a9b98f"), (k % 2) * 0.4))
						_:
							draw_colored_polygon(PackedVector2Array([Vector2(x - 8, ground - 16), Vector2(x + 8, ground - 16), Vector2(x + 6, ground), Vector2(x - 6, ground)]), c1)
							draw_circle(Vector2(x, ground - 22), 8.0, Color("5d9e4f"))
							for k in 3:
								draw_circle(Vector2(x - 5 + k * 5, ground - 26 + (k % 2) * 4), 3.5, c2)
			"luces":
				match form:
					"guirnalda":
						for k in 13:
							var x := wall.position.x + 6 + k * 10.5
							var y := wall.position.y + 8 + 8.0 * sin(PI * fmod(k, 6.0) / 6.0)
							draw_circle(Vector2(x, y), 3.5, ink)
					"focos":
						for side in [-1.0, 1.0]:
							var base: Vector2 = Vector2(c.x + side * 34, wall.position.y + 4)
							draw_line(base, base + Vector2(side * -10, -12), c1, 2.0)
							draw_circle(base + Vector2(side * -10, -12), 4.0, c1)
							draw_colored_polygon(PackedVector2Array([base + Vector2(side * -10, -10), base + Vector2(side * -40, 30), base + Vector2(side * -4, 30)]), Color(ink, 0.35))
					_:
						for side in [-1.0, 1.0]:
							var at: Vector2 = Vector2(c.x + side * 28, door.position.y + 10)
							draw_rect(Rect2(at - Vector2(6, 8), Vector2(12, 16)), c1)
							draw_rect(Rect2(at - Vector2(4, 5), Vector2(8, 10)), ink)

	## Una puerta vista de frente, en su pared, según su forma (ver DoorStyles).
	func _draw_door(c: Vector2) -> void:
		var c1 := Color(door.get("color", "8a5a35"))
		var c2 := Color(door.get("color2", door.get("color", "6d4428")))
		var glass := Color("a9d3f0")
		draw_rect(Rect2(Vector2(c.x - 70, 6), Vector2(140, 104)), Color("e6d7bf"))
		draw_rect(Rect2(Vector2(c.x - 80, 108), Vector2(160, 4)), Color("b9a988"))
		var hole := Rect2(Vector2(c.x - 30, 22), Vector2(60, 86))
		var form: String = door.get("forma", "paso")
		var arched := form in ["arco", "rustica"]
		if arched:
			draw_circle(Vector2(c.x, hole.position.y + 30), 30.0, Color("7a6a55"))
			hole = Rect2(hole.position + Vector2(0, 30), hole.size - Vector2(0, 30))
		draw_rect(hole, Color("7a6a55"))
		match form:
			"paso":
				draw_rect(hole.grow(4), c1, false, 6.0)
			"arco":
				draw_arc(Vector2(c.x, hole.position.y), 33.0, PI, TAU, 24, c1, 5.0)
			"hoja":
				draw_rect(hole.grow(4), c2, false, 6.0)
				draw_rect(hole, c1)
				draw_rect(Rect2(hole.position + Vector2(10, 8), Vector2(40, 30)), c2, false, 3.0)
				draw_rect(Rect2(hole.position + Vector2(10, 46), Vector2(40, 30)), c2, false, 3.0)
				draw_circle(hole.position + Vector2(50, 46), 3.5, Color("d9b45a"))
			"cristal":
				draw_rect(hole, glass)
				draw_rect(hole, c1, false, 6.0)
				draw_line(hole.position + Vector2(48, 30), hole.position + Vector2(48, 56), Color("c9ccd1"), 3.0)
			"doble":
				draw_rect(hole, glass)
				draw_rect(hole, c1, false, 5.0)
				draw_line(Vector2(c.x, hole.position.y), Vector2(c.x, hole.end.y), c1, 4.0)
				for x in [-6.0, 6.0]:
					draw_line(Vector2(c.x + x, hole.position.y + 32), Vector2(c.x + x, hole.position.y + 54), Color("f5e6b8"), 2.0)
			"vaiven":
				for x in [hole.position.x, c.x + 1]:
					var half := Rect2(Vector2(x, hole.position.y + 26), Vector2(29, 40))
					draw_rect(half, c1)
					for k in 4:
						draw_line(Vector2(x + 2, half.position.y + 6 + k * 9), Vector2(x + 27, half.position.y + 6 + k * 9), c1.darkened(0.25), 2.0)
			"rustica":
				draw_circle(Vector2(c.x, hole.position.y), 30.0, c1)
				draw_rect(hole, c1)
				for k in 3:
					var x := hole.position.x + 15.0 * (k + 1)
					draw_line(Vector2(x, hole.position.y - 26), Vector2(x, hole.end.y), c1.darkened(0.3), 2.0)
				for y in [hole.position.y + 4, hole.end.y - 16]:
					draw_rect(Rect2(Vector2(hole.position.x, y), Vector2(60, 5)), c2)
				draw_circle(hole.position + Vector2(48, 26), 4.0, c2)
			"metal":
				draw_rect(hole.grow(4), c2, false, 6.0)
				draw_rect(hole, c1)
				draw_circle(hole.position + Vector2(30, 26), 12.0, c2)
				draw_circle(hole.position + Vector2(30, 26), 8.0, glass)
				draw_rect(Rect2(hole.position + Vector2(0, 70), Vector2(60, 16)), c2)
			"corredera":
				draw_rect(Rect2(hole.position + Vector2(-4, -8), Vector2(110, 5)), c1)
				var leaf := Rect2(hole.position + Vector2(34, -2), Vector2(60, 88))
				draw_rect(leaf, glass)
				draw_rect(leaf, c1, false, 5.0)
				draw_line(Vector2(leaf.position.x + 40, leaf.position.y + 30), Vector2(leaf.position.x + 50, leaf.position.y + 30), c1, 4.0)
			"cortina":
				for k in 8:
					var x := hole.position.x + 2 + k * 7.3
					draw_rect(Rect2(Vector2(x, hole.position.y + 3), Vector2(5, 82)), c1 if k % 2 == 0 else c2)
				draw_rect(Rect2(hole.position + Vector2(-2, 0), Vector2(64, 4)), Color("5a5f66"))

	## Pastilla oscura arriba a la izquierda con el tamaño: distingue las habitaciones hechas.
	## Vista en planta. Las mesas y sus sillas usan las posiciones reales de cada plantilla.
	func _draw_plan() -> void:
		var dims := RoomPresets.size_of(data) if not data.is_empty() else Vector2i(5, 3)
		var step := minf(146.0 / dims.x, 90.0 / dims.y)
		var area := Rect2((size - Vector2(dims) * step) * 0.5 + Vector2(9, 0), Vector2(dims) * step)
		draw_rect(area.grow(4), Color("fffaf2"))
		draw_rect(area, tint)
		for i in range(1, dims.x):
			var p := area.position + Vector2(i * step, 0)
			draw_line(p, p + Vector2(0, area.size.y), Color(1, 1, 1, 0.38), 1.4)
		for i in range(1, dims.y):
			var p := area.position + Vector2(0, i * step)
			draw_line(p, p + Vector2(area.size.x, 0), Color(1, 1, 1, 0.38), 1.4)
		var ink := Color("315158")
		if id == "galeria" or id == "reforma":
			draw_rect(area, ink, false, 3)
			draw_rect(area.grow(-4), Color.WHITE, false, 2)
		if id == "terraza":
			draw_line(area.position, area.position + Vector2(area.size.x, 0), ink, 4)
			for i in 3:
				draw_circle(area.position + Vector2(10 + 12 * i, 9), 8, Color("477d54"))
		if data.is_empty():
			var tool := "sun" if id == "terraza" else ("window" if id == "galeria" else ("rooms" if id == "reforma" else "table"))
			draw_texture_rect(UiStyle.icon(tool), Rect2(area.get_center() - Vector2(20, 20), Vector2(40, 40)), false, ink)
		for item in data.get("equipo", []):
			var center := area.position + Vector2(float(item[1]) + 0.5, float(item[2]) + 0.5) * step
			var seats := int(GameData.muebles[item[0]].get("plazas", 0))
			if seats == 0:
				draw_circle(center, step * 0.58, Color("d65e40"))
				draw_circle(center, step * 0.36, Color("fff4df"))
				continue
			for off in RestaurantLayout.SEAT_OFFSETS[seats]:
				draw_circle(center + Vector2(RestaurantLayout.rotate_cell(off, int(item[3]))) * step * 0.73, step * 0.23, ink)
			draw_circle(center, step * 0.56, Color("b97543"))
			draw_circle(center, step * 0.46, Color("fff6db"))

	func _draw_badge() -> void:
		if badge == "":
			return
		var font := UiStyle.font(800)
		var w := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 20.0
		var box := Rect2(Vector2(8, 8), Vector2(w, 30))
		draw_style_box(_pill(), box)
		draw_string(font, box.position + Vector2(10, 22), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)

	static func _pill() -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(UiStyle.NAVY, 0.85)
		sb.set_corner_radius_all(15)
		return sb

	## Ilustración de la habitación (ui/art/habitaciones/<id>.svg), o null si no la tiene:
	## entonces se dibuja el recuadro de color con el nombre.
	static func _room_art(room_id: String) -> Texture2D:
		var path := ROOM_ART % room_id
		return load(path) if ResourceLoader.exists(path) else null

	## Dibuja la textura cubriendo toda la miniatura (recortando lo que sobre, sin deformarla).
	func _draw_cover(tex: Texture2D) -> void:
		var tex_size := tex.get_size()
		var k := maxf(size.x / tex_size.x, size.y / tex_size.y)
		var shown := size / k
		var src := Rect2((tex_size - shown) / 2.0, shown)
		draw_texture_rect_region(tex, Rect2(Vector2.ZERO, size), src)

	func _draw_ornament(c: Vector2) -> void:
		match id:
			"aplique":
				draw_rect(Rect2(c + Vector2(-8, -6), Vector2(16, 30)), Color("37474f"))
				for r in [34.0, 24.0, 15.0]:
					draw_circle(c + Vector2(0, -14), r, Color(1.0, 0.85, 0.55, 0.22))
				draw_rect(Rect2(c + Vector2(-14, -28), Vector2(28, 26)), Color("ffd9a0"))
			"estante_plantas":
				draw_rect(Rect2(c + Vector2(-60, 10), Vector2(120, 10)), Color("a8764a"))
				for i in 3:
					var x := -40.0 + i * 40.0
					draw_rect(Rect2(c + Vector2(x - 12, -10), Vector2(24, 20)), Color("f3efe7") if i != 1 else Color("c46a3c"))
					draw_circle(c + Vector2(x, -18), 15.0, Color("5d9e4f") if i % 2 == 0 else Color("8cc063"))
			"planta_colgante":
				draw_rect(Rect2(c + Vector2(-16, -44), Vector2(32, 22)), Color("f3efe7"))
				for i in 7:
					var x := -30.0 + i * 10.0
					draw_line(c + Vector2(x * 0.4, -24), c + Vector2(x, 30 - (i % 3) * 14), Color("4f8f3f"), 4.0)
					draw_circle(c + Vector2(x, 30 - (i % 3) * 14), 6.0, Color("8cc063"))
			"neon":
				draw_rect(Rect2(c + Vector2(-62, -22), Vector2(124, 44)), Color("2b2f3a"))
				draw_string(ThemeDB.fallback_font, c + Vector2(-50, 9), "ABIERTO", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("ff6fb5"))
			_:
				var tex := FinishTextures.art_texture(id)
				var rect := Rect2(c - Vector2(55, 41), Vector2(110, 82))
				match id:
					"fotos":
						rect = Rect2(c - Vector2(75, 56), Vector2(150, 112))
					"espejo":
						draw_rect(Rect2(c - Vector2(40, 52), Vector2(80, 104)), Color("c9a15a"))
						rect = Rect2(c - Vector2(34, 46), Vector2(68, 92))
					"reloj":
						rect = Rect2(c - Vector2(48, 36), Vector2(96, 72))
					_:
						draw_rect(Rect2(c - Vector2(62, 47), Vector2(124, 94)), Color("5e3a1c"))
				draw_texture_rect(tex, rect, false)


## Lo que aporta un equipo de cocina, en pocas palabras.
static func _kitchen_benefit(def: Dictionary) -> String:
	if def.get("objeto", "") == "cafetera":
		return "Sala, barra o cocina"
	var parts: PackedStringArray = []
	var tags: Array = def.get("equipo", [])
	if not tags.is_empty():
		parts.append(", ".join(tags))
	if int(def.get("capacidad", 0)) > 0:
		parts.append("+%d plato" % int(def["capacidad"]))
	if float(def.get("rapidez", 0.0)) > 0.0:
		parts.append("−%d %% tiempo" % roundi(float(def["rapidez"]) * 100.0))
	if float(def.get("limpieza", 0.0)) != 0.0:
		parts.append(("limpieza %+d" % int(def["limpieza"])).replace("-", "−"))
	if def.has("aguanta_caliente"):
		parts.append("caliente +%d %%" % roundi((float(def["aguanta_caliente"]) - 1.0) * 100.0))
	return " · ".join(parts)


static func _benefit(def: Dictionary) -> String:
	if def.get("categoria", "") == "cocina":
		return _kitchen_benefit(def)
	if def.get("tipo", "") == "mesa":
		var text := "%d pl. · cómoda %d" % [int(def["plazas"]), int(def.get("comodidad", 50))]
		if float(def.get("ambiente", 0)) > 0.0:
			text += " · +%d" % int(def["ambiente"])
		return text
	var parts: PackedStringArray = []
	if int(def.get("espera", 0)) > 0:
		parts.append("espera %d" % int(def["espera"]))
	if def.get("estacion", false):
		parts.append("camareros")
	if float(def.get("limpieza", 0.0)) > 0.0:
		parts.append("limpieza +%d" % int(def["limpieza"]))
	var amb := int(def.get("ambiente", 0))
	if amb != 0:
		parts.append("amb %+d (%d)" % [amb, int(def.get("radio", RestaurantLayout.DEFAULT_RADIUS))])
	return " · ".join(parts) if not parts.is_empty() else "Ambiente +0"


## Muebles de una pestaña: de la gama básica a la premium y, dentro, por precio.
static func _sorted_ids(layout: RestaurantLayout, tab: String) -> Array:
	var ids := []
	for id in layout.catalog:
		if layout.catalog[id].get("categoria", "") == tab:
			ids.append(id)
	var rank := { "B": 0, "E": 1, "P": 2 }
	ids.sort_custom(func(a, b):
		var da: Dictionary = layout.catalog[a]
		var db: Dictionary = layout.catalog[b]
		var ra: int = rank.get(da.get("gama", "E"), 1)
		var rb: int = rank.get(db.get("gama", "E"), 1)
		if ra != rb:
			return ra < rb
		return float(da.get("precio", 0)) < float(db.get("precio", 0)))
	return ids


## Miniatura con la gama (B/E/P) en una esquina y el estilo (colección) en la otra.
const THUMB_SIZE := Vector2(220, 116)


func _catalog_thumb(def: Dictionary, thumb: Control) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = thumb.custom_minimum_size
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(thumb)
	var gama: String = def.get("gama", "")
	if GAMAS.has(gama):
		holder.add_child(_chip(GAMAS[gama], GAMA_COLORS[gama], Color.WHITE, true))
	var col: Dictionary = build.sim.layout.collections.get(def.get("coleccion", ""), {})
	if not col.is_empty():
		var main := Color(col["colores"][0])
		var fg := Color.WHITE if main.get_luminance() < 0.6 else INK
		holder.add_child(_chip(col["nombre"], main, fg, false))
	if build.sim.layout.catalog.has(def.get("id", "")) and not def.get("techo", false):
		var fp := build.sim.layout.footprint(def["id"], Vector2i.ZERO, 0)
		var bounds := Rect2i(0, 0, 1, 1)
		for cell in fp["solid"] + fp["seats"]:
			bounds = bounds.merge(Rect2i(cell, Vector2i.ONE))
		var span := _chip("%d×%d" % [bounds.size.x, bounds.size.y], Color(INK, 0.84), Color.WHITE, false)
		span.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		span.grow_vertical = Control.GROW_DIRECTION_BEGIN
		holder.add_child(span)
	return holder


func _chip(text: String, bg: Color, fg: Color, left: bool) -> Control:
	var chip := PanelContainer.new()
	var style := UiStyle.box(bg, 12, 0)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	chip.add_theme_stylebox_override("panel", style)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(UiStyle.label(text, 14, fg, 800))
	chip.set_anchors_preset(Control.PRESET_TOP_LEFT if left else Control.PRESET_TOP_RIGHT)
	if not left:
		chip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	return chip


## Miniaturas ya dibujadas (id del mueble -> imagen): se dibujan una vez y se guardan.
static var _thumb_cache := {}


## Miniatura con el mueble en 3D, vista como en el juego. Se dibuja una sola vez en una
## escena aparte y se guarda como imagen: antes cada miniatura era una vista 3D que se
## volvía a dibujar en cada fotograma (cientos de piezas más con el panel abierto).
func _thumbnail(def: Dictionary) -> Control:
	var key: String = def.get("id", "")
	var rect := TextureRect.new()
	rect.custom_minimum_size = THUMB_SIZE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _thumb_cache.has(key):
		rect.texture = _thumb_cache[key]
		return rect
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.size = Vector2i(THUMB_SIZE)
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	rect.add_child(viewport)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55, -30, 0)
	viewport.add_child(light)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.9, 0.95)
	env.environment.ambient_light_energy = 0.6
	viewport.add_child(env)
	var model := FurnitureModels.build(def)
	viewport.add_child(model)
	var wide: bool = def.get("huella", [[0, 0]]).size() > 1
	var center := Vector3(0.5 if wide else 0.0, 0.45, 0.0)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.3 if def.get("tipo", "") == "mesa" or wide else 1.6
	cam.rotation_degrees = Vector3(-35.264, 45, 0)
	cam.position = center + cam.basis.z * 10.0
	viewport.add_child(cam)
	# Mientras tanto se ve la vista misma; en cuanto se ha dibujado se cambia por su imagen.
	rect.texture = viewport.get_texture()
	_keep_thumbnail.call_deferred(key, viewport, rect)
	return rect


func _keep_thumbnail(key: String, viewport: SubViewport, rect: TextureRect) -> void:
	# Dos fotogramas: el de la vista dibujada (UPDATE_ONCE) y uno de margen.
	for i in 2:
		await RenderingServer.frame_post_draw
	if not is_instance_valid(viewport):
		return
	if not _thumb_cache.has(key):
		var img := viewport.get_texture().get_image()
		if img != null and not img.is_empty():
			_thumb_cache[key] = ImageTexture.create_from_image(img)
	if is_instance_valid(rect) and _thumb_cache.has(key):
		rect.texture = _thumb_cache[key]
	viewport.queue_free()


## Si hay un dibujo, el botón inferior lo confirma. Salir con «Listo» ya no
## puede borrar por accidente una zona que el jugador acaba de dibujar.
func _finish_pressed() -> void:
	if build.pending:
		if build.plan_ok():
			build.accept_plan()
		return
	done.emit()


## Pone al día la barra de acciones y la tarjeta elegida según lo que pasa en BuildMode.
func _refresh() -> void:
	if build == null or _buttons == null:
		return
	visible = build.active
	if not visible and _review != null:
		_close_review("")
	if not visible or build.mode != BuildMode.Mode.NADA:
		_route.clear()
	queue_redraw()
	_finish.text = "Listo"
	_finish.disabled = build.dragging
	if build.pending:
		var removing := (build.mode == BuildMode.Mode.HABITACION and build.room_type == "") \
				or (build.mode == BuildMode.Mode.TABIQUE and build.wall_draft.removing(build.inner_tool))
		_finish.text = "Derribar" if removing else "Aplicar"
		_finish.disabled = not build.plan_ok()
	_plan_toggle.text = "Vista 3D" if build.camera.plan_view else "Plano"
	if visible and not _was_visible:
		_frame_local.call_deferred()
	_was_visible = visible
	var editing := build.edit_id if build.editing_room() else 0
	if editing != _framed_room:
		_framed_room = editing
		if editing != 0:
			_set_collapsed(true)
			_frame_room.call_deferred()
		elif visible:
			_set_collapsed(false)
			_frame_local.call_deferred()
	# Al arreglar o estropear una habitación, la tarjeta de revisar cambia de sitio y de cuenta.
	if visible and _tab == "habitaciones" and RoomReview.pending(build.sim).size() != _wrong_rooms:
		_show_tab(_tab)
	if visible and _tab == "tabiques" and _walls_free != build.sim.free_build:
		for child in _cards.get_children():
			_cards.remove_child(child)
			child.queue_free()
		_card_buttons.clear()
		_wall_cards()
	_free_toggle.set_pressed_no_signal(build.sim.free_build)
	_ambience_toggle.set_pressed_no_signal(build.show_ambience)
	for key in _card_buttons:
		var chosen := _is_chosen(key)
		_style_card(_card_buttons[key], chosen)
	for child in _buttons.get_children() + _float.get_children():
		child.get_parent().remove_child(child)
		child.queue_free()
	var text := build.message
	var color := INK
	match build.mode:
		BuildMode.Mode.NADA:
			if _tab == "tabiques" and build.camera.plan_view and not build.show_ambience:
				_coverage_legend()
			if not _route.is_empty():
				_button("Ocultar recorrido", Color.TRANSPARENT, UiStyle.MUTED, _clear_route, "close")
			elif build.show_ambience:
				var labels := { "ambiente": "Ambiente", "ruido": "Ruido", "temperatura": "Temperatura" }
				for key in labels:
					_choice(labels[key], build.ambience_layer == key, build.set_show_ambience.bind(true, key))
				match build.ambience_layer:
					"ruido": text = "Local lleno · ruido de 0 a 100 · molesta por encima de %d" % int(build.sim.conditions.cfg.get("umbral_ruido", 50))
					"temperatura": text = "Local lleno · confort entre %d y %d de 100" % [int(build.sim.conditions.cfg.get("umbral_frio", 32)), int(build.sim.conditions.cfg.get("umbral_calor", 68))]
					_: text = "Ambiente de cada mesa y taburete de 0 a 100"
			if _tab == "salas" and text == "":
				text = "Coloca un conjunto o dibuja tu propia terraza junto a la calle o al fondo."
		BuildMode.Mode.COLOCANDO:
			var moving := build.uid != -1
			var price := 0.0 if build.sim.free_build or moving else build.sim.furniture_price(build.tipo)
			if build.problem != "":
				text = "%s: %s" % [build.display_name(), build.problem]
				color = UiStyle.RED
			elif text == "":
				if moving:
					var value := build.removal_value()
					text = "%s · arrastra para moverlo · ✓ dejarlo · ✗ venderlo%s" % [build.display_name(), "" if value <= 0.0 else " (+%d €)" % int(value)]
				else:
					var hint := "arrastra o toca el suelo"
					match build.tipo:
						"barra_bar": hint = "deja sitio para servir en mesa o en taburete"
						"taburete": hint = "junto al mostrador para comer y beber"
						"fogoncillo_bar": hint = "deja libre la casilla de delante para cocinar"
						"lavavasos": hint = "deja sitio delante para cargar los vasos"
					text = "%s · %s · %s" % [build.display_name(), "%d €" % int(price) if price > 0.0 else "gratis", hint]
				var reach := "" if build.tipo == "barra_bar" else build.reach_summary()
				if reach != "":
					text += " · " + reach
				if moving:
					var table := build.sim.layout.table_for(build.uid)
					if table != null:
						text = "%s · ambiente %d · cómoda %d%s" % [build.display_name(), roundi(table.ambience), roundi(table.comfort), _notes_text(table)]
			_round("rotate", Color.WHITE, INK, build.turn)
			_round("close", RED, Color.WHITE, build.remove)
			var ok := _round("check", GREEN, Color.WHITE, build.confirm)
			ok.disabled = build.problem != ""
			_variant_swatches()
			if moving:
				_button("Copiar", UiStyle.SOFT, INK, build.duplicate_piece, "plus")
				_button("Cancelar", Color(0, 0, 0, 0), UiStyle.MUTED, build.cancel)
			if build.problem != "" and not build.problem.contains("dinero"):
				_button("Encajar", UiStyle.SOFT, INK, build.snap_piece, "target")
		BuildMode.Mode.PINTANDO:
			if text == "":
				var def: Dictionary = build.sim.layout.floor_catalog.get(build.floor_material, {})
				text = "Arrastra o toca dos esquinas para pintar." if build.brush == "rect" else "%s · Toca el suelo para pintarlo." % def.get("nombre", "Suelo")
			for brush in [["casilla", "Casilla"], ["3x3", "3 × 3"], ["zona", "Zona entera"], ["rect", "Rectángulo"]]:
				_choice(brush[1], build.brush == brush[0], build.set_brush.bind(brush[0]))
			if build.pending:
				_plan_buttons()
				color = INK if build.plan_ok() else RED
			_button("Cerrar", Color(0, 0, 0, 0), UiStyle.MUTED, build.cancel, "close")
		BuildMode.Mode.PARED:
			if build.wall_part == "puerta":
				if text == "":
					var def: Dictionary = DoorStyles.catalog(build.sim.layout).get(build.wall_id, {})
					text = "%s: toca una puerta, o la de la calle, para cambiarla." % def.get("nombre", "Puerta")
			else:
				if text == "":
					text = "Toca una pared para cambiarla."
				for scope in [["tramo", "Un tramo"], ["pared", "Pared entera"]]:
					_choice(scope[1], build.wall_scope == scope[0], build.set_wall_scope.bind(scope[0]))
				if build.wall_part == "estilo":
					_choice("Habitación", build.wall_scope == "cuarto", build.set_wall_scope.bind("cuarto"))
			_button("Cerrar", Color(0, 0, 0, 0), UiStyle.MUTED, build.cancel, "close")
		BuildMode.Mode.TABIQUE:
			if text == "":
				text = build.wall_draft.hint(build.inner_tool, LotPlan.is_lot(build.sim.layout))
			if not build.pending and build.sim.layout.walls.is_empty() and build.inner_tool in ["puerta", "mover", "quitar"]:
				text = "El solar aún no tiene muros ni vallas. Dibuja un tramo para empezar."
			_wall_choices()
			if build.can_choose_door():
				_button("Otro tramo" if build.inner_tool == "mover" else "Puerta", Color(0, 0, 0, 0), INK, build.next_door, "chevron_right")
			if build.pending:
				_plan_buttons()
				color = INK if build.plan_ok() else UiStyle.RED
			_button("Cerrar", Color(0, 0, 0, 0), UiStyle.MUTED, build.cancel, "close")
		BuildMode.Mode.HABITACION:
			if text == "":
				if build.room_type == "__equipar":
					text = "Toca una habitación para equiparla con lo básico."
				elif build.room_type != "":
					text = "Arrastra para dibujar la habitación (o toca dos esquinas)."
				else:
					text = "Toca la habitación que quieras derribar."
			if build.preset_id != "":
				_button("Girar", Color(0, 0, 0, 0), INK, build.turn_preset, "rotate")
			if build.room_type in [RoomStamp.FREE, RoomStamp.OPEN]:
				_choice("Con muros", build.room_type == RoomStamp.FREE, build.set_partitioned.bind(true))
				_choice("Sin muros", build.room_type == RoomStamp.OPEN, build.set_partitioned.bind(false))
			if build.editing_room() and RoomRemodel.can_change_enclosure(RoomRemodel.room_by_id(build.sim.layout, build.edit_id)):
				for option in [["comedor", "Sala"], ["terraza", "Terraza"], ["galeria", "Acristalada"]]:
					var current := build.edit_type if build.edit_type in RoomRemodel.DINING else "comedor"
					_choice(option[1], current == option[0], build.change_enclosure.bind(option[0]))
			if build.can_choose_door():
				_button("Puerta", Color(0, 0, 0, 0), INK, build.next_door, "chevron_right")
			if build.editing_room():
				_button("Aplicar", GREEN, Color.WHITE, build.accept_plan, "check").disabled = not build.plan_ok()
				color = INK if build.plan_ok() or build.room_unchanged() else RED
			elif build.pending:
				_plan_buttons()
				color = INK if build.plan_ok() else UiStyle.RED
			_button("Cerrar", Color(0, 0, 0, 0), UiStyle.MUTED, build.cancel, "close")
		BuildMode.Mode.PUERTA:
			if text == "":
				text = "Toca en la fachada dónde quieres la puerta."
			if build.pending:
				_plan_buttons()
				color = INK if build.plan_ok() else UiStyle.RED
			_button("Cerrar", Color(0, 0, 0, 0), UiStyle.MUTED, build.cancel, "close")
		BuildMode.Mode.AMPLIAR:
			if build.can_drag_walls():
				if build.exp_dw > 0 or build.exp_dh > 0:
					var problem := build.expansion_problem()
					var quote := build.sim.expansion_quote(build.exp_dw, build.exp_dh)
					var parts: Array[String] = []
					if build.exp_dw > 0:
						parts.append("+%d columna%s" % [build.exp_dw, "" if build.exp_dw == 1 else "s"])
					if build.exp_dh > 0:
						parts.append("+%d fila%s" % [build.exp_dh, "" if build.exp_dh == 1 else "s"])
					if text == "":
						text = "Ampliar %s · %d casillas · %d €" % [" y ".join(parts), int(quote["casillas"]), int(quote["precio"])]
						if problem != "":
							text = problem
							color = UiStyle.RED
					_round("close", RED, Color.WHITE, build.discard_expansion)
					var ok := _round("check", GREEN, Color.WHITE, build.accept_expansion)
					ok.disabled = problem != ""
				elif text == "":
					text = "Arrastra una flecha azul hacia fuera para agrandar el local."
			elif text == "":
				text = "Para ampliar el local necesitas una licencia de obras."
	_room_sizes()
	if build.can_undo():
		_button("Deshacer", UiStyle.SOFT, INK, build.undo, "chevron_left")
	if build.can_redo():
		_button("Rehacer", UiStyle.SOFT, INK, build.redo, "chevron_right")
	_float.visible = _float.get_child_count() > 0
	var expanding := build.can_drag_walls()
	for axis in _handles:
		_handles[axis].visible = expanding if axis in ["x", "y"] else build.editing_room()
	_message.text = text
	_message.add_theme_color_override("font_color", color)
	_actions.visible = text != "" or _buttons.get_child_count() > 0
	# La barra de acciones se recoloca centrada, justo encima del catálogo.
	_place_actions.call_deferred()


## Muestras redondas con los colores del mueble que se coloca (si tiene varios).
func _variant_swatches() -> void:
	var list := build.variants()
	if list.size() < 2:
		return
	var current := build.current_variant()
	# La muestra enseña la parte que más cambia de una variante a otra.
	var key := ""
	var most := 0
	for slot in list[0]["colores"]:
		var seen := {}
		for v in list:
			seen[v["colores"].get(slot, "")] = true
		if seen.size() > most:
			most = seen.size()
			key = slot
	for v in list:
		var colors: Dictionary = v["colores"]
		var main := Color(colors.get(key, colors.values()[0]))
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(60, 60)
		b.tooltip_text = v["nombre"]
		var chosen: bool = v["id"] == current
		for state in ["normal", "focus", "hover", "pressed"]:
			var style := UiStyle.box(main, 30, 0, false, INK if chosen else Color.WHITE, 6 if chosen else 4)
			b.add_theme_stylebox_override(state, style)
		b.pressed.connect(build.set_variant.bind(v["id"]), CONNECT_DEFERRED)
		_buttons.add_child(b)


## Lo que más suma y resta al ambiente de una mesa, en pocas palabras.
static func _notes_text(table: RestaurantLayout.Table) -> String:
	var parts: PackedStringArray = []
	for n in table.ambience_notes.slice(0, 3):
		parts.append("%s %+d" % [n[0], roundi(n[1])])
	return "" if parts.is_empty() else " (" + ", ".join(parts) + ")"


## Tamaño de la habitación: libre (dibujarla) o un cuadrado fijo que se encaja con un toque.
## Van en la hoja de abajo, junto a las pestañas. Los tamaños que no llegan al mínimo de la
## habitación o no caben en el local, apagados.
func _room_sizes() -> void:
	for child in _size_row.get_children():
		_size_row.remove_child(child)
		child.queue_free()
	var shown := build.mode == BuildMode.Mode.HABITACION and build.room_type not in ["", "__equipar", BuildMode.EDIT_ROOM] and build.preset_id == ""
	_size_row.visible = shown
	if not shown:
		return
	var caption := UiStyle.label("Tamaño", 20, UiStyle.MUTED, 800)
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_size_row.add_child(caption)
	for n in [0] + RoomStamp.SIZES:
		var on: bool = build.room_size == n
		var b := UiStyle.button("Libre" if n == 0 else "%d×%d" % [n, n], "azul" if on else "claro",
				Callable(), Vector2(84 if n == 0 else 76, 64), 21)
		b.pressed.connect(build.set_room_size.bind(n), CONNECT_DEFERRED)
		b.disabled = n > 0 and not RoomStamp.size_fits(build.sim.layout, build.room_type, n)
		_size_row.add_child(b)


## Aspa roja y tic verde del plano dibujado.
func _plan_buttons() -> void:
	_round("close", RED, Color.WHITE, build.discard_plan)
	var ok := _round("check", GREEN, Color.WHITE, build.accept_plan)
	ok.disabled = not build.plan_ok()


## ¿Es esta tarjeta la herramienta elegida ahora?
func _is_chosen(key: String) -> bool:
	if build.mode == BuildMode.Mode.PUERTA and key == "t:puerta":
		return true
	if key.begins_with("m:"):
		return build.mode == BuildMode.Mode.COLOCANDO and build.uid == -1 and build.tipo == key.substr(2)
	if key.begins_with("f:"):
		return build.mode == BuildMode.Mode.PINTANDO and build.floor_material == key.substr(2)
	if key.begins_with("t:"):
		if build.mode == BuildMode.Mode.TABIQUE and build.inner_tool in ["cubrir", "descubrir"]:
			return key == ("t:edificio" if build.inner_tool == "cubrir" else "t:patio")
		return build.mode == BuildMode.Mode.TABIQUE and build.inner_tool == key.substr(2)
	if key.begins_with("hh:"):
		return build.mode == BuildMode.Mode.HABITACION and build.preset_id == key.substr(3)
	if key.begins_with("h:"):
		if _tab == "tabiques" and build.mode == BuildMode.Mode.HABITACION and build.room_type == RoomStamp.OPEN:
			return key == "h:" + RoomStamp.FREE
		return build.mode == BuildMode.Mode.HABITACION and build.preset_id == "" and build.room_type == key.substr(2)
	if key == "fa:puerta":
		return build.mode == BuildMode.Mode.PUERTA
	if key.begins_with("fa:"):
		var bits := key.split(":")
		return build.sim.facade.parts.get(bits[1], "-") == bits[2] and bits[2] != ""
	if key.begins_with("p:"):
		var parts := key.split(":")
		return build.mode == BuildMode.Mode.PARED and build.wall_part == parts[1] and build.wall_id == parts[2]
	return false


## Interruptor: se enciende y se apaga con cada toque.
func _toggle(text: String, on: bool, action: Callable) -> void:
	var b := _button(text, BLUE if on else UiStyle.SOFT, Color.WHITE if on else INK, func(): action.call(not on), "check" if on else "")
	b.custom_minimum_size = Vector2(150, 66)


func _choice(text: String, on: bool, action: Callable) -> void:
	var b := _button(text, BLUE if on else UiStyle.SOFT, Color.WHITE if on else INK, action)
	b.custom_minimum_size = Vector2(140, 66)


func _place_actions() -> void:
	var max_width := get_viewport().get_visible_rect().size.x - _buttons.get_combined_minimum_size().x - 110
	var needed := UiStyle.font(800).get_string_size(_message.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 8.0
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if needed > max_width else TextServer.AUTOWRAP_OFF
	_message.custom_minimum_size.x = minf(needed, maxf(180, max_width))
	_message.size = _message.custom_minimum_size
	_actions.reset_size()
	var width := _actions.get_combined_minimum_size().x
	_actions.offset_left = -width / 2.0
	_actions.offset_right = width / 2.0
	_actions.offset_bottom = -_bottom.size.y - 14.0
	_actions.offset_top = _actions.offset_bottom - _actions.get_combined_minimum_size().y


func _button(text: String, bg: Color, fg: Color, action: Callable, icon_name: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 66)
	b.add_theme_font_override("font", UiStyle.font(800))
	b.add_theme_font_size_override("font_size", 24)
	if icon_name != "":
		b.icon = UiStyle.icon(icon_name)
		b.add_theme_constant_override("icon_max_width", 28)
		b.add_theme_constant_override("h_separation", 10)
	_style(b, bg, fg)
	b.pressed.connect(action, CONNECT_DEFERRED)
	_buttons.add_child(b)
	return b


## Tarjeta del catálogo: blanca; la elegida, con borde verde.
func _style_card(b: Button, chosen: bool) -> void:
	var normal := UiStyle.box(PAPER, 22, 0, true, Color("ebe6dc"), 2)
	normal.shadow_color = Color(0.25, 0.2, 0.1, 0.08)
	normal.shadow_size = 6
	normal.shadow_offset = Vector2(0, 3)
	if chosen:
		normal = UiStyle.box(Color("eef5ff"), 22, 0, true, BLUE, 4)
		normal.shadow_color = Color(BLUE, 0.3)
		normal.shadow_size = 10
		normal.shadow_offset = Vector2(0, 3)
	var hover := normal.duplicate() as StyleBoxFlat
	if not chosen:
		hover.border_color = Color("d9d2c4")
		hover.shadow_size = 9
	for state in ["normal", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, normal)
	for state in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, hover)


func _style(b: Button, bg: Color, fg: Color, radius: int = 22, border: Color = Color(0, 0, 0, 0)) -> void:
	for state in ["normal", "focus", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = bg
		if state == "hover" and bg.a > 0.0:
			style.bg_color = bg.lightened(0.08)
		elif state == "pressed" and bg.a > 0.0:
			style.bg_color = bg.darkened(0.1)
		elif state == "disabled":
			style.bg_color = Color(bg, bg.a * 0.45)
		style.set_corner_radius_all(radius)
		style.content_margin_left = 18
		style.content_margin_right = 18
		if border.a > 0.0:
			style.border_color = border
			style.set_border_width_all(4)
		b.add_theme_stylebox_override(state, style)
	for name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(name, fg)
	b.add_theme_color_override("font_disabled_color", Color(fg, 0.45))
	b.add_theme_color_override("icon_disabled_color", Color(fg, 0.45))


static func _rounded(color: Color, radius: int, padding: int, shadow: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding + 8
	style.content_margin_right = padding + 8
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	if shadow:
		style.shadow_color = Color(0, 0, 0, 0.25)
		style.shadow_size = 12
	return style
