class_name DeliveryBoxes
extends Node3D
## Las cajas del pedido amontonadas en la entrada hasta que alguien las guarda: las de cartón
## son del almacén y las blancas, con la tapa azul, van a la nevera.

const CARDBOARD := [Color("c49a6c"), Color("d8b386"), Color("b98f5f")]
const TAPE := Color("e9d9b6")
const COOL := Color("eef4f7")
const COOL_LID := Color("5aa9d6")
const SIZE := Vector3(0.34, 0.26, 0.3)
## Hueco de cada caja en el montón (x, piso, z): cuatro abajo y las demás encima.
const SPOTS := [
	Vector3(-0.19, 0, -0.17), Vector3(0.19, 0, -0.15), Vector3(-0.18, 0, 0.18), Vector3(0.2, 0, 0.17),
	Vector3(-0.1, 1, -0.05), Vector3(0.22, 1, 0.02), Vector3(-0.12, 1, 0.24), Vector3(0.05, 2, 0.05),
]

var sim: RestaurantSim
## Lo que hay dibujado, para no rehacer el montón en cada fotograma.
var _drawn := ""


func setup(restaurant: RestaurantSim) -> void:
	sim = restaurant


func _process(_delta: float) -> void:
	if sim == null:
		return
	var pile := waiting()
	var now := "" if pile.is_empty() else str(sim.pantry.boxes_cell(), pile.map(func(b: Dictionary): return b["frio"]))
	if now == _drawn:
		return
	_drawn = now
	for child in get_children():
		child.queue_free()
	if pile.is_empty():
		return
	var cell := sim.pantry.boxes_cell()
	position = Vector3(cell.x, 0, cell.y)
	for i in mini(pile.size(), SPOTS.size()):
		var box := make_box(pile[i]["frio"], i)
		box.position = Vector3(SPOTS[i].x, SPOTS[i].y * SIZE.y, SPOTS[i].z)
		# Dejadas de cualquier manera, no en formación.
		box.rotation.y = (i * 7 % 5 - 2) * 0.09
		add_child(box)


## Las que siguen en el suelo (no las que ya lleva alguien en brazos).
func waiting() -> Array:
	return sim.pantry.boxes.filter(func(b: Dictionary):
		return b["quien"] == null or b["quien"].task.get("fase", "") != "llevar_caja")


## ¿Se ve el montón en esta casilla?
func at(cell: Vector2i) -> bool:
	return _drawn != "" and sim.pantry.boxes_cell() == cell


static func make_box(cold: bool, variant: int = 0) -> Node3D:
	var box := Node3D.new()
	_part(box, SIZE, Vector3(0, SIZE.y / 2.0, 0), COOL if cold else CARDBOARD[variant % CARDBOARD.size()])
	if cold:
		_part(box, Vector3(SIZE.x + 0.02, 0.05, SIZE.z + 0.02), Vector3(0, SIZE.y - 0.025, 0), COOL_LID)
	else:
		_part(box, Vector3(0.06, SIZE.y + 0.006, SIZE.z + 0.006), Vector3(0, SIZE.y / 2.0, 0), TAPE)
	return box


static func _part(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = RoomFinishes.box_mesh(size)
	mesh.material_override = Bot.material(color)
	mesh.position = pos
	parent.add_child(mesh)
