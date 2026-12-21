class_name KitchenModels
extends RefCounted
## Equipo de cocina y de despensa, con las piezas de FurnitureModels y las curvas de Shapes.
## Sin girar, el frente (mandos, tiradores) mira a +z y la espalda va hacia -z. Los aparatos
## ocupan casi toda la casilla: puestos en fila parecen una sola línea de cocina.

const STEEL := Color("c7ccd1")
const BRIGHT := Color("dfe3e6")
const DARK := Color("3d4248")
const BLACK := Color("2a2d34")
const HANDLE := Color("90a4ae")
const CHROME := Color("b0bec5")


## Construye el estilo `style` en `root`. false si no es de este catálogo.
static func build(root: Node3D, style: String, ghost: bool) -> bool:
	match style:
		"fogon":
			_stove_body(root, 2, ghost)
			_burner(root, Vector3(-0.21, 0.81, 0.02), 0.13, ghost)
			_burner(root, Vector3(0.21, 0.81, 0.02), 0.13, ghost)
			_pot(root, Vector3(-0.21, 0.835, 0.02), ghost)
			_pan(root, Vector3(0.21, 0.835, 0.02), ghost)
			# Campana encima, estrechándose hacia el tubo.
			_hood(root, Vector3(0, 1.45, -0.05), 0.82, ghost)
		"fogon_4":
			_stove_body(root, 4, ghost)
			for x in [-0.21, 0.21]:
				for z in [-0.18, 0.2]:
					_burner(root, Vector3(x, 0.81, z), 0.12, ghost)
			_pot(root, Vector3(-0.21, 0.835, -0.18), ghost)
			Shapes.lathe(root, [[0.14, 0.0], [0.14, 0.012], [0.1, 0.03], [0.02, 0.04], [0.03, 0.06], [0.0, 0.065]], Vector3(-0.21, 0.985, -0.18), Color("9aa2a9"), ghost)
			_pan(root, Vector3(0.21, 0.835, 0.2), ghost)
		"horno":
			_body(root, 0.95, STEEL, ghost)
			# Puerta con ventana de esquinas redondas, luz dentro y tirador de tubo.
			Shapes.panel(root, Vector3(0.78, 0.56, 0.03), 0.07, 0.012, Vector3(0, 0.41, 0.455), BRIGHT, ghost)
			Shapes.panel(root, Vector3(0.58, 0.34, 0.02), 0.09, 0.008, Vector3(0, 0.38, 0.467), BLACK, ghost)
			FurnitureModels._glow(Shapes.panel(root, Vector3(0.44, 0.05, 0.01), 0.024, 0.004, Vector3(0, 0.27, 0.476), Color("ffb74d"), ghost), ghost)
			_handle(root, Vector3(0, 0.62, 0.462), 0.56, true, ghost)
			for x in [-0.28, 0.28]:
				_knob(root, Vector3(x, 0.82, 0.46), 0.045, ghost)
			Shapes.panel(root, Vector3(0.24, 0.09, 0.02), 0.03, 0.006, Vector3(0, 0.82, 0.462), BLACK, ghost)
			FurnitureModels._glow(FurnitureModels._box(root, Vector3(0.12, 0.03, 0.004), Vector3(0, 0.82, 0.474), Color("ffb74d"), ghost), ghost)
			# Una bandeja con panecillos recién hechos.
			Shapes.pad(root, Vector3(0.52, 0.025, 0.36), 0.05, 0.01, Vector3(0, 0.965, 0.0), DARK, ghost)
			for k in 6:
				var bun := FurnitureModels._sphere(root, 0.06, Vector3(-0.16 + (k % 3) * 0.16, 0.985, -0.08 + (k / 3) * 0.16), Color("d9a45a"), ghost)
				bun.scale = Vector3(1.1, 0.7, 1.0)
		"plancha":
			_body(root, 0.78, DARK, ghost)
			Shapes.pad(root, Vector3(0.92, 0.05, 0.88), 0.07, 0.015, Vector3(0, 0.8, -0.02), STEEL, ghost)
			# Media plancha lisa y media parrilla de varillas, con unos filetes.
			Shapes.pad(root, Vector3(0.4, 0.02, 0.68), 0.05, 0.006, Vector3(-0.21, 0.83, -0.02), BLACK, ghost)
			Shapes.pad(root, Vector3(0.4, 0.01, 0.68), 0.05, 0.004, Vector3(0.21, 0.826, -0.02), Color("22262b"), ghost)
			for k in 6:
				FurnitureModels._rod(root, Vector3(0.05 + k * 0.064, 0.842, -0.34), Vector3(0.05 + k * 0.064, 0.842, 0.3), 0.012, Color("5b6168"), ghost)
			for k in 3:
				var steak := Shapes.pad(root, Vector3(0.17, 0.035, 0.12), 0.05, 0.015, Vector3([-0.25, -0.16, 0.2][k], 0.858 if k < 2 else 0.87, [-0.18, 0.12, 0.02][k]), Color("8a4a30"), ghost)
				steak.rotation.y = 0.5 - k * 0.6
			for x in [-0.27, 0.0, 0.27]:
				_knob(root, Vector3(x, 0.64, 0.46), 0.05, ghost)
			Shapes.panel(root, Vector3(0.72, 0.34, 0.02), 0.05, 0.008, Vector3(0, 0.33, 0.46), BLACK, ghost)
			_handle(root, Vector3(0, 0.44, 0.462), 0.46, true, ghost)
		"nevera":
			# Armario de acero de cantos redondos, dos puertas abombadas y patas.
			for x in [-0.34, 0.34]:
				for z in [-0.32, 0.32]:
					FurnitureModels._cyl(root, 0.035, 0.03, 0.08, Vector3(x, 0.04, z), BLACK, ghost)
			Shapes.pad(root, Vector3(0.9, 1.66, 0.82), 0.1, 0.05, Vector3(0, 0.89, -0.03), Color("e9ecef"), ghost)
			Shapes.panel(root, Vector3(0.82, 0.98, 0.06), 0.08, 0.025, Vector3(0, 1.17, 0.39), BRIGHT, ghost, 0.01)
			Shapes.panel(root, Vector3(0.82, 0.5, 0.06), 0.08, 0.025, Vector3(0, 0.4, 0.39), BRIGHT, ghost, 0.01)
			_handle(root, Vector3(-0.3, 1.1, 0.425), 0.42, false, ghost)
			_handle(root, Vector3(0, 0.57, 0.425), 0.42, true, ghost)
			Shapes.panel(root, Vector3(0.16, 0.08, 0.015), 0.025, 0.005, Vector3(0.24, 1.52, 0.435), BLACK, ghost)
			FurnitureModels._glow(FurnitureModels._box(root, Vector3(0.09, 0.03, 0.004), Vector3(0.24, 1.52, 0.445), Color("81d4fa"), ghost), ghost)
		"mesa_acero":
			Shapes.pad(root, Vector3(0.94, 0.05, 0.92), 0.08, 0.018, Vector3(0, 0.85, 0), BRIGHT, ghost)
			Shapes.pad(root, Vector3(0.84, 0.025, 0.82), 0.06, 0.01, Vector3(0, 0.28, 0), STEEL, ghost)
			for corner in [Vector3(-0.38, 0, -0.37), Vector3(0.38, 0, -0.37), Vector3(-0.38, 0, 0.37), Vector3(0.38, 0, 0.37)]:
				Shapes.lathe(root, [[0.018, 0.0], [0.032, 0.02], [0.026, 0.05], [0.026, 0.83]], corner, HANDLE, ghost)
			# Tabla de cortar con cuchillo y verduras, un bol y ollas en la balda.
			Shapes.pad(root, Vector3(0.4, 0.025, 0.28), 0.05, 0.01, Vector3(-0.12, 0.888, 0.14), Color("a0673a"), ghost)
			var blade := Shapes.pad(root, Vector3(0.18, 0.006, 0.035), 0.016, 0.002, Vector3(0.0, 0.904, 0.17), BRIGHT, ghost)
			blade.rotation.y = 0.5
			FurnitureModels._rod(root, Vector3(-0.08, 0.907, 0.213), Vector3(-0.16, 0.907, 0.257), 0.011, BLACK, ghost)
			for k in 3:
				FurnitureModels._sphere(root, 0.04, Vector3(-0.24 + k * 0.075, 0.935, 0.08 + (k % 2) * 0.05), [Color("d1342f"), Color("d1342f"), Color("66a182")][k], ghost)
			_bowl(root, Vector3(0.22, 0.875, -0.18), 0.15, BRIGHT, Color("8cc063"), ghost)
			_pot(root, Vector3(-0.18, 0.293, 0.05), ghost)
			_bowl(root, Vector3(0.2, 0.293, 0.02), 0.15, STEEL, STEEL.darkened(0.2), ghost)
		"fregadero":
			_body(root, 0.8, STEEL, ghost)
			Shapes.pad(root, Vector3(0.94, 0.05, 0.92), 0.08, 0.018, Vector3(0, 0.825, 0), BRIGHT, ghost)
			# Seno de esquinas redondas con agua y espuma, y grifo de cuello de cisne.
			Shapes.pad(root, Vector3(0.62, 0.012, 0.5), 0.13, 0.005, Vector3(-0.08, 0.853, 0.08), CHROME, ghost)
			Shapes.pad(root, Vector3(0.55, 0.01, 0.43), 0.11, 0.004, Vector3(-0.08, 0.857, 0.08), Color("5f8ea3"), ghost)
			for k in 5:
				FurnitureModels._sphere(root, 0.035 + 0.012 * (k % 2), Vector3(-0.22 + k * 0.055, 0.86, 0.17 - (k % 3) * 0.05), Color("fafafa"), ghost)
			Shapes.lathe(root, [[0.05, 0.0], [0.045, 0.015], [0.024, 0.03], [0.02, 0.07]], Vector3(-0.08, 0.85, -0.3), CHROME, ghost)
			Shapes.tube(root, [Vector3(-0.08, 0.9, -0.3), Vector3(-0.08, 1.12, -0.3), Vector3(-0.08, 1.22, -0.23), Vector3(-0.08, 1.21, -0.12), Vector3(-0.08, 1.1, -0.08)], 0.02, CHROME, ghost)
			FurnitureModels._rod(root, Vector3(-0.08, 0.92, -0.3), Vector3(0.03, 0.96, -0.3), 0.012, CHROME, ghost)
			# Platos escurriendo.
			for k in 4:
				var plate := FurnitureModels._cyl(root, 0.11, 0.11, 0.012, Vector3(0.34, 0.95, -0.24 + k * 0.08), Color("fafafa"), ghost)
				plate.rotation.x = PI / 2.0 - 0.2
			for x in [-0.215, 0.215]:
				Shapes.panel(root, Vector3(0.4, 0.58, 0.025), 0.05, 0.01, Vector3(x, 0.41, 0.452), BRIGHT, ghost)
				_handle(root, Vector3(x * 0.35, 0.52, 0.462), 0.16, false, ghost)
		"lavavajillas":
			_body(root, 0.9, BRIGHT, ghost)
			Shapes.panel(root, Vector3(0.82, 0.6, 0.04), 0.07, 0.016, Vector3(0, 0.38, 0.452), STEEL, ghost, 0.008)
			_handle(root, Vector3(0, 0.6, 0.468), 0.56, true, ghost)
			Shapes.panel(root, Vector3(0.82, 0.12, 0.03), 0.04, 0.01, Vector3(0, 0.77, 0.455), BLACK, ghost)
			_knob(root, Vector3(-0.28, 0.77, 0.468), 0.035, ghost)
			FurnitureModels._glow(FurnitureModels._sphere(root, 0.018, Vector3(0.28, 0.77, 0.47), Color("81c784"), ghost), ghost)
			# Copas y platos limpios encima.
			for k in 5:
				FurnitureModels._cyl(root, 0.13, 0.12, 0.014, Vector3(-0.2, 0.918 + k * 0.017, -0.05), Color("fafafa"), ghost)
			for k in 4:
				_glass(root, Vector3(0.1 + (k % 2) * 0.13, 0.905, -0.14 + (k / 2) * 0.14), ghost)
		"campana":
			# Cuelga del techo sobre los fogones; la gente pasa por debajo.
			_hood(root, Vector3(0, 1.42, 0), 0.95, ghost)
		"pase":
			# Mostrador de acero con encimera de mármol: los platos salen hacia el frente.
			Shapes.pad(root, Vector3(0.96, 0.86, 0.7), 0.05, 0.015, Vector3(0, 0.43, -0.1), STEEL, ghost)
			Shapes.panel(root, Vector3(0.8, 0.56, 0.02), 0.08, 0.008, Vector3(0, 0.46, 0.252), BRIGHT, ghost)
			Shapes.pad(root, Vector3(1.0, 0.05, 0.86), 0.06, 0.02, Vector3(0, 0.885, -0.03), Color("f5f3ee"), ghost)
			# Dos campanas de calor colgadas de un arco de tubo.
			Shapes.tube(root, [Vector3(-0.42, 0.9, -0.36), Vector3(-0.42, 1.36, -0.36), Vector3(-0.36, 1.48, -0.33), Vector3(-0.2, 1.52, -0.28), Vector3(0.2, 1.52, -0.28), Vector3(0.36, 1.48, -0.33), Vector3(0.42, 1.36, -0.36), Vector3(0.42, 0.9, -0.36)], 0.018, HANDLE, ghost)
			for k in 2:
				var x := -0.2 + k * 0.4
				FurnitureModels._cyl(root, 0.008, 0.008, 0.12, Vector3(x, 1.46, -0.28), HANDLE, ghost)
				Shapes.lathe(root, [[0.12, 0.0], [0.115, 0.03], [0.07, 0.09], [0.025, 0.12]], Vector3(x, 1.3, -0.28), Color("c9a15a"), ghost)
				FurnitureModels._glow(FurnitureModels._sphere(root, 0.05, Vector3(x, 1.3, -0.28), Color("ffb36b"), ghost), ghost)
				Shapes.lathe(root, [[0.06, 0.0], [0.13, 0.018], [0.14, 0.028], [0.09, 0.018], [0.0, 0.016]], Vector3(x, 0.91, -0.06), Color("f3efe7"), ghost)
				var food := FurnitureModels._sphere(root, 0.06, Vector3(x, 0.94, -0.06), [Color("e2a35a"), Color("7fb069")][k], ghost)
				food.scale.y = 0.7
				FurnitureModels._sphere(root, 0.025, Vector3(x + 0.05, 0.945, -0.03), Color("d1342f"), ghost)
			# Timbre para avisar a los camareros.
			Shapes.lathe(root, [[0.045, 0.0], [0.045, 0.01], [0.038, 0.03], [0.01, 0.045], [0.008, 0.055]], Vector3(0, 0.91, 0.24), Color("c9a15a"), ghost)
			if not ghost:
				FurnitureModels._light(root, Vector3(0, 1.25, -0.1), 1.6, 0.5)
		"cafetera":
			_coffee(root, ghost)
		"despensa":
			_pantry(root, ghost)
		_:
			return false
	return true


# --- Piezas que se repiten -------------------------------------------------------------------

## Cuerpo de un aparato: zócalo metido y mueble de cantos suaves de `height` de alto.
static func _body(root: Node3D, height: float, color: Color, ghost: bool) -> void:
	Shapes.pad(root, Vector3(0.84, 0.08, 0.8), 0.05, 0.01, Vector3(0, 0.04, -0.03), BLACK, ghost)
	Shapes.pad(root, Vector3(0.94, height - 0.06, 0.9), 0.07, 0.02, Vector3(0, height / 2.0 + 0.03, 0), color, ghost)


## Fogón: cuerpo, encimera de acero, puerta de horno pequeña y un mando por fuego.
static func _stove_body(root: Node3D, knobs: int, ghost: bool) -> void:
	_body(root, 0.78, DARK, ghost)
	Shapes.pad(root, Vector3(0.94, 0.035, 0.92), 0.07, 0.014, Vector3(0, 0.79, 0), STEEL, ghost)
	for k in knobs:
		_knob(root, Vector3((k - (knobs - 1) / 2.0) * (0.17 if knobs > 2 else 0.4), 0.68, 0.455), 0.04, ghost)
	Shapes.panel(root, Vector3(0.74, 0.42, 0.025), 0.07, 0.01, Vector3(0, 0.36, 0.455), BLACK, ghost)
	Shapes.panel(root, Vector3(0.5, 0.2, 0.01), 0.07, 0.004, Vector3(0, 0.32, 0.47), Color("5b4034"), ghost)
	_handle(root, Vector3(0, 0.51, 0.462), 0.54, true, ghost)


static func _burner(root: Node3D, at: Vector3, radius: float, ghost: bool) -> void:
	FurnitureModels._cyl(root, radius * 1.15, radius * 1.15, 0.006, at, BLACK, ghost)
	var fire := FurnitureModels._ring(root, radius * 0.72, 0.014, at + Vector3(0, 0.008, 0), Color("e2553b"), ghost)
	if not ghost:
		FurnitureModels._shine(fire, Color("ff5a2a"), 0.8)
	for k in 2:
		FurnitureModels._box(root, Vector3(radius * 2.1, 0.012, 0.014), at + Vector3(0, 0.018, 0), BLACK, ghost).rotation.y = k * PI / 2.0 + PI / 4.0


static func _pot(root: Node3D, at: Vector3, ghost: bool) -> void:
	Shapes.lathe(root, [[0.11, 0.0], [0.13, 0.015], [0.132, 0.15], [0.14, 0.158], [0.125, 0.158], [0.12, 0.12], [0.0, 0.12]], at, Color("b8bec4"), ghost)
	FurnitureModels._cyl(root, 0.119, 0.119, 0.004, at + Vector3(0, 0.125, 0), Color("d9772f"), ghost)
	for x in [-1.0, 1.0]:
		Shapes.tube(root, [at + Vector3(x * 0.13, 0.12, -0.035), at + Vector3(x * 0.165, 0.122, -0.02), at + Vector3(x * 0.165, 0.122, 0.02), at + Vector3(x * 0.13, 0.12, 0.035)], 0.009, BLACK, ghost)


static func _pan(root: Node3D, at: Vector3, ghost: bool) -> void:
	Shapes.lathe(root, [[0.1, 0.0], [0.14, 0.04], [0.145, 0.045], [0.13, 0.04], [0.1, 0.012], [0.0, 0.012]], at, BLACK, ghost)
	Shapes.tube(root, [at + Vector3(0.05, 0.035, 0.125), at + Vector3(0.08, 0.055, 0.19), at + Vector3(0.11, 0.06, 0.26)], 0.013, BLACK, ghost)
	# Un huevo frito.
	var white := FurnitureModels._sphere(root, 0.06, at + Vector3(-0.01, 0.014, 0), Color("fafafa"), ghost)
	white.scale = Vector3(1.1, 0.15, 0.9)
	FurnitureModels._sphere(root, 0.024, at + Vector3(0, 0.02, 0), Color("ffb400"), ghost).scale.y = 0.7


static func _bowl(root: Node3D, at: Vector3, radius: float, color: Color, content: Color, ghost: bool) -> void:
	Shapes.lathe(root, [[radius * 0.45, 0.0], [radius * 0.8, radius * 0.3], [radius, radius * 0.7], [radius * 0.94, radius * 0.7], [radius * 0.8, radius * 0.5]], at, color, ghost)
	FurnitureModels._sphere(root, radius * 0.86, at + Vector3(0, radius * 0.52, 0), content, ghost).scale.y = 0.3


static func _glass(root: Node3D, at: Vector3, ghost: bool) -> void:
	Shapes.lathe(root, [[0.032, 0.0], [0.03, 0.006], [0.006, 0.012], [0.006, 0.06], [0.03, 0.08], [0.038, 0.11], [0.032, 0.145]], at, Color(0.85, 0.93, 1.0, 0.6), ghost)


static func _knob(root: Node3D, at: Vector3, radius: float, ghost: bool) -> void:
	var m := Shapes.lathe(root, [[radius, 0.0], [radius, 0.012], [radius * 0.72, 0.02], [radius * 0.66, 0.045], [radius * 0.5, 0.05]], at, CHROME, ghost)
	m.rotation.x = PI / 2.0
	FurnitureModels._box(root, Vector3(0.007, radius * 0.9, 0.004), at + Vector3(0, radius * 0.2, 0.051), BLACK, ghost)


## Tirador de tubo doblado, tumbado o de pie, que sobresale del frente.
static func _handle(root: Node3D, at: Vector3, length: float, flat: bool, ghost: bool) -> void:
	var dir := Vector3.RIGHT if flat else Vector3.UP
	var h := length / 2.0
	var out := Vector3(0, 0, 0.032)
	Shapes.tube(root, [at - dir * h, at - dir * (h - 0.015) + out, at - dir * (h - 0.06) + out, at + dir * (h - 0.06) + out, at + dir * (h - 0.015) + out, at + dir * h], 0.014, HANDLE, ghost)


## Campana de extracción: faldón de esquinas redondas que se estrecha hasta el tubo.
static func _hood(root: Node3D, at: Vector3, width: float, ghost: bool) -> void:
	var mesh := FurnitureModels._mesh("campana%.2f" % width, func():
		var rings := []
		for step in [[1.0, 0.0], [1.0, 0.1], [1.0, 0.1], [0.72, 0.17], [0.45, 0.27], [0.32, 0.4]]:
			var ring := []
			for p in Shapes.outline(width * step[0], width * step[0], 0.12 * step[0], 4):
				ring.append(Vector3(p.x, step[1], p.y))
			rings.append(ring)
		return Shapes.sweep(rings))
	FurnitureModels._add(root, mesh, at, STEEL, ghost)
	FurnitureModels._cyl(root, 0.14, 0.14, 0.6, at + Vector3(0, 0.68, 0), Color("aab1b7"), ghost)
	FurnitureModels._ring(root, 0.14, 0.012, at + Vector3(0, 0.6, 0), HANDLE, ghost)


static func _coffee(root: Node3D, ghost: bool) -> void:
	# Mueble bajo con la cafetera de brazos encima, tazas y un molinillo.
	_body(root, 0.82, BRIGHT, ghost)
	for x in [-0.215, 0.215]:
		Shapes.panel(root, Vector3(0.4, 0.56, 0.025), 0.05, 0.01, Vector3(x, 0.42, 0.452), Color("e9ecef"), ghost)
		_handle(root, Vector3(x * 0.35, 0.54, 0.462), 0.16, false, ghost)
	Shapes.pad(root, Vector3(0.96, 0.045, 0.94), 0.08, 0.018, Vector3(0, 0.84, 0), Color("f5f3ee"), ghost)
	_coffee_machine(root, Vector3(0.1, 0.862, -0.14), ghost)
	# Molinillo con su tolva de granos.
	Shapes.lathe(root, [[0.07, 0.0], [0.07, 0.04], [0.05, 0.06], [0.055, 0.2]], Vector3(-0.32, 0.862, -0.16), BLACK, ghost)
	Shapes.lathe(root, [[0.03, 0.0], [0.075, 0.09], [0.075, 0.13], [0.03, 0.145]], Vector3(-0.32, 1.06, -0.16), Color("6b3e26"), ghost)
	# Dos tazas servidas con su plato.
	for k in 2:
		var at := Vector3(-0.34 + k * 0.16, 0.864, 0.22 + k * 0.06)
		Shapes.lathe(root, [[0.04, 0.0], [0.066, 0.01], [0.0, 0.01]], at, Color("fafafa"), ghost)
		Shapes.lathe(root, [[0.02, 0.01], [0.036, 0.03], [0.04, 0.06], [0.034, 0.055]], at, Color("fafafa"), ghost)
		FurnitureModels._cyl(root, 0.034, 0.034, 0.004, at + Vector3(0, 0.053, 0), Color("6b3e26"), ghost)


## La cafetera de brazos sola, con las tazas encima. `c` = centro de su base.
static func _coffee_machine(root: Node3D, c: Vector3, ghost: bool) -> void:
	Shapes.pad(root, Vector3(0.5, 0.06, 0.42), 0.07, 0.02, c + Vector3(0, 0.03, 0.02), BLACK, ghost)
	Shapes.pad(root, Vector3(0.46, 0.2, 0.2), 0.05, 0.02, c + Vector3(0, 0.15, -0.09), Color("8e3b46"), ghost)
	Shapes.pad(root, Vector3(0.52, 0.15, 0.4), 0.09, 0.04, c + Vector3(0, 0.32, 0), Color("8e3b46"), ghost)
	Shapes.pad(root, Vector3(0.48, 0.02, 0.36), 0.08, 0.008, c + Vector3(0, 0.4, 0), CHROME, ghost)
	for x in [-0.11, 0.11]:
		FurnitureModels._cyl(root, 0.04, 0.035, 0.05, c + Vector3(x, 0.225, 0.1), CHROME, ghost)
		FurnitureModels._rod(root, c + Vector3(x, 0.215, 0.13), c + Vector3(x, 0.2, 0.26), 0.013, BLACK, ghost)
		Shapes.lathe(root, [[0.02, 0.0], [0.034, 0.02], [0.036, 0.05]], c + Vector3(x, 0.062, 0.1), Color("fafafa"), ghost)
	Shapes.tube(root, [c + Vector3(-0.24, 0.27, 0.12), c + Vector3(-0.27, 0.22, 0.18), c + Vector3(-0.26, 0.1, 0.19)], 0.008, CHROME, ghost)
	var dial := Shapes.lathe(root, [[0.035, 0.0], [0.035, 0.01], [0.028, 0.014]], c + Vector3(0, 0.32, 0.198), Color("fafafa"), ghost)
	dial.rotation.x = PI / 2.0
	FurnitureModels._glow(FurnitureModels._sphere(root, 0.014, c + Vector3(0.16, 0.32, 0.2), Color("ef5350"), ghost), ghost)
	for k in 4:
		Shapes.lathe(root, [[0.022, 0.0], [0.036, 0.022], [0.038, 0.05]], c + Vector3(-0.15 + k * 0.1, 0.41, -0.03 + (k % 2) * 0.07), Color("fafafa"), ghost)


static func _pantry(root: Node3D, ghost: bool) -> void:
	# Estantería de tubo con sacos, botes, cestas de fruta y cajas, contra la pared del fondo.
	var metal := Color("9aa4ad")
	for corner in [Vector3(-0.44, 0, -0.38), Vector3(0.44, 0, -0.38), Vector3(-0.44, 0, 0.1), Vector3(0.44, 0, 0.1)]:
		FurnitureModels._cyl(root, 0.02, 0.02, 1.5, corner + Vector3(0, 0.75, 0), metal, ghost)
		FurnitureModels._sphere(root, 0.03, corner + Vector3(0, 1.51, 0), metal, ghost)
	for shelf in 4:
		Shapes.pad(root, Vector3(0.94, 0.03, 0.54), 0.05, 0.012, Vector3(0, 0.08 + shelf * 0.44, -0.14), metal.lightened(0.15), ghost)
	# Abajo: sacos de harina y patatas, atados.
	for k in 2:
		var at := Vector3(-0.22 + k * 0.43, 0.095, -0.13)
		var sack := Shapes.lathe(root, [[0.14, 0.0], [0.19, 0.05], [0.185, 0.15], [0.1, 0.23], [0.045, 0.26], [0.075, 0.31]], at, [Color("e8d9c0"), Color("c49a6c")][k], ghost)
		sack.rotation.y = k * 0.7
		FurnitureModels._ring(root, 0.05, 0.01, at + Vector3(0, 0.258, 0), Color("8a5a35"), ghost)
	# En medio: cesta de fruta y botes de conserva.
	Shapes.lathe(root, [[0.12, 0.0], [0.17, 0.06], [0.19, 0.12], [0.175, 0.12], [0.15, 0.09], [0.0, 0.09]], Vector3(-0.24, 0.535, -0.13), Color("c2a377"), ghost)
	for k in 6:
		var a := k * TAU / 5.0
		var r := 0.0 if k == 5 else 0.09
		FurnitureModels._sphere(root, 0.055, Vector3(-0.24 + cos(a) * r, 0.67 if k < 5 else 0.72, -0.13 + sin(a) * r), [Color("d1342f"), Color("ffb347"), Color("8cc063")][k % 3], ghost)
	for k in 4:
		var at := Vector3(0.1 + (k % 2) * 0.19, 0.535, -0.22 + (k / 2) * 0.2)
		Shapes.lathe(root, [[0.07, 0.0], [0.075, 0.02], [0.075, 0.14], [0.05, 0.175]], at, [Color("d1495b"), Color("66a182"), Color("e0a030"), Color("7a2e3a")][k], ghost)
		FurnitureModels._cyl(root, 0.056, 0.056, 0.025, at + Vector3(0, 0.185, 0), Color("c9a15a"), ghost)
	# Arriba: cajas de cartón y botellas de aceite.
	for k in 2:
		Shapes.pad(root, Vector3(0.26, 0.2 + k * 0.05, 0.32), 0.02, 0.008, Vector3(-0.3 + k * 0.3, 1.075 + k * 0.025, -0.14), [Color("d8b386"), Color("b5885a")][k], ghost)
		FurnitureModels._box(root, Vector3(0.05, 0.002, 0.32), Vector3(-0.3 + k * 0.3, 1.176 + k * 0.05, -0.14), Color("efe3c8"), ghost)
	for k in 3:
		Shapes.lathe(root, [[0.04, 0.0], [0.045, 0.02], [0.045, 0.15], [0.016, 0.2], [0.016, 0.25]], Vector3(0.24 + (k % 2) * 0.12, 0.975, -0.26 + k * 0.11), [Color("2e5e3a"), Color("c9a227"), Color("2e5e3a")][k], ghost)
	# Encima del todo: un cesto y un par de quesos.
	Shapes.lathe(root, [[0.13, 0.0], [0.17, 0.1], [0.16, 0.13], [0.0, 0.12]], Vector3(-0.22, 1.415, -0.14), Color("c2a377"), ghost)
	Shapes.lathe(root, [[0.13, 0.0], [0.145, 0.03], [0.145, 0.06], [0.13, 0.09]], Vector3(0.22, 1.415, -0.14), Color("ffd166"), ghost)
