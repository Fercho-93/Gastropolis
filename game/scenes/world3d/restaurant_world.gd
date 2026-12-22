extends Node3D
## Restaurante en 3D: suelo, paredes y muebles, y un Bot por cada cliente y empleado de
## la simulación, colocado donde la simulación dice. Además, el gestor (el jugador).
## Una celda de la rejilla (x, y) mide 1 x 1 y está en el punto 3D (x, 0, y).

## Estado del grupo -> lo que piensan (su color indica el ánimo).
const THOUGHTS := {
	CustomerGroup.State.LLEGANDO: "reloj",
	CustomerGroup.State.EN_COLA: "reloj",
	CustomerGroup.State.ESPERANDO_PEDIR: "?",
	CustomerGroup.State.ESPERANDO_COMIDA: "cubiertos",
	CustomerGroup.State.ESPERANDO_CUENTA: "€",
	CustomerGroup.State.PAGANDO: "€",
}
## Necesidad más urgente de un cliente -> icono del bocadillo.
const NEED_THOUGHTS := { "hambre": "cubiertos", "sed": "copa", "vejiga": "WC", "diversion": "Zz", "comodidad": "!" }
## Como mucho, tantos bocadillos de la IA (lo que hacen o necesitan) a la vez en el local, para
## no llenar la pantalla del móvil; los del estado del grupo (esperar, pagar...) van aparte.
const MAX_AI_THOUGHTS := 6
const WOOD := Color("a0673a")
## Lado de los trozos del césped y la calzada (ver _build_surroundings).
const CHUNK := 6.0
## Ancho de la calzada de delante del local.
const ROAD_WIDTH := 2.4
## Casillas alrededor del local que se dibujan al detalle (lo que alumbran las farolas).
const PLOT_MARGIN := 5.0
## Cuánto siguen el césped y la calle más allá: más de lo que se ve al alejarse del todo.
const GROUND_REACH := 40.0
## Colores apagados, para que destaque el restaurante.
const GRASS := Color("86ad74")
const ROAD := Color("8d959b")
const PAVEMENT := Color("c3c7c5")
## Hacia dónde se mira para "mirar a la cámara".
const TOWARDS_CAMERA := Vector3(1, 0, 1)

var sim: RestaurantSim
## clave -> Bot
var _bots := {}
var _gestor: Bot
var _wave_left := 0.0
## Bocadillos de la IA ya puestos en este fotograma (ver MAX_AI_THOUGHTS).
var _ai_thoughts := 0
## Rótulos del menú de pruebas «Ver IA de clientes»: clave del bot -> Label3D.
var _ai_labels := {}
var _last_group_id := 0
var _selection: MeshInstance3D
## Platos sucios de cada mesa (se ven mientras está sin recoger): mesa -> Node3D
var _dirty_marks := {}
## Manchas del suelo: celda -> MeshInstance3D
var _stain_marks := {}
## Muebles colocados (mesas y decoración): se rehacen al reformar el local.
var _furniture_root: Node3D
## Las cajas del pedido que esperan en la entrada.
var delivery: DeliveryBoxes
## Suelos, paredes, ventanas, cuadros y luces del local.
var finishes: RoomFinishes


func setup(restaurant_sim: RestaurantSim) -> void:
	sim = restaurant_sim
	finishes = RoomFinishes.new()
	add_child(finishes)
	finishes.setup(sim)
	_build_floor()
	_build_furniture()
	_build_ceiling_lights()
	_furniture_root = Node3D.new()
	add_child(_furniture_root)
	_rebuild_placed_furniture()
	sim.layout_changed.connect(_rebuild_placed_furniture)
	_gestor = Bot.new()
	_gestor.setup(Bot.Role.GESTOR, 0)
	_gestor.entity = sim.manager
	add_child(_gestor)
	_gestor.face_direction(TOWARDS_CAMERA)
	var street := preload("res://scenes/world3d/street_life.gd").new()
	add_child(street)
	street.setup(sim)
	# Efectos visuales (vapor, humo, confeti...): escuchan a la simulación.
	fx = FxStage.new()
	add_child(fx)
	fx.setup(sim)
	delivery = DeliveryBoxes.new()
	add_child(delivery)
	delivery.setup(sim)


static func to_world(p: Vector2, y: float = 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


## Objeto del local (id) más cercano a un punto de la pantalla, o "".
func object_at(camera: Camera3D, screen_pos: Vector2) -> String:
	var radius := 0.7 * get_viewport().get_visible_rect().size.y / camera.size
	var best := ""
	var best_d := radius
	for id in sim.layout.objects:
		var cell: Vector2i = sim.layout.objects[id]["celda"]
		var d := camera.unproject_position(Vector3(cell.x, 0.6, cell.y)).distance_to(screen_pos)
		if d < best_d:
			best = id
			best_d = d
	return best


## Personaje más cercano a un punto de la pantalla (o null).
func person_at(camera: Camera3D, screen_pos: Vector2) -> Bot:
	var radius := 0.5 * get_viewport().get_visible_rect().size.y / camera.size
	var best: Bot = null
	var best_d := radius
	for bot in _bots.values() + [_gestor]:
		var p := camera.unproject_position(bot.global_position + Vector3(0, 0.4, 0) * bot.scale.y)
		var d := p.distance_to(screen_pos)
		if d < best_d:
			best = bot
			best_d = d
	return best


func _process(delta: float) -> void:
	if sim == null:
		return
	var seen := {}
	_ai_thoughts = 0
	for g in sim.groups:
		for i in g.members.size():
			var key := "g%d_%d" % [g.id, i]
			seen[key] = true
			var look := Bot.appearance_for({ "entity": g, "member": i })
			var bot := _bot(key, look[0], look[1])
			bot.member_index = i
			_sync_customer(bot, g, i)
	for s in sim.staff:
		var key := "s%d" % s.id
		seen[key] = true
		var look := Bot.appearance_for({ "entity": s, "member": 0 })
		_sync_staff(_bot(key, look[0], look[1]), s)
	for key in _bots.keys():
		if not seen.has(key):
			_bots[key].queue_free()
			_bots.erase(key)
	_update_gestor(delta)
	_face_conversation()
	_sync_dirt()
	# Marca en el suelo el destino del gestor mientras camina.
	var path := sim.manager.mover.path
	_selection.visible = not path.is_empty()
	if not path.is_empty():
		_selection.position = Vector3(path.back().x, 0.01, path.back().y)


func _sync_customer(bot: Bot, g: CustomerGroup, member_index: int) -> void:
	var m := g.members[member_index]
	var moving := m.is_moving() and not m.blocked
	var seated := m.arrived() and g.table != null and sim.layout.is_sittable(m.last_cell)
	bot.entity = g
	bot.position = to_world(m.pos if seated else m.pos + m.jitter)
	bot.pose = Bot.Pose.SENTADO if seated else (Bot.Pose.ANDANDO if moving else Bot.Pose.DE_PIE)
	var mind := g.mind_of(member_index)
	bot.eating = seated and g.state == CustomerGroup.State.COMIENDO
	if mind != null:
		# Come de verdad mientras le queda plato; con el café o una bebida, bebe.
		bot.eating = seated and mind.eat_left > 0.0 and mind.eat_kind == "plato"
		var gesture := mind.gesture if sim.minutes < mind.activity_until else ""
		if gesture == "" and seated and (mind.eat_kind == "cafe" or (mind.drink_left > 0.0 and not bot.eating and int(sim.minutes + member_index * 3) % 4 == 0)):
			gesture = "beber"
		bot.activity = gesture if gesture != "" else "reposo"
	_sync_ai_label(bot, g, member_index)
	if seated:
		bot.face_direction(to_world(Vector2(g.table.cell)) - bot.position)
	elif moving:
		bot.face_direction(to_world(m.facing))
	var mood := g.mood()
	if g.left_angry or mood < 0.35:
		bot.eyes = Bot.Eyes.ENFADADO
	elif mood < 0.65:
		bot.eyes = Bot.Eyes.NORMAL
	else:
		bot.eyes = Bot.Eyes.FELIZ
	if member_index == g.child_member and bot.scale.x > 0.8:
		bot.make_child()
	# Levantan la mano para llamar al camarero si llevan rato esperando.
	bot.waving = member_index == 0 and seated and g.hand_raised()
	bot.set_thought(_thought_for(g, member_index), _mood_color(mood))


## Qué piensa cada miembro del grupo (casi siempre solo uno lo muestra, para no saturar).
func _thought_for(g: CustomerGroup, member_index: int) -> String:
	if sim.minutes < g.shout_until:
		return "¡Oiga!" if member_index == 0 else ""
	if g.is_critic and g.state == CustomerGroup.State.COMIENDO:
		return "lapiz"
	if g.birthday and member_index == 1 and g.state in [CustomerGroup.State.ESPERANDO_COMIDA, CustomerGroup.State.COMIENDO]:
		return "tarta"
	if g.state == CustomerGroup.State.SALIENDO:
		if member_index != 0:
			return ""
		if g.left_angry:
			return "!"
		return "corazon" if g.satisfaction >= 80.0 else ""
	# Lo que piensa por la IA (cada persona la suya); si no, solo el primero del grupo.
	var ai := _ai_thought(g, member_index)
	if ai != "":
		return ai
	if member_index != 0:
		return ""
	if g.state == CustomerGroup.State.COMIENDO:
		return "corazon" if g.mood() > 0.85 and g.state_time < 6.0 else ""
	return THOUGHTS.get(g.state, "")


## Lo que dice el bocadillo por la IA: el icono de lo que hace (móvil, foto, copa...) o, si
## algo le aprieta mucho, su necesidad más urgente. Con un tope para todo el local.
func _ai_thought(g: CustomerGroup, member_index: int) -> String:
	var mind := g.mind_of(member_index)
	if mind == null or _ai_thoughts >= MAX_AI_THOUGHTS or g.state == CustomerGroup.State.SALIENDO:
		return ""
	var icon := mind.icon if sim.minutes < mind.activity_until else ""
	if icon == "":
		var need := mind.needs.most_urgent()
		if need != "" and mind.needs.urgency(need) > 0.55 and NEED_THOUGHTS.has(need):
			icon = NEED_THOUGHTS[need]
	if icon != "":
		_ai_thoughts += 1
	return icon


## Menú de pruebas: encima de cada cliente, lo que hace y sus tres mejores opciones.
func _sync_ai_label(bot: Bot, g: CustomerGroup, member_index: int) -> void:
	var key := "g%d_%d" % [g.id, member_index]
	var label: Label3D = _ai_labels.get(key)
	if not DebugActions.show_customer_ai:
		if label != null:
			label.queue_free()
			_ai_labels.erase(key)
		return
	if label == null or not is_instance_valid(label):
		label = Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 22
		label.outline_size = 6
		label.position = Vector3(0, 1.6, 0)
		label.no_depth_test = true
		bot.add_child(label)
		_ai_labels[key] = label
	label.text = sim.customers.ai.debug_label(g, member_index)


static func _mood_color(mood: float) -> Color:
	if mood < 0.5:
		return Color("d9433b").lerp(Color("e0b43b"), mood * 2.0)
	return Color("e0b43b").lerp(Color("4caf50"), (mood - 0.5) * 2.0)


func _sync_staff(bot: Bot, s: StaffMember) -> void:
	bot.entity = s
	bot.position = to_world(s.mover.pos)
	bot.carrying = s.is_carrying_food()
	_carry_box(bot, s.task)
	bot.eyes = Bot.Eyes.FELIZ if s.moral >= 40.0 else Bot.Eyes.NORMAL
	# Vida propia (StaffLife): el gesto de lo que hace por su cuenta y, como mucho unos pocos
	# a la vez, su bocadillo («Zzz», «café», «!», un corazón...).
	var moving := s.mover.is_moving() and not s.mover.blocked
	bot.activity = "" if moving else s.activity
	bot.set_thought(s.bubble, Color("ffcdd2") if s.bubble == "!" else Color.WHITE)
	if s.activity == "discutir":
		bot.eyes = Bot.Eyes.ENFADADO
	elif s.activity == "bostezar":
		bot.eyes = Bot.Eyes.CERRADOS
	if s.puesto == StaffMember.ROLE_COOK:
		if moving:
			bot.pose = Bot.Pose.ANDANDO
			bot.face_direction(to_world(s.mover.facing))
			return
		bot.pose = Bot.Pose.TRABAJANDO if not s.tickets.is_empty() and s.activity == "" else Bot.Pose.DE_PIE
		# Mira al mueble que usa en este paso de la receta (en su fogón, a los fuegos).
		var look: Vector2i = s.kitchen_step.get("mira", Vector2i(1, 0))
		if s.mover.last_cell != s.kitchen_step.get("celda", s.home):
			look = Vector2i(1, 0)
		bot.face_direction(Vector3(look.x, 0, look.y))
		return
	_pose_for_task(bot, s.mover, s.task)


## Con una caja del pedido en brazos, camino del almacén o de la nevera.
func _carry_box(bot: Bot, task: Dictionary) -> void:
	var with_box: bool = task.get("fase", "") == "llevar_caja"
	bot.carrying_box = ("fria" if task["caja"]["frio"] else "seca") if with_box else ""


## Postura y orientación de quien hace tareas de sala (camareros y el gestor).
func _pose_for_task(bot: Bot, mover: Mover, task: Dictionary) -> void:
	var phase: String = task.get("fase", "")
	if mover.is_moving() and not mover.blocked:
		bot.pose = Bot.Pose.ANDANDO
		bot.face_direction(to_world(mover.facing))
		return
	var working := phase == "atender" or phase == "recoger"
	bot.pose = Bot.Pose.TRABAJANDO if working else Bot.Pose.DE_PIE
	var look_at = null
	if phase == "atender":
		var g = task.get("grupo")
		if g != null and g.table != null and task["tipo"] != "acomodar":
			look_at = g.table.cell
		elif task.has("mesa"):
			look_at = task["mesa"].cell
		elif task.has("celda"):
			look_at = task["celda"] + Vector2i(0, 1)
		elif g != null and not g.members.is_empty():
			look_at = g.members[0].last_cell
	if phase == "recoger":
		bot.face_direction(Vector3(1, 0, 0))
	elif look_at != null:
		bot.face_direction(to_world(Vector2(look_at)) - bot.position)
	elif not working:
		bot.face_direction(TOWARDS_CAMERA)


## Platos sucios en las mesas sin recoger y manchas en el suelo.
## Mesas, sillas y decoración, según los muebles que hay ahora en el local.
var _hidden_uid := -1
## Efectos visuales (vapor, humo, confeti, el polvo de las obras...).
var fx: FxStage
## Desde qué altura cae un mueble al ponerlo (metros).
const DROP_HEIGHT := 0.35


func _rebuild_placed_furniture() -> void:
	for child in _furniture_root.get_children():
		child.queue_free()
	for f in sim.layout.furniture:
		var model := FurnitureModels.build(sim.layout.catalog[f["tipo"]], f["rot"], false, f.get("variante", ""))
		model.position = Vector3(f["celda"].x, 0, f["celda"].y)
		model.set_meta("uid", f["uid"])
		model.visible = f["uid"] != _hidden_uid
		_furniture_root.add_child(model)


## Un mueble recién puesto cae desde un poco más arriba, se aplasta al tocar el suelo y
## recupera su forma (como si pesara), y levanta un poco de polvo.
func drop_in(uid: int) -> void:
	for model in _furniture_root.get_children():
		if model.is_queued_for_deletion() or model.get_meta("uid", -2) != uid:
			continue
		var rest: Vector3 = model.position
		model.position = rest + Vector3(0, DROP_HEIGHT, 0)
		model.scale = Vector3(0.94, 1.08, 0.94)
		var tw := model.create_tween()
		tw.tween_property(model, "position", rest, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(model, "scale", Vector3(1.08, 0.88, 1.08), 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(model, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Esconde el mueble que se ha levantado en el modo construcción (-1: ninguno).
func hide_furniture(uid: int) -> void:
	if uid == _hidden_uid:
		return
	_hidden_uid = uid
	for model in _furniture_root.get_children():
		if not model.is_queued_for_deletion():
			model.visible = model.get_meta("uid", -2) != uid


func _sync_dirt() -> void:
	for t in sim.layout.tables:
		if not _dirty_marks.has(t):
			_dirty_marks[t] = _make_dirty_plates(t)
		_dirty_marks[t].visible = t.dirty
		_dirty_marks[t].position = Vector3(t.cell.x, 0.47, t.cell.y)
	for t in _dirty_marks.keys():
		if not sim.layout.tables.has(t):
			_dirty_marks[t].queue_free()
			_dirty_marks.erase(t)
	for cell in sim.stains:
		if not _stain_marks.has(cell):
			var stain := MeshInstance3D.new()
			var disc := CylinderMesh.new()
			disc.top_radius = 0.5
			disc.bottom_radius = 0.5
			disc.height = 0.01
			stain.mesh = disc
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.45, 0.33, 0.2, 0.75)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.roughness = 0.3
			stain.material_override = mat
			var h := hash(cell)
			stain.scale = Vector3(0.45 + (h % 7) * 0.03, 1, 0.3 + (h % 5) * 0.03)
			stain.rotation.y = float(h % 31) * 0.2
			stain.position = Vector3(cell.x + ((h % 9) - 4) * 0.03, 0.006, cell.y + ((h % 11) - 5) * 0.03)
			add_child(stain)
			_stain_marks[cell] = stain
	for cell in _stain_marks.keys():
		if not sim.stains.has(cell):
			_stain_marks[cell].queue_free()
			_stain_marks.erase(cell)


func _make_dirty_plates(t: RestaurantLayout.Table) -> Node3D:
	var node := Node3D.new()
	node.position = Vector3(t.cell.x, 0.47, t.cell.y)
	add_child(node)
	var plate := Bot.material(Color("e8e4dc"))
	var leftover := Bot.material(Color("8d6e4c"))
	var spots := [Vector3(-0.15, 0, -0.12), Vector3(0.14, 0, 0.1), Vector3(0.12, 0.02, -0.14)]
	for i in spots.size():
		var p := MeshInstance3D.new()
		p.mesh = Bot.resources()["cylinder"]
		p.material_override = plate
		p.scale = Vector3(0.2, 0.015 + i * 0.012, 0.2)
		p.position = spots[i]
		node.add_child(p)
		var crumb := MeshInstance3D.new()
		crumb.mesh = Bot.resources()["sphere"]
		crumb.material_override = leftover
		crumb.scale = Vector3(0.06, 0.02, 0.05)
		crumb.position = spots[i] + Vector3(0.03, 0.02 + i * 0.012, 0)
		node.add_child(crumb)
	return node


## Durante una conversación, el gestor y la otra persona se miran.
func _face_conversation() -> void:
	var m := sim.manager
	if m.state != Manager.State.HABLANDO:
		return
	var e = m.talking_to["entity"]
	var key := "s%d" % e.id if e is StaffMember else "g%d_%d" % [e.id, m.talking_to["member"]]
	if not _bots.has(key):
		return
	var other: Bot = _bots[key]
	_gestor.face_direction(other.position - _gestor.position)
	other.face_direction(_gestor.position - other.position)


## El gestor saluda cada vez que llega un grupo nuevo.
func _update_gestor(delta: float) -> void:
	var newest := 0
	for g in sim.groups:
		newest = maxi(newest, g.id)
	if newest > _last_group_id:
		_wave_left = 2.0
	_last_group_id = maxi(_last_group_id, newest)
	_wave_left -= delta * maxf(1.0, Game.clock.speed)
	var m := sim.manager
	_gestor.position = to_world(m.mover.pos)
	if m.mover.is_moving() and not m.mover.blocked:
		_gestor.pose = Bot.Pose.ANDANDO
		_gestor.face_direction(to_world(m.mover.facing))
	elif m.state == Manager.State.USANDO:
		var cell: Vector2i = sim.layout.objects[m.using]["celda"]
		_gestor.pose = Bot.Pose.SENTADO if sim.layout.objects[m.using]["sentado"] else Bot.Pose.DE_PIE
		_gestor.face_direction(to_world(Vector2(cell)) - _gestor.position)
	elif m.state == Manager.State.TRABAJANDO:
		_pose_for_task(_gestor, m.mover, m.task)
	else:
		_gestor.pose = Bot.Pose.DE_PIE
	_gestor.carrying = (m.task.get("tipo", "") == "servir" and m.task.get("fase", "") == "ir_mesa") \
			or (m.state == Manager.State.USANDO and m.using == "cafetera")
	_carry_box(_gestor, m.task)
	# El cansancio se le nota en la cara.
	if m.energy < 20.0:
		_gestor.eyes = Bot.Eyes.CERRADOS
		_gestor.set_thought("Zzz", Color("90a4ae"))
	else:
		_gestor.eyes = Bot.Eyes.NORMAL if m.energy < 50.0 else Bot.Eyes.FELIZ
		_gestor.set_thought("")
	_gestor.waving = _wave_left > 0.0 and m.state == Manager.State.LIBRE


func _bot(key: String, role: Bot.Role, seed_value: int) -> Bot:
	# Si cambia de rol (el gestor le asigna otro trabajo), se le cambia el uniforme.
	if _bots.has(key) and _bots[key].role != role:
		_bots[key].queue_free()
		_bots.erase(key)
	if not _bots.has(key):
		var bot := Bot.new()
		bot.setup(role, seed_value)
		add_child(bot)
		_bots[key] = bot
	return _bots[key]


# --- Escenario -------------------------------------------------------------

func _build_floor() -> void:
	_selection = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.98, 0.98)
	_selection.mesh = plane
	var sel_mat := StandardMaterial3D.new()
	sel_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sel_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sel_mat.albedo_color = Color(1, 1, 1, 0.45)
	_selection.material_override = sel_mat
	_selection.visible = false
	add_child(_selection)


func _build_furniture() -> void:
	var layout := sim.layout
	# Barra entre el comedor y la cocina: frente de listones de madera hacia el comedor, encimera
	# blanca de mármol y una tira de luz cálida abajo.
	for cell in layout.counter_cells:
		var p := Vector3(cell.x, 0, cell.y)
		_box(Vector3(0.9, 0.82, 0.98), p + Vector3(0, 0.41, 0), Color("b07a4a"))
		for side in [-1.0, 1.0]:
			for i in 5:
				_box(Vector3(0.03, 0.72, 0.06), p + Vector3(side * 0.46, 0.42, -0.4 + i * 0.2), Color("94633a"))
			var strip := _emit(_box(Vector3(0.03, 0.04, 1.0), p + Vector3(side * 0.47, 0.05, 0), Color("ffd59a")), Color("ffc36b"), 1.6)
			strip.set_meta("base", 2.2)
			strip.set_meta("dia", 0.5)
			strip.add_to_group("brillo")
		_box(Vector3(1.1, 0.06, 1.0), p + Vector3(0, 0.85, 0), Color("f5f3ee"))
	_bar_items()
	_build_partitions()
	for cell in layout.cook_stations:
		var p := Vector3(cell.x + 1, 0, cell.y)
		_box(Vector3(0.9, 0.75, 0.9), p + Vector3(0, 0.375, 0), Color("3d4248"))
		_box(Vector3(0.92, 0.03, 0.92), p + Vector3(0, 0.765, 0), Color("c7ccd1"))
		for dz in [-0.2, 0.2]:
			_emit(_box(Vector3(0.24, 0.02, 0.24), p + Vector3(0, 0.79, dz), Color("e2553b")), Color("e2553b"), 1.0)
		_cyl(0.12, 0.11, 0.16, p + Vector3(0, 0.88, -0.2), Color("b8bec4"))
		_cyl(0.13, 0.11, 0.05, p + Vector3(0, 0.82, 0.2), Color("2a2d34"))
		# Campana de humos encima.
		_box(Vector3(0.8, 0.16, 0.8), p + Vector3(0.05, 1.55, 0), Color("c7ccd1"))
		_box(Vector3(0.26, 0.5, 0.26), p + Vector3(0.1, 1.85, 0), Color("aab1b7"))
	_build_office()
	_build_coffee_machine()
	for zone in layout.zones:
		if not zone["bloqueada"]:
			continue
		_build_storage(zone["rect"])
	_build_surroundings()


## Encima de la barra: caja registradora, vitrina con bollería, vasos y alguna planta.
func _bar_items() -> void:
	var cells: Array = sim.layout.counter_cells.duplicate()
	cells.sort_custom(func(a: Vector2i, b: Vector2i): return a.y < b.y)
	var coffee: Vector2i = sim.layout.objects.get("cafetera", {}).get("celda", Vector2i(-99, -99))
	cells = cells.filter(func(c: Vector2i): return c != coffee)
	if cells.is_empty():
		return
	var top := 0.88
	# Caja registradora, en el extremo de abajo (junto a la puerta de la cocina).
	var reg := Vector3(cells.back().x, top, cells.back().y)
	_box(Vector3(0.34, 0.12, 0.3), reg + Vector3(0, 0.06, 0), Color("2f3236"))
	var screen := _box(Vector3(0.04, 0.16, 0.24), reg + Vector3(0.08, 0.2, 0), Color("7fc8f0"))
	_emit(screen, Color("7fc8f0"), 0.6)
	if cells.size() >= 2:
		# Vitrina de cristal con bollería.
		var v := Vector3(cells[cells.size() - 2].x, top, cells[cells.size() - 2].y)
		_box(Vector3(0.6, 0.05, 0.84), v + Vector3(0, 0.025, 0), Color("b07a4a"))
		for k in 6:
			var pastry := _cyl(0.07, 0.08, 0.05, v + Vector3(-0.12 + (k % 2) * 0.24, 0.08, -0.28 + (k / 2) * 0.28), Color("e0a458"))
			pastry.scale = Vector3(1, 1, 1.4)
		for corner in [Vector3(-0.29, 0, -0.41), Vector3(0.29, 0, -0.41), Vector3(-0.29, 0, 0.41), Vector3(0.29, 0, 0.41)]:
			_box(Vector3(0.025, 0.34, 0.025), v + corner + Vector3(0, 0.22, 0), Color("c9a15a"))
		_box(Vector3(0.62, 0.02, 0.86), v + Vector3(0, 0.4, 0), Color("c9a15a"))
		var glass := _box(Vector3(0.58, 0.34, 0.82), v + Vector3(0, 0.22, 0), Color(0.8, 0.92, 1.0, 0.38))
		var gm := (glass.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.roughness = 0.1
		glass.material_override = gm
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(0, cells.size() - 2):
		var c := Vector3(cells[i].x, top, cells[i].y)
		match i % 3:
			0:
				# Planta pequeña en maceta blanca.
				_cyl(0.08, 0.06, 0.14, c + Vector3(0, 0.07, 0), Color("f3efe7"))
				var leaf := _cyl(0.0, 0.14, 0.22, c + Vector3(0, 0.24, 0), Color("5d9e4f"))
				leaf.scale = Vector3(1, 1, 1)
			1:
				# Vasos boca abajo sobre un paño.
				_box(Vector3(0.3, 0.01, 0.5), c + Vector3(0, 0.005, 0), Color("dfe9f2"))
				for k in 4:
					var g := _cyl(0.035, 0.03, 0.1, c + Vector3(-0.06 + (k % 2) * 0.12, 0.06, -0.12 + (k / 2) * 0.24), Color(0.85, 0.94, 1.0, 0.6))
					var mat := (g.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
					mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					g.material_override = mat
			2:
				# Grifo de cerveza.
				_box(Vector3(0.1, 0.36, 0.1), c + Vector3(0.1, 0.18, 0), Color("c7ccd1"))
				_box(Vector3(0.1, 0.04, 0.34), c + Vector3(0.1, 0.36, 0), Color("c7ccd1"))
				for k in 2:
					_cyl(0.015, 0.015, 0.14, c + Vector3(0.02, 0.3, -0.12 + k * 0.24), Color("2f3236"))


## Tabiques que cierran la cocina, el almacén y el despacho entre sí (son decorado: por ahí
## no pasa nadie). Con azulejo blanco por el lado de la cocina.
func _build_partitions() -> void:
	var kitchen := Rect2i()
	var storage := Rect2i()
	for zone in sim.layout.zones:
		match zone["nombre"]:
			"Cocina":
				kitchen = zone["rect"]
			"Almacén":
				storage = zone["rect"]
	if not kitchen.has_area() or not storage.has_area():
		return
	var height := 1.15
	var x0 := kitchen.position.x - 0.5
	var width := float(kitchen.size.x)
	var cx := x0 + width / 2.0
	var z1 := kitchen.end.y - 0.5
	_box(Vector3(width, height, 0.12), Vector3(cx, height / 2.0, z1), Color("f3ece0"))
	_box(Vector3(width, height - 0.1, 0.02), Vector3(cx, height / 2.0 + 0.05, z1 - 0.07), Color("f4f6f7"))
	_box(Vector3(width + 0.04, 0.05, 0.16), Vector3(cx, height + 0.02, z1), Color("fbf8f2"))
	var z2 := storage.end.y - 0.5
	_box(Vector3(width, height, 0.12), Vector3(cx, height / 2.0, z2), Color("f3ece0"))
	_box(Vector3(width + 0.04, 0.05, 0.16), Vector3(cx, height + 0.02, z2), Color("fbf8f2"))
	_box(Vector3(width, 0.1, 0.03), Vector3(cx, 0.05, z2 + 0.07), Color("8a5a35"))
	# Del lado del comedor, el almacén queda tras un tabique con zócalo.
	var zc := (z1 + z2) / 2.0
	_box(Vector3(0.12, height, z2 - z1), Vector3(x0, height / 2.0, zc), Color("f3ece0"))
	_box(Vector3(0.03, 0.6, z2 - z1), Vector3(x0 - 0.07, 0.3, zc), Color("7f9f83"))
	_box(Vector3(0.04, 0.04, z2 - z1), Vector3(x0 - 0.08, 0.62, zc), Color("fbf8f2"))
	_box(Vector3(0.16, 0.05, z2 - z1 + 0.04), Vector3(x0, height + 0.02, zc), Color("fbf8f2"))


## Almacén: estanterías metálicas con cajas, sacos y botes.
func _build_storage(rect: Rect2i) -> void:
	var colors := [Color("c49a6c"), Color("d8b386"), Color("b5885a"), Color("e8d9c0")]
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var p := Vector3(x, 0, y)
			if (x - rect.position.x) % 2 == 0:
				for corner in [Vector3(-0.4, 0, -0.35), Vector3(0.4, 0, -0.35), Vector3(-0.4, 0, 0.35), Vector3(0.4, 0, 0.35)]:
					_box(Vector3(0.04, 1.4, 0.04), p + corner + Vector3(0, 0.7, 0), Color("9aa2a9"))
				for level in 3:
					var ly := 0.12 + level * 0.5
					_box(Vector3(0.86, 0.03, 0.76), p + Vector3(0, ly, 0), Color("c7ccd1"))
					var h := hash(Vector3i(x, y, level))
					for k in 3:
						var size := 0.18 + float((h >> (k * 3)) % 4) * 0.03
						var c: Color = colors[(h + k) % colors.size()]
						if (h + k) % 5 == 0:
							_cyl(size * 0.4, size * 0.4, size, p + Vector3(-0.27 + k * 0.27, ly + size / 2.0 + 0.015, 0.05), Color("e6e1d5"))
						else:
							_box(Vector3(size, size, size), p + Vector3(-0.27 + k * 0.27, ly + size / 2.0 + 0.015, 0.0), c)
			else:
				_box(Vector3(0.6, 0.42, 0.5), p + Vector3(0, 0.21, 0), Color("c49a6c"))
				_box(Vector3(0.62, 0.02, 0.06), p + Vector3(0, 0.3, 0), Color("a37c52"))
				_box(Vector3(0.44, 0.34, 0.4), p + Vector3(0.04, 0.59, 0), Color("d8b386"))
				_cyl(0.16, 0.18, 0.34, p + Vector3(-0.25, 0.17, 0.3), Color("efe6cf"))


## Fuera del local, lo justo para situarlo: césped liso, una calle estrecha delante con su
## acera y sus farolas, tres árboles y dos arriates. El césped y la calle siguen hasta más allá
## de lo que alcanza la cámara, así nunca se ve hueco vacío alrededor del restaurante.
func _build_surroundings() -> void:
	var plot := plot_rect()
	var street_x := float(sim.layout.region.position.x)
	var road_x := street_x - 0.5 - ROAD_WIDTH / 2.0
	var far := plot.grow(GROUND_REACH)
	# Cerca del local, el césped y la calzada van en trozos: cada pieza recibe un número
	# limitado de luces y así cada farola ilumina su trozo. Lejos, donde no llega ninguna,
	# bastan cuatro piezas grandes de césped y dos de calzada.
	for piece in _chunks(plot):
		_ground(piece, -0.15, GRASS)
	for ring in _ring(far, plot):
		_ground(ring, -0.15, GRASS)
	var road := Rect2(road_x - ROAD_WIDTH / 2.0, plot.position.y, ROAD_WIDTH, plot.size.y)
	for piece in _chunks(road):
		_ground(piece, -0.12, ROAD)
	_ground(Rect2(road.position.x, far.position.y, ROAD_WIDTH, plot.position.y - far.position.y), -0.12, ROAD)
	_ground(Rect2(road.position.x, plot.end.y, ROAD_WIDTH, far.end.y - plot.end.y), -0.12, ROAD)
	# Acera y bordillo a lo largo de toda la calle.
	_ground(Rect2(street_x - 0.5, far.position.y, 1.2, far.size.y), -0.11, PAVEMENT)
	_box(Vector3(0.2, 0.14, far.size.y), Vector3(street_x - 0.6, -0.12, far.get_center().y), Color("d9dcdc"))
	var w := float(sim.layout.size.x)
	var h := float(sim.layout.size.y)
	# Farolas a lo largo del bordillo (de noche alumbran la calle).
	for lz in range(-1, int(h) + 2, 4):
		_street_lamp(Vector3(street_x - 0.45, 0, lz + 3.0))
	# Pocos árboles, en las esquinas de la parcela, y arriates de flores junto al local.
	_tree(Vector3(w + 1.6, 0, 0.6), 1.0)
	_tree(Vector3(w + 1.8, 0, h + 1.4), 0.9)
	_tree(Vector3(1.2, 0, h + 1.8), 0.95)
	_flower_bed(Vector3(w * 0.45, 0, h + 0.6), 2.4)
	_flower_bed(Vector3(w + 0.6, 0, h * 0.5), 2.0, true)
	# Lo de la fachada lo pone el jugador: lo dibuja FacadeView (ver Facade).


## Alrededores del local que se dibujan al detalle (en casillas): hasta donde llega la luz de
## las farolas.
func plot_rect() -> Rect2:
	var x0 := float(sim.layout.region.position.x) - 0.5 - PLOT_MARGIN
	var z0 := -PLOT_MARGIN
	return Rect2(x0, z0, float(sim.layout.size.x) + PLOT_MARGIN - x0, float(sim.layout.size.y) + PLOT_MARGIN * 2.0)


## Pieza lisa de suelo con la cara de arriba a la altura `top`. No da sombra.
func _ground(rect: Rect2, top: float, color: Color) -> void:
	var piece := _box(Vector3(rect.size.x, 0.1, rect.size.y), Vector3(rect.get_center().x, top - 0.05, rect.get_center().y), color)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Parte un rectángulo en trozos de CHUNK casillas de lado como mucho.
static func _chunks(rect: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var x := rect.position.x
	while x < rect.end.x - 0.01:
		var z := rect.position.y
		while z < rect.end.y - 0.01:
			out.append(Rect2(x, z, minf(CHUNK, rect.end.x - x), minf(CHUNK, rect.end.y - z)))
			z += CHUNK
		x += CHUNK
	return out


## Lo que queda de `outer` al quitarle `inner`, en cuatro rectángulos.
static func _ring(outer: Rect2, inner: Rect2) -> Array[Rect2]:
	return [
		Rect2(outer.position.x, outer.position.y, outer.size.x, inner.position.y - outer.position.y),
		Rect2(outer.position.x, inner.end.y, outer.size.x, outer.end.y - inner.end.y),
		Rect2(outer.position.x, inner.position.y, inner.position.x - outer.position.x, inner.size.y),
		Rect2(inner.end.x, inner.position.y, outer.end.x - inner.end.x, inner.size.y),
	]


## Arriate: un marco de madera con tierra y matas de flores de colores.
func _flower_bed(at: Vector3, length: float, along_z := false) -> void:
	var size := Vector3(0.6, 0.22, length) if along_z else Vector3(length, 0.22, 0.6)
	_box(size, at + Vector3(0, 0.0, 0), Color("b98858"))
	_box(size - Vector3(0.12, 0.0, 0.12), at + Vector3(0, 0.02, 0), Color("6b4a32"))
	var colors := [Color("f2a6b8"), Color("fff1a8"), Color("c9a6f2"), Color("ffffff")]
	var n := int(length / 0.45)
	for i in n:
		var t := -length / 2.0 + 0.25 + i * (length - 0.5) / maxf(1.0, n - 1.0)
		var p := at + (Vector3(0, 0.2, t) if along_z else Vector3(t, 0.2, 0))
		var bush := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.2
		mesh.height = 0.32
		mesh.radial_segments = 10
		mesh.rings = 5
		bush.mesh = mesh
		bush.material_override = _mat(Color("6aa84f") if i % 2 == 0 else colors[(i / 2) % colors.size()])
		bush.position = p
		bush.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bush)


func _tree(at: Vector3, size: float) -> void:
	_cyl(0.08 * size, 0.11 * size, 1.0 * size, at + Vector3(0, 0.5 * size, 0), Color("7a5232"))
	var greens := [Color("6aa84f"), Color("4f8f3f"), Color("8cc063")]
	var spots := [Vector3(0, 1.3, 0), Vector3(0.35, 1.15, 0.15), Vector3(-0.3, 1.2, 0.2), Vector3(0.05, 1.6, -0.1), Vector3(-0.15, 1.1, -0.35)]
	for i in spots.size():
		var leaf := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.5 * size * (0.9 - 0.08 * (i % 3))
		mesh.height = mesh.radius * 2.0
		mesh.radial_segments = 12
		mesh.rings = 6
		leaf.mesh = mesh
		leaf.material_override = _mat(greens[i % 3])
		leaf.position = at + spots[i] * size
		add_child(leaf)


## Farola: de día apagada; al anochecer se enciende y alumbra la acera y la calzada.
func _street_lamp(at: Vector3) -> void:
	_cyl(0.03, 0.04, 1.9, at + Vector3(0, 0.95, 0), Color("2f3236"))
	_cyl(0.08, 0.1, 0.06, at + Vector3(0, 0.03, 0), Color("2f3236"))
	var head := _emit(_cyl(0.08, 0.06, 0.18, at + Vector3(0, 1.98, 0), Color("fff1cf")), Color("ffc978"), 0.8)
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.set_meta("base", 3.0)
	head.set_meta("dia", 0.0)
	head.add_to_group("brillo")
	_cyl(0.0, 0.12, 0.08, at + Vector3(0, 2.11, 0), Color("2f3236"))
	var light := OmniLight3D.new()
	light.light_color = Color("ffc47a")
	light.omni_range = 5.0
	light.omni_attenuation = 1.3
	light.position = at + Vector3(0, 1.75, 0)
	light.set_meta("base", 3.0)
	light.set_meta("dia", 0.0)
	light.add_to_group("luz_ambiente")
	add_child(light)


## Luces del techo del local (no se ven: el local no tiene techo). Focos que miran hacia
## abajo, para que alumbren la sala y no se salgan al césped de fuera. De día dan un poco de
## calidez; de noche son las que alumbran la sala, en una rejilla de uno cada 3 casillas.
func _build_ceiling_lights() -> void:
	var layout := sim.layout
	for x in range(1, layout.size.x - 1, 3):
		for y in range(1, layout.size.y - 1, 3):
			var light := SpotLight3D.new()
			light.light_color = Color("ffd29a")
			light.spot_range = 4.0
			light.spot_angle = 42.0
			light.spot_angle_attenuation = 0.6
			light.spot_attenuation = 0.8
			light.position = Vector3(minf(x + 0.5, layout.size.x - 2.0), 2.4, minf(y + 0.5, layout.size.y - 2.0))
			light.rotation_degrees = Vector3(-90, 0, 0)
			light.set_meta("base", 2.2)
			light.set_meta("dia", 0.12)
			light.add_to_group("luz_ambiente")
			add_child(light)


## Cafetera sobre la barra, con su lucecita y una taza.
func _build_coffee_machine() -> void:
	# La de fábrica; la que se compra es un mueble más.
	if not sim.layout._fixed_objects.has("cafetera"):
		return
	var c: Vector2i = sim.layout.objects["cafetera"]["celda"]
	var base := Vector3(c.x, 0.85, c.y)
	_box(Vector3(0.4, 0.42, 0.34), base + Vector3(0.05, 0.21, 0), Color("37474f"))
	_box(Vector3(0.42, 0.06, 0.36), base + Vector3(0.05, 0.45, 0), Color("263238"))
	_emit(_box(Vector3(0.04, 0.04, 0.04), base + Vector3(-0.16, 0.34, 0.1), Color("ef5350")), Color("ef5350"), 1.0)
	_box(Vector3(0.1, 0.1, 0.1), base + Vector3(-0.2, 0.05, -0.05), Color("fafafa"))


## Despacho: estantería con libros y planta en las esquinas libres. (La mesa con el
## ordenador es un mueble más y se dibuja con el resto.)
func _build_office() -> void:
	for zone in sim.layout.zones:
		if zone["nombre"] != "Despacho":
			continue
		var r: Rect2i = zone["rect"]
		_box(Vector3(0.9, 1.1, 0.3), Vector3(r.end.x - 1, 0.55, r.position.y - 0.3), Color("8a5a35"))
		for i in 3:
			_box(Vector3(0.12, 0.22, 0.2), Vector3(r.end.x - 1.3 + i * 0.2, 0.75, r.position.y - 0.3), Color(["c0504d", "4f81bd", "9bbb59"][i]))
		var pot := Vector3(r.end.x - 1, 0, r.end.y - 1)
		_box(Vector3(0.3, 0.3, 0.3), pot + Vector3(0, 0.15, 0), Color("b5651d"))
		_box(Vector3(0.4, 0.4, 0.4), pot + Vector3(0, 0.5, 0), Color("4f9a4a"))


func _box(size: Vector3, pos: Vector3, color: Color, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = RoomFinishes.box_mesh(size)
	m.material_override = _mat(color)
	m.position = pos
	(parent if parent != null else self).add_child(m)
	return m


func _cyl(top: float, bottom: float, height: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 14
	m.mesh = mesh
	m.material_override = _mat(color)
	m.position = pos
	add_child(m)
	return m


## Un material por color, con su acabado (el acero de la cocina brilla, el mármol de la
## barra también): los mismos que los de los muebles (FurnitureModels, data/acabados.json).
func _mat(color: Color) -> StandardMaterial3D:
	return FurnitureModels._material(color, false)


## Hace que una pieza brille (con su propio material).
func _emit(m: MeshInstance3D, color: Color, energy: float) -> MeshInstance3D:
	var mat := (m.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	m.material_override = mat
	return m
