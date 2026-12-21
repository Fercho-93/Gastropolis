class_name TableModels
extends RefCounted
## Mesas con sus sillas, con las piezas y colores por variante de FurnitureModels. Cada
## estilo de mesa (madera, bistro, roble...) tiene su tablero, su pie y su modelo de silla.


## Mesa con sus sillas alrededor (respaldo hacia fuera). Cada estilo tiene su tablero, su pie
## y su modelo de silla; el tablero queda siempre a la misma altura (0,43-0,45) y el asiento
## a la de los personajes sentados. Los tableros y cojines llevan los cantos biselados.
static func build(root: Node3D, def: Dictionary, ghost: bool) -> void:
	var style: String = def.get("estilo", "madera")
	var chair := "listones"
	match style:
		"elegante":
			# Pie de hierro, mantel blanco que cae hasta casi el suelo con su bajo, vela y flores.
			FurnitureModels._cyl(root, 0.2, 0.22, 0.03, Vector3(0, 0.015, 0), FurnitureModels.IRON, ghost)
			FurnitureModels._cyl(root, 0.035, 0.035, 0.38, Vector3(0, 0.21, 0), FurnitureModels.IRON, ghost)
			FurnitureModels._rbox(root, Vector3(0.8, 0.03, 0.8), Vector3(0, 0.44, 0), Color.WHITE, ghost, 0.012)
			FurnitureModels._rbox(root, Vector3(0.84, 0.3, 0.84), Vector3(0, 0.3, 0), Color("f7f5ef"), ghost, 0.03)
			FurnitureModels._rbox(root, Vector3(0.86, 0.03, 0.86), Vector3(0, 0.16, 0), Color("ece7dc"), ghost, 0.012)
			FurnitureModels._box(root, Vector3(0.5, 0.004, 0.16), Vector3(0, 0.457, 0), FurnitureModels._c("tela", FurnitureModels.VELVET), ghost)
			_candle(root, Vector3(0.14, 0.46, 0.1), ghost)
			chair = "terciopelo"
		"bistro":
			# Tablero redondo con canto de latón sobre pie de hierro forjado con tres patas.
			var metal := FurnitureModels._c("metal", FurnitureModels.IRON)
			for k in 3:
				var a := k * TAU / 3.0 + PI / 6.0
				FurnitureModels._rod(root, Vector3(0, 0.12, 0), Vector3(sin(a) * 0.22, 0.012, cos(a) * 0.22), 0.014, metal, ghost)
				FurnitureModels._sphere(root, 0.022, Vector3(sin(a) * 0.22, 0.015, cos(a) * 0.22), metal, ghost)
			FurnitureModels._cyl(root, 0.025, 0.035, 0.3, Vector3(0, 0.26, 0), metal, ghost)
			FurnitureModels._ring(root, 0.05, 0.012, Vector3(0, 0.14, 0), metal, ghost)
			for k in 2:
				FurnitureModels._box(root, Vector3(0.36, 0.02, 0.03), Vector3(0, 0.39, 0), metal, ghost).rotation.y = k * PI / 2.0
			FurnitureModels._cyl(root, 0.37, 0.37, 0.025, Vector3(0, 0.41, 0), FurnitureModels.BRASS, ghost)
			FurnitureModels._cyl(root, 0.36, 0.36, 0.03, Vector3(0, 0.435, 0), Color("f3efe7"), ghost)
			chair = "rejilla"
		"roble":
			# Tablero grueso de roble con sus tablas, sobre pie de columna y cruz de hierro.
			var oak := Color("b07a4a")
			for k in 2:
				FurnitureModels._rbox(root, Vector3(0.6, 0.03, 0.07), Vector3(0, 0.015, 0), FurnitureModels.IRON, ghost, 0.01).rotation.y = k * PI / 2.0
			FurnitureModels._cyl(root, 0.04, 0.045, 0.38, Vector3(0, 0.21, 0), FurnitureModels.IRON, ghost)
			FurnitureModels._rbox(root, Vector3(0.82, 0.055, 0.82), Vector3(0, 0.425, 0), oak, ghost, 0.016)
			for k in 3:
				FurnitureModels._box(root, Vector3(0.78, 0.002, 0.01), Vector3(0, 0.4535, -0.2 + k * 0.2), oak.darkened(0.2), ghost)
			chair = "tapizada"
		"redonda":
			# Tablero redondo con canto redondeado sobre tres patas abiertas unidas por un aro.
			var wood := FurnitureModels._c("madera", FurnitureModels.LIGHT_WOOD)
			FurnitureModels._cyl(root, 0.42, 0.42, 0.03, Vector3(0, 0.44, 0), wood, ghost)
			FurnitureModels._cyl(root, 0.42, 0.4, 0.02, Vector3(0, 0.415, 0), wood.darkened(0.1), ghost)
			for k in 3:
				var a := k * TAU / 3.0
				FurnitureModels._rod(root, Vector3(sin(a) * 0.1, 0.405, cos(a) * 0.1), Vector3(sin(a) * 0.26, 0.0, cos(a) * 0.26), 0.022, wood.darkened(0.15), ghost)
			FurnitureModels._ring(root, 0.19, 0.012, Vector3(0, 0.14, 0), wood.darkened(0.15), ghost)
			chair = "carcasa"
		"diner":
			# Tablero blanco con canto cromado sobre pie de columna.
			var chrome := Color("d8dde2")
			FurnitureModels._cyl(root, 0.22, 0.25, 0.03, Vector3(0, 0.015, 0), chrome, ghost)
			FurnitureModels._cyl(root, 0.04, 0.04, 0.38, Vector3(0, 0.21, 0), chrome, ghost)
			FurnitureModels._rbox(root, Vector3(0.8, 0.045, 0.8), Vector3(0, 0.425, 0), chrome, ghost, 0.016)
			FurnitureModels._rbox(root, Vector3(0.76, 0.02, 0.76), Vector3(0, 0.455, 0), FurnitureModels._c("acento", Color("f2f0eb")), ghost, 0.006)
			# Servilletero, kétchup y mostaza.
			FurnitureModels._rbox(root, Vector3(0.1, 0.07, 0.05), Vector3(-0.22, 0.5, -0.16), chrome, ghost, 0.008)
			FurnitureModels._cyl(root, 0.025, 0.03, 0.1, Vector3(-0.1, 0.515, -0.2), Color("d1342f"), ghost)
			FurnitureModels._cyl(root, 0.025, 0.03, 0.1, Vector3(-0.04, 0.515, -0.2), Color("ffd166"), ghost)
			chair = "vinilo"
		"baja":
			# Losa gruesa de madera sobre patas cortas y anchas, con cojines.
			var wood := FurnitureModels._c("madera", Color("b07a4a"))
			FurnitureModels._rbox(root, Vector3(0.86, 0.08, 0.72), Vector3(0, 0.41, 0), wood, ghost, 0.02)
			for x in [-0.33, 0.33]:
				FurnitureModels._rbox(root, Vector3(0.1, 0.37, 0.6), Vector3(x, 0.185, 0), wood.darkened(0.2), ghost, 0.012)
			FurnitureModels._box(root, Vector3(0.6, 0.004, 0.2), Vector3(0, 0.452, 0), Color("e8dcc4"), ghost)
			FurnitureModels._cyl(root, 0.05, 0.04, 0.07, Vector3(0.12, 0.485, 0.05), Color("f3efe7"), ghost)
			FurnitureModels._cyl(root, 0.03, 0.025, 0.04, Vector3(-0.08, 0.47, 0.02), Color("f3efe7"), ghost)
			chair = "cojin"
		"marmol":
			var stone := FurnitureModels._c("piedra", Color("f2f0eb"))
			FurnitureModels._cyl(root, 0.05, 0.22, 0.4, Vector3(0, 0.2, 0), FurnitureModels.BRASS, ghost)
			FurnitureModels._rbox(root, Vector3(0.84, 0.02, 0.84), Vector3(0, 0.395, 0), FurnitureModels.BRASS, ghost, 0.006)
			FurnitureModels._rbox(root, Vector3(0.82, 0.05, 0.82), Vector3(0, 0.425, 0), stone, ghost, 0.014)
			for k in 3:
				var vein := FurnitureModels._box(root, Vector3(0.6 - k * 0.12, 0.003, 0.014), Vector3(-0.05 + k * 0.06, 0.451, -0.2 + k * 0.18), stone.darkened(0.38) if stone.v > 0.5 else stone.lightened(0.55), ghost)
				vein.rotation.y = 0.5 - k * 0.3
			_candle(root, Vector3(0.14, 0.45, 0.1), ghost)
			chair = "concha"
		"industrial":
			# Marco de tubo y tablero de tablas de madera recuperada.
			var metal := FurnitureModels._c("metal", Color("5b6168"))
			var wood := FurnitureModels._c("madera", Color("8a5a35"))
			for corner in [Vector3(-0.33, 0, -0.33), Vector3(0.33, 0, -0.33), Vector3(-0.33, 0, 0.33), Vector3(0.33, 0, 0.33)]:
				FurnitureModels._cyl(root, 0.022, 0.022, 0.41, corner + Vector3(0, 0.205, 0), metal, ghost)
				FurnitureModels._cyl(root, 0.03, 0.03, 0.015, corner + Vector3(0, 0.0075, 0), metal.darkened(0.2), ghost)
			for z in [-0.33, 0.33]:
				FurnitureModels._box(root, Vector3(0.7, 0.025, 0.025), Vector3(0, 0.1, z), metal, ghost)
				FurnitureModels._box(root, Vector3(0.7, 0.025, 0.025), Vector3(0, 0.39, z), metal, ghost)
			FurnitureModels._box(root, Vector3(0.025, 0.025, 0.66), Vector3(0, 0.1, 0), metal, ghost)
			for k in 4:
				FurnitureModels._rbox(root, Vector3(0.8, 0.04, 0.195), Vector3(0, 0.425, -0.293 + k * 0.195), wood.lightened(0.06 * (k % 2)), ghost, 0.01)
			chair = "chapa"
		_:
			# Pino: tablero cuadrado con faldón y cuatro patas que se estrechan.
			var wood := FurnitureModels._c("madera", FurnitureModels.LIGHT_WOOD)
			var edge := FurnitureModels._c("borde", FurnitureModels.WOOD)
			FurnitureModels._rbox(root, Vector3(0.8, 0.045, 0.8), Vector3(0, 0.43, 0), wood, ghost, 0.014)
			for k in 4:
				var a := k * PI / 2.0
				var apron := FurnitureModels._box(root, Vector3(0.62, 0.06, 0.025), Vector3(sin(a) * 0.32, 0.375, cos(a) * 0.32), edge, ghost)
				apron.rotation.y = a
			for corner in [Vector3(-0.33, 0, -0.33), Vector3(0.33, 0, -0.33), Vector3(-0.33, 0, 0.33), Vector3(0.33, 0, 0.33)]:
				FurnitureModels._cyl(root, 0.028, 0.02, 0.41, corner + Vector3(0, 0.205, 0), edge, ghost)
	if style != "baja" and style != "diner":
		FurnitureModels._vase(root, Vector3(0, 0.45, 0), ghost)
	for offset in RestaurantLayout.SEAT_OFFSETS[int(def.get("plazas", 2))]:
		var s := Vector3(offset.x, 0, offset.y)
		var away := s.normalized()
		_chair(root, s, away, chair, ghost)


static func _candle(root: Node3D, at: Vector3, ghost: bool) -> void:
	FurnitureModels._cyl(root, 0.03, 0.035, 0.02, at + Vector3(0, 0.01, 0), FurnitureModels.BRASS, ghost)
	FurnitureModels._cyl(root, 0.006, 0.008, 0.03, at + Vector3(0, 0.03, 0), FurnitureModels.BRASS, ghost)
	FurnitureModels._glow(FurnitureModels._cyl(root, 0.018, 0.018, 0.09, at + Vector3(0, 0.09, 0), Color("fff4dc"), ghost), ghost)


## Una silla en `s` con el respaldo hacia `away` (lejos de la mesa).
static func _chair(root: Node3D, s: Vector3, away: Vector3, kind: String, ghost: bool) -> void:
	var side := Vector3(away.z, 0, away.x)
	var across_x := absf(away.x) > 0.5
	# Tamaño de una pieza que va "a lo ancho" del respaldo.
	var wide := func(w: float, h: float, d: float) -> Vector3:
		return Vector3(d, h, w) if across_x else Vector3(w, h, d)
	# Gira una pieza alrededor del eje "a lo ancho" (respaldo reclinado hacia fuera).
	var recline := func(m: MeshInstance3D, angle: float) -> void:
		if across_x:
			m.rotation.z = -angle * signf(away.x)
		else:
			m.rotation.x = angle * signf(away.z)
	var legs := func(color: Color, h: float, spread: float, thick: float) -> void:
		for a in [-1.0, 1.0]:
			for b in [-1.0, 1.0]:
				FurnitureModels._box(root, Vector3(thick, h, thick), s + side * a * spread + away * b * spread + Vector3(0, h / 2.0, 0), color, ghost)
	# Patas redondas algo abiertas, con travesaños a los lados.
	var round_legs := func(color: Color, top: float, spread: float, splay: float, radius: float, rails: bool) -> void:
		for a in [-1.0, 1.0]:
			for b in [-1.0, 1.0]:
				var foot: Vector3 = s + side * a * (spread + splay) + away * b * (spread + splay)
				FurnitureModels._rod(root, s + side * a * spread + away * b * spread + Vector3(0, top, 0), foot, radius, color, ghost)
		if rails:
			for a in [-1.0, 1.0]:
				FurnitureModels._box(root, wide.call(0.012, 0.012, spread * 2.0 + splay), s + side * a * (spread + splay * 0.6) + Vector3(0, top * 0.35, 0), color, ghost)
	match kind:
		"terciopelo", "concha":
			var fabric := FurnitureModels._c("tela", FurnitureModels.VELVET)
			round_legs.call(FurnitureModels.BRASS, 0.13, 0.14, 0.02, 0.016, false)
			FurnitureModels._rbox(root, Vector3(0.38, 0.03, 0.38), s + Vector3(0, 0.125, 0), FurnitureModels.BRASS, ghost, 0.008)
			FurnitureModels._rbox(root, Vector3(0.37, 0.07, 0.37), s + Vector3(0, 0.17, 0), fabric, ghost, 0.03)
			if kind == "concha":
				# Respaldo en concha: gajos acolchados en abanico.
				for k in 5:
					var t := (k - 2) / 2.0
					var g := FurnitureModels._rbox(root, wide.call(0.085, 0.34 - absf(t) * 0.08, 0.07), s + side * t * 0.13 + away * (0.16 + absf(t) * 0.02) + Vector3(0, 0.36 - absf(t) * 0.04, 0), fabric.lightened(0.05 * (k % 2)), ghost, 0.03)
					if across_x:
						g.rotation.x = -t * 0.25
					else:
						g.rotation.z = t * 0.25
				FurnitureModels._box(root, wide.call(0.34, 0.02, 0.03), s + away * 0.15 + Vector3(0, 0.2, 0), FurnitureModels.BRASS, ghost)
			else:
				# Respaldo acolchado con marco de latón y botones.
				for a2 in [-1.0, 1.0]:
					FurnitureModels._cyl(root, 0.014, 0.014, 0.46, s + side * a2 * 0.165 + away * 0.17 + Vector3(0, 0.37, 0), FurnitureModels.BRASS, ghost)
					FurnitureModels._sphere(root, 0.022, s + side * a2 * 0.165 + away * 0.17 + Vector3(0, 0.61, 0), FurnitureModels.BRASS, ghost)
				FurnitureModels._box(root, wide.call(0.33, 0.025, 0.03), s + away * 0.17 + Vector3(0, 0.59, 0), FurnitureModels.BRASS, ghost)
				FurnitureModels._rbox(root, wide.call(0.31, 0.34, 0.08), s + away * 0.155 + Vector3(0, 0.4, 0), fabric, ghost, 0.035)
				for k in 3:
					FurnitureModels._sphere(root, 0.012, s + away * 0.112 + side * (k - 1) * 0.08 + Vector3(0, 0.45 - (k % 2) * 0.07, 0), fabric.darkened(0.25), ghost)
		"rejilla":
			# Silla de bistró: asiento redondo de mimbre con aro y respaldo curvado de varilla.
			var metal := FurnitureModels._c("metal", FurnitureModels.IRON)
			var cane := FurnitureModels._c("tela", Color("d8b67a"))
			round_legs.call(metal, 0.15, 0.11, 0.03, 0.011, false)
			FurnitureModels._ring(root, 0.12, 0.008, s + Vector3(0, 0.06, 0), metal, ghost)
			FurnitureModels._cyl(root, 0.19, 0.19, 0.03, s + Vector3(0, 0.15, 0), metal, ghost)
			FurnitureModels._cyl(root, 0.18, 0.18, 0.035, s + Vector3(0, 0.168, 0), cane, ghost)
			for k in 4:
				FurnitureModels._box(root, Vector3(0.34, 0.002, 0.012), s + Vector3(0, 0.1865, 0), cane.darkened(0.15), ghost).rotation.y = k * PI / 4.0
			for k in 5:
				var t := (k - 2) / 2.0
				FurnitureModels._box(root, Vector3(0.016, 0.34, 0.016), s + side * t * 0.15 + away * (0.16 - absf(t) * 0.03) + Vector3(0, 0.34, 0), metal, ghost)
			FurnitureModels._rbox(root, wide.call(0.34, 0.12, 0.03), s + away * 0.15 + Vector3(0, 0.46, 0), cane, ghost, 0.01)
			FurnitureModels._box(root, wide.call(0.36, 0.022, 0.034), s + away * 0.15 + Vector3(0, 0.53, 0), metal, ghost)
		"tapizada":
			# Silla de roble tapizada: patas que se estrechan, asiento y respaldo mullidos.
			var fabric := FurnitureModels._c("tela", Color("2f6b5e"))
			var oak := Color("8a5a35")
			round_legs.call(oak, 0.14, 0.15, 0.005, 0.02, true)
			FurnitureModels._rbox(root, Vector3(0.39, 0.03, 0.39), s + Vector3(0, 0.135, 0), oak, ghost, 0.01)
			FurnitureModels._rbox(root, Vector3(0.37, 0.07, 0.37), s + Vector3(0, 0.18, 0), fabric, ghost, 0.03)
			for a2 in [-1.0, 1.0]:
				FurnitureModels._box(root, Vector3(0.04, 0.46, 0.04), s + side * a2 * 0.165 + away * 0.175 + Vector3(0, 0.37, 0), oak, ghost)
			var back := FurnitureModels._rbox(root, wide.call(0.32, 0.32, 0.08), s + away * 0.16 + Vector3(0, 0.39, 0), fabric, ghost, 0.035)
			recline.call(back, 0.05)
			FurnitureModels._rbox(root, wide.call(0.4, 0.045, 0.07), s + away * 0.175 + Vector3(0, 0.6, 0), oak, ghost, 0.015)
		"carcasa":
			# Asiento de carcasa redondeada sobre cuatro patas de madera abiertas con travesaños.
			var fabric := FurnitureModels._c("tela", Color("9fb7a6"))
			var wood := FurnitureModels._c("madera", FurnitureModels.LIGHT_WOOD)
			round_legs.call(wood, 0.15, 0.11, 0.035, 0.016, true)
			var seat := FurnitureModels._sphere(root, 0.2, s + Vector3(0, 0.17, 0), fabric, ghost)
			seat.scale = Vector3(1.0, 0.22, 1.0)
			var shell := FurnitureModels._sphere(root, 0.2, s + away * 0.13 + Vector3(0, 0.33, 0), fabric, ghost)
			shell.scale = wide.call(1.0, 0.85, 0.3)
			var pad := FurnitureModels._sphere(root, 0.15, s + Vector3(0, 0.2, 0), fabric.lightened(0.1), ghost)
			pad.scale = Vector3(1.0, 0.15, 1.0)
		"vinilo":
			# Diner: vinilo brillante con ribete blanco y patas cromadas.
			var fabric := FurnitureModels._c("tela", Color("b5443b"))
			var chrome := Color("d8dde2")
			round_legs.call(chrome, 0.13, 0.13, 0.015, 0.014, false)
			FurnitureModels._cyl(root, 0.19, 0.19, 0.02, s + Vector3(0, 0.14, 0), chrome, ghost)
			FurnitureModels._set_finish(FurnitureModels._cyl(root, 0.18, 0.19, 0.06, s + Vector3(0, 0.18, 0), fabric, ghost), "vinilo", ghost)
			FurnitureModels._ring(root, 0.18, 0.008, s + Vector3(0, 0.21, 0), Color("f2f0eb"), ghost)
			for a2 in [-1.0, 1.0]:
				FurnitureModels._cyl(root, 0.013, 0.013, 0.32, s + side * a2 * 0.15 + away * 0.15 + Vector3(0, 0.3, 0), chrome, ghost)
			var back := FurnitureModels._set_finish(FurnitureModels._rbox(root, wide.call(0.36, 0.22, 0.08), s + away * 0.16 + Vector3(0, 0.43, 0), fabric, ghost, 0.035), "vinilo", ghost)
			recline.call(back, 0.08)
			for k in 2:
				var stripe := FurnitureModels._box(root, wide.call(0.3, 0.012, 0.082), s + away * 0.16 + Vector3(0, 0.4 + k * 0.06, 0), Color("f2f0eb"), ghost)
				recline.call(stripe, 0.08)
		"chapa":
			# Silla de chapa con respaldo de lamas y asiento algo curvado.
			var metal := FurnitureModels._c("metal", Color("5b6168"))
			round_legs.call(metal, 0.14, 0.14, 0.025, 0.012, true)
			FurnitureModels._rbox(root, Vector3(0.37, 0.025, 0.37), s + Vector3(0, 0.155, 0), metal, ghost, 0.01)
			FurnitureModels._box(root, wide.call(0.37, 0.04, 0.02), s - away * 0.18 + Vector3(0, 0.14, 0), metal, ghost)
			for a2 in [-1.0, 1.0]:
				FurnitureModels._box(root, Vector3(0.022, 0.42, 0.022), s + side * a2 * 0.165 + away * 0.17 + Vector3(0, 0.36, 0), metal, ghost)
			for k in 3:
				var slat := FurnitureModels._rbox(root, wide.call(0.33, 0.05, 0.018), s + away * 0.172 + Vector3(0, 0.38 + k * 0.075, 0), metal.lightened(0.12), ghost, 0.006)
				recline.call(slat, 0.06)
		"cojin":
			# Dos cojines mullidos apilados en el suelo y un respaldo bajo de madera.
			var fabric := FurnitureModels._c("tela", Color("5d7a4f"))
			var wood := FurnitureModels._c("madera", Color("b07a4a"))
			FurnitureModels._rbox(root, Vector3(0.42, 0.08, 0.42), s + Vector3(0, 0.04, 0), fabric.darkened(0.2), ghost, 0.035)
			FurnitureModels._rbox(root, Vector3(0.38, 0.08, 0.38), s + Vector3(0, 0.115, 0), fabric, ghost, 0.035)
			FurnitureModels._sphere(root, 0.014, s + Vector3(0, 0.157, 0), fabric.darkened(0.3), ghost)
			FurnitureModels._rbox(root, wide.call(0.4, 0.26, 0.05), s + away * 0.19 + Vector3(0, 0.15, 0), wood, ghost, 0.015)
			FurnitureModels._rbox(root, wide.call(0.3, 0.1, 0.06), s + away * 0.16 + Vector3(0, 0.22, 0), fabric.lightened(0.1), ghost, 0.03)
		_:
			# Pino: patas con travesaños, asiento con cojín y respaldo de tres listones.
			var wood := FurnitureModels._c("madera", FurnitureModels.LIGHT_WOOD)
			var cushion := FurnitureModels._c("tela", FurnitureModels.CUSHION)
			var dark := FurnitureModels._c("borde", FurnitureModels.WOOD)
			round_legs.call(dark, 0.13, 0.15, 0.008, 0.018, true)
			FurnitureModels._rbox(root, Vector3(0.38, 0.035, 0.38), s + Vector3(0, 0.14, 0), wood, ghost, 0.01)
			FurnitureModels._rbox(root, Vector3(0.32, 0.035, 0.31), s + Vector3(0, 0.17, -0.0) - away * 0.02, cushion, ghost, 0.016)
			for a2 in [-1.0, 1.0]:
				FurnitureModels._box(root, Vector3(0.036, 0.46, 0.036), s + side * a2 * 0.165 + away * 0.17 + Vector3(0, 0.37, 0), dark, ghost)
			for k in 3:
				FurnitureModels._box(root, Vector3(0.03, 0.26, 0.03), s + side * (k - 1) * 0.08 + away * 0.17 + Vector3(0, 0.42, 0), wood, ghost)
			FurnitureModels._rbox(root, wide.call(0.38, 0.06, 0.045), s + away * 0.17 + Vector3(0, 0.58, 0), dark, ghost, 0.012)
			FurnitureModels._box(root, wide.call(0.32, 0.03, 0.035), s + away * 0.17 + Vector3(0, 0.28, 0), dark, ghost)
