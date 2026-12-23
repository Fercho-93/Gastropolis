class_name RoomModels
extends RefCounted
## Equipo de las habitaciones: baños, ropero, barra de bar y despacho, con las piezas de
## FurnitureModels y las curvas de Shapes. Sin girar, el frente mira a +z.

const PORCELAIN := Color("f4f6f7")
const CHROME := Color("b0bec5")
const BLACK := Color("2a2d34")
## La banqueta de la barra mide 0,70 frente a los 0,19 de una silla de comedor.
const STOOL_RISE := 0.51
## Acercamos el taburete y a su ocupante al borde libre de la encimera.
const STOOL_INSET := 0.19
const COUNTER_TOP := 0.945


## El tirador solo hace falta al principio. Juntar módulos en una misma fila reparte
## la vajilla y las tapas automáticamente, incluso tras girar o quitar un tramo.
static func bar_styles(layout: RestaurantLayout) -> Dictionary:
	var rotations := {}
	for item in layout.furniture:
		if item["tipo"] == "barra_bar":
			rotations[item["celda"]] = item["rot"]
	var styles := {}
	for cell: Vector2i in rotations:
		var rot: int = rotations[cell]
		var side := RestaurantLayout.rotate_cell(Vector2i.RIGHT, rot)
		var first: bool = rotations.get(cell - side) != rot or layout.wall_between(cell, cell - side)
		var last: bool = rotations.get(cell + side) != rot or layout.wall_between(cell, cell + side)
		if first and last:
			styles[cell] = "barra_corta"
		elif not first:
			styles[cell] = "barra_tapas" if last else "barra_vajilla"
		# Si se come por un costado o por detrás, deja libres los cuatro bordes.
		var front := RestaurantLayout.rotate_cell(Vector2i.DOWN, rot)
		for side_seat in [cell - side, cell + side, cell - front]:
			if layout.stools.has(side_seat) and layout.counter_target(side_seat) == cell:
				styles[cell] = styles.get(cell, "barra_bar") + "_central"
				break
	return styles


## En los taburetes de espera sin encimera contigua se mira al tramo más cercano.
static func stool_targets(layout: RestaurantLayout) -> Dictionary:
	var targets := {}
	for room in layout.rooms_of("barra"):
		var counters := layout.furniture_in(room, "barra_bar")
		for stool in layout.furniture_in(room, "taburete"):
			var cell: Vector2i = stool["celda"]
			var target := layout.counter_target(cell)
			if target != RestaurantLayout.NONE:
				targets[cell] = target
				continue
			var best := INF
			for counter in counters:
				var distance := cell.distance_to(counter["celda"])
				if distance < best:
					best = distance
					targets[cell] = counter["celda"]
	return targets


## Construye el estilo `style` en `root`. false si no es de este catálogo.
static func build(root: Node3D, style: String, ghost: bool) -> bool:
	match style.trim_suffix("_central"):
		"inodoro":
			_toilet(root, ghost)
		"lavabo":
			_washbasin(root, ghost)
		"perchero":
			_coat_stand(root, ghost)
		"barra_bar", "barra_corta", "barra_tapas", "barra_vajilla":
			_bar_counter(root, style, ghost)
		"taburete":
			_stool(root, ghost)
		"ordenador":
			_desk(root, ghost)
		_:
			return BathroomModels.build(root, style, ghost)
	return true


static func _toilet(root: Node3D, ghost: bool) -> void:
	# Cisterna redondeada contra la pared, taza ovalada, tapa levantada y rollo de papel.
	Shapes.pad(root, Vector3(0.42, 0.34, 0.18), 0.07, 0.03, Vector3(0, 0.52, -0.38), PORCELAIN, ghost)
	Shapes.pad(root, Vector3(0.45, 0.04, 0.2), 0.08, 0.018, Vector3(0, 0.705, -0.38), PORCELAIN, ghost)
	Shapes.lathe(root, [[0.035, 0.0], [0.035, 0.008], [0.025, 0.014]], Vector3(0, 0.725, -0.38), CHROME, ghost)
	Shapes.pad(root, Vector3(0.24, 0.36, 0.22), 0.09, 0.03, Vector3(0, 0.2, -0.32), PORCELAIN, ghost)
	var bowl := Shapes.lathe(root, [[0.15, 0.0], [0.145, 0.03], [0.1, 0.11], [0.11, 0.19], [0.175, 0.3], [0.19, 0.37], [0.185, 0.385], [0.15, 0.385], [0.135, 0.35], [0.06, 0.26], [0.0, 0.25]], Vector3(0, 0, -0.08), PORCELAIN, ghost)
	bowl.scale.z = 1.25
	var water := FurnitureModels._cyl(root, 0.1, 0.1, 0.004, Vector3(0, 0.3, -0.08), Color("9ccbe0"), ghost)
	water.scale.z = 1.25
	var seat := FurnitureModels._ring(root, 0.165, 0.028, Vector3(0, 0.395, -0.08), Color("e6eaec"), ghost)
	seat.scale = Vector3(1.0, 0.7, 1.25)
	var lid := Shapes.panel(root, Vector3(0.37, 0.42, 0.025), 0.17, 0.01, Vector3(0, 0.62, -0.265), Color("e6eaec"), ghost)
	lid.rotation.x = PI / 2.0 - 0.1
	Shapes.tube(root, [Vector3(0.19, 0.56, -0.38), Vector3(0.25, 0.56, -0.38), Vector3(0.28, 0.5, -0.38), Vector3(0.4, 0.5, -0.38)], 0.009, CHROME, ghost)
	var roll := Shapes.lathe(root, [[0.055, -0.05], [0.055, 0.05]], Vector3(0.34, 0.5, -0.38), Color.WHITE, ghost)
	roll.rotation.z = PI / 2.0
	# Escobilla en su bote.
	Shapes.lathe(root, [[0.045, 0.0], [0.055, 0.05], [0.045, 0.13]], Vector3(-0.32, 0, -0.38), CHROME, ghost)
	FurnitureModels._cyl(root, 0.008, 0.008, 0.2, Vector3(-0.32, 0.22, -0.38), PORCELAIN, ghost)


static func _washbasin(root: Node3D, ghost: bool) -> void:
	# Mueble curvo de madera con lavabo de cuenco, grifo de caño alto y espejo redondo.
	var wood := FurnitureModels.WOOD
	Shapes.pad(root, Vector3(0.66, 0.06, 0.34), 0.1, 0.01, Vector3(0, 0.03, -0.27), wood.darkened(0.5), ghost)
	Shapes.pad(root, Vector3(0.74, 0.48, 0.42), 0.13, 0.02, Vector3(0, 0.3, -0.26), wood, ghost)
	for x in [-0.155, 0.155]:
		Shapes.panel(root, Vector3(0.28, 0.38, 0.02), 0.04, 0.008, Vector3(x, 0.3, -0.05), wood.lightened(0.18), ghost)
		FurnitureModels._sphere(root, 0.016, Vector3(x * 0.25, 0.34, -0.03), FurnitureModels.BRASS, ghost)
	Shapes.pad(root, Vector3(0.8, 0.045, 0.46), 0.15, 0.018, Vector3(0, 0.56, -0.26), Color("f5f3ee"), ghost)
	var basin := Shapes.lathe(root, [[0.09, 0.0], [0.15, 0.03], [0.195, 0.085], [0.205, 0.115], [0.192, 0.118], [0.165, 0.07], [0.09, 0.03], [0.0, 0.025]], Vector3(0, 0.58, -0.2), Color("fbfbfb"), ghost)
	basin.scale.z = 0.8
	Shapes.lathe(root, [[0.02, 0.0], [0.02, 0.004], [0.0, 0.006]], Vector3(0, 0.606, -0.2), CHROME, ghost)
	Shapes.lathe(root, [[0.032, 0.0], [0.028, 0.012], [0.016, 0.02]], Vector3(0, 0.58, -0.42), CHROME, ghost)
	Shapes.tube(root, [Vector3(0, 0.58, -0.42), Vector3(0, 0.76, -0.42), Vector3(0, 0.82, -0.38), Vector3(0, 0.81, -0.3), Vector3(0, 0.76, -0.27)], 0.015, CHROME, ghost)
	Shapes.lathe(root, [[0.032, 0.0], [0.036, 0.02], [0.034, 0.07], [0.012, 0.09], [0.012, 0.11]], Vector3(0.3, 0.58, -0.32), Color("7fb5a8"), ghost)
	Shapes.tube(root, [Vector3(0.3, 0.69, -0.32), Vector3(0.3, 0.71, -0.32), Vector3(0.3, 0.71, -0.28)], 0.007, CHROME, ghost, false)
	for k in 2:
		Shapes.pad(root, Vector3(0.15, 0.03, 0.1), 0.02, 0.013, Vector3(-0.29, 0.6 + k * 0.03, -0.32), [Color("f7f5ef"), Color("7fb5a8")][k], ghost)
	# Dos varillas sujetan el espejo a la encimera: no flota aunque no haya pared detrás.
	for x in [-0.16, 0.16]:
		FurnitureModels._rod(root, Vector3(x, 0.57, -0.472), Vector3(x, 0.92, -0.472), 0.011, FurnitureModels.BRASS, ghost)
	var frame := Shapes.lathe(root, [[0.27, 0.0], [0.285, 0.012], [0.27, 0.026]], Vector3(0, 1.13, -0.485), FurnitureModels.BRASS, ghost)
	frame.rotation.x = PI / 2.0
	var mirror := FurnitureModels._cyl(root, 0.255, 0.255, 0.006, Vector3(0, 1.13, -0.458), Color("c7e6f5"), ghost)
	mirror.rotation.x = PI / 2.0


static func _coat_stand(root: Node3D, ghost: bool) -> void:
	# Perchero de pie torneado, con ganchos curvos, abrigos, bufanda, sombrero y paraguas.
	var wood := FurnitureModels.DARK_WOOD
	for k in 4:
		var a := k * TAU / 4.0 + PI / 4.0
		var out := Vector3(sin(a), 0, cos(a))
		Shapes.tube(root, [Vector3(0, 0.22, 0), out * 0.09 + Vector3(0, 0.16, 0), out * 0.2 + Vector3(0, 0.04, 0), out * 0.27 + Vector3(0, 0.02, 0)], 0.022, wood, ghost)
	Shapes.lathe(root, [[0.02, 0.1], [0.045, 0.16], [0.03, 0.26], [0.024, 0.6], [0.04, 0.66], [0.024, 0.72], [0.022, 1.5], [0.045, 1.56], [0.025, 1.62], [0.045, 1.68], [0.0, 1.73]], Vector3.ZERO, wood, ghost)
	for i in 4:
		var a := i * TAU / 4.0 + PI / 4.0
		var out := Vector3(sin(a), 0, cos(a))
		Shapes.tube(root, [Vector3(0, 1.5, 0), out * 0.1 + Vector3(0, 1.48, 0), out * 0.17 + Vector3(0, 1.54, 0), out * 0.17 + Vector3(0, 1.62, 0)], 0.013, wood, ghost)
		if i == 3:
			continue
		# Abrigo colgado: hombros caídos, cuerpo que se abre hacia abajo y cuello.
		var coat: Color = [Color("4a6572"), Color("8e3b46"), Color("5a7d9a")][i]
		var body := Shapes.lathe(root, [[0.125, 0.0], [0.13, 0.02], [0.105, 0.3], [0.115, 0.5], [0.08, 0.58], [0.03, 0.62]], out * 0.19 + Vector3(0, 0.9, 0), coat, ghost)
		body.scale.z = 0.6
		body.rotation.y = a
		var side := Vector3(out.z, 0, -out.x)
		for s in [-1.0, 1.0]:
			Shapes.tube(root, [out * 0.19 + side * s * 0.08 + Vector3(0, 1.44, 0), out * 0.2 + side * s * 0.13 + Vector3(0, 1.3, 0), out * 0.21 + side * s * 0.14 + Vector3(0, 1.02, 0)], 0.034, coat.darkened(0.1), ghost)
		FurnitureModels._ring(root, 0.045, 0.02, out * 0.19 + Vector3(0, 1.51, 0), coat.darkened(0.25), ghost)
	var hook := Vector3(sin(-PI / 4.0), 0, cos(-PI / 4.0)) * 0.17
	Shapes.tube(root, [hook + Vector3(0.03, 1.12, 0.03), hook + Vector3(0.02, 1.5, 0.02), hook + Vector3(0, 1.56, 0), hook + Vector3(-0.03, 1.5, -0.02), hook + Vector3(-0.04, 1.2, -0.02)], 0.026, Color("d9a441"), ghost)
	Shapes.lathe(root, [[0.14, 0.0], [0.145, 0.006], [0.085, 0.014], [0.082, 0.08], [0.06, 0.1], [0.0, 0.094]], Vector3(0, 1.7, 0), BLACK, ghost)
	FurnitureModels._ring(root, 0.083, 0.008, Vector3(0, 1.722, 0), Color("8e3b46"), ghost)


static func _stool(root: Node3D, ghost: bool) -> void:
	# Taburete alto: patas curvas de madera, aro de latón para los pies y asiento mullido.
	var wood := FurnitureModels._c("madera", FurnitureModels.DARK_WOOD)
	var fabric := FurnitureModels._c("tela", FurnitureModels.VELVET)
	for i in 4:
		var a := i * TAU / 4.0 + PI / 4.0
		var dir := Vector3(sin(a), 0, cos(a))
		Shapes.tube(root, [dir * 0.1 + Vector3(0, 0.6, 0), dir * 0.135 + Vector3(0, 0.4, 0), dir * 0.165 + Vector3(0, 0.2, 0), dir * 0.215 + Vector3(0, 0.012, 0)], 0.021, wood, ghost)
	FurnitureModels._ring(root, 0.165, 0.013, Vector3(0, 0.2, 0), FurnitureModels.BRASS, ghost)
	Shapes.lathe(root, [[0.14, 0.585], [0.18, 0.6], [0.185, 0.625]], Vector3.ZERO, wood, ghost)
	Shapes.lathe(root, [[0.18, 0.62], [0.2, 0.645], [0.195, 0.675], [0.15, 0.7], [0.06, 0.706], [0.0, 0.7]], Vector3.ZERO, fabric, ghost)
	FurnitureModels._ring(root, 0.187, 0.009, Vector3(0, 0.625, 0), FurnitureModels.BRASS, ghost)
	FurnitureModels._sphere(root, 0.014, Vector3(0, 0.702, 0), FurnitureModels.BRASS, ghost)


## Módulo de barra de bar (una casilla; se ponen en fila). El frente, hacia +z, mira a los
## clientes: zócalo metido, cuarterón de esquinas redondas, columnillas torneadas, barandilla
## de latón y encimera de mármol con el canto en media caña; detrás, el tirador y los vasos.
static func _bar_counter(root: Node3D, style: String, ghost: bool) -> void:
	var wood := FurnitureModels._c("madera", FurnitureModels.DARK_WOOD)
	var stone := FurnitureModels._c("piedra", Color("ece6da"))
	FurnitureModels._box(root, Vector3(1.0, 0.1, 0.78), Vector3(0, 0.05, -0.08), wood.darkened(0.45), ghost)
	FurnitureModels._box(root, Vector3(1.0, 0.78, 0.8), Vector3(0, 0.49, -0.06), wood, ghost)
	# El frigorífico se abre por el lado de quien atiende la barra.
	var fridge := Node3D.new()
	fridge.rotation.y = PI
	fridge.position.z = -0.013
	root.add_child(fridge)
	KitchenModels._fridge_doors(fridge, 0.0, ghost)
	# Rejilla de acero de lado a lado, sin pantalla luminosa individual por tramo.
	for k in 4:
		FurnitureModels._box(fridge, Vector3(0.76, 0.009, 0.01), Vector3(0, 0.735 + k * 0.02, 0.452), KitchenModels.HANDLE, ghost)
	Shapes.panel(root, Vector3(0.74, 0.56, 0.035), 0.12, 0.016, Vector3(0, 0.5, 0.35), wood.lightened(0.12), ghost)
	Shapes.panel(root, Vector3(0.6, 0.42, 0.03), 0.1, 0.014, Vector3(0, 0.5, 0.365), wood.lightened(0.04), ghost, 0.012)
	# Media columnilla a cada lado: al juntar dos módulos queda una entera.
	for x in [-0.46, 0.46]:
		Shapes.lathe(root, [[0.045, 0.1], [0.045, 0.16], [0.028, 0.2], [0.04, 0.42], [0.03, 0.7], [0.028, 0.74], [0.045, 0.78], [0.045, 0.87]], Vector3(x, 0, 0.36), wood.lightened(0.06), ghost)
	# Encimera de mármol con canto redondo de latón y madera. Recta de lado a lado: así los
	# módulos en fila forman una sola encimera, sin juntas.
	FurnitureModels._box(root, Vector3(1.0, 0.04, 0.9), Vector3(0, 0.89, -0.02), Color("3a2416"), ghost)
	FurnitureModels._rod(root, Vector3(-0.5, 0.89, 0.43), Vector3(0.5, 0.89, 0.43), 0.02, Color("3a2416"), ghost)
	FurnitureModels._box(root, Vector3(1.0, 0.036, 0.92), Vector3(0, 0.927, 0.0), stone, ghost)
	FurnitureModels._rod(root, Vector3(-0.5, 0.927, 0.46), Vector3(0.5, 0.927, 0.46), 0.018, stone, ghost)
	# Barandilla de latón para los pies, con su soporte curvo.
	FurnitureModels._rod(root, Vector3(-0.5, 0.15, 0.47), Vector3(0.5, 0.15, 0.47), 0.022, FurnitureModels.BRASS, ghost)
	Shapes.tube(root, [Vector3(0, 0.24, 0.36), Vector3(0, 0.23, 0.42), Vector3(0, 0.15, 0.47)], 0.014, FurnitureModels.BRASS, ghost)
	var top := Node3D.new()
	top.name = "Encimera"
	root.add_child(top)
	if style.ends_with("_central"):
		top.scale = Vector3(0.5, 1, 0.54)
	elif style == "barra_corta":
		top.scale.z = 0.72
		top.position.z = -0.1
	_bar_top(top, style.trim_suffix("_central"), ghost)


static func _bar_top(root: Node3D, style: String, ghost: bool) -> void:
	if style in ["barra_tapas", "barra_corta"]:
		# En un solo tramo caben a la vez la vitrina delante y el tirador detrás.
		_tapas(root, 0.19 if style == "barra_corta" else -0.16, ghost)
		if style == "barra_tapas":
			return
	if style == "barra_vajilla":
		for k in 4:
			FurnitureModels._cyl(root, 0.12, 0.09, 0.018, Vector3(-0.24, 0.954 + k * 0.018, -0.18), PORCELAIN, ghost)
		KitchenModels._condiments(root, Vector3(0.12, 0.945, -0.26), ghost)
		return
	# Tirador de cerveza en arco con sus dos grifos, bandeja, jarra, vasos y botellas.
	# El tirador comparte el acabado de acero de la nevera y la bandeja.
	var steel := KitchenModels.BRIGHT
	for x in [-0.34, -0.1]:
		FurnitureModels._cyl(root, 0.02, 0.026, 0.16, Vector3(x, 1.02, -0.2), steel, ghost)
	Shapes.tube(root, [Vector3(-0.34, 1.08, -0.2), Vector3(-0.32, 1.15, -0.2), Vector3(-0.22, 1.18, -0.2), Vector3(-0.12, 1.15, -0.2), Vector3(-0.1, 1.08, -0.2)], 0.026, steel, ghost)
	for x in [-0.28, -0.16]:
		FurnitureModels._rod(root, Vector3(x, 1.16, -0.2), Vector3(x, 1.13, -0.27), 0.01, FurnitureModels.BRASS, ghost)
		Shapes.lathe(root, [[0.008, 0.0], [0.018, 0.04], [0.014, 0.08], [0.0, 0.09]], Vector3(x, 1.18, -0.21), Color("8e3b46"), ghost)
	Shapes.pad(root, Vector3(0.3, 0.014, 0.12), 0.04, 0.005, Vector3(-0.22, 0.952, -0.29), Color("90a4ae"), ghost)
	Shapes.lathe(root, [[0.036, 0.0], [0.034, 0.03], [0.04, 0.09]], Vector3(-0.28, 0.958, -0.29), Color("e0a030"), ghost)
	Shapes.lathe(root, [[0.04, 0.09], [0.042, 0.11], [0.02, 0.122], [0.0, 0.124]], Vector3(-0.28, 0.958, -0.29), Color("fafafa"), ghost)
	for k in 2:
		KitchenModels._glass(root, Vector3(0.1 + k * 0.1, 0.945, -0.24), ghost)
	for k in 2:
		Shapes.lathe(root, [[0.034, 0.0], [0.037, 0.02], [0.037, 0.13], [0.014, 0.18], [0.013, 0.24]], Vector3(0.31 + k * 0.09, 0.945, -0.32 + k * 0.05), [Color("2e5e3a"), Color("7a2e3a")][k], ghost)


## La vitrina queda fija. KitchenView coloca las raciones después de fundir el mueble,
## para poder retirarlas de una en una sin volver a generar la barra.
static func _tapas(root: Node3D, z: float, ghost: bool) -> void:
	Shapes.pad(root, Vector3(0.88, 0.035, 0.42), 0.048, 0.012, Vector3(0, 0.962, z), FurnitureModels.WOOD, ghost)
	for x in [-0.385, 0.385]:
		FurnitureModels._rod(root, Vector3(x, 0.98, z + 0.16), Vector3(x, 1.21, z + 0.16), 0.014, FurnitureModels.BRASS, ghost)
	var glass := Color(0.82, 0.95, 1.0, 0.28)
	FurnitureModels._box(root, Vector3(0.83, 0.23, 0.01), Vector3(0, 1.09, z + 0.18), glass, ghost)
	FurnitureModels._box(root, Vector3(0.84, 0.012, 0.38), Vector3(0, 1.21, z - 0.01), glass, ghost)
	var tray := Node3D.new()
	tray.name = "Vitrina"
	root.add_child(tray)
	for row in 2:
		for x in [-0.25, 0.0, 0.25]:
			var slot := Node3D.new()
			slot.position = Vector3(x, 0.98, z + 0.085 - 0.185 * row)
			slot.scale = Vector3.ONE * 0.8
			tray.add_child(slot)


static func _desk(root: Node3D, ghost: bool) -> void:
	# Escritorio de esquinas redondas mirando a la silla, que está en la casilla de uso (a la
	# izquierda, -x).
	var wood := FurnitureModels.WOOD
	Shapes.pad(root, Vector3(0.84, 0.045, 0.9), 0.14, 0.02, Vector3(0, 0.4675, 0), wood.lightened(0.15), ghost)
	for corner in [Vector3(-0.29, 0, -0.35), Vector3(0.31, 0, -0.35), Vector3(-0.29, 0, 0.35)]:
		FurnitureModels._rod(root, corner * 0.92 + Vector3(0, 0.45, 0), corner * 1.08, 0.022, FurnitureModels.DARK_WOOD, ghost)
	# Cajonera bajo el tablero.
	Shapes.pad(root, Vector3(0.42, 0.42, 0.28), 0.05, 0.015, Vector3(0.13, 0.235, 0.25), wood, ghost)
	for k in 3:
		var y := 0.1 + k * 0.13
		Shapes.pad(root, Vector3(0.02, 0.11, 0.24), 0.008, 0.008, Vector3(-0.08, y, 0.25), wood.lightened(0.12), ghost)
		FurnitureModels._sphere(root, 0.014, Vector3(-0.095, y, 0.25), FurnitureModels.BRASS, ghost)
	# Pantalla de esquinas redondas con pie, teclado, ratón, taza, papeles y flexo.
	var turned := Node3D.new()
	turned.rotation.y = -PI / 2.0
	root.add_child(turned)
	Shapes.panel(turned, Vector3(0.5, 0.31, 0.035), 0.035, 0.012, Vector3(0, 0.72, -0.16), BLACK, ghost)
	var screen := Shapes.panel(turned, Vector3(0.45, 0.26, 0.006), 0.022, 0.002, Vector3(0, 0.72, -0.141), Color("7fc8f0"), ghost)
	if not ghost:
		FurnitureModels._shine(screen, Color("7fc8f0"), 0.8)
	Shapes.tube(root, [Vector3(0.18, 0.68, 0), Vector3(0.21, 0.58, 0), Vector3(0.18, 0.495, 0)], 0.018, BLACK, ghost)
	Shapes.lathe(root, [[0.1, 0.0], [0.095, 0.01], [0.03, 0.016]], Vector3(0.18, 0.49, 0), BLACK, ghost)
	Shapes.pad(root, Vector3(0.13, 0.016, 0.34), 0.025, 0.006, Vector3(-0.13, 0.498, 0), Color("dfe3e8"), ghost)
	var mouse := FurnitureModels._sphere(root, 0.028, Vector3(-0.13, 0.495, 0.24), Color("dfe3e8"), ghost)
	mouse.scale = Vector3(1.3, 0.6, 1.0)
	Shapes.lathe(root, [[0.03, 0.0], [0.036, 0.01], [0.036, 0.08], [0.03, 0.08], [0.03, 0.065], [0.0, 0.065]], Vector3(-0.22, 0.49, -0.3), Color("d1495b"), ghost)
	Shapes.tube(root, [Vector3(-0.22, 0.555, -0.335), Vector3(-0.22, 0.55, -0.365), Vector3(-0.22, 0.515, -0.365), Vector3(-0.22, 0.51, -0.335)], 0.007, Color("d1495b"), ghost)
	var paper := FurnitureModels._box(root, Vector3(0.15, 0.006, 0.2), Vector3(-0.22, 0.493, 0.34), Color("fafafa"), ghost)
	paper.rotation.y = 0.2
	_office_chair(root, Vector3(-1, 0, 0), ghost)


static func _office_chair(root: Node3D, at: Vector3, ghost: bool) -> void:
	# Silla de oficina: base de cinco radios con ruedas, asiento mullido, respaldo que abraza
	# la espalda (mira a la mesa, hacia +x) y reposabrazos curvos.
	var fabric := Color("3f5f8a")
	for k in 5:
		var a := k * TAU / 5.0
		var out := Vector3(sin(a), 0, cos(a))
		Shapes.tube(root, [at + Vector3(0, 0.085, 0), at + out * 0.1 + Vector3(0, 0.075, 0), at + out * 0.21 + Vector3(0, 0.045, 0)], 0.015, BLACK, ghost)
		FurnitureModels._sphere(root, 0.024, at + out * 0.21 + Vector3(0, 0.024, 0), BLACK, ghost)
	FurnitureModels._cyl(root, 0.022, 0.028, 0.1, at + Vector3(0, 0.11, 0), CHROME, ghost)
	Shapes.pad(root, Vector3(0.4, 0.05, 0.42), 0.13, 0.024, at + Vector3(0, 0.175, 0), fabric, ghost, 0.02)
	Shapes.tube(root, [at + Vector3(-0.08, 0.15, 0), at + Vector3(-0.21, 0.16, 0), at + Vector3(-0.245, 0.24, 0), at + Vector3(-0.245, 0.36, 0)], 0.018, BLACK, ghost)
	Shapes.wrap(root, 0.27, 1.3, 0.42, 0.06, Vector3.LEFT, at + Vector3(0.06, 0.24, 0), fabric, ghost, 0.18, 0.1)
	for z in [-1.0, 1.0]:
		Shapes.tube(root, [at + Vector3(0.02, 0.16, z * 0.16), at + Vector3(0.0, 0.18, z * 0.235), at + Vector3(-0.02, 0.32, z * 0.24), at + Vector3(0.02, 0.35, z * 0.235), at + Vector3(0.12, 0.35, z * 0.22)], 0.015, BLACK, ghost)
