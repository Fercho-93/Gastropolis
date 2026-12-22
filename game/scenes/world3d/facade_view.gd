class_name FacadeView
extends RefCounted
## Dibuja lo que el jugador pone en la fachada (ver Facade y data/fachada.json): toldo, rótulo,
## banderola, pizarra de la acera, plantas y luces. Lo que cuelga de la pared va con la
## fachada (se baja con ella cuando tapa la vista); lo que está en la acera, siempre a la vista.
## La fachada da a la calle por la izquierda (x negativa): su cara de fuera está en OUT.

const H := RestaurantLayout.WALL_HEIGHT
## Cara de fuera de la fachada (las paredes del local van por fuera del suelo).
const OUT := -0.7
const DOOR_TOP := RoomFinishes.DOOR_TOP
## Altura a la que se cuelga el toldo (justo encima de la puerta).
const AWNING_TOP := 1.45
## Centro del rótulo: corona la fachada, así se ve desde la calle y desde dentro.
const SIGN_Y := H + 0.1
const SIGN_TEXT := "MI RESTAURANTE"

var _f: RoomFinishes
var _wall: Node3D
var _ground: Node3D
var _mats := {}
## Puerta: [z de un lado, z del otro], centro y lado libre (+1 o −1: hacia donde no va la cola).
var _lo := 0.0
var _hi := 0.0
var _mid := 0.0
var _free := 1.0
## Largo de la fachada (z de 0 a h).
var _h := 0.0


func _init(finishes: RoomFinishes) -> void:
	_f = finishes
	_wall = finishes._side_full["O"]
	_ground = finishes._wall_root


func build() -> void:
	var layout := _f.sim.layout
	var rows := layout.door_rows
	if rows.is_empty():
		return
	_lo = float(rows.min()) - 0.5
	_hi = float(rows.max()) + 0.5
	_mid = (_lo + _hi) / 2.0
	_h = float(layout.size.y)
	_free = 1.0
	if layout.queue_cells.size() > 1 and layout.queue_cells[1].y > layout.reception_cell.y:
		_free = -1.0
	var facade: Facade = _f.sim.facade
	var builders := { "toldo": _awning, "cartel": _sign, "banderola": _blade, "pizarra": _board,
			"plantas": _plants, "luces": _lamps }
	for part in Facade.PARTS:
		var def := facade.item(part)
		if not def.is_empty():
			builders[part].call(def)


# --- Toldo -------------------------------------------------------------------------------

func _awning(def: Dictionary) -> void:
	var a := Color(def.get("color", "e5675f"))
	var b := Color(def.get("color2", def.get("color", "fbf6ee")))
	match def.get("forma", "plano"):
		"capota":
			_dome(a, _lo - 0.15, _hi + 0.15)
		"corrido":
			_sloped(a, b, -0.4, _h - 0.6, 0.9, 1, true)
		"marquesina":
			_canopy(a, b)
		_:
			_sloped(a, b, _lo - 0.3, _hi + 0.3, 0.9, 6, false)


## Toldo de brazos: lona inclinada (a rayas si tiene dos colores), faldón con ondas y los dos
## brazos que lo sujetan. `stripes`: cuántas rayas; `seams`: costuras cada metro (corrido).
func _sloped(a: Color, b: Color, z0: float, z1: float, depth: float, stripes: int, seams: bool) -> void:
	var drop := 0.28
	var angle := atan2(drop, depth)
	var length := sqrt(depth * depth + drop * drop)
	var width := z1 - z0
	var pivot := Node3D.new()
	pivot.position = Vector3(OUT, AWNING_TOP, 0)
	pivot.rotation.z = angle
	_wall.add_child(pivot)
	var n := maxi(stripes, int(round(width / 0.25))) if stripes > 1 else 1
	for k in n:
		var color := a if k % 2 == 0 or a == b else b
		_box(Vector3(length, 0.03, width / n + 0.002), Vector3(-length / 2.0, 0, z0 + (k + 0.5) * width / n), color, pivot)
	if seams:
		for z in range(int(ceil(z0)), int(z1)):
			_box(Vector3(length, 0.035, 0.02), Vector3(-length / 2.0, 0.002, z + 0.5), b, pivot)
	# Faldón con ondas, colgando del borde de fuera.
	var front := Vector3(OUT - depth, AWNING_TOP - drop, 0)
	var tabs := int(round(width / 0.15))
	for k in tabs:
		var z: float = z0 + (k + 0.5) * width / tabs
		var color := a if a == b or int(floor((z - z0) / (width / maxf(n, 1)))) % 2 == 0 else b
		_box(Vector3(0.02, 0.12, width / tabs + 0.002), front + Vector3(0, -0.06, z), color, _wall)
		_box(Vector3(0.02, 0.05, width / tabs * 0.6), front + Vector3(0, -0.14, z), color, _wall)
	_box(Vector3(0.05, 0.05, width), front + Vector3(0, 0.0, (z0 + z1) / 2.0), Color("d9dcdc"), _wall)
	# Brazos: desde la pared, por debajo, hasta la barra de delante.
	for z in [z0 + 0.06, z1 - 0.06]:
		_strut(Vector3(OUT, AWNING_TOP - 0.42, z), front + Vector3(0, -0.02, z), 0.03, Color("8d959b"))


## Capota: lona curvada en cuarto de círculo con sus dos laterales.
func _dome(color: Color, z0: float, z1: float) -> void:
	var r := 0.55
	var base := AWNING_TOP - r + 0.05
	var steps := 7
	for k in steps:
		var t0 := PI / 2.0 * k / steps
		var t1 := PI / 2.0 * (k + 1) / steps
		var p0 := Vector3(OUT - r * sin(t0), base + r * cos(t0), 0)
		var p1 := Vector3(OUT - r * sin(t1), base + r * cos(t1), 0)
		var seg := _box(Vector3((p1 - p0).length() + 0.01, 0.03, z1 - z0), (p0 + p1) / 2.0 + Vector3(0, 0, (z0 + z1) / 2.0), color, _wall)
		seg.rotation.z = atan2(p1.y - p0.y, p1.x - p0.x)
	for z in [z0, z1]:
		for k in 8:
			var x := -r + (k + 0.5) * r / 8.0
			var top := sqrt(maxf(r * r - x * x, 0.0))
			_box(Vector3(r / 8.0 + 0.002, top, 0.02), Vector3(OUT + x, base + top / 2.0, z), color.darkened(0.12), _wall)
	_box(Vector3(0.03, 0.06, z1 - z0), Vector3(OUT - r, base - 0.03, (z0 + z1) / 2.0), Color("c9a15a"), _wall)


## Marquesina: losa de cristal con marco de acero y dos tirantes a la pared.
func _canopy(steel: Color, glass_color: Color) -> void:
	var depth := 0.85
	var y := DOOR_TOP + 0.08
	var z0 := _lo - 0.35
	var z1 := _hi + 0.35
	var glass := _box(Vector3(depth, 0.03, z1 - z0), Vector3(OUT - depth / 2.0, y, (z0 + z1) / 2.0), _glass(glass_color), _wall)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for z in [z0, z1]:
		_box(Vector3(depth, 0.06, 0.04), Vector3(OUT - depth / 2.0, y, z), steel, _wall)
		_strut(Vector3(OUT, H - 0.04, z), Vector3(OUT - depth + 0.05, y + 0.03, z), 0.015, steel)
	_box(Vector3(0.04, 0.07, z1 - z0), Vector3(OUT - depth, y, (z0 + z1) / 2.0), steel, _wall)


# --- Rótulo ------------------------------------------------------------------------------

func _sign(def: Dictionary) -> void:
	var width := minf(2.9, _h - 0.2)
	var center := clampf(_mid, -0.4 + width / 2.0, _h - 0.6 - width / 2.0)
	var color := Color(def.get("color", "5e3a1c"))
	var ink := Color(def.get("texto", "f3e6d3"))
	var lit: bool = def.get("luz", false)
	var at := Vector3(OUT + 0.06, SIGN_Y, center)
	match def.get("forma", "tabla"):
		"caja":
			_box(Vector3(0.18, 0.46, width), at, color, _wall)
			_text(at, width, ink, 0.17, true)
		"letras":
			# Letras sueltas sobre una pletina, sin tabla detrás.
			_box(Vector3(0.05, 0.03, width - 0.3), Vector3(OUT + 0.02, H + 0.015, center), Color("8d7a55"), _wall)
			var label := _text(at + Vector3(0, -0.02, 0), width, ink, 0.03, lit, 120)
			for l in label:
				l.outline_size = 10
				l.outline_modulate = color.darkened(0.45)
		"neon":
			_box(Vector3(0.04, 0.5, width), at, Color(color, 1.0), _wall)
			for z in [-1.0, 1.0]:
				_box(Vector3(0.05, 0.04, 0.04), at + Vector3(0, 0.27, z * (width / 2.0 - 0.1)), Color("8d959b"), _wall)
			for l in _text(at, width, ink, 0.04, true, 100):
				l.outline_size = 14
				l.outline_modulate = Color(ink, 0.45)
		"azulejo":
			_box(Vector3(0.06, 0.5, width + 0.06), at, Color("2a4f9b"), _wall)
			_box(Vector3(0.08, 0.42, width - 0.04), at, color, _wall)
			for k in range(1, int(width / 0.21)):
				var z: float = center - width / 2.0 + k * 0.21
				_box(Vector3(0.085, 0.42, 0.006), Vector3(at.x, at.y, z), color.darkened(0.06), _wall)
			_box(Vector3(0.085, 0.006, width - 0.04), at, color.darkened(0.06), _wall)
			_text(at, width - 0.2, ink, 0.05, false)
		_:
			_box(Vector3(0.06, 0.5, width + 0.08), at + Vector3(0.01, 0, 0), color.darkened(0.35), _wall)
			_box(Vector3(0.08, 0.42, width), at, color, _wall)
			_text(at, width, ink, 0.05, false)
	if lit:
		_light(at + Vector3(-0.6, 0, 0), ink, 0.8, 3.0)


## El nombre en las dos caras (por fuera se lee desde la calle; por dentro, por encima de la
## pared, desde la vista de siempre). Devuelve las dos etiquetas.
func _text(at: Vector3, width: float, color: Color, depth: float, glow: bool, size := 96) -> Array:
	var out := []
	for side in [-1.0, 1.0]:
		var label := Label3D.new()
		label.text = SIGN_TEXT
		label.font = UiStyle.font(800)
		label.font_size = size
		label.outline_size = 0
		label.pixel_size = minf(0.0036, width * 0.92 / (SIGN_TEXT.length() * size * 0.62))
		label.modulate = color * (1.4 if glow else 1.0)
		label.shaded = not glow
		label.double_sided = false
		label.position = at + Vector3(side * (depth + 0.01), 0, 0)
		label.rotation.y = side * PI / 2.0
		_wall.add_child(label)
		out.append(label)
	return out


# --- Banderola ---------------------------------------------------------------------------

## Cartel perpendicular a la fachada, junto a la puerta: se ve por las dos caras.
func _blade(def: Dictionary) -> void:
	var z: float = (_hi + 0.8) if _free > 0.0 else (_lo - 0.8)
	var color := Color(def.get("color", "6d4428"))
	var ink := Color(def.get("texto", "f3e6d3"))
	var iron := Color("2b2b2b")
	_box(Vector3(0.62, 0.035, 0.035), Vector3(OUT - 0.31, 1.42, z), iron, _wall)
	_strut(Vector3(OUT, 1.22, z), Vector3(OUT - 0.4, 1.42, z), 0.02, iron)
	var center := Vector3(OUT - 0.38, 1.14, z)
	match def.get("forma", "disco"):
		"disco":
			for x in [-0.12, 0.12]:
				_box(Vector3(0.01, 0.08, 0.01), center + Vector3(x, 0.22, 0), iron, _wall)
			var disk := _cyl(0.2, 0.04, center, color)
			disk.rotation.x = PI / 2.0
			for side in [-1.0, 1.0]:
				var plate := _cyl(0.1, 0.006, center + Vector3(0, 0, side * 0.022), Color("f7f4ec"))
				plate.rotation.x = PI / 2.0
				_box(Vector3(0.018, 0.2, 0.006), center + Vector3(-0.15, 0, side * 0.022), ink, _wall)
				_box(Vector3(0.022, 0.2, 0.006), center + Vector3(0.15, 0, side * 0.022), ink, _wall)
		"caja":
			_box(Vector3(0.5, 0.3, 0.1), center, color, _wall)
			_box(Vector3(0.52, 0.32, 0.06), center, Color("8d959b"), _wall)
			_blade_text(center, "COMIDAS", ink, 0.055, true)
			_light(center, Color("fff3d6"), 0.5, 2.0)
		"chapa":
			_box(Vector3(0.44, 0.3, 0.015), center, Color("fbf6ee"), _wall)
			_box(Vector3(0.4, 0.26, 0.02), center, color, _wall)
			_blade_text(center, "CAFÉ", ink, 0.015, false)


func _blade_text(at: Vector3, text: String, color: Color, depth: float, glow: bool) -> void:
	for side in [-1.0, 1.0]:
		var label := Label3D.new()
		label.text = text
		label.font = UiStyle.font(800)
		label.font_size = 64
		label.outline_size = 0
		label.pixel_size = 0.0055 if text.length() <= 4 else 0.0036
		label.modulate = color
		label.shaded = not glow
		label.double_sided = false
		label.position = at + Vector3(0, 0, side * (depth + 0.006))
		label.rotation.y = 0.0 if side > 0.0 else PI
		_wall.add_child(label)


# --- Pizarra -----------------------------------------------------------------------------

func _board(def: Dictionary) -> void:
	var z: float = (_hi + 0.55) if _free > 0.0 else (_lo - 0.55)
	var slate := Color(def.get("color", "2b2f2c"))
	var wood := Color(def.get("color2", "a8764a"))
	var chalk := Color(def.get("texto", "f3f3ee"))
	match def.get("forma", "caballete"):
		"caballete":
			# Dos tableros apoyados formando una A, de cara a la gente que pasa por la acera.
			for side in [-1.0, 1.0]:
				var leaf := Node3D.new()
				leaf.position = Vector3(OUT - 0.75, 0.0, z + side * 0.1)
				leaf.rotation.x = side * -0.16
				_ground.add_child(leaf)
				_box(Vector3(0.46, 0.74, 0.03), Vector3(0, 0.37, 0), wood, leaf)
				_box(Vector3(0.38, 0.6, 0.035), Vector3(0, 0.4, 0), slate, leaf)
				_chalk(leaf, Vector3(0, 0.55, side * 0.02), "MENÚ\nDEL DÍA", chalk, side)
		"atril":
			_cyl(0.025, 0.85, Vector3(OUT - 0.7, 0.42, z), wood, _ground)
			_box(Vector3(0.3, 0.02, 0.3), Vector3(OUT - 0.7, 0.01, z), wood, _ground)
			var top := Node3D.new()
			top.position = Vector3(OUT - 0.7, 0.88, z)
			top.rotation.z = -0.5
			_ground.add_child(top)
			_box(Vector3(0.36, 0.03, 0.28), Vector3.ZERO, wood, top)
			_box(Vector3(0.3, 0.035, 0.22), Vector3(0, 0.005, 0), slate, top)
		"mural":
			_box(Vector3(0.04, 0.62, 0.5), Vector3(OUT - 0.02, 0.82, z), wood, _wall)
			_box(Vector3(0.05, 0.54, 0.42), Vector3(OUT - 0.025, 0.82, z), slate, _wall)
			var label := _chalk(_wall, Vector3(OUT - 0.055, 0.9, z), "MENÚ\nDEL DÍA", chalk, 1.0)
			label.rotation.y = -PI / 2.0


func _chalk(parent: Node3D, at: Vector3, text: String, color: Color, side: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = UiStyle.font(800)
	label.font_size = 48
	label.outline_size = 0
	label.pixel_size = 0.003
	label.modulate = color
	label.double_sided = false
	label.position = at
	label.rotation.y = 0.0 if side > 0.0 else PI
	parent.add_child(label)
	return label


# --- Plantas -----------------------------------------------------------------------------

## Una a cada lado de la puerta, contra la fachada.
func _plants(def: Dictionary) -> void:
	var pot := Color(def.get("color", "c46a3c"))
	var leaf := Color(def.get("color2", "4f8f3f"))
	for z in [_lo - 0.24, _hi + 0.24]:
		var at := Vector3(OUT - 0.2, 0, z)
		match def.get("forma", "geranios"):
			"boj":
				_box(Vector3(0.3, 0.3, 0.3), at + Vector3(0, 0.15, 0), pot, _ground)
				_box(Vector3(0.32, 0.03, 0.32), at + Vector3(0, 0.3, 0), pot.darkened(0.2), _ground)
				_ball(at + Vector3(0, 0.48, 0), 0.17, leaf)
			"olivo":
				_cyl(0.16, 0.34, at + Vector3(0, 0.17, 0), pot, _ground)
				_cyl(0.025, 0.55, at + Vector3(0, 0.6, 0), Color("6b5340"), _ground)
				for k in 5:
					var off := Vector3(cos(k * 1.3) * 0.13, 0.9 + (k % 2) * 0.1, sin(k * 1.3) * 0.13)
					_ball(at + off, 0.12, leaf.lerp(Color("a9b98f"), (k % 3) * 0.25))
			_:
				_cyl(0.12, 0.24, at + Vector3(0, 0.12, 0), pot, _ground)
				for k in 6:
					var off := Vector3(cos(k * 1.05) * 0.09, 0.3 + (k % 2) * 0.05, sin(k * 1.05) * 0.09)
					_ball(at + off, 0.07, Color("5d9e4f"))
					_ball(at + off * 1.1 + Vector3(0, 0.06, 0), 0.04, leaf)


# --- Luces -------------------------------------------------------------------------------

func _lamps(def: Dictionary) -> void:
	var body := Color(def.get("color", "22252a"))
	var warm := Color(def.get("texto", "ffd59a"))
	match def.get("forma", "faroles"):
		"guirnalda":
			var z0 := -0.4
			var z1 := _h - 0.6
			var span := 1.2
			var n := int((z1 - z0) / 0.3)
			var prev := Vector3.ZERO
			for k in n + 1:
				var z: float = z0 + k * (z1 - z0) / n
				var sag := 0.14 * sin(PI * fposmod(z - z0, span) / span)
				var p := Vector3(OUT - 0.06, H - 0.08 - sag, z)
				if k > 0:
					_strut(prev, p, 0.006, body)
				_glow_ball(p + Vector3(0, -0.04, 0), 0.03, warm)
				prev = p
			for k in int((z1 - z0) / 2.5) + 1:
				_light(Vector3(OUT - 0.3, H - 0.2, z0 + 1.2 + k * 2.5), warm, 0.35, 2.2)
		"focos":
			var target_y := SIGN_Y if not _f.sim.facade.item("cartel").is_empty() else H - 0.2
			for side in [-1.0, 1.0]:
				var z: float = _mid + side * 0.8
				_strut(Vector3(OUT, H - 0.05, z), Vector3(OUT - 0.45, H + 0.05, z), 0.015, body)
				var head := _cyl(0.05, 0.12, Vector3(OUT - 0.47, H + 0.03, z), body, _wall)
				head.rotation.z = -1.1
				_glow_ball(Vector3(OUT - 0.43, H + 0.0, z), 0.035, warm)
			_light(Vector3(OUT - 0.5, target_y, _mid), warm, 0.7, 2.6)
		_:
			for z in [_lo - 0.2, _hi + 0.2]:
				var at := Vector3(OUT - 0.17, 1.12, z)
				_box(Vector3(0.14, 0.03, 0.03), at + Vector3(0.06, 0.12, 0), body, _wall)
				_box(Vector3(0.13, 0.2, 0.13), at, body, _wall)
				_glow_box(Vector3(0.14, 0.15, 0.1), at, warm)
				_box(Vector3(0.16, 0.03, 0.16), at + Vector3(0, 0.115, 0), body, _wall)
				_box(Vector3(0.04, 0.05, 0.04), at + Vector3(0, 0.15, 0), body, _wall)
				_light(at + Vector3(-0.2, 0, 0), warm, 0.45, 1.8)


# --- Piezas ------------------------------------------------------------------------------

func _mat(color: Color) -> StandardMaterial3D:
	var key := color.to_html(true)
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.7
		if color.a >= 1.0:
			PaintLook.paint(m)
		_mats[key] = m
	return _mats[key]


func _glass(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, 0.4)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	return m


func _box(size: Vector3, pos: Vector3, material: Variant, parent: Node3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = RoomFinishes.box_mesh(size)
	m.material_override = material if material is Material else _mat(material)
	m.position = pos
	parent.add_child(m)
	return m


func _cyl(radius: float, height: float, pos: Vector3, color: Color, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	m.mesh = mesh
	m.material_override = _mat(color)
	m.position = pos
	(parent if parent != null else _wall).add_child(m)
	return m


func _ball(pos: Vector3, radius: float, color: Color) -> void:
	var m := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	m.mesh = mesh
	m.material_override = _mat(color)
	m.position = pos
	_ground.add_child(m)


func _glow_ball(pos: Vector3, radius: float, color: Color) -> void:
	var m := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	m.mesh = mesh
	_f._glow(m, color)
	m.position = pos
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wall.add_child(m)


func _glow_box(size: Vector3, pos: Vector3, color: Color) -> void:
	var m := _box(size, pos, color, _wall)
	_f._glow(m, color)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Barra recta entre dos puntos (brazos, tirantes, cables).
func _strut(a: Vector3, b: Vector3, thick: float, color: Color) -> void:
	var d := b - a
	var m := _box(Vector3(d.length(), thick, thick), (a + b) / 2.0, color, _wall)
	m.look_at_from_position((a + b) / 2.0, b, Vector3.UP if absf(d.normalized().dot(Vector3.UP)) < 0.99 else Vector3.FORWARD)
	m.rotate_object_local(Vector3.UP, PI / 2.0)


func _light(pos: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = reach
	light.light_energy = energy
	light.position = pos
	# Luces de la fachada: de día, casi apagadas (ver DayLight).
	light.set_meta("base", energy * 1.3)
	light.set_meta("dia", 0.1)
	light.add_to_group("luz_ambiente")
	_wall.add_child(light)
