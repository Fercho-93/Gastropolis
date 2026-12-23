class_name Bot
extends Node3D
## Personaje 3D del juego, con el estilo del gestor (docs/arte/personaje_referencia.png):
## cuerpo blanco redondeado, visor oscuro con ojos luminosos y manos y pies ovalados.
## Se construye con formas básicas y se anima por código. Mira hacia -Z.

enum Role { GESTOR, CAMARERO, COCINERO, CLIENTE, BARRA, ACOMODADOR, LIMPIEZA }
enum Pose { DE_PIE, ANDANDO, SENTADO, TRABAJANDO }
enum Eyes { FELIZ, NORMAL, ENFADADO, CERRADOS }

const WHITE := Color(0.96, 0.95, 0.93)
const ACCENTS := [Color("e05a5a"), Color("4f8fdb"), Color("58b368"), Color("e0a23b"), Color("9b6fd1"), Color("e07fb1"), Color("3fb3b0")]
## Altura de la silla: cuánto se eleva el personaje al sentarse.
const SEAT_HEIGHT := 0.16
## El plato cuelga de la raíz del personaje y queda a 25 cm del centro del tablero.
const TABLE_PLATE := Vector3(0, 0.458, -0.75 + TableModels.CHAIR_INSET)
const FOOT_Z := -0.03

## Mallas, materiales y texturas compartidos por todos los personajes.
static var _res: Dictionary = {}

var role := Role.CLIENTE
var pose := Pose.DE_PIE
var eyes := Eyes.FELIZ
var carrying := false
## Caja del pedido que lleva en brazos: "" (ninguna), "seca" o "fria".
var carrying_box := "":
	set = _set_carrying_box
var eating := false
## En la barra, la comanda se apoya en el mostrador y no gira con el cliente.
var at_counter := false
var waving := false
## Lo que está haciendo ahora (gesto por encima de la pose): "" o el id de una actividad de
## la IA ("beber", "movil", "charlar", "bostezar"...). Ver _animate_customer_activity y
## _animate_staff_activity.
var activity := ""
## Entidad de la simulación que representa (CustomerGroup, StaffMember o Manager).
var entity = null
## En un grupo de clientes, qué miembro es.
var member_index := 0

var _rig: Node3D
var _torso: Node3D
## Telas que cuelgan de la cintura (delantales, tabardos) y se balancean al andar.
var _hanging: Array[Node3D] = []
var _hand_l: Node3D
var _hand_r: Node3D
var _foot_l: MeshInstance3D
var _foot_r: MeshInstance3D
var _eyes_mat: StandardMaterial3D
var _hand_plate: Node3D
var _held_box: Node3D
var _table_plate: Node3D
var _thought: Node3D
var _thought_bg: Sprite3D
var _thought_icon: Sprite3D
var _thought_text: Label3D
var _thought_shown := ""
## Escala del bocadillo (crece con un pequeño "pop" al cambiar lo que piensa).
var _thought_pop := 1.0
var _walk_t := 0.0
var _idle_t := 0.0
var _blink_left := 0.0
var _next_blink := 3.0
var _target_yaw := 0.0
## Utensilios y gestos de cocina (solo se crea si cocina).
var _cooking: BotCooking
## Gorro y delantal que se pone el gestor para cocinar.
var _chef: Array[Node3D] = []
## Comida que lleva en la mano o tiene en la mesa (receta).
var _dish_shown := ""
var _shown_eyes := -1


## Rol y semilla de aspecto de una persona de la simulación ({entity, member}), para que
## el mismo personaje se vea igual en la sala y en el retrato del diálogo.
static func appearance_for(target: Dictionary) -> Array:
	var e = target["entity"]
	if e is Manager:
		return [Role.GESTOR, 0]
	if e is StaffMember:
		var by_rol := { "cocina": Role.COCINERO, "sala": Role.CAMARERO, "barra": Role.BARRA, "acomodador": Role.ACOMODADOR, "limpieza": Role.LIMPIEZA }
		return [by_rol.get(e.rol, Role.CAMARERO), e.id * 3 + 1]
	return [Role.CLIENTE, e.id * 7 + int(target.get("member", 0))]


func setup(bot_role: Role, seed_value: int) -> void:
	role = bot_role
	var r := resources()
	var accent: Color = ACCENTS[seed_value % ACCENTS.size()]
	var body_color := WHITE.lerp(accent, 0.3) if role == Role.CLIENTE else WHITE
	_idle_t = float(seed_value % 17)
	_next_blink = 1.0 + float(seed_value % 5)

	_rig = Node3D.new()
	add_child(_rig)
	_torso = Node3D.new()
	_rig.add_child(_torso)
	_part(_torso, r["capsule"], material(body_color), Vector3(0, 0.38, 0), Vector3(1, 1, 0.86))
	_part(_torso, r["sphere"], r["visor"], Vector3(0, 0.56, -0.152), Vector3(0.3, 0.18, 0.09))
	var eyes_mesh := _part(_torso, r["eyes_quad"], null, Vector3(0, 0.562, -0.2), Vector3.ONE)
	eyes_mesh.rotation.y = PI
	_eyes_mat = (r["eyes_material"] as StandardMaterial3D).duplicate()
	eyes_mesh.material_override = _eyes_mat

	# Los guantes de goma de limpieza son amarillos.
	var hand_color := Color("f2d23c") if role == Role.LIMPIEZA else body_color
	_hand_l = _hand(-1.0, hand_color)
	_hand_r = _hand(1.0, hand_color)
	_foot_l = _part(_rig, r["sphere"], material(body_color), Vector3(-0.09, 0.035, FOOT_Z), Vector3(0.12, 0.07, 0.17))
	_foot_r = _part(_rig, r["sphere"], material(body_color), Vector3(0.09, 0.035, FOOT_Z), Vector3(0.12, 0.07, 0.17))

	_hand_plate = Node3D.new()
	_hand_plate.position = Vector3(0.17, 0.44, -0.24)
	_add_plate(_hand_plate, accent)
	_torso.add_child(_hand_plate)
	_table_plate = Node3D.new()
	_table_plate.position = TABLE_PLATE
	_add_plate(_table_plate, accent)
	add_child(_table_plate)

	if role in [Role.CAMARERO, Role.COCINERO, Role.BARRA, Role.ACOMODADOR, Role.LIMPIEZA]:
		scale = Vector3.ONE * 1.15
	match role:
		Role.COCINERO:
			_dress_cook()
		Role.CAMARERO:
			_dress_waiter()
		Role.BARRA:
			_dress_bartender()
		Role.ACOMODADOR:
			_dress_host()
		Role.LIMPIEZA:
			_dress_cleaner()
		Role.GESTOR:
			scale = Vector3.ONE * 1.35
		Role.CLIENTE:
			scale = Vector3.ONE * (1.05 + float(seed_value % 4) * 0.04)
			_add_accessory(seed_value / ACCENTS.size() % 4, accent)

	_thought = Node3D.new()
	_thought.position = Vector3(0, 1.05, 0)
	_thought.visible = false
	add_child(_thought)
	_thought_bg = Sprite3D.new()
	_thought_bg.texture = r["thought_bubble"]
	_thought_bg.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_thought_bg.no_depth_test = true
	_thought_bg.render_priority = 1
	_thought_bg.pixel_size = 0.0042
	_thought.add_child(_thought_bg)
	_thought_icon = Sprite3D.new()
	_thought_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_thought_icon.no_depth_test = true
	_thought_icon.render_priority = 2
	_thought_icon.pixel_size = 0.0042
	_thought_icon.offset = Vector2(0, 8)
	_thought.add_child(_thought_icon)
	_thought_text = Label3D.new()
	_thought_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_thought_text.no_depth_test = true
	_thought_text.render_priority = 2
	_thought_text.font_size = 64
	_thought_text.outline_size = 0
	_thought_text.pixel_size = 0.0042
	_thought_text.offset = Vector2(0, 8)
	_thought.add_child(_thought_text)
	_update_eyes(0.0)


## Bocadillo de pensamiento. `icon`: "" (ninguno), un icono dibujado ("reloj",
## "cubiertos", "corazon", "tarta", "lapiz") o un texto corto ("?", "!", "€", "¡Oiga!").
## `tint`: el color del bocadillo según el ánimo.
func set_thought(icon: String, tint: Color = Color.WHITE) -> void:
	_thought.visible = icon != ""
	_thought_bg.modulate = Color.WHITE.lerp(tint, 0.45)
	if icon == _thought_shown:
		return
	_thought_shown = icon
	_thought_pop = 0.4
	var icons: Dictionary = resources()["thought_icons"]
	_thought_icon.visible = icons.has(icon)
	_thought_text.visible = not icons.has(icon) and icon != ""
	if icons.has(icon):
		_thought_icon.texture = icons[icon]
	else:
		_thought_text.text = icon
		_thought_text.modulate = Color("c62828") if icon.begins_with("!") or icon.begins_with("¡") else Color("263238")
		_thought_text.font_size = 40 if icon.length() > 2 else 64
		_thought_bg.scale = Vector3(1.6, 1.0, 1.0) if icon.length() > 2 else Vector3.ONE
	if icons.has(icon):
		_thought_bg.scale = Vector3.ONE


## Los niños son más pequeños.
func make_child() -> void:
	scale = Vector3.ONE * 0.72
	_table_plate.position = TABLE_PLATE / scale


## Gira poco a poco para mirar en la dirección indicada (en el plano del suelo).
func face_direction(dir: Vector3) -> void:
	if Vector2(dir.x, dir.z).length() > 0.01:
		_target_yaw = atan2(-dir.x, -dir.z)


## Lo que está cocinando (paso de Kitchen.step_for), o vacío si no cocina.
func set_cooking(step: Dictionary) -> void:
	if _cooking == null:
		if step.is_empty():
			return
		_cooking = BotCooking.new(self)
	_cooking.set_step(step)


## El gestor se pone el gorro y el delantal para cocinar, y se los quita al dejarlo.
func set_chef(on: bool) -> void:
	if on and _chef.is_empty():
		var before := _torso.get_children()
		_dress_cook()
		_wear(0.1, 0.36, -1.25, 1.25, Color.WHITE, true, 0.02)
		for n in _torso.get_children():
			if not before.has(n):
				_chef.append(n)
	for n in _chef:
		n.visible = on


## La comida de verdad en el plato que lleva y en el de la mesa ("" = el de siempre).
func set_dish(recipe_id: String) -> void:
	if recipe_id == _dish_shown or recipe_id == "":
		return
	_dish_shown = recipe_id
	for holder in [_hand_plate, _table_plate]:
		for c in holder.get_children():
			c.queue_free()
		holder.add_child(DishModels.served(recipe_id))


func _process(delta: float) -> void:
	var game := get_node_or_null("/root/Game")
	var game_speed := float(game.clock.speed) if game != null else 1.0
	_idle_t += delta
	_walk_t += delta * game_speed
	if _cooking != null:
		_cooking.settle(delta)
	_animate()
	_update_eyes(delta)
	if _thought != null and _thought.visible:
		# El bocadillo aparece con un "pop" y flota suavemente.
		_thought_pop = minf(1.0, _thought_pop + delta * 4.0)
		var pop := 1.0 + sin(_thought_pop * PI) * 0.25 if _thought_pop < 1.0 else 1.0
		_thought.scale = Vector3.ONE * lerpf(0.4, 1.0, _thought_pop) * pop
		_thought.position.y = 1.05 + sin(_idle_t * 2.2) * 0.025
	rotation.y = lerp_angle(rotation.y, _target_yaw, minf(1.0, delta * 10.0))


func _animate() -> void:
	var t := _walk_t
	var lift := 0.0
	var roll := 0.0
	var hand_l := 0.0
	var hand_r := 0.0
	var foot_swing := 0.0
	# Balanceo de los delantales al andar: cuelgan de la cintura y solo se separan del cuerpo.
	var cloth := 0.02 + sin(_idle_t * 1.7) * 0.01
	var breathing := 1.0 + sin(_idle_t * 2.2) * 0.012
	_rig.position.y = SEAT_HEIGHT if pose == Pose.SENTADO else 0.0
	match pose:
		Pose.ANDANDO:
			var s := sin(t * 9.0)
			lift = absf(s) * 0.035
			roll = s * 0.09
			hand_l = s * 0.6
			hand_r = -s * 0.6
			foot_swing = s * 0.07
			cloth = 0.07 + s * 0.06
			breathing = 1.0
		Pose.TRABAJANDO:
			lift = absf(sin(t * 6.0)) * 0.01
			cloth = 0.05 + sin(t * 6.0) * 0.02
			hand_l = 0.9 + sin(t * 10.0) * 0.35
			hand_r = 0.9 - sin(t * 10.0) * 0.35
		Pose.SENTADO:
			hand_l = 0.5
			hand_r = 0.5
			if eating:
				hand_r = 0.9 + sin(t * 5.0) * 0.4
	if carrying:
		hand_r = 1.3
	if carrying_box != "":
		hand_l = 1.25
		hand_r = 1.25
	_torso.position.y = lift
	_torso.rotation.z = roll
	for hang in _hanging:
		# Sentado, la tela cae sobre las rodillas en vez de balancearse.
		hang.rotation.x = 0.0 if pose == Pose.SENTADO else cloth
	_torso.scale.y = breathing
	_hand_l.position = Vector3(-0.2, 0.47, 0)
	_hand_r.position = Vector3(0.2, 0.47, 0)
	_hand_l.rotation = Vector3(hand_l, 0, 0)
	_hand_r.rotation = Vector3(hand_r, 0, 0)
	if waving:
		_hand_r.rotation = Vector3(0, 0, 2.4 + sin(_idle_t * 9.0) * 0.35)
	var seated := pose == Pose.SENTADO
	_foot_l.position.z = (-0.12 if seated else FOOT_Z) + foot_swing
	_foot_r.position.z = (-0.12 if seated else FOOT_Z) - foot_swing
	_hand_plate.visible = carrying
	_table_plate.visible = seated and eating and not at_counter
	if _cooking != null:
		if not _cooking.carries():
			_torso.rotation.x = 0.0
		_cooking.animate(_idle_t)
		if _cooking.active():
			return
	if activity != "" and not _animate_customer_activity(activity, t):
		_animate_staff_activity(activity, t)


## Gestos de los clientes (beber, mirar el móvil, charlar...). Devuelve si conocía la actividad.
## Se pinta encima de la pose (sentado o de pie): solo mueve manos, torso y cabeza.
func _animate_customer_activity(kind: String, t: float) -> bool:
	_torso.rotation.x = 0.0
	match kind:
		"reposo":
			_rig.rotation.y = 0.0
			return true
		"beber":
			# Se lleva el vaso a la boca de vez en cuando.
			var sip := clampf(sin(t * 1.3) * 3.0 - 2.0, 0.0, 1.0)
			_hand_r.rotation = Vector3(lerpf(0.6, 2.3, sip), 0, 0.25 * sip)
		"movil":
			# Las dos manos delante, mirando hacia abajo; de vez en cuando teclea.
			_hand_l.rotation = Vector3(1.25, 0, -0.25)
			_hand_r.rotation = Vector3(1.25 + sin(t * 14.0) * 0.06, 0, 0.25)
			_torso.rotation.x = 0.12
		"foto":
			_hand_l.rotation = Vector3(1.8, 0, -0.35)
			_hand_r.rotation = Vector3(1.8, 0, 0.35)
			_torso.rotation.x = 0.18
		"reloj":
			_hand_l.rotation = Vector3(1.4, 0, -0.6)
			_torso.rotation.x = 0.08
		"charlar":
			# Gesticula al hablar, una mano y luego la otra.
			_hand_l.rotation = Vector3(0.7 + maxf(0.0, sin(t * 3.1)) * 0.6, 0, -0.2)
			_hand_r.rotation = Vector3(0.7 + maxf(0.0, sin(t * 3.1 + 2.0)) * 0.6, 0, 0.2)
			_torso.rotation.z = sin(t * 1.7) * 0.05
		"carta":
			_hand_l.rotation = Vector3(1.5, 0, -0.15)
			_hand_r.rotation = Vector3(1.5, 0, 0.15)
			_torso.rotation.x = 0.1
		"mirar":
			# Mira alrededor (la decoración, la gente).
			_torso.rotation.z = 0.0
			_rig.rotation.y = sin(t * 0.8) * 0.5
			return true
		"asomarse":
			_torso.rotation.x = -0.12
			_rig.rotation.y = sin(t * 1.2) * 0.3
			return true
		"lavarse":
			# Se frota las manos bajo el grifo, un poco inclinado.
			var rub := sin(t * 14.0) * 0.16
			_hand_l.rotation = Vector3(1.35 + rub, 0, 0.45)
			_hand_r.rotation = Vector3(1.35 - rub, 0, -0.45)
			_torso.rotation.x = -0.16
		"urinario":
			# De espaldas a todos, quieto, con las manos delante.
			_hand_l.rotation = Vector3(0.7, 0, 0.5)
			_hand_r.rotation = Vector3(0.7, 0, -0.5)
		"mano":
			_hand_r.rotation = Vector3(0, 0, 2.6 + sin(t * 8.0) * 0.2)
		"brindar":
			var up := absf(sin(t * 2.5))
			_hand_r.rotation = Vector3(1.6 + up * 0.8, 0, 0.3)
		"aplaudir":
			var clap := absf(sin(t * 12.0))
			_hand_l.rotation = Vector3(1.4, 0, -0.5 * clap)
			_hand_r.rotation = Vector3(1.4, 0, 0.5 * clap)
		"llorar":
			_hand_l.rotation = Vector3(2.2, 0, -0.4)
			_hand_r.rotation = Vector3(2.2, 0, 0.4)
			_torso.rotation.z = sin(t * 10.0) * 0.06
		"quejarse":
			_hand_r.rotation = Vector3(1.0 + absf(sin(t * 7.0)) * 1.2, 0, 0.4)
			_torso.rotation.x = -0.08
		_:
			return false
	_rig.rotation.y = 0.0
	return true


## Gestos del personal (bostezar, estirarse, doblar servilletas...). Devuelve si la conocía.
## Solo toca lo que _animate rehace en cada fotograma (manos, balanceo, altura y respiración
## del torso), así que al cambiar de actividad no queda ninguna pose a medias. Usa el tiempo
## real (_idle_t): a x16 los gestos no se vuelven un temblor.
func _animate_staff_activity(kind: String, _t: float) -> bool:
	var it := _idle_t
	match kind:
		"bostezar":
			# Cada pocos segundos, brazos arriba y se estira hacia atrás (un bostezo).
			var phase := fposmod(it, 4.0)
			var yawn := sin(clampf(phase / 1.6, 0.0, 1.0) * PI)
			_hand_l.rotation = Vector3(yawn * 2.6, 0, 0)
			_hand_r.rotation = Vector3(yawn * 2.6, 0, 0)
			_torso.scale.y = 1.0 + yawn * 0.05
		"estirarse":
			var stretch := 0.5 + 0.5 * sin(it * 2.0)
			_hand_l.rotation = Vector3(0, 0, -2.6 * stretch)
			_hand_r.rotation = Vector3(0, 0, 2.6 * stretch)
			_torso.position.y = stretch * 0.03
		"servilletas", "cubiertos":
			# Manos juntas delante, doblando o colocando: movimientos cortos y alternos.
			var fold := sin(it * (5.0 if kind == "servilletas" else 7.0))
			_hand_l.rotation = Vector3(1.1 + fold * 0.25, 0, 0)
			_hand_r.rotation = Vector3(1.1 - fold * 0.25, 0, 0)
			_torso.rotation.z = fold * 0.03
		"sillas":
			# Se agacha a colocar una silla y se vuelve a erguir.
			var bend := 0.5 + 0.5 * sin(it * 2.5)
			_hand_l.rotation = Vector3(0.6 + bend * 0.6, 0, 0)
			_hand_r.rotation = Vector3(0.6 + bend * 0.6, 0, 0)
			_torso.position.y = -bend * 0.05
		"movil":
			# El móvil delante de la cara con una mano; la otra, caída. De vez en cuando, desliza.
			_hand_r.rotation = Vector3(1.9, 0, 0)
			_hand_l.rotation = Vector3(0.2 + maxf(0.0, sin(it * 3.0)) * 0.3, 0, 0)
			_torso.rotation.z = 0.06
		"charlar":
			# Gesticula con una mano y se balancea un poco.
			_hand_r.rotation = Vector3(0.8 + sin(it * 4.0) * 0.4, 0, sin(it * 2.0) * 0.3)
			_torso.rotation.z = sin(it * 1.5) * 0.04
		"discutir":
			# Los dos brazos arriba, bruscos.
			var anger := sin(it * 9.0)
			_hand_l.rotation = Vector3(1.4 + anger * 0.6, 0, -0.3)
			_hand_r.rotation = Vector3(1.4 - anger * 0.6, 0, 0.3)
			_torso.rotation.z = anger * 0.06
			_torso.position.y = absf(anger) * 0.02
		"cafe", "beber":
			# Se lleva la taza a la boca de vez en cuando.
			var sip := maxf(0.0, sin(it * (1.2 if kind == "cafe" else 2.0)))
			_hand_r.rotation = Vector3(1.0 + sip * 1.1, 0, 0)
			_hand_l.rotation = Vector3(0.3, 0, 0)
		"comer":
			_hand_r.rotation = Vector3(1.0 + maxf(0.0, sin(it * 4.0)) * 0.8, 0, 0)
			_hand_l.rotation = Vector3(0.9, 0, 0)
		"remover":
			# Remueve la olla con una mano en círculos.
			_hand_r.rotation = Vector3(1.1 + sin(it * 6.0) * 0.2, 0, cos(it * 6.0) * 0.25)
			_hand_l.rotation = Vector3(0.7, 0, 0)
		"cortar":
			# Cuchillo arriba y abajo, rápido.
			_hand_r.rotation = Vector3(1.0 + absf(sin(it * 12.0)) * 0.45, 0, 0)
			_hand_l.rotation = Vector3(1.0, 0, 0)
		"nevera":
			# Abre la puerta y busca dentro.
			_hand_r.rotation = Vector3(1.5, 0, 0.4 + sin(it * 2.0) * 0.2)
			_hand_l.rotation = Vector3(0.6 + sin(it * 3.0) * 0.2, 0, 0)
			_torso.position.y = -0.02
		"pase":
			# Emplata y deja el plato en el pase.
			_hand_l.rotation = Vector3(1.2, 0, 0)
			_hand_r.rotation = Vector3(1.2 + sin(it * 5.0) * 0.3, 0, 0)
		_:
			return false
	return true


func _update_eyes(delta: float) -> void:
	_next_blink -= delta
	if _next_blink <= 0.0:
		_blink_left = 0.12
		_next_blink = randf_range(2.5, 5.0)
	_blink_left -= delta
	var shown := eyes
	if _blink_left > 0.0 and eyes != Eyes.ENFADADO:
		shown = Eyes.CERRADOS
	if shown != _shown_eyes:
		_shown_eyes = shown
		_eyes_mat.albedo_texture = resources()["eye_textures"][shown]


func _hand(side: float, color: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(0.2 * side, 0.47, 0)
	_torso.add_child(pivot)
	_part(pivot, resources()["sphere"], material(color), Vector3(0.045 * side, -0.11, 0), Vector3(0.11, 0.15, 0.1))
	return pivot


func _set_carrying_box(kind: String) -> void:
	if kind == carrying_box:
		return
	carrying_box = kind
	if _held_box != null:
		_held_box.queue_free()
		_held_box = null
	if kind != "":
		_held_box = DeliveryBoxes.make_box(kind == "fria")
		_held_box.position = Vector3(0, 0.3, -0.36)
		_torso.add_child(_held_box)


func _add_plate(parent: Node3D, food: Color) -> void:
	var r := resources()
	_part(parent, r["cylinder"], material(Color.WHITE), Vector3.ZERO, Vector3(0.2, 0.015, 0.2))
	_part(parent, r["sphere"], material(food.lerp(Color("d9a35b"), 0.5)), Vector3(0, 0.02, 0), Vector3(0.11, 0.05, 0.11))


# --- Uniformes -----------------------------------------------------------------------------
# La ropa se construye como prendas que siguen la forma del cuerpo (cápsula del torso):
# delantales que cuelgan de la cintura, chalecos y chaquetas con abertura delantera, gorros
# redondeados. Cuelgan del torso, así que respiran y se mueven con él.

const BODY_RADIUS := 0.2
const BODY_CENTER_Y := 0.38
const BODY_HALF_STRAIGHT := 0.11
const BODY_DEPTH := 0.86


## Radio del torso a esa altura (cápsula: tramo recto y dos cúpulas).
static func body_radius_at(y: float) -> float:
	var dy := absf(y - BODY_CENTER_Y)
	if dy <= BODY_HALF_STRAIGHT:
		return BODY_RADIUS
	var d := dy - BODY_HALF_STRAIGHT
	if d >= BODY_RADIUS:
		return 0.0
	return BODY_RADIUS * sqrt(1.0 - (d / BODY_RADIUS) * (d / BODY_RADIUS))


## Prenda: trozo de la superficie del torso entre dos alturas y dos ángulos (0 = de frente,
## ±PI = de espaldas), separada un poco del cuerpo. Es un trozo de tela abierto por los lados.
static func garment_mesh(y0: float, y1: float, angle0: float, angle1: float, offset: float = 0.012) -> ArrayMesh:
	var key := "g_%.3f_%.3f_%.3f_%.3f_%.3f" % [y0, y1, angle0, angle1, offset]
	var cache: Dictionary = resources()["garments"]
	if cache.has(key):
		return cache[key]
	var rings := 12
	var segments := maxi(3, int(absf(angle1 - angle0) / 0.12))
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in rings + 1:
		var y := lerpf(y0, y1, float(i) / rings)
		var r := body_radius_at(y) + offset
		var axis_y := clampf(y, BODY_CENTER_Y - BODY_HALF_STRAIGHT, BODY_CENTER_Y + BODY_HALF_STRAIGHT)
		for j in segments + 1:
			var a := lerpf(angle0, angle1, float(j) / segments)
			var p := Vector3(r * sin(a), y, -r * cos(a))
			verts.append(p)
			normals.append((p - Vector3(0, axis_y, 0)).normalized())
	for i in rings:
		for j in segments:
			var k := i * (segments + 1) + j
			indices.append_array([k, k + 1, k + segments + 1, k + 1, k + segments + 2, k + segments + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	cache[key] = mesh
	return mesh


## Tela por las dos caras (se ve igual de dentro que de fuera).
static func cloth(color: Color) -> StandardMaterial3D:
	var r := resources()
	var key := "cloth_" + color.to_html()
	if not r["materials"].has(key):
		var mat := (material(color).duplicate()) as StandardMaterial3D
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 0.8
		r["materials"][key] = mat
	return r["materials"][key]


## Pone una prenda en el torso. `hangs`: cuelga de la cintura y se balancea (delantales).
func _wear(y0: float, y1: float, angle0: float, angle1: float, color: Color, hangs := false, offset: float = 0.012) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = garment_mesh(y0, y1, angle0, angle1, offset)
	m.material_override = cloth(color)
	m.scale = Vector3(1, 1, BODY_DEPTH)
	if hangs:
		var pivot := Node3D.new()
		pivot.position = Vector3(0, y1, 0)
		_torso.add_child(pivot)
		m.position = Vector3(0, -y1, 0)
		pivot.add_child(m)
		_hanging.append(pivot)
	else:
		_torso.add_child(m)
	return m


## Z de la superficie del cuerpo a esa altura (para pegar botones y detalles).
static func surface_z(y: float, extra: float = 0.0) -> float:
	return -(body_radius_at(y) + extra) * BODY_DEPTH


func _bead(y: float, x: float, size: float, color: Color) -> void:
	# Botón o chapa sobre el pecho, siguiendo la curvatura del cuerpo.
	var r := body_radius_at(y)
	var z := -sqrt(maxf(0.0, r * r - x * x)) * BODY_DEPTH
	_part(_torso, resources()["sphere"], material(color), Vector3(x, y, z - 0.004), Vector3(size, size, size * 0.5))


func _bow_tie(y: float, color: Color) -> void:
	var r := resources()
	var z := surface_z(y, 0.008)
	for side in [-1.0, 1.0]:
		var wing := _part(_torso, r["cone"], material(color), Vector3(side * 0.045, y, z), Vector3(0.05, 0.075, 0.035))
		wing.rotation.z = -side * PI / 2.0
	_part(_torso, r["sphere"], material(color.darkened(0.15)), Vector3(0, y, z - 0.004), Vector3(0.035, 0.035, 0.03))


func _long_tie(y_top: float, length: float, color: Color) -> void:
	var r := resources()
	var z := surface_z(y_top - length / 2.0, 0.012)
	var blade := _part(_torso, r["cone"], material(color), Vector3(0, y_top - length / 2.0 - 0.01, z), Vector3(0.07, length, 0.012))
	blade.rotation.z = PI  # punta hacia abajo
	_part(_torso, r["sphere"], material(color.darkened(0.15)), Vector3(0, y_top, surface_z(y_top, 0.012)), Vector3(0.045, 0.04, 0.03))


## Gorra redondeada: cúpula que abraza la cabeza y, si se quiere, visera inclinada.
func _cap(color: Color, y: float, visor := true, brim_all_round := false) -> void:
	var r := resources()
	_part(_torso, r["hemisphere"], material(color), Vector3(0, y, 0), Vector3(0.4, 0.25, 0.35))
	_part(_torso, r["torus"], material(color.darkened(0.15)), Vector3(0, y + 0.004, 0), Vector3(0.86, 0.45, 0.76))
	if visor:
		var peak := _part(_torso, r["sphere"], material(color.darkened(0.1)), Vector3(0, y + 0.012, -0.15), Vector3(0.24, 0.025, 0.15))
		peak.rotation.x = 0.28
	if brim_all_round:
		_part(_torso, r["sphere"], material(color.darkened(0.1)), Vector3(0, y + 0.01, 0), Vector3(0.52, 0.04, 0.46))


func _dress_cook() -> void:
	var r := resources()
	# Gorro de cocinero: banda y tres bolsas de tela abombadas.
	_part(_torso, r["cylinder"], material(Color.WHITE), Vector3(0, 0.735, 0), Vector3(0.235, 0.09, 0.205))
	_part(_torso, r["sphere"], material(Color.WHITE), Vector3(0, 0.82, 0), Vector3(0.3, 0.17, 0.26))
	for side in [-1.0, 1.0]:
		_part(_torso, r["sphere"], material(Color.WHITE), Vector3(side * 0.085, 0.84, 0), Vector3(0.17, 0.15, 0.17))
	_part(_torso, r["sphere"], material(Color.WHITE), Vector3(0, 0.875, 0), Vector3(0.2, 0.13, 0.19))
	# Pañuelo rojo anudado al cuello.
	_part(_torso, r["torus"], material(Color("e05a5a")), Vector3(0, 0.47, 0), Vector3(0.95, 0.5, 0.82))
	_part(_torso, r["cone"], material(Color("e05a5a")), Vector3(0, 0.425, surface_z(0.43, 0.01)), Vector3(0.06, 0.075, 0.02)).rotation.z = PI
	# Casaca cruzada: dos filas de botones.
	for y in [0.4, 0.33, 0.26, 0.19]:
		for x in [-0.07, 0.07]:
			_bead(y, x, 0.026, Color("5a6068"))


func _dress_waiter() -> void:
	var black := Color("23242b")
	_bow_tie(0.46, black)
	# Delantal corto de cintura: cuelga y se balancea; cinta en la cintura.
	_wear(0.1, 0.34, -1.2, 1.2, black, true, 0.014)
	_part(_torso, resources()["torus"], material(black), Vector3(0, 0.335, 0), Vector3(1.0, 0.45, 0.88))
	# Bolsillo del delantal.
	_part(_torso, resources()["sphere"], material(Color("34363f")), Vector3(0.07, 0.2, surface_z(0.2, 0.02)), Vector3(0.09, 0.07, 0.02))


func _dress_bartender() -> void:
	var wine := Color("7b2d3a")
	var gold := Color("e0b43b")
	# Delantal largo de bistró bajo el chaleco.
	_wear(0.12, 0.3, -1.05, 1.05, Color("2b2d36"), true, 0.014)
	# Chaleco granate: dos delanteros con la abertura en V y la espalda.
	_wear(0.26, 0.45, 0.2, 2.05, wine, false, 0.016)
	_wear(0.26, 0.45, -2.05, -0.2, wine, false, 0.016)
	_wear(0.26, 0.45, 2.05, 4.23, wine.darkened(0.15), false, 0.016)
	for y in [0.4, 0.34, 0.28]:
		_bead(y, 0.0, 0.022, gold)
	_bow_tie(0.452, gold)
	_cap(Color("2b2d36"), 0.625)


func _dress_host() -> void:
	var navy := Color("27385a")
	# Chaqueta azul marino con la abertura delantera, solapas y cuello.
	_wear(0.15, 0.45, 0.17, 2.15, navy, false, 0.018)
	_wear(0.15, 0.45, -2.15, -0.17, navy, false, 0.018)
	_wear(0.15, 0.45, 2.15, 4.13, navy.darkened(0.1), false, 0.018)
	_part(_torso, resources()["torus"], material(navy), Vector3(0, 0.448, 0), Vector3(1.0, 0.5, 0.88))
	# Solapas: tiras más claras a los lados de la abertura.
	_wear(0.3, 0.45, 0.17, 0.6, navy.lightened(0.14), false, 0.024)
	_wear(0.3, 0.45, -0.6, -0.17, navy.lightened(0.14), false, 0.024)
	_long_tie(0.435, 0.2, Color("d94a4a"))
	_bead(0.37, 0.115, 0.045, Color("e0b43b"))
	# Pañuelo blanco en el bolsillo.
	_part(_torso, resources()["sphere"], material(Color.WHITE), Vector3(-0.1, 0.32, surface_z(0.32, 0.026)), Vector3(0.05, 0.03, 0.015))


func _dress_cleaner() -> void:
	var green := Color("4f9d6b")
	# Tabardo verde: panel delantero y trasero, abiertos por los lados; el delantero cuelga.
	_wear(0.12, 0.45, -1.25, 1.25, green, true, 0.016)
	_wear(0.12, 0.45, 1.89, 4.39, green.darkened(0.1), false, 0.016)
	_part(_torso, resources()["sphere"], material(Color("f2d23c")), Vector3(0.06, 0.3, surface_z(0.3, 0.03)), Vector3(0.09, 0.07, 0.02))
	# Gorro de tela con ala y guantes de goma con puño.
	_cap(Color("8fc8e8"), 0.62, false, true)
	for hand in [_hand_l, _hand_r]:
		var side := signf(hand.position.x)
		_part(hand, resources()["torus"], material(Color("d9b72a")), Vector3(0.045 * side, -0.045, 0), Vector3(0.22, 0.9, 0.22))


## Complementos de los clientes para que no todos sean iguales.
func _add_accessory(kind: int, color: Color) -> void:
	var r := resources()
	match kind:
		1: # Gorra
			_part(_torso, r["sphere"], material(color), Vector3(0, 0.69, 0), Vector3(0.36, 0.16, 0.33))
			_part(_torso, r["box"], material(color.darkened(0.2)), Vector3(0, 0.69, -0.18), Vector3(0.2, 0.015, 0.12))
		2: # Lazo
			_part(_torso, r["sphere"], material(color), Vector3(0.09, 0.73, -0.02), Vector3(0.09, 0.07, 0.05))
			_part(_torso, r["sphere"], material(color), Vector3(0.16, 0.71, -0.02), Vector3(0.09, 0.07, 0.05))
		3: # Bufanda
			_part(_torso, r["torus"], material(color), Vector3(0, 0.47, 0), Vector3(0.95, 0.55, 0.82))


func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, size: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.scale = size
	parent.add_child(m)
	return m


## Material liso con aspecto de vinilo mate, reutilizado por color.
static func material(color: Color) -> StandardMaterial3D:
	var r := resources()
	var key := color.to_html()
	if not r["materials"].has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.5
		mat.rim_enabled = true
		mat.rim = 0.25
		PaintLook.paint(mat, 1.1)
		r["materials"][key] = mat
	return r["materials"][key]


static func resources() -> Dictionary:
	if not _res.is_empty():
		return _res
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.2
	capsule.height = 0.62
	var sphere := SphereMesh.new()
	sphere.radial_segments = 24
	sphere.rings = 12
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.5
	cylinder.bottom_radius = 0.5
	cylinder.height = 1.0
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 16
	var hemisphere := SphereMesh.new()
	hemisphere.radius = 0.5
	hemisphere.height = 0.5
	hemisphere.is_hemisphere = true
	hemisphere.radial_segments = 24
	hemisphere.rings = 8
	var torus := TorusMesh.new()
	torus.inner_radius = 0.17
	torus.outer_radius = 0.23
	var quad := QuadMesh.new()
	quad.size = Vector2(0.25, 0.1)
	var visor := StandardMaterial3D.new()
	visor.albedo_color = Color(0.09, 0.09, 0.11)
	visor.roughness = 0.2
	visor.metallic = 0.3
	var eyes_material := StandardMaterial3D.new()
	eyes_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eyes_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	eyes_material.albedo_color = Color(1.0, 0.86, 0.55)
	var textures := {}
	for kind in Eyes.values():
		textures[kind] = _eye_texture(kind)
	var thought_icons := {}
	for icon in ["reloj", "cubiertos", "corazon", "tarta", "lapiz"]:
		thought_icons[icon] = _icon_texture(icon)
	# Los de lo que hacen o necesitan los clientes (ver _customer_icon_pixel).
	for icon in ["movil", "copa", "camara", "WC", "Zz"]:
		thought_icons[icon] = _icon_texture(icon)
	_res = {
		"capsule": capsule, "sphere": sphere, "cylinder": cylinder, "torus": torus, "cone": cone, "hemisphere": hemisphere, "garments": {},
		"box": BoxMesh.new(), "eyes_quad": quad, "visor": visor,
		"eyes_material": eyes_material, "eye_textures": textures, "materials": {},
		"thought_bubble": _bubble_texture(), "thought_icons": thought_icons,
	}
	return _res


## Bocadillo de pensamiento: nube blanca con borde y dos burbujitas debajo.
static func _bubble_texture() -> ImageTexture:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var blobs := [[Vector2(64, 54), 46.0], [Vector2(40, 104), 9.0], [Vector2(28, 120), 5.0]]
	for x in 128:
		for y in 128:
			var p := Vector2(x, y)
			for b in blobs:
				var d: float = p.distance_to(b[0]) - b[1]
				if d <= 0.0:
					var border := d > -4.0
					img.set_pixel(x, y, Color(0.55, 0.58, 0.62) if border else Color.WHITE)
					break
	return ImageTexture.create_from_image(img)


## Iconos de los bocadillos, dibujados con formas simples (la fuente web no trae emojis).
static func _icon_texture(kind: String) -> ImageTexture:
	var img := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for x in 96:
		for y in 96:
			var c := _icon_pixel(kind, Vector2(x - 48, y - 48))
			if c.a > 0.0:
				img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _icon_pixel(kind: String, p: Vector2) -> Color:
	var dark := Color("37474f")
	match kind:
		"reloj":
			var r := p.length()
			if r <= 30.0 and r >= 24.0:
				return dark
			if _near_segment(p, Vector2.ZERO, Vector2(0, -18), 3.5) or _near_segment(p, Vector2.ZERO, Vector2(13, 0), 3.5):
				return dark
			if r < 24.0:
				return Color("fff8e1")
		"cubiertos":
			# Tenedor (izquierda) y cuchillo (derecha).
			if _near_segment(p, Vector2(-12, -6), Vector2(-12, 30), 3.5):
				return dark
			for tine in [-19.0, -12.0, -5.0]:
				if _near_segment(p, Vector2(tine, -30), Vector2(tine, -8), 2.5):
					return dark
			if _near_segment(p, Vector2(-19, -8), Vector2(-5, -8), 3.0):
				return dark
			if _near_segment(p, Vector2(13, -30), Vector2(13, 30), 3.5) or (p.x > 13 and p.x < 20 and p.y > -30 and p.y < 2):
				return dark
		"corazon":
			var q := Vector2(p.x, -p.y - 4.0) / 26.0
			var f := pow(q.x * q.x + q.y * q.y - 1.0, 3.0) - q.x * q.x * pow(q.y, 3.0)
			if f <= 0.0:
				return Color("e53935")
		"tarta":
			if p.y > 0 and p.y < 26 and absf(p.x) < 28:
				return Color("f48fb1") if p.y > 8 else Color("fff3e0")
			if _near_segment(p, Vector2(0, -2), Vector2(0, -20), 3.0):
				return Color("fdd835")
			if p.distance_to(Vector2(0, -26)) < 5.0:
				return Color("ff7043")
		"lapiz":
			if _near_segment(p, Vector2(-22, 22), Vector2(16, -16), 7.0):
				return Color("fbc02d") if p.distance_to(Vector2(-22, 22)) > 10.0 else Color("5d4037")
			if _near_segment(p, Vector2(16, -16), Vector2(24, -24), 7.0):
				return Color("e57373")
	return _customer_icon_pixel(kind, p)


## Iconos de la IA de los clientes: móvil, copa, cámara, aseo (WC) y aburrimiento (Zz).
static func _customer_icon_pixel(kind: String, p: Vector2) -> Color:
	var dark := Color("37474f")
	match kind:
		"movil":
			if absf(p.x) <= 16 and absf(p.y) <= 30:
				if absf(p.x) <= 11 and p.y > -23 and p.y < 20:
					return Color("4fc3f7")
				return dark
		"copa":
			# Copa de vino: cáliz, tallo y pie.
			if p.y < 0 and p.y > -30 and absf(p.x) < 18.0 - (p.y + 30.0) * 0.25:
				return Color("ad1457") if p.y > -14 else Color("eceff1")
			if _near_segment(p, Vector2(0, 0), Vector2(0, 22), 3.0) or _near_segment(p, Vector2(-14, 24), Vector2(14, 24), 3.0):
				return dark
		"camara":
			if p.distance_to(Vector2(0, 4)) < 12.0:
				return Color("90caf9") if p.distance_to(Vector2(0, 4)) < 8.0 else dark
			if absf(p.x) <= 30 and p.y > -14 and p.y < 22:
				return Color("607d8b")
			if p.x > -14 and p.x < 2 and p.y > -22 and p.y <= -14:
				return Color("607d8b")
		"WC":
			# Muñequito de los aseos.
			if p.distance_to(Vector2(0, -22)) < 8.0:
				return Color("1e88e5")
			if absf(p.x) < 12 and p.y > -12 and p.y < 10:
				return Color("1e88e5")
			if _near_segment(p, Vector2(-6, 10), Vector2(-6, 30), 4.0) or _near_segment(p, Vector2(6, 10), Vector2(6, 30), 4.0):
				return Color("1e88e5")
		"Zz":
			for z in [[Vector2(-10, 8), 14.0], [Vector2(14, -14), 9.0]]:
				var c: Vector2 = z[0]
				var r: float = z[1]
				if _near_segment(p, c + Vector2(-r, -r), c + Vector2(r, -r), 3.0) or _near_segment(p, c + Vector2(r, -r), c + Vector2(-r, r), 3.0) \
						or _near_segment(p, c + Vector2(-r, r), c + Vector2(r, r), 3.0):
					return Color("7e57c2")
	return Color(0, 0, 0, 0)


static func _near_segment(p: Vector2, a: Vector2, b: Vector2, width: float) -> bool:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t) <= width


## Dibuja los dos ojos de una expresión en una textura (blanco sobre transparente).
static func _eye_texture(kind: Eyes) -> ImageTexture:
	var w := 96
	var h := 40
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for x in w:
		for y in h:
			var a := maxf(_eye_alpha(kind, x - 24.0, y - 20.0, -1.0), _eye_alpha(kind, x - 72.0, y - 20.0, 1.0))
			if a > 0.0:
				img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


static func _eye_alpha(kind: Eyes, dx: float, dy: float, side: float) -> float:
	match kind:
		Eyes.FELIZ: # Arco ^, como en el dibujo original.
			if dy - 7.0 > -3.0:
				return 0.0
			return clampf(1.0 - absf(Vector2(dx, dy - 7.0).length() - 12.0) / 4.0, 0.0, 1.0)
		Eyes.NORMAL:
			var v := pow(dx / 8.0, 2) + pow(dy / 11.0, 2)
			return clampf((1.0 - v) * 4.0, 0.0, 1.0)
		Eyes.ENFADADO: # Ceja inclinada hacia dentro y ojo pequeño.
			var brow := clampf(1.0 - absf(dy + 4.0 + side * dx * 0.4) / 2.5, 0.0, 1.0) if absf(dx) < 11.0 else 0.0
			var eye := clampf((1.0 - (pow(dx / 4.0, 2) + pow((dy - 6.0) / 5.0, 2))) * 4.0, 0.0, 1.0)
			return maxf(brow, eye)
		Eyes.CERRADOS:
			return clampf(1.0 - absf(dy - 2.0) / 2.0, 0.0, 1.0) if absf(dx) < 10.0 else 0.0
	return 0.0
