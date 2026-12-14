class_name IsoCamera
extends Camera3D
## Cámara isométrica ortográfica, con gestos como un mapa:
## - Arrastrar con un dedo: el escenario se queda pegado al dedo.
## - Pellizcar con dos: zoom hacia el punto entre los dedos (y se puede mover a la vez).
## - Rueda del ratón: zoom hacia el puntero.
## - Girar: un dedo quieto apoyado y el otro dando vueltas a su alrededor (o Q / E).

const PITCH_DEG := -35.264
const YAW_DEG := 45.0
const DISTANCE := 40.0
const MIN_SIZE := 4.0
const MAX_SIZE := 20.0
## Cuánto puede moverse un dedo (en fracción del alto de pantalla) y seguir siendo un toque.
const TAP_SLOP := 0.035
## Zona por la que se puede mover el centro de la cámara.
const BOUNDS := Rect2(-3, -1, 16, 12)

var target := Vector3.ZERO
## Zona por la que se puede mover el centro de la cámara (se ajusta al tamaño del local).
var bounds := BOUNDS
## Dedos en pantalla: índice -> posición.
var _touches := {}
## Dónde se apoyó el dedo (para no mover la cámara con el temblor de un toque).
var _press_start := Vector2.ZERO
var _panning := false
## Giro de la cámara alrededor del local (grados).
var yaw := YAW_DEG
## Con dos dedos: dónde se apoyaron y qué gesto es ("", "girar" o "pellizcar").
var _two_start := {}
var _two_mode := ""
var _anchor := -1


func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
	size = 10.5
	near = 0.1
	far = 200.0
	rotation_degrees = Vector3(PITCH_DEG, yaw, 0)
	_apply()


## Distancia máxima (en píxeles de la vista) para considerar un gesto como toque.
func tap_slop() -> float:
	return get_viewport().get_visible_rect().size.y * TAP_SLOP


## Encuadra un local de `layout_size` casillas: más lejos y con más margen si es grande.
func fit_layout(layout_size: Vector2i) -> void:
	bounds = Rect2(-3, -1, layout_size.x + 4, layout_size.y + 2)
	size = clampf(10.5 * maxf(1.0, maxf(layout_size.y / 10.0, layout_size.x / 14.0)), 10.5, MAX_SIZE)
	focus(Vector3(layout_size.x / 2.0 - 1.0, 0, layout_size.y / 2.0))


## Encuadra un rectángulo del suelo (en casillas) dentro de una zona de la pantalla.
func frame_area(ground: Rect2, screen_area: Rect2) -> void:
	bounds = bounds.merge(ground)
	target = Vector3(ground.get_center().x, 0, ground.get_center().y)
	_apply()
	for i in 2:
		var box := Rect2(unproject_position(Vector3(ground.position.x, 0, ground.position.y)), Vector2.ZERO)
		for corner in [Vector2(ground.end.x, ground.position.y), ground.end, Vector2(ground.position.x, ground.end.y)]:
			box = box.expand(unproject_position(Vector3(corner.x, 0, corner.y)))
		var scale := maxf(box.size.x / screen_area.size.x, box.size.y / screen_area.size.y)
		size = clampf(size * scale, MIN_SIZE, MAX_SIZE)
		_apply()
	var box2 := Rect2(unproject_position(Vector3(ground.position.x, 0, ground.position.y)), Vector2.ZERO)
	for corner in [Vector2(ground.end.x, ground.position.y), ground.end, Vector2(ground.position.x, ground.end.y)]:
		box2 = box2.expand(unproject_position(Vector3(corner.x, 0, corner.y)))
	target += screen_to_ground(box2.get_center()) - screen_to_ground(screen_area.get_center())
	target.y = 0.0
	_apply()


func focus(point: Vector3) -> void:
	target = point
	_apply()


## Punto del suelo (y = 0) bajo una posición de la pantalla.
func screen_to_ground(screen_pos: Vector2) -> Vector3:
	var origin := project_ray_origin(screen_pos)
	var dir := project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return origin
	return origin + dir * (-origin.y / dir.y)


## Al levantar un dedo se olvida siempre, aunque otro (dibujar una habitación, mover un
## mueble, un botón) se haya quedado con ese toque: si no, la cámara creía que el dedo seguía
## apoyado y se quedaba atascada, sin moverse ni hacer zoom.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not event.pressed:
		_forget(event.index)


## Si el juego pierde el foco (una notificación, cambiar de app), ningún dedo sigue apoyado.
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_touches.clear()
		_two_mode = ""
		_panning = false


func _forget(index: int) -> void:
	_touches.erase(index)
	if _touches.size() < 2:
		_two_mode = ""


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
			if _touches.size() == 1:
				_press_start = event.position
				_panning = false
			elif _touches.size() == 2:
				_two_start = _touches.duplicate()
				_two_mode = ""
		else:
			_forget(event.index)
	elif event is InputEventScreenDrag:
		# Un dedo solo que la cámara no vio apoyarse (empezó en un botón o deslizando las
		# tarjetas) no la mueve; como segundo dedo, sí (por ejemplo, para pellizcar).
		if not _touches.has(event.index) and _touches.is_empty():
			return
		var before: Dictionary = _touches.duplicate()
		if not before.has(event.index):
			before[event.index] = event.position - event.relative
		_touches[event.index] = event.position
		var fingers: Array = _touches.keys()
		if fingers.size() == 1:
			# El temblor de un toque no mueve la cámara; al pasar el margen, el suelo
			# que tocaste al principio se pone bajo el dedo.
			if not _panning and event.position.distance_to(_press_start) < tap_slop():
				_touches[event.index] = before[event.index]
				get_viewport().set_input_as_handled()
				return
			_panning = true
			_move_keeping(before[event.index], event.position, size)
		elif event.index in fingers.slice(0, 2):
			var a: int = fingers[0]
			var b: int = fingers[1]
			if _two_mode == "" and _two_start.has(a) and _two_start.has(b):
				# Girar: la distancia entre los dedos se mantiene y cambia el ángulo (un dedo quieto
				# y el otro dando la vuelta). Pellizcar: cambia la distancia o se mueven juntos.
				var gap0: Vector2 = _two_start[b] - _two_start[a]
				var gap1: Vector2 = _touches[b] - _touches[a]
				var stretch := absf(gap1.length() - gap0.length())
				var arc := absf(gap0.angle_to(gap1)) * gap0.length()
				var shift: float = ((_touches[a] + _touches[b]) / 2.0).distance_to((_two_start[a] + _two_start[b]) / 2.0)
				var slop := tap_slop()
				var moved_a: float = _touches[a].distance_to(_two_start[a])
				var moved_b: float = _touches[b].distance_to(_two_start[b])
				if arc >= slop and arc > stretch * 2.0 and minf(moved_a, moved_b) < maxf(moved_a, moved_b) * 0.5:
					_two_mode = "girar"
					_anchor = a if moved_a < moved_b else b
				elif stretch >= slop or (shift >= slop and arc < shift):
					_two_mode = "pellizcar"
				# Lo movido mientras se decidía también cuenta.
				if _two_mode != "":
					before[a] = _two_start[a]
					before[b] = _two_start[b]
			if _two_mode == "girar":
				var other: int = b if _anchor == a else a
				var pivot: Vector2 = _touches[_anchor]
				var from: Vector2 = before[other] - pivot
				var turn: float = from.angle_to(_touches[other] - pivot)
				rotate_around(pivot, rad_to_deg(turn))
				_panning = true
				get_viewport().set_input_as_handled()
				return
			if _two_mode == "":
				get_viewport().set_input_as_handled()
				return
			var old_mid: Vector2 = (before[a] + before[b]) / 2.0
			var new_mid: Vector2 = (_touches[a] + _touches[b]) / 2.0
			var old_gap: float = before[a].distance_to(before[b])
			var new_gap: float = _touches[a].distance_to(_touches[b])
			var new_size := size if new_gap < 1.0 else size * old_gap / new_gap
			_panning = true
			_move_keeping(old_mid, new_mid, new_size)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_Q, KEY_E]:
		rotate_around(get_viewport().get_visible_rect().size / 2.0, 45.0 if event.keycode == KEY_Q else -45.0)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_move_keeping(event.position, event.position, size / 1.1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_move_keeping(event.position, event.position, size * 1.1)


## Cambia el zoom y mueve la cámara para que el punto del suelo que estaba bajo
## `from_screen` quede ahora bajo `to_screen`.
func _move_keeping(from_screen: Vector2, to_screen: Vector2, new_size: float) -> void:
	var anchor := screen_to_ground(from_screen)
	size = clampf(new_size, MIN_SIZE, MAX_SIZE)
	_apply()
	target += anchor - screen_to_ground(to_screen)
	target.y = 0.0
	target.x = clampf(target.x, bounds.position.x, bounds.end.x)
	target.z = clampf(target.z, bounds.position.y, bounds.end.y)
	_apply()


## Gira la cámara `degrees` dejando quieto el punto del suelo bajo `pivot`.
func rotate_around(pivot: Vector2, degrees: float) -> void:
	var anchor := screen_to_ground(pivot)
	yaw = fposmod(yaw + degrees, 360.0)
	rotation_degrees = Vector3(PITCH_DEG, yaw, 0)
	_apply()
	target += anchor - screen_to_ground(pivot)
	target.y = 0.0
	_apply()


## Hacia dónde está la cámara vista desde el local, en el suelo (x, z), normalizado.
func view_side() -> Vector2:
	var back := global_transform.basis.z
	return Vector2(back.x, back.z).normalized()


func _apply() -> void:
	position = target + global_transform.basis.z * DISTANCE
