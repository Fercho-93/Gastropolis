extends Node3D
## Escena principal: une el restaurante 3D, la simulación y el HUD.

@onready var world: Node3D = $World
@onready var camera: IsoCamera = $Camera
@onready var sun: DirectionalLight3D = $Sun
@onready var hud: HUD = $HUD

var _taps := TapDetector.new()
var build := BuildMode.new()
## Sol, cielo, cristales y lámparas según la hora.
var day_light := DayLight.new()
var _fingers := {}
var _drawing := false
var _draw_finger := -1
var _draw_start := Vector2.ZERO
## Arrastre de un mueble ("mueble") o de una pared del local ("x" / "y") con un dedo.
var _grab := ""
var _grab_finger := -1
var _grab_start := Vector2.ZERO
## Dónde está ahora el dedo que lleva el mueble (si llega un segundo dedo, pasa a la cámara).
var _grab_last := Vector2.ZERO
var _grab_moved := false


func _ready() -> void:
	world.setup(Game.sim)
	add_child(day_light)
	day_light.setup(sun, $Fill, ($Environment as WorldEnvironment).environment, world)
	_frame_service()
	hud.show_info("Toca: suelo = ir · persona = hablar · a ti = trabajar")
	hud.toasts.pressed.connect(func(cell: Vector2i): camera.focus(Vector3(cell.x, 0, cell.y)))
	add_child(build)
	build.setup(Game.sim, camera, world.finishes)
	hud.setup_build(build)
	hud.build_button.pressed.connect(_enter_build)
	# Al terminar la obra, el restaurante vuelve a llenar la pantalla (el panel de construir
	# obliga a verlo desde lejos).
	hud.build_panel.done.connect(func():
		build.exit()
		_frame_service())
	# Desde el ordenador se puede ir directo a comprar algo (mesas, equipo de cocina...).
	hud.computer.build_requested.connect(func(tab: String):
		_enter_build()
		hud.build_panel.show_tab(tab))
	# El mueble levantado no se dibuja en su sitio (lo enseña el fantasma).
	build.changed.connect(func(): world.hide_furniture(build.lifted_uid()))
	# Cada obra se nota: el mueble cae a su sitio con polvo; al vender, una nube; al pintar,
	# unos destellos (ver data/efectos.json).
	build.built.connect(func(kind: String, at: Vector3, uid: int):
		world.fx.play(kind, at)
		if uid != -1:
			world.drop_in(uid))
	# Tras ampliar el local se rehace la escena entera y se vuelve a Construir.
	Game.sim.local_resized.connect(func():
		Game.resume_build = { "tab": hud.build_panel.current_tab(), "message": build.message }
		get_tree().reload_current_scene.call_deferred())
	if not Game.resume_build.is_empty():
		var resume: Dictionary = Game.resume_build
		Game.resume_build = {}
		_enter_build()
		hud.build_panel.show_tab(resume["tab"])
		build.message = resume["message"]
		build.refresh()


func _enter_build() -> void:
	hud.dialogue.close()
	if hud.computer.visible:
		hud.computer.close()
	build.enter()


# En _input (y no _unhandled_input) para ver también los arrastres que usa la cámara.
func _input(event: InputEvent) -> void:
	if _grab_with_finger(event):
		return
	# El botón puede cerrar su panel antes de que llegue la suelta táctil.
	# Ese mismo toque nunca debe seleccionar ni pintar lo que había debajo.
	var on_ui: bool = event is InputEventScreenTouch and event.pressed and hud.blocks_point(event.position)
	var tap = _taps.feed(event, _touch_slop(), on_ui)
	if tap != null:
		_on_tap(tap)
	_drag_to_draw(event)


## A escala de solar entero una casilla puede medir menos que la tolerancia
## normal de un toque. El mismo umbral evita reconocer un trazo y un toque a la vez.
func _touch_slop() -> float:
	var slop := camera.tap_slop()
	if build.active and (build.is_drag_tool() or _grab != ""):
		var cell := get_viewport().get_visible_rect().size.y / camera.size
		return minf(slop, maxf(8.0, cell * 0.45))
	return slop


## En construcción, un dedo sobre un mueble lo coge y lo lleva (y uno sobre la flecha de
## una pared la arrastra para ampliar el local), en vez de mover la cámara.
## Devuelve true si el evento ya se ha usado.
func _grab_with_finger(event: InputEvent) -> bool:
	if not build.active:
		_grab = ""
		return false
	if event is InputEventScreenTouch:
		if event.pressed:
			if _grab != "":
				# Un segundo dedo: se suelta y se deja la cámara (con los dos dedos).
				camera.adopt_touch(_grab_finger, _grab_last)
				_release_grab()
				return false
			if hud.blocks_point(event.position) and hud.build_panel.handle_at(event.position) == "":
				return false
			var handle: String = hud.build_panel.handle_at(event.position)
			if handle != "":
				_grab = handle
			elif build.carry_hit(event.position):
				_grab = "mueble"
			else:
				return false
			_grab_finger = event.index
			_grab_start = event.position
			_grab_last = event.position
			_grab_moved = false
			get_viewport().set_input_as_handled()
			return true
		if event.index == _grab_finger and _grab != "":
			var was_moved := _grab_moved
			var grabbed := _grab
			_release_grab()
			get_viewport().set_input_as_handled()
			# Un toque sin arrastrar sobre un mueble es un toque normal (cogerlo, cambiar de mueble).
			if not was_moved and grabbed == "mueble":
				build.tap(event.position)
			return true
	elif event is InputEventScreenDrag and event.index == _grab_finger and _grab != "":
		_grab_last = event.position
		if not _grab_moved and event.position.distance_to(_grab_start) < _touch_slop():
			get_viewport().set_input_as_handled()
			return true
		if not _grab_moved:
			_grab_moved = true
			if _grab == "mueble":
				build.carry_begin(_grab_start)
		if _grab == "mueble":
			build.carry_update(event.position)
		else:
			build.drag_wall(_grab, event.position)
		get_viewport().set_input_as_handled()
		return true
	return false


func _release_grab() -> void:
	if _grab == "mueble":
		build.carry_end()
	_grab = ""
	_grab_finger = -1


## Con una herramienta de dibujo (habitaciones, paredes), un dedo que arrastra dibuja un
## rectángulo o una línea con vista previa, como en los Sims; con dos dedos se mueve la
## cámara. Un toque suelto sigue funcionando (primer y segundo extremo).
func _drag_to_draw(event: InputEvent) -> void:
	if not build.active or not build.is_drag_tool():
		if _drawing:
			build.drag_cancel()
			_drawing = false
		_fingers.clear()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_fingers[event.index] = event.position
			if _fingers.size() == 1:
				_draw_start = event.position
				_draw_finger = event.index if not hud.blocks_point(event.position) else -1
			else:
				# Al soltar un pellizco no se empieza a dibujar con el dedo restante.
				if _drawing:
					build.drag_cancel()
					_drawing = false
				_draw_finger = -1
		else:
			_fingers.erase(event.index)
			if event.index == _draw_finger:
				if _drawing:
					build.drag_end(event.position)
					get_viewport().set_input_as_handled()
				_drawing = false
				_draw_finger = -1
	elif event is InputEventScreenDrag and event.index == _draw_finger and _fingers.size() == 1:
		if not _drawing and event.position.distance_to(_draw_start) >= _touch_slop():
			if not build.wants_drag(_draw_start):
				# Este arrastre es de la cámara (por ejemplo, con tamaño fijo y fuera del plano).
				_draw_finger = -1
				return
			_drawing = true
			build.drag_begin(_draw_start)
		if _drawing:
			build.drag_update(event.position)
			get_viewport().set_input_as_handled()


## En un bar sin mesas, el centro del solar puede estar vacío y dejar a los
## clientes ocultos por los controles superiores. Encuadra el mostrador.
func _frame_service() -> void:
	var sim := Game.sim
	camera.fit_layout(sim.layout.size)
	if not sim.layout.tables.is_empty() or not sim.has_counter_service():
		return
	var seats := sim.layout.counter_seats()
	var area := Rect2(Vector2(seats[0]), Vector2.ZERO)
	for seat in seats:
		area = area.expand(Vector2(seat)).expand(Vector2(sim.layout.counter_target(seat)))
	var center := area.get_center()
	camera.size = minf(camera.size, IsoCamera.view_height(Vector2i(area.size) + Vector2i(4, 4)))
	camera.focus(Vector3(center.x, 0.8, center.y))


## El personal detrás de la vitrina puede quedar bajo el mismo punto de
## pantalla. Se da prioridad a lo que se ve en primer plano.
func _tapped_counter(screen_pos: Vector2, bot: Bot) -> bool:
	var ray := camera.project_ray_origin(screen_pos)
	var direction := camera.project_ray_normal(screen_pos)
	for item in Game.sim.layout.furniture:
		if item["tipo"] not in ["barra_bar", "fogoncillo_bar"]:
			continue
		var pos: Vector2i = item["celda"]
		var counter := AABB(Vector3(pos.x - 0.5, 0, pos.y - 0.5), Vector3(1, 1.2, 1))
		var hit = counter.intersects_ray(ray, direction)
		if hit == null:
			continue
		if bot == null:
			return true
		var center := bot.global_position + Vector3.UP * 0.4 * bot.scale.y
		if direction.dot(center - hit) > 0.3 * bot.scale.y:
			return true
	return false


## Un toque en el mundo: el ordenador se usa, las personas se consultan y el suelo es
## adonde va el gestor.
func _on_tap(screen_pos: Vector2) -> void:
	if hud.blocks_point(screen_pos):
		return
	if build.active:
		build.tap(screen_pos)
		return
	var sim := Game.sim
	var object_id: String = world.object_at(camera, screen_pos)
	var bot: Bot = world.person_at(camera, screen_pos)
	if object_id != "":
		sim.order_manager_use(object_id)
		hud.follow_manager()
		return
	if _tapped_counter(screen_pos, bot):
		hud.open_bar()
		return
	if bot != null:
		if bot.role == Bot.Role.GESTOR:
			hud.open_self_dialogue()
		else:
			sim.order_manager_talk(bot.entity, bot.member_index)
			sim.manager.talk_name = _short_name(bot)
			hud.follow_manager()
		return
	var ground := camera.screen_to_ground(screen_pos)
	var cell := Vector2i(roundi(ground.x), roundi(ground.z))
	if not sim.layout.region.has_point(cell):
		return
	# Las cajas del pedido: el gestor las guarda.
	if world.delivery.at(cell):
		if not sim.pantry.free_box().is_empty():
			sim.set_manager_covering("almacen")
			hud.follow_manager()
		return
	# Una mesa sin recoger o una mancha: el gestor va a limpiarla.
	var table := sim.layout.table_at(cell)
	if table != null and table.dirty and table.cleaner == null:
		sim.order_manager_clean_table(table)
		hud.follow_manager()
		return
	if sim.stains.has(cell) and sim.stains[cell] == null:
		sim.order_manager_mop(cell)
		hud.follow_manager()
		return
	sim.order_manager_walk(cell)
	sim.manager.walk_zone = sim.layout.zone_name_at(sim.manager.destination)
	hud.follow_manager()


func _short_name(bot: Bot) -> String:
	if bot.entity is StaffMember:
		return bot.entity.nombre
	return Conversation.customer_name(bot.entity, bot.member_index)


func _describe(bot: Bot) -> String:
	if bot.role == Bot.Role.GESTOR:
		return "Tú · el gestor del restaurante · " + Game.sim.manager.describe()
	if bot.entity is CustomerGroup:
		var g: CustomerGroup = bot.entity
		var text := "Grupo de %d · %s (%d min) · Ánimo %d%%" % [g.size, g.state_name(), int(g.state_time), roundi(g.mood() * 100)]
		if g.left_angry:
			text += " · " + g.leave_reason
		return text
	if bot.entity is StaffMember:
		var s: StaffMember = bot.entity
		var stats := "Trato %d" % s.trato if s.puesto == StaffMember.ROLE_WAITER else "Habilidad %d" % s.habilidad
		return "%s (%s) · Velocidad %d · %s · Ánimo %d · %s" % [s.nombre, s.rol_name().to_lower(),
				s.velocidad, stats, roundi(s.moral), s.describe_task()]
	return ""
