class_name MeshMerge
extends RefCounted
## Mallas hechas a mano para los muebles: la caja con los cantos achaflanados y la fusión de
## las piezas de un mueble en unas pocas mallas (lo que se usa en el local).


## Malla de la caja achaflanada: 6 caras, 12 chaflanes en las aristas y 8 triángulos en las
## esquinas, cada uno con su normal (sombreado plano: el chaflán se ve como un filo de luz).
static func bevel_box_mesh(size: Vector3, bevel: float) -> ArrayMesh:
	var h := size / 2.0
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.9)
	var inner := h - Vector3(b, b, b)
	# Arrays normales: las lambdas copian los Packed*Array, pero comparten los Array.
	var verts := []
	var normals := []
	var face := func(points: Array) -> void:
		var center := Vector3.ZERO
		for p in points:
			center += p
		center /= points.size()
		var n: Vector3 = (points[1] - points[0]).cross(points[2] - points[0])
		# Godot dibuja la cara delantera con los vértices en el sentido de las agujas del reloj.
		if n.dot(center) > 0.0:
			points.reverse()
		n = center.normalized() if n.length() < 0.000001 else n.normalized()
		if n.dot(center) < 0.0:
			n = -n
		for k in range(1, points.size() - 1):
			for p in [points[0], points[k], points[k + 1]]:
				verts.append(p)
				normals.append(n)
	var pt := func(axis_a: int, va: float, axis_b: int, vb: float, axis_c: int, vc: float) -> Vector3:
		var p := Vector3.ZERO
		p[axis_a] = va
		p[axis_b] = vb
		p[axis_c] = vc
		return p
	for a in 3:
		var u := (a + 1) % 3
		var v := (a + 2) % 3
		for s in [-1.0, 1.0]:
			# Cara principal.
			face.call([pt.call(a, s * h[a], u, -inner[u], v, -inner[v]), pt.call(a, s * h[a], u, inner[u], v, -inner[v]),
					pt.call(a, s * h[a], u, inner[u], v, inner[v]), pt.call(a, s * h[a], u, -inner[u], v, inner[v])])
			# Chaflán entre esta cara y la del eje siguiente.
			for t in [-1.0, 1.0]:
				face.call([pt.call(a, s * h[a], u, t * inner[u], v, -inner[v]), pt.call(a, s * h[a], u, t * inner[u], v, inner[v]),
						pt.call(a, s * inner[a], u, t * h[u], v, inner[v]), pt.call(a, s * inner[a], u, t * h[u], v, -inner[v])])
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				face.call([Vector3(sx * h.x, sy * inner.y, sz * inner.z), Vector3(sx * inner.x, sy * h.y, sz * inner.z),
						Vector3(sx * inner.x, sy * inner.y, sz * h.z)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(verts)
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(normals)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Mallas fundidas de cada mueble y color: clave -> [[malla, material, hace sombra], ...].
static var _merged := {}


## Funde las piezas del mueble en unas pocas mallas: una por acabado (madera, tela, metal...)
## y por si hacen sombra o no, con el color de cada pieza en sus vértices; lo transparente
## (cristal, agua) y lo que luce fijo (llamas, pantallas), una por material. Un mueble pasa de decenas de dibujos a unos pocos, y
## dos muebles iguales comparten las mallas fundidas. Lo que brilla (velas, pantallas,
## llamas), la mancha de sombra y las luces se quedan como estaban: DayLight los enciende.
static func merge(root: Node3D, key: String) -> void:
	var pieces: Array[MeshInstance3D] = []
	for m in root.find_children("*", "MeshInstance3D", true, false):
		if not m.is_in_group("brillo") and m.material_override != null and m.material_override.has_meta("compartido"):
			pieces.append(m)
	if pieces.size() < 2:
		return
	if not _merged.has(key):
		var buckets := {}
		for m in pieces:
			var cast := m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mat := m.material_override as StandardMaterial3D
			if mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not mat.emission_enabled:
				mat = vertex_color_material(mat)
			var bucket_key := [mat, cast]
			if not buckets.has(bucket_key):
				buckets[bucket_key] = []
			buckets[bucket_key].append(m)
		var out := []
		for bucket_key in buckets:
			out.append([fuse(root, buckets[bucket_key], bucket_key[0].vertex_color_use_as_albedo), bucket_key[0], bucket_key[1]])
		_merged[key] = out
	for m in pieces:
		m.get_parent().remove_child(m)
		m.free()
	for entry in _merged[key]:
		var mi := MeshInstance3D.new()
		mi.mesh = entry[0]
		mi.material_override = entry[1]
		if not entry[2]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


## Material de un acabado que toma el color de los vértices (para las mallas fundidas).
static func vertex_color_material(like: StandardMaterial3D) -> StandardMaterial3D:
	var key := "vc|%.3f|%.3f|%.3f" % [like.roughness, like.metallic, like.metallic_specular]
	if not FurnitureModels._materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = like.roughness
		mat.metallic = like.metallic
		mat.metallic_specular = like.metallic_specular
		PaintLook.paint(mat)
		FurnitureModels._materials[key] = mat
	return FurnitureModels._materials[key]


## Una malla con todas las piezas, cada una en su sitio respecto a `root` (sin su giro) y,
## con `colors`, con el color de su material en los vértices.
static func fuse(root: Node3D, pieces: Array, colors: bool) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var vertex_colors := PackedColorArray()
	var indices := PackedInt32Array()
	for m: MeshInstance3D in pieces:
		var xf := m.transform
		var parent := m.get_parent()
		while parent != root:
			xf = (parent as Node3D).transform * xf
			parent = parent.get_parent()
		var normal_basis := xf.basis.inverse().transposed()
		for s in m.mesh.get_surface_count():
			var arrays := m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var base := verts.size()
			var color: Color = (m.material_override as StandardMaterial3D).albedo_color
			for i in v.size():
				verts.append(xf * v[i])
				normals.append((normal_basis * n[i]).normalized())
				if colors:
					vertex_colors.append(color)
			var idx = arrays[Mesh.ARRAY_INDEX]
			if idx is PackedInt32Array and not idx.is_empty():
				for i in idx:
					indices.append(base + i)
			else:
				for i in v.size():
					indices.append(base + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	if colors:
		arrays[Mesh.ARRAY_COLOR] = vertex_colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
