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


## Altura de trabajo de toda la línea: puestos en fila, los aparatos hacen una sola encimera.
const TOP := 0.88
const MARBLE := Color("f5f3ee")
const BRASS := Color("c9a15a")
const WHITE := Color("fafafa")


## Construye el estilo `style` en `root`. false si no es de este catálogo.
## Los aparatos van limpios y apagados: lo que se cuece, la lumbre y los platos los pone
## KitchenView según lo que se está cocinando de verdad.
static func build(root: Node3D, style: String, ghost: bool) -> bool:
	match style:
		"fogon":
			_stove_body(root, 2, ghost)
			for x in [-0.21, 0.21]:
				_burner(root, Vector3(x, TOP + 0.004, 0.04), 0.135, ghost)
			_back_shelf(root, ghost)
		"fogoncillo_bar":
			_bar_stove(root, ghost)
		"fogon_4":
			_stove_body(root, 4, ghost)
			for x in [-0.21, 0.21]:
				for z in [-0.17, 0.2]:
					_burner(root, Vector3(x, TOP + 0.004, z), 0.12, ghost)
			# Una olla grande, tapada, siempre a punto en el fuego de atrás.
			var stock := Vector3(-0.21, TOP + 0.03, -0.17)
			Shapes.lathe(root, [[0.12, 0.0], [0.14, 0.015], [0.142, 0.2], [0.15, 0.208], [0.13, 0.225], [0.03, 0.245], [0.02, 0.26], [0.034, 0.275], [0.0, 0.285]], stock, CHROME, ghost)
			for x in [-1.0, 1.0]:
				Shapes.tube(root, [stock + Vector3(x * 0.14, 0.16, -0.035), stock + Vector3(x * 0.175, 0.162, -0.02), stock + Vector3(x * 0.175, 0.162, 0.02), stock + Vector3(x * 0.14, 0.16, 0.035)], 0.009, BLACK, ghost)
		"horno":
			_body(root, TOP - 0.03, _enamel(), ghost)
			_worktop(root, BRIGHT, ghost)
			# Puerta con ventana de esquinas redondas y tirador de tubo.
			Shapes.panel(root, Vector3(0.8, 0.54, 0.03), 0.07, 0.012, Vector3(0, 0.4, 0.455), _enamel(BRIGHT, 0.07), ghost)
			Shapes.panel(root, Vector3(0.6, 0.34, 0.02), 0.09, 0.008, Vector3(0, 0.38, 0.467), BLACK, ghost)
			for y in [0.31, 0.4]:
				FurnitureModels._rod(root, Vector3(-0.25, y, 0.479), Vector3(0.25, y, 0.479), 0.005, HANDLE, ghost)
			_handle(root, Vector3(0, 0.615, 0.462), 0.58, true, ghost)
			for x in [-0.32, -0.2, 0.32]:
				_knob(root, Vector3(x, 0.755, 0.455), 0.036, ghost)
			Shapes.panel(root, Vector3(0.24, 0.085, 0.02), 0.03, 0.006, Vector3(0.06, 0.755, 0.458), BLACK, ghost)
			FurnitureModels._glow(FurnitureModels._box(root, Vector3(0.13, 0.03, 0.004), Vector3(0.06, 0.755, 0.47), Color("ffb74d"), ghost), ghost)
			# Encima, manoplas colgadas del peto y una rejilla con pan recién hecho.
			Shapes.pad(root, Vector3(0.46, 0.012, 0.28), 0.03, 0.004, Vector3(-0.12, TOP + 0.02, -0.16), HANDLE, ghost)
			for k in 3:
				var loaf := FurnitureModels._sphere(root, 0.07, Vector3(-0.25 + k * 0.13, TOP + 0.06, -0.16), Color("d39a4e"), ghost)
				loaf.scale = Vector3(0.75, 0.65, 1.5)
				for j in 2:
					FurnitureModels._box(root, Vector3(0.05, 0.006, 0.012), Vector3(-0.25 + k * 0.13, TOP + 0.104, -0.19 + j * 0.06), Color("f3dcae"), ghost).rotation.y = 0.5
			for k in 2:
				var mitt := Shapes.panel(root, Vector3(0.12, 0.17, 0.035), 0.055, 0.016, Vector3(0.22 + k * 0.13, TOP + 0.115, -0.4), Color("d1495b"), ghost)
				mitt.rotation.x -= 0.12
		"plancha":
			_body(root, TOP - 0.03, _enamel(DARK), ghost)
			_worktop(root, STEEL, ghost)
			# Media plancha lisa y media parrilla de varillas, con canal para la grasa.
			Shapes.pad(root, Vector3(0.42, 0.016, 0.66), 0.05, 0.006, Vector3(-0.22, TOP + 0.004, 0.03), BLACK, ghost)
			Shapes.pad(root, Vector3(0.42, 0.008, 0.66), 0.05, 0.003, Vector3(0.22, TOP + 0.002, 0.03), Color("22262b"), ghost)
			for k in 7:
				FurnitureModels._rod(root, Vector3(0.055 + k * 0.055, TOP + 0.018, -0.28), Vector3(0.055 + k * 0.055, TOP + 0.018, 0.34), 0.011, Color("5b6168"), ghost)
			for x in [-0.3, -0.1, 0.1, 0.3]:
				_knob(root, Vector3(x, 0.74, 0.455), 0.042, ghost)
			Shapes.panel(root, Vector3(0.78, 0.4, 0.02), 0.05, 0.008, Vector3(0, 0.38, 0.455), _enamel(BLACK, 0.07), ghost)
			_handle(root, Vector3(0, 0.51, 0.46), 0.5, true, ghost)
			# Salero, pimentero y aceite a mano, y las pinzas en el peto.
			_condiments(root, Vector3(-0.3, TOP + 0.008, -0.36), ghost)
		"freidora":
			_body(root, TOP - 0.03, _enamel(), ghost)
			_worktop(root, STEEL, ghost)
			# Dos cubas de aceite con su cesta colgada del borde.
			for x in [-0.21, 0.21]:
				Shapes.pad(root, Vector3(0.36, 0.012, 0.52), 0.05, 0.004, Vector3(x, TOP + 0.005, 0.05), BLACK, ghost)
				Shapes.pad(root, Vector3(0.31, 0.008, 0.46), 0.04, 0.003, Vector3(x, TOP + 0.012, 0.05), Color("d8a43a"), ghost)
				_knob(root, Vector3(x, 0.74, 0.455), 0.042, ghost)
				FurnitureModels._glow(FurnitureModels._sphere(root, 0.014, Vector3(x + 0.12, 0.74, 0.462), Color("ffb74d"), ghost), ghost)
				Shapes.panel(root, Vector3(0.38, 0.5, 0.025), 0.05, 0.01, Vector3(x, 0.38, 0.452), _enamel(BRIGHT, 0.07), ghost)
				_handle(root, Vector3(x * 0.35, 0.47, 0.462), 0.16, false, ghost)
			fryer_basket(root, Vector3(-0.21, TOP + 0.07, -0.08), ghost)
			Shapes.tube(root, [Vector3(-0.36, TOP, -0.4), Vector3(-0.36, TOP + 0.2, -0.4), Vector3(0.36, TOP + 0.2, -0.4), Vector3(0.36, TOP, -0.4)], 0.014, HANDLE, ghost, false)
		"nevera":
			# Armario de cantos redondos, dos puertas abombadas y patas.
			for x in [-0.34, 0.34]:
				for z in [-0.32, 0.32]:
					FurnitureModels._cyl(root, 0.035, 0.03, 0.08, Vector3(x, 0.04, z), BLACK, ghost)
			Shapes.pad(root, Vector3(0.94, 1.66, 0.84), 0.1, 0.05, Vector3(0, 0.89, -0.03), _enamel(Color("d5dade")), ghost)
			Shapes.panel(root, Vector3(0.86, 0.98, 0.06), 0.08, 0.025, Vector3(0, 1.17, 0.39), _enamel(BRIGHT, 0.07), ghost, 0.01)
			Shapes.panel(root, Vector3(0.86, 0.52, 0.06), 0.08, 0.025, Vector3(0, 0.4, 0.39), _enamel(BRIGHT, 0.07), ghost, 0.01)
			_handle(root, Vector3(-0.32, 1.1, 0.425), 0.46, false, ghost)
			_handle(root, Vector3(0, 0.58, 0.425), 0.46, true, ghost)
			Shapes.panel(root, Vector3(0.16, 0.08, 0.015), 0.025, 0.005, Vector3(0.26, 1.54, 0.435), BLACK, ghost)
			FurnitureModels._glow(FurnitureModels._box(root, Vector3(0.09, 0.03, 0.004), Vector3(0.26, 1.54, 0.445), Color("81d4fa"), ghost), ghost)
			# Rejilla del motor, notas con imanes y un par de cajas encima.
			for k in 3:
				FurnitureModels._box(root, Vector3(0.6, 0.012, 0.01), Vector3(0, 0.095 + k * 0.022, 0.392), BLACK, ghost)
			for k in 2:
				var note := FurnitureModels._box(root, Vector3(0.1, 0.12, 0.004), Vector3(0.05 + k * 0.15, 1.24 - k * 0.07, 0.436), [Color("ffe28a"), Color("bfe3f2")][k], ghost)
				note.rotation.z = 0.12 - k * 0.2
				FurnitureModels._sphere(root, 0.013, Vector3(0.05 + k * 0.15, 1.285 - k * 0.07, 0.44), Color("d1342f"), ghost)
			for k in 2:
				Shapes.pad(root, Vector3(0.34 - k * 0.06, 0.16, 0.36), 0.02, 0.008, Vector3(-0.2 + k * 0.38, 1.8, -0.08), [Color("d8b386"), Color("b5885a")][k], ghost)
		"nevera_bajo":
			_body(root, TOP - 0.03, _enamel(), ghost)
			_worktop(root, BRIGHT, ghost)
			_fridge_front(root, 0.0, ghost)
			# Cubetas de ingredientes ya cortados, al fondo.
			_ingredient_tubs(root, Vector3(0, TOP, -0.3), ghost)
		"isla_tapas":
			_cold_island(root, ghost)
		"mesa_acero", "mesa_acero_balda":
			var fancy := style == "mesa_acero_balda"
			_worktop(root, Color("c08a52") if fancy else BRIGHT, ghost)
			Shapes.pad(root, Vector3(0.84, 0.025, 0.82), 0.06, 0.01, Vector3(0, 0.28, 0), STEEL, ghost)
			for corner in [Vector3(-0.38, 0, -0.37), Vector3(0.38, 0, -0.37), Vector3(-0.38, 0, 0.37), Vector3(0.38, 0, 0.37)]:
				Shapes.lathe(root, [[0.018, 0.0], [0.032, 0.02], [0.026, 0.05], [0.026, 0.84]], corner, HANDLE, ghost)
			# En la balda, ollas y boles; arriba, al fondo, tarros, y sitio libre delante.
			_pot(root, Vector3(-0.2, 0.293, 0.05), ghost)
			_bowl(root, Vector3(0.2, 0.293, 0.02), 0.15, STEEL, STEEL.darkened(0.2), ghost)
			_bowl(root, Vector3(0.2, 0.34, 0.02), 0.13, BRIGHT, BRIGHT.darkened(0.2), ghost)
			_utensil_jar(root, Vector3(-0.34, TOP, -0.3), ghost)
			if fancy:
				# Cajones, balda de especias y barra de cuchillos.
				Shapes.pad(root, Vector3(0.84, 0.2, 0.8), 0.04, 0.012, Vector3(0, 0.72, -0.01), _enamel(), ghost)
				for x in [-0.205, 0.205]:
					Shapes.panel(root, Vector3(0.38, 0.15, 0.025), 0.035, 0.01, Vector3(x, 0.72, 0.4), _enamel(BRIGHT, 0.07), ghost)
					_handle(root, Vector3(x, 0.735, 0.41), 0.16, true, ghost)
				for x in [-0.42, 0.42]:
					FurnitureModels._rod(root, Vector3(x, TOP, -0.42), Vector3(x, TOP + 0.46, -0.42), 0.014, HANDLE, ghost)
				Shapes.pad(root, Vector3(0.94, 0.022, 0.17), 0.03, 0.008, Vector3(0, TOP + 0.42, -0.38), Color("c08a52"), ghost)
				_spice_row(root, Vector3(0, TOP + 0.43, -0.38), 7, ghost)
				Shapes.pad(root, Vector3(0.6, 0.035, 0.02), 0.01, 0.004, Vector3(0.08, TOP + 0.27, -0.42), BLACK, ghost)
				for k in 4:
					var x := -0.12 + k * 0.13
					Shapes.panel(root, Vector3(0.032 + 0.008 * (k % 2), 0.13, 0.005), 0.012, 0.002, Vector3(x, TOP + 0.2, -0.405), BRIGHT, ghost)
					FurnitureModels._rod(root, Vector3(x, TOP + 0.265, -0.4), Vector3(x, TOP + 0.34, -0.4), 0.011, [BLACK, Color("8a4a30")][k % 2], ghost)
			else:
				_ingredient_bowls(root, Vector3(0.12, TOP, -0.3), ghost)
		"estanteria_cocina":
			for corner in [Vector3(-0.43, 0, -0.42), Vector3(0.43, 0, -0.42), Vector3(-0.43, 0, 0.02), Vector3(0.43, 0, 0.02)]:
				FurnitureModels._cyl(root, 0.018, 0.018, 1.6, corner + Vector3(0, 0.8, 0), HANDLE, ghost)
				FurnitureModels._sphere(root, 0.026, corner + Vector3(0, 1.6, 0), HANDLE, ghost)
			for y in [0.14, 0.58, 1.02, 1.46]:
				Shapes.pad(root, Vector3(0.94, 0.022, 0.5), 0.04, 0.008, Vector3(0, y, -0.2), BRIGHT, ghost)
			# Ollas y boles apilados abajo; platos, tarros y especias más arriba.
			_pot(root, Vector3(-0.22, 0.152, -0.2), ghost)
			for k in 3:
				_bowl(root, Vector3(0.21, 0.152 + k * 0.05, -0.2), 0.17 - k * 0.015, STEEL, STEEL.darkened(0.2), ghost)
			for x in [-0.27, 0.02]:
				for k in 6:
					FurnitureModels._cyl(root, 0.125, 0.11, 0.014, Vector3(x, 0.6 + k * 0.018, -0.2), WHITE, ghost)
			for k in 4:
				_glass(root, Vector3(0.26 + (k % 2) * 0.1, 0.592, -0.28 + (k / 2) * 0.13), ghost)
			for k in 3:
				Shapes.lathe(root, [[0.08, 0.0], [0.085, 0.02], [0.085, 0.17], [0.065, 0.19]], Vector3(-0.3 + k * 0.2, 1.032, -0.22), Color(0.86, 0.94, 1.0, 0.45), ghost)
				FurnitureModels._cyl(root, 0.077, 0.077, 0.12, Vector3(-0.3 + k * 0.2, 1.1, -0.22), [Color("f0d488"), Color("f3ead6"), Color("8a4a30")][k], ghost)
				FurnitureModels._cyl(root, 0.072, 0.072, 0.03, Vector3(-0.3 + k * 0.2, 1.235, -0.22), Color("c08a52"), ghost)
			_pot(root, Vector3(0.29, 1.032, -0.2), ghost)
			_spice_row(root, Vector3(-0.1, 1.472, -0.15), 5, ghost)
			Shapes.lathe(root, [[0.11, 0.0], [0.14, 0.1], [0.13, 0.12], [0.0, 0.1]], Vector3(0.3, 1.472, -0.22), Color("c2a377"), ghost)
		"cubo_reciclaje":
			for k in 3:
				var x := -0.3 + k * 0.3
				var tint: Color = [Color("4a90c2"), Color("e8bf3a"), Color("6aa84f")][k]
				Shapes.pad(root, Vector3(0.27, 0.56, 0.36), 0.05, 0.015, Vector3(x, 0.28, -0.26), Color("5b6168"), ghost)
				Shapes.pad(root, Vector3(0.285, 0.06, 0.375), 0.055, 0.02, Vector3(x, 0.59, -0.26), tint, ghost)
				Shapes.panel(root, Vector3(0.14, 0.14, 0.008), 0.065, 0.003, Vector3(x, 0.36, -0.078), tint, ghost)
				Shapes.pad(root, Vector3(0.12, 0.02, 0.06), 0.02, 0.006, Vector3(x, 0.03, -0.06), BLACK, ghost)
		"fregadero":
			_body(root, TOP - 0.03, _enamel(), ghost)
			_worktop(root, BRIGHT, ghost)
			# Seno de esquinas redondas con agua y espuma, y grifo de cuello de cisne.
			Shapes.pad(root, Vector3(0.6, 0.012, 0.48), 0.13, 0.005, Vector3(-0.1, TOP + 0.002, 0.08), CHROME, ghost)
			Shapes.pad(root, Vector3(0.53, 0.01, 0.41), 0.11, 0.004, Vector3(-0.1, TOP + 0.006, 0.08), Color("5f8ea3"), ghost)
			for k in 5:
				FurnitureModels._sphere(root, 0.035 + 0.012 * (k % 2), Vector3(-0.24 + k * 0.055, TOP + 0.008, 0.17 - (k % 3) * 0.05), WHITE, ghost)
			Shapes.lathe(root, [[0.05, 0.0], [0.045, 0.015], [0.024, 0.03], [0.02, 0.07]], Vector3(-0.1, TOP, -0.27), CHROME, ghost)
			Shapes.tube(root, [Vector3(-0.1, TOP + 0.05, -0.27), Vector3(-0.1, TOP + 0.29, -0.27), Vector3(-0.1, TOP + 0.39, -0.2), Vector3(-0.1, TOP + 0.38, -0.09), Vector3(-0.1, TOP + 0.27, -0.05)], 0.02, CHROME, ghost)
			FurnitureModels._rod(root, Vector3(-0.1, TOP + 0.07, -0.27), Vector3(0.01, TOP + 0.11, -0.27), 0.012, CHROME, ghost)
			# Platos escurriendo en su rejilla, estropajo y jabón.
			Shapes.pad(root, Vector3(0.2, 0.014, 0.5), 0.03, 0.004, Vector3(0.35, TOP + 0.01, -0.02), HANDLE, ghost)
			for k in 5:
				var plate := FurnitureModels._cyl(root, 0.11, 0.11, 0.012, Vector3(0.34, TOP + 0.12, -0.2 + k * 0.08), WHITE, ghost)
				plate.rotation.x = PI / 2.0 - 0.2
			Shapes.lathe(root, [[0.03, 0.0], [0.034, 0.01], [0.034, 0.09], [0.012, 0.11], [0.012, 0.13], [0.0, 0.132]], Vector3(-0.38, TOP, -0.28), Color("8cc063"), ghost)
			Shapes.pad(root, Vector3(0.1, 0.03, 0.06), 0.015, 0.008, Vector3(-0.27, TOP + 0.016, -0.29), Color("f4c542"), ghost)
			for x in [-0.215, 0.215]:
				Shapes.panel(root, Vector3(0.4, 0.62, 0.025), 0.05, 0.01, Vector3(x, 0.43, 0.452), _enamel(BRIGHT, 0.07), ghost)
				_handle(root, Vector3(x * 0.35, 0.54, 0.462), 0.18, false, ghost)
		"lavavasos":
			# Puerta ahumada, cesta de vasos y escurridor de acero sobre el bajo.
			_body(root, TOP - 0.03, _enamel(BRIGHT), ghost)
			_worktop(root, BRIGHT, ghost)
			Shapes.panel(root, Vector3(0.82, 0.55, 0.04), 0.06, 0.014, Vector3(0, 0.37, 0.452), STEEL, ghost)
			Shapes.panel(root, Vector3(0.72, 0.36, 0.025), 0.045, 0.01, Vector3(0, 0.33, 0.478), Color("254454"), ghost)
			_handle(root, Vector3(0, 0.58, 0.468), 0.55, true, ghost)
			Shapes.panel(root, Vector3(0.82, 0.12, 0.03), 0.04, 0.01, Vector3(0, 0.755, 0.455), BLACK, ghost)
			for k in 3:
				FurnitureModels._glow(FurnitureModels._sphere(root, 0.018, Vector3(0.1 + 0.07 * k, 0.755, 0.47), Color("6bdfdf"), ghost), ghost)
			Shapes.pad(root, Vector3(0.78, 0.05, 0.54), 0.04, 0.012, Vector3(0, TOP + 0.026, -0.07), Color("208b99"), ghost)
			for k in 12:
				_glass(root, Vector3(-0.27 + (k % 4) * 0.18, TOP + 0.05, -0.24 + (k / 4) * 0.17), ghost)
		"lavavajillas":
			_body(root, TOP - 0.03, _enamel(BRIGHT), ghost)
			_worktop(root, BRIGHT, ghost)
			Shapes.panel(root, Vector3(0.82, 0.58, 0.04), 0.07, 0.016, Vector3(0, 0.37, 0.452), _enamel(STEEL, 0.07), ghost, 0.008)
			_handle(root, Vector3(0, 0.58, 0.468), 0.56, true, ghost)
			Shapes.panel(root, Vector3(0.82, 0.12, 0.03), 0.04, 0.01, Vector3(0, 0.755, 0.455), BLACK, ghost)
			_knob(root, Vector3(-0.28, 0.755, 0.468), 0.035, ghost)
			FurnitureModels._glow(FurnitureModels._sphere(root, 0.018, Vector3(0.28, 0.755, 0.47), Color("81c784"), ghost), ghost)
			# Copas y platos limpios encima.
			for k in 6:
				FurnitureModels._cyl(root, 0.13, 0.12, 0.014, Vector3(-0.22, TOP + 0.01 + k * 0.017, -0.12), WHITE, ghost)
			for k in 6:
				_glass(root, Vector3(0.06 + (k % 3) * 0.13, TOP, -0.22 + (k / 3) * 0.14), ghost)
		"lavavajillas_capota":
			# Mesa con la capota que baja sobre la cesta, sujeta por dos columnas.
			_body(root, TOP - 0.03, _enamel(), ghost)
			_worktop(root, BRIGHT, ghost)
			Shapes.panel(root, Vector3(0.8, 0.34, 0.025), 0.05, 0.01, Vector3(0, 0.3, 0.452), _enamel(BRIGHT, 0.07), ghost)
			Shapes.panel(root, Vector3(0.6, 0.12, 0.03), 0.04, 0.01, Vector3(0, 0.66, 0.455), BLACK, ghost)
			for k in 3:
				FurnitureModels._glow(FurnitureModels._sphere(root, 0.018, Vector3(-0.12 + k * 0.12, 0.66, 0.472), [Color("81c784"), Color("ffb74d"), Color("81d4fa")][k], ghost), ghost)
			Shapes.pad(root, Vector3(0.66, 0.05, 0.6), 0.04, 0.012, Vector3(0, TOP + 0.03, 0.02), Color("4a90c2"), ghost)
			for k in 6:
				var plate := FurnitureModels._cyl(root, 0.105, 0.105, 0.012, Vector3(-0.24 + k * 0.095, TOP + 0.14, 0.05), WHITE, ghost)
				plate.rotation = Vector3(0, 0, PI / 2.0 - 0.18)
			for x in [-0.39, 0.39]:
				FurnitureModels._rod(root, Vector3(x, TOP, -0.38), Vector3(x, 1.72, -0.38), 0.026, HANDLE, ghost)
			Shapes.pad(root, Vector3(0.8, 0.42, 0.72), 0.09, 0.04, Vector3(0, 1.48, -0.02), STEEL, ghost)
			Shapes.tube(root, [Vector3(-0.42, 1.36, -0.3), Vector3(-0.45, 1.34, 0.36), Vector3(-0.36, 1.33, 0.44), Vector3(0.36, 1.33, 0.44), Vector3(0.45, 1.34, 0.36), Vector3(0.42, 1.36, -0.3)], 0.018, _enamel(BLACK), ghost)
		"campana":
			# Cuelga del techo sobre los fogones; la gente pasa por debajo. Fina y pegada a la
			# pared del fondo, para no tapar lo que se cocina.
			_hood(root, Vector3(0, 1.72, -0.2), 0.92, ghost)
		"pase", "pase_caliente":
			# Mostrador con encimera de mármol: los platos salen hacia el frente.
			var hot := style == "pase_caliente"
			Shapes.pad(root, Vector3(0.84, 0.08, 0.6), 0.05, 0.01, Vector3(0, 0.04, -0.08), BLACK, ghost)
			Shapes.pad(root, Vector3(0.96, 0.8, 0.72), 0.05, 0.015, Vector3(0, 0.46, -0.08), _enamel(), ghost)
			for x in [-0.215, 0.215]:
				Shapes.panel(root, Vector3(0.4, 0.62, 0.02), 0.06, 0.008, Vector3(x, 0.45, 0.284), _enamel(BRIGHT, 0.07), ghost)
			Shapes.pad(root, Vector3(1.0, 0.05, 0.92), 0.06, 0.02, Vector3(0, 0.885, 0), MARBLE, ghost)
			# Riel de comandas con sus papelitos, sobre un arco de tubo.
			var high := 1.5 if hot else 1.36
			Shapes.tube(root, [Vector3(-0.45, 0.9, -0.36), Vector3(-0.45, high - 0.14, -0.36), Vector3(-0.38, high - 0.02, -0.36), Vector3(-0.24, high, -0.36), Vector3(0.24, high, -0.36), Vector3(0.38, high - 0.02, -0.36), Vector3(0.45, high - 0.14, -0.36), Vector3(0.45, 0.9, -0.36)], 0.018, BRASS if hot else HANDLE, ghost)
			for k in 3:
				var slip := FurnitureModels._box(root, Vector3(0.09, 0.13 + 0.03 * (k % 2), 0.003), Vector3(-0.17 + k * 0.17, high - 0.09, -0.34), [WHITE, Color("fff3b8"), WHITE][k], ghost)
				slip.rotation.x = 0.08
			if hot:
				# Tres lámparas de calor sobre una placa caliente.
				Shapes.pad(root, Vector3(0.84, 0.012, 0.4), 0.04, 0.004, Vector3(0, 0.915, -0.02), BLACK, ghost)
				for k in 3:
					var x := -0.27 + k * 0.27
					Shapes.tube(root, [Vector3(x, high, -0.36), Vector3(x, high + 0.03, -0.2), Vector3(x, high - 0.02, -0.08)], 0.01, BRASS, ghost)
					Shapes.lathe(root, [[0.1, 0.0], [0.095, 0.03], [0.06, 0.08], [0.02, 0.11]], Vector3(x, high - 0.13, -0.08), _enamel(BRASS), ghost)
					FurnitureModels._glow(FurnitureModels._sphere(root, 0.045, Vector3(x, high - 0.125, -0.08), Color("ffb36b"), ghost), ghost)
				if not ghost:
					FurnitureModels._light(root, Vector3(0, 1.25, -0.05), 1.6, 0.5)
			# Timbre para avisar a los camareros.
			Shapes.lathe(root, [[0.045, 0.0], [0.045, 0.01], [0.038, 0.03], [0.01, 0.045], [0.008, 0.055]], Vector3(0.38, 0.91, 0.32), BRASS, ghost)
		"cafetera":
			_coffee(root, ghost)
		"despensa":
			_pantry(root, ghost)
		_:
			return false
	return true


# --- Piezas que se repiten -------------------------------------------------------------------

## Ambas mitades de la isla abren como una nevera baja. Dejamos la parte delantera
## de la encimera libre para las tablas y utensilios que aparecen al preparar un plato.
static func _cold_island(root: Node3D, ghost: bool) -> void:
	Shapes.pad(root, Vector3(1.86, 0.08, 0.8), 0.06, 0.01, Vector3(0.5, 0.04, 0), BLACK, ghost)
	Shapes.pad(root, Vector3(1.94, 0.78, 0.9), 0.07, 0.02, Vector3(0.5, 0.45, 0), _enamel(), ghost)
	Shapes.pad(root, Vector3(1.98, 0.054, 0.95), 0.06, 0.016, Vector3(0.5, TOP - 0.027, 0), MARBLE, ghost)
	for x in [0.0, 1.0]:
		_fridge_front(root, x, ghost)
	FurnitureModels._rod(root, Vector3(-0.44, 0.792, -0.474), Vector3(1.44, 0.792, -0.474), 0.014, BRASS, ghost)
	for x in [-0.42, 0.5, 1.42]:
		FurnitureModels._rod(root, Vector3(x, 0.792, -0.474), Vector3(x, 0.792, -0.44), 0.014, BRASS, ghost)
	FurnitureModels._rbox(root, Vector3(0.26, 0.34, 0.024), Vector3(-0.23, 0.635, -0.49), FurnitureModels.CLOTH, ghost, 0.01)
	for y in [0.49, 0.513]:
		FurnitureModels._box(root, Vector3(0.25, 0.009, 0.004), Vector3(-0.23, y, -0.504), Color("b23a3f"), ghost)
	Shapes.pad(root, Vector3(1.9, 0.025, 0.29), 0.04, 0.01, Vector3(0.5, TOP + 0.012, -0.304), FurnitureModels.WOOD, ghost)
	_utensil_jar(root, Vector3(-0.34, TOP + 0.025, -0.31), ghost)
	_ingredient_bowls(root, Vector3(0.07, TOP + 0.025, -0.304), ghost)
	_condiments(root, Vector3(0.46, TOP + 0.025, -0.31), ghost)
	_spice_row(root, Vector3(1.05, TOP + 0.025, -0.31), 5, ghost)


static func _fridge_doors(root: Node3D, center: float, ghost: bool) -> void:
	for x in [-0.215, 0.215]:
		Shapes.panel(root, Vector3(0.41, 0.6, 0.04), 0.06, 0.016, Vector3(center + x, 0.38, 0.452), _enamel(BRIGHT, 0.07), ghost, 0.006)
		_handle(root, Vector3(center + x * 0.3, 0.42, 0.468), 0.26, false, ghost)


static func _fridge_front(root: Node3D, center: float, ghost: bool) -> void:
	_fridge_doors(root, center, ghost)
	for k in 4:
		FurnitureModels._box(root, Vector3(0.44, 0.009, 0.01), Vector3(center - 0.12, 0.735 + k * 0.02, 0.452), BLACK, ghost)
	Shapes.panel(root, Vector3(0.15, 0.06, 0.015), 0.02, 0.005, Vector3(center + 0.28, 0.765, 0.455), BLACK, ghost)
	FurnitureModels._glow(FurnitureModels._box(root, Vector3(0.08, 0.024, 0.004), Vector3(center + 0.28, 0.765, 0.465), Color("81d4fa"), ghost), ghost)


## Cuerpo de un aparato: zócalo metido y mueble de cantos suaves de `height` de alto.
static func _body(root: Node3D, height: float, color: Color, ghost: bool) -> void:
	Shapes.pad(root, Vector3(0.84, 0.08, 0.8), 0.05, 0.01, Vector3(0, 0.04, -0.03), BLACK, ghost)
	Shapes.pad(root, Vector3(0.94, height - 0.06, 0.9), 0.07, 0.02, Vector3(0, height / 2.0 + 0.03, 0), color, ghost)


## Color de la chapa: el del acabado elegido o, en acero (y de fábrica), `steel`. `lighter`
## aclara las puertas para que se distingan del mueble.
static func _enamel(steel: Color = STEEL, lighter: float = 0.0) -> Color:
	if not FurnitureModels._pal.has("cuerpo") or FurnitureModels._pal["cuerpo"] == STEEL:
		return steel
	var color := FurnitureModels._c("cuerpo", steel)
	if lighter > 0.0:
		color = color.lightened(lighter)
		FurnitureModels._slot_of[color] = "cuerpo"
	return color


## Encimera a la altura de siempre, con peto contra la pared del fondo.
static func _worktop(root: Node3D, color: Color, ghost: bool) -> void:
	Shapes.pad(root, Vector3(0.98, 0.05, 0.94), 0.05, 0.016, Vector3(0, TOP - 0.025, 0), color, ghost)
	Shapes.pad(root, Vector3(0.98, 0.09, 0.035), 0.012, 0.008, Vector3(0, TOP + 0.04, -0.452), STEEL, ghost)


## Placa de barra sobre una cajonera. La sartén de repuesto cuelga del fondo
## para dejar las zonas de cocción libres para los utensilios de KitchenView.
static func _bar_stove(root: Node3D, ghost: bool) -> void:
	_body(root, TOP - 0.03, _enamel(DARK), ghost)
	_worktop(root, MARBLE, ghost)
	for y in [0.24, 0.53]:
		Shapes.panel(root, Vector3(0.81, 0.27, 0.025), 0.04, 0.01, Vector3(0, y, 0.45), _enamel(STEEL, 0.08), ghost)
		_handle(root, Vector3(0, y + 0.055, 0.458), 0.33, true, ghost)
	Shapes.pad(root, Vector3(0.84, 0.012, 0.5), 0.05, 0.004, Vector3(0, TOP + 0.005, 0.04), BLACK, ghost)
	for x in [-0.21, 0.21]:
		FurnitureModels._ring(root, 0.157, 0.006, Vector3(x, TOP + 0.013, 0.04), HANDLE, ghost)
		_knob(root, Vector3(x, 0.76, 0.455), 0.04, ghost)
	_condiments(root, Vector3(0.19, TOP, -0.34), ghost)
	Shapes.tube(root, [Vector3(-0.4, TOP, -0.435), Vector3(-0.4, 1.37, -0.435),
			Vector3(0.04, 1.37, -0.435), Vector3(0.04, TOP, -0.435)], 0.013, BRASS, ghost, false)
	var pan := Shapes.lathe(root, [[0.106, 0.0], [0.14, 0.031], [0.14, 0.04], [0.129, 0.04],
			[0.104, 0.011], [0.0, 0.011]], Vector3(-0.18, 1.09, -0.41), BLACK, ghost)
	pan.rotation.x = PI / 2.0
	FurnitureModels._rod(root, Vector3(-0.18, 1.214, -0.383), Vector3(-0.18, 1.36, -0.383), 0.018, FurnitureModels.WOOD, ghost)
	Shapes.tube(root, [Vector3(-0.18, 1.35, -0.383), Vector3(-0.18, 1.404, -0.395),
			Vector3(-0.18, 1.394, -0.452), Vector3(-0.18, 1.35, -0.46)], 0.008, CHROME, ghost)


## Fogón: cuerpo, encimera de acero, puerta de horno pequeña y un mando por fuego.
static func _stove_body(root: Node3D, knobs: int, ghost: bool) -> void:
	_body(root, TOP - 0.03, _enamel(DARK), ghost)
	_worktop(root, STEEL, ghost)
	Shapes.pad(root, Vector3(0.9, 0.008, 0.76), 0.06, 0.003, Vector3(0, TOP + 0.001, 0.03), Color("4a5057"), ghost)
	for k in knobs:
		_knob(root, Vector3((k - (knobs - 1) / 2.0) * (0.17 if knobs > 2 else 0.4), 0.74, 0.455), 0.04, ghost)
	Shapes.panel(root, Vector3(0.76, 0.48, 0.025), 0.07, 0.01, Vector3(0, 0.38, 0.455), _enamel(BLACK, 0.07), ghost)
	Shapes.panel(root, Vector3(0.5, 0.22, 0.012), 0.07, 0.004, Vector3(0, 0.33, 0.47), BLACK.darkened(0.3), ghost)
	_handle(root, Vector3(0, 0.55, 0.462), 0.56, true, ghost)
	# Barra delantera para el trapo, como en las cocinas de verdad.
	FurnitureModels._rod(root, Vector3(-0.42, 0.83, 0.485), Vector3(0.42, 0.83, 0.485), 0.01, BRASS, ghost)


## Repisa del fogón: sal, aceite y un bote con cucharones.
static func _back_shelf(root: Node3D, ghost: bool) -> void:
	_condiments(root, Vector3(0.26, TOP, -0.35), ghost)
	_utensil_jar(root, Vector3(-0.34, TOP, -0.33), ghost)


static func _condiments(root: Node3D, at: Vector3, ghost: bool) -> void:
	Shapes.lathe(root, [[0.03, 0.0], [0.032, 0.008], [0.032, 0.1], [0.012, 0.14], [0.012, 0.18], [0.0, 0.182]], at, Color("d9b43c"), ghost)
	for k in 2:
		Shapes.lathe(root, [[0.024, 0.0], [0.026, 0.05], [0.02, 0.055], [0.02, 0.07], [0.0, 0.074]], at + Vector3(0.075 + k * 0.06, 0, 0.01), [WHITE, BLACK][k], ghost)


static func _utensil_jar(root: Node3D, at: Vector3, ghost: bool) -> void:
	Shapes.lathe(root, [[0.045, 0.0], [0.052, 0.01], [0.055, 0.12], [0.046, 0.12], [0.042, 0.02], [0.0, 0.02]], at, Color("f3efe7"), ghost)
	for k in 4:
		var tip := at + Vector3(sin(k * 1.7) * 0.05, 0.24 + 0.02 * (k % 2), cos(k * 1.7) * 0.045)
		var tint: Color = [Color("b98a55"), BRIGHT, Color("b98a55"), BLACK][k]
		FurnitureModels._rod(root, at + Vector3(0, 0.03, 0), tip, 0.006, tint, ghost)
		FurnitureModels._sphere(root, 0.022, tip, tint, ghost).scale = Vector3(1.0, 1.35, 0.5)


static func _spice_row(root: Node3D, at: Vector3, count: int, ghost: bool) -> void:
	var tints := [Color("c2352e"), Color("d9a43a"), Color("6f9a4a"), Color("8a4a30"), Color("e8d9b0")]
	for k in count:
		var p := at + Vector3((k - (count - 1) / 2.0) * 0.115, 0, 0)
		FurnitureModels._cyl(root, 0.034, 0.034, 0.085, p + Vector3(0, 0.043, 0), tints[k % tints.size()], ghost)
		FurnitureModels._cyl(root, 0.036, 0.036, 0.022, p + Vector3(0, 0.096, 0), BLACK, ghost)


## Cubetas de acero con ingredientes cortados.
static func _ingredient_tubs(root: Node3D, at: Vector3, ghost: bool) -> void:
	for k in 4:
		var p := at + Vector3(-0.33 + k * 0.22, 0, 0)
		Shapes.pad(root, Vector3(0.2, 0.05, 0.2), 0.03, 0.008, p + Vector3(0, 0.025, 0), CHROME, ghost)
		for j in 5:
			FurnitureModels._sphere(root, 0.034, p + Vector3(cos(j * 1.26) * 0.045, 0.055, sin(j * 1.26) * 0.045), [Color("d23c32"), Color("6fae4a"), Color("f3efe2"), Color("f3cf68")][k], ghost)


static func _ingredient_bowls(root: Node3D, at: Vector3, ghost: bool) -> void:
	for k in 3:
		_bowl(root, at + Vector3(-0.18 + k * 0.2, 0, 0), 0.085, WHITE, [Color("6fae4a"), Color("d23c32"), Color("f3cf68")][k], ghost)


## Cesta de rejilla de la freidora, con el mango hacia el cocinero (+z). `at`: su fondo.
static func fryer_basket(root: Node3D, at: Vector3, ghost: bool) -> void:
	for y in [0.0, 0.05, 0.1]:
		Shapes.tube(root, [at + Vector3(-0.12, y, -0.16), at + Vector3(0.12, y, -0.16), at + Vector3(0.12, y, 0.16), at + Vector3(-0.12, y, 0.16), at + Vector3(-0.12, y, -0.16)], 0.006, BRIGHT, ghost, false)
	for k in 5:
		var x := -0.12 + k * 0.06
		Shapes.tube(root, [at + Vector3(x, 0.1, -0.16), at + Vector3(x, 0, -0.16), at + Vector3(x, 0, 0.16), at + Vector3(x, 0.1, 0.16)], 0.004, BRIGHT, ghost, false)
	Shapes.tube(root, [at + Vector3(0, 0.1, 0.16), at + Vector3(0, 0.17, 0.24), at + Vector3(0, 0.18, 0.4)], 0.013, BLACK, ghost)


static func _burner(root: Node3D, at: Vector3, radius: float, ghost: bool) -> void:
	FurnitureModels._cyl(root, radius * 1.15, radius * 1.15, 0.006, at, BLACK, ghost)
	FurnitureModels._ring(root, radius * 0.6, 0.012, at + Vector3(0, 0.008, 0), HANDLE, ghost)
	for k in 2:
		FurnitureModels._box(root, Vector3(radius * 2.1, 0.012, 0.014), at + Vector3(0, 0.018, 0), BLACK, ghost).rotation.y = k * PI / 2.0 + PI / 4.0


static func _pot(root: Node3D, at: Vector3, ghost: bool) -> void:
	Shapes.lathe(root, [[0.11, 0.0], [0.13, 0.015], [0.132, 0.15], [0.14, 0.158], [0.125, 0.158], [0.12, 0.12], [0.0, 0.12]], at, Color("b8bec4"), ghost)
	FurnitureModels._cyl(root, 0.119, 0.119, 0.004, at + Vector3(0, 0.125, 0), Color("7d858c"), ghost)
	for x in [-1.0, 1.0]:
		Shapes.tube(root, [at + Vector3(x * 0.13, 0.12, -0.035), at + Vector3(x * 0.165, 0.122, -0.02), at + Vector3(x * 0.165, 0.122, 0.02), at + Vector3(x * 0.13, 0.12, 0.035)], 0.009, BLACK, ghost)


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


## Campana de extracción: visera fina de esquinas redondas con su tubo, y luz por debajo.
static func _hood(root: Node3D, at: Vector3, width: float, ghost: bool) -> void:
	Shapes.pad(root, Vector3(width, 0.07, 0.5), 0.06, 0.02, at, STEEL, ghost)
	Shapes.pad(root, Vector3(width * 0.62, 0.12, 0.34), 0.06, 0.04, at + Vector3(0, 0.09, -0.04), BRIGHT, ghost)
	FurnitureModels._cyl(root, 0.1, 0.1, 0.55, at + Vector3(0, 0.4, -0.06), Color("aab1b7"), ghost)
	FurnitureModels._rod(root, at + Vector3(-width * 0.44, -0.02, 0.255), at + Vector3(width * 0.44, -0.02, 0.255), 0.01, BRASS, ghost)
	for x in [-0.22, 0.22]:
		FurnitureModels._glow(FurnitureModels._cyl(root, 0.05, 0.05, 0.01, at + Vector3(x, -0.038, 0.05), Color("ffe9c0"), ghost), ghost)
	if not ghost:
		FurnitureModels._light(root, at + Vector3(0, -0.25, 0.1), 1.5, 0.4)


static func _coffee(root: Node3D, ghost: bool) -> void:
	# Mueble bajo con la cafetera de brazos encima, tazas y un molinillo.
	_body(root, TOP - 0.03, _enamel(BRIGHT), ghost)
	for x in [-0.215, 0.215]:
		Shapes.panel(root, Vector3(0.4, 0.56, 0.025), 0.05, 0.01, Vector3(x, 0.42, 0.452), _enamel(Color("e9ecef"), 0.07), ghost)
		_handle(root, Vector3(x * 0.35, 0.54, 0.462), 0.16, false, ghost)
	Shapes.pad(root, Vector3(0.96, 0.045, 0.94), 0.08, 0.018, Vector3(0, TOP - 0.0225, 0), MARBLE, ghost)
	_coffee_machine(root, Vector3(0.1, TOP, -0.14), ghost)
	# Molinillo con su tolva de granos.
	Shapes.lathe(root, [[0.07, 0.0], [0.07, 0.04], [0.05, 0.06], [0.055, 0.2]], Vector3(-0.32, TOP, -0.16), BLACK, ghost)
	Shapes.lathe(root, [[0.03, 0.0], [0.075, 0.09], [0.075, 0.13], [0.03, 0.145]], Vector3(-0.32, TOP + 0.198, -0.16), Color("6b3e26"), ghost)
	# Dos tazas servidas con su plato.
	for k in 2:
		var at := Vector3(-0.34 + k * 0.16, TOP, 0.22 + k * 0.06)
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
