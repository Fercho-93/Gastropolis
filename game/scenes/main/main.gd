extends Node3D
## Escena principal: une el restaurante 3D, la simulación y el HUD.

@onready var world: Node3D = $World
@onready var camera: IsoCamera = $Camera
@onready var sun: DirectionalLight3D = $Sun
@onready var hud: HUD = $HUD

var _taps := TapDetector.new()
var build := BuildMode.new()
var _day := -1.0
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
	sun.rotation_degrees = Vector3(-55, 30, 0)
	# Luz de relleno fría desde el lado contrario: las caras en sombra no quedan planas.
	$Fill.rotation_degrees = Vector3(-35, -150, 0)
	world.setup(Game.sim)
	camera.fit_layout(Game.sim.layout.size)
	hud.show_info("Toca: suelo = ir · persona = hablar · a ti = trabajar")
	hud.toasts.pressed.connect(func(cell: Vector2i): camera.focus(Vector3(cell.x, 0, cell.y)))
	add_child(build)
	build.setup(Game.sim, camera, world.finishes)
	hud.setup_build(build)
	hud.build_button.pressed.connect(_enter_build)
	hud.build_panel.done.connect(build.exit)
	# Desde el ordenador se puede ir directo a comprar algo (mesas, equipo de cocina...).
	hud.computer.build_requested.connect(func(tab: String):
		_enter_build()
		hud.build_panel.show_tab(tab))
	# El mueble levantado no se dibuja en su sitio (lo enseña el fantasma).
	build.changed.connect(func(): world.hide_furniture(build.lifted_uid()))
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


## Luz del día: sol, cielo, cristales y lámparas cambian con la hora.
func _process(_delta: float) -> void:
	var t := Game.clock.get_hour() + Game.clock.get_minute() / 60.0
	var day := smoothstep(6.5, 9.0, t) * (1.0 - smoothstep(18.5, 21.0, t))
	if absf(day - _day) < 0.004:
		return
	_day = day
	var night := 1.0 - day
	sun.light_energy = lerpf(0.12, 1.0, day)
	$Fill.light_energy = lerpf(0.06, 0.16, day)
	sun.light_color = Color(0.55, 0.6, 0.95).lerp(Color(1.0, 0.93, 0.82), day)
	var env := $Environment.environment as Environment
	env.background_color = Color("141a33").lerp(Color("b4d3f0"), day)
	env.ambient_light_color = Color(0.36, 0.42, 0.7).lerp(Color(0.97, 0.93, 0.88), day)
	env.ambient_light_energy = lerpf(0.42, 0.24, day)
	world.finishes.set_night(night)
	for light in get_tree().get_nodes_in_group("luz_ambiente"):
		light.light_energy = float(light.get_meta("base", 1.0)) * lerpf(0.35, 1.0, night)


func _enter_build() -> void:
	hud.dialogue.close()
	if hud.computer.visible:
		hud.computer.close()
	build.enter()


# En _input (y no _unhandled_input) para ver también los arrastres que usa la cámara.
func _input(event: InputEvent) -> void:
	if _grab_with_finger(event):
		return
	var tap = _taps.feed(event, camera.tap_slop())
	if tap != null:
		_on_tap(tap)
	_drag_to_draw(event)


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
		if not _grab_moved and event.position.distance_to(_grab_start) < camera.tap_slop():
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
			elif _drawing:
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
		if not _drawing and event.position.distance_to(_draw_start) >= camera.tap_slop():
			if not build.wants_drag(_draw_start):
				# Este arrastre es de la cámara (por ejemplo, con tamaño fijo y fuera del plano).
				_draw_finger = -1
				return
			_drawing = true
			build.drag_begin(_draw_start)
		if _drawing:
			build.drag_update(event.position)
			get_viewport().set_input_as_handled()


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
	if bot != null and object_id == "":
		if bot.role == Bot.Role.GESTOR:
			hud.open_self_dialogue()
		else:
			sim.order_manager_talk(bot.entity, bot.member_index)
			sim.manager.talk_name = _short_name(bot)
			hud.follow_manager()
		return
	if object_id != "":
		sim.order_manager_use(object_id)
		hud.follow_manager()
		return
	var ground := camera.screen_to_ground(screen_pos)
	var cell := Vector2i(roundi(ground.x), roundi(ground.z))
	if not sim.layout.region.has_point(cell):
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
