class_name BuildMode
extends Node3D
## Modo construcción: con el juego en pausa se compran, colocan, giran, mueven y venden
## muebles. Muestra un "fantasma" del mueble y sus casillas en verde (se puede) o rojo (no
## se puede, con el motivo). La interfaz (BuildPanel) solo llama a estas funciones.
##
## Decorar: tocar un mueble lo levanta; se arrastra con el dedo, se gira y se acepta con el
## tic verde (o se quita con el aspa roja). Construir: las habitaciones y paredes se dibujan
## arrastrando y quedan como plano hasta aceptarlas; ampliar el local se hace arrastrando
## las flechas de sus paredes (con licencia de obras).

signal changed
## Una obra hecha que se ve: "mueble_colocado", "mueble_quitado" o "acabado_cambiado", en
## un punto del mundo (la escena lanza ahí su efecto). `uid`: el mueble colocado, o -1.
signal built(kind: String, at: Vector3, uid: int)

enum Mode { NADA, COLOCANDO, PINTANDO, PARED, HABITACION, TABIQUE, AMPLIAR, PUERTA }

const OK_COLOR := Color(0.3, 0.85, 0.4, 0.55)
const BAD_COLOR := Color(0.95, 0.3, 0.3, 0.55)
const PICK_COLOR := Color(1.0, 0.82, 0.3, 0.6)
const AREA_COLOR := Color(1, 1, 1, 0.16)
const KITCHEN_AREA_COLOR := Color(1.0, 0.8, 0.45, 0.2)

var active := false
var mode := Mode.NADA
var sim: RestaurantSim
var camera: IsoCamera
## Suelos, paredes y ventanas del escenario (para señalar y elegir segmentos de pared).
var finishes: RoomFinishes
## Suelo con el que se pinta y tamaño del pincel: "casilla", "3x3" o "zona".
var floor_material := ""
var brush := "casilla"
## Qué se pone en la pared: parte ("estilo", "abertura" o "adorno") e id ("" = quitar),
## y si se aplica a un "tramo" o a la "pared" entera.
var wall_part := ""
var wall_id := ""
var wall_scope := "tramo"
## Habitación que se dibuja ("" = derribar) y la primera esquina ya marcada.
## Paredes (en el borde entre casillas, como en los Sims): herramienta ("pared", "puerta",
## "quitar" o "rodear") y primer extremo de la pared, que es un vértice de la rejilla (ver
## EdgeGrid). Al dibujar paredes, drag_from y drag_to también son vértices.
const WallDraft = preload("res://scenes/build/wall_draft.gd")
var wall_draft := WallDraft.new()
var inner_tool := ""
var inner_corner := Vector2i(-999, -999)
## Al crear una habitación se pone su suelo y se levantan sus paredes con una puerta, sin
## muebles: el equipo se compra luego en Decorar.
var room_walls := true
var room_equip := false
var room_floor := true
## Dibujo arrastrando (como en los Sims): de dónde a dónde, y qué se ve mientras tanto.
var drag_from := Vector2i(-999, -999)
var drag_to := Vector2i(-999, -999)
var dragging := false
## Última casilla bajo el dedo al mover una habitación de tamaño fijo.
var _last_drag_cell := Vector2i(-999, -999)
var _stamp_offset := Vector2i.ZERO
var _preview_cells: Array[Vector2i] = []
var _preview_ring: Array[Vector2i] = []
## Tramos de pared que se verían (bordes) y la puerta que se abriría.
var _preview_edges: Array[Vector2i] = []
var _preview_door := Vector2i(-999, -999)
var _preview_ok := false
## Plano dibujado (habitación o pared) a la espera del tic verde.
var pending := false
## Dónde estaba el mueble levantado (para devolverlo) y si se está llevando con el dedo.
var origin_cell := Vector2i.ZERO
var origin_rot := 0
var origin_variant := ""
## Variante de color del mueble que se coloca ("" = la primera).
var variant := ""
## Color suave de las casillas a las que llega el ambiente del mueble que se coloca.
const REACH_COLOR := Color(1.0, 0.66, 0.15, 0.38)
var carrying := false
## Capa de ambiente: el ambiente de cada mesa encima de ella. Se enciende con un botón
## (como las vistas de los juegos de ciudades) y sale sola al colocar o mover un mueble,
## que es cuando importa ver cómo cambia.
var show_ambience := false
var ambience_layer := "ambiente"
var _grab_offset := Vector2i.ZERO
## Ampliación del local que se está preparando: columnas y filas de más.
## Fila adonde se quiere llevar la puerta de la calle (herramienta Puerta).
var door_row := -1
var exp_dw := 0
var exp_dh := 0
## Fotos para deshacer (la última es el estado anterior a la última reforma).
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
const EDIT_ROOM := "__reforma"
var edit_id := 0
var edit_type := ""
var _removed_edges: Array[Vector2i] = []
const MAX_UNDO := 25
var room_type := ""
## Tamaño fijo de la habitación (lado en casillas; 0 = libre, se dibuja a mano). Se recuerda
## al cambiar de habitación.
var room_size := 0
const FREE_ROOM_DONE := "Habitación lista. Elige un fogón en Cocina o un inodoro, escritorio o estantería en Equipo."

## Habitación hecha que se está poniendo (RoomPresets), o "" si se dibuja a mano.
var preset_id := ""
## Cuartos de vuelta de la habitación hecha. Mientras no la gire el jugador, se gira sola para
## que mire a la sala (RoomPresets.best_turn).
var preset_turns := 0
var _turn_fixed := false
## Tramo que ha elegido el jugador para la puerta del plano (NONE = donde mejor quede) y todos
## los tramos en los que puede ir.
var door_choice := RoomDoor.NONE
var _door_options: Array[Vector2i] = []
var _extra_doors: Array[Vector2i] = []
## Muebles que traería la habitación hecha, para enseñarlos en el plano: [{tipo, celda, rot}].
var _preview_furniture: Array = []
## Puerta que se está cambiando de sitio con «Mover puerta»: {rect, puerta}, o vacío.
var _moving_door := {}
## Habitación marcada para derribar (RoomDemolition.plan), a la espera del tic verde.
var _demolition := {}
var room_corner := Vector2i(-999, -999)
## Mueble del catálogo que se está colocando (nuevo o movido).
var tipo := ""
## Mueble que se mueve o está elegido (-1 si es uno nuevo).
var uid := -1
var cell := Vector2i.ZERO
var rot := 0
## Por qué no se puede colocar aquí ("" si se puede).
var problem := ""
## Lo último que ha pasado (compra, venta...), para enseñarlo en la interfaz.
var message := ""
var _speed_before := 1
## El fantasma: un soporte que se desliza hasta la casilla y gira suave (el modelo va dentro,
## sin girar) y su sombra, que se queda en el suelo mientras el mueble flota.
var _ghost: Node3D
var _ghost_shadow: Node3D
## Qué mueble y color enseña el fantasma (si no cambian, se mueve el mismo, no se rehace).
var _ghost_key := ""
var _ghost_target := Vector3.ZERO
var _ghost_yaw := 0.0
## Tiempo desde que salió el fantasma (aparece con un pequeño salto) y temblor de «no cabe».
var _ghost_age := 0.0
var _shake := 0.0
var _time := 0.0
var _hover := 0.0
var _tiles: Node3D
var _area: MultiMeshInstance3D
## Materiales y malla de las casillas marcadas, compartidos (antes uno por casilla).
var _tile_mats := {}
var _tile_mesh: PlaneMesh


func setup(restaurant_sim: RestaurantSim, iso_camera: IsoCamera, room_finishes: RoomFinishes = null) -> void:
	sim = restaurant_sim
	camera = iso_camera
	finishes = room_finishes
	_tiles = Node3D.new()
	add_child(_tiles)
	_area = MultiMeshInstance3D.new()
	_area.visible = false
	_area.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_area)
	sim.layout_changed.connect(func():
		if active:
			_build_area()
		if not carrying:
			_refresh())


func enter() -> void:
	if active:
		return
	active = true
	_speed_before = Game.clock.speed
	Game.clock.set_speed(0)
	sim.begin_build_session()
	if finishes != null:
		finishes.show_plan(true)
	_build_area()
	_area.visible = true
	_clear_history()
	message = "Toca un mueble para cogerlo o elige uno abajo para comprarlo."
	var wrong := RoomReview.pending(sim).size()
	if wrong > 0:
		message = "Hay %d habitaci%s con algo mal puesto: Construir → Revisar habitaciones lo arregla." % [wrong, "ón" if wrong == 1 else "ones"]
	_set_mode(Mode.NADA)


func exit() -> void:
	if not active:
		return
	active = false
	sim.end_build_session()
	camera.set_plan_view(false)
	dragging = false
	carrying = false
	if finishes != null:
		finishes.show_plan(false)
		finishes.highlight_wall(RoomFinishes.NONE)
	_area.visible = false
	_set_mode(Mode.NADA)
	Game.clock.set_speed(_speed_before)


## Elegir un mueble del catálogo para colocarlo.
func choose(new_tipo: String) -> void:
	_put_back()
	var was_lifted := uid != -1
	var changing := new_tipo != tipo
	if changing or was_lifted:
		variant = ""
	tipo = new_tipo
	uid = -1
	if mode != Mode.COLOCANDO or was_lifted:
		rot = 0
		var center := camera.screen_to_ground(get_viewport().get_visible_rect().size * Vector2(0.5, 0.42))
		cell = Vector2i(roundi(center.x), roundi(center.z))
		changing = true
	if changing:
		var fit := _nearest_buildable(cell)
		if fit != RestaurantLayout.NONE:
			cell = fit
	message = ""
	_set_mode(Mode.COLOCANDO)


## Elegir un suelo para pintar.
func choose_floor(id: String) -> void:
	_put_back()
	floor_material = id
	message = ""
	_set_mode(Mode.PINTANDO)


func set_brush(new_brush: String) -> void:
	brush = new_brush
	pending = false
	room_corner = RestaurantLayout.NONE
	message = ""
	_clear_preview()
	_refresh()


## Elegir qué poner en las paredes ("estilo", "abertura" o "adorno"; id "" = quitar).
func choose_wall(part: String, id: String) -> void:
	_put_back()
	if part != "estilo" and wall_scope == "cuarto":
		wall_scope = "tramo"
	wall_part = part
	wall_id = id
	message = ""
	_set_mode(Mode.PARED)


## Elegir una habitación para dibujarla (tipo "" = derribar la que se toque).
func choose_room(tipo: String) -> void:
	_put_back()
	edit_id = 0
	edit_type = ""
	preset_id = ""
	room_type = tipo
	door_choice = RoomDoor.NONE
	room_corner = Vector2i(-999, -999)
	message = ""
	if tipo == EDIT_ROOM:
		message = "Toca una habitación o terraza y arrastra sus flechas para ampliarla o reducirla."
	elif tipo == "__equipar":
		message = "Toca una habitación para equiparla con lo básico que le falte."
	elif tipo != "":
		if room_size > 0 and not RoomStamp.size_fits(sim.layout, tipo, room_size):
			room_size = 0
		message = _room_hint()
	_set_mode(Mode.HABITACION)


## Elegir una habitación hecha: se toca el suelo y sale de una vez, con su equipo.
func choose_preset(id: String) -> void:
	_put_back()
	var preset := RoomPresets.find(id)
	if preset.is_empty():
		return
	preset_id = id
	preset_turns = 0
	_turn_fixed = false
	door_choice = RoomDoor.NONE
	room_type = preset["uso"]
	room_corner = Vector2i(-999, -999)
	message = "%s · Toca para colocar. %s" % [preset["nombre"], preset["descripcion"]]
	_set_mode(Mode.HABITACION)


## Gira la habitación hecha un cuarto de vuelta, con sus muebles y su puerta (en el mismo
## sitio, si ya estaba puesta: se salta los giros con los que no cabría).
func turn_preset() -> void:
	_turn_fixed = true
	door_choice = RoomDoor.NONE
	if pending:
		var c := _stamp_cell()
		preset_turns = RoomPresets.next_turn(sim, preset_id, c, preset_turns)
		_stamp_at(c, true)
	else:
		preset_turns = posmod(preset_turns + 1, 4)
		_refresh()


## La casilla que, tocada, deja el plano donde está ahora (la inversa de RoomStamp).
func _stamp_cell() -> Vector2i:
	var rect := RestaurantLayout.rect_between(drag_from, drag_to)
	return rect.position + Vector2i(int((rect.size.x - 1) / 2), int((rect.size.y - 1) / 2))


# --- La puerta del plano -------------------------------------------------------------------

## ¿Se puede elegir dónde va la puerta del plano que se está viendo?
func can_choose_door() -> bool:
	return pending and _door_options.size() > 1


## Botón «Puerta»: la lleva al siguiente tramo en el que puede ir, dando la vuelta.
func next_door() -> void:
	if not can_choose_door():
		return
	door_choice = _door_options[(_door_options.find(_preview_door) + 1) % _door_options.size()]
	_update_preview()
	_refresh()


## Un toque dentro del plano (o pegado a él) lleva la puerta al tramo más cercano al dedo.
func _tap_plan_door(screen_pos: Vector2) -> bool:
	if not can_choose_door():
		return false
	var ground := camera.screen_to_ground(screen_pos)
	var inside := RestaurantLayout.rect_between(drag_from, drag_to).has_point(_cell_at(screen_pos))
	var e := RoomDoor.nearest(_door_options, Vector2(ground.x, ground.z), INF if inside else 0.6)
	if e == RoomDoor.NONE:
		return false
	door_choice = e
	_update_preview()
	_refresh()
	return true


## Los tramos en los que se puede poner la puerta (los que ya son puerta no cuentan).
func _set_door_options(edges: Array) -> void:
	_door_options.assign(edges.filter(func(e: Vector2i): return sim.layout.walls.get(e, {}).get("tipo", "") != "puerta"))


## Elige el tamaño de la habitación (0 = libre). Si ya había un plano, se rehace con el
## nuevo tamaño en el mismo sitio.
func set_room_size(n: int) -> void:
	room_size = n
	if pending and n > 0:
		door_choice = RoomDoor.NONE
		_stamp_at(_stamp_cell(), true)
		return
	pending = false
	_clear_preview()
	door_choice = RoomDoor.NONE
	room_corner = Vector2i(-999, -999)
	message = _room_hint()
	_refresh()


func _room_hint() -> String:
	if room_type in [RoomStamp.FREE, RoomStamp.OPEN]:
		var how := "Toca para colocar y arrastra para mover." if room_size > 0 else "Arrastra o toca dos esquinas."
		return how + (" Sin tabiques. Los muebles deciden el uso." if room_type == RoomStamp.OPEN else " Se aprovechan las paredes y puertas que ya haya.")
	var def: Dictionary = sim.layout.room_types.get(room_type, {})
	if room_type in RoomRemodel.DINING:
		return ("Toca el suelo. " if room_size > 0 else "Dibuja dos esquinas. ") + def["descripcion"]
	if room_size > 0:
		return "%s %d×%d: toca el suelo para ponerla; arrástrala para moverla." % [def.get("nombre", ""), room_size, room_size]
	var extras := "Salen el suelo y las paredes con su puerta." if sim.room_has_walls(room_type) else "Es un espacio abierto: sin paredes."
	return "%s: arrastra por el suelo para dibujarla. %s" % [def.get("nombre", ""), extras]


## Comparar las dos opciones sin perder la selección de casillas.
func set_partitioned(on: bool) -> void:
	if mode != Mode.HABITACION or room_type not in [RoomStamp.FREE, RoomStamp.OPEN]:
		return
	room_type = RoomStamp.FREE if on else RoomStamp.OPEN
	door_choice = RoomDoor.NONE
	if pending:
		_update_preview()
	else:
		message = _room_hint()
	_refresh()


## Habitación de tamaño fijo: se encaja cerca de la casilla y queda como plano.
func _stamp_at(c: Vector2i, as_pending: bool) -> void:
	var before := Rect2i(drag_from, drag_to - drag_from + Vector2i.ONE)
	var turns := preset_turns
	if preset_id != "" and not _turn_fixed:
		preset_turns = RoomPresets.best_turn(sim, preset_id, c, 0)
	var rect := RoomStamp.place(sim.layout, room_type, room_size, c) if preset_id == "" \
			else RoomStamp.centered_rect(sim.layout, RoomPresets.size_of(RoomPresets.find(preset_id), preset_turns), c)
	# La puerta elegida viaja con la habitación (salvo que se haya girado).
	if door_choice != RoomDoor.NONE:
		door_choice = door_choice + 2 * (rect.position - before.position) if turns == preset_turns and before.size == rect.size else RoomDoor.NONE
	if as_pending:
		_set_pending(rect.position, rect.end - Vector2i.ONE)
	else:
		drag_from = rect.position
		drag_to = rect.end - Vector2i.ONE
		_update_preview()
		_refresh()


func choose_inner(tool: String) -> void:
	if tool == "sala":
		choose_room(RoomStamp.FREE)
		return
	_put_back()
	inner_tool = tool
	wall_draft = WallDraft.new()
	preset_id = ""
	door_choice = RoomDoor.NONE
	_moving_door.clear()
	inner_corner = RestaurantLayout.NONE
	message = wall_draft.hint(tool, LotPlan.is_lot(sim.layout))
	_set_mode(Mode.TABIQUE)
	if tool in ["edificio", "patio"]:
		wall_draft.convert = WallDraft.conversion_only(LotBuilder.quote(sim, tool == "patio"))
		_set_pending(Vector2i.ZERO, sim.layout.size - Vector2i.ONE)
	elif tool == "revisar":
		_plan_review()


func wall_option(key: String, value: Variant) -> void:
	if mode != Mode.TABIQUE:
		return
	wall_draft.set(key, value)
	if pending or dragging:
		_update_preview()
	else:
		message = wall_draft.hint(inner_tool, LotPlan.is_lot(sim.layout))
	_refresh()


## «Revisar habitaciones»: marca en rojo las que tienen algo mal puesto y dice qué les pasa;
## con el tic verde se arreglan todas.
func _plan_review() -> void:
	_clear_preview()
	var rooms := RoomReview.pending(sim)
	var notes: Array[String] = []
	var cost := 0.0
	for room in rooms:
		var rect: Rect2i = room["rect"]
		_add_preview_rect(rect)
		_preview_edges.append_array(RoomReview.gaps(sim.layout, rect))
		notes.append("%s (%s)" % [_room_name(room), ", ".join(RoomReview.issues(sim, room))])
		cost += RoomReview.cost(sim, room)
	pending = not rooms.is_empty()
	_preview_ok = pending
	if rooms.is_empty():
		message = "Todo en orden. Las habitaciones y zonas abiertas están listas."
	else:
		message = "%s. ✓ arreglar%s" % [_sentence("; ".join(notes)), " · %d €" % int(cost) if cost > 0.0 else ""]
	_refresh()


func _fix_rooms() -> void:
	var snap := _checkpoint()
	var done: Array[String] = []
	var failed: Array[String] = []
	for room in RoomReview.pending(sim):
		var result := RoomReview.fix(sim, room)
		if result == "":
			done.append(_room_name(room))
		else:
			failed.append("%s: %s" % [_room_name(room), result])
	if not done.is_empty():
		_commit(snap)
	message = "Arreglado: %s." % ", ".join(done) if not done.is_empty() else ""
	if not failed.is_empty():
		message = (message + " Sin arreglar: " + "; ".join(failed) + ".").strip_edges()


## Con la primera letra en mayúscula, sin tocar las demás.
static func _sentence(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


func _room_name(room: Dictionary) -> String:
	return String(sim.layout.room_types.get(room["tipo"], {}).get("nombre", "habitación")).to_lower()


## Guarda cómo está el local antes de una reforma, para poder deshacerla.
func _checkpoint() -> Dictionary:
	return sim.snapshot()


## Una reforma hecha: se puede deshacer y suena (golpe de madera al poner, «fium» al quitar).
func _commit(snap: Dictionary, sound: String = "colocar") -> void:
	_redo.clear()
	_undo.append(snap)
	if _undo.size() > MAX_UNDO:
		_undo.pop_front()
	_sound(sound)


## Sonido del modo construir (Audio es un autoload; en las pruebas sin pantalla no está).
func _sound(kind: String) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio != null:
		audio.play(kind)


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


func _clear_history() -> void:
	_undo.clear()
	_redo.clear()


func redo() -> void:
	if not can_redo():
		return
	cancel()
	_undo.append(_checkpoint())
	sim.restore(_redo.pop_back())
	_sound("colocar")
	message = "Rehecho."
	_refresh()


## Deshace la última reforma (y devuelve lo que costó).
func undo() -> void:
	if _undo.is_empty():
		return
	cancel()
	_redo.append(_checkpoint())
	sim.restore(_undo.pop_back())
	_sound("quitar")
	message = "Deshecho."
	_refresh()


func set_room_option(option: String, on: bool) -> void:
	match option:
		"paredes":
			room_walls = on
		"equipo":
			room_equip = on
		"suelo":
			room_floor = on
	if dragging:
		_update_preview()
	_refresh()


func _room_options() -> Dictionary:
	return { "paredes": room_walls, "equipo": room_equip, "suelo": room_floor }


## ¿Se dibuja arrastrando con la herramienta actual?
func is_drag_tool() -> bool:
	return active and ((mode == Mode.HABITACION and room_type not in ["", "__equipar", EDIT_ROOM]) \
			or (mode == Mode.TABIQUE and inner_tool in ["pared", "quitar", "cubrir", "descubrir"]) or (mode == Mode.PINTANDO and brush == "rect"))


func _cell_at(screen_pos: Vector2) -> Vector2i:
	var ground := camera.screen_to_ground(screen_pos)
	return Vector2i(roundi(ground.x), roundi(ground.z))


## Lo que se marca al arrastrar: el vértice más cercano dibujando paredes; si no, la casilla.
func _drag_point(screen_pos: Vector2) -> Vector2i:
	if mode == Mode.TABIQUE and inner_tool in ["pared", "quitar"]:
		var ground := camera.screen_to_ground(screen_pos)
		return EdgeGrid.nearest_vertex(Vector2(ground.x, ground.z))
	return _cell_at(screen_pos)


## El borde (tramo de pared) más cercano a un toque: el de la pared tocada si se ve, o el de
## la línea del suelo más cercana.
func _edge_at(screen_pos: Vector2) -> Vector2i:
	if finishes != null:
		var picked := finishes.pick_wall(camera, screen_pos)
		if picked != RoomFinishes.NONE:
			return picked
	var ground := camera.screen_to_ground(screen_pos)
	return EdgeGrid.nearest_edge(Vector2(ground.x, ground.z))


func drag_begin(screen_pos: Vector2) -> void:
	if not is_drag_tool():
		return
	dragging = true
	pending = false
	room_corner = Vector2i(-999, -999)
	inner_corner = Vector2i(-999, -999)
	if mode == Mode.TABIQUE:
		wall_draft.edge = RoomDoor.NONE
	if _stamping():
		_last_drag_cell = _cell_at(screen_pos)
		_stamp_offset = _stamp_cell() - _last_drag_cell
		_refresh()
		return
	door_choice = RoomDoor.NONE
	drag_from = _drag_point(screen_pos)
	drag_to = drag_from
	_update_preview()
	_refresh()


## ¿Este arrastre de un dedo es para la herramienta (dibujar o mover el plano)? Si no, mueve
## la cámara. Con tamaño fijo, solo arrastrando el plano ya puesto; dibujando a mano (Libre)
## o paredes, siempre (la cámara, con dos dedos).
func wants_drag(screen_pos: Vector2) -> bool:
	if not is_drag_tool():
		return false
	if _stamping():
		return pending and _preview_cells.has(_cell_at(screen_pos))
	return true


## ¿Se ponen habitaciones de tamaño fijo? (en vez de dibujarlas)
func _stamping() -> bool:
	return mode == Mode.HABITACION and (preset_id != "" or room_size > 0) and room_type != "" and room_type != "__equipar"


func drag_update(screen_pos: Vector2) -> void:
	if not dragging:
		return
	var c := _cell_at(screen_pos)
	if _stamping():
		if c != _last_drag_cell:
			_last_drag_cell = c
			_stamp_at(c + _stamp_offset, false)
		return
	if mode == Mode.TABIQUE:
		c = _drag_point(screen_pos)
	if c == drag_to:
		return
	drag_to = c
	_update_preview()
	_refresh()


func drag_cancel() -> void:
	if not dragging:
		return
	dragging = false
	message = _room_hint() if mode == Mode.HABITACION and preset_id == "" else ""
	_refresh()


## Suelta: queda el plano dibujado, a la espera del tic verde (o del aspa roja).
func drag_end(screen_pos: Vector2) -> void:
	if not dragging:
		return
	dragging = false
	if _stamping():
		_set_pending(drag_from, drag_to)
		return
	drag_to = _drag_point(screen_pos)
	_set_pending(drag_from, drag_to)


func _set_pending(a: Vector2i, b: Vector2i) -> void:
	drag_from = a
	drag_to = b
	room_corner = Vector2i(-999, -999)
	inner_corner = Vector2i(-999, -999)
	pending = true
	_update_preview()
	_refresh()


## Tic verde del plano: se construye.
func accept_plan() -> void:
	if not pending:
		return
	if mode == Mode.TABIQUE and inner_tool == "mover":
		_confirm_door_move()
		return
	if mode == Mode.PUERTA:
		_move_door()
		return
	if not (mode == Mode.HABITACION and room_type == ""):
		_update_preview()
	if not _preview_ok:
		_refresh()
		return
	pending = false
	if mode == Mode.PINTANDO:
		_paint_cells(_preview_cells, drag_from)
		return
	if mode == Mode.HABITACION and room_type == "":
		_demolish()
	elif mode == Mode.HABITACION:
		_make_room(drag_from, drag_to)
	elif inner_tool == "revisar":
		_fix_rooms()
	elif inner_tool in ["cubrir", "descubrir"]:
		var snap := _checkpoint()
		var rect := RestaurantLayout.rect_between(drag_from, drag_to)
		var work := LotBuilder.surface_plan(sim, rect, inner_tool == "descubrir", door_choice, true)
		if work.problema == "":
			_commit(snap)
			message = "%s · %d m² · %d €" % ["Patio abierto" if inner_tool == "descubrir" else "Edificio cubierto", rect.get_area(), int(work.coste)]
			door_choice = RoomDoor.NONE
		else:
			message = work.problema
	else:
		var snap := _checkpoint()
		var result := wall_draft.apply(sim, inner_tool, door_choice)
		if result == "":
			_commit(snap, "quitar" if wall_draft.removing(inner_tool) else "colocar")
			message = "Hecho · " + wall_draft.summary
			wall_draft.whole_line = false
			wall_draft.bend = 0
			if inner_tool in ["edificio", "patio"]:
				_set_mode(Mode.NADA)
				return
		else:
			message = result
	_refresh()


## Aspa roja del plano: se descarta.
func discard_plan() -> void:
	pending = false
	_clear_preview()
	door_choice = RoomDoor.NONE
	message = ""
	if mode == Mode.TABIQUE and inner_tool == "mover":
		_moving_door.clear()
		message = "Toca otra puerta o el suelo de una habitación."
	elif mode == Mode.TABIQUE:
		if inner_tool in ["edificio", "patio"]:
			cancel()
			return
		wall_draft.whole_line = false
		wall_draft.bend = 0
		message = wall_draft.hint(inner_tool, LotPlan.is_lot(sim.layout))
	if mode == Mode.HABITACION and room_type == EDIT_ROOM:
		choose_room(EDIT_ROOM)
		return
	if mode == Mode.HABITACION and room_type != "":
		message = _room_hint() if preset_id == "" else "Toca el suelo para colocar la habitación."
	_refresh()


func plan_ok() -> bool:
	return _preview_ok


## Centro del plano o del mueble en el mundo, para poner al lado sus botones.
func focus_point() -> Vector3:
	if mode == Mode.COLOCANDO:
		var fp := sim.layout.footprint(tipo, cell, rot)
		return _center_of(fp["solid"] + fp["seats"], 1.1)
	if pending and mode == Mode.TABIQUE and inner_tool != "pared":
		return _center_of(_preview_cells if not _preview_cells.is_empty() else _preview_edges.map(func(e: Vector2i): return EdgeGrid.world_center(e)), 0.6)
	if pending and mode == Mode.TABIQUE:
		var centers: Array = _preview_edges.map(func(e: Vector2i): return EdgeGrid.world_center(e))
		return _center_of(centers, 0.8)
	if pending:
		return _center_of(_preview_cells, 0.4)
	if mode == Mode.AMPLIAR:
		var w := float(sim.layout.size.x + exp_dw)
		var h := float(sim.layout.size.y + exp_dh)
		return Vector3(w - 0.5, 0.0, h - 0.5)
	return Vector3.ZERO


static func _center_of(cells: Array, height: float) -> Vector3:
	if cells.is_empty():
		return Vector3.ZERO
	var sum := Vector2.ZERO
	for c in cells:
		sum += Vector2(c.x, c.y)
	sum /= cells.size()
	return Vector3(sum.x, height, sum.y)


func _clear_preview() -> void:
	_removed_edges.clear()
	_extra_doors.clear()
	_preview_ok = false
	_preview_cells.clear()
	_preview_ring.clear()
	_preview_edges.clear()
	_preview_furniture = []
	_door_options.clear()
	_preview_door = RoomFinishes.NONE


func _add_preview_rect(rect: Rect2i) -> void:
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			_preview_cells.append(Vector2i(x, y))


## Calcula qué se vería: las casillas y si se puede, con el precio.
func _update_preview() -> void:
	_clear_preview()
	if mode == Mode.TABIQUE and inner_tool == "mover":
		_preview_door_move()
		return
	if mode == Mode.PINTANDO:
		var rect := RestaurantLayout.rect_between(drag_from, drag_to).intersection(Rect2i(Vector2i.ZERO, sim.layout.size))
		_add_preview_rect(rect)
		_preview_cells = sim.layout.floor_changes(_preview_cells, floor_material)
		var cost := 0.0 if sim.free_build else sim.floor_paint_cost(_preview_cells, floor_material)
		_preview_ok = not _preview_cells.is_empty() and (cost == 0.0 or cost <= sim.finances.money)
		message = "%d×%d · %d casillas nuevas · %d €" % [rect.size.x, rect.size.y, _preview_cells.size(), int(cost)]
		if not _preview_ok:
			message = "Sin cambios en esta zona" if _preview_cells.is_empty() else "Faltan fondos · %d €" % int(cost)
	elif mode == Mode.HABITACION and preset_id != "":
		_preview_preset()
	elif mode == Mode.HABITACION and (room_type == EDIT_ROOM or room_type in RoomRemodel.DINING):
		_preview_remodel()
	elif mode == Mode.HABITACION and room_type in [RoomStamp.FREE, RoomStamp.OPEN]:
		_preview_free_room(RestaurantLayout.rect_between(drag_from, drag_to))
	elif mode == Mode.HABITACION:
		var rect := RestaurantLayout.rect_between(drag_from, drag_to)
		_add_preview_rect(rect)
		var def: Dictionary = sim.layout.room_types[room_type]
		var problem := sim.layout.room_problem(room_type, rect)
		var plan := sim.room_plan_cost(room_type, rect, _room_options())
		if room_walls and sim.room_has_walls(room_type):
			var border := WallPlan.room_border(sim.layout, rect)
			_preview_edges.assign(border["bordes"])
			_preview_door = border["puerta"]
		var total: float = 0.0 if sim.free_build else plan["total"]
		if problem == "" and total > 0.0 and total > sim.finances.money:
			problem = "No hay dinero suficiente"
		_preview_ok = problem == ""
		var head := "%s %d×%d" % [def["nombre"], rect.size.x, rect.size.y]
		message = "%s · %d €" % [head, int(total)] if problem == "" else "%s: %s" % [head, problem]
	elif inner_tool == "revisar":
		_plan_review()
	elif inner_tool in ["cubrir", "descubrir"]:
		_preview_surface()
	else:
		var work := wall_draft.plan(sim, inner_tool, drag_from, drag_to, door_choice)
		_preview_cells.assign(work.get("suelo", []))
		_removed_edges.assign(work.get("retirados", []))
		_preview_edges.assign(work.get("bordes", []))
		_preview_ok = work.problema == ""
		_preview_door = work.get("puerta", RoomDoor.NONE)
		if inner_tool == "rodear" and not wall_draft.open_zone:
			_set_door_options(work.get("puertas", []))
			if work.get("con_puerta", false):
				_extra_doors = RoomDoor.existing(sim.layout, work.rect)
		message = wall_draft.summary + _door_hint() if _preview_ok else work.problema


## En una ampliación solo se presupuesta lo nuevo y lo que cambia de cubierta.
func _preview_surface() -> void:
	var rect := RestaurantLayout.rect_between(drag_from, drag_to)
	var patio := inner_tool == "descubrir"
	var work := LotBuilder.surface_plan(sim, rect, patio, door_choice)
	_preview_cells.assign(work.get("celdas", []))
	if _preview_cells.is_empty():
		_add_preview_rect(rect.intersection(Rect2i(Vector2i.ZERO, sim.layout.size)))
	_preview_edges.assign(work.get("bordes", []))
	_removed_edges.assign(work.get("retirados", []))
	wall_draft.rails.assign(work.get("vallas", []))
	_preview_door = work.get("puerta", RoomDoor.NONE)
	_set_door_options(work.get("puertas", []))
	_preview_ok = work.problema == ""
	var title := "Patio" if patio else "Edificio"
	var changed: int = work.nuevas + work.modificadas
	var area := "%d m²" % rect.get_area() if changed == rect.get_area() else "%d de %d m²" % [changed, rect.get_area()]
	message = "%s · %s · %d €%s" % [title, area, int(work.coste), _door_hint()] if _preview_ok else work.problema


## El presupuesto muestra la superficie que seguirá perteneciendo a la sala original.
func _area_note(rect: Rect2i, current_id := 0, removing := false) -> String:
	var current := RoomRemodel.room_by_id(sim.layout, current_id)
	for room in sim.layout.rooms:
		if room.id == current_id or room.rect == rect or not room.rect.encloses(rect):
			continue
		var released: int = current.rect.get_area() if not current.is_empty() else 0
		var used := 0 if removing else rect.get_area()
		var left := sim.layout.room_area(room) + released - used
		return " · %s %d m²" % [_sentence(_room_name(room)), left]
	return ""


func _preview_free_room(rect: Rect2i) -> void:
	_add_preview_rect(rect)
	var open := mode == Mode.HABITACION and room_type == RoomStamp.OPEN
	var plan := sim.plan_open_room(rect) if open else LotBuilder.room_plan(sim, rect, door_choice)
	if not open:
		_preview_edges.assign(plan["bordes"])
		_preview_door = plan["puerta"]
		_set_door_options(plan["puertas"])
		if plan["con_puerta"]:
			_extra_doors = RoomDoor.existing(sim.layout, rect)
	_preview_ok = plan["problema"] == ""
	var head := "%s %d×%d" % ["Zona abierta" if open else "Habitación", rect.size.x, rect.size.y]
	if _preview_ok and not open:
		if rect.size == sim.layout.size:
			head = "Edificio entero"
		elif _preview_edges.is_empty():
			head = "Registrar habitación · Muros existentes"
	message = "%s · %d €%s" % [head, int(plan["coste"]), _door_hint()] if _preview_ok else "%s: %s" % [head, plan["problema"]]
	if open and _preview_ok and rect.has_point(sim.layout.reception_cell):
		message += " · Se mantiene libre la entrada"
	if _preview_ok:
		message += _area_note(rect)


func _door_hint() -> String:
	return " · toca un lado para cambiar la puerta" if can_choose_door() else ""


## Plano de la habitación hecha: se monta de prueba (RoomPresets.plan) para dar su precio.
func _preview_preset() -> void:
	var preset := RoomPresets.find(preset_id)
	var plan := RoomPresets.plan(sim, preset_id, drag_from, preset_turns, door_choice)
	var rect: Rect2i = plan["rect"]
	_add_preview_rect(rect)
	_preview_furniture = plan["equipo"]
	_preview_edges.assign(plan["bordes"])
	_preview_door = plan["puerta"]
	_set_door_options(plan["puertas"])
	_preview_ok = plan["problema"] == ""
	var head := "%s %d×%d" % [preset["nombre"], rect.size.x, rect.size.y]
	message = "%s · %d € con todo%s" % [head, int(plan["coste"]), _door_hint()] if _preview_ok else "%s: %s" % [head, plan["problema"]]
	if _preview_ok:
		message += _area_note(rect)


func _make_room(a: Vector2i, b: Vector2i) -> void:
	var snap := _checkpoint()
	if preset_id == "" and (room_type == EDIT_ROOM or room_type in RoomRemodel.DINING):
		var target := edit_type if room_type == EDIT_ROOM else room_type
		var plan := RoomRemodel.plan(sim, edit_id, RestaurantLayout.rect_between(a, b), target, door_choice, true)
		message = plan["problema"]
		if message == "":
			_commit(snap)
			edit_id = 0
			message = "Obra terminada · %d €. Toca otra sala para editarla." % int(plan["coste"]) if room_type == EDIT_ROOM else "Espacio listo. Añade mesas en Decorar."
		return
	if room_type in [RoomStamp.FREE, RoomStamp.OPEN]:
		var area := RestaurantLayout.rect_between(a, b)
		var open := room_type == RoomStamp.OPEN
		var made: String = sim.plan_open_room(area, true)["problema"] if open else LotBuilder.build_room(sim, area, door_choice)
		if made == "":
			_commit(snap)
			message = "Zona abierta lista. Coloca el primer mueble para darle uso." if open else FREE_ROOM_DONE
			if open and area.size == sim.layout.size:
				message = "Sala lista. Dibuja dentro la cocina o los aseos y la sala les cederá espacio."
			elif open and area.has_point(sim.layout.reception_cell):
				message = "Zona lista. Añade mesas o barra sin tapar la entrada. Reserva otra zona para la cocina."
			elif area.size == sim.layout.size:
				message = "Edificio listo. Ahora puedes dividir el interior."
		else:
			message = made
		room_corner = Vector2i(-999, -999)
		return
	if preset_id != "":
		var preset := RoomPresets.find(preset_id)
		var cost: float = RoomPresets.plan(sim, preset_id, a, preset_turns, door_choice)["coste"]
		var done := RoomPresets.place(sim, preset_id, a, preset_turns, door_choice)
		if done == "":
			_commit(snap)
			message = "%s · %d €. Puedes ajustar el tamaño en Reformar." % [preset["nombre"], int(cost)]
		else:
			message = done
		return
	var rect := RestaurantLayout.rect_between(a, b)
	var plan := sim.room_plan_cost(room_type, rect, _room_options())
	var result := sim.create_room(room_type, a, b, _room_options())
	if result == "":
		_commit(snap)
		var def: Dictionary = sim.layout.room_types[room_type]
		message = "%s %s%s." % [def["nombre"], def.get("creada", "creada"), "" if sim.free_build else " · −%d €" % int(plan["total"])]
		if sim.last_room_note != "":
			message += " Ojo: " + sim.last_room_note + "."
		var needs: Array[String] = []
		for n in def["necesita"]:
			needs.append(sim.layout.need_name(n).to_lower())
		if not needs.is_empty():
			message += " Sus muebles están en Decorar: %s." % ", ".join(needs)
	else:
		message = result
	room_corner = Vector2i(-999, -999)


func set_wall_scope(scope: String) -> void:
	wall_scope = scope
	_refresh()


## Un toque en el local: mueve el fantasma, pinta, cambia una pared o elige el mueble tocado.
func tap(screen_pos: Vector2) -> void:
	if mode == Mode.TABIQUE:
		_tap_inner(screen_pos)
		return
	if mode == Mode.HABITACION:
		_tap_room(screen_pos)
		return
	if mode == Mode.PARED:
		_tap_wall(screen_pos)
		return
	if mode == Mode.PINTANDO:
		_tap_floor(screen_pos)
		return
	if mode == Mode.AMPLIAR:
		return
	if mode == Mode.PUERTA:
		_tap_door(screen_pos)
		return
	var c := _cell_at(screen_pos)
	var here := sim.layout.furniture_all_at(c)
	if mode == Mode.COLOCANDO:
		if _in_ghost(c) and (uid != -1 or c == cell):
			# Un toque sobre el propio mueble: si hay otro en la casilla (una lámpara colgante
			# sobre una mesa), se pasa a ese.
			if uid != -1 and not _moved() and here.size() > 1:
				for i in here.size():
					if here[i]["uid"] == uid:
						lift(here[(i + 1) % here.size()]["uid"])
						return
			return
		# Otro mueble: si el levantado no se ha tocado, se cambia a ese; si no (o si es uno
		# nuevo), se lleva allí.
		if not here.is_empty() and uid != -1 and not _moved() and here[0]["uid"] != uid:
			_put_back()
			lift(here[0]["uid"])
			return
		cell = c
		message = ""
		_refresh()
		return
	if not camera.plan_view:
		var hanging := _overhead_at(screen_pos)
		if hanging != -1:
			lift(hanging)
			return
	if here.is_empty():
		message = "Ahí no hay ningún mueble. Elige uno abajo para comprarlo."
		_set_mode(Mode.NADA)
		return
	# Una mesa ocupada no impide seleccionar lo que cuelga sobre ella.
	for f in here:
		if sim.furniture_locked(f["uid"]) == "":
			lift(f["uid"])
			return
	lift(here[0]["uid"])


## En perspectiva la pantalla de una lámpara y su casilla de suelo quedan
## separadas. Un toque sobre la pieza visible la selecciona directamente.
func _overhead_at(screen_pos: Vector2) -> int:
	var best := -1
	var distance := 0.4 * get_viewport().get_visible_rect().size.y / camera.size
	for f in sim.layout.furniture:
		if not sim.layout.catalog.get(f["tipo"], {}).get("techo", false):
			continue
		var at: Vector2i = f["celda"]
		var height := 1.72 if f["tipo"] == "campana" else 1.45
		var d := camera.unproject_position(Vector3(at.x, height, at.y)).distance_to(screen_pos)
		if d < distance:
			best = f["uid"]
			distance = d
	return best


## Levanta un mueble del local para moverlo, girarlo o quitarlo.
func lift(furniture_uid: int) -> bool:
	var f := sim.layout.furniture_by_uid(furniture_uid)
	if f.is_empty():
		return false
	var locked := sim.furniture_locked(furniture_uid)
	if locked != "":
		message = "%s: %s" % [_name(f["tipo"]), locked.to_lower()]
		_set_mode(Mode.NADA)
		return false
	tipo = f["tipo"]
	uid = furniture_uid
	cell = f["celda"]
	rot = f["rot"]
	origin_cell = cell
	origin_rot = rot
	variant = f.get("variante", "")
	origin_variant = variant
	message = ""
	if mode == Mode.COLOCANDO:
		_refresh()
	else:
		_set_mode(Mode.COLOCANDO)
	return true


## ¿Se ha movido o girado el mueble levantado?
func _moved() -> bool:
	return uid != -1 and (cell != origin_cell or rot != origin_rot or variant != origin_variant)


## El mueble que está levantado (y no hay que dibujar en su sitio), o -1.
func lifted_uid() -> int:
	return uid if active and mode == Mode.COLOCANDO else -1


## Deja donde estaba el mueble levantado, sin cambios.
func _put_back() -> void:
	# Dos tarjetas de la misma familia también cambian de herramienta.
	pending = false
	dragging = false
	room_corner = RestaurantLayout.NONE
	_clear_preview()
	if mode == Mode.COLOCANDO and uid != -1:
		cell = origin_cell
		rot = origin_rot
		variant = origin_variant


## ¿Está la casilla en el mueble levantado?
func _in_ghost(c: Vector2i) -> bool:
	var def: Dictionary = sim.layout.catalog[tipo]
	if def.get("techo", false):
		return c == cell
	if RestaurantLayout._has_chair(def) and c == RoomReview.use_cell(sim.layout, tipo, cell, rot):
		return true
	var fp := sim.layout.footprint(tipo, cell, rot)
	return c in fp["solid"] or c in fp["seats"]


## ¿Empieza aquí un arrastre de mueble? Solo sobre el que está elegido (el fantasma): el
## resto de arrastres con un dedo mueven la cámara, como en los juegos de móvil. Para mover
## otro mueble, primero se toca (se elige) y luego se arrastra. Antes, cualquier mueble
## bajo el dedo se cogía y en un local lleno no había por dónde mover la vista.
func carry_hit(screen_pos: Vector2) -> bool:
	if not active or mode != Mode.COLOCANDO:
		return false
	if _in_ghost(_cell_at(screen_pos)):
		return true
	# En vista inclinada la lámpara se ve por encima de su casilla de suelo.
	if sim.layout.catalog[tipo].get("techo", false):
		var box := AABB(Vector3(cell.x - 0.46, 1.05, cell.y - 0.46), Vector3(0.92, 1.45, 0.92))
		return box.intersects_ray(camera.project_ray_origin(screen_pos), camera.project_ray_normal(screen_pos)) != null
	return false


func carry_begin(screen_pos: Vector2) -> void:
	var c := _cell_at(screen_pos)
	if not carry_hit(screen_pos):
		_put_back()
		var here := sim.layout.furniture_all_at(c)
		if here.is_empty() or not lift(here[0]["uid"]):
			return
	carrying = true
	_grab_offset = c - cell


func carry_update(screen_pos: Vector2) -> void:
	if not carrying:
		return
	var to := _cell_at(screen_pos) - _grab_offset
	if to != cell:
		cell = to
		message = ""
		_refresh()


func carry_end() -> void:
	carrying = false
	_refresh()


## Paredes interiores: líneas (dos toques), puertas, derribos y rodear una habitación.
func _tap_inner(screen_pos: Vector2) -> void:
	var c := _cell_at(screen_pos)
	match inner_tool:
		"cubrir", "descubrir":
			if _tap_plan_door(screen_pos):
				return
			door_choice = RoomDoor.NONE
			if inner_corner == RestaurantLayout.NONE:
				pending = false
				inner_corner = c
				message = "Toca la esquina opuesta para ver la obra y su precio."
				_refresh()
			else:
				_set_pending(inner_corner, c)
			return
		"edificio", "patio":
			return
		"revisar":
			_plan_review()
			return
		"mover":
			_tap_move_door(screen_pos)
			return
		"pared":
			var v := _drag_point(screen_pos)
			if inner_corner == Vector2i(-999, -999):
				pending = false
				inner_corner = v
				message = "Toca la esquina donde acaba la pared."
				_refresh()
				return
			_set_pending(inner_corner, v)
			return
		"puerta", "quitar":
			var e := _edge_at(screen_pos)
			if inner_tool == "puerta" and not wall_draft.close_door and LotPlan.is_lot(sim.layout) \
					and WallPlan.is_facade(e) and sim.layout.walls.has(e) and not LotPlan.is_entrance(sim.layout, e):
				choose_door()
				_preview_entrance(e.y / 2)
				return
			wall_draft.edge = e
			_set_pending(c, c)
		"rodear":
			if _tap_plan_door(screen_pos):
				return
			var room := sim.layout.room_at(c)
			door_choice = RoomDoor.NONE
			if room.is_empty() and LotPlan.is_lot(sim.layout) and not wall_draft.open_zone:
				var found := WallDraft.enclosed_room(sim.layout, c)
				if found.has_area():
					choose_room(RoomStamp.FREE)
					room_size = 0
					_set_pending(found.position, found.end - Vector2i.ONE)
					return
			wall_draft.target = c
			var rect: Rect2i = room.get("rect", Rect2i(c, Vector2i.ONE))
			_set_pending(rect.position, rect.end - Vector2i.ONE)


## El primer toque elige la puerta, el segundo propone destino. Dos puertas
## pegadas o una esquina no deben convertir un toque en una compra.
func _tap_move_door(screen_pos: Vector2) -> void:
	var edge := _edge_at(screen_pos)
	if LotPlan.is_lot(sim.layout) and LotPlan.is_entrance(sim.layout, edge):
		choose_door()
		return
	var at := camera.screen_to_ground(screen_pos)
	var ground := Vector2(at.x, at.z)
	var kind: String = sim.layout.walls.get(edge, {}).get("tipo", "")
	if kind == "puerta":
		ground = EdgeGrid.world_center(edge)
	if not _moving_door.is_empty() and kind == "pared":
		door_choice = edge
		pending = true
		_update_preview()
		_refresh()
		return
	var picked := RoomDoor.pick(sim.layout, ground)
	# Un toque nuevo siempre cancela el destino anterior, aunque falle.
	_clear_preview()
	pending = false
	door_choice = RoomDoor.NONE
	if picked.is_empty():
		message = "Toca la puerta o el interior de la habitación." if _moving_door.is_empty() else "Toca una marca amarilla para probar el traslado."
	else:
		_moving_door = picked
		message = "Toca una marca amarilla. Podrás revisar el traslado antes de pagar."
		if _moving_options().is_empty():
			message = "No hay destino con paso libre. Prueba otro tramo o despeja los accesos."
	_refresh()


func _preview_door_move() -> void:
	_preview_door = door_choice
	_preview_edges.assign([_moving_door.puerta, door_choice])
	wall_draft.rails.clear()
	if sim.layout.walls.get(_moving_door.puerta, {}).get("sobre_barandilla", false):
		wall_draft.rails.append(_moving_door.puerta)
	_door_options = _moving_options()
	message = RoomDoor.move_problem(sim, _moving_door.rect, _moving_door.puerta, door_choice)
	_preview_ok = message == ""
	if _preview_ok:
		var fill := "Se cierra el hueco anterior" if wall_draft.rails.is_empty() else "Se repone la valla"
		message = "Mover puerta · %s · %s" % [fill, "Gratis" if sim.free_build else "%d €" % int(RoomDoor.move_cost(sim))]


func _confirm_door_move() -> void:
	var snap := _checkpoint()
	var result := RoomDoor.move(sim, _moving_door.rect, _moving_door.puerta, door_choice)
	if result == "":
		_commit(snap)
		_clear_preview()
		pending = false
		_moving_door.clear()
		door_choice = RoomDoor.NONE
		message = "Puerta trasladada. Toca otra puerta para moverla."
	else:
		_preview_ok = false
		message = result
	_refresh()


## Tramos a los que puede ir la puerta que se está moviendo.
func _moving_options() -> Array[Vector2i]:
	return RoomDoor.move_options(sim.layout, _moving_door["rect"], _moving_door["puerta"])


## Derribar: el primer toque marca en rojo la habitación y sus paredes y dice qué pasará
## (muebles que se venden, lo que se recupera); el tic verde la derriba.
func _plan_demolition(c: Vector2i) -> void:
	var p := RoomDemolition.plan(sim, c)
	p["seleccion"] = c
	_demolition = p
	_clear_preview()
	if p["problema"] != "":
		pending = false
		message = p["problema"]
		_refresh()
		return
	_add_preview_rect(p["habitacion"]["rect"])
	_preview_edges.assign(p["paredes"])
	_preview_ok = true
	pending = true
	var def: Dictionary = sim.layout.room_types.get(p["habitacion"]["tipo"], {})
	var parts: Array[String] = []
	var n: int = (p["muebles"] as Array).size()
	if n > 0:
		parts.append("se venden %d mueble%s" % [n, "" if n == 1 else "s"])
	if not (p["paredes"] as Array).is_empty():
		parts.append("se tiran sus paredes")
	if not (p["suelo"] as Dictionary).is_empty():
		parts.append("vuelve el suelo de antes")
	var what := (", ".join(parts).capitalize().substr(0, 1) + ", ".join(parts).substr(1) + " · ") if not parts.is_empty() else ""
	message = "¿Derribar %s? %s%s" % [String(def.get("nombre", "la habitación")).to_lower(), what,
			"+%d €" % int(p["devuelve"]) if float(p["devuelve"]) > 0.0 else "no se recupera nada"]
	message += _area_note(p.habitacion.rect, p.habitacion.id, true)
	_refresh()


func _demolish() -> void:
	var snap := _checkpoint()
	var result := sim.remove_room_at(_demolition.seleccion)
	if result == "":
		_commit(snap, "quitar")
		message = "Derribada. Puedes deshacerlo con «Deshacer»."
	else:
		message = result
	_demolition = {}


## Dibujar una habitación: un toque marca una esquina y el siguiente la esquina opuesta.
func _tap_room(screen_pos: Vector2) -> void:
	var ground := camera.screen_to_ground(screen_pos)
	var c := Vector2i(roundi(ground.x), roundi(ground.z))
	if room_type == EDIT_ROOM:
		if _tap_plan_door(screen_pos):
			return
		var room := sim.layout.room_at(c)
		if room.is_empty():
			message = "Toca dentro de una habitación que ya hayas creado."
			pending = false
			_refresh()
			return
		edit_id = room["id"]
		edit_type = room["tipo"]
		door_choice = RoomDoor.NONE
		var rect: Rect2i = room["rect"]
		_set_pending(rect.position, rect.end - Vector2i.ONE)
		return
	if room_type == "":
		_plan_demolition(c)
		return
	if room_type == "__equipar":
		var snap2 := _checkpoint()
		var result2 := sim.equip_room_at(c)
		message = "Equipada con lo básico." if result2 == "" else result2
		if result2 == "":
			_commit(snap2)
		_refresh()
		return
	if _tap_plan_door(screen_pos):
		return
	if preset_id != "" or room_size > 0:
		_stamp_at(c, true)
		return
	door_choice = RoomDoor.NONE
	if room_corner == Vector2i(-999, -999):
		pending = false
		room_corner = c
		message = "Toca la esquina opuesta o arrastra para dibujar."
		_refresh()
		return
	_set_pending(room_corner, c)


func _tap_floor(screen_pos: Vector2) -> void:
	if brush == "rect":
		var point := _cell_at(screen_pos)
		if room_corner == RestaurantLayout.NONE:
			room_corner = point
			pending = false
			message = "Marca la esquina opuesta."
			_refresh()
		else:
			_set_pending(room_corner, point)
		return
	if finishes != null and finishes.pick_wall(camera, screen_pos) != RoomFinishes.NONE:
		message = "Eso es una pared. Toca el suelo para pintarlo."
		_refresh()
		return
	var ground := camera.screen_to_ground(screen_pos)
	var c := Vector2i(roundi(ground.x), roundi(ground.z))
	var cells: Array = []
	match brush:
		"zona":
			cells = sim.layout.zone_floor_cells(c)
		"3x3":
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					cells.append(c + Vector2i(dx, dy))
		_:
			cells = [c]
	if not sim.layout.floor_paintable(c):
		message = "Ahí no se puede pintar el suelo."
		_refresh()
		return
	_paint_cells(cells, c)


func _paint_cells(cells: Array, c: Vector2i) -> void:
	var snap := _checkpoint()
	var result := sim.paint_floor(cells, floor_material)
	if result["problema"] != "":
		message = result["problema"]
	else:
		_commit(snap)
		built.emit("acabado_cambiado", Vector3(c.x, 0.05, c.y), -1)
		var cost: float = result["coste"]
		message = "Pintado: %d casillas%s." % [result["casillas"], "" if cost <= 0.0 else " (−%d €)" % int(cost)]
	_refresh()


func _tap_wall(screen_pos: Vector2) -> void:
	# Para cambiar una puerta también vale la de la calle (que no es un tramo de pared).
	var extra := DoorStyles.street_edges(sim.layout) if wall_part == "puerta" else ([] as Array[Vector2i])
	var key := finishes.pick_wall(camera, screen_pos, extra) if finishes != null else RoomFinishes.NONE
	if key == RoomFinishes.NONE:
		message = "Toca una puerta (o la de la calle) para cambiarla." if wall_part == "puerta" else "Toca una pared para cambiarla."
		_refresh()
		return
	var keys: Array[Vector2i] = [key]
	if wall_scope == "pared" and wall_part != "puerta":
		keys = EdgeGrid.run_through(key, sim.layout.walls)
	elif wall_scope == "cuarto" and wall_part == "estilo":
		var room := sim.layout.room_at(_cell_at(screen_pos))
		for c in EdgeGrid.edge_cells(key):
			var touching := sim.layout.room_at(c)
			if not touching.is_empty() and not EdgeGrid.rect_border(room.get("rect", Rect2i())).has(key):
				room = touching
		if room.is_empty() or not EdgeGrid.rect_border(room["rect"]).has(key):
			message = "Toca la pared de una habitación."
			_refresh()
			return
		keys = EdgeGrid.rect_border(room["rect"])
	var wall_snap := _checkpoint()
	var result := sim.change_walls(keys, wall_part, wall_id)
	var done: int = result["tramos"]
	var spent: float = result["coste"]
	if done == 0:
		message = result["problema"]
	else:
		_commit(wall_snap)
		var at := EdgeGrid.world_center(key)
		built.emit("acabado_cambiado", Vector3(at.x, 0.9, at.y), -1)
		message = "Hecho en %d tramo%s%s." % [done, "" if done == 1 else "s", "" if spent <= 0.0 else " (−%d €)" % int(spent)]
	if finishes != null:
		finishes.highlight_wall(key)
	_refresh()


## Variantes de color del mueble que se coloca: [{id, nombre, colores}].
func variants() -> Array:
	return sim.layout.catalog.get(tipo, {}).get("variantes", [])


## Cambia el color del mueble que se coloca (o del levantado: se guarda al darle al tic).
func set_variant(id: String) -> void:
	if mode != Mode.COLOCANDO:
		return
	variant = id
	message = ""
	_refresh()


## La variante que se ve ahora (la primera si no se ha elegido ninguna).
func current_variant() -> String:
	var list := variants()
	if list.is_empty():
		return ""
	for v in list:
		if v["id"] == variant:
			return variant
	return list[0]["id"]


func turn() -> void:
	if mode == Mode.COLOCANDO:
		rot = posmod(rot + 1, 4)
		message = ""
		_refresh()


## Reutiliza el acabado y el giro sin soltar ni vender el original.
func duplicate_piece() -> void:
	if mode != Mode.COLOCANDO or uid == -1:
		return
	uid = -1
	snap_piece()


## Ajuste voluntario alrededor del dedo. Se prueba el giro actual antes de buscar
## otras orientaciones, siempre con las reglas reales de acceso y uso.
func snap_piece() -> void:
	if mode != Mode.COLOCANDO:
		return
	var fit := _nearest_buildable(cell, true)
	if fit == RestaurantLayout.NONE:
		message = "No hay espacio compatible para este mueble."
	else:
		cell = fit
		message = ""
	_refresh()


## Tic verde: comprar el mueble nuevo o dejar el levantado en su sitio nuevo.
func confirm() -> void:
	if mode != Mode.COLOCANDO:
		return
	if uid == -1:
		var price := 0.0 if sim.free_build else sim.furniture_price(tipo)
		var snap := _checkpoint()
		var result := sim.buy_furniture(tipo, cell, rot, variant)
		if result == "":
			_commit(snap)
			built.emit("mueble_colocado", Vector3(cell.x, 0, cell.y), int(sim.layout.furniture.back()["uid"]))
			message = "Comprado: %s%s." % [_name(tipo), "" if price == 0.0 else " (−%d €)" % int(price)]
			# Solo adelanta otra pieza cuando cabe cerca. Dejar el fantasma
			# sobre la recién comprada daba un error de choque tras el éxito.
			var next := _nearest_buildable(cell, false, 2) if sim.free_build or sim.finances.money >= price else RestaurantLayout.NONE
			if next == RestaurantLayout.NONE:
				_set_mode(Mode.NADA)
				return
			cell = next
			message += " Toca otro sitio para poner otro igual."
		else:
			message = result
			_sound("error")
			_shake = 1.0
		_refresh()
		return
	if not _moved():
		message = ""
		_set_mode(Mode.NADA)
		return
	var snap2 := _checkpoint()
	var result2 := sim.move_furniture(uid, cell, rot, variant)
	if result2 == "":
		_commit(snap2)
		message = "%s colocado." % _name(tipo)
		var moved_uid := uid
		_set_mode(Mode.NADA)
		built.emit("mueble_colocado", Vector3(cell.x, 0, cell.y), moved_uid)
	else:
		message = result2
		_sound("error")
		_shake = 1.0
		_refresh()


## Aspa roja: el mueble nuevo se descarta; el del local se vende.
func remove() -> void:
	if mode != Mode.COLOCANDO:
		return
	if uid == -1:
		message = ""
		_set_mode(Mode.NADA)
		return
	var value := sim.resale_value(uid)
	var snap := _checkpoint()
	var result := sim.sell_furniture(uid)
	if result == "":
		_commit(snap, "quitar")
		built.emit("mueble_quitado", Vector3(_ghost.position.x, 0, _ghost.position.z) if _ghost != null else Vector3(cell.x, 0, cell.y), -1)
		message = "Vendido: %s%s." % [_name(tipo), "" if value == 0.0 else " (+%d €)" % int(value)]
		_set_mode(Mode.NADA)
	else:
		message = result
		_sound("error")
		_refresh()


## Lo que se recupera al quitar el mueble levantado (0 si es nuevo).
func removal_value() -> float:
	return sim.resale_value(uid) if mode == Mode.COLOCANDO and uid != -1 else 0.0


## Devuelve el mueble a su sitio (o descarta el nuevo) y suelta la herramienta.
func cancel() -> void:
	_put_back()
	message = ""
	pending = false
	_set_mode(Mode.NADA)


# --- Fachada: puerta de la calle, toldo y cartel -------------------------------------------

## Herramienta para llevar la puerta de la calle a otro punto de la fachada.
func choose_door() -> void:
	_put_back()
	door_row = -1
	message = "Toca en la fachada (la pared de la calle) dónde quieres la puerta."
	_set_mode(Mode.PUERTA)


## Un toque elige la fila: se enseña dónde quedan la puerta, la recepción y la cola.
func _tap_door(screen_pos: Vector2) -> void:
	var e := _edge_at(screen_pos)
	if WallPlan.is_facade(e):
		_preview_entrance(e.y / 2)
	elif _cell_at(screen_pos).x == 0:
		_preview_entrance(_cell_at(screen_pos).y)
	else:
		pending = false
		message = "Elige un tramo de la fachada junto a la calle."
		_refresh()


func _preview_entrance(row: int) -> void:
	door_row = row
	_clear_preview()
	for dy in range(-1, 2):
		_preview_cells.append(Vector2i(0, door_row + dy))
	var plan := LocalFactory.build(sim.layout.size.x - LocalFactory.BACK_WIDTH, sim.layout.size.y, door_row)
	for c in plan["cola"]:
		_preview_ring.append(Vector2i(int(c[0]), int(c[1])))
	var reason := sim.door_problem(door_row)
	_preview_ok = reason == ""
	message = "Mover entrada · %d € · Se borrará el historial de obras." % int(sim.door_cost()) if reason == "" else "Puerta: " + reason
	var seg: Dictionary = sim.layout.walls.get(WallPlan.front_edge(row), {})
	if _preview_ok and (seg.get("abertura", "") != "" or seg.get("adorno", "") != ""):
		message += " El tramo decorado ocupará el hueco anterior."
	pending = true
	_refresh()


## Tic verde: se hace la obra (la escena se rehace al cambiar el plano).
func _move_door() -> void:
	if not _preview_ok:
		_refresh()
		return
	var cost := sim.door_cost()
	message = "¡Puerta movida!%s La cola de fuera sale de ella." % ("" if cost <= 0.0 else " (−%d €)" % int(cost))
	var result := sim.move_door(door_row)
	if result != "":
		message = result
		_refresh()
		return
	pending = false
	_clear_history()


## Pone o quita (id "") el toldo o el cartel. Se puede deshacer.
func set_facade(part: String, id: String) -> void:
	var snap := _checkpoint()
	var result := sim.set_facade(part, id)
	if result == "":
		_commit(snap)
		var def: Dictionary = sim.facade.catalog.get(id, {})
		message = ("%s puesto." % def.get("nombre", "")) if id != "" else ("Toldo quitado." if part == "toldo" else "Cartel quitado.")
	else:
		message = result
	_refresh()


# --- Ampliar el local ----------------------------------------------------------------

func choose_expand() -> void:
	_put_back()
	exp_dw = 0
	exp_dh = 0
	message = ""
	_set_mode(Mode.AMPLIAR)


## Tiradores de una habitación existente. Las paredes y los accesos se calculan
## de nuevo en cada casilla, pero el original se conserva hasta aceptar.
func editing_room() -> bool:
	return active and mode == Mode.HABITACION and room_type == EDIT_ROOM and pending


func room_unchanged() -> bool:
	if not editing_room():
		return false
	var current := RoomRemodel.room_by_id(sim.layout, edit_id)
	return current.get("tipo", "") == edit_type and current.get("rect") == RestaurantLayout.rect_between(drag_from, drag_to)


func change_enclosure(target: String) -> void:
	if not editing_room():
		return
	edit_type = target
	door_choice = RoomDoor.NONE
	_update_preview()
	_refresh()


func _preview_remodel() -> void:
	var rect := RestaurantLayout.rect_between(drag_from, drag_to)
	var target := edit_type if room_type == EDIT_ROOM else room_type
	var plan := RoomRemodel.plan(sim, edit_id, rect, target, door_choice)
	_add_preview_rect(rect)
	var owner := RoomRemodel.room_by_id(sim.layout, edit_id)
	if sim.layout.room_has_insets(owner):
		_preview_cells = _preview_cells.filter(func(c): return not owner.rect.has_point(c) or sim.layout.room_contains(owner, c))
	_preview_ok = plan["problema"] == ""
	_preview_edges.assign(plan["bordes"])
	_removed_edges.assign(plan["retirados"])
	_extra_doors.assign(plan["otras_puertas"])
	_preview_door = plan["puerta"]
	_door_options.assign(plan["puertas"])
	var head := "%s %d×%d" % [sim.layout.room_types[target]["nombre"], rect.size.x, rect.size.y]
	if sim.layout.room_has_insets(owner):
		head = "%s · %d m² útiles" % [sim.layout.room_types[target]["nombre"], _preview_cells.size()]
	message = "%s · %d €%s" % [head, int(plan["coste"]), _door_hint()] if _preview_ok else "%s · %s" % [head, plan["problema"]]
	if _preview_ok:
		message += _area_note(rect, edit_id)


func _drag_room_side(axis: String, ground: Vector3) -> void:
	var a := drag_from
	var b := drag_to
	match axis:
		"este": b.x = clampi(roundi(ground.x - 0.9), a.x, sim.layout.size.x - 1)
		"oeste": a.x = clampi(roundi(ground.x + 0.9), 0, b.x)
		"sur": b.y = clampi(roundi(ground.z - 0.9), a.y, sim.layout.size.y - 1)
		"norte": a.y = clampi(roundi(ground.z + 0.9), 0, b.y)
	if a != drag_from or b != drag_to:
		door_choice = RoomDoor.NONE
		_set_pending(a, b)


## ¿Se pueden arrastrar ya las paredes? (licencia aprobada)
func can_drag_walls() -> bool:
	return active and mode == Mode.AMPLIAR and sim.license.get("estado", "") == "aprobada"


## Dónde están las flechas para arrastrar las paredes: "x" (la de la derecha) e "y" (la de abajo).
func wall_handle(axis: String) -> Vector3:
	if editing_room():
		var center := Vector2(drag_from + drag_to) / 2.0
		match axis:
			"este": return Vector3(drag_to.x + 0.9, 0.05, center.y)
			"oeste": return Vector3(drag_from.x - 0.9, 0.05, center.y)
			"sur": return Vector3(center.x, 0.05, drag_to.y + 0.9)
			"norte": return Vector3(center.x, 0.05, drag_from.y - 0.9)
	var w := float(sim.layout.size.x + exp_dw)
	var h := float(sim.layout.size.y + exp_dh)
	if axis == "x":
		return Vector3(w - 0.5 + 0.8, 0.05, h / 2.0 - 0.5)
	return Vector3(w / 2.0 - 0.5, 0.05, h - 0.5 + 0.8)


## Arrastrar una pared: cuántas columnas o filas de más, sin pasarse de la licencia.
func drag_wall(axis: String, screen_pos: Vector2) -> void:
	var ground := camera.screen_to_ground(screen_pos)
	if editing_room():
		_drag_room_side(axis, ground)
		return
	if not can_drag_walls():
		return
	var limits := sim.expansion_limits()
	if axis == "x":
		var dw := clampi(roundi(ground.x - (sim.layout.size.x - 0.5) - 0.3), 0, int(limits["columnas"]))
		if dw == exp_dw:
			return
		exp_dw = dw
	else:
		var dh := clampi(roundi(ground.z - (sim.layout.size.y - 0.5) - 0.3), 0, int(limits["filas"]))
		if dh == exp_dh:
			return
		exp_dh = dh
	message = ""
	_refresh()


func expansion_problem() -> String:
	return sim.expansion_problem(exp_dw, exp_dh)


## Tic verde de la ampliación: se hace la obra (la escena se rehace al cambiar el local).
func accept_expansion() -> void:
	var quote := sim.expansion_quote(exp_dw, exp_dh)
	var dw := exp_dw
	var dh := exp_dh
	exp_dw = 0
	exp_dh = 0
	message = "¡Obra terminada! El local tiene %d casillas más%s." % [int(quote["casillas"]), "" if float(quote["precio"]) <= 0.0 else " (−%d €)" % int(quote["precio"])]
	var result := sim.expand_local(dw, dh)
	if result != "":
		exp_dw = dw
		exp_dh = dh
		message = result
		_refresh()
		return
	_clear_history()


func discard_expansion() -> void:
	exp_dw = 0
	exp_dh = 0
	message = ""
	_refresh()


func display_name() -> String:
	return _name(tipo)


func _name(t: String) -> String:
	return sim.layout.catalog.get(t, {}).get("nombre", t)


func _set_mode(new_mode: Mode) -> void:
	if new_mode != mode:
		pending = false
		carrying = false
	mode = new_mode
	if mode == Mode.NADA:
		uid = -1
	if finishes != null and mode != Mode.PARED:
		finishes.highlight_wall(RoomFinishes.NONE)
	_refresh()


func refresh() -> void:
	_refresh()


func refresh_budget() -> void:
	if pending:
		if mode == Mode.PUERTA:
			_preview_entrance(door_row)
			return
		if mode == Mode.HABITACION and room_type == "":
			_plan_demolition(_demolition.seleccion)
			return
		_update_preview()
	else:
		message = "Modo libre. Las obras y el mobiliario son gratis." if sim.free_build else ""
	_refresh()


func set_show_ambience(on: bool, layer := "ambiente") -> void:
	show_ambience = on
	ambience_layer = layer
	_refresh()


## Vuelve a dibujar el fantasma y las casillas, y comprueba si se puede colocar.
func _refresh() -> void:
	for child in _tiles.get_children():
		child.queue_free()
	problem = ""
	if not active or mode != Mode.COLOCANDO:
		_drop_ghost()
	if not active:
		changed.emit()
		return
	if mode == Mode.COLOCANDO or (show_ambience and mode == Mode.NADA):
		_draw_table_ambience()
	if mode == Mode.COLOCANDO:
		problem = sim.build_problem(tipo, cell, rot) if uid == -1 else sim.move_problem(uid, cell, rot)
		_show_ghost()
		_draw_reach()
		_draw_footprint(OK_COLOR if problem == "" else BAD_COLOR)
	elif mode in [Mode.TABIQUE, Mode.HABITACION, Mode.PINTANDO]:
		if dragging or pending:
			var tearing := (mode == Mode.HABITACION and room_type == "") or (mode == Mode.TABIQUE and (inner_tool == "revisar" or wall_draft.removing(inner_tool)))
			var color := BAD_COLOR if tearing or not _preview_ok else OK_COLOR
			if room_unchanged():
				color = Color(0.35, 0.65, 1.0, 0.38)
			for c in _preview_cells:
				_tiles.add_child(_tile(c, color, 0.02))
			for c in _preview_ring:
				_tiles.add_child(_tile(c, BAD_COLOR if tearing else Color(0.45, 0.65, 0.95, 0.5), 0.05 if tearing else 0.02))
			var wall_color := BAD_COLOR if tearing or not _preview_ok else (OK_COLOR if mode == Mode.TABIQUE else Color(0.45, 0.65, 0.95, 0.8))
			for e in _preview_edges:
				if e == _preview_door:
					continue
				if mode == Mode.TABIQUE and wall_draft.rails.has(e):
					_tiles.add_child(_edge_box(e, Color(0.06, 0.66, 0.82) if _preview_ok else BAD_COLOR, Vector3(1.0, 0.25, 0.16)))
				else:
					_tiles.add_child(_edge_bar(e, wall_color))
			for e in _removed_edges:
				_tiles.add_child(_edge_bar(e, BAD_COLOR))
			if _preview_door != RoomFinishes.NONE:
				_tiles.add_child(_edge_bar(_preview_door, OK_COLOR if _preview_ok else BAD_COLOR, true))
			for e in _extra_doors:
				_tiles.add_child(_edge_bar(e, PICK_COLOR, true))
			if can_choose_door():
				_draw_door_options(_door_options, _preview_door)
			for item in _preview_furniture:
				var model := FurnitureModels.build(sim.layout.catalog[item["tipo"]], item["rot"], true)
				model.position = Vector3(item["celda"].x, 0.0, item["celda"].y)
				_tiles.add_child(model)
			if mode == Mode.TABIQUE and inner_tool == "pared":
				_tiles.add_child(_vertex_dot(drag_from, PICK_COLOR))
				_tiles.add_child(_vertex_dot(drag_to, PICK_COLOR))
		elif mode == Mode.TABIQUE and inner_tool == "mover" and not _moving_door.is_empty():
			var rect: Rect2i = _moving_door["rect"]
			for x in range(rect.position.x, rect.end.x):
				for y in range(rect.position.y, rect.end.y):
					_tiles.add_child(_tile(Vector2i(x, y), Color(0.45, 0.65, 0.95, 0.5), 0.02))
			_tiles.add_child(_edge_bar(_moving_door["puerta"], OK_COLOR, true))
			_draw_door_options(_moving_options(), _moving_door["puerta"])
		elif mode == Mode.TABIQUE and inner_corner != Vector2i(-999, -999):
			if inner_tool == "pared":
				_tiles.add_child(_vertex_dot(inner_corner, PICK_COLOR))
			else:
				_tiles.add_child(_tile(inner_corner, PICK_COLOR, 0.02))
		elif mode in [Mode.HABITACION, Mode.PINTANDO] and room_corner != Vector2i(-999, -999):
			_tiles.add_child(_tile(room_corner, PICK_COLOR, 0.02))
	elif mode == Mode.PUERTA and pending:
		for c in _preview_cells:
			_tiles.add_child(_tile(c, OK_COLOR if _preview_ok else BAD_COLOR, 0.02))
		for c in _preview_ring:
			_tiles.add_child(_tile(c, Color(0.45, 0.65, 0.95, 0.5), 0.02))
	elif mode == Mode.AMPLIAR and (exp_dw > 0 or exp_dh > 0):
		var color := OK_COLOR if expansion_problem() == "" else BAD_COLOR
		var size := sim.layout.size
		for x in range(size.x + exp_dw):
			for y in range(size.y + exp_dh):
				if x >= size.x or y >= size.y:
					_tiles.add_child(_tile(Vector2i(x, y), color, 0.02))
	changed.emit()


## Mapa de ambiente: encima de cada mesa, su ambiente (rojo poco, verde mucho).
func _draw_table_ambience() -> void:
	if show_ambience and ambience_layer != "ambiente" and mode == Mode.NADA:
		var env := sim.conditions
		var full := env.frame(true)
		for cell in env.places().values():
			var value := env.sense(full, cell)
			var noise := ambience_layer == "ruido"
			var reading := value.x if noise else value.y
			var issues := env.warnings(value)
			var risk := issues.contains("ruido") if noise else (issues.contains("calor") or issues.contains("frío"))
			var color := Color("2a8953")
			if risk:
				color = Color("3282dc") if not noise and issues.contains("frío") else Color("d63a40")
			_ambience_number(cell, str(roundi(reading)), color)
		return
	for t in sim.layout.tables:
		if t.uid == uid:
			continue
		_ambience_score(t.cell, t.ambience)
	if mode == Mode.NADA:
		for seat in sim.layout.counter_seats():
			_ambience_score(seat, sim.layout.ambiente)


func _ambience_score(at: Vector2i, score: float) -> void:
	var k := clampf((score - 35.0) / 50.0, 0.0, 1.0)
	var color := Color("e5484d").lerp(Color("f2b233"), minf(1.0, k * 2.0)).lerp(Color("2fa84f"), maxf(0.0, k * 2.0 - 1.0))
	_ambience_number(at, "♥ " + str(roundi(score)), color)


func _ambience_number(at: Vector2i, text: String, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 72
	label.outline_size = 22
	label.pixel_size = 0.0075 if show_ambience and ambience_layer != "ambiente" else 0.0055
	label.modulate = color
	label.outline_modulate = Color.WHITE
	label.position = Vector3(at.x, 1.05, at.y)
	_tiles.add_child(label)


## Hasta dónde llega el ambiente del mueble: un halo suave en las casillas de su radio.
func _draw_reach() -> void:
	var def: Dictionary = sim.layout.catalog.get(tipo, {})
	if float(def.get("ambiente", 0)) == 0.0 or def.get("tipo", "") == "mesa":
		return
	var radius := int(def.get("radio", RestaurantLayout.DEFAULT_RADIUS))
	var fp := sim.layout.footprint(tipo, cell, rot)
	var solid: Array = fp["solid"] if not (fp["solid"] as Array).is_empty() else [cell]
	var seen := {}
	for c in solid:
		for dx in range(-radius, radius + 1):
			for dy in range(-radius, radius + 1):
				var t: Vector2i = c + Vector2i(dx, dy)
				if seen.has(t) or solid.has(t) or not sim.layout.region.has_point(t) or t.x < 0:
					continue
				seen[t] = true
				_tiles.add_child(_tile(t, REACH_COLOR, 0.015))


## Lo que aporta el mueble que se coloca a cada mesa a su alcance (para el texto de abajo).
func reach_summary() -> String:
	var def: Dictionary = sim.layout.catalog.get(tipo, {})
	var amb := float(def.get("ambiente", 0))
	if amb == 0.0 or def.get("tipo", "") == "mesa":
		return ""
	var radius := int(def.get("radio", RestaurantLayout.DEFAULT_RADIUS))
	var fp := sim.layout.footprint(tipo, cell, rot)
	var solid: Array = fp["solid"] if not (fp["solid"] as Array).is_empty() else [cell]
	var count := 0
	for t in sim.layout.tables:
		var d := 999
		for c in solid:
			d = mini(d, maxi(absi(t.cell.x - c.x), absi(t.cell.y - c.y)))
		if d <= radius:
			count += 1
	if count == 0:
		return "no llega a ninguna mesa"
	return "llega a %d mesa%s" % [count, "" if count == 1 else "s"]


func _draw_footprint(color: Color) -> void:
	var fp := sim.layout.footprint(tipo, cell, rot)
	for c in fp["solid"]:
		_tiles.add_child(_tile(c, color, 0.02))
	for c in fp["seats"]:
		_tiles.add_child(_tile(c, Color(color, color.a * 0.6), 0.02))
	var def: Dictionary = sim.layout.catalog[tipo]
	if def.get("techo", false):
		_tiles.add_child(_tile(cell, color, 0.02))
	if def.has("uso") and not def.get("techo", false):
		_tiles.add_child(_tile(RoomReview.use_cell(sim.layout, tipo, cell, rot), PICK_COLOR, 0.045))


## Un tramo de pared en plano: una barra fina sobre la línea del suelo (más alta y con forma de
## puerta si lo es).
func _edge_bar(e: Vector2i, color: Color, door := false) -> MeshInstance3D:
	return _edge_box(e, color, Vector3(0.72, 1.05, 0.2) if door else Vector3(1.0, 0.45, 0.12))


## Una caja sobre un borde: `size` es largo, alto y grosor.
func _edge_box(e: Vector2i, color: Color, size: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var tall := size.y
	m.mesh = RoomFinishes.box_mesh(size if EdgeGrid.runs_along_x(e) else Vector3(size.z, size.y, size.x))
	m.material_override = _flat_mat(Color(color, maxf(color.a, 0.7)), false, true)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var at := EdgeGrid.world_center(e)
	m.position = Vector3(at.x, tall / 2.0 + 0.01, at.y)
	return m


## Los sitios en los que puede ir la puerta: una marca amarilla en cada tramo.
func _draw_door_options(edges: Array[Vector2i], chosen: Vector2i) -> void:
	for e in edges:
		if e != chosen:
			_tiles.add_child(_edge_box(e, Color(PICK_COLOR, 0.8), Vector3(0.6, 0.5, 0.26)))


## Marca de un vértice (esquina de la rejilla) donde empieza o acaba una pared.
func _vertex_dot(v: Vector2i, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	if not _tile_mats.has("punto"):
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.16
		mesh.bottom_radius = 0.16
		mesh.height = 0.05
		mesh.radial_segments = 16
		mesh.rings = 1
		_tile_mats["punto"] = mesh
	m.mesh = _tile_mats["punto"]
	m.material_override = _flat_mat(color, false)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = Vector3(v.x / 2.0, 0.04, v.y / 2.0)
	return m


## Una casilla marcada: un cuadrado de esquinas redondeadas con el borde más marcado.
func _tile(c: Vector2i, color: Color, height: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	if _tile_mesh == null:
		_tile_mesh = PlaneMesh.new()
		_tile_mesh.size = Vector2(0.96, 0.96)
	m.mesh = _tile_mesh
	m.material_override = _flat_mat(color, true)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = Vector3(c.x, height, c.y)
	return m


## Material sin luces de un color (con la textura de casilla o liso), compartido.
func _flat_mat(color: Color, tile: bool, over_wall := false) -> StandardMaterial3D:
	var key := "%s%s" % [color.to_html(), "c" if tile else ("m" if over_wall else "")]
	if not _tile_mats.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		# La obra también debe verse sobre los tramos que ya existen.
		if over_wall:
			mat.no_depth_test = true
			mat.render_priority = 2
		if tile:
			mat.albedo_texture = FinishTextures.tile_mark_texture()
		mat.set_meta("alfa", color.a)
		_tile_mats[key] = mat
	return _tile_mats[key]


## La rejilla de casillas donde se puede construir (blancas en la sala, naranjas en la
## cocina): una sola pieza con una instancia por casilla, en vez de un nodo por casilla.
func _build_area() -> void:
	var cells: Array = []
	var colors: Array[Color] = []
	for c in sim.layout.buildable:
		cells.append(c)
		colors.append(AREA_COLOR)
	for c in sim.layout.kitchen_buildable:
		cells.append(c)
		colors.append(KITCHEN_AREA_COLOR)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.96, 0.96)
	mm.mesh = plane
	mm.instance_count = cells.size()
	for i in cells.size():
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(cells[i].x, 0.012, cells[i].y)))
		mm.set_instance_color(i, colors[i])
	_area.multimesh = mm
	if _area.material_override == null:
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = FinishTextures.tile_mark_texture()
		_area.material_override = mat


# --- El fantasma ---------------------------------------------------------------------------

## Pone el fantasma del mueble que se coloca (o lo lleva a su casilla nueva si ya estaba).
func _show_ghost() -> void:
	var def: Dictionary = sim.layout.catalog[tipo]
	var key := "%s|%s" % [tipo, variant]
	var target := Vector3(cell.x, 0.0, cell.y)
	if _ghost == null or key != _ghost_key:
		var keep := _ghost != null and _ghost_key.get_slice("|", 0) == tipo
		var from := _ghost.position if _ghost != null else target
		var yaw := _ghost.rotation.y if _ghost != null else -rot * PI / 2.0
		_drop_ghost()
		_ghost = Node3D.new()
		_ghost.add_child(FurnitureModels.build(def, 0, true, variant))
		_ghost.position = from if keep else target
		_ghost.rotation.y = yaw if keep else -rot * PI / 2.0
		add_child(_ghost)
		_ghost_shadow = Node3D.new()
		FurnitureModels._contact_shadow(_ghost_shadow, def)
		add_child(_ghost_shadow)
		_ghost_key = key
		# Un mueble nuevo aparece con un salto; uno del local se levanta (sube suave desde el
		# suelo); un color nuevo del mismo mueble no hace nada.
		if not keep:
			_ghost_age = 0.0 if uid == -1 else 1.0
			_hover = 0.0
	_ghost_target = target
	_ghost_yaw = -rot * PI / 2.0
	# Si no cabe, el fantasma se tiñe de rojo (además de sus casillas).
	var overlay: Material = null if problem == "" else _flat_mat(Color(1.0, 0.25, 0.2, 0.35), false)
	for m in _ghost.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_overlay = overlay


func _drop_ghost() -> void:
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	if _ghost_shadow != null:
		_ghost_shadow.queue_free()
		_ghost_shadow = null
	_ghost_key = ""


## El fantasma no salta de casilla en casilla: se desliza, gira suave, flota un poco (más
## mientras se lleva con el dedo) y aparece con un pequeño rebote (ver GhostMotion). Las
## casillas verdes o rojas laten.
func _process(delta: float) -> void:
	if not active:
		return
	_time += delta
	for key in _tile_mats:
		var mat = _tile_mats[key]
		if mat is StandardMaterial3D and (key.begins_with(OK_COLOR.to_html()) or key.begins_with(BAD_COLOR.to_html())):
			mat.albedo_color.a = float(mat.get_meta("alfa", 0.5)) * (0.82 + 0.18 * sin(_time * 5.0))
	if _ghost == null:
		return
	_ghost_age += delta
	_shake = maxf(0.0, _shake - delta * GhostMotion.SHAKE_FADE)
	var flat := Vector3(_ghost.position.x, 0.0, _ghost.position.z).lerp(_ghost_target, GhostMotion.approach(GhostMotion.FOLLOW, delta))
	_hover = lerpf(_hover, GhostMotion.hover_target(carrying), GhostMotion.approach(GhostMotion.HOVER_SPEED, delta))
	var wobble := GhostMotion.wobble(_shake, _time)
	_ghost.position = flat + Vector3(wobble, _hover + GhostMotion.BOB * sin(_time * GhostMotion.BOB_SPEED), -wobble)
	_ghost.rotation.y = lerp_angle(_ghost.rotation.y, _ghost_yaw, GhostMotion.approach(GhostMotion.TURN, delta))
	_ghost.scale = Vector3.ONE * GhostMotion.pop_scale(_ghost_age)
	_ghost_shadow.position = flat + Vector3(0, 0.004, 0)
	_ghost_shadow.rotation.y = _ghost.rotation.y


## Encajar busca también fuera del entorno inmediato si el equipo necesita
## una zona concreta. Al mover se ignora su propia huella, igual que al confirmar.
func _nearest_buildable(c: Vector2i, exhaustive := false, radius := -1) -> Vector2i:
	var candidates: Array = sim.layout.cells_for(tipo, uid).keys()
	if radius >= 0:
		candidates = candidates.filter(func(b: Vector2i): return RestaurantLayout._cheb(b, c) <= radius)
	candidates.sort_custom(func(a: Vector2i, b: Vector2i): return a.distance_squared_to(c) < b.distance_squared_to(c))
	var people := sim.people_cells()
	for b in (candidates if exhaustive else candidates.slice(0, 48)):
		for turn_by in [0, 1, 3, 2]:
			var direction := posmod(rot + turn_by, 4)
			if sim.layout.placement_problem(tipo, b, direction, uid, people) == "":
				rot = direction
				return b
	return RestaurantLayout.NONE
