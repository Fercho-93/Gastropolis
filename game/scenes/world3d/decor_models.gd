class_name DecorModels
extends RefCounted
## Modelos de las plantas, luces, decoración y muebles de servicio del catálogo ampliado,
## con las mismas piezas sencillas y colores por variante que FurnitureModels. Sin girar, el
## frente mira a +z; lo que va contra la pared tiene la espalda hacia -z. Los muebles de dos
## casillas van de la (0, 0) a la (1, 0): su centro está en x = 0,5.


const TERRACOTTA := Color("c46a3c")
const STEEL := Color("c7ccd1")
const CHROME := Color("d8dde2")
const OLIVE_LEAF := Color("8a9a6b")
const CACTUS := Color("4f8a4b")


## Construye el estilo `style` en `root`. false si no es de este catálogo.
static func build(root: Node3D, style: String, ghost: bool) -> bool:
	match style:
		"cactus":
			_cactus(root, ghost)
		"monstera":
			_monstera(root, ghost)
		"bambu":
			_bamboo(root, ghost)
		"olivo":
			_olive(root, ghost)
		"bonsai":
			_bonsai(root, ghost)
		"globo", "mimbre", "edison", "farol_papel", "arana":
			_pendant(root, style, ghost)
		"arco":
			_arc_lamp(root, ghost)
		"barril":
			_barrel(root, ghost)
		"bolas":
			_gumball(root, ghost)
		"biombo":
			_screen(root, ghost)
		"carrito":
			_dessert_cart(root, ghost)
		"escultura":
			_sculpture(root, ghost)
		"gramola":
			_jukebox(root, ghost)
		"chimenea":
			_fireplace(root, ghost)
		"piano":
			_piano(root, ghost)
		"papelera":
			FurnitureModels._cyl(root, 0.15, 0.12, 0.42, Vector3(0, 0.21, 0), Color("5b6168"), ghost)
			FurnitureModels._cyl(root, 0.16, 0.16, 0.03, Vector3(0, 0.43, 0), Color("3d4248"), ghost)
			FurnitureModels._cyl(root, 0.1, 0.1, 0.02, Vector3(0, 0.45, 0), Color("2a2d34"), ghost)
		"banco":
			_bench(root, ghost)
		"estacion":
			_waiter_station(root, ghost)
		"aparador":
			_sideboard(root, ghost)
		"sillon":
			_wingchair(root, ghost)
		_:
			return false
	return true


# --- Plantas -------------------------------------------------------------------------------

static func _cactus(root: Node3D, ghost: bool) -> void:
	for i in 3:
		var at := Vector3(-0.22 + i * 0.22, 0, 0.05 - (i % 2) * 0.12)
		FurnitureModels._pot(root, at, 0.09, 0.14, TERRACOTTA.lightened(0.06 * i), ghost)
		var h := 0.18 + i * 0.08
		FurnitureModels._cyl(root, 0.045, 0.05, h, at + Vector3(0, 0.14 + h / 2.0, 0), CACTUS, ghost)
		FurnitureModels._sphere(root, 0.045, at + Vector3(0, 0.14 + h, 0), CACTUS, ghost)
		for arm in i:
			var dir := -1.0 if arm == 0 else 1.0
			FurnitureModels._cyl(root, 0.025, 0.025, 0.1, at + Vector3(dir * 0.07, 0.2 + h * 0.5, 0), CACTUS.lightened(0.08), ghost)
			FurnitureModels._box(root, Vector3(0.06, 0.03, 0.04), at + Vector3(dir * 0.04, 0.15 + h * 0.45, 0), CACTUS.lightened(0.08), ghost)
	FurnitureModels._sphere(root, 0.03, Vector3(0.22, 0.48, 0.05), FurnitureModels.FLOWERS[0], ghost)


static func _monstera(root: Node3D, ghost: bool) -> void:
	FurnitureModels._pot(root, Vector3.ZERO, 0.2, 0.34, FurnitureModels._c("maceta", FurnitureModels.CERAMIC), ghost)
	for i in 8:
		var a := i * TAU / 8.0 + 0.3
		var h := 0.55 + 0.25 * float(i % 3) / 2.0
		var stem := FurnitureModels._cyl(root, 0.012, 0.012, h, Vector3(cos(a) * 0.08, 0.34 + h / 2.0, sin(a) * 0.08), FurnitureModels.LEAF_DARK, ghost)
		stem.rotation = Vector3(sin(a) * 0.35, 0, -cos(a) * 0.35)
		# Hoja grande partida en dos mitades (la hendidura de la costilla de Adán).
		var tip := Vector3(cos(a) * (0.2 + h * 0.35), 0.34 + h, sin(a) * (0.2 + h * 0.35))
		for half in [-1.0, 1.0]:
			var leaf := FurnitureModels._sphere(root, 0.12, tip + Vector3(-sin(a), 0, cos(a)) * half * 0.06, FurnitureModels.LEAF if i % 2 == 0 else FurnitureModels.LEAF_DARK, ghost)
			leaf.scale = Vector3(1.0, 0.12, 0.6)
			leaf.rotation = Vector3(0, -a, 0.35)


static func _bamboo(root: Node3D, ghost: bool) -> void:
	FurnitureModels._box(root, Vector3(0.7, 0.3, 0.4), Vector3(0, 0.15, 0), Color("8e979f"), ghost)
	FurnitureModels._box(root, Vector3(0.64, 0.02, 0.34), Vector3(0, 0.3, 0), Color("5b3d26"), ghost)
	for i in 7:
		var x := -0.26 + i * 0.087
		var z := -0.08 + float((i * 5) % 3) * 0.08
		var h := 0.9 + float((i * 7) % 5) * 0.1
		FurnitureModels._cyl(root, 0.018, 0.02, h, Vector3(x, 0.3 + h / 2.0, z), Color("9bb35a"), ghost)
		for node in 3:
			FurnitureModels._cyl(root, 0.022, 0.022, 0.015, Vector3(x, 0.45 + node * h / 3.2, z), Color("7a8f45"), ghost)
		for k in 3:
			var leaf := FurnitureModels._sphere(root, 0.06, Vector3(x + 0.05 * (1 - k), 0.3 + h - k * 0.12, z), FurnitureModels.LEAF_LIGHT if k % 2 == 0 else FurnitureModels.LEAF, ghost)
			leaf.scale = Vector3(1.8, 0.18, 0.5)
			leaf.rotation.y = i * 0.9 + k


static func _olive(root: Node3D, ghost: bool) -> void:
	FurnitureModels._pot(root, Vector3.ZERO, 0.28, 0.42, TERRACOTTA, ghost)
	# Tronco retorcido: tres tramos girados.
	var trunk := Color("6b5a45")
	var a := FurnitureModels._cyl(root, 0.05, 0.07, 0.4, Vector3(0.02, 0.62, 0), trunk, ghost)
	a.rotation.z = 0.25
	var b := FurnitureModels._cyl(root, 0.04, 0.05, 0.35, Vector3(-0.04, 0.95, 0.03), trunk, ghost)
	b.rotation.z = -0.3
	var c := FurnitureModels._cyl(root, 0.025, 0.035, 0.3, Vector3(0.1, 1.05, -0.03), trunk, ghost)
	c.rotation.z = -0.9
	var spots := [Vector3(0, 1.35, 0), Vector3(0.25, 1.22, 0.05), Vector3(-0.22, 1.25, 0.1), Vector3(0.05, 1.45, -0.15),
			Vector3(-0.1, 1.2, -0.2), Vector3(0.18, 1.4, 0.18), Vector3(-0.2, 1.42, -0.05)]
	for i in spots.size():
		FurnitureModels._sphere(root, 0.2 - 0.02 * (i % 3), spots[i], OLIVE_LEAF.lightened(0.06 * (i % 3)), ghost)
	for i in 6:
		FurnitureModels._sphere(root, 0.025, spots[i] + Vector3(0.12, -0.1, 0.1), Color("3f3a2a"), ghost)


static func _bonsai(root: Node3D, ghost: bool) -> void:
	var stand := Color("3a2a1e")
	FurnitureModels._box(root, Vector3(0.36, 0.04, 0.36), Vector3(0, 0.5, 0), stand, ghost)
	for corner in [Vector3(-0.15, 0, -0.15), Vector3(0.15, 0, -0.15), Vector3(-0.15, 0, 0.15), Vector3(0.15, 0, 0.15)]:
		FurnitureModels._box(root, Vector3(0.04, 0.48, 0.04), corner + Vector3(0, 0.24, 0), stand, ghost)
	FurnitureModels._box(root, Vector3(0.34, 0.06, 0.22), Vector3(0, 0.55, 0), Color("2e5e74"), ghost)
	var trunk := FurnitureModels._cyl(root, 0.02, 0.035, 0.28, Vector3(0.03, 0.7, 0), Color("5a4632"), ghost)
	trunk.rotation.z = -0.5
	for spot in [Vector3(0.12, 0.85, 0), Vector3(-0.06, 0.8, 0.04), Vector3(0.02, 0.92, -0.04)]:
		var cloud := FurnitureModels._sphere(root, 0.1, spot, FurnitureModels.LEAF_DARK, ghost)
		cloud.scale = Vector3(1.3, 0.55, 1.0)


# --- Luces ---------------------------------------------------------------------------------

## Lámparas que cuelgan del techo: cable y la pieza a ~1,4 de alto.
static func _pendant(root: Node3D, style: String, ghost: bool) -> void:
	match style:
		"globo":
			FurnitureModels._cyl(root, 0.008, 0.008, 1.0, Vector3(0, 2.05, 0), FurnitureModels.IRON, ghost)
			FurnitureModels._cyl(root, 0.04, 0.04, 0.04, Vector3(0, 1.57, 0), FurnitureModels.BRASS, ghost)
			var globe := FurnitureModels._sphere(root, 0.18, Vector3(0, 1.4, 0), Color("fff6e4"), ghost)
			FurnitureModels._glow(globe, ghost)
			if not ghost:
				FurnitureModels._light(root, Vector3(0, 1.3, 0), 3.4, 0.9)
		"mimbre":
			FurnitureModels._cyl(root, 0.008, 0.008, 1.0, Vector3(0, 2.1, 0), Color("8a6e4b"), ghost)
			var weave := Color("d8b67a")
			for k in 5:
				var ring := TorusMesh.new()
				var radius := 0.1 + k * 0.05
				ring.inner_radius = radius - 0.015
				ring.outer_radius = radius
				FurnitureModels._add(root, ring, Vector3(0, 1.6 - k * 0.045 - k * k * 0.004, 0), weave.darkened(0.05 * (k % 2)), ghost)
			FurnitureModels._glow(FurnitureModels._sphere(root, 0.06, Vector3(0, 1.42, 0), FurnitureModels.WARM_LIGHT, ghost), ghost)
			if not ghost:
				FurnitureModels._light(root, Vector3(0, 1.3, 0), 3.0, 0.9)
		"edison":
			for k in 3:
				var x := -0.2 + k * 0.2
				var drop := 0.25 + float((k * 2) % 3) * 0.12
				FurnitureModels._cyl(root, 0.006, 0.006, 1.0 + drop, Vector3(x, 2.1 - drop / 2.0, 0), Color("1d1d22"), ghost)
				FurnitureModels._cyl(root, 0.022, 0.022, 0.05, Vector3(x, 1.58 - drop, 0), Color("8a5a35"), ghost)
				var bulb := FurnitureModels._sphere(root, 0.06, Vector3(x, 1.5 - drop, 0), Color("ffb347"), ghost)
				bulb.scale = Vector3(1.0, 1.35, 1.0)
				FurnitureModels._glow(bulb, ghost)
			if not ghost:
				FurnitureModels._light(root, Vector3(0, 1.2, 0), 3.0, 0.8)
		"farol_papel":
			FurnitureModels._cyl(root, 0.006, 0.006, 1.0, Vector3(0, 2.1, 0), FurnitureModels.IRON, ghost)
			var lantern := FurnitureModels._sphere(root, 0.2, Vector3(0, 1.4, 0), Color("fbf3e2"), ghost)
			lantern.scale = Vector3(1.0, 1.25, 1.0)
			FurnitureModels._glow(lantern, ghost)
			for k in 4:
				var rib := TorusMesh.new()
				var r := 0.2 * sin(PI * (k + 1) / 5.0)
				rib.inner_radius = r - 0.006
				rib.outer_radius = r + 0.004
				FurnitureModels._add(root, rib, Vector3(0, 1.4 + 0.25 * cos(PI * (k + 1) / 5.0), 0), Color("1d1d22"), ghost)
			FurnitureModels._cyl(root, 0.06, 0.06, 0.03, Vector3(0, 1.66, 0), Color("1d1d22"), ghost)
			if not ghost:
				FurnitureModels._light(root, Vector3(0, 1.3, 0), 3.0, 0.8)
		"arana":
			var gold := Color("d4af37")
			FurnitureModels._cyl(root, 0.012, 0.012, 0.8, Vector3(0, 2.15, 0), gold, ghost)
			FurnitureModels._sphere(root, 0.07, Vector3(0, 1.62, 0), gold, ghost)
			FurnitureModels._cyl(root, 0.03, 0.05, 0.3, Vector3(0, 1.45, 0), gold, ghost)
			for tier in 2:
				var count := 6 - tier * 2
				var reach := 0.36 - tier * 0.14
				var y := 1.38 + tier * 0.16
				for i in count:
					var a := i * TAU / count + tier * 0.4
					var arm := FurnitureModels._cyl(root, 0.01, 0.01, reach, Vector3(cos(a) * reach / 2.0, y, sin(a) * reach / 2.0), gold, ghost)
					arm.rotation = Vector3(0, -a, PI / 2.0)
					var tip := Vector3(cos(a) * reach, y, sin(a) * reach)
					FurnitureModels._cyl(root, 0.03, 0.02, 0.03, tip + Vector3(0, 0.02, 0), gold, ghost)
					FurnitureModels._glow(FurnitureModels._cyl(root, 0.012, 0.012, 0.07, tip + Vector3(0, 0.07, 0), Color("fff4dc"), ghost), ghost)
					FurnitureModels._sphere(root, 0.02, tip - Vector3(0, 0.05, 0), Color(0.9, 0.95, 1.0, 0.7), ghost)
			if not ghost:
				FurnitureModels._light(root, Vector3(0, 1.3, 0), 4.2, 1.2)


static func _arc_lamp(root: Node3D, ghost: bool) -> void:
	FurnitureModels._cyl(root, 0.15, 0.16, 0.08, Vector3(-0.2, 0.04, -0.2), Color("f2f0eb"), ghost)
	var steel := Color("b0b6bc")
	var prev := Vector3(-0.2, 0.08, -0.2)
	for k in 8:
		var t := (k + 1) / 8.0
		var p := Vector3(-0.2 + 0.7 * t, 0.08 + 1.55 * sin(t * PI * 0.62), -0.2 + 0.3 * t)
		var seg := prev.distance_to(p)
		var m := FurnitureModels._cyl(root, 0.012, 0.012, seg, (prev + p) / 2.0, steel, ghost)
		m.quaternion = Quaternion(Vector3.UP, (p - prev).normalized())
		prev = p
	var shade := FurnitureModels._sphere(root, 0.2, prev - Vector3(0, 0.08, 0), Color("2f3236"), ghost)
	shade.scale = Vector3(1, 0.6, 1)
	FurnitureModels._glow(FurnitureModels._sphere(root, 0.07, prev - Vector3(0, 0.16, 0), FurnitureModels.WARM_LIGHT, ghost), ghost)
	if not ghost:
		FurnitureModels._light(root, prev - Vector3(0, 0.3, 0), 2.6, 0.8)


# --- Decoración ----------------------------------------------------------------------------

static func _barrel(root: Node3D, ghost: bool) -> void:
	var wood := Color("8a5a35")
	FurnitureModels._cyl(root, 0.26, 0.24, 0.7, Vector3(0, 0.35, 0), wood, ghost)
	FurnitureModels._cyl(root, 0.29, 0.29, 0.3, Vector3(0, 0.35, 0), wood.lightened(0.05), ghost)
	for y in [0.1, 0.35, 0.6]:
		FurnitureModels._cyl(root, 0.3 if y == 0.35 else 0.265, 0.3 if y == 0.35 else 0.265, 0.03, Vector3(0, y, 0), Color("3d3a36"), ghost)
	FurnitureModels._cyl(root, 0.36, 0.36, 0.04, Vector3(0, 0.72, 0), Color("b07a4a"), ghost)
	for k in 2:
		var at := Vector3(-0.1 + k * 0.2, 0.74, 0.05)
		FurnitureModels._cyl(root, 0.006, 0.006, 0.08, at + Vector3(0, 0.04, 0), Color(0.9, 0.95, 1.0, 0.6), ghost)
		FurnitureModels._cyl(root, 0.035, 0.02, 0.06, at + Vector3(0, 0.11, 0), Color("7a2e3a"), ghost)


static func _gumball(root: Node3D, ghost: bool) -> void:
	var red := Color("d1342f")
	FurnitureModels._cyl(root, 0.14, 0.16, 0.05, Vector3(0, 0.025, 0), red, ghost)
	FurnitureModels._cyl(root, 0.035, 0.035, 0.5, Vector3(0, 0.3, 0), CHROME, ghost)
	FurnitureModels._box(root, Vector3(0.24, 0.2, 0.22), Vector3(0, 0.62, 0), red, ghost)
	FurnitureModels._cyl(root, 0.03, 0.03, 0.02, Vector3(0, 0.62, 0.12), CHROME, ghost).rotation.x = PI / 2.0
	FurnitureModels._sphere(root, 0.17, Vector3(0, 0.88, 0), Color(0.9, 0.95, 1.0, 0.45), true)
	for i in 14:
		var p := Vector3(cos(i * 2.4) * 0.09, 0.8 + float(i % 4) * 0.035, sin(i * 2.4) * 0.09)
		FurnitureModels._sphere(root, 0.03, p, FurnitureModels.FLOWERS[i % FurnitureModels.FLOWERS.size()], ghost)
	FurnitureModels._cyl(root, 0.04, 0.04, 0.04, Vector3(0, 1.06, 0), red, ghost)


static func _screen(root: Node3D, ghost: bool) -> void:
	var cloth := FurnitureModels._c("tela", Color("f4efe6"))
	var frame := FurnitureModels._c("madera", Color("1d1d22"))
	for k in 3:
		var x := 0.5 + (k - 1) * 0.6
		var panel := Node3D.new()
		panel.position = Vector3(x, 0, (k % 2) * 0.12 - 0.06)
		panel.rotation.y = 0.25 if k % 2 == 0 else -0.25
		root.add_child(panel)
		FurnitureModels._box(panel, Vector3(0.58, 1.3, 0.03), Vector3(0, 0.75, 0), cloth, ghost)
		for y in [0.1, 1.4]:
			FurnitureModels._box(panel, Vector3(0.6, 0.04, 0.05), Vector3(0, y, 0), frame, ghost)
		for xx in [-0.29, 0.29]:
			FurnitureModels._box(panel, Vector3(0.04, 1.4, 0.05), Vector3(xx, 0.72, 0), frame, ghost)
		for g in 3:
			FurnitureModels._box(panel, Vector3(0.56, 0.012, 0.04), Vector3(0, 0.45 + g * 0.3, 0), frame, ghost)
		FurnitureModels._box(panel, Vector3(0.012, 1.3, 0.04), Vector3(0, 0.75, 0), frame, ghost)


static func _dessert_cart(root: Node3D, ghost: bool) -> void:
	var wood := Color("b07a4a")
	for y in [0.2, 0.55]:
		FurnitureModels._box(root, Vector3(0.7, 0.03, 0.42), Vector3(0, y, 0), wood, ghost)
	for corner in [Vector3(-0.33, 0, -0.19), Vector3(0.33, 0, -0.19), Vector3(-0.33, 0, 0.19), Vector3(0.33, 0, 0.19)]:
		FurnitureModels._cyl(root, 0.012, 0.012, 0.62, corner + Vector3(0, 0.33, 0), FurnitureModels.BRASS, ghost)
		FurnitureModels._cyl(root, 0.04, 0.04, 0.03, corner + Vector3(0, 0.04, 0), Color("2f3236"), ghost).rotation.x = PI / 2.0
	FurnitureModels._cyl(root, 0.012, 0.012, 0.3, Vector3(0.37, 0.75, 0), FurnitureModels.BRASS, ghost).rotation.x = PI / 2.0
	var cakes := [[Color("f2d0d9"), Color("fff7ee")], [Color("6b3e26"), Color("d9a441")], [Color("f4f1de"), Color("e07a5f")]]
	for i in 3:
		var at := Vector3(-0.22 + i * 0.22, 0.57, 0)
		FurnitureModels._cyl(root, 0.09, 0.09, 0.07, at + Vector3(0, 0.035, 0), cakes[i][0], ghost)
		FurnitureModels._cyl(root, 0.092, 0.092, 0.025, at + Vector3(0, 0.08, 0), cakes[i][1], ghost)
		FurnitureModels._sphere(root, 0.02, at + Vector3(0, 0.1, 0), Color("c1121f"), ghost)
	FurnitureModels._sphere(root, 0.14, Vector3(0, 0.57, 0), Color(0.9, 0.95, 1.0, 0.3), true).scale = Vector3(2.3, 1.1, 1.2)
	for i in 2:
		FurnitureModels._cyl(root, 0.1, 0.1, 0.06, Vector3(-0.15 + i * 0.3, 0.25, 0), Color("fafafa"), ghost)


static func _sculpture(root: Node3D, ghost: bool) -> void:
	var metal := FurnitureModels._c("metal", Color("8c6239"))
	FurnitureModels._box(root, Vector3(0.38, 0.6, 0.38), Vector3(0, 0.3, 0), Color("f3f1ec"), ghost)
	FurnitureModels._box(root, Vector3(0.42, 0.04, 0.42), Vector3(0, 0.62, 0), Color("e2ded6"), ghost)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.12
	ring.outer_radius = 0.2
	var m := FurnitureModels._add(root, ring, Vector3(0, 0.98, 0), metal, ghost)
	m.rotation = Vector3(PI / 2.0, 0.3, 0)
	FurnitureModels._sphere(root, 0.08, Vector3(0, 0.7, 0), metal, ghost)
	FurnitureModels._sphere(root, 0.06, Vector3(0.05, 1.2, 0.02), metal.lightened(0.1), ghost)
	for mi in root.get_children():
		if mi is MeshInstance3D and mi.get_meta("color", Color.WHITE) == metal:
			FurnitureModels._set_finish(mi, "laton", ghost)


static func _jukebox(root: Node3D, ghost: bool) -> void:
	var wood := Color("8a3b2a")
	FurnitureModels._box(root, Vector3(0.66, 0.9, 0.46), Vector3(0, 0.45, -0.05), wood, ghost)
	var top := FurnitureModels._cyl(root, 0.33, 0.33, 0.46, Vector3(0, 0.9, -0.05), wood, ghost)
	top.rotation.x = PI / 2.0
	# Arco de luz de colores y cristal con los discos.
	var colors := [Color("ff5a5f"), Color("ffd166"), Color("06d6a0"), Color("4cc9f0")]
	for i in 9:
		var a := PI * i / 8.0
		var bulb := FurnitureModels._box(root, Vector3(0.07, 0.07, 0.05), Vector3(cos(a) * 0.3, 0.9 + sin(a) * 0.3, 0.19), colors[i % colors.size()], ghost)
		if not ghost:
			FurnitureModels._emissive(bulb, colors[i % colors.size()], 1.4)
	FurnitureModels._box(root, Vector3(0.44, 0.3, 0.02), Vector3(0, 0.78, 0.19), Color(0.8, 0.9, 1.0, 0.5), true)
	for i in 4:
		FurnitureModels._cyl(root, 0.09, 0.09, 0.01, Vector3(-0.15 + i * 0.1, 0.78, 0.17), Color("1d1d22"), ghost).rotation.x = PI / 2.0
	for k in 6:
		FurnitureModels._box(root, Vector3(0.5, 0.012, 0.02), Vector3(0, 0.2 + k * 0.06, 0.19), CHROME, ghost)
	if not ghost:
		FurnitureModels._light(root, Vector3(0, 0.9, 0.5), 2.0, 0.5)


static func _fireplace(root: Node3D, ghost: bool) -> void:
	var stone := FurnitureModels._c("piedra", Color("9a958c"))
	var c := Vector3(0.5, 0, -0.25)
	FurnitureModels._box(root, Vector3(1.7, 1.1, 0.45), c + Vector3(0, 0.55, 0), stone, ghost)
	FurnitureModels._box(root, Vector3(1.86, 0.08, 0.55), c + Vector3(0, 1.14, 0.03), stone.darkened(0.15), ghost)
	FurnitureModels._box(root, Vector3(0.9, 0.6, 0.1), c + Vector3(0, 0.38, 0.2), Color("1b1715"), ghost)
	for i in 3:
		var wood_log := FurnitureModels._cyl(root, 0.05, 0.05, 0.6, c + Vector3(0, 0.15 + (i % 2) * 0.07, 0.22 - i * 0.04), Color("5a3b23"), ghost)
		wood_log.rotation = Vector3(0, 0.2 * (i - 1), PI / 2.0)
	for i in 4:
		var flame := FurnitureModels._cyl(root, 0.0, 0.08 - i * 0.012, 0.3 - i * 0.04, c + Vector3(-0.18 + i * 0.12, 0.35, 0.22), Color("ff7a3a") if i % 2 == 0 else Color("ffd166"), ghost)
		if not ghost:
			FurnitureModels._emissive(flame, flame.get_meta("color", Color.WHITE), 2.0)
	# Cosas en la repisa.
	FurnitureModels._cyl(root, 0.05, 0.05, 0.16, c + Vector3(-0.6, 1.26, 0.05), FurnitureModels.BRASS, ghost)
	FurnitureModels._cyl(root, 0.05, 0.05, 0.16, c + Vector3(0.6, 1.26, 0.05), FurnitureModels.BRASS, ghost)
	FurnitureModels._box(root, Vector3(0.4, 0.3, 0.04), c + Vector3(0, 1.33, -0.1), Color("d1c7b3"), ghost)
	if not ghost:
		var fire := OmniLight3D.new()
		fire.light_color = Color("ff9a4a")
		fire.omni_range = 3.5
		fire.light_energy = 1.4
		fire.position = c + Vector3(0, 0.4, 0.6)
		fire.set_meta("base", 1.4)
		fire.add_to_group("luz_ambiente")
		root.add_child(fire)


static func _piano(root: Node3D, ghost: bool) -> void:
	# Piano vertical lacado: caja, tapa, atril, teclado con teclas negras, patas y banqueta.
	var black := Color("1d1d22")
	var c := Vector3(0.5, 0, -0.2)
	var lacquer := func(m: MeshInstance3D) -> void:
		FurnitureModels._set_finish(m, "lacado", ghost)
	lacquer.call(FurnitureModels._rbox(root, Vector3(1.5, 1.05, 0.46), c + Vector3(0, 0.6, -0.02), black, ghost, 0.025))
	lacquer.call(FurnitureModels._rbox(root, Vector3(1.56, 0.05, 0.5), c + Vector3(0, 1.145, -0.02), black, ghost, 0.015))
	lacquer.call(FurnitureModels._rbox(root, Vector3(1.42, 0.06, 0.32), c + Vector3(0, 0.6, 0.36), black, ghost, 0.015))
	FurnitureModels._box(root, Vector3(1.3, 0.03, 0.16), c + Vector3(0, 0.645, 0.4), Color("f7f5ef"), ghost)
	for k in 18:
		if k % 7 == 2 or k % 7 == 6:
			continue
		FurnitureModels._box(root, Vector3(0.035, 0.03, 0.09), c + Vector3(-0.6 + k * 0.07, 0.67, 0.37), black, ghost)
	lacquer.call(FurnitureModels._rbox(root, Vector3(1.32, 0.12, 0.03), c + Vector3(0, 0.74, 0.24), black, ghost, 0.01))
	FurnitureModels._box(root, Vector3(0.5, 0.008, 0.008), c + Vector3(0, 0.95, 0.215), FurnitureModels.BRASS, ghost)
	for x in [-0.66, 0.66]:
		lacquer.call(FurnitureModels._rbox(root, Vector3(0.07, 0.6, 0.36), c + Vector3(x, 0.3, 0.37), black, ghost, 0.015))
		FurnitureModels._rbox(root, Vector3(0.08, 0.05, 0.12), c + Vector3(x, 0.025, 0.49), black, ghost, 0.012)
	# Pedales.
	for k in 3:
		FurnitureModels._box(root, Vector3(0.03, 0.015, 0.08), c + Vector3(-0.06 + k * 0.06, 0.06, 0.25), FurnitureModels.BRASS, ghost)
	# Partitura, candelabro y banqueta acolchada.
	var sheet := FurnitureModels._box(root, Vector3(0.36, 0.22, 0.01), c + Vector3(-0.1, 0.9, 0.235), Color("f4efe6"), ghost)
	sheet.rotation.x = -0.15
	FurnitureModels._cyl(root, 0.04, 0.06, 0.04, c + Vector3(0.55, 1.19, 0), FurnitureModels.BRASS, ghost)
	FurnitureModels._glow(FurnitureModels._cyl(root, 0.015, 0.015, 0.1, c + Vector3(0.55, 1.26, 0), Color("fff4dc"), ghost), ghost)
	lacquer.call(FurnitureModels._rbox(root, Vector3(0.7, 0.05, 0.3), c + Vector3(0, 0.3, 0.85), black, ghost, 0.012))
	FurnitureModels._rbox(root, Vector3(0.66, 0.05, 0.27), c + Vector3(0, 0.345, 0.85), Color("7a2e3a"), ghost, 0.02)
	for x in [-0.3, 0.3]:
		for z in [-0.11, 0.11]:
			FurnitureModels._cyl(root, 0.02, 0.015, 0.28, c + Vector3(x, 0.14, 0.85 + z), black, ghost)


# --- Servicio ------------------------------------------------------------------------------

static func _bench(root: Node3D, ghost: bool) -> void:
	# Banco de espera de listones con patas de hierro.
	var wood := Color("b07a4a")
	var iron := FurnitureModels.IRON
	var c := Vector3(0.5, 0, -0.1)
	for k in 3:
		FurnitureModels._rbox(root, Vector3(1.8, 0.03, 0.12), c + Vector3(0, 0.18, 0.14 - k * 0.135), wood.lightened(0.04 * (k % 2)), ghost, 0.008)
	for k in 3:
		var slat := FurnitureModels._rbox(root, Vector3(1.8, 0.08, 0.025), c + Vector3(0, 0.3 + k * 0.11, -0.23), wood, ghost, 0.008)
		slat.rotation.x = -0.12
	for x in [-0.78, 0.0, 0.78]:
		FurnitureModels._box(root, Vector3(0.035, 0.16, 0.035), c + Vector3(x, 0.08, 0.15), iron, ghost)
		FurnitureModels._box(root, Vector3(0.035, 0.52, 0.035), c + Vector3(x, 0.26, -0.22), iron, ghost).rotation.x = -0.12
		FurnitureModels._box(root, Vector3(0.035, 0.03, 0.42), c + Vector3(x, 0.155, -0.03), iron, ghost)
		if x != 0.0:
			# Reposabrazos.
			FurnitureModels._rbox(root, Vector3(0.06, 0.03, 0.4), c + Vector3(x * 1.1, 0.34, -0.03), wood.darkened(0.2), ghost, 0.01)
			FurnitureModels._box(root, Vector3(0.025, 0.15, 0.025), c + Vector3(x * 1.1, 0.26, 0.14), iron, ghost)


static func _waiter_station(root: Node3D, ghost: bool) -> void:
	var wood := Color("6e4628")
	var z := -0.2
	FurnitureModels._box(root, Vector3(0.86, 0.06, 0.48), Vector3(0, 0.03, z), wood.darkened(0.4), ghost)
	FurnitureModels._rbox(root, Vector3(0.9, 0.68, 0.5), Vector3(0, 0.4, z), wood, ghost, 0.015)
	FurnitureModels._rbox(root, Vector3(0.96, 0.04, 0.56), Vector3(0, 0.76, z), Color("c9955e"), ghost, 0.012)
	# Tres cajones con tirador de latón.
	for k in 3:
		var y := 0.18 + k * 0.2
		FurnitureModels._rbox(root, Vector3(0.82, 0.17, 0.02), Vector3(0, y, z + 0.255), wood.lightened(0.08), ghost, 0.008)
		FurnitureModels._box(root, Vector3(0.16, 0.022, 0.02), Vector3(0, y + 0.03, z + 0.27), FurnitureModels.BRASS, ghost)
	# Cubiertos en vasos, servilletas dobladas, jarra de agua y una pila de platos.
	for k in 3:
		var at := Vector3(-0.32 + k * 0.09, 0.78, -0.3)
		FurnitureModels._cyl(root, 0.035, 0.03, 0.09, at + Vector3(0, 0.045, 0), Color("dfe3e6"), ghost)
		for j in 3:
			FurnitureModels._box(root, Vector3(0.01, 0.1, 0.01), at + Vector3(-0.01 + j * 0.01, 0.12, 0), Color("b0bec5"), ghost)
	for k in 3:
		FurnitureModels._rbox(root, Vector3(0.16, 0.025, 0.16), Vector3(0.0, 0.793 + k * 0.026, -0.12), Color("f7f5ef") if k % 2 == 0 else Color("e8dcc4"), ghost, 0.008)
	FurnitureModels._cyl(root, 0.06, 0.07, 0.2, Vector3(0.3, 0.88, -0.28), Color(0.85, 0.93, 1.0, 0.6), ghost)
	FurnitureModels._cyl(root, 0.05, 0.06, 0.1, Vector3(0.3, 0.83, -0.28), Color(0.5, 0.7, 0.9, 0.5), ghost)
	for k in 4:
		FurnitureModels._cyl(root, 0.11, 0.1, 0.014, Vector3(0.24, 0.787 + k * 0.016, -0.08), Color("fafafa"), ghost)


static func _sideboard(root: Node3D, ghost: bool) -> void:
	var wood := FurnitureModels._c("madera", Color("6e4628"))
	var c := Vector3(0.5, 0, -0.22)
	FurnitureModels._rbox(root, Vector3(1.8, 0.62, 0.46), c + Vector3(0, 0.42, 0), wood, ghost, 0.015)
	FurnitureModels._rbox(root, Vector3(1.88, 0.045, 0.52), c + Vector3(0, 0.755, 0.01), wood.darkened(0.2), ghost, 0.014)
	FurnitureModels._box(root, Vector3(1.74, 0.03, 0.4), c + Vector3(0, 0.12, 0.02), wood.darkened(0.3), ghost)
	for k in 4:
		var x := -0.66 + k * 0.44
		FurnitureModels._rbox(root, Vector3(0.41, 0.5, 0.025), c + Vector3(x, 0.43, 0.235), wood.lightened(0.08), ghost, 0.01)
		FurnitureModels._rbox(root, Vector3(0.31, 0.38, 0.015), c + Vector3(x, 0.43, 0.25), wood.lightened(0.03), ghost, 0.006)
		FurnitureModels._sphere(root, 0.02, c + Vector3(x + (0.16 if k % 2 == 0 else -0.16), 0.45, 0.26), FurnitureModels.BRASS, ghost)
	for x in [-0.82, 0.82]:
		for z in [-0.17, 0.17]:
			FurnitureModels._rod(root, c + Vector3(x, 0.11, z), c + Vector3(x * 1.03, 0.0, z * 1.15), 0.02, wood.darkened(0.3), ghost)
	# Encima: platos apilados, cesto de pan, jarras y un jarrón con flores.
	for k in 5:
		FurnitureModels._cyl(root, 0.12, 0.11, 0.012, c + Vector3(-0.6, 0.784 + k * 0.014, 0), Color("fafafa"), ghost)
	FurnitureModels._cyl(root, 0.12, 0.09, 0.08, c + Vector3(-0.22, 0.82, 0), Color("c2a377"), ghost)
	for k in 3:
		FurnitureModels._sphere(root, 0.04, c + Vector3(-0.25 + k * 0.03, 0.87, 0.02), Color("d9a45a"), ghost)
	for k in 2:
		FurnitureModels._cyl(root, 0.05, 0.06, 0.18, c + Vector3(0.18 + k * 0.15, 0.87, 0), Color(0.85, 0.93, 1.0, 0.6), ghost)
	FurnitureModels._cyl(root, 0.06, 0.08, 0.2, c + Vector3(0.66, 0.88, -0.04), Color("2e5e74"), ghost)
	FurnitureModels._flower_bed(root, c + Vector3(0.66, 1.02, -0.04), 0.08, 5, ghost)
	FurnitureModels._bush(root, c + Vector3(0.66, 0.99, -0.04), 0.07, 4, ghost)


static func _wingchair(root: Node3D, ghost: bool) -> void:
	# Sillón de orejas capitoné, con patas torneadas y un cojín.
	var fabric := FurnitureModels._c("tela", Color("2f6b5e"))
	for corner in [Vector3(-0.27, 0, -0.24), Vector3(0.27, 0, -0.24), Vector3(-0.27, 0, 0.24), Vector3(0.27, 0, 0.24)]:
		FurnitureModels._cyl(root, 0.03, 0.018, 0.1, corner + Vector3(0, 0.05, 0), FurnitureModels.DARK_WOOD, ghost)
	FurnitureModels._rbox(root, Vector3(0.66, 0.18, 0.62), Vector3(0, 0.19, 0), fabric.darkened(0.1), ghost, 0.04)
	FurnitureModels._rbox(root, Vector3(0.48, 0.1, 0.52), Vector3(0, 0.32, 0.04), fabric, ghost, 0.045)
	var back := FurnitureModels._rbox(root, Vector3(0.58, 0.62, 0.16), Vector3(0, 0.56, -0.25), fabric, ghost, 0.06)
	back.rotation.x = -0.1
	for k in 4:
		FurnitureModels._sphere(root, 0.014, Vector3(-0.12 + (k % 2) * 0.24, 0.5 + (k / 2) * 0.16, -0.155 - (k / 2) * 0.016), fabric.darkened(0.3), ghost)
	for x in [-0.3, 0.3]:
		FurnitureModels._rbox(root, Vector3(0.12, 0.2, 0.6), Vector3(x, 0.36, 0), fabric.darkened(0.05), ghost, 0.04)
		var roll := FurnitureModels._cyl(root, 0.075, 0.075, 0.6, Vector3(x * 1.02, 0.47, 0.0), fabric.darkened(0.05), ghost)
		roll.rotation.x = PI / 2.0
		var wing := FurnitureModels._rbox(root, Vector3(0.1, 0.36, 0.24), Vector3(x * 0.97, 0.68, -0.18), fabric, ghost, 0.04)
		wing.rotation.y = 0.3 if x > 0 else -0.3
	var pillow := FurnitureModels._rbox(root, Vector3(0.28, 0.24, 0.09), Vector3(0.06, 0.48, -0.12), FurnitureModels.CLOTH, ghost, 0.04)
	pillow.rotation = Vector3(-0.3, 0.2, 0.1)
