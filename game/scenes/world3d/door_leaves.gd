class_name DoorLeaves
extends RefCounted
## Las hojas de las puertas de dentro. Están cerradas, para que se vea que ahí hay una puerta,
## y se abren solas cuando alguien va a cruzarlas. Cada hoja se dibuja dos veces: entera y
## cortada a media altura, para cuando las paredes están bajadas.

## Altura a la que se cortan las puertas con las paredes bajadas: tapa poco y se ve qué es.
const LOW := 0.62
## Lo que tarda en abrirse (en aperturas por segundo) y lo que espera antes de cerrarse.
const SPEED := 5.0
const HOLD := 0.35

var sim: RestaurantSim
## {nodos, borde, bisagra, eje, dentro, tope (grados, o metros si corre), corre, abierta, espera}
var _leaves: Array[Dictionary] = []


func _init(restaurant_sim: RestaurantSim) -> void:
	sim = restaurant_sim


func clear() -> void:
	_leaves.clear()


## Apunta una hoja ya dibujada. `axis` va de la bisagra al otro lado con la puerta cerrada e
## `inward` hacia donde abre; `limit`, lo que se abre (o lo que corre, si `slides`). Con
## `moves` a falso se queda siempre abierta.
func add(e: Vector2i, nodes: Array[Node3D], hinge: Vector3, axis: Vector3, inward: Vector3, limit: float, slides := false, moves := true) -> void:
	var leaf := { "nodos": nodes, "borde": e, "bisagra": hinge, "eje": axis, "dentro": inward, "tope": limit,
			"corre": slides, "abierta": 0.0 if moves else 1.0, "espera": 0.0 }
	_pose(leaf)
	if moves and limit > 0.0:
		_leaves.append(leaf)


## Abre las que alguien va a cruzar y cierra las demás.
func update(delta: float) -> void:
	if _leaves.is_empty():
		return
	var crossed := crossings(sim)
	for leaf in _leaves:
		leaf["espera"] = HOLD if crossed.has(leaf["borde"]) else maxf(0.0, leaf["espera"] - delta)
		var goal := 1.0 if leaf["espera"] > 0.0 else 0.0
		if leaf["abierta"] != goal:
			leaf["abierta"] = move_toward(leaf["abierta"], goal, delta * SPEED)
			_pose(leaf)


## Bordes que alguien está cruzando o va a cruzar en los dos próximos pasos.
static func crossings(restaurant_sim: RestaurantSim) -> Dictionary:
	var out := {}
	for a in restaurant_sim.agents():
		var mover: Mover = a[0]
		var from := mover.last_cell
		for i in mini(2, mover.path.size()):
			var to: Vector2i = mover.path[i]
			out[EdgeGrid.edge_between(from, to)] = true
			from = to
	return out


static func _pose(leaf: Dictionary) -> void:
	var axis: Vector3 = leaf["eje"]
	var dir := axis
	var at: Vector3 = leaf["bisagra"]
	if leaf["corre"]:
		at += axis * float(leaf["tope"]) * float(leaf["abierta"])
	else:
		var a := deg_to_rad(float(leaf["tope"]) * float(leaf["abierta"]))
		dir = axis * cos(a) + (leaf["dentro"] as Vector3) * sin(a)
	for node: Node3D in leaf["nodos"]:
		node.position = at
		node.rotation.y = atan2(-dir.z, dir.x)
