class_name BathroomView
extends Node3D
## Las puertas de las cabinas de los baños y la postura de quien está dentro. Una puerta se
## abre cuando alguien va a entrar o a salir y se cierra con pestillo mientras se usa. Solo
## mira el estado de la simulación (Customers lleva el viaje al baño).

const OPEN_ANGLE := -1.75
const OPEN_SPEED := 7.0
const FREE := Color("4caf50")
const TAKEN := Color("d9433b")
## Sentado en el inodoro: un poco hacia atrás y más alto que en una silla.
const SIT_BACK := 0.1
const SIT_HEIGHT := 0.14
## De pie ante el lavabo o el urinario: lo que se acerca a él.
const REACH := 0.32

var sim: RestaurantSim
## Casilla de la cabina -> {hoja, pestillo, frente}
var _doors := {}


func setup(restaurant_sim: RestaurantSim) -> void:
	sim = restaurant_sim
	sim.layout_changed.connect(_rebuild)
	_rebuild()


func _rebuild() -> void:
	for d in _doors.values():
		d["raiz"].queue_free()
	_doors.clear()
	for f in sim.layout.furniture:
		if f["tipo"] != "cabina":
			continue
		var root := Node3D.new()
		root.position = Vector3(f["celda"].x, 0, f["celda"].y)
		root.rotation.y = -f["rot"] * PI / 2.0
		add_child(root)
		var leaf := BathroomModels.door()
		root.add_child(leaf)
		var latch: MeshInstance3D = leaf.get_node("pestillo")
		_doors[f["celda"]] = { "raiz": root, "hoja": leaf, "pestillo": latch, "uid": f["uid"] }


## Esconde la puerta de la cabina que se ha levantado en el modo construcción.
func hide_furniture(uid: int) -> void:
	for d in _doors.values():
		d["raiz"].visible = d["uid"] != uid


## ¿Cómo está cada cabina?: "libre", "abierta" (entran o salen) u "ocupada".
func door_state(cell: Vector2i) -> String:
	for g in sim.groups:
		if g.wc_stall != cell or g.wc_state == "" or g.wc_member >= g.members.size():
			continue
		var m: Mover = g.members[g.wc_member]
		var near := m.pos.distance_to(Vector2(cell))
		if g.wc_state == "dentro":
			return "ocupada"
		if near < 1.35 and (g.wc_state == "yendo" or near < 0.95):
			return "abierta"
	return "libre"


func _process(delta: float) -> void:
	if sim == null:
		return
	var speed: float = maxf(1.0, Game.clock.speed) if Game.has_game() else 1.0
	for cell in _doors:
		var d: Dictionary = _doors[cell]
		var state := door_state(cell)
		var leaf: Node3D = d["hoja"]
		leaf.rotation.y = lerpf(leaf.rotation.y, OPEN_ANGLE if state == "abierta" else 0.0, minf(1.0, delta * OPEN_SPEED * speed))
		(d["pestillo"] as MeshInstance3D).material_override = Bot.material(TAKEN if state == "ocupada" else FREE)


## Pone a quien está en el baño en su postura: sentado en la cabina mirando a la puerta, de
## pie ante el urinario o lavándose las manos. Devuelve si estaba en el baño.
static func pose(bot: Bot, layout: RestaurantLayout, g: CustomerGroup, member: int) -> bool:
	if g.wc_member != member or not g.wc_state in ["dentro", "lavando"]:
		return false
	var cell: Vector2i = g.wc_cell
	for f in layout.furniture:
		var at: Vector2i = f["celda"]
		if g.wc_state == "dentro" and f["tipo"] == "cabina" and at == cell:
			var out := Vector2(Bathrooms.front_of(layout, f) - at)
			bot.pose = Bot.Pose.SENTADO
			bot.activity = "reposo"
			bot.position = Vector3(cell.x - out.x * SIT_BACK, SIT_HEIGHT, cell.y - out.y * SIT_BACK)
			bot.face_direction(Vector3(out.x, 0, out.y))
			return true
		var kind := "lavabo" if g.wc_state == "lavando" else g.wc_kind
		if f["tipo"] == kind and kind != "cabina" and Bathrooms.front_of(layout, f) == cell:
			var to := Vector2(at - cell)
			if kind == "inodoro":
				# Inodoro suelto: se sienta en él, mirando a la puerta.
				bot.pose = Bot.Pose.SENTADO
				bot.activity = "reposo"
				bot.position = Vector3(at.x, SIT_HEIGHT, at.y)
				bot.face_direction(Vector3(-to.x, 0, -to.y))
				return true
			bot.pose = Bot.Pose.DE_PIE
			bot.activity = "lavarse" if kind == "lavabo" else "urinario"
			bot.position = Vector3(cell.x + to.x * REACH, 0, cell.y + to.y * REACH)
			bot.face_direction(Vector3(to.x, 0, to.y))
			return true
	return false
