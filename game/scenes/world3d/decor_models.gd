class_name DecorModels
extends RefCounted
## Modelos de las plantas, luces, decoración y muebles de servicio del catálogo ampliado,
## con las piezas y colores por variante de FurnitureModels y las curvas de Shapes. Sin girar, el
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
		"sombrilla":
			_parasol(root, ghost)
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
			_bin(root, ghost)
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
		var at := Vector3(-0.24 + i * 0.24, 0, 0.06 - (i % 2) * 0.16)
		FurnitureModels._pot(root, at, 0.1, 0.14, TERRACOTTA.lightened(0.06 * i), ghost)
		if i == 0:
			# Un cactus de bola, con sus gajos.
			for k in 6:
				var a := k * TAU / 6.0
				var lobe := FurnitureModels._sphere(root, 0.055, at + Vector3(cos(a) * 0.035, 0.2, sin(a) * 0.035), CACTUS.lightened(0.05 * (k % 2)), ghost)
				lobe.scale = Vector3(1.0, 1.25, 1.0)
			FurnitureModels._sphere(root, 0.03, at + Vector3(0, 0.275, 0), FurnitureModels.FLOWERS[1], ghost)
			continue
		var h := 0.2 + i * 0.08
		Shapes.lathe(root, [[0.04, 0.0], [0.052, h * 0.3], [0.052, h * 0.75], [0.035, h * 0.95], [0.0, h]], at + Vector3(0, 0.13, 0), CACTUS, ghost)
		for arm in i:
			var dir := -1.0 if arm == 0 else 1.0
			var y := 0.13 + h * (0.35 + 0.15 * arm)
			Shapes.tube(root, [at + Vector3(dir * 0.03, y, 0), at + Vector3(dir * 0.085, y + 0.01, 0), at + Vector3(dir * 0.1, y + 0.05, 0), at + Vector3(dir * 0.1, y + 0.13, 0)], 0.026, CACTUS.lightened(0.08), ghost)
			FurnitureModels._sphere(root, 0.026, at + Vector3(dir * 0.1, y + 0.13, 0), CACTUS.lightened(0.08), ghost)
		FurnitureModels._sphere(root, 0.028, at + Vector3(0, 0.13 + h, 0), FurnitureModels.FLOWERS[0 if i == 2 else 4], ghost)


static func _monstera(root: Node3D, ghost: bool) -> void:
	FurnitureModels._pot(root, Vector3.ZERO, 0.2, 0.34, FurnitureModels._c("maceta", FurnitureModels.CERAMIC), ghost)
	for i in 9:
		var a := i * 2.4
		var h := 0.35 + 0.17 * float(i % 3)
		var reach := 0.24 - 0.05 * float(i % 3)
		var out := Vector3(cos(a), 0, sin(a))
		var tip := out * reach + Vector3(0, 0.34 + h, 0)
		Shapes.tube(root, [out * 0.04 + Vector3(0, 0.32, 0), out * reach * 0.45 + Vector3(0, 0.34 + h * 0.65, 0), tip], 0.011, FurnitureModels.LEAF_DARK, ghost)
		# Hoja grande con hendiduras: lóbulos en abanico desde el tallo.
		var green: Color = [FurnitureModels.LEAF, FurnitureModels.LEAF_DARK, FurnitureModels.LEAF_LIGHT][i % 3]
		for k in 5:
			var t := (k - 2) / 2.0
			Shapes.leaf(root, 0.2 - 0.05 * absf(t), 0.1, 0.03, 0.1, -a + t * 1.25, tip - out * 0.03, green, ghost)


static func _bamboo(root: Node3D, ghost: bool) -> void:
	Shapes.pad(root, Vector3(0.8, 0.3, 0.44), 0.18, 0.03, Vector3(0, 0.15, 0), Color("8e979f"), ghost)
	Shapes.pad(root, Vector3(0.7, 0.02, 0.34), 0.14, 0.004, Vector3(0, 0.297, 0), Color("5b3d26"), ghost)
	for i in 5:
		FurnitureModels._sphere(root, 0.035, Vector3(-0.24 + i * 0.12, 0.31, 0.12 - (i % 2) * 0.03), Color("c9c4ba"), ghost).scale.y = 0.6
	for i in 7:
		var x := -0.26 + i * 0.087
		var z := -0.08 + float((i * 5) % 3) * 0.07
		var h := 0.85 + float((i * 7) % 5) * 0.1
		var lean := -0.03 + 0.02 * float(i % 4)
		var foot := Vector3(x, 0.3, z)
		var top := foot + Vector3(lean, h, 0)
		FurnitureModels._rod(root, foot, top, 0.019, Color("9bb35a"), ghost)
		for node in 4:
			FurnitureModels._cyl(root, 0.024, 0.024, 0.015, foot.lerp(top, 0.15 + node * 0.24), Color("7a8f45"), ghost)
		for k in 5:
			var green := FurnitureModels.LEAF_LIGHT if k % 2 == 0 else FurnitureModels.LEAF
			Shapes.leaf(root, 0.19, 0.045, 0.06, 0.13, i * 0.9 + k * 2.4, foot.lerp(top, 1.0 - k * 0.11), green, ghost)


static func _olive(root: Node3D, ghost: bool) -> void:
	# Tinaja de barro y tronco retorcido con tres ramas.
	Shapes.lathe(root, [[0.16, 0.0], [0.24, 0.08], [0.29, 0.22], [0.26, 0.35], [0.22, 0.39], [0.25, 0.42], [0.25, 0.44], [0.21, 0.44], [0.2, 0.41]], Vector3.ZERO, TERRACOTTA, ghost)
	FurnitureModels._ring(root, 0.285, 0.012, Vector3(0, 0.26, 0), TERRACOTTA.darkened(0.15), ghost)
	FurnitureModels._cyl(root, 0.205, 0.205, 0.01, Vector3(0, 0.42, 0), Color("5b3d26"), ghost)
	var trunk := Color("6b5a45")
	Shapes.tube(root, [Vector3(0.03, 0.4, 0), Vector3(-0.05, 0.6, 0.03), Vector3(0.04, 0.8, 0.0), Vector3(-0.03, 1.0, 0.02), Vector3(0, 1.25, 0)], 0.045, trunk, ghost)
	Shapes.tube(root, [Vector3(0.0, 0.42, 0.03), Vector3(0.05, 0.62, 0.0), Vector3(-0.02, 0.82, 0.03)], 0.035, trunk.darkened(0.1), ghost)
	Shapes.tube(root, [Vector3(0.03, 0.82, 0), Vector3(0.14, 0.98, 0.02), Vector3(0.21, 1.18, 0.04)], 0.024, trunk, ghost)
	Shapes.tube(root, [Vector3(-0.02, 0.95, 0), Vector3(-0.13, 1.06, 0.04), Vector3(-0.2, 1.22, 0.06)], 0.022, trunk, ghost)
	var spots := [Vector3(0, 1.36, 0), Vector3(0.23, 1.24, 0.05), Vector3(-0.21, 1.27, 0.08), Vector3(0.04, 1.45, -0.13),
			Vector3(-0.08, 1.22, -0.19), Vector3(0.14, 1.36, 0.17), Vector3(-0.15, 1.42, -0.04)]
	for i in spots.size():
		FurnitureModels._sphere(root, 0.18 - 0.02 * (i % 3), spots[i], OLIVE_LEAF.lightened(0.07 * (i % 3)), ghost).scale.y = 0.8
		for k in 4:
			var a := k * TAU / 4.0 + i
			Shapes.leaf(root, 0.1, 0.03, 0.04, 0.06, -a, spots[i] + Vector3(cos(a) * 0.13, 0.05 - 0.05 * (k % 3), sin(a) * 0.13), OLIVE_LEAF.lightened(0.2), ghost)
	for i in 6:
		FurnitureModels._sphere(root, 0.024, spots[i] + Vector3(0.1, -0.09, 0.09), Color("3f3a2a"), ghost)


static func _bonsai(root: Node3D, ghost: bool) -> void:
	# Peana de patas curvas, bandeja esmaltada y árbol en pisos.
	var stand := Color("4a3324")
	Shapes.pad(root, Vector3(0.44, 0.04, 0.44), 0.12, 0.016, Vector3(0, 0.5, 0), stand, ghost)
	for corner in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
		Shapes.tube(root, [corner * 0.15 + Vector3(0, 0.49, 0), corner * 0.185 + Vector3(0, 0.36, 0), corner * 0.13 + Vector3(0, 0.12, 0), corner * 0.17 + Vector3(0, 0.014, 0)], 0.02, stand, ghost)
	Shapes.pad(root, Vector3(0.3, 0.02, 0.3), 0.08, 0.008, Vector3(0, 0.14, 0), stand, ghost)
	Shapes.pad(root, Vector3(0.38, 0.07, 0.26), 0.1, 0.02, Vector3(0, 0.555, 0), Color("2e5e74"), ghost)
	Shapes.pad(root, Vector3(0.34, 0.015, 0.22), 0.09, 0.006, Vector3(0, 0.592, 0), Color("6f8f4a"), ghost, 0.015)
	FurnitureModels._sphere(root, 0.035, Vector3(0.1, 0.61, 0.04), Color("8e8a80"), ghost)
	var bark := Color("5a4632")
	Shapes.tube(root, [Vector3(-0.06, 0.59, 0), Vector3(0.02, 0.67, 0.01), Vector3(-0.03, 0.76, 0), Vector3(0.04, 0.86, -0.01), Vector3(0.0, 0.95, -0.02)], 0.022, bark, ghost)
	Shapes.tube(root, [Vector3(0.0, 0.7, 0.0), Vector3(0.09, 0.74, 0.02), Vector3(0.15, 0.79, 0.02)], 0.012, bark, ghost)
	Shapes.tube(root, [Vector3(-0.02, 0.77, 0.0), Vector3(-0.1, 0.8, 0.02), Vector3(-0.15, 0.84, 0.03)], 0.012, bark, ghost)
	for cloud in [[Vector3(0.16, 0.82, 0.02), 0.1], [Vector3(-0.15, 0.87, 0.03), 0.1], [Vector3(0.0, 0.98, -0.02), 0.12]]:
		for k in 5:
			var a := k * TAU / 4.0
			var off: Vector3 = Vector3.ZERO if k == 4 else Vector3(cos(a), 0, sin(a)) * cloud[1] * 0.5
			var puff := FurnitureModels._sphere(root, cloud[1] * 0.75, cloud[0] + off + Vector3(0, 0.02 if k == 4 else 0.0, 0), FurnitureModels.LEAF_DARK.lightened(0.08 * (k % 2)), ghost)
			puff.scale.y = 0.6


# --- Luces ---------------------------------------------------------------------------------

## Lámparas que cuelgan del techo: cable y la pieza a ~1,4 de alto.
static func _pendant(root: Node3D, style: String, ghost: bool) -> void:
	match style:
		"globo":
			FurnitureModels._cyl(root, 0.008, 0.008, 1.0, Vector3(0, 2.05, 0), FurnitureModels.IRON, ghost)
			Shapes.lathe(root, [[0.075, 0.0], [0.07, 0.02], [0.035, 0.035], [0.02, 0.09]], Vector3(0, 1.555, 0), FurnitureModels.BRASS, ghost)
			FurnitureModels._glow(FurnitureModels._sphere(root, 0.19, Vector3(0, 1.39, 0), Color("fff6e4"), ghost), ghost)
			if not ghost:
				FurnitureModels._light(root, Vector3(0, 1.3, 0), 3.4, 0.9)
		"mimbre":
			# Campana trenzada: aros y varillas que caen desde el centro.
			var weave := Color("d8b67a")
			FurnitureModels._cyl(root, 0.008, 0.008, 1.0, Vector3(0, 2.1, 0), Color("8a6e4b"), ghost)
			var profile := [[0.05, 1.62], [0.13, 1.59], [0.2, 1.53], [0.25, 1.45], [0.28, 1.36]]
			for k in profile.size():
				FurnitureModels._ring(root, profile[k][0], 0.012 if k == 4 else 0.009, Vector3(0, profile[k][1], 0), weave.darkened(0.08 * (k % 2)), ghost)
			for k in 14:
				var a := k * TAU / 14.0
				Shapes.tube(root, profile.map(func(p): return Vector3(cos(a) * p[0], p[1], sin(a) * p[0])), 0.007, weave, ghost)
			FurnitureModels._glow(FurnitureModels._sphere(root, 0.07, Vector3(0, 1.44, 0), FurnitureModels.WARM_LIGHT, ghost), ghost)
			if not ghost:
				FurnitureModels._light(root, Vector3(0, 1.3, 0), 3.0, 0.9)
		"edison":
			for k in 3:
				var x := -0.2 + k * 0.2
				var z := 0.07 if k == 1 else -0.05
				var drop := 0.25 + float((k * 2) % 3) * 0.12
				FurnitureModels._cyl(root, 0.006, 0.006, 1.0 + drop, Vector3(x, 2.1 - drop / 2.0, z), Color("1d1d22"), ghost)
				Shapes.lathe(root, [[0.03, 0.0], [0.03, 0.04], [0.012, 0.06]], Vector3(x, 1.56 - drop, z), FurnitureModels.BRASS, ghost)
				# Bombilla en forma de pera.
				FurnitureModels._glow(Shapes.lathe(root, [[0.0, 0.0], [0.045, 0.015], [0.068, 0.06], [0.055, 0.11], [0.026, 0.16]], Vector3(x, 1.41 - drop, z), Color("ffb347"), ghost), ghost)
			if not ghost:
				FurnitureModels._light(root, Vector3(0, 1.2, 0), 3.0, 0.8)
		"farol_papel":
			FurnitureModels._cyl(root, 0.006, 0.006, 1.0, Vector3(0, 2.1, 0), FurnitureModels.IRON, ghost)
			var lantern := FurnitureModels._sphere(root, 0.22, Vector3(0, 1.4, 0), Color("fbf3e2"), ghost)
			lantern.scale = Vector3(1.0, 0.95, 1.0)
			FurnitureModels._glow(lantern, ghost)
			for k in 7:
				var a := PI * (k + 1) / 8.0
				FurnitureModels._ring(root, 0.222 * sin(a), 0.004, Vector3(0, 1.4 + 0.209 * cos(a), 0), Color("c9b48c"), ghost)
			FurnitureModels._cyl(root, 0.075, 0.075, 0.025, Vector3(0, 1.605, 0), Color("1d1d22"), ghost)
			FurnitureModels._cyl(root, 0.075, 0.075, 0.025, Vector3(0, 1.195, 0), Color("1d1d22"), ghost)
			# Borla roja.
			Shapes.lathe(root, [[0.022, 0.0], [0.014, 0.08], [0.018, 0.1], [0.0, 0.115]], Vector3(0, 1.06, 0), Color("b5443b"), ghost)
			if not ghost:
				FurnitureModels._light(root, Vector3(0, 1.3, 0), 3.0, 0.8)
		"arana":
			var gold := Color("d4af37")
			var crystal := Color(0.9, 0.95, 1.0, 0.7)
			FurnitureModels._cyl(root, 0.012, 0.012, 0.8, Vector3(0, 2.15, 0), gold, ghost)
			Shapes.lathe(root, [[0.0, 1.24], [0.04, 1.28], [0.025, 1.32], [0.07, 1.37], [0.03, 1.44], [0.05, 1.53], [0.025, 1.6], [0.06, 1.67], [0.02, 1.76]], Vector3.ZERO, gold, ghost)
			for tier in 2:
				var count := 6 - tier * 2
				var reach := 0.4 - tier * 0.17
				var y := 1.4 + tier * 0.19
				for i in count:
					var a := i * TAU / count + tier * 0.4
					var out := Vector3(cos(a), 0, sin(a))
					# Brazo en ese: baja, se abre y sube hasta la vela.
					Shapes.tube(root, [Vector3(0, y, 0), out * reach * 0.45 + Vector3(0, y - 0.07, 0), out * reach * 0.9 + Vector3(0, y - 0.04, 0), out * reach + Vector3(0, y + 0.03, 0)], 0.01, gold, ghost)
					var tip := out * reach + Vector3(0, y + 0.03, 0)
					Shapes.lathe(root, [[0.012, 0.0], [0.04, 0.012], [0.035, 0.018], [0.016, 0.02], [0.016, 0.035]], tip, gold, ghost)
					FurnitureModels._glow(Shapes.lathe(root, [[0.012, 0.0], [0.012, 0.05], [0.017, 0.07], [0.0, 0.11]], tip + Vector3(0, 0.03, 0), Color("fff4dc"), ghost), ghost)
					FurnitureModels._sphere(root, 0.02, tip - Vector3(0, 0.05, 0), crystal, ghost).scale.y = 1.5
			if not ghost:
				FurnitureModels._light(root, Vector3(0, 1.3, 0), 4.2, 1.2)


static func _arc_lamp(root: Node3D, ghost: bool) -> void:
	# El arco cabe entero en su casilla: así no atraviesa la pared de al lado.
	Shapes.lathe(root, [[0.16, 0.0], [0.165, 0.02], [0.155, 0.07], [0.14, 0.08]], Vector3(-0.31, 0, 0), Color("f2f0eb"), ghost)
	var steel := Color("b0b6bc")
	Shapes.tube(root, [Vector3(-0.31, 0.07, 0), Vector3(-0.38, 0.6, 0), Vector3(-0.36, 1.15, 0), Vector3(-0.18, 1.56, 0), Vector3(0.1, 1.64, 0), Vector3(0.27, 1.45, 0)], 0.014, steel, ghost)
	var head := Vector3(0.28, 1.28, 0)
	Shapes.lathe(root, [[0.17, 0.015], [0.2, 0.0], [0.205, 0.008], [0.18, 0.08], [0.11, 0.14], [0.03, 0.165], [0.02, 0.18]], head, Color("2f3236"), ghost)
	FurnitureModels._glow(FurnitureModels._sphere(root, 0.08, head + Vector3(0, 0.02, 0), FurnitureModels.WARM_LIGHT, ghost), ghost)
	if not ghost:
		FurnitureModels._light(root, head - Vector3(0, 0.15, 0), 2.6, 0.8)


# --- Decoración ----------------------------------------------------------------------------

## Cada paño llega desde el mástil hasta el volante festoneado. Los ocho usan la misma
## malla y alternan dos telas para que se distinga la sombrilla también desde arriba.
static func _canopy_panel() -> ArrayMesh:
	var rings := []
	for k in range(-3, 4):
		var t := k / 3.0
		var angle := t * PI / 8.0
		var ray := Vector3(sin(angle), 0, cos(angle))
		var edge := 1.445 + 0.073 * t * t
		var profile := []
		for p in [[0.495, 1.56], [0.32, 1.665], [0.018, 1.76], [0.018, 1.748],
				[0.32, 1.653], [0.483, 1.55], [0.483, edge], [0.495, edge]]:
			profile.append(ray * p[0] + Vector3.UP * p[1])
		rings.append(profile)
	return Shapes.sweep(rings, false, false)


static func _parasol(root: Node3D, ghost: bool) -> void:
	var stripe := FurnitureModels._c("tela", Color("2e5e74"))
	var wood := FurnitureModels.WOOD
	Shapes.lathe(root, [[0.205, 0.0], [0.214, 0.035], [0.2, 0.06], [0.046, 0.075], [0.04, 0.17]], Vector3.ZERO, Color("c4b8a5"), ghost)
	FurnitureModels._cyl(root, 0.023, 0.026, 1.62, Vector3(0, 0.97, 0), wood, ghost)
	FurnitureModels._cyl(root, 0.04, 0.042, 0.09, Vector3(0, 1.4, 0), FurnitureModels.BRASS, ghost)
	var panel := FurnitureModels._mesh("sombrilla", _canopy_panel)
	for k in 8:
		var angle := k * TAU / 8.0
		var color := stripe if k % 2 == 0 else FurnitureModels.CLOTH
		FurnitureModels._add(root, panel, Vector3.ZERO, color, ghost).rotation.y = angle
		var ray := Vector3.BACK.rotated(Vector3.UP, angle + PI / 8.0)
		FurnitureModels._rod(root, Vector3(0, 1.4, 0), Vector3(0, 1.57, 0) + ray * 0.41, 0.009, wood, ghost)
	FurnitureModels._sphere(root, 0.037, Vector3(0, 1.778, 0), FurnitureModels.BRASS, ghost)


static func _barrel(root: Node3D, ghost: bool) -> void:
	var wood := Color("8a5a35")
	Shapes.lathe(root, [[0.23, 0.0], [0.265, 0.12], [0.295, 0.3], [0.295, 0.4], [0.265, 0.58], [0.23, 0.7]], Vector3.ZERO, wood, ghost)
	for step in [[0.06, 0.255], [0.2, 0.287], [0.5, 0.287], [0.64, 0.255]]:
		Shapes.lathe(root, [[step[1], -0.018], [step[1] + 0.008, 0.0], [step[1], 0.018]], Vector3(0, step[0], 0), Color("3d3a36"), ghost)
	for k in 12:
		# Juntas de las duelas.
		var a := k * TAU / 12.0
		var out := Vector3(cos(a), 0, sin(a))
		Shapes.tube(root, [out * 0.232 + Vector3(0, 0.02, 0), out * 0.297 + Vector3(0, 0.35, 0), out * 0.232 + Vector3(0, 0.68, 0)], 0.004, wood.darkened(0.35), ghost)
	Shapes.lathe(root, [[0.35, 0.7], [0.37, 0.712], [0.37, 0.735], [0.35, 0.748]], Vector3.ZERO, Color("b07a4a"), ghost)
	for k in 2:
		var at := Vector3(-0.14 + k * 0.2, 0.748, 0.1 - k * 0.05)
		KitchenModels._glass(root, at, ghost)
		Shapes.lathe(root, [[0.0, 0.066], [0.026, 0.08], [0.034, 0.11]], at, Color("7a2e3a"), ghost)
	Shapes.lathe(root, [[0.036, 0.0], [0.04, 0.02], [0.04, 0.14], [0.015, 0.2], [0.014, 0.27]], Vector3(0.04, 0.748, -0.16), Color("2e5e3a"), ghost)
	Shapes.lathe(root, [[0.041, 0.05], [0.041, 0.11]], Vector3(0.04, 0.748, -0.16), Color("e8dcc4"), ghost)


static func _gumball(root: Node3D, ghost: bool) -> void:
	var red := Color("d1342f")
	Shapes.lathe(root, [[0.18, 0.0], [0.18, 0.02], [0.12, 0.05], [0.045, 0.09], [0.035, 0.14], [0.035, 0.42], [0.06, 0.47], [0.13, 0.5]], Vector3.ZERO, CHROME, ghost)
	Shapes.lathe(root, [[0.13, 0.49], [0.155, 0.52], [0.15, 0.62], [0.11, 0.72], [0.1, 0.74]], Vector3.ZERO, red, ghost)
	# Mando de la moneda y trampilla.
	var dial := Shapes.lathe(root, [[0.045, 0.0], [0.045, 0.015], [0.03, 0.022]], Vector3(0, 0.63, 0.13), CHROME, ghost)
	dial.rotation.x = PI / 2.0
	FurnitureModels._box(root, Vector3(0.06, 0.014, 0.02), Vector3(0, 0.63, 0.16), CHROME, ghost)
	Shapes.panel(root, Vector3(0.07, 0.05, 0.02), 0.02, 0.006, Vector3(0, 0.545, 0.152), CHROME, ghost)
	FurnitureModels._sphere(root, 0.18, Vector3(0, 0.88, 0), Color(0.9, 0.95, 1.0, 0.4), true)
	for i in 22:
		var y := 0.77 + float(i / 6) * 0.05
		var r: float = [0.09, 0.12, 0.13, 0.08][i / 6]
		var p := Vector3(cos(i * 2.4) * r, y, sin(i * 2.4) * r)
		FurnitureModels._sphere(root, 0.032, p, FurnitureModels.FLOWERS[i % FurnitureModels.FLOWERS.size()], ghost)
	Shapes.lathe(root, [[0.09, 0.0], [0.09, 0.02], [0.05, 0.05], [0.015, 0.06], [0.022, 0.085], [0.0, 0.1]], Vector3(0, 1.035, 0), red, ghost)


static func _screen(root: Node3D, ghost: bool) -> void:
	# Biombo de tres hojas en zigzag, con el marco curvado por arriba.
	var cloth := FurnitureModels._c("tela", Color("f4efe6"))
	var frame := FurnitureModels._c("madera", Color("1d1d22"))
	for k in 3:
		var panel := Node3D.new()
		panel.position = Vector3(0.5 + (k - 1) * 0.59, 0, 0)
		panel.rotation.y = 0.32 if k % 2 == 0 else -0.32
		root.add_child(panel)
		var arch := [Vector3(-0.29, 0.0, 0), Vector3(-0.29, 0.7, 0), Vector3(-0.29, 1.25, 0), Vector3(-0.2, 1.4, 0), Vector3(0, 1.46, 0), Vector3(0.2, 1.4, 0), Vector3(0.29, 1.25, 0), Vector3(0.29, 0.7, 0), Vector3(0.29, 0.0, 0)]
		Shapes.tube(panel, arch, 0.022, frame, ghost)
		FurnitureModels._box(panel, Vector3(0.56, 1.13, 0.014), Vector3(0, 0.685, 0), cloth, ghost)
		var top := FurnitureModels._cyl(panel, 0.28, 0.28, 0.014, Vector3(0, 1.25, 0), cloth, ghost)
		top.rotation.x = PI / 2.0
		top.scale = Vector3(1.0, 1.0, 0.72)
		for y in [0.12, 0.5, 0.88, 1.25]:
			FurnitureModels._rod(panel, Vector3(-0.29, y, 0), Vector3(0.29, y, 0), 0.016 if y < 0.2 else 0.009, frame, ghost)
		for x in [-0.1, 0.1]:
			FurnitureModels._rod(panel, Vector3(x, 0.12, 0), Vector3(x, 1.42, 0), 0.008, frame, ghost)


static func _dessert_cart(root: Node3D, ghost: bool) -> void:
	var wood := Color("b07a4a")
	for y in [0.22, 0.56]:
		Shapes.pad(root, Vector3(0.74, 0.03, 0.46), 0.18, 0.012, Vector3(0, y, 0), wood, ghost)
	# Dos bastidores de tubo de latón en arco, que hacen de asa.
	for x in [-0.34, 0.34]:
		Shapes.tube(root, [Vector3(x * 0.95, 0.07, -0.15), Vector3(x, 0.4, -0.16), Vector3(x * 1.02, 0.66, -0.15), Vector3(x * 1.12, 0.74, -0.08), Vector3(x * 1.14, 0.75, 0.0), Vector3(x * 1.12, 0.74, 0.08), Vector3(x * 1.02, 0.66, 0.15), Vector3(x, 0.4, 0.16), Vector3(x * 0.95, 0.07, 0.15)], 0.013, FurnitureModels.BRASS, ghost)
		for z in [-0.15, 0.15]:
			var wheel := FurnitureModels._ring(root, 0.05, 0.014, Vector3(x * 0.95, 0.064, z), Color("2f3236"), ghost)
			wheel.rotation.x = PI / 2.0
			FurnitureModels._sphere(root, 0.02, Vector3(x * 0.95, 0.064, z), FurnitureModels.BRASS, ghost)
	var cakes := [[Color("f2d0d9"), Color("fff7ee")], [Color("6b3e26"), Color("d9a441")], [Color("f4f1de"), Color("e07a5f")]]
	for i in 3:
		var at := Vector3(-0.23 + i * 0.23, 0.576, 0.02 - (i % 2) * 0.04)
		Shapes.lathe(root, [[0.05, 0.0], [0.02, 0.012], [0.02, 0.035], [0.105, 0.045], [0.105, 0.05]], at, Color("fafafa"), ghost)
		Shapes.lathe(root, [[0.085, 0.05], [0.088, 0.105], [0.08, 0.12]], at, cakes[i][0], ghost)
		Shapes.lathe(root, [[0.09, 0.098], [0.094, 0.112], [0.08, 0.128], [0.0, 0.13]], at, cakes[i][1], ghost)
		for k in 5:
			var a := k * TAU / 5.0
			FurnitureModels._sphere(root, 0.016, at + Vector3(cos(a) * 0.058, 0.135, sin(a) * 0.058), Color("c1121f"), ghost)
	# Campana de cristal sobre la del centro.
	Shapes.lathe(root, [[0.118, 0.045], [0.118, 0.13], [0.09, 0.19], [0.03, 0.215], [0.0, 0.216]], Vector3(0, 0.576, -0.02), Color(0.9, 0.95, 1.0, 0.3), true)
	FurnitureModels._sphere(root, 0.018, Vector3(0, 0.805, -0.02), FurnitureModels.BRASS, ghost)
	for i in 2:
		for k in 4:
			FurnitureModels._cyl(root, 0.1, 0.09, 0.012, Vector3(-0.16 + i * 0.32, 0.245 + k * 0.015, 0), Color("fafafa"), ghost)


static func _sculpture(root: Node3D, ghost: bool) -> void:
	# Pedestal de columna y una figura abstracta: una cinta que se enrosca con dos esferas.
	var metal := FurnitureModels._c("metal", Color("8c6239"))
	Shapes.lathe(root, [[0.24, 0.0], [0.24, 0.05], [0.2, 0.08], [0.17, 0.12], [0.16, 0.48], [0.19, 0.54], [0.235, 0.57], [0.235, 0.62]], Vector3.ZERO, Color("f3f1ec"), ghost)
	var pieces := []
	pieces.append(Shapes.lathe(root, [[0.1, 0.62], [0.09, 0.645], [0.035, 0.665]], Vector3.ZERO, metal, ghost))
	var knot := []
	for k in 15:
		var t := k / 14.0
		var a := t * TAU * 1.35 - 0.6
		var r := 0.05 + 0.17 * sin(PI * t)
		knot.append(Vector3(cos(a) * r, 0.65 + t * 0.62, sin(a) * r))
	pieces.append(Shapes.tube(root, knot, 0.034, metal, ghost))
	pieces.append(FurnitureModels._sphere(root, 0.085, Vector3(0, 0.98, 0), metal, ghost))
	pieces.append(FurnitureModels._sphere(root, 0.05, knot[-1] + Vector3(0, 0.03, 0), metal, ghost))
	for m in pieces:
		FurnitureModels._set_finish(m, "laton", ghost)


static func _jukebox(root: Node3D, ghost: bool) -> void:
	# Mueble en arco con tubos de luz que lo rodean, ventana de los discos y rejilla cromada.
	var lights := Node3D.new()
	lights.name = "Encendido"
	root.add_child(lights)
	var wood := Color("8a3b2a")
	Shapes.pad(root, Vector3(0.74, 0.1, 0.56), 0.1, 0.03, Vector3(0, 0.05, -0.05), CHROME, ghost)
	FurnitureModels._box(root, Vector3(0.66, 0.82, 0.44), Vector3(0, 0.5, -0.06), wood, ghost)
	var top := Shapes.lathe(root, [[0.31, -0.22], [0.33, -0.2], [0.33, 0.2], [0.31, 0.22]], Vector3(0, 0.91, -0.06), wood, ghost)
	top.rotation.x = PI / 2.0
	var colors := [Color("ff5a5f"), Color("ffd166"), Color("4cc9f0")]
	for i in 3:
		var r := 0.3 - i * 0.036
		var arch := [Vector3(-r, 0.14, 0.165), Vector3(-r, 0.5, 0.165), Vector3(-r, 0.88, 0.165)]
		for k in range(1, 8):
			var a := PI - PI * k / 8.0
			arch.append(Vector3(cos(a) * r, 0.91 + sin(a) * r, 0.165))
		arch.append_array([Vector3(r, 0.88, 0.165), Vector3(r, 0.5, 0.165), Vector3(r, 0.14, 0.165)])
		var light := Shapes.tube(lights, arch, 0.019, colors[i], ghost)
		if not ghost:
			FurnitureModels._shine(light, colors[i], 0.9)
	var back := FurnitureModels._cyl(root, 0.2, 0.2, 0.01, Vector3(0, 0.92, 0.163), Color("f4efe6"), ghost)
	back.rotation.x = PI / 2.0
	for i in 5:
		var disc := FurnitureModels._cyl(root, 0.085, 0.085, 0.008, Vector3(-0.1 + i * 0.05, 0.93, 0.172 + 0.004 * i), Color("1d1d22"), ghost)
		disc.rotation.x = PI / 2.0
	var label := FurnitureModels._cyl(root, 0.03, 0.03, 0.008, Vector3(0.1, 0.93, 0.194), colors[0], ghost)
	label.rotation.x = PI / 2.0
	Shapes.panel(root, Vector3(0.4, 0.12, 0.05), 0.03, 0.015, Vector3(0, 0.68, 0.18), CHROME, ghost)
	for k in 6:
		FurnitureModels._sphere(root, 0.017, Vector3(-0.14 + k * 0.056, 0.68, 0.206), colors[k % 3], ghost)
	Shapes.panel(root, Vector3(0.4, 0.42, 0.02), 0.12, 0.008, Vector3(0, 0.37, 0.165), Color("3d1a14"), ghost)
	for k in 5:
		FurnitureModels._rod(root, Vector3(-0.14 + k * 0.07, 0.19, 0.18), Vector3(-0.14 + k * 0.07, 0.55, 0.18), 0.011, CHROME, ghost)
	if not ghost:
		FurnitureModels._light(lights, Vector3(0, 0.9, 0.5), 2.0, 0.5)


static func _fireplace(root: Node3D, ghost: bool) -> void:
	# Chimenea de piedra con la boca en arco, dovelas, hogar de losa y repisa redondeada.
	var stone := FurnitureModels._c("piedra", Color("9a958c"))
	var c := Vector3(0.5, 0, -0.24)
	Shapes.pad(root, Vector3(1.8, 0.07, 0.7), 0.12, 0.025, c + Vector3(0, 0.035, 0.1), stone.darkened(0.25), ghost)
	Shapes.pad(root, Vector3(1.6, 1.08, 0.42), 0.09, 0.03, c + Vector3(0, 0.58, -0.02), stone, ghost)
	for x in [-0.68, 0.68]:
		Shapes.lathe(root, [[0.11, 0.07], [0.11, 0.13], [0.08, 0.17], [0.075, 0.85], [0.1, 0.93], [0.11, 1.06]], c + Vector3(x, 0, 0.17), stone.lightened(0.1), ghost)
	Shapes.pad(root, Vector3(1.88, 0.08, 0.6), 0.13, 0.035, c + Vector3(0, 1.13, 0.05), stone.darkened(0.12), ghost)
	var dark := Color("1b1715")
	FurnitureModels._box(root, Vector3(0.8, 0.38, 0.03), c + Vector3(0, 0.26, 0.185), dark, ghost)
	var arch := FurnitureModels._cyl(root, 0.4, 0.4, 0.03, c + Vector3(0, 0.45, 0.185), dark, ghost)
	arch.rotation.x = PI / 2.0
	for k in 9:
		# Dovelas del arco.
		var a := PI * k / 8.0
		var block := Shapes.panel(root, Vector3(0.155, 0.12, 0.05), 0.03, 0.015, c + Vector3(cos(a) * 0.45, 0.45 + sin(a) * 0.45, 0.2), stone.lightened(0.06 + 0.07 * (k % 2)), ghost)
		block.basis = Basis(Vector3.BACK, a - PI / 2.0) * block.basis
	for i in 3:
		var log_at := c + Vector3(0, 0.13 + (i / 2) * 0.09, 0.27 - (i % 2) * 0.09)
		var wood_log := FurnitureModels._cyl(root, 0.05, 0.05, 0.54, log_at, Color("5a3b23"), ghost)
		wood_log.rotation = Vector3(0, 0.15 * (i - 1), PI / 2.0)
	var flames := Node3D.new()
	flames.name = "Encendido"
	root.add_child(flames)
	for i in 5:
		# Llamas en forma de gota, las del centro más altas.
		var h := 0.34 - 0.07 * absf(i - 2.0)
		var color := Color("ff7a3a") if i % 2 == 0 else Color("ffd166")
		var flame := Shapes.lathe(flames, [[0.02, 0.0], [0.062, h * 0.25], [0.04, h * 0.6], [0.0, h]], c + Vector3(-0.2 + i * 0.1, 0.16, 0.24 + 0.03 * (i % 2)), color, ghost)
		if not ghost:
			FurnitureModels._shine(flame, color, 2.0)
	# Cosas en la repisa: una vela, un reloj y un jarrón.
	TableModels._candle(root, c + Vector3(-0.64, 1.17, 0.06), ghost)
	var clock := Shapes.lathe(root, [[0.13, -0.04], [0.14, 0.0], [0.13, 0.04]], c + Vector3(0, 1.3, 0.0), FurnitureModels.BRASS, ghost)
	clock.rotation.x = PI / 2.0
	var face := FurnitureModels._cyl(root, 0.11, 0.11, 0.01, c + Vector3(0, 1.3, 0.042), Color("fafafa"), ghost)
	face.rotation.x = PI / 2.0
	FurnitureModels._rod(root, c + Vector3(0, 1.3, 0.05), c + Vector3(0, 1.38, 0.05), 0.006, dark, ghost)
	FurnitureModels._rod(root, c + Vector3(0, 1.3, 0.05), c + Vector3(0.05, 1.32, 0.05), 0.006, dark, ghost)
	Shapes.lathe(root, [[0.05, 0.0], [0.085, 0.07], [0.07, 0.14], [0.03, 0.19], [0.045, 0.22]], c + Vector3(0.64, 1.17, 0.03), Color("2e5e74"), ghost)
	FurnitureModels._leaves(root, c + Vector3(0.64, 1.38, 0.03), 0.13, ghost, 9)
	if not ghost:
		var fire := OmniLight3D.new()
		fire.light_color = Color("ff9a4a")
		fire.omni_range = 3.5
		fire.light_energy = 1.4
		fire.position = c + Vector3(0, 0.4, 0.6)
		fire.set_meta("base", 1.4)
		fire.add_to_group("luz_ambiente")
		flames.add_child(fire)


static func _piano(root: Node3D, ghost: bool) -> void:
	# Piano vertical lacado de cantos redondos, con patas torneadas y banqueta redonda. Todo
	# cabe en sus dos casillas: la banqueta no invade el paso (ni atraviesa una pared).
	var black := Color("1d1d22")
	var c := Vector3(0.5, 0, -0.3)
	var lacquer := func(m: MeshInstance3D) -> MeshInstance3D:
		return FurnitureModels._set_finish(m, "lacado", ghost)
	lacquer.call(Shapes.pad(root, Vector3(1.6, 1.08, 0.32), 0.09, 0.03, c + Vector3(0, 0.56, -0.02), black, ghost))
	lacquer.call(Shapes.pad(root, Vector3(1.68, 0.05, 0.38), 0.12, 0.022, c + Vector3(0, 1.12, -0.01), black, ghost))
	lacquer.call(Shapes.pad(root, Vector3(1.6, 0.08, 0.36), 0.1, 0.03, c + Vector3(0, 0.6, 0.22), black, ghost))
	Shapes.pad(root, Vector3(1.36, 0.02, 0.15), 0.02, 0.008, c + Vector3(0, 0.65, 0.29), Color("f7f5ef"), ghost)
	for k in 24:
		FurnitureModels._box(root, Vector3(0.003, 0.002, 0.14), c + Vector3(-0.64 + k * 0.0557, 0.661, 0.29), Color("8e8a80"), ghost)
		if not (k % 7 == 2 or k % 7 == 6):
			FurnitureModels._box(root, Vector3(0.028, 0.022, 0.085), c + Vector3(-0.64 + k * 0.0557, 0.668, 0.262), black, ghost)
	lacquer.call(Shapes.panel(root, Vector3(1.3, 0.3, 0.03), 0.09, 0.012, c + Vector3(0, 0.9, 0.145), black.lightened(0.06), ghost))
	lacquer.call(Shapes.panel(root, Vector3(1.3, 0.34, 0.03), 0.09, 0.012, c + Vector3(0, 0.3, 0.145), black.lightened(0.06), ghost))
	for x in [-0.72, 0.72]:
		lacquer.call(Shapes.lathe(root, [[0.045, 0.0], [0.05, 0.03], [0.025, 0.08], [0.045, 0.25], [0.028, 0.45], [0.05, 0.56]], c + Vector3(x, 0, 0.33), black, ghost))
		# Candelabros de latón a los lados del atril.
		Shapes.tube(root, [c + Vector3(x * 0.8, 0.9, 0.16), c + Vector3(x * 0.8, 0.88, 0.22), c + Vector3(x * 0.8, 0.94, 0.25)], 0.01, FurnitureModels.BRASS, ghost)
		TableModels._candle(root, c + Vector3(x * 0.8, 0.94, 0.25), ghost)
	for k in 3:
		Shapes.pad(root, Vector3(0.035, 0.014, 0.08), 0.015, 0.006, c + Vector3(-0.07 + k * 0.07, 0.06, 0.18), FurnitureModels.BRASS, ghost)
	# Partitura abierta.
	for x in [-1.0, 1.0]:
		var sheet := FurnitureModels._box(root, Vector3(0.17, 0.22, 0.006), c + Vector3(x * 0.086, 0.86, 0.19), Color("f4efe6"), ghost)
		sheet.rotation = Vector3(-0.2, x * -0.18, 0)
	# Banqueta redonda, medio metida bajo el teclado.
	var stool := c + Vector3(0, 0, 0.6)
	for k in 3:
		var a := k * TAU / 3.0 + PI / 3.0
		var out := Vector3(sin(a), 0, cos(a))
		Shapes.tube(root, [stool + Vector3(0, 0.17, 0), stool + out * 0.08 + Vector3(0, 0.12, 0), stool + out * 0.15 + Vector3(0, 0.015, 0)], 0.016, black, ghost)
	Shapes.lathe(root, [[0.03, 0.12], [0.022, 0.22], [0.05, 0.28], [0.16, 0.3], [0.17, 0.32]], stool, black, ghost)
	Shapes.lathe(root, [[0.165, 0.315], [0.178, 0.34], [0.16, 0.365], [0.06, 0.375], [0.0, 0.37]], stool, Color("7a2e3a"), ghost)


# --- Servicio ------------------------------------------------------------------------------

static func _bin(root: Node3D, ghost: bool) -> void:
	# Papelera de pedal de acero, con la tapa abombada.
	Shapes.lathe(root, [[0.165, 0.0], [0.17, 0.015], [0.17, 0.05], [0.155, 0.055]], Vector3.ZERO, Color("2a2d34"), ghost)
	Shapes.lathe(root, [[0.158, 0.05], [0.165, 0.1], [0.165, 0.42]], Vector3.ZERO, Color("9aa2a9"), ghost)
	Shapes.lathe(root, [[0.17, 0.42], [0.173, 0.44], [0.15, 0.48], [0.08, 0.51], [0.0, 0.518]], Vector3.ZERO, Color("c7ccd1"), ghost)
	FurnitureModels._ring(root, 0.17, 0.007, Vector3(0, 0.425, 0), Color("2a2d34"), ghost)
	Shapes.pad(root, Vector3(0.08, 0.016, 0.07), 0.025, 0.007, Vector3(0, 0.025, 0.195), Color("c7ccd1"), ghost)


static func _bench(root: Node3D, ghost: bool) -> void:
	# Banco de listones redondeados sobre pies de hierro forjado con brazos en voluta.
	var wood := Color("b07a4a")
	var iron := FurnitureModels.IRON
	var c := Vector3(0.5, 0, -0.08)
	for k in 4:
		Shapes.pad(root, Vector3(1.8, 0.03, 0.095), 0.04, 0.012, c + Vector3(0, 0.185 + 0.012 * absf(k - 1.0), 0.19 - k * 0.108), wood.lightened(0.05 * (k % 2)), ghost)
	for k in 3:
		var slat := Shapes.panel(root, Vector3(1.8 - 0.1 * (k / 2), 0.09, 0.028), 0.04, 0.012, c + Vector3(0, 0.3 + k * 0.115, -0.245 - k * 0.018), wood.lightened(0.05 * (k % 2)), ghost)
		slat.rotation.x = PI / 2.0 - 0.16
	for x in [-0.8, 0.8]:
		Shapes.tube(root, [c + Vector3(x, 0.6, -0.31), c + Vector3(x, 0.4, -0.285), c + Vector3(x, 0.19, -0.23), c + Vector3(x, 0.16, -0.05), c + Vector3(x, 0.17, 0.2)], 0.018, iron, ghost)
		Shapes.tube(root, [c + Vector3(x, 0.17, -0.18), c + Vector3(x, 0.08, -0.22), c + Vector3(x, 0.012, -0.3)], 0.018, iron, ghost)
		# Pata delantera que sube y se enrosca en el brazo.
		Shapes.tube(root, [c + Vector3(x, 0.012, 0.25), c + Vector3(x, 0.1, 0.19), c + Vector3(x, 0.22, 0.22), c + Vector3(x, 0.33, 0.26), c + Vector3(x, 0.38, 0.2), c + Vector3(x, 0.37, 0.05), c + Vector3(x, 0.39, -0.12), c + Vector3(x, 0.42, -0.28)], 0.018, iron, ghost)


static func _waiter_station(root: Node3D, ghost: bool) -> void:
	var wood := Color("6e4628")
	var z := -0.2
	Shapes.pad(root, Vector3(0.8, 0.07, 0.42), 0.08, 0.01, Vector3(0, 0.035, z), wood.darkened(0.4), ghost)
	Shapes.pad(root, Vector3(0.9, 0.68, 0.5), 0.11, 0.02, Vector3(0, 0.4, z), wood, ghost)
	Shapes.pad(root, Vector3(0.96, 0.045, 0.56), 0.14, 0.02, Vector3(0, 0.76, z), Color("c9955e"), ghost)
	# Tres cajones abombados con tirador de latón en arco.
	for k in 3:
		var y := 0.19 + k * 0.205
		Shapes.panel(root, Vector3(0.7, 0.17, 0.03), 0.045, 0.014, Vector3(0, y, z + 0.25), wood.lightened(0.1), ghost, 0.008)
		Shapes.tube(root, [Vector3(-0.08, y + 0.02, z + 0.27), Vector3(-0.05, y - 0.005, z + 0.295), Vector3(0.05, y - 0.005, z + 0.295), Vector3(0.08, y + 0.02, z + 0.27)], 0.01, FurnitureModels.BRASS, ghost)
	# Cubiertos en botes, servilletas dobladas, jarra de agua y una pila de platos.
	for k in 3:
		var at := Vector3(-0.32 + k * 0.1, 0.783, -0.31)
		Shapes.lathe(root, [[0.032, 0.0], [0.042, 0.03], [0.038, 0.1], [0.032, 0.1], [0.032, 0.06]], at, Color("dfe3e6"), ghost)
		for j in 3:
			var top := at + Vector3(-0.02 + j * 0.02, 0.17, 0.012 * (j - 1))
			FurnitureModels._rod(root, at + Vector3(0, 0.05, 0), top, 0.005, Color("b0bec5"), ghost)
			FurnitureModels._sphere(root, 0.012, top, Color("b0bec5"), ghost).scale.y = 1.6
	for k in 3:
		Shapes.pad(root, Vector3(0.17, 0.025, 0.17), 0.03, 0.011, Vector3(-0.2, 0.796 + k * 0.025, -0.1), Color("f7f5ef") if k % 2 == 0 else Color("e8dcc4"), ghost)
	_jug(root, Vector3(0.3, 0.783, -0.32), ghost)
	for k in 5:
		Shapes.lathe(root, [[0.06, 0.0], [0.115, 0.01], [0.12, 0.016], [0.0, 0.012]], Vector3(0.18, 0.783 + k * 0.013, -0.1), Color("fafafa"), ghost)


## Jarra de cristal con agua y su asa.
static func _jug(root: Node3D, at: Vector3, ghost: bool) -> void:
	Shapes.lathe(root, [[0.05, 0.0], [0.07, 0.04], [0.068, 0.1], [0.045, 0.16], [0.05, 0.21]], at, Color(0.85, 0.93, 1.0, 0.5), ghost)
	Shapes.lathe(root, [[0.045, 0.006], [0.064, 0.04], [0.062, 0.1], [0.0, 0.1]], at, Color(0.5, 0.7, 0.9, 0.5), ghost)
	Shapes.tube(root, [at + Vector3(0.045, 0.19, 0), at + Vector3(0.1, 0.18, 0), at + Vector3(0.105, 0.1, 0), at + Vector3(0.066, 0.06, 0)], 0.009, Color("d8dde2"), ghost)


static func _sideboard(root: Node3D, ghost: bool) -> void:
	# Aparador de extremos redondeados, puertas con moldura y patas curvas.
	var wood := FurnitureModels._c("madera", Color("6e4628"))
	var c := Vector3(0.5, 0, -0.22)
	Shapes.pad(root, Vector3(1.82, 0.56, 0.48), 0.19, 0.025, c + Vector3(0, 0.45, 0), wood, ghost)
	Shapes.pad(root, Vector3(1.9, 0.045, 0.54), 0.22, 0.02, c + Vector3(0, 0.75, 0), wood.darkened(0.2), ghost)
	for k in 4:
		var x := -0.57 + k * 0.38
		Shapes.panel(root, Vector3(0.35, 0.44, 0.03), 0.06, 0.012, c + Vector3(x, 0.45, 0.24), wood.lightened(0.09), ghost)
		Shapes.panel(root, Vector3(0.25, 0.33, 0.016), 0.09, 0.007, c + Vector3(x, 0.45, 0.255), wood.lightened(0.02), ghost, 0.008)
		FurnitureModels._sphere(root, 0.018, c + Vector3(x + (0.145 if k % 2 == 0 else -0.145), 0.47, 0.265), FurnitureModels.BRASS, ghost)
	for x in [-0.72, 0.72]:
		for z in [-0.15, 0.15]:
			Shapes.tube(root, [c + Vector3(x, 0.19, z), c + Vector3(x * 1.03, 0.12, z * 1.15), c + Vector3(x * 1.0, 0.05, z * 1.0), c + Vector3(x * 1.04, 0.016, z * 1.25)], 0.024, wood.darkened(0.3), ghost)
	# Encima: platos apilados, cesto de pan, jarras y un jarrón con flores.
	for k in 6:
		Shapes.lathe(root, [[0.07, 0.0], [0.13, 0.01], [0.135, 0.016], [0.0, 0.012]], c + Vector3(-0.62, 0.773 + k * 0.013, 0), Color("fafafa"), ghost)
	Shapes.lathe(root, [[0.1, 0.0], [0.14, 0.05], [0.15, 0.09], [0.135, 0.09], [0.11, 0.05], [0.0, 0.05]], c + Vector3(-0.24, 0.773, 0), Color("c2a377"), ghost)
	for k in 4:
		var bread := FurnitureModels._sphere(root, 0.055, c + Vector3(-0.3 + (k % 2) * 0.1, 0.87 + (k / 3) * 0.03, -0.04 + (k / 2) * 0.08), Color("d9a45a"), ghost)
		bread.scale = Vector3(1.3, 0.75, 0.9)
		bread.rotation.y = k * 0.8
	for k in 2:
		_jug(root, c + Vector3(0.12 + k * 0.2, 0.773, -0.05 + k * 0.06), ghost)
	Shapes.lathe(root, [[0.05, 0.0], [0.09, 0.07], [0.08, 0.14], [0.04, 0.2], [0.055, 0.23]], c + Vector3(0.68, 0.773, -0.02), Color("2e5e74"), ghost)
	FurnitureModels._leaves(root, c + Vector3(0.68, 0.98, -0.02), 0.13, ghost, 9)
	for k in 6:
		var a := k * TAU / 6.0
		FurnitureModels._sphere(root, 0.035, c + Vector3(0.68 + cos(a) * 0.07, 1.12 + 0.03 * (k % 2), -0.02 + sin(a) * 0.07), FurnitureModels.FLOWERS[k % 5], ghost)


static func _wingchair(root: Node3D, ghost: bool) -> void:
	# Sillón orejero: respaldo curvo que abraza, brazos enrollados y asiento mullido.
	var fabric := FurnitureModels._c("tela", Color("2f6b5e"))
	for corner in [Vector3(-0.25, 0, -0.24), Vector3(0.25, 0, -0.24), Vector3(-0.25, 0, 0.26), Vector3(0.25, 0, 0.26)]:
		Shapes.lathe(root, [[0.016, 0.0], [0.024, 0.03], [0.034, 0.12]], corner, FurnitureModels.DARK_WOOD, ghost)
	Shapes.pad(root, Vector3(0.7, 0.17, 0.68), 0.2, 0.05, Vector3(0, 0.19, 0.02), fabric.darkened(0.1), ghost)
	Shapes.pad(root, Vector3(0.48, 0.09, 0.54), 0.12, 0.043, Vector3(0, 0.305, 0.08), fabric.lightened(0.06), ghost, 0.03)
	Shapes.wrap(root, 0.3, 2.5, 0.72, 0.13, Vector3.FORWARD, Vector3(0, 0.22, -0.05), fabric, ghost, 0.3, 0.05)
	# Capitoné: botones en el respaldo.
	for k in 5:
		var row := k / 3
		var a := (k % 3 - 1 + row * 0.5) * 0.5
		FurnitureModels._sphere(root, 0.015, Vector3(sin(a) * 0.26, 0.52 + row * 0.15, -0.05 - cos(a) * 0.26), fabric.darkened(0.35), ghost)
	for x in [-0.32, 0.32]:
		Shapes.pad(root, Vector3(0.12, 0.26, 0.5), 0.055, 0.04, Vector3(x, 0.35, 0.1), fabric.darkened(0.05), ghost)
		var roll := Shapes.lathe(root, [[0.045, -0.25], [0.075, -0.235], [0.08, 0.0], [0.075, 0.235], [0.045, 0.25]], Vector3(x * 1.02, 0.49, 0.1), fabric.darkened(0.05), ghost)
		roll.rotation.x = PI / 2.0
		FurnitureModels._sphere(root, 0.018, Vector3(x * 1.02, 0.49, 0.352), FurnitureModels.BRASS, ghost)
	var pillow := Shapes.panel(root, Vector3(0.3, 0.26, 0.09), 0.08, 0.044, Vector3(0.03, 0.47, -0.14), FurnitureModels.CLOTH, ghost, 0.02)
	pillow.rotation = Vector3(PI / 2.0 - 0.3, 0.15, 0)
