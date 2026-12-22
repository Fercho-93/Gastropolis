class_name IsoCamera
extends Camera3D
## Cámara isométrica ortográfica, con gestos como un mapa:
## - Arrastrar con un dedo: el escenario se queda pegado al dedo.
## - Al soltar con el escenario en marcha, sigue deslizando un poco y frena.
## - Dos dedos, como en un mapa: moverlos juntos desplaza, abrir y cerrar hace zoom y girarlos
##   (los dos, o uno quieto y el otro alrededor) gira; todo a la vez si se quiere.
## - Ratón: la rueda hace zoom hacia el puntero y el botón derecho gira (o Q / E).
## - Panel táctil de portátil: pellizcar y desplazar con dos dedos.

const PITCH_DEG := -35.264
const YAW_DEG := 45.0
const DISTANCE := 40.0
## Alto de la vista en casillas: cuanto menos, más cerca y más grande se ve todo.
## Se empieza con el local llenando la pantalla, sea del tamaño que sea (ver fit_layout).
const START_SIZE := 8.0
const MIN_SIZE := 3.5
const MAX_SIZE := 14.0
## Alto de la vista al empezar, en proporción a lo que ocupa el suelo del local en vertical:
## algo menos de 1, para que el restaurante desborde un poco la pantalla.
const FILL_START := 0.89
## Lo mismo para el tope al alejarse: cabe el local entero con sus paredes entre las barras
## del HUD, y poco más, para que el entorno nunca le quite sitio.
const FILL_FAR := 1.25
## Alto aproximado (en píxeles) de la barra de arriba del HUD y de la de abajo, para centrar
## el local en el hueco que queda libre entre ellas.
const HUD_TOP := 100.0
const HUD_BOTTOM := 100.0
## Cuánto puede moverse un dedo (en fracción del alto de pantalla) y seguir siendo un toque.
const TAP_SLOP := 0.035
## Zona por la que se puede mover el centro de la cámara.
const BOUNDS := Rect2(-3, -1, 16, 12)

var target := Vector3.ZERO
## Zona por la que se puede mover el centro de la cámara (se ajusta al tamaño del local).
var bounds := BOUNDS
## Tope al alejarse (se ajusta al tamaño del local; construir puede ampliarlo).
var max_size := MAX_SIZE
## En planta las filas coinciden con la pantalla, incluso al hacer zoom con dos dedos.
var plan_view := false
var _saved_yaw := YAW_DEG
## Dedos en pantalla: índice -> posición.
var _touches := {}
## Dónde se apoyó el dedo (para no mover la cámara con el temblor de un toque).
var _press_start := Vector2.ZERO
var _panning := false
## Giro de la cámara alrededor del local (grados).
var yaw := YAW_DEG
## Gesto de dos dedos en marcha (ver _two_fingers): qué dedos, dónde empezaron y qué está
## activado (mover, zoom, girar). Vacío si no hay dos dedos.
var _two := {}
## Velocidad del deslizamiento al soltar (casillas por segundo) y las últimas posiciones.
var _velocity := Vector3.ZERO
var _samples: Array = []
## Última posición de cada dedo en pantalla, la use quien la use.
var _seen := {}


func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
	size = START_SIZE
	near = 0.1
	far = 200.0
	rotation_degrees = Vector3(PITCH_DEG, yaw, 0)
	_apply()


## Distancia máxima (en píxeles de la vista) para considerar un gesto como toque.
func tap_slop() -> float:
	return get_viewport().get_visible_rect().size.y * TAP_SLOP


func set_plan_view(on: bool) -> void:
	if on == plan_view:
		return
	plan_view = on
	if on:
		_saved_yaw = yaw
	yaw = 0.0 if on else _saved_yaw
	rotation_degrees = Vector3(-90.0 if on else PITCH_DEG, yaw, 0)
	_spin = 0.0
	_settling = false
	_velocity = Vector3.ZERO
	_two = {}
	_apply()


## Encuadra un local de `layout_size` casillas: siempre llena la pantalla, y el tope al
## alejarse va con su tamaño.
func fit_layout(layout_size: Vector2i) -> void:
	bounds = Rect2(-3, -1, layout_size.x + 4, layout_size.y + 2)
	var height := view_height(layout_size)
	size = maxf(height * FILL_START, MIN_SIZE)
	max_size = height * FILL_FAR
	focus(layout_center(layout_size))
	# El centro del local va al centro del hueco libre entre la barra de arriba y la de abajo,
	# no al centro bruto de la pantalla (las dos barras no miden lo mismo).
	var view := get_viewport().get_visible_rect().size
	var free_center := Vector2(view.x / 2.0, (HUD_TOP + view.y - HUD_BOTTOM) / 2.0)
	target += layout_center(layout_size) - screen_to_ground(free_center)
	target.y = 0.0
	_apply()


## Alto que ocupa en la vista (en casillas) el suelo de un local visto en diagonal.
static func view_height(layout_size: Vector2i) -> float:
	return (layout_size.x + layout_size.y) * sqrt(0.5) * sin(deg_to_rad(-PITCH_DEG))


## Centro del suelo de un local: las casillas van centradas en números enteros, de 0 a
## tamaño - 1, así que el centro es (tamaño - 1) / 2 en cada eje.
static func layout_center(layout_size: Vector2i) -> Vector3:
	return Vector3((layout_size.x - 1) / 2.0, 0, (layout_size.y - 1) / 2.0)


## Encuadra un rectángulo del suelo (en casillas) dentro de una zona de la pantalla.
func frame_area(ground: Rect2, screen_area: Rect2) -> void:
	bounds = bounds.merge(ground)
	_velocity = Vector3.ZERO
	target = Vector3(ground.get_center().x, 0, ground.get_center().y)
	_apply()
	for i in 2:
		var box := Rect2(unproject_position(Vector3(ground.position.x, 0, ground.position.y)), Vector2.ZERO)
		for corner in [Vector2(ground.end.x, ground.position.y), ground.end, Vector2(ground.position.x, ground.end.y)]:
			box = box.expand(unproject_position(Vector3(corner.x, 0, corner.y)))
		var scale := maxf(box.size.x / screen_area.size.x, box.size.y / screen_area.size.y)
		# En construcción el catálogo puede ocupar un tercio de la pantalla.
		# El límite del zoom de juego impedía llegar a las esquinas del solar.
		size = maxf(size * scale, MIN_SIZE)
		_apply()
	var box2 := Rect2(unproject_position(Vector3(ground.position.x, 0, ground.position.y)), Vector2.ZERO)
	for corner in [Vector2(ground.end.x, ground.position.y), ground.end, Vector2(ground.position.x, ground.end.y)]:
		box2 = box2.expand(unproject_position(Vector3(corner.x, 0, corner.y)))
	# Con el panel de construir queda poco hueco: ahí se puede ver desde más lejos.
	max_size = maxf(max_size, size)
	target += screen_to_ground(box2.get_center()) - screen_to_ground(screen_area.get_center())
	target.y = 0.0
	_apply()


func focus(point: Vector3) -> void:
	_velocity = Vector3.ZERO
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
	if event is InputEventScreenTouch:
		if event.pressed:
			_seen[event.index] = event.position
		else:
			_seen.erase(event.index)
			_forget(event.index)
	elif event is InputEventScreenDrag:
		# Dónde está de verdad cada dedo, aunque otro use sus arrastres (dibujar, llevar un
		# mueble): así, al empezar un pellizco, no se parte de una posición vieja.
		_seen[event.index] = event.position


## Un dedo que tenía otro (llevar un mueble) pasa a la cámara: al apoyar un segundo dedo,
## se suelta el mueble y los dos pellizcan o giran.
func adopt_touch(index: int, pos: Vector2) -> void:
	_seen[index] = pos
	if not _touches.has(index):
		_touches[index] = pos
		if _touches.size() == 1:
			_press_start = pos
			_panning = false
		elif _touches.size() == 2:
			_begin_two()


## Si el juego pierde el foco (una notificación, cambiar de app), ningún dedo sigue apoyado.
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_touches.clear()
		_seen.clear()
		_two = {}
		_panning = false
		_velocity = Vector3.ZERO


func _forget(index: int) -> void:
	if not _touches.has(index):
		return
	var was := _touches.size()
	_touches.erase(index)
	if was >= 2 and _touches.size() < 2 and _two.get("turn", false):
		_release_spin()
	if _touches.size() >= 2:
		_begin_two()  # quedan dos (o más): el gesto empieza de nuevo con los que siguen
	elif _touches.size() == 1:
		# Del pellizco a un dedo: el que queda vuelve a empezar (sin saltos).
		_two = {}
		_press_start = _touches.values()[0]
		_panning = false
	elif was == 1 and _panning:
		_release_glide()
		_panning = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_velocity = Vector3.ZERO  # tocar la pantalla para el deslizamiento (y el giro)
			_spin = 0.0
			_settling = false
			_touches[event.index] = event.position
			if _touches.size() == 1:
				_press_start = event.position
				_panning = false
				_samples.clear()
			elif _touches.size() == 2:
				_begin_two()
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
		if _touches.size() == 1:
			# El temblor de un toque no mueve la cámara; al pasar el margen, el suelo
			# que tocaste al principio se pone bajo el dedo.
			if not _panning and event.position.distance_to(_press_start) < tap_slop():
				_touches[event.index] = before[event.index]
				get_viewport().set_input_as_handled()
				return
			_panning = true
			_move_keeping(before[event.index], event.position, size)
			_sample()
		elif _two.has("a") and event.index in [_two["a"], _two["b"]]:
			_two_fingers()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_Q, KEY_E]:
		turn_step(1 if event.keycode == KEY_Q else -1)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_move_keeping(event.position, event.position, size / 1.1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_move_keeping(event.position, event.position, size * 1.1)
	elif event is InputEventMouseButton and not event.pressed and event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		_settle()
	elif event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
		_spin = 0.0
		_settling = false
		# Con ratón: arrastrar con el botón derecho (o la rueda pulsada) gira.
		rotate_around(get_viewport().get_visible_rect().size / 2.0, -event.relative.x * 0.3)
	elif event is InputEventMagnifyGesture:
		# Pellizco en un panel táctil (portátil).
		_move_keeping(event.position, event.position, size / maxf(event.factor, 0.01))
	elif event is InputEventPanGesture:
		# Dos dedos en un panel táctil: desplazar.
		var pixels: Vector2 = event.delta * 12.0
		var center := get_viewport().get_visible_rect().size / 2.0
		_move_keeping(center, center - pixels, size)


# --- Dos dedos ---------------------------------------------------------------------------
# Como en un mapa: los dos dedos mueven, acercan y giran a la vez. Para que un pellizco no
# gire sin querer (ni un giro haga zoom), cada cosa se activa al pasar su umbral: mover, al
# desplazar el punto medio; zoom, al cambiar la distancia entre los dedos; girar, al cambiar el
# ángulo entre ellos (ROTATE_UNLOCK). Desde ahí, se calcula todo respecto a cómo estaban los
# dedos y la cámara en ese momento, así nada salta ni se acumulan errores.

## Ángulo entre los dedos (grados) que hay que superar para que el gesto empiece a girar.
const ROTATE_UNLOCK := 10.0
## Los grados del umbral se recuperan mientras se sigue girando: a los CATCH_UP grados más ya
## se ha saldado casi dos tercios, y enseguida lo tocado vuelve a ir con los dedos.
const CATCH_UP := 12.0


## Ángulo en el suelo de un vector de la pantalla: la cámara mira inclinada (PITCH_DEG), así
## que lo que en el suelo va hacia el fondo se ve acortado en vertical.
static func _ground_angle(v: Vector2) -> float:
	return atan2(v.y / sin(deg_to_rad(-PITCH_DEG)), v.x)


## Largo en el suelo (en píxeles de pantalla a lo ancho) de un vector de la pantalla.
static func _ground_len(v: Vector2) -> float:
	return Vector2(v.x, v.y / sin(deg_to_rad(-PITCH_DEG))).length()


func _begin_two() -> void:
	_spin = 0.0
	_settling = false
	_spin_samples.clear()
	var keys: Array = _touches.keys()
	var a: int = keys[0]
	var b: int = keys[1]
	for k in [a, b]:
		_touches[k] = _seen.get(k, _touches[k])
	_two = { "a": a, "b": b, "pa": _touches[a], "pb": _touches[b], "pan": false, "zoom": false, "turn": false }
	_panning = true
	_velocity = Vector3.ZERO


func _two_fingers() -> void:
	var pa: Vector2 = _touches[_two["a"]]
	var pb: Vector2 = _touches[_two["b"]]
	var gap0: Vector2 = _two["pb"] - _two["pa"]
	var gap1: Vector2 = pb - pa
	var mid0: Vector2 = (_two["pa"] + _two["pb"]) / 2.0
	var mid1: Vector2 = (pa + pb) / 2.0
	var slop := tap_slop()
	# Separación medida en el suelo: al girar, los dedos se acercan en vertical solo porque el
	# suelo se ve achatado, y eso no es pellizcar.
	var len0 := gap0.length() if plan_view else _ground_len(gap0)
	var len1 := gap1.length() if plan_view else _ground_len(gap1)
	var stretch := absf(len1 - len0)
	# El ángulo se mide en el suelo, no en la pantalla: la cámara mira inclinada y el suelo se
	# ve achatado; si no, lo que se toca no seguiría a los dedos.
	var turn := angle_difference(_ground_angle(gap0), _ground_angle(gap1))
	var arc := absf(turn) * _ground_len(gap0) / 2.0
	var turned := not plan_view and absf(rad_to_deg(turn)) >= ROTATE_UNLOCK and arc > stretch
	if not _two["pan"] and (mid1.distance_to(mid0) >= slop or stretch >= slop or turned):
		# Empieza el gesto: se guarda la cámara y el punto del suelo bajo los dedos.
		# Hasta aquí la cámara no se ha movido: se cuenta desde que se apoyaron los dedos, así
		# el suelo que tocaron sigue bajo ellos (como al arrastrar con uno).
		_two["pan"] = true
		_two["anchor"] = screen_to_ground(mid0)
		_two["size"] = size
		_two["yaw"] = yaw
		_two["len"] = maxf(len0, 1.0)
	if not _two["pan"]:
		return
	if not _two["zoom"] and stretch >= slop:
		_two["zoom"] = true
	if not _two["turn"] and turned:
		_two["turn"] = true
		# El giro cuenta desde aquí (si no, saltaría de golpe los grados del umbral), y todo
		# se recalcula desde cómo está ahora. Si un dedo está casi quieto, se gira a su
		# alrededor (se queda clavado); si se mueven los dos, alrededor del centro.
		var moved_a: float = pa.distance_to(_two["pa"])
		var moved_b: float = pb.distance_to(_two["pb"])
		if minf(moved_a, moved_b) < maxf(moved_a, moved_b) * 0.35:
			_two["pivot"] = _two["a"] if moved_a < moved_b else _two["b"]
			# El suelo bajo ese dedo, tal como está ahora la cámara.
			_two["anchor"] = screen_to_ground(_touches[_two["pivot"]])
		# El umbral se recupera poco a poco (ver CATCH_UP): sin saltos, pero al rato lo tocado
		# vuelve a ir con los dedos.
		_two["ang_on"] = _ground_angle(gap1)
		_two["owed"] = turn
		_two["t0"] = turn
		_two["last_turn"] = turn
		_two["size"] = size
		_two["yaw"] = yaw
		_two["len"] = maxf(_ground_len(gap1), 1.0)
	var new_size: float = _two["size"]
	if _two["zoom"]:
		new_size = _two["size"] * _two["len"] / maxf(len1, 1.0)
	size = clampf(new_size, MIN_SIZE, max_size)
	var new_yaw: float = _two["yaw"]
	if _two["turn"]:
		# Lo girado = lo que han girado los dedos desde el principio menos lo que aún se debe
		# del umbral, que se va saldando según se sigue girando.
		_two["owed"] *= exp(-absf(angle_difference(_two["last_turn"], turn)) / deg_to_rad(CATCH_UP))
		_two["last_turn"] = turn
		var since: float = angle_difference(_two["ang_on"], _ground_angle(gap1))
		new_yaw += rad_to_deg(since + _two["t0"] - _two["owed"])
		_spin_sample()
	yaw = fposmod(new_yaw, 360.0)
	rotation_degrees = Vector3(-90.0 if plan_view else PITCH_DEG, yaw, 0)
	_apply()
	target += _two["anchor"] - screen_to_ground(_pivot_screen(mid1))
	target.y = 0.0
	_clamp_target()
	_apply()


## Punto de la pantalla que sujeta el suelo: el dedo quieto, si se gira a su alrededor, o
## el centro de los dos dedos.
func _pivot_screen(mid: Vector2) -> Vector2:
	var pivot: int = _two.get("pivot", -1)
	return _touches[pivot] if _touches.has(pivot) else mid


# --- Deslizamiento (inercia) -------------------------------------------------------------
# Al soltar el dedo con el escenario en marcha, sigue un poco y frena, como en el móvil.

## Cuánto frena (por segundo): más alto, frena antes.
const GLIDE_FRICTION := 5.0
## Por debajo de esta velocidad (casillas/s) no desliza.
const GLIDE_MIN := 0.6
const GLIDE_MAX := 40.0


func _sample() -> void:
	_samples.append([Time.get_ticks_msec(), target])
	while _samples.size() > 6:
		_samples.pop_front()


func _release_glide() -> void:
	_velocity = Vector3.ZERO
	if _samples.size() < 2:
		return
	var now := Time.get_ticks_msec()
	var last: Array = _samples.back()
	# Si el dedo se paró antes de soltar, no desliza.
	if now - int(last[0]) > 80:
		return
	var first: Array = _samples.front()
	var dt := float(int(last[0]) - int(first[0])) / 1000.0
	if dt <= 0.0:
		return
	var v: Vector3 = (last[1] - first[1]) / dt
	if v.length() >= GLIDE_MIN:
		_velocity = v.limit_length(GLIDE_MAX)
	_samples.clear()


func _process(delta: float) -> void:
	if not _touches.is_empty():
		return
	_process_turn(delta)
	if _velocity == Vector3.ZERO:
		return
	target += _velocity * delta
	_velocity *= exp(-GLIDE_FRICTION * delta)
	if _velocity.length() < 0.05:
		_velocity = Vector3.ZERO
	var before := target
	_clamp_target()
	if target != before:
		_velocity = Vector3.ZERO  # contra el borde, se para
	_apply()


# --- Giro: inercia y asentado -------------------------------------------------------------
# Al soltar un giro con fuerza, sigue girando y frena; al final (o si se suelta despacio) se
# asienta con suavidad en el múltiplo de 45° más cercano, que es como mejor se ve el local
# (paredes rectas o en diagonal). Q / E giran 45° con la misma animación.

## Grados entre las vistas en las que se asienta.
const TURN_STEP := 45.0
## Por encima de esta velocidad (grados/s) al soltar, sigue girando.
const SPIN_MIN := 70.0
const SPIN_MAX := 540.0
const SPIN_FRICTION := 6.0
## Rapidez del asentado (más alto, más rápido).
const SETTLE_SPEED := 10.0

var _spin := 0.0
var _settling := false
var _yaw_goal := YAW_DEG
var _spin_samples: Array = []


func _spin_sample() -> void:
	_spin_samples.append([Time.get_ticks_msec(), yaw])
	while _spin_samples.size() > 6:
		_spin_samples.pop_front()


func _release_spin() -> void:
	_spin = 0.0
	if _spin_samples.size() >= 2:
		var now := Time.get_ticks_msec()
		var last: Array = _spin_samples.back()
		var first: Array = _spin_samples.front()
		var dt := float(int(last[0]) - int(first[0])) / 1000.0
		if now - int(last[0]) <= 80 and dt > 0.0:
			var rate := rad_to_deg(angle_difference(deg_to_rad(first[1]), deg_to_rad(last[1]))) / dt
			if absf(rate) >= SPIN_MIN:
				_spin = clampf(rate, -SPIN_MAX, SPIN_MAX)
	_spin_samples.clear()
	if _spin == 0.0:
		_settle()


## Va hacia la vista de 45° más cercana (o la siguiente en la dirección en que giraba).
func _settle(direction := 0.0) -> void:
	var steps := yaw / TURN_STEP
	if direction > 0.0:
		steps = ceilf(steps - 0.05)
	elif direction < 0.0:
		steps = floorf(steps + 0.05)
	else:
		steps = roundf(steps)
	_yaw_goal = fposmod(steps * TURN_STEP, 360.0)
	_settling = true


## Gira una vista entera (45°) hacia un lado, con animación (Q / E, botones).
func turn_step(direction: int) -> void:
	var base := _yaw_goal if _settling else roundf(yaw / TURN_STEP) * TURN_STEP
	_yaw_goal = fposmod(base + direction * TURN_STEP, 360.0)
	_spin = 0.0
	_settling = true


func _process_turn(delta: float) -> void:
	if plan_view:
		return
	var center := get_viewport().get_visible_rect().size / 2.0
	if _spin != 0.0:
		rotate_around(center, _spin * delta)
		_spin *= exp(-SPIN_FRICTION * delta)
		if absf(_spin) < SPIN_MIN * 0.6:
			_settle(signf(_spin))
			_spin = 0.0
	elif _settling:
		var left := rad_to_deg(angle_difference(deg_to_rad(yaw), deg_to_rad(_yaw_goal)))
		if absf(left) < 0.05:
			rotate_around(center, left)
			_settling = false
		else:
			rotate_around(center, left * (1.0 - exp(-SETTLE_SPEED * delta)))


## Cambia el zoom y mueve la cámara para que el punto del suelo que estaba bajo
## `from_screen` quede ahora bajo `to_screen`.
func _move_keeping(from_screen: Vector2, to_screen: Vector2, new_size: float) -> void:
	var anchor := screen_to_ground(from_screen)
	size = clampf(new_size, MIN_SIZE, max_size)
	_apply()
	target += anchor - screen_to_ground(to_screen)
	target.y = 0.0
	_clamp_target()
	_apply()


func _clamp_target() -> void:
	target.x = clampf(target.x, bounds.position.x, bounds.end.x)
	target.z = clampf(target.z, bounds.position.y, bounds.end.y)


## Gira la cámara `degrees` dejando quieto el punto del suelo bajo `pivot`.
func rotate_around(pivot: Vector2, degrees: float) -> void:
	if plan_view:
		return
	var anchor := screen_to_ground(pivot)
	yaw = fposmod(yaw + degrees, 360.0)
	rotation_degrees = Vector3(PITCH_DEG, yaw, 0)
	_apply()
	target += anchor - screen_to_ground(pivot)
	target.y = 0.0
	_clamp_target()
	_apply()


## Hacia dónde está la cámara vista desde el local, en el suelo (x, z), normalizado.
func view_side() -> Vector2:
	var back := global_transform.basis.z
	return Vector2(back.x, back.z).normalized()


func _apply() -> void:
	position = target + global_transform.basis.z * DISTANCE
