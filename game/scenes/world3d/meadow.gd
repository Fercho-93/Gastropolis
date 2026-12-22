class_name Meadow
extends Node3D
## Lo que rodea al local: un prado con hierba y flores que mueve el viento, árboles y arbustos
## de hojas y la calle de adoquines, todo deshaciéndose en la bruma. Todo se dibuja en pocas
## piezas: el suelo va en trozos (cada uno admite un número limitado de luces) y la hierba, en
## una MultiMesh por trozo.

const GROUND := preload("res://scenes/world3d/prado.gdshader")
const HAZE := preload("res://scenes/world3d/prado_bruma.gdshader")
const GRASS := preload("res://scenes/world3d/hierba.gdshader")
const LEAVES := preload("res://scenes/world3d/follaje.gdshader")
const CHUNK := 6.0
## Altura del suelo de fuera (un escalón por debajo del local).
const LEVEL := -0.15
## Metros que tarda el prado en perderse en la bruma.
const REACH := 9.0
## Matas de hierba por metro cuadrado, según el ajuste «Efectos».
const DENSITY := { "todos": 18.0, "pocos": 8.0, "ninguno": 0.0 }
## Tope de matas (con el ajuste al completo): en un local enorme la hierba sale más rala.
const MAX_TUFTS := 7600
const FLOWERS := [Color("fbf6ea"), Color("f2a7b5"), Color("f4cf5f"), Color("b9a3e0"), Color("e8806a")]
## Verdes de las copas: [sombra, medio, luz].
const CANOPY := [
	[Color("3f6b4a"), Color("6d9a4c"), Color("b7c866")],
	[Color("4a7350"), Color("83a550"), Color("d3cd6c")],
	[Color("8a5f4a"), Color("d08a5a"), Color("f0bd7e")],
	[Color("a8637a"), Color("e39aa6"), Color("fbd3cf")],
]

static var _meshes := {}
static var _mats := {}

var plot: Rect2
## La calle, de x a y; el local (sin hierba) y el hueco que ocupa.
var street: Vector2
var indoor: Rect2
var _rng := RandomNumberGenerator.new()
## Dónde crece cada cosa: trozo -> [Transform3D].
var tufts := {}
var blooms := {}


## `plot_area`: parcela que se ve nítida; `street_strip`: calle (x de principio y fin);
## `building`: el local con su acera, donde no crece nada.
func setup(plot_area: Rect2, street_strip: Vector2, building: Rect2) -> void:
	plot = plot_area
	street = street_strip
	indoor = building
	_rng.seed = 5
	_ground()
	_grass()
	_plants()


# --- Suelo -------------------------------------------------------------------------------

func _ground() -> void:
	var near := _ground_material(GROUND)
	var x := plot.position.x
	while x < plot.end.x - 0.01:
		var sx := minf(CHUNK, plot.end.x - x)
		var z := plot.position.y
		while z < plot.end.y - 0.01:
			var sz := minf(CHUNK, plot.end.y - z)
			_plane(Rect2(x, z, sx, sz), near)
			z += sz
		x += sx
	var far := _ground_material(HAZE)
	far.set_shader_parameter("plot", Vector4(plot.position.x, plot.position.y, plot.end.x, plot.end.y))
	far.set_shader_parameter("reach", REACH)
	var out := plot.grow(REACH + 1.5)
	_plane(Rect2(out.position, Vector2(out.size.x, plot.position.y - out.position.y)), far)
	_plane(Rect2(out.position.x, plot.end.y, out.size.x, out.end.y - plot.end.y), far)
	_plane(Rect2(out.position.x, plot.position.y, plot.position.x - out.position.x, plot.size.y), far)
	_plane(Rect2(plot.end.x, plot.position.y, out.end.x - plot.end.x, plot.size.y), far)


func _ground_material(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("blotches", PaintLook.BLOTCHES)
	mat.set_shader_parameter("brush", PaintLook.BRUSH)
	mat.set_shader_parameter("cobbles", PaintLook.COBBLES)
	mat.set_shader_parameter("street", street)
	return mat


## El césped del solar (las casillas del local aún sin suelo), igual que el prado.
static func lot_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = GROUND
	mat.set_shader_parameter("blotches", PaintLook.BLOTCHES)
	mat.set_shader_parameter("brush", PaintLook.BRUSH)
	mat.set_shader_parameter("street", Vector2(-1000, -1001))
	return mat


func _plane(r: Rect2, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = r.size
	m.mesh = plane
	m.material_override = mat
	m.position = Vector3(r.get_center().x, LEVEL, r.get_center().y)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


# --- Hierba y flores ---------------------------------------------------------------------

func _grass() -> void:
	_grow()
	for key in tufts:
		_scatter(_tuft_mesh(), tufts[key], false)
	for key in blooms:
		_scatter(_flower_mesh(), blooms[key], true)


## Reparte las matas y las flores por el prado.
func _grow() -> void:
	var density: float = DENSITY.get(FxSettings.quality(), DENSITY["todos"])
	if density <= 0.0:
		return
	var area := plot.grow(REACH * 0.7)
	var most := MAX_TUFTS * density / float(DENSITY["todos"])
	var planted := 0
	# La mitad de los intentos cae en el local, en la calle o en la bruma.
	density = minf(density, most * 2.0 / area.get_area())
	for i in int(area.get_area() * density):
		if planted >= most:
			break
		var at := Vector2(_rng.randf_range(area.position.x, area.end.x), _rng.randf_range(area.position.y, area.end.y))
		var clear := clearance(at)
		if clear < 0.04:
			continue
		var away := _away(at)
		# Hacia la bruma hay cada vez menos y más baja.
		var left := 1.0 - away / (REACH * 0.7)
		if _rng.randf() > left * left + 0.05:
			continue
		var key := Vector2i(floori(at.x / CHUNK), floori(at.y / CHUNK))
		# Junto a las paredes y el bordillo nadie siega: ahí sube más.
		var tall := _rng.randf_range(0.75, 1.15) * (1.0 + 0.55 * smoothstep(0.5, 0.05, clear)) * lerpf(0.55, 1.0, left)
		var spot := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1.0, tall, 1.0)), Vector3(at.x, LEVEL, at.y))
		# Las flores salen a rodales, no salpicadas por igual.
		var patch := sin(at.x * 0.9 + 1.7) * sin(at.y * 0.8 + 0.4) + 0.4 * sin(at.x * 2.3 + at.y * 1.7)
		var target := blooms if patch > 0.5 and _rng.randf() < 0.3 and away < 3.0 else tufts
		if not target.has(key):
			target[key] = []
		target[key].append(spot)
		planted += 1


## Lo que falta desde un punto hasta lo que no es prado (negativo: está encima).
func clearance(at: Vector2) -> float:
	var road := maxf(street.x - at.x, at.x - street.y)
	var d := Vector2(maxf(indoor.position.x - at.x, at.x - indoor.end.x), maxf(indoor.position.y - at.y, at.y - indoor.end.y))
	return minf(road, maxf(d.x, d.y))


## Metros que hay de un punto a la parcela (0 dentro).
func _away(at: Vector2) -> float:
	return Vector2(maxf(maxf(plot.position.x - at.x, at.x - plot.end.x), 0.0), maxf(maxf(plot.position.y - at.y, at.y - plot.end.y), 0.0)).length()


func _scatter(mesh: Mesh, spots: Array, flowers: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = flowers
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
		if flowers:
			mm.set_instance_color(i, FLOWERS[_rng.randi() % FLOWERS.size()])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = _material("hierba", GRASS)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


static func _material(key: String, shader: Shader) -> ShaderMaterial:
	if not _mats.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = shader
		if shader == GRASS:
			mat.set_shader_parameter("blotches", PaintLook.BLOTCHES)
		_mats[key] = mat
	return _mats[key]


## Mata de briznas anchas, como trazos de pincel. UV.y = altura (0 abajo, 1 en la punta).
static func _tuft_mesh() -> ArrayMesh:
	return _cached("mata", func(st: SurfaceTool, rng: RandomNumberGenerator):
		for i in 7:
			_blade(st, rng, rng.randf_range(0.1, 0.19), Color(rng.randf(), 0, 0, 0)))


static func _flower_mesh() -> ArrayMesh:
	return _cached("flor", func(st: SurfaceTool, rng: RandomNumberGenerator):
		for i in 3:
			_blade(st, rng, 0.12, Color(0.3, 0.3, 0.3, 0))
		for i in 3:
			# Cabezuela de cinco pétalos, algo inclinada.
			var c := Vector3(rng.randf_range(-0.09, 0.09), rng.randf_range(0.17, 0.25), rng.randf_range(-0.09, 0.09))
			var r := rng.randf_range(0.032, 0.045)
			for k in 5:
				for a in [-1.0, -0.35, 0.35]:
					var from: float = k * TAU / 5.0 + a * 0.55
					for p in [c, c + Vector3(cos(from), 0.25, sin(from)) * r, c + Vector3(cos(from + 0.4), 0.25, sin(from + 0.4)) * r]:
						st.set_color(Color(1, 1, 1, 1))
						st.set_uv(Vector2(0, 1))
						st.add_vertex(p))


static func _blade(st: SurfaceTool, rng: RandomNumberGenerator, tall: float, color: Color) -> void:
	var a := rng.randf() * TAU
	var side := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.018, 0.028)
	var foot := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
	var lean := Vector3(rng.randf_range(-0.07, 0.07), tall, rng.randf_range(-0.07, 0.07))
	for p in [[foot - side, 0.0], [foot + side, 0.0], [foot + lean, 1.0]]:
		st.set_color(color)
		st.set_uv(Vector2(0, p[1]))
		st.add_vertex(p[0])


static func _cached(key: String, draw: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(key)
		draw.call(st, rng)
		_meshes[key] = st.commit()
	return _meshes[key]


# --- Árboles y arbustos ------------------------------------------------------------------

func _plants() -> void:
	var w := indoor.end.x
	var h := indoor.end.y
	# En la parcela, pocos y pequeños (no tapan el local) y arriates junto a él.
	tree(self, Vector3(w + 1.3, 0, 0.6), 1.0, 0)
	tree(self, Vector3(w + 1.6, 0, h + 1.1), 0.9, 1)
	tree(self, Vector3(1.2, 0, h + 1.5), 0.95, 0)
	FixtureModels.flower_bed(self, Vector3(w * 0.45, 0, h + 0.9), 2.4, false)
	FixtureModels.flower_bed(self, Vector3(w + 1.1, 0, h * 0.5), 2.0, true)
	# Arboleda del fondo: enmarca el local por detrás y al otro lado de la calle.
	var z := plot.position.y
	var x := indoor.position.x + 1.0
	var i := 0
	while x < plot.end.x + 3.0:
		tree(self, Vector3(x, LEVEL, z - 0.7 - 1.3 * (i % 2)), 1.35 + 0.3 * ((i * 7) % 3) / 2.0, [0, 1, 3, 0, 2][i % 5])
		bush(self, Vector3(x + 1.2, LEVEL, z + 0.4), 0.5 + 0.12 * (i % 3), i % 2)
		x += 2.7
		i += 1
	z = plot.position.y + 0.5
	while z < plot.end.y + 2.0:
		tree(self, Vector3(street.x - 1.5 - 0.9 * (i % 2), LEVEL, z), 1.3 + 0.25 * (i % 3), [1, 0, 2, 0, 3][i % 5])
		bush(self, Vector3(street.x - 0.6, LEVEL, z + 1.5), 0.45 + 0.1 * (i % 3), (i + 1) % 2)
		z += 3.1
		i += 1
	# Unos arbustos rompen las esquinas del prado de delante.
	for spot in [[Vector2(plot.end.x + 0.3, h * 0.3), 0.5], [Vector2(plot.end.x + 0.6, h * 0.82), 0.6], [Vector2(w * 0.72, plot.end.y + 0.5), 0.55], [Vector2(-0.4, plot.end.y + 0.3), 0.5]]:
		bush(self, Vector3(spot[0].x, LEVEL, spot[0].y), spot[1], i % 2)
		i += 1


static func tree(parent: Node3D, at: Vector3, size: float, tone: int) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = at.x * 1.7 + at.z
	parent.add_child(root)
	var bark := Color("8a6a50")
	Shapes.lathe(root, [[0.19 * size, -0.2], [0.115 * size, 0.1 * size], [0.085 * size, 0.5 * size], [0.07 * size, 1.15 * size]], Vector3.ZERO, bark, false)
	for x in [-1.0, 1.0]:
		FurnitureModels._rod(root, Vector3(0, 0.65, 0) * size, Vector3(x * 0.3, 1.1, 0.08) * size, 0.035 * size, bark, false)
	MeshMerge.merge(root, "tronco|%.2f" % size)
	_leafy(root, "copa|%d" % tone, CANOPY[tone], [
			[Vector3(0, 1.45, 0), 0.5], [Vector3(0.36, 1.22, 0.12), 0.34], [Vector3(-0.34, 1.26, 0.14), 0.36],
			[Vector3(0.06, 1.22, -0.34), 0.35], [Vector3(-0.08, 1.85, 0.02), 0.34], [Vector3(0.08, 1.2, 0.36), 0.32]], 620, 0.105, size)


static func bush(parent: Node3D, at: Vector3, size: float, tone: int) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = at.x * 2.3 + at.z
	parent.add_child(root)
	_leafy(root, "mata|%d" % tone, CANOPY[tone], [[Vector3(0, 0.42, 0), 0.5], [Vector3(0.48, 0.3, 0.1), 0.38], [Vector3(-0.44, 0.32, -0.08), 0.4]], 300, 0.13, size)


## Volumen de hojas alrededor de unas bolas [centro, radio]: hojas sueltas por fuera y un
## relleno oscuro dentro para que no se vea a través.
static func _leafy(root: Node3D, key: String, tones: Array, puffs: Array, count: int, leaf: float, size: float) -> void:
	var mesh := _cached(key, func(st: SurfaceTool, rng: RandomNumberGenerator):
		var low := INF
		var high := -INF
		for p in puffs:
			low = minf(low, p[0].y - p[1])
			high = maxf(high, p[0].y + p[1])
		var shade: Color = tones[0]
		for p in puffs:
			_ball(st, p[0], p[1] * 0.86, shade)
		var total := 0.0
		for p in puffs:
			total += p[1] * p[1]
		for p in puffs:
			for i in int(count * p[1] * p[1] / total):
				var y := rng.randf_range(-0.85, 1.0)
				var a := rng.randf() * TAU
				var out := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
				var c: Vector3 = p[0] + out * p[1] * rng.randf_range(0.82, 1.1)
				# De la sombra de abajo a la luz de arriba, con saltos entre hojas vecinas.
				var t := clampf((c.y - low) / (high - low) * 0.75 + out.y * 0.25 + rng.randf_range(-0.2, 0.2), 0.0, 1.0)
				var color: Color = (tones[0] as Color).lerp(tones[1], t * 2.0) if t < 0.5 else (tones[1] as Color).lerp(tones[2], t * 2.0 - 1.0)
				var u := out.cross(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))).normalized()
				var v := (out.cross(u) + out * rng.randf_range(-0.5, 0.5)).normalized()
				var long := leaf * rng.randf_range(0.75, 1.25)
				var tip := c + v * long
				var tail := c - v * long
				var side := u * long * 0.55
				for q in [tail, c - side, tip, tail, tip, c + side]:
					st.set_color(color)
					st.set_normal(out)
					st.add_vertex(q))
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.scale = Vector3.ONE * size
	m.material_override = _material("follaje", LEAVES)
	root.add_child(m)


static func _ball(st: SurfaceTool, c: Vector3, r: float, color: Color) -> void:
	var rings := 6
	var sides := 9
	var at := func(i: int, k: int) -> Vector3:
		var a := PI * i / rings
		var b := TAU * k / sides
		return Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b))
	for i in rings:
		for k in sides:
			for n in [at.call(i, k), at.call(i, k + 1), at.call(i + 1, k + 1), at.call(i, k), at.call(i + 1, k + 1), at.call(i + 1, k)]:
				st.set_color(color)
				st.set_normal(n)
				st.add_vertex(c + n * r)
