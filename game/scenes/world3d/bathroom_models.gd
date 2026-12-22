class_name BathroomModels
extends RefCounted
## Las piezas de los baños separados: la cabina individual con su inodoro, el urinario de
## pared y los carteles de mujeres y hombres. El lavabo y el inodoro suelto están en
## RoomModels. Sin girar, el frente (por donde se entra) mira a +z.

const PORCELAIN := RoomModels.PORCELAIN
const CHROME := RoomModels.CHROME
const PANEL := Color("7fb0ad")
const WOMEN_COLOR := Color("c2557f")
const MEN_COLOR := Color("3f6fb0")
## Alto de los tabiques: tapan a quien está sentado y se le adivina la cabeza por arriba.
const HEIGHT := 0.98
const GAP := 0.12
const HINGE := Vector3(-0.41, 0, 0.44)
const DOOR_WIDTH := 0.76


static func build(root: Node3D, style: String, ghost: bool) -> bool:
	match style:
		"cabina":
			_cubicle(root, ghost)
		"urinario":
			_urinal(root, ghost)
		"cartel_mujeres":
			_sign(root, true, ghost)
		"cartel_hombres":
			_sign(root, false, ghost)
		_:
			return false
	return true


static func _cubicle(root: Node3D, ghost: bool) -> void:
	RoomModels._toilet(root, ghost)
	var mid := GAP + HEIGHT / 2.0
	for side in [-1.0, 1.0]:
		var wall := Shapes.panel(root, Vector3(0.94, HEIGHT, 0.035), 0.05, 0.012, Vector3(side * 0.475, mid, -0.01), PANEL, ghost)
		wall.rotation.y = PI / 2.0
		for z in [-0.4, 0.4]:
			FurnitureModels._cyl(root, 0.016, 0.02, GAP + 0.02, Vector3(side * 0.475, GAP / 2.0, z), CHROME, ghost)
		# Montante de delante, donde cierra la puerta.
		Shapes.pad(root, Vector3(0.07, HEIGHT + 0.02, 0.05), 0.02, 0.012, Vector3(side * 0.455, mid, 0.44), PANEL.darkened(0.18), ghost)
	# Barra que une los dos tabiques por delante.
	Shapes.tube(root, [Vector3(-0.47, GAP + HEIGHT + 0.03, 0.44), Vector3(0.47, GAP + HEIGHT + 0.03, 0.44)], 0.018, CHROME, ghost)
	if ghost:
		# En el local, la puerta es una pieza aparte que se abre y se cierra (BathroomView).
		var leaf := door(true)
		root.add_child(leaf)


## La hoja de la puerta, con el eje en la bisagra: girarla la abre hacia fuera. El pestillo
## («Libre» en verde, «Ocupado» en rojo) es el nodo "pestillo".
static func door(ghost := false) -> Node3D:
	var hinge := Node3D.new()
	hinge.position = HINGE
	Shapes.panel(hinge, Vector3(DOOR_WIDTH, HEIGHT - 0.04, 0.03), 0.05, 0.012, Vector3(DOOR_WIDTH / 2.0 + 0.03, GAP + HEIGHT / 2.0, 0), PANEL.lightened(0.22), ghost)
	for y in [0.32, 0.9]:
		FurnitureModels._cyl(hinge, 0.018, 0.018, 0.08, Vector3(0.015, y, 0.012), CHROME, ghost)
	var knob := FurnitureModels._sphere(hinge, 0.022, Vector3(DOOR_WIDTH - 0.06, 0.62, 0.035), CHROME, ghost)
	knob.scale.z = 0.8
	if not ghost:
		var latch := MeshInstance3D.new()
		latch.name = "pestillo"
		var disc := CylinderMesh.new()
		disc.top_radius = 0.042
		disc.bottom_radius = 0.042
		disc.height = 0.012
		disc.radial_segments = 16
		latch.mesh = disc
		latch.rotation.x = PI / 2.0
		latch.position = Vector3(DOOR_WIDTH - 0.08, 0.76, 0.022)
		hinge.add_child(latch)
	return hinge


static func _urinal(root: Node3D, ghost: bool) -> void:
	# Panel de azulejo, taza ovalada colgada de la pared, pulsador y una mampara a cada lado.
	Shapes.panel(root, Vector3(0.8, 1.06, 0.05), 0.05, 0.014, Vector3(0, 0.53, -0.465), Color("dbe8ea"), ghost)
	Shapes.panel(root, Vector3(0.4, 0.66, 0.1), 0.17, 0.035, Vector3(0, 0.62, -0.41), PORCELAIN, ghost)
	var bowl := Shapes.lathe(root, [[0.03, 0.0], [0.1, 0.03], [0.165, 0.11], [0.185, 0.2], [0.178, 0.215], [0.15, 0.2], [0.11, 0.1], [0.0, 0.07]], Vector3(0, 0.27, -0.29), PORCELAIN, ghost)
	bowl.scale.z = 0.95
	var hollow := FurnitureModels._sphere(root, 0.13, Vector3(0, 0.68, -0.36), Color("d5dde0"), ghost)
	hollow.scale = Vector3(0.95, 1.6, 0.25)
	FurnitureModels._cyl(root, 0.028, 0.028, 0.006, Vector3(0, 0.355, -0.29), CHROME, ghost)
	Shapes.tube(root, [Vector3(0, 0.95, -0.4), Vector3(0, 1.02, -0.4), Vector3(0, 1.05, -0.44)], 0.014, CHROME, ghost)
	var button := Shapes.lathe(root, [[0.035, 0.0], [0.035, 0.012], [0.024, 0.022]], Vector3(0, 1.0, -0.4), CHROME, ghost)
	button.rotation.x = PI / 2.0
	for side in [-1.0, 1.0]:
		var screen := Shapes.panel(root, Vector3(0.44, 0.72, 0.03), 0.14, 0.012, Vector3(side * 0.465, 0.72, -0.26), PANEL, ghost)
		screen.rotation.y = PI / 2.0


## Cartel colgado de dos varillas, con el muñeco por las dos caras.
static func _sign(root: Node3D, women: bool, ghost: bool) -> void:
	var color := WOMEN_COLOR if women else MEN_COLOR
	for x in [-0.17, 0.17]:
		FurnitureModels._cyl(root, 0.007, 0.007, 0.62, Vector3(x, 2.05, 0), CHROME, ghost)
	Shapes.panel(root, Vector3(0.5, 0.58, 0.035), 0.09, 0.012, Vector3(0, 1.48, 0), color, ghost)
	for side in [-1.0, 1.0]:
		person_icon(root, Vector3(0, 1.48, side * 0.026), women, ghost)


## El muñeco de los baños, en blanco: cabeza, tronco (con falda en el de mujeres) y piernas.
static func person_icon(root: Node3D, at: Vector3, women: bool, ghost: bool) -> void:
	var thin := 0.014
	var head := FurnitureModels._cyl(root, 0.05, 0.05, thin, at + Vector3(0, 0.17, 0), Color.WHITE, ghost)
	head.rotation.x = PI / 2.0
	if women:
		var skirt := FurnitureModels._cyl(root, 0.045, 0.125, 0.23, at + Vector3(0, -0.01, 0), Color.WHITE, ghost)
		skirt.scale.z = 0.06
	else:
		Shapes.panel(root, Vector3(0.14, 0.2, thin), 0.035, 0.004, at + Vector3(0, 0.005, 0), Color.WHITE, ghost)
	for x in [-0.034, 0.034]:
		Shapes.panel(root, Vector3(0.048, 0.17, thin), 0.02, 0.004, at + Vector3(x, -0.155, 0), Color.WHITE, ghost)
	for side in [-1.0, 1.0]:
		var shoulder := Node3D.new()
		shoulder.position = at + Vector3(side * (0.105 if women else 0.095), 0.015, 0)
		shoulder.rotation.z = side * (0.4 if women else 0.06)
		root.add_child(shoulder)
		Shapes.panel(shoulder, Vector3(0.036, 0.19, thin), 0.017, 0.004, Vector3.ZERO, Color.WHITE, ghost)
