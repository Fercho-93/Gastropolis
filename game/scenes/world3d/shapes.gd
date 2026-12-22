class_name Shapes
extends RefCounted
## Piezas curvas de los muebles: tableros y cojines de esquinas redondas, piezas torneadas,
## tubos doblados, respaldos que envuelven y hojas. Con cajas y cilindros todo sale
## cuadrado; estas dan la silueta. Todas son «anillos» de puntos unidos entre sí (`sweep`),
## con pocas caras y normales suaves: se ven redondas y siguen siendo ligeras en el móvil.
## Las mallas se comparten (FurnitureModels._mesh), como el resto de piezas.


# --- Poner piezas ----------------------------------------------------------------------------

## Tabla, mueble o cojín de esquinas redondas. `corner` = radio de las esquinas vistas desde
## arriba; `edge` = redondeo de los cantos; `puff` = cuánto se abomba por arriba (cojines).
static func pad(root: Node3D, size: Vector3, corner: float, edge: float, pos: Vector3, color: Color, ghost: bool, puff: float = 0.0) -> MeshInstance3D:
	var mesh := FurnitureModels._mesh("pad%s,%.3f,%.3f,%.3f" % [size, corner, edge, puff], func(): return pad_mesh(size, corner, edge, puff))
	return FurnitureModels._add(root, mesh, pos, color, ghost)


## Como `pad`, pero de pie: la silueta redondeada se ve de frente (pantallas, puertas,
## espejos). `size` es ancho, alto y fondo; el frente mira a +z.
static func panel(root: Node3D, size: Vector3, corner: float, edge: float, pos: Vector3, color: Color, ghost: bool, puff: float = 0.0) -> MeshInstance3D:
	var m := pad(root, Vector3(size.x, size.z, size.y), corner, edge, pos, color, ghost, puff)
	m.rotation.x = PI / 2.0
	return m


## Pieza torneada: `profile` son puntos [radio, altura] de abajo arriba. Un punto repetido
## marca un canto vivo; si no, la curva es suave.
static func lathe(root: Node3D, profile: Array, pos: Vector3, color: Color, ghost: bool) -> MeshInstance3D:
	var mesh := FurnitureModels._mesh("torno%s" % [profile], func(): return lathe_mesh(profile))
	return FurnitureModels._add(root, mesh, pos, color, ghost)


## Tubo doblado que pasa por `points` (suavizado): patas, respaldos de varilla, grifos.
static func tube(root: Node3D, points: Array, radius: float, color: Color, ghost: bool, smooth: bool = true) -> MeshInstance3D:
	var mesh := FurnitureModels._mesh("tubo%s,%.3f,%s" % [points, radius, smooth], func(): return tube_mesh(curve(points) if smooth else points, radius))
	return FurnitureModels._add(root, mesh, Vector3.ZERO, color, ghost)


## Respaldo curvo que abraza el asiento: un trozo de cilindro de `radius` y `angle` (radianes)
## centrado en la dirección `dir`. `crown` baja los extremos (0-1) y `lean` lo abre por arriba.
static func wrap(root: Node3D, radius: float, angle: float, height: float, thick: float, dir: Vector3, pos: Vector3, color: Color, ghost: bool, crown: float = 0.0, lean: float = 0.0) -> MeshInstance3D:
	var mesh := FurnitureModels._mesh("arco%.3f,%.3f,%.3f,%.3f,%.3f,%.3f" % [radius, angle, height, thick, crown, lean], func(): return wrap_mesh(radius, angle, height, thick, crown, lean))
	var m := FurnitureModels._add(root, mesh, pos, color, ghost)
	m.rotation.y = atan2(dir.x, dir.z)
	return m


## Hoja que sale de `pos` hacia `angle`, sube con `rise` y cae en la punta con `droop`.
static func leaf(root: Node3D, length: float, width: float, rise: float, droop: float, angle: float, pos: Vector3, color: Color, ghost: bool) -> MeshInstance3D:
	var mesh := FurnitureModels._mesh("hoja%.3f,%.3f,%.3f,%.3f" % [length, width, rise, droop], func(): return leaf_mesh(length, width, rise, droop))
	var m := FurnitureModels._add(root, mesh, pos, color, ghost)
	m.rotation.y = angle
	return m


## Mantel redondo que cae con pliegues desde `radius` hasta `drop` más abajo.
static func cloth(root: Node3D, radius: float, drop: float, folds: int, pos: Vector3, color: Color, ghost: bool) -> MeshInstance3D:
	var mesh := FurnitureModels._mesh("mantel%.3f,%.3f,%d" % [radius, drop, folds], func(): return cloth_mesh(radius, drop, folds))
	return FurnitureModels._add(root, mesh, pos, color, ghost)


# --- Mallas ----------------------------------------------------------------------------------

## Une anillos de puntos (todos con los mismos) en una malla cerrada. Las normales son las
## medias de las caras de cada punto; un anillo repetido corta el suavizado (canto vivo).
static func sweep(rings: Array, cap_start: bool = true, cap_end: bool = true) -> ArrayMesh:
	var count: int = rings[0].size()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for ring in rings:
		for p in ring:
			verts.append(p)
			normals.append(Vector3.ZERO)
	for i in rings.size() - 1:
		for j in count:
			var k := (j + 1) % count
			for tri in [[i * count + j, i * count + k, (i + 1) * count + j], [i * count + k, (i + 1) * count + k, (i + 1) * count + j]]:
				var cross := (verts[tri[1]] - verts[tri[0]]).cross(verts[tri[2]] - verts[tri[0]])
				if cross.length_squared() < 1e-14:
					continue
				for v in tri:
					normals[v] -= cross
					indices.append(v)
	for end in 2:
		if not (cap_start if end == 0 else cap_end):
			continue
		var ring: Array = rings[0] if end == 0 else rings[-1]
		var center := Vector3.ZERO
		for p in ring:
			center += p / count
		var base := verts.size()
		var normal := Vector3.ZERO
		for j in count:
			normal -= (ring[j] - center).cross(ring[(j + 1) % count] - center)
		if normal.length_squared() < 1e-14:
			continue
		normal = normal.normalized() * (1.0 if end == 1 else -1.0)
		for p in [center] + ring:
			verts.append(p)
			normals.append(normal)
		for j in count:
			var a := base + 1 + j
			var b := base + 1 + (j + 1) % count
			indices.append_array([base, a, b] if end == 1 else [base, b, a])
	for i in normals.size():
		normals[i] = normals[i].normalized() if normals[i].length_squared() > 0.0 else Vector3.UP
	return _mesh_of(verts, normals, indices)


static func _mesh_of(verts: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Contorno de un rectángulo de esquinas redondas, en el sentido de x hacia y.
static func outline(w: float, h: float, r: float, steps: int = 4) -> Array:
	var out := []
	r = clampf(r, 0.0005, minf(w, h) / 2.0)
	for q in 4:
		var c := Vector2([1, -1, -1, 1][q] * (w / 2.0 - r), [1, 1, -1, -1][q] * (h / 2.0 - r))
		for k in steps + 1:
			var a := (q + float(k) / steps) * PI / 2.0
			out.append(c + Vector2(cos(a), sin(a)) * r)
	return out


static func pad_mesh(size: Vector3, corner: float, edge: float, puff: float = 0.0) -> ArrayMesh:
	var h := size.y / 2.0
	var e := minf(edge, minf(h, minf(size.x, size.z) / 2.0) * 0.98)
	var steps := 1 if e < 0.02 else 2
	# Las esquinas grandes llevan más caras; las pequeñas no se distinguen.
	var fine := 2 if corner < 0.08 else (3 if corner < 0.16 else 5)
	var rings := []
	var add := func(inset: float, y: float) -> void:
		var ring := []
		for p in outline(size.x - inset * 2.0, size.z - inset * 2.0, maxf(corner - inset, 0.001), fine):
			ring.append(Vector3(p.x, y, p.y))
		rings.append(ring)
	for k in steps + 1:
		var a := k * PI / 2.0 / steps
		add.call(e * (1.0 - sin(a)), -h + e * (1.0 - cos(a)))
	for k in steps + 1:
		var a := k * PI / 2.0 / steps
		add.call(e * (1.0 - cos(a)), h - e + e * sin(a))
	if puff > 0.0:
		var reach := minf(size.x, size.z) / 2.0 - e
		add.call(e + reach * 0.3, h + puff * 0.6)
		add.call(e + reach * 0.65, h + puff * 0.95)
	return sweep(rings)


static func lathe_mesh(profile: Array) -> ArrayMesh:
	var widest := 0.0
	for p in profile:
		widest = maxf(widest, p[0])
	var sides := 7 if widest < 0.045 else (10 if widest < 0.1 else (16 if widest < 0.22 else 24))
	var rings := []
	for p in profile:
		var ring := []
		for j in sides:
			var a := j * TAU / sides
			ring.append(Vector3(cos(a) * p[0], p[1], sin(a) * p[0]))
		rings.append(ring)
	return sweep(rings, profile[0][0] > 0.0, profile[-1][0] > 0.0)


## Curva suave que pasa por los puntos (Catmull-Rom).
static func curve(points: Array, per_segment: int = 3) -> Array:
	if points.size() < 3:
		return points
	var out := []
	for i in points.size() - 1:
		var a: Vector3 = points[maxi(i - 1, 0)]
		var d: Vector3 = points[mini(i + 2, points.size() - 1)]
		for k in per_segment:
			out.append((points[i] as Vector3).cubic_interpolate(points[i + 1], a, d, float(k) / per_segment))
	out.append(points[-1])
	return out


static func tube_mesh(points: Array, radius: float) -> ArrayMesh:
	var sides := 4 if radius < 0.01 else (6 if radius < 0.03 else 8)
	var rings := []
	var u := Vector3.ZERO
	for i in points.size():
		var t: Vector3 = ((points[mini(i + 1, points.size() - 1)] as Vector3) - points[maxi(i - 1, 0)]).normalized()
		if i == 0:
			u = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT)
		# El anillo gira lo justo para seguir la curva, sin retorcerse.
		u = (u - t * u.dot(t)).normalized()
		var v := u.cross(t)
		var ring := []
		for j in sides:
			var a := j * TAU / sides
			ring.append(points[i] + (u * cos(a) + v * sin(a)) * radius)
		rings.append(ring)
	return sweep(rings)


static func wrap_mesh(radius: float, angle: float, height: float, thick: float, crown: float, lean: float) -> ArrayMesh:
	var steps := clampi(int(angle / 0.3), 3, 10)
	var rings := []
	for i in steps + 1:
		# Los dos últimos anillos de cada lado se cierran para rematar en redondo.
		var t := i * 2.0 / steps - 1.0
		var a := t * angle / 2.0
		var h := height * (1.0 - crown * t * t)
		var dir := Vector3(sin(a), 0, cos(a))
		var ring := []
		for p in outline(thick, h, thick * 0.5, 2):
			var y: float = p.y + h / 2.0
			ring.append(dir * (radius + p.x + lean * y) + Vector3(0, y, 0))
		rings.append(ring)
	for side in 2:
		var ring: Array = rings[0] if side == 0 else rings[-1]
		var center := Vector3.ZERO
		for p in ring:
			center += p / ring.size()
		var a := (angle / 2.0) * (-1.0 if side == 0 else 1.0)
		var out := Vector3(cos(a), 0, -sin(a)) * (-1.0 if side == 0 else 1.0)
		var tip := []
		for p in ring:
			tip.append(center + (p - center) * Vector3(0.55, 0.92, 0.55) + out * thick * 0.35)
		if side == 0:
			rings.push_front(tip)
		else:
			rings.push_back(tip)
	return sweep(rings)


## Hoja doblada por el nervio, hacia +x, con las dos caras (se ve también por debajo).
static func leaf_mesh(length: float, width: float, rise: float, droop: float) -> ArrayMesh:
	var steps := 4
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var mid := []
	for i in steps + 1:
		var t := float(i) / steps
		mid.append(Vector3(length * t, rise * t - droop * t * t, 0))
	for face in 2:
		for i in steps + 1:
			var t := float(i) / steps
			var half := width / 2.0 * sin(PI * pow(t, 0.75)) + 0.003
			var along: Vector3 = (mid[mini(i + 1, steps)] - mid[maxi(i - 1, 0)]).normalized()
			var up := Vector3(-along.y, along.x, 0)
			for side in [-1.0, 0.0, 1.0]:
				verts.append(mid[i] + Vector3(0, 0, half * side) + up * half * 0.35 * absf(side))
				var n := (up - Vector3(0, 0, side * 0.33)).normalized()
				normals.append(n if face == 0 else -n)
		var base := face * (steps + 1) * 3
		for i in steps:
			for s in 2:
				var a := base + i * 3 + s
				var quad := [a, a + 3, a + 1, a + 1, a + 3, a + 4]
				if face == 1:
					quad.reverse()
				indices.append_array(quad)
	return _mesh_of(verts, normals, indices)


static func cloth_mesh(radius: float, drop: float, folds: int) -> ArrayMesh:
	var sides := folds * 4
	var rings := []
	# De abajo arriba: el vuelo con pliegues, el canto redondo de la mesa y la parte plana.
	for step in [[1.0, 1.0], [0.6, 0.7], [0.25, 0.3], [0.06, 0.0], [0.015, -0.4], [0.0, -1.0]]:
		var ring := []
		for j in sides:
			var a := j * TAU / sides
			var wave: float = maxf(step[1], 0.0)
			var r: float = radius + wave * (0.012 + 0.022 * cos(a * folds)) + minf(step[1], 0.0) * 0.025
			ring.append(Vector3(cos(a) * r, -drop * step[0], sin(a) * r))
		rings.append(ring)
	return sweep(rings, false, true)
