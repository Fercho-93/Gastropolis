class_name MainMenu
extends Control
## Menú principal: es lo primero al abrir el juego (sin pantalla de presentación).
## Estilo editorial (ver Editorial), como las pantallas de partida nueva: a la izquierda el
## nombre del juego en grande; a la derecha, las opciones como una lista entre líneas finas:
##  - Continuar: sigue por el guardado más reciente (solo si hay alguno).
##  - Nueva partida: a elegir barrio y local.
##  - Cargar partida: la lista de partidas y sus guardados (SaveBrowser).
## La lista se rehace cada vez que cambia lo guardado (SaveLibrary.changed): si se borran
## todas las partidas, «Continuar» desaparece al momento.

const NEW_GAME_SCENE := "res://scenes/start/start_screen.tscn"
const TITLE := "Gastrópolis"
const TAGLINE := "Tu restaurante, tu barrio."

var _browser: SaveBrowser
var _menu: VBoxContainer
var _last: Label
var _rows: Array = []
var _actions: Array = []  # lo que hace cada fila (Callable), o null si no se puede
var _selected := -1


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Editorial.add_paper(self)
	var page := Editorial.add_page(self)
	# Cabecera fina, como en las pantallas de partida nueva.
	var top := HBoxContainer.new()
	page.add_child(top)
	var brand := Editorial.caps(TITLE, Editorial.INK)
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(brand)
	top.add_child(Editorial.caps("Un juego de restaurantes"))
	Editorial.space(page, 22)
	page.add_child(Editorial.hairline())

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 0)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(columns)

	# Izquierda: el nombre del juego, abajo, como la portada de un libro.
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 0)
	left.alignment = BoxContainer.ALIGNMENT_END
	columns.add_child(left)
	left.add_child(Editorial.label(TITLE, Editorial.serif(), 190, Editorial.INK))
	left.add_child(Editorial.label(TAGLINE, Editorial.sans(400), 28, Editorial.MUTED))
	Editorial.space(left, 40)

	Editorial.space(columns, 0, 100)

	# Derecha: las opciones, también abajo.
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(640, 0)
	right.add_theme_constant_override("separation", 0)
	right.alignment = BoxContainer.ALIGNMENT_END
	columns.add_child(right)
	_last = Editorial.caps("")
	right.add_child(_last)
	Editorial.space(right, 18)
	right.add_child(Editorial.hairline())
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 0)
	right.add_child(_menu)
	Editorial.space(right, 40)

	Game.library.changed.connect(_on_saves_changed)
	_build_menu()
	Editorial.fade_in(self, 0.6)


func _on_saves_changed() -> void:
	_build_menu.call_deferred()


## Pone las opciones según lo que haya guardado.
func _build_menu() -> void:
	for child in _menu.get_children():
		_menu.remove_child(child)
		child.queue_free()
	_rows.clear()
	_actions.clear()
	_selected = -1
	var latest := Game.latest_save()
	var has_saves := not latest.is_empty()
	if has_saves:
		_last.text = ("Última partida  ·  %s" % latest["nombre"]).to_upper()
		_add_option("Continuar", "Día %d  ·  %s  ·  %s €" % [latest["dia"], latest["hora"], HUD.format_money(latest["dinero"])],
				func(): Game.load_save(latest["ruta"]))
	else:
		_last.text = "Bienvenido".to_upper()
	_add_option("Nueva partida", "Elegir barrio y local", func(): _leave_to(NEW_GAME_SCENE))
	_add_option("Cargar partida", "Tus partidas guardadas" if has_saves else "Aún no hay ninguna",
			_open_browser if has_saves else Callable())
	_select(0)


func _add_option(title: String, detail: String, action: Callable) -> void:
	var row := Editorial.ListRow.new(_rows.size(), title, detail, Color(0, 0, 0, 0), 118, 60, false)
	row.set_unavailable(not action.is_valid())
	row.chosen.connect(_activate)
	row.mouse_entered.connect(func(): _select(row.index))
	_menu.add_child(row)
	_menu.add_child(Editorial.hairline())
	_rows.append(row)
	_actions.append(action)


func _select(i: int) -> void:
	if i == _selected or i < 0 or i >= _rows.size():
		return
	if _selected >= 0:
		_rows[_selected].set_selected(false)
	_selected = i
	_rows[i].set_selected(true)


## Un toque en una opción la marca y la hace.
func _activate(i: int) -> void:
	_select(i)
	var action: Callable = _actions[i]
	if action.is_valid():
		action.call()


## Funde a papel y cambia de pantalla.
func _leave_to(scene: String) -> void:
	var veil := ColorRect.new()
	veil.color = Color(Editorial.PAPER, 0.0)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	var t := veil.create_tween()
	t.tween_property(veil, "color:a", 1.0, 0.22)
	t.tween_callback(func(): get_tree().change_scene_to_file(scene))


func _open_browser() -> void:
	if is_instance_valid(_browser):
		return
	_browser = SaveBrowser.new()
	add_child(_browser)


func _unhandled_input(event: InputEvent) -> void:
	if _rows.is_empty() or is_instance_valid(_browser):
		return
	var n := _rows.size()
	if event.is_action_pressed("ui_up"):
		_select((maxi(_selected, 0) - 1 + n) % n)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_down"):
		_select((maxi(_selected, 0) + 1) % n)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") and _selected >= 0:
		_activate(_selected)
		get_viewport().set_input_as_handled()
