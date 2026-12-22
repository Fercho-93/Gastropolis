class_name TableModels
extends RefCounted
## Mesas con sus sillas, con las piezas y colores por variante de FurnitureModels y las curvas
## de Shapes. Cada estilo de mesa (madera, bistro, roble...) tiene su tablero, su pie y su
## modelo de silla.

const CHROME := Color("d8dde2")
const OAK := Color("b07a4a")
## El cliente sentado lleva su plato consigo. El mismo desnivel se aplica al tablero,
## los taburetes, los personajes y los platos pendientes de recoger.
const HIGH_RISE := 0.24
## La silla ocupa su casilla entera para los caminos. Dentro de ella, acercamos el
## asiento y a su ocupante al tablero para que puedan alcanzar la comida.
const CHAIR_INSET := 0.23


## Mesa con sus sillas alrededor (respaldo hacia fuera). El tablero normal queda a 0,45.
static func build(root: Node3D, def: Dictionary, ghost: bool) -> void:
	var style: String = def.get("estilo", "madera")
	var chair := "listones"
	match style:
		"alta":
			_high_table(root, ghost)
			chair = "taburete"
		"terraza":
			_mosaic_table(root, ghost)
			chair = "lona"
		"elegante":
			# Mesa redonda con mantel blanco que cae en pliegues, camino de tela, vela y flores.
			FurnitureModels._cyl(root, 0.2, 0.22, 0.03, Vector3(0, 0.015, 0), FurnitureModels.IRON, ghost)
			FurnitureModels._cyl(root, 0.035, 0.035, 0.38, Vector3(0, 0.21, 0), FurnitureModels.IRON, ghost)
			Shapes.cloth(root, 0.4, 0.36, 12, Vector3(0, 0.45, 0), Color("f7f5ef"), ghost)
			FurnitureModels._cyl(root, 0.27, 0.27, 0.006, Vector3(0, 0.451, 0), FurnitureModels._c("tela", FurnitureModels.VELVET), ghost)
			FurnitureModels._cyl(root, 0.245, 0.245, 0.006, Vector3(0, 0.4535, 0), Color("f7f5ef"), ghost)
			_candle(root, Vector3(0.13, 0.456, 0.1), ghost)
			chair = "terciopelo"
		"bistro":
			# Tablero redondo con canto de latón sobre pie torneado con tres patas curvas.
			var metal := FurnitureModels._c("metal", FurnitureModels.IRON)
			for k in 3:
				var a := k * TAU / 3.0 + PI / 6.0
				var out := Vector3(sin(a), 0, cos(a))
				Shapes.tube(root, [Vector3(0, 0.16, 0), out * 0.09 + Vector3(0, 0.12, 0), out * 0.18 + Vector3(0, 0.035, 0), out * 0.25 + Vector3(0, 0.014, 0)], 0.014, metal, ghost)
			Shapes.lathe(root, [[0.02, 0.1], [0.045, 0.14], [0.025, 0.19], [0.022, 0.32], [0.05, 0.38], [0.14, 0.4]], Vector3.ZERO, metal, ghost)
			Shapes.lathe(root, [[0.35, 0.398], [0.372, 0.405], [0.375, 0.415], [0.37, 0.428]], Vector3.ZERO, FurnitureModels.BRASS, ghost)
			Shapes.lathe(root, [[0.362, 0.426], [0.365, 0.44], [0.355, 0.45]], Vector3.ZERO, Color("f3efe7"), ghost)
			chair = "rejilla"
		"roble":
			# Tablero grueso de roble de cantos gastados, sobre columna torneada y cruz de hierro.
			for k in 2:
				Shapes.pad(root, Vector3(0.62, 0.035, 0.08), 0.04, 0.015, Vector3(0, 0.018, 0), FurnitureModels.IRON, ghost).rotation.y = k * PI / 2.0
			Shapes.lathe(root, [[0.08, 0.03], [0.055, 0.07], [0.04, 0.12], [0.055, 0.2], [0.04, 0.29], [0.05, 0.35], [0.14, 0.4]], Vector3.ZERO, FurnitureModels.IRON, ghost)
			Shapes.pad(root, Vector3(0.84, 0.055, 0.84), 0.13, 0.024, Vector3(0, 0.4225, 0), OAK, ghost)
			for k in 3:
				FurnitureModels._box(root, Vector3(0.76, 0.002, 0.008), Vector3(0, 0.4505, -0.2 + k * 0.2), OAK.darkened(0.2), ghost)
			chair = "tapizada"
		"redonda":
			# Tablero redondo de canto suave sobre tres patas abiertas unidas por un aro.
			var wood := FurnitureModels._c("madera", FurnitureModels.LIGHT_WOOD)
			Shapes.lathe(root, [[0.36, 0.4], [0.41, 0.418], [0.425, 0.434], [0.418, 0.446], [0.4, 0.45]], Vector3.ZERO, wood, ghost)
			for k in 3:
				var a := k * TAU / 3.0
				var out := Vector3(sin(a), 0, cos(a))
				Shapes.tube(root, [out * 0.08 + Vector3(0, 0.405, 0), out * 0.15 + Vector3(0, 0.26, 0), out * 0.27 + Vector3(0, 0.012, 0)], 0.022, wood.darkened(0.15), ghost)
			FurnitureModels._ring(root, 0.2, 0.012, Vector3(0, 0.14, 0), wood.darkened(0.15), ghost)
			chair = "carcasa"
		"diner":
			# Tablero blanco de esquinas redondas con canto cromado, sobre pie de trompeta.
			Shapes.lathe(root, [[0.25, 0.0], [0.245, 0.015], [0.12, 0.05], [0.045, 0.1], [0.04, 0.32], [0.09, 0.4]], Vector3.ZERO, CHROME, ghost)
			Shapes.pad(root, Vector3(0.82, 0.045, 0.82), 0.2, 0.02, Vector3(0, 0.4225, 0), CHROME, ghost)
			Shapes.pad(root, Vector3(0.77, 0.02, 0.77), 0.18, 0.006, Vector3(0, 0.443, 0), FurnitureModels._c("acento", Color("f2f0eb")), ghost)
			# Servilletero, kétchup y mostaza.
			Shapes.pad(root, Vector3(0.1, 0.07, 0.05), 0.02, 0.01, Vector3(-0.22, 0.487, -0.16), CHROME, ghost)
			for k in 2:
				Shapes.lathe(root, [[0.026, 0.0], [0.028, 0.06], [0.018, 0.085], [0.006, 0.12]], Vector3(-0.1 + k * 0.065, 0.453, -0.2), [Color("d1342f"), Color("ffd166")][k], ghost)
			chair = "vinilo"
		"baja":
			# Losa de madera de cantos redondos sobre dos pies curvos, con servicio de té.
			var wood := FurnitureModels._c("madera", OAK)
			Shapes.pad(root, Vector3(0.86, 0.07, 0.76), 0.2, 0.03, Vector3(0, 0.415, 0), wood, ghost)
			for x in [-0.27, 0.27]:
				Shapes.pad(root, Vector3(0.12, 0.38, 0.5), 0.06, 0.02, Vector3(x, 0.19, 0), wood.darkened(0.2), ghost)
			Shapes.pad(root, Vector3(0.6, 0.004, 0.2), 0.03, 0.001, Vector3(0, 0.452, 0), Color("e8dcc4"), ghost)
			Shapes.lathe(root, [[0.03, 0.0], [0.055, 0.025], [0.05, 0.055], [0.02, 0.07], [0.0, 0.085]], Vector3(0.12, 0.453, 0.03), Color("2e5e74"), ghost)
			Shapes.tube(root, [Vector3(0.165, 0.48, 0.03), Vector3(0.19, 0.49, 0.03), Vector3(0.2, 0.515, 0.03)], 0.008, Color("2e5e74"), ghost)
			for k in 2:
				Shapes.lathe(root, [[0.018, 0.0], [0.03, 0.02], [0.032, 0.04]], Vector3(-0.08 - k * 0.1, 0.453, 0.03 - k * 0.05), Color("f3efe7"), ghost)
			chair = "cojin"
		"marmol":
			# Pie de tulipa de latón y tablero de mármol de cantos redondeados.
			var stone := FurnitureModels._c("piedra", Color("f2f0eb"))
			Shapes.lathe(root, [[0.25, 0.0], [0.245, 0.02], [0.14, 0.05], [0.06, 0.13], [0.045, 0.22], [0.07, 0.32], [0.17, 0.395]], Vector3.ZERO, FurnitureModels.BRASS, ghost)
			Shapes.pad(root, Vector3(0.82, 0.02, 0.82), 0.27, 0.008, Vector3(0, 0.4, 0), FurnitureModels.BRASS, ghost)
			Shapes.pad(root, Vector3(0.84, 0.045, 0.84), 0.28, 0.018, Vector3(0, 0.4275, 0), stone, ghost)
			var vein_color := stone.darkened(0.25) if stone.v > 0.5 else stone.lightened(0.45)
			for k in 3:
				var z := -0.2 + k * 0.17
				Shapes.tube(root, [Vector3(-0.3 + k * 0.06, 0.4475, z), Vector3(-0.08, 0.4475, z + 0.07), Vector3(0.1, 0.4475, z + 0.02), Vector3(0.3 - k * 0.05, 0.4475, z + 0.1)], 0.004, vein_color, ghost)
			_candle(root, Vector3(0.14, 0.45, 0.1), ghost)
			chair = "concha"
		"industrial":
			# Patas de tubo en U y tablero de tablas de madera recuperada.
			var metal := FurnitureModels._c("metal", Color("5b6168"))
			var wood := FurnitureModels._c("madera", Color("8a5a35"))
			for x in [-0.31, 0.31]:
				Shapes.tube(root, [Vector3(x, 0.4, -0.33), Vector3(x, 0.09, -0.33), Vector3(x, 0.03, -0.29), Vector3(x, 0.022, -0.2), Vector3(x, 0.022, 0.2), Vector3(x, 0.03, 0.29), Vector3(x, 0.09, 0.33), Vector3(x, 0.4, 0.33)], 0.022, metal, ghost)
			FurnitureModels._rod(root, Vector3(-0.31, 0.1, 0.33), Vector3(0.31, 0.1, 0.33), 0.014, metal, ghost)
			FurnitureModels._rod(root, Vector3(-0.31, 0.1, -0.33), Vector3(0.31, 0.1, -0.33), 0.014, metal, ghost)
			Shapes.pad(root, Vector3(0.84, 0.045, 0.84), 0.09, 0.016, Vector3(0, 0.4275, 0), wood, ghost)
			for k in 3:
				FurnitureModels._box(root, Vector3(0.82, 0.002, 0.01), Vector3(0, 0.4505, -0.2 + k * 0.2), wood.darkened(0.3), ghost)
			chair = "chapa"
		_:
			# Pino: tablero de esquinas redondas con faldón y cuatro patas torneadas.
			var wood := FurnitureModels._c("madera", FurnitureModels.LIGHT_WOOD)
			var edge := FurnitureModels._c("borde", FurnitureModels.WOOD)
			Shapes.pad(root, Vector3(0.84, 0.045, 0.84), 0.15, 0.02, Vector3(0, 0.4275, 0), wood, ghost)
			Shapes.pad(root, Vector3(0.68, 0.06, 0.68), 0.1, 0.01, Vector3(0, 0.378, 0), edge, ghost)
			for corner in [Vector3(-0.29, 0, -0.29), Vector3(0.29, 0, -0.29), Vector3(-0.29, 0, 0.29), Vector3(0.29, 0, 0.29)]:
				Shapes.lathe(root, [[0.016, 0.0], [0.024, 0.05], [0.032, 0.2], [0.022, 0.27], [0.034, 0.3], [0.034, 0.36]], corner, edge, ghost)
	if style not in ["baja", "diner", "alta"]:
		FurnitureModels._vase(root, Vector3(0, 0.45, 0), ghost)
	for offset in RestaurantLayout.SEAT_OFFSETS[int(def.get("plazas", 2))]:
		var away := Vector3(offset.x, 0, offset.y)
		_chair(root, away * (1.0 - CHAIR_INSET), away, chair, ghost)


## Pie de hierro, aro de latón y madera maciza. Los objetos del centro dejan libre el
## borde del tablero por los cuatro lados para poder servir también a grupos de cuatro.
static func _high_table(root: Node3D, ghost: bool) -> void:
	var wood := FurnitureModels._c("madera", OAK)
	var h := 0.45 + HIGH_RISE
	Shapes.lathe(root, [[0.28, 0.0], [0.27, 0.022], [0.07, 0.062], [0.042, 0.11], [0.042, h - 0.11], [0.18, h - 0.06]], Vector3.ZERO, FurnitureModels.IRON, ghost)
	for k in 3:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 3.0)
		FurnitureModels._rod(root, Vector3(0, 0.18, 0), Vector3(0, 0.18, 0) + ray * 0.26, 0.014, FurnitureModels.IRON, ghost)
	FurnitureModels._ring(root, 0.26, 0.014, Vector3(0, 0.18, 0), FurnitureModels.BRASS, ghost)
	Shapes.lathe(root, [[0.39, h - 0.065], [0.416, h - 0.058], [0.416, h - 0.04]], Vector3.ZERO, FurnitureModels.BRASS, ghost)
	Shapes.lathe(root, [[0.41, h - 0.043], [0.425, h - 0.024], [0.415, h - 0.004], [0.397, h]], Vector3.ZERO, wood, ghost)
	for i in range(-2, 3):
		var z := i * 0.15
		var width := 2.0 * sqrt(0.39 * 0.39 - z * z)
		FurnitureModels._box(root, Vector3(width, 0.002, 0.006), Vector3(0, h, z), wood.darkened(0.23), ghost)
	# Servilletero de sobremesa con el canto de las servilletas a la vista.
	FurnitureModels._rbox(root, Vector3(0.135, 0.095, 0.07), Vector3(0, h + 0.048, 0), FurnitureModels.IRON, ghost, 0.01)
	FurnitureModels._box(root, Vector3(0.112, 0.026, 0.04), Vector3(0, h + 0.102, 0), FurnitureModels.CLOTH, ghost)
	FurnitureModels._box(root, Vector3(0.13, 0.012, 0.072), Vector3(0, h + 0.035, 0), FurnitureModels.BRASS, ghost)


## Mosaico radial de rombos vidriados sobre un pie de madera torneada.
static func _mosaic_table(root: Node3D, ghost: bool) -> void:
	var glaze := FurnitureModels._c("ceramica", Color("367893"))
	Shapes.lathe(root, [[0.245, 0.0], [0.25, 0.02], [0.09, 0.06], [0.05, 0.12], [0.065, 0.18], [0.043, 0.33], [0.18, 0.395]], Vector3.ZERO, OAK, ghost)
	Shapes.lathe(root, [[0.395, 0.392], [0.43, 0.41], [0.43, 0.438], [0.415, 0.45]], Vector3.ZERO, glaze, ghost)
	FurnitureModels._cyl(root, 0.39, 0.39, 0.006, Vector3(0, 0.448, 0), FurnitureModels.CERAMIC, ghost)
	for k in 12:
		var a := k * TAU / 12.0
		var center := Vector3(0.295 * sin(a), 0.452, 0.295 * cos(a))
		FurnitureModels._box(root, Vector3(0.096, 0.004, 0.096), center, glaze, ghost).rotation.y = a + PI / 4.0
	FurnitureModels._ring(root, 0.19, 0.006, Vector3(0, 0.451, 0), glaze, ghost)


static func _candle(root: Node3D, at: Vector3, ghost: bool) -> void:
	Shapes.lathe(root, [[0.04, 0.0], [0.038, 0.008], [0.01, 0.014], [0.01, 0.03], [0.022, 0.045]], at, FurnitureModels.BRASS, ghost)
	FurnitureModels._glow(FurnitureModels._cyl(root, 0.016, 0.018, 0.09, at + Vector3(0, 0.09, 0), Color("fff4dc"), ghost), ghost)


## Una silla en `s` con el respaldo hacia `away` (lejos de la mesa).
static func _chair(root: Node3D, s: Vector3, away: Vector3, kind: String, ghost: bool) -> void:
	var side := Vector3(away.z, 0, -away.x)
	var at := func(x: float, y: float, z: float) -> Vector3:
		# x: a lo ancho; y: altura; z: hacia el respaldo.
		return s + side * x + Vector3(0, y, 0) + away * z
	# Cuatro patas algo abiertas hacia fuera.
	var legs := func(color: Color, top: float, spread: float, splay: float, radius: float) -> void:
		for a in [-1.0, 1.0]:
			for b in [-1.0, 1.0]:
				FurnitureModels._rod(root, at.call(a * spread, top, b * spread), at.call(a * (spread + splay), radius * 0.4, b * (spread + splay)), radius, color, ghost)
	match kind:
		"taburete":
			var fabric := FurnitureModels._c("tela", FurnitureModels.VELVET)
			var h := 0.19 + HIGH_RISE
			legs.call(FurnitureModels.IRON, h - 0.045, 0.085, 0.05, 0.016)
			FurnitureModels._ring(root, 0.16, 0.012, at.call(0, 0.15, 0), FurnitureModels.BRASS, ghost)
			Shapes.lathe(root, [[0.14, h - 0.07], [0.185, h - 0.058], [0.185, h - 0.044]], s, FurnitureModels.BRASS, ghost)
			Shapes.lathe(root, [[0.175, h - 0.045], [0.19, h - 0.02], [0.16, h], [0.0, h]], s, fabric, ghost)
		"lona":
			var canvas := FurnitureModels._c("tela", Color("2e5e74"))
			# Las patas en aspa y dos largueros de haya sostienen el respaldo a rayas.
			for sign in [-1, 1]:
				FurnitureModels._rod(root, at.call(sign * 0.145, 0.01, 0.145), at.call(sign * 0.145, 0.18, -0.15), 0.016, OAK, ghost)
				Shapes.tube(root, [at.call(sign * 0.164, 0.01, -0.15), at.call(sign * 0.164, 0.18, 0.15), at.call(sign * 0.164, 0.55, 0.215)], 0.016, OAK, ghost, false)
			Shapes.pad(root, Vector3(0.36, 0.034, 0.36), 0.05, 0.012, at.call(0, 0.17, 0), canvas, ghost)
			for k in 3:
				var cloth := canvas if k != 1 else FurnitureModels.CLOTH
				Shapes.wrap(root, 0.43, 0.79, 0.069, 0.016, away, at.call(0, 0.318 + k * 0.068, -0.207 + k * 0.012), cloth, ghost, 0.0, 0.012)
		"terciopelo":
			# Butaquita de terciopelo: asiento redondo mullido y respaldo que abraza, ribeteado.
			var fabric := FurnitureModels._c("tela", FurnitureModels.VELVET)
			legs.call(FurnitureModels.BRASS, 0.13, 0.12, 0.04, 0.014)
			FurnitureModels._ring(root, 0.18, 0.014, s + Vector3(0, 0.13, 0), FurnitureModels.BRASS, ghost)
			Shapes.lathe(root, [[0.17, 0.12], [0.2, 0.14], [0.205, 0.17], [0.18, 0.2], [0.1, 0.212], [0.0, 0.215]], s, fabric, ghost)
			Shapes.wrap(root, 0.185, 2.9, 0.4, 0.06, away, s + Vector3(0, 0.15, 0), fabric, ghost, 0.45, 0.08)
			Shapes.wrap(root, 0.168, 1.7, 0.2, 0.04, away, s + Vector3(0, 0.25, 0), fabric.lightened(0.08), ghost, 0.25, 0.08)
		"concha":
			# Respaldo en concha: gajos acolchados en abanico alrededor del asiento.
			var fabric := FurnitureModels._c("tela", FurnitureModels.VELVET)
			legs.call(FurnitureModels.BRASS, 0.13, 0.12, 0.04, 0.014)
			FurnitureModels._ring(root, 0.18, 0.012, s + Vector3(0, 0.13, 0), FurnitureModels.BRASS, ghost)
			Shapes.lathe(root, [[0.17, 0.12], [0.2, 0.14], [0.205, 0.17], [0.18, 0.2], [0.1, 0.212], [0.0, 0.215]], s, fabric, ghost)
			for k in 7:
				var t := (k - 3) / 3.0
				var dir := away.rotated(Vector3.UP, t * 1.05)
				var h := 0.42 - 0.16 * t * t
				var lobe := FurnitureModels._sphere(root, 0.049, s + dir * 0.2 + Vector3(0, 0.15 + h / 2.0, 0), fabric.lightened(0.06 * (k % 2)), ghost)
				lobe.scale = Vector3(1.2, h / 0.098, 0.9)
				lobe.rotation = Vector3(0.12, atan2(dir.x, dir.z), 0)
		"rejilla":
			# Silla de café: asiento redondo de mimbre y respaldo de dos arcos de madera curvada.
			var metal := FurnitureModels._c("metal", FurnitureModels.IRON)
			var cane := FurnitureModels._c("tela", Color("d8b67a"))
			legs.call(metal, 0.15, 0.115, 0.035, 0.012)
			FurnitureModels._ring(root, 0.135, 0.008, s + Vector3(0, 0.07, 0), metal, ghost)
			FurnitureModels._ring(root, 0.18, 0.018, s + Vector3(0, 0.165, 0), metal, ghost)
			Shapes.lathe(root, [[0.175, 0.155], [0.175, 0.178], [0.1, 0.187], [0.0, 0.189]], s, cane, ghost)
			Shapes.tube(root, [at.call(-0.15, 0.16, 0.1), at.call(-0.17, 0.36, 0.17), at.call(-0.12, 0.54, 0.21), at.call(0.0, 0.6, 0.225), at.call(0.12, 0.54, 0.21), at.call(0.17, 0.36, 0.17), at.call(0.15, 0.16, 0.1)], 0.015, metal, ghost)
			Shapes.tube(root, [at.call(-0.07, 0.17, 0.16), at.call(-0.09, 0.34, 0.185), at.call(-0.05, 0.47, 0.2), at.call(0.0, 0.5, 0.205), at.call(0.05, 0.47, 0.2), at.call(0.09, 0.34, 0.185), at.call(0.07, 0.17, 0.16)], 0.01, metal, ghost)
			Shapes.wrap(root, 0.32, 0.42, 0.2, 0.012, away, at.call(0, 0.25, -0.135), cane, ghost, 0.3, 0.04)
		"tapizada":
			# Silla de roble tapizada: asiento mullido y respaldo curvo con copete de madera.
			var fabric := FurnitureModels._c("tela", Color("2f6b5e"))
			var oak := Color("8a5a35")
			legs.call(oak, 0.14, 0.14, 0.02, 0.02)
			Shapes.pad(root, Vector3(0.39, 0.035, 0.39), 0.09, 0.014, s + Vector3(0, 0.14, 0), oak, ghost)
			Shapes.pad(root, Vector3(0.37, 0.05, 0.37), 0.09, 0.024, s + Vector3(0, 0.175, 0), fabric, ghost, 0.02)
			for a in [-1.0, 1.0]:
				Shapes.tube(root, [at.call(a * 0.155, 0.13, 0.15), at.call(a * 0.165, 0.36, 0.175), at.call(a * 0.16, 0.59, 0.215)], 0.019, oak, ghost)
			Shapes.wrap(root, 0.38, 0.8, 0.3, 0.055, away, at.call(0, 0.26, -0.205), fabric, ghost, 0.12, 0.1)
			Shapes.wrap(root, 0.4, 0.96, 0.06, 0.045, away, at.call(0, 0.565, -0.185), oak, ghost, 0.35, 0.1)
		"carcasa":
			# Carcasa nórdica: asiento cóncavo y respaldo envolvente sobre patas de madera.
			var fabric := FurnitureModels._c("tela", Color("9fb7a6"))
			var wood := FurnitureModels._c("madera", FurnitureModels.LIGHT_WOOD)
			legs.call(wood, 0.15, 0.09, 0.07, 0.016)
			Shapes.lathe(root, [[0.08, 0.135], [0.17, 0.15], [0.205, 0.19], [0.205, 0.205], [0.17, 0.185], [0.08, 0.175], [0.0, 0.172]], s, fabric, ghost)
			Shapes.wrap(root, 0.185, 2.5, 0.36, 0.035, away, s + Vector3(0, 0.17, 0), fabric, ghost, 0.62, 0.1)
			Shapes.lathe(root, [[0.14, 0.175], [0.15, 0.19], [0.1, 0.203], [0.0, 0.206]], s, fabric.lightened(0.2), ghost)
		"vinilo":
			# Diner: asiento redondo de vinilo con canto cromado y respaldo curvo con ribete.
			var fabric := FurnitureModels._c("tela", Color("b5443b"))
			var trim := FurnitureModels._c("acento", Color("f2f0eb"))
			legs.call(CHROME, 0.13, 0.11, 0.045, 0.013)
			Shapes.lathe(root, [[0.18, 0.125], [0.196, 0.135], [0.196, 0.155], [0.18, 0.165]], s, CHROME, ghost)
			FurnitureModels._set_finish(Shapes.lathe(root, [[0.185, 0.155], [0.195, 0.18], [0.17, 0.205], [0.09, 0.216], [0.0, 0.218]], s, fabric, ghost), "vinilo", ghost)
			for a in [-1.0, 1.0]:
				Shapes.tube(root, [at.call(a * 0.13, 0.14, 0.12), at.call(a * 0.14, 0.24, 0.185), at.call(a * 0.14, 0.42, 0.205)], 0.013, CHROME, ghost)
			FurnitureModels._set_finish(Shapes.wrap(root, 0.24, 1.6, 0.25, 0.06, away, at.call(0, 0.32, -0.05), fabric, ghost, 0.25, 0.08), "vinilo", ghost)
			Shapes.wrap(root, 0.247, 1.62, 0.022, 0.066, away, at.call(0, 0.43, -0.05), trim, ghost)
		"chapa":
			# Silla de chapa: asiento de esquinas redondas y respaldo de tubo doblado con pala.
			var metal := FurnitureModels._c("metal", Color("5b6168"))
			legs.call(metal, 0.15, 0.13, 0.04, 0.014)
			Shapes.pad(root, Vector3(0.38, 0.035, 0.38), 0.1, 0.014, s + Vector3(0, 0.165, 0), metal, ghost)
			Shapes.tube(root, [at.call(-0.165, 0.16, 0.13), at.call(-0.17, 0.4, 0.18), at.call(-0.13, 0.54, 0.205), at.call(0, 0.57, 0.21), at.call(0.13, 0.54, 0.205), at.call(0.17, 0.4, 0.18), at.call(0.165, 0.16, 0.13)], 0.017, metal, ghost)
			Shapes.wrap(root, 0.4, 0.3, 0.36, 0.014, away, at.call(0, 0.18, -0.24), metal.lightened(0.12), ghost, 0.0, 0.1)
		"cojin":
			# Dos cojines redondos y mullidos, y un respaldo bajo de madera curvada.
			var fabric := FurnitureModels._c("tela", Color("5d7a4f"))
			var wood := FurnitureModels._c("madera", OAK)
			Shapes.lathe(root, [[0.17, 0.0], [0.215, 0.025], [0.215, 0.055], [0.17, 0.085], [0.0, 0.09]], s, fabric.darkened(0.2), ghost)
			Shapes.lathe(root, [[0.15, 0.08], [0.198, 0.105], [0.198, 0.135], [0.15, 0.162], [0.05, 0.168], [0.0, 0.16]], s, fabric, ghost)
			FurnitureModels._sphere(root, 0.014, s + Vector3(0, 0.163, 0), fabric.darkened(0.3), ghost)
			Shapes.wrap(root, 0.225, 2.2, 0.28, 0.03, away, s, wood, ghost, 0.35, 0.03)
			Shapes.wrap(root, 0.195, 1.2, 0.12, 0.05, away, s + Vector3(0, 0.15, 0), fabric.lightened(0.1), ghost, 0.2)
		_:
			# Pino: asiento redondeado con cojín y respaldo de listones con copete curvo.
			var wood := FurnitureModels._c("madera", FurnitureModels.LIGHT_WOOD)
			var cushion := FurnitureModels._c("tela", FurnitureModels.CUSHION)
			var dark := FurnitureModels._c("borde", FurnitureModels.WOOD)
			legs.call(dark, 0.14, 0.13, 0.03, 0.018)
			for a in [-1.0, 1.0]:
				FurnitureModels._rod(root, at.call(a * 0.147, 0.06, -0.147), at.call(a * 0.147, 0.06, 0.147), 0.01, dark, ghost)
			Shapes.pad(root, Vector3(0.39, 0.035, 0.39), 0.1, 0.015, s + Vector3(0, 0.145, 0), wood, ghost)
			Shapes.pad(root, Vector3(0.33, 0.03, 0.33), 0.1, 0.014, at.call(0, 0.172, -0.01), cushion, ghost, 0.016)
			for a in [-1.0, 1.0]:
				Shapes.tube(root, [at.call(a * 0.155, 0.14, 0.15), at.call(a * 0.165, 0.36, 0.17), at.call(a * 0.165, 0.57, 0.205)], 0.018, dark, ghost)
			for k in 3:
				FurnitureModels._rod(root, at.call((k - 1) * 0.075, 0.15, 0.17), at.call((k - 1) * 0.08, 0.56, 0.215), 0.011, wood, ghost)
			Shapes.wrap(root, 0.4, 0.95, 0.09, 0.035, away, at.call(0, 0.53, -0.185), dark, ghost, 0.3, 0.1)
