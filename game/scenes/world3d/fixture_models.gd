class_name FixtureModels
extends RefCounted
## Lo que el local trae puesto y no sale del catálogo: el mostrador entre comedor y cocina con
## lo que lleva encima, los fogones de fábrica, el almacén, el rincón del despacho y las
## plantas de fuera. Usa las mismas piezas que los muebles, para que no se note la diferencia,
## y cada conjunto se funde en unas pocas mallas (MeshMerge).

const WOOD := Color("b07a4a")
const MARBLE := Color("f5f3ee")
const BRASS := Color("c9a15a")
const CARD := [Color("c49a6c"), Color("d8b386"), Color("b5885a")]
## Altura de la encimera del mostrador: encima se apoyan la caja, los vasos...
const COUNTER_TOP := 0.88


## Nodo en `at` girado para que el frente (+z de los modelos) mire hacia `front`.
static func _spot(parent: Node3D, at: Vector3, front: Vector3 = Vector3.BACK) -> Node3D:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = atan2(front.x, front.z)
	parent.add_child(root)
	return root


## Tramos rectos del mostrador: [primera casilla, cuántas] por cada fila seguida hacia +y.
static func counter_runs(cells: Array) -> Array:
	var runs := []
	var sorted := cells.duplicate()
	sorted.sort()
	for c: Vector2i in sorted:
		if not runs.is_empty() and runs.back()[0] + Vector2i(0, runs.back()[1]) == c:
			runs.back()[1] += 1
		else:
			runs.append([c, 1])
	return runs


## Un tramo de mostrador: frente de listones redondos, encimera de mármol de una pieza con las
## esquinas redondeadas y una tira de luz cálida abajo, que se enciende al anochecer.
static func counter(parent: Node3D, start: Vector2i, count: int) -> void:
	var root := _spot(parent, Vector3(start.x, 0, start.y + (count - 1) / 2.0))
	Shapes.pad(root, Vector3(0.88, 0.82, count - 0.04), 0.1, 0.01, Vector3(0, 0.41, 0), WOOD, false)
	Shapes.pad(root, Vector3(1.1, 0.06, count + 0.02), 0.16, 0.024, Vector3(0, COUNTER_TOP - 0.03, 0), MARBLE, false)
	for side in [-1.0, 1.0]:
		var slats := count * 7 - 2
		for i in slats:
			var z := (i - (slats - 1) / 2.0) / 7.0
			FurnitureModels._cyl(root, 0.035, 0.035, 0.7, Vector3(side * 0.435, 0.45, z), Color("94633a"), false)
		var strip := FurnitureModels._box(root, Vector3(0.03, 0.04, count - 0.26), Vector3(side * 0.45, 0.05, 0), Color("ffd59a"), false)
		FurnitureModels._glow(strip, false)
		strip.set_meta("base", 2.2)
		strip.set_meta("dia", 0.5)
	MeshMerge.merge(root, "mostrador|%d" % count)


## Caja registradora: la pantalla mira a quien cobra, del lado de la cocina.
static func till(parent: Node3D, at: Vector3) -> void:
	var root := _spot(parent, at, Vector3.RIGHT)
	Shapes.pad(root, Vector3(0.36, 0.1, 0.34), 0.05, 0.02, Vector3(0, 0.05, 0), Color("2f3236"), false)
	FurnitureModels._rod(root, Vector3(0, 0.09, -0.06), Vector3(0, 0.2, -0.08), 0.02, Color("90a4ae"), false)
	for piece in [[Vector3(0.32, 0.22, 0.03), 0.035, Color("2f3236"), 0.0], [Vector3(0.27, 0.17, 0.01), 0.025, Color("7fc8f0"), 0.017]]:
		var m := Shapes.panel(root, piece[0], piece[1], 0.004, Vector3(0, 0.25, -0.06 + piece[3]), piece[2], false)
		m.rotation.x -= 0.25
		if piece[3] > 0.0:
			FurnitureModels._shine(m, Color("7fc8f0"), 0.6)
	MeshMerge.merge(root, "caja_registradora")


## Vitrina de cristal de cantos redondos con bollería en una bandeja.
static func pastry_case(parent: Node3D, at: Vector3) -> void:
	var root := _spot(parent, at)
	Shapes.pad(root, Vector3(0.6, 0.05, 0.86), 0.12, 0.018, Vector3(0, 0.025, 0), WOOD, false)
	Shapes.pad(root, Vector3(0.5, 0.012, 0.74), 0.09, 0.004, Vector3(0, 0.056, 0), MARBLE, false)
	for k in 6:
		var p := Vector3(-0.12 + (k % 2) * 0.24, 0.062, -0.25 + (k / 2) * 0.25)
		match k % 3:
			0:
				# Cruasán.
				Shapes.tube(root, [p + Vector3(-0.05, 0.02, 0.07), p + Vector3(0.03, 0.035, 0.035), p + Vector3(0.03, 0.035, -0.035), p + Vector3(-0.05, 0.02, -0.07)], 0.03, Color("d9954a"), false)
			1:
				# Rosquilla con glaseado.
				FurnitureModels._ring(root, 0.05, 0.028, p + Vector3(0, 0.028, 0), Color("e0a458"), false)
				FurnitureModels._ring(root, 0.05, 0.023, p + Vector3(0, 0.038, 0), Color("f2a6b8"), false)
			2:
				# Magdalena.
				Shapes.lathe(root, [[0.04, 0.0], [0.058, 0.05], [0.066, 0.06], [0.05, 0.09], [0.0, 0.105]], p, Color("8a5a35"), false)
	var glass := Shapes.pad(root, Vector3(0.56, 0.32, 0.82), 0.11, 0.08, Vector3(0, 0.21, 0), Color(0.8, 0.92, 1.0, 0.38), false)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Shapes.lathe(root, [[0.012, 0.0], [0.012, 0.02], [0.026, 0.03], [0.02, 0.05], [0.0, 0.055]], Vector3(0, 0.37, 0), BRASS, false)
	MeshMerge.merge(root, "vitrina_bolleria")


## Un detalle sobre el mostrador: maceta, vasos boca abajo o grifo de cerveza.
static func counter_item(parent: Node3D, kind: int, at: Vector3) -> void:
	var root := _spot(parent, at, Vector3.RIGHT)
	match kind:
		0:
			FurnitureModels._pot(root, Vector3.ZERO, 0.08, 0.13, Color("f3efe7"), false)
			FurnitureModels._leaves(root, Vector3(0, 0.12, 0), 0.14, false, 12)
		1:
			Shapes.pad(root, Vector3(0.5, 0.012, 0.32), 0.06, 0.004, Vector3(0, 0.006, 0), Color("dfe9f2"), false)
			for k in 6:
				Shapes.lathe(root, [[0.04, 0.0], [0.03, 0.11], [0.0, 0.112]], Vector3(-0.14 + (k % 3) * 0.14, 0.012, -0.06 + (k / 3) * 0.12), Color(0.85, 0.94, 1.0, 0.6), false)
		2:
			# Columna de latón con dos caños y sus palancas, y la rejilla para las gotas.
			var steel := Color("c7ccd1")
			Shapes.pad(root, Vector3(0.36, 0.015, 0.2), 0.05, 0.005, Vector3(0, 0.008, 0.08), steel, false)
			for x in [-0.12, 0.12]:
				Shapes.lathe(root, [[0.045, 0.0], [0.035, 0.02], [0.024, 0.05], [0.024, 0.3]], Vector3(x, 0, -0.08), BRASS, false)
			Shapes.tube(root, [Vector3(-0.2, 0.32, -0.08), Vector3(0.2, 0.32, -0.08)], 0.04, BRASS, false, false)
			for x in [-0.12, 0.12]:
				Shapes.tube(root, [Vector3(x, 0.32, -0.05), Vector3(x, 0.32, 0.04), Vector3(x, 0.24, 0.06)], 0.014, steel, false)
				Shapes.lathe(root, [[0.01, 0.0], [0.014, 0.06], [0.022, 0.12], [0.0, 0.14]], Vector3(x, 0.34, 0.0), Color("2f3236"), false)
	MeshMerge.merge(root, "detalle_mostrador|%d" % kind)


## Fogón de fábrica, el mismo del catálogo: el frente mira al cocinero, que está hacia -x.
static func stove(parent: Node3D, at: Vector3) -> void:
	var root := _spot(parent, at, Vector3.LEFT)
	KitchenModels.build(root, "fogon", false)
	MeshMerge.merge(root, "fabrica|fogon")


## Cafetera de fábrica, sobre el mostrador y de cara al comedor.
static func coffee_machine(parent: Node3D, at: Vector3) -> void:
	var root := _spot(parent, at, Vector3.LEFT)
	KitchenModels._coffee_machine(root, Vector3.ZERO, false)
	MeshMerge.merge(root, "fabrica|cafetera")


## Una casilla de almacén: estantería llena o un montón de cajas, sacos y barriles.
static func storage(parent: Node3D, at: Vector3, front: Vector3, kind: int) -> void:
	var root := _spot(parent, at, front)
	match kind:
		0:
			KitchenModels.build(root, "despensa", false)
		1:
			_crate(root, Vector3(0, 0, -0.16), Vector3(0.62, 0.4, 0.46), CARD[0])
			_crate(root, Vector3(0.06, 0.4, -0.16), Vector3(0.44, 0.32, 0.38), CARD[1])
			_sack(root, Vector3(-0.2, 0, 0.26), Color("efe6cf"))
			_sack(root, Vector3(0.2, 0, 0.27), Color("d6c19a"))
		2:
			# Dos barriles de madera con aros y una caja.
			for x in [-0.23, 0.23]:
				var p := Vector3(x, 0, -0.18)
				Shapes.lathe(root, [[0.17, 0.0], [0.205, 0.15], [0.215, 0.29], [0.205, 0.43], [0.17, 0.58], [0.15, 0.58], [0.15, 0.56], [0.0, 0.56]], p, Color("9a6b43"), false)
				for ring in [[0.19, 0.09], [0.213, 0.22], [0.213, 0.36], [0.19, 0.49]]:
					FurnitureModels._ring(root, ring[0], 0.01, p + Vector3(0, ring[1], 0), Color("5b6168"), false)
			_crate(root, Vector3(-0.14, 0, 0.26), Vector3(0.44, 0.28, 0.32), CARD[2])
			_sack(root, Vector3(0.27, 0, 0.27), Color("efe6cf"))
	MeshMerge.merge(root, "almacen|%d" % kind)


## Caja de cartón con su precinto. `at` es el centro de la base.
static func _crate(root: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	Shapes.pad(root, size, 0.025, 0.01, at + Vector3(0, size.y / 2.0, 0), color, false)
	FurnitureModels._box(root, Vector3(0.06, 0.003, size.z), at + Vector3(0, size.y + 0.001, 0), Color("efe3c8"), false)


static func _sack(root: Node3D, at: Vector3, color: Color) -> void:
	Shapes.lathe(root, [[0.13, 0.0], [0.18, 0.05], [0.175, 0.2], [0.1, 0.3], [0.045, 0.33], [0.075, 0.38]], at, color, false)
	FurnitureModels._ring(root, 0.05, 0.01, at + Vector3(0, 0.33, 0), Color("8a5a35"), false)


## Librería estrecha del despacho, pegada al tabique (el fondo hacia -z).
static func office_shelf(parent: Node3D, at: Vector3) -> void:
	var root := _spot(parent, at)
	var wood := Color("8a5a35")
	FurnitureModels._box(root, Vector3(0.84, 1.0, 0.02), Vector3(0, 0.56, -0.12), wood.darkened(0.15), false)
	for x in [-0.42, 0.42]:
		Shapes.pad(root, Vector3(0.05, 1.06, 0.27), 0.024, 0.01, Vector3(x, 0.54, 0), wood, false)
	Shapes.pad(root, Vector3(0.94, 0.045, 0.3), 0.08, 0.018, Vector3(0, 1.09, 0), wood, false)
	var colors := [Color("c0504d"), Color("4f81bd"), Color("9bbb59"), Color("edae49"), Color("e8dcc4")]
	for shelf in 3:
		var y := 0.08 + shelf * 0.33
		Shapes.pad(root, Vector3(0.82, 0.025, 0.25), 0.02, 0.01, Vector3(0, y, 0), wood.darkened(0.1), false)
		var x := -0.38
		for k in 7 - shelf:
			var h := 0.19 + float((k * 7 + shelf * 3) % 4) * 0.02
			var w := 0.05 + float((k * 5 + shelf) % 3) * 0.015
			var color: Color = colors[(k + shelf * 2) % colors.size()]
			FurnitureModels._box(root, Vector3(w, h, 0.16), Vector3(x + w / 2.0, y + 0.012 + h / 2.0, 0), color, false)
			FurnitureModels._cyl(root, w / 2.0, w / 2.0, h, Vector3(x + w / 2.0, y + 0.012 + h / 2.0, 0.08), color, false)
			x += w + 0.005
	FurnitureModels._pot(root, Vector3(0.28, 1.112, 0), 0.07, 0.1, Color("f3efe7"), false)
	FurnitureModels._leaves(root, Vector3(0.28, 1.2, 0), 0.12, false, 9)
	MeshMerge.merge(root, "fabrica|libreria")


## Planta grande del despacho.
static func office_plant(parent: Node3D, at: Vector3) -> void:
	var root := _spot(parent, at)
	FurnitureModels._pot(root, Vector3.ZERO, 0.2, 0.32, Color("b5651d"), false)
	FurnitureModels._leaves(root, Vector3(0, 0.3, 0), 0.37, false, 21)
	MeshMerge.merge(root, "fabrica|planta")


## Arriate de fuera: bordillo de madera de esquinas redondas, tierra y matas con flores.
static func flower_bed(parent: Node3D, at: Vector3, length: float, along_z: bool) -> void:
	var root := _spot(parent, at, Vector3.RIGHT if along_z else Vector3.BACK)
	Shapes.pad(root, Vector3(length, 0.22, 0.6), 0.2, 0.03, Vector3.ZERO, Color("b98858"), false)
	Shapes.pad(root, Vector3(length - 0.12, 0.04, 0.48), 0.16, 0.01, Vector3(0, 0.1, 0), Color("6b4a32"), false)
	var n := int(length / 0.4)
	for i in n:
		var p := Vector3((i - (n - 1) / 2.0) * (length - 0.5) / maxf(1.0, n - 1.0), 0.17, 0.05 * (1 if i % 2 == 0 else -1))
		if i % 2 == 0:
			FurnitureModels._bush(root, p, 0.14, 4, false)
			for k in 7:
				var a := k * 2.4
				FurnitureModels._sphere(root, 0.035, p + Vector3(cos(a) * 0.13, 0.12 + 0.02 * (k % 3), sin(a) * 0.13), FurnitureModels.FLOWERS[(i / 2 + k % 2) % FurnitureModels.FLOWERS.size()], false)
		else:
			FurnitureModels._leaves(root, p - Vector3(0, 0.06, 0), 0.2, false, 12)
	MeshMerge.merge(root, "arriate|%.1f" % length)
	_without_shadow(root)


## Árbol de fuera: tronco que se ensancha en la raíz, dos ramas y copa de hojas.
static func tree(parent: Node3D, at: Vector3, size: float) -> void:
	var root := _spot(parent, at)
	var bark := Color("7a5232")
	Shapes.lathe(root, [[0.17 * size, -0.15], [0.11 * size, 0.1 * size], [0.08 * size, 0.5 * size], [0.07 * size, 1.1 * size]], Vector3.ZERO, bark, false)
	for x in [-1.0, 1.0]:
		FurnitureModels._rod(root, Vector3(0, 0.65, 0) * size, Vector3(x * 0.28, 1.05, 0.08) * size, 0.035 * size, bark, false)
	FurnitureModels._canopy(root, Vector3(0, 1.35, 0) * size, 0.58 * size, false)
	MeshMerge.merge(root, "arbol|%.2f" % size)


static func _without_shadow(root: Node3D) -> void:
	for m in root.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
