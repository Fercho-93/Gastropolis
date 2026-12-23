class_name FurnitureModels
extends RefCounted
## Modelos 3D de los muebles del catálogo, hechos con piezas sencillas (como los
## personajes). Se usan en el local, en el "fantasma" del modo construcción y en las
## miniaturas del catálogo. El modelo se construye con el mueble en su celda (0, 0) y
## sin girar; el nodo raíz se gira según `rot`.

const WOOD := Color("c9955e")
const LIGHT_WOOD := Color("e2bc88")
const DARK_WOOD := Color("6e4628")
const CLOTH := Color("f4efe6")
const CUSHION := Color("e8d8c0")
const VELVET := Color("2f6b5e")
const BRASS := Color("c9a15a")
const IRON := Color("2f3236")
const POT := Color("c46a3c")
const CERAMIC := Color("f3efe7")
const LEAF := Color("5d9e4f")
const LEAF_DARK := Color("3f7d3f")
const LEAF_LIGHT := Color("8cc063")
const FLOWERS := [Color("f28b9b"), Color("ffd166"), Color("f4a6c6"), Color("ffffff"), Color("f4845f")]
const WARM_LIGHT := Color("ffd9a0")


## Colores de la variante que se está construyendo: ranura ("madera", "tela", "metal"...)
## -> Color. Vacío = los colores de serie de cada modelo.
static var _pal := {}
## Acabado de cada color del mueble que se está construyendo (lo apunta _c): así la tela de
## una variante sale mate y su metal, brillante, aunque el color sea cualquiera.
static var _slot_of := {}

## Acabados (brillo y metal de cada material): ver data/acabados.json.
const FINISHES_PATH := "res://data/acabados.json"
static var _finishes := {}
## Mallas y materiales compartidos. Un local tiene miles de piezas, pero casi todas se
## repiten (la misma pata, el mismo color): compartirlas ahorra memoria y deja que el motor
## dibuje juntas las que son iguales. Clave: forma y medidas / color, acabado y fantasma.
static var _meshes := {}
static var _materials := {}


## Color de la ranura `slot` en la variante actual, o `fallback`.
static func _c(slot: String, fallback: Color) -> Color:
	var color: Color = _pal[slot] if _pal.has(slot) else fallback
	if not _slot_of.has(color):
		_slot_of[color] = slot
	return color


## El contenido de acabados.json (se lee una sola vez).
static func finishes() -> Dictionary:
	if _finishes.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(FINISHES_PATH)) if FileAccess.file_exists(FINISHES_PATH) else null
		_finishes = parsed if parsed is Dictionary else {"acabados": {}, "colores": {}}
	return _finishes


## Acabado de un color: el de su ranura en este mueble, el de la lista de colores fijos o mate.
static func finish_of(color: Color) -> String:
	if _slot_of.has(color):
		return _slot_of[color]
	return finishes().get("colores", {}).get(color.to_html(false), "mate")


## Cuántas mallas y materiales distintos hay ya (para el medidor y las pruebas).
static func cache_sizes() -> Vector2i:
	return Vector2i(_meshes.size(), _materials.size())


## Colores de una variante del mueble (o de la primera si `variant` no existe).
static func variant_colors(def: Dictionary, variant: String) -> Dictionary:
	var list: Array = def.get("variantes", [])
	if list.is_empty():
		return {}
	var chosen: Dictionary = list[0]
	for v in list:
		if v["id"] == variant:
			chosen = v
	var out := {}
	for slot in chosen["colores"]:
		out[slot] = Color(chosen["colores"][slot])
	return out


## Nodo con el modelo del mueble `def` girado `rot` cuartos de vuelta, con los colores de la
## variante `variant`. Con `ghost`, es semitransparente y sin luces (para colocarlo).
## Con `merge`, las piezas se funden en unas pocas mallas (ver MeshMerge): es lo que se usa
## en el local, donde hay decenas de muebles y cada pieza suelta sería un dibujo más.
static func build(def: Dictionary, rot: int = 0, ghost: bool = false, variant: String = "", merge: bool = false) -> Node3D:
	_pal = variant_colors(def, variant)
	_slot_of = {}
	var root := Node3D.new()
	root.rotation.y = -rot * PI / 2.0
	_build_style(root, def, ghost)
	if not ghost and not def.get("techo", false):
		_contact_shadow(root, def)
	if merge and not ghost:
		# Un mismo módulo de barra cambia de aspecto al juntarlo con otro.
		var key := "%s|%s|%s" % [def.get("id", ""), def.get("estilo", ""), variant]
		# Mantener independientes las llamas y los tubos de la gramola.
		var lights := root.get_node_or_null("Encendido") as Node3D
		if lights != null:
			root.remove_child(lights)
			MeshMerge.merge(lights, key + "|luz")
		MeshMerge.merge(root, key)
		if lights != null:
			root.add_child(lights)
	_pal = {}
	_slot_of = {}
	return root


static func _build_style(root: Node3D, def: Dictionary, ghost: bool) -> void:
	match def.get("estilo", ""):
		"madera", "elegante", "bistro", "roble", "redonda", "diner", "baja", "marmol", "industrial", "alta", "terraza":
			TableModels.build(root, def, ghost)
		"planta":
			_pot(root, Vector3.ZERO, 0.17, 0.3, _c("maceta", CERAMIC), ghost)
			_leaves(root, Vector3(0, 0.29, 0), 0.3, ghost)
		"ficus":
			# Árbol de copa redonda en macetón de madera, con flores al pie.
			Shapes.lathe(root, [[0.27, 0.0], [0.3, 0.03], [0.35, 0.33], [0.375, 0.345], [0.375, 0.375], [0.35, 0.385], [0.32, 0.36], [0.0, 0.36]], Vector3.ZERO, WOOD.darkened(0.1), ghost)
			for y in [0.09, 0.26]:
				_ring(root, 0.306 + y * 0.12, 0.012, Vector3(0, y, 0), DARK_WOOD, ghost)
			_cyl(root, 0.32, 0.32, 0.02, Vector3(0, 0.365, 0), Color("6b4a30"), ghost)
			_flower_bed(root, Vector3(0, 0.4, 0), 0.24, 9, ghost)
			Shapes.tube(root, [Vector3(0.02, 0.34, 0), Vector3(-0.03, 0.6, 0.02), Vector3(0.03, 0.85, 0), Vector3(0, 1.2, 0)], 0.045, DARK_WOOD, ghost)
			Shapes.tube(root, [Vector3(0.02, 0.8, 0), Vector3(0.12, 0.95, 0.04), Vector3(0.18, 1.15, 0.06)], 0.025, DARK_WOOD, ghost)
			_canopy(root, Vector3(0, 1.3, 0), 0.34, ghost)
		"estanteria":
			_bookcase(root, ghost)
		"acuario":
			_aquarium(root, ghost)
		"lampara":
			var metal := _c("metal", BRASS)
			Shapes.lathe(root, [[0.17, 0.0], [0.17, 0.015], [0.12, 0.035], [0.03, 0.05], [0.018, 0.09], [0.018, 0.62], [0.034, 0.66], [0.018, 0.7], [0.015, 1.32]], Vector3.ZERO, metal, ghost)
			_glow(Shapes.lathe(root, [[0.235, 0.0], [0.225, 0.02], [0.17, 0.13], [0.125, 0.29], [0.115, 0.29], [0.0, 0.27]], Vector3(0, 1.26, 0), Color("fbe9c8"), ghost), ghost)
			_ring(root, 0.232, 0.008, Vector3(0, 1.265, 0), metal, ghost)
			_ring(root, 0.122, 0.007, Vector3(0, 1.55, 0), metal, ghost)
			_sphere(root, 0.022, Vector3(0, 1.575, 0), metal, ghost)
			if not ghost:
				_light(root, Vector3(0, 1.3, 0), 2.6, 0.9)
		"farolillo":
			# Velador de tres patas con un farol de cristal redondo.
			Shapes.lathe(root, [[0.22, 0.48], [0.25, 0.49], [0.255, 0.505], [0.24, 0.52]], Vector3.ZERO, LIGHT_WOOD, ghost)
			for k in 3:
				var out := Vector3(sin(k * TAU / 3.0), 0, cos(k * TAU / 3.0))
				Shapes.tube(root, [out * 0.15 + Vector3(0, 0.48, 0), out * 0.04 + Vector3(0, 0.27, 0), out * 0.18 + Vector3(0, 0.012, 0)], 0.012, IRON, ghost)
			Shapes.lathe(root, [[0.09, 0.52], [0.09, 0.535], [0.07, 0.55]], Vector3.ZERO, IRON, ghost)
			_glow(_cyl(root, 0.03, 0.032, 0.08, Vector3(0, 0.59, 0), WARM_LIGHT, ghost), ghost)
			Shapes.lathe(root, [[0.06, 0.55], [0.1, 0.61], [0.1, 0.67], [0.06, 0.74]], Vector3.ZERO, Color(1.0, 0.93, 0.78, 0.35), ghost)
			for k in 4:
				var out := Vector3(sin(k * TAU / 4.0 + 0.6), 0, cos(k * TAU / 4.0 + 0.6))
				Shapes.tube(root, [out * 0.065 + Vector3(0, 0.545, 0), out * 0.107 + Vector3(0, 0.64, 0), out * 0.065 + Vector3(0, 0.74, 0)], 0.006, IRON, ghost)
			Shapes.lathe(root, [[0.085, 0.735], [0.08, 0.75], [0.03, 0.785], [0.012, 0.8]], Vector3.ZERO, IRON, ghost)
			Shapes.tube(root, [Vector3(-0.04, 0.78, 0), Vector3(-0.03, 0.85, 0), Vector3(0, 0.87, 0), Vector3(0.03, 0.85, 0), Vector3(0.04, 0.78, 0)], 0.006, IRON, ghost)
			if not ghost:
				_light(root, Vector3(0, 0.7, 0), 1.8, 0.6)
		"colgante":
			# Campana abierta por debajo, con la bombilla asomando.
			var metal := _c("metal", BRASS)
			_cyl(root, 0.01, 0.01, 0.95, Vector3(0, 2.08, 0), IRON, ghost)
			Shapes.lathe(root, [[0.17, 0.02], [0.225, 0.0], [0.23, 0.008], [0.2, 0.08], [0.13, 0.17], [0.05, 0.215], [0.032, 0.23], [0.032, 0.28], [0.014, 0.3]], Vector3(0, 1.34, 0), metal, ghost)
			_glow(_sphere(root, 0.09, Vector3(0, 1.36, 0), WARM_LIGHT, ghost), ghost)
			if not ghost:
				_light(root, Vector3(0, 1.25, 0), 3.4, 1.0)
		"sofa":
			_sofa(root, ghost)
		"macetero":
			# Jardinera de cantos redondos con flejes, matas y flores.
			var c := Vector3(0.5, 0, 0)
			Shapes.pad(root, Vector3(1.78, 0.36, 0.5), 0.2, 0.02, c + Vector3(0, 0.18, 0), WOOD.darkened(0.12), ghost)
			for y in [0.09, 0.26]:
				Shapes.pad(root, Vector3(1.8, 0.025, 0.52), 0.21, 0.01, c + Vector3(0, y, 0), DARK_WOOD, ghost)
			Shapes.pad(root, Vector3(1.86, 0.05, 0.58), 0.24, 0.02, c + Vector3(0, 0.37, 0), LIGHT_WOOD, ghost)
			Shapes.pad(root, Vector3(1.72, 0.01, 0.44), 0.18, 0.004, c + Vector3(0, 0.396, 0), Color("5b3d26"), ghost)
			for i in 4:
				_bush(root, c + Vector3(-0.63 + i * 0.42, 0.5, 0), 0.19, 4, ghost)
			for i in 3:
				_leaves(root, c + Vector3(-0.42 + i * 0.42, 0.48, 0.04), 0.24, ghost, 9)
			_flower_bed(root, c + Vector3(0, 0.62, 0.05), 0.72, 14, ghost)
		_:
			var style: String = def.get("estilo", "")
			if not (DecorModels.build(root, style, ghost) or RoomModels.build(root, style, ghost) or KitchenModels.build(root, style, ghost)):
				_box(root, Vector3(0.8, 0.8, 0.8), Vector3(0, 0.4, 0), Color("b0bec5"), ghost)


## Librería de dos casillas con los costados redondeados, libros y cacharros.
static func _bookcase(root: Node3D, ghost: bool) -> void:
	var c := Vector3(0.5, 0, 0)
	var wood := _c("madera", WOOD)
	_box(root, Vector3(1.8, 1.42, 0.03), c + Vector3(0, 0.78, -0.2), wood.darkened(0.15), ghost)
	for x in [-0.91, 0.91]:
		Shapes.pad(root, Vector3(0.07, 1.5, 0.44), 0.034, 0.015, c + Vector3(x, 0.79, 0), wood, ghost)
	Shapes.pad(root, Vector3(1.96, 0.055, 0.5), 0.12, 0.022, c + Vector3(0, 1.555, 0), wood, ghost)
	Shapes.pad(root, Vector3(1.88, 0.05, 0.44), 0.1, 0.018, c + Vector3(0, 0.13, 0), wood.darkened(0.1), ghost)
	for x in [-0.82, 0.82]:
		for z in [-0.15, 0.15]:
			Shapes.lathe(root, [[0.02, 0.0], [0.04, 0.05], [0.03, 0.11]], c + Vector3(x, 0, z), wood.darkened(0.3), ghost)
	var colors := [Color("d1495b"), Color("edae49"), Color("00798c"), Color("30638e"), Color("66a182"), Color("e8dcc4")]
	for shelf in 3:
		var y := 0.155 + shelf * 0.46
		if shelf > 0:
			Shapes.pad(root, Vector3(1.78, 0.03, 0.4), 0.02, 0.012, c + Vector3(0, y - 0.015, 0), wood.darkened(0.1), ghost)
		# Libros de alturas y gruesos distintos con el lomo redondeado, y uno caído.
		var x := -0.85
		var k := 0
		while x < 0.4 - shelf * 0.25:
			var h := 0.22 + float((k * 7 + shelf * 3) % 5) * 0.025
			var w := 0.06 + float((k * 5 + shelf) % 3) * 0.02
			_box(root, Vector3(w, h, 0.24), c + Vector3(x + w / 2.0, y + h / 2.0, 0.0), colors[(k + shelf * 2) % colors.size()], ghost)
			_cyl(root, w / 2.0, w / 2.0, h, c + Vector3(x + w / 2.0, y + h / 2.0, 0.12), colors[(k + shelf * 2) % colors.size()], ghost)
			x += w + 0.006
			k += 1
		var lean := _box(root, Vector3(0.06, 0.24, 0.26), c + Vector3(x + 0.08, y + 0.12, 0.01), colors[(shelf + 3) % colors.size()], ghost)
		lean.rotation.z = -0.42
		match shelf:
			0:
				Shapes.lathe(root, [[0.11, 0.0], [0.15, 0.08], [0.16, 0.17], [0.145, 0.17], [0.12, 0.1], [0.0, 0.1]], c + Vector3(0.68, y, 0.02), Color("c2a377"), ghost)
				_sphere(root, 0.07, c + Vector3(0.65, y + 0.16, 0.02), Color("d1495b"), ghost)
				_sphere(root, 0.06, c + Vector3(0.74, y + 0.15, 0.04), Color("e8dcc4"), ghost)
			1:
				_pot(root, c + Vector3(0.62, y, 0.04), 0.08, 0.13, CERAMIC, ghost)
				_leaves(root, c + Vector3(0.62, y + 0.12, 0.04), 0.16, ghost, 9)
			2:
				Shapes.lathe(root, [[0.04, 0.0], [0.08, 0.06], [0.075, 0.13], [0.03, 0.19], [0.04, 0.23]], c + Vector3(0.4, y, 0.03), Color("2e5e74"), ghost)
				_ring(root, 0.05, 0.012, c + Vector3(0.7, y + 0.012, 0.03), BRASS, ghost)
				_sphere(root, 0.085, c + Vector3(0.7, y + 0.1, 0.03), Color("30638e"), ghost)


## Acuario de frente redondeado sobre su mueble, con piedras, algas y peces.
static func _aquarium(root: Node3D, ghost: bool) -> void:
	var c := Vector3(0.5, 0, 0)
	Shapes.pad(root, Vector3(1.7, 0.06, 0.42), 0.16, 0.01, c + Vector3(0, 0.03, 0), DARK_WOOD.darkened(0.4), ghost)
	Shapes.pad(root, Vector3(1.82, 0.46, 0.54), 0.22, 0.025, c + Vector3(0, 0.27, 0), DARK_WOOD, ghost)
	for i in 3:
		Shapes.panel(root, Vector3(0.42, 0.34, 0.02), 0.06, 0.008, c + Vector3(-0.46 + i * 0.46, 0.27, 0.27), DARK_WOOD.lightened(0.1), ghost)
		_sphere(root, 0.016, c + Vector3(-0.32 + i * 0.46, 0.3, 0.285), BRASS, ghost)
	Shapes.pad(root, Vector3(1.72, 0.07, 0.46), 0.18, 0.02, c + Vector3(0, 0.53, 0), Color("e8d8a8"), ghost)
	for i in 4:
		var rock := _sphere(root, 0.08, c + Vector3(-0.62 + i * 0.4, 0.57, -0.1 + (i % 2) * 0.14), Color("8e8a80").lightened(0.08 * (i % 2)), ghost)
		rock.scale = Vector3(1.3, 0.7, 1.0)
	for i in 6:
		var x := -0.7 + i * 0.28
		var h := 0.2 + 0.07 * (i % 3)
		var green: Color = [LEAF, LEAF_DARK, LEAF_LIGHT][i % 3]
		for s in 2:
			var bend := 0.04 if s == 0 else -0.04
			Shapes.tube(root, [c + Vector3(x + bend, 0.55, -0.12), c + Vector3(x + bend * 2.0, 0.55 + h * 0.5, -0.12), c + Vector3(x + bend * 0.5, 0.55 + h * (1.0 - s * 0.25), -0.12)], 0.014, green, ghost)
	for i in 5:
		var fish := Vector3(-0.6 + i * 0.3, 0.72 + (i % 2) * 0.15, -0.02 + (i % 3) * 0.06)
		var dir := 1.0 if i % 2 == 0 else -1.0
		var body := _sphere(root, 0.055, c + fish, [Color("ff8c42"), Color("ffd23f"), Color("ee4266")][i % 3], ghost)
		body.scale = Vector3(1.4, 0.9, 0.5)
		var tail := _cyl(root, 0.0, 0.04, 0.06, c + fish + Vector3(-0.085 * dir, 0, 0), body.get_meta("color"), ghost)
		tail.scale.z = 0.4
		tail.rotation.z = -PI / 2.0 * dir
	var glass := Shapes.pad(root, Vector3(1.76, 0.58, 0.5), 0.2, 0.01, c + Vector3(0, 0.82, 0), Color(0.45, 0.75, 0.95, 0.35), true)
	if not ghost:
		_shine(glass, Color("3d8fd1"), 0.4)
	Shapes.pad(root, Vector3(1.84, 0.07, 0.56), 0.23, 0.03, c + Vector3(0, 1.13, 0), Color("263238"), ghost)


## Sofá de espera: respaldo en gajos, brazos enrollados, cojines mullidos y patas de latón.
static func _sofa(root: Node3D, ghost: bool) -> void:
	var c := Vector3(0.5, 0, 0)
	var fabric := _c("tela", Color("e2928c"))
	for x in [-0.78, 0.78]:
		for z in [-0.28, 0.28]:
			_cyl(root, 0.026, 0.016, 0.12, c + Vector3(x, 0.06, z), BRASS, ghost)
	Shapes.pad(root, Vector3(1.8, 0.16, 0.76), 0.18, 0.05, c + Vector3(0, 0.19, 0), fabric.darkened(0.15), ghost)
	for i in 2:
		Shapes.pad(root, Vector3(0.76, 0.1, 0.62), 0.12, 0.048, c + Vector3(-0.385 + i * 0.77, 0.3, 0.06), fabric, ghost, 0.03)
	# Respaldo: una fila de gajos que sube en el centro.
	for i in 7:
		var t := (i - 3) / 3.0
		var h := 0.62 - 0.14 * t * t
		var lobe := Shapes.pad(root, Vector3(0.255, h, 0.2), 0.095, 0.09, c + Vector3(t * 0.72, 0.24 + h / 2.0, -0.27), fabric.lightened(0.05 * (i % 2)), ghost)
		lobe.rotation.x = -0.1
	for sign in [-1.0, 1.0]:
		Shapes.pad(root, Vector3(0.16, 0.36, 0.7), 0.075, 0.05, c + Vector3(sign * 0.84, 0.3, 0.0), fabric.darkened(0.08), ghost)
		var roll := Shapes.lathe(root, [[0.05, -0.36], [0.088, -0.345], [0.092, 0.0], [0.088, 0.345], [0.05, 0.36]], c + Vector3(sign * 0.835, 0.49, 0.0), fabric.darkened(0.08), ghost)
		roll.rotation.x = PI / 2.0
		_sphere(root, 0.022, c + Vector3(sign * 0.835, 0.49, 0.362), BRASS, ghost)
		var pillow := Shapes.panel(root, Vector3(0.3, 0.28, 0.1), 0.08, 0.048, c + Vector3(sign * 0.55, 0.49, -0.1), CLOTH if sign < 0 else fabric.lightened(0.25), ghost, 0.02)
		pillow.rotation = Vector3(PI / 2.0 - 0.3, sign * -0.2, 0)


## Mancha de sombra suave bajo el mueble, para que "pise" el suelo.
static func _contact_shadow(root: Node3D, def: Dictionary) -> void:
	var cells: Array = def.get("huella", [[0, 0]])
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for c in cells:
		lo = Vector2(minf(lo.x, c[0]), minf(lo.y, c[1]))
		hi = Vector2(maxf(hi.x, c[0]), maxf(hi.y, c[1]))
	var size := hi - lo + Vector2.ONE
	var grow := 1.0
	if def.get("tipo", "") == "mesa":
		size = Vector2(1.8, 1.8) if int(def.get("plazas", 2)) == 4 else Vector2(2.6, 1.3)
		grow = 1.0
	var m := MeshInstance3D.new()
	var shadow_size := size * 1.25 * grow
	m.mesh = _mesh("sombra%.2f,%.2f" % [shadow_size.x, shadow_size.y], func():
		var plane := PlaneMesh.new()
		plane.size = shadow_size
		return plane)
	m.material_override = _blob_material()
	m.position = Vector3((lo.x + hi.x) / 2.0, 0.006, (lo.y + hi.y) / 2.0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)


static var _blob_mat: StandardMaterial3D


static func _blob_material() -> StandardMaterial3D:
	if _blob_mat == null:
		_blob_mat = StandardMaterial3D.new()
		_blob_mat.albedo_texture = FinishTextures.blob_texture()
		_blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blob_mat.render_priority = -1
	return _blob_mat


## Florero pequeño con una flor (sobre las mesas).
static func _vase(root: Node3D, at: Vector3, ghost: bool) -> void:
	Shapes.lathe(root, [[0.022, 0.0], [0.036, 0.025], [0.034, 0.05], [0.017, 0.08], [0.023, 0.095]], at, Color("e8f1f8", 0.95), ghost)
	Shapes.tube(root, [at + Vector3(0, 0.08, 0), at + Vector3(0.004, 0.13, 0), at + Vector3(0, 0.17, 0)], 0.005, LEAF_DARK, ghost)
	# Flor de cinco pétalos y un par de capullos.
	for k in 5:
		var a := k * TAU / 5.0
		var petal := _sphere(root, 0.024, at + Vector3(cos(a) * 0.025, 0.178, sin(a) * 0.025), FLOWERS[0], ghost)
		petal.scale.y = 0.6
	_sphere(root, 0.014, at + Vector3(0, 0.19, 0), FLOWERS[1], ghost)
	_sphere(root, 0.022, at + Vector3(0.04, 0.14, 0.01), FLOWERS[3], ghost)
	for k in 3:
		Shapes.leaf(root, 0.07, 0.03, 0.05, 0.04, k * TAU / 3.0 + 0.5, at + Vector3(0, 0.095, 0), LEAF, ghost)


## Maceta torneada con borde y tierra.
static func _pot(root: Node3D, at: Vector3, radius: float, height: float, color: Color, ghost: bool) -> void:
	var lip := minf(height * 0.16, 0.05)
	Shapes.lathe(root, [[radius * 0.66, 0.0], [radius * 0.74, height * 0.06], [radius * 0.94, height * 0.5], [radius * 0.98, height - lip], [radius * 1.08, height - lip], [radius * 1.1, height - lip * 0.4], [radius * 1.05, height], [radius * 0.95, height], [radius * 0.92, height - lip * 0.5]], at, color, ghost)
	_cyl(root, radius * 0.94, radius * 0.94, 0.01, at + Vector3(0, height - lip * 0.4, 0), Color("5b3d26"), ghost)


## Mata de hojas de verdad: tres pisos que salen del centro, las de fuera más tumbadas.
static func _leaves(root: Node3D, at: Vector3, reach: float, ghost: bool, count: int = 18) -> void:
	var greens := [LEAF, LEAF_DARK, LEAF_LIGHT]
	for i in count:
		var tier := i % 3
		var angle := i * 2.4
		var length: float = reach * [1.05, 0.9, 0.55][tier]
		var rise: float = reach * [0.75, 1.35, 1.6][tier]
		Shapes.leaf(root, length, reach * 0.42, rise, reach * [0.65, 0.5, 0.3][tier], angle, at, greens[(i / 3 + tier) % 3], ghost)


## Mata de hojas: varias bolas en tres verdes.
static func _bush(root: Node3D, at: Vector3, radius: float, count: int, ghost: bool) -> void:
	var greens := [LEAF, LEAF_DARK, LEAF_LIGHT]
	_sphere(root, radius, at, LEAF, ghost)
	for i in count:
		var a := i * TAU / count + 0.4
		var r := radius * (0.55 + 0.1 * (i % 3))
		var p := at + Vector3(cos(a) * radius * 0.7, (i % 2) * radius * 0.35 - 0.05, sin(a) * radius * 0.7)
		_sphere(root, r, p, greens[i % 3], ghost)


## Copa de árbol: bolas grandes en tres verdes.
static func _canopy(root: Node3D, at: Vector3, radius: float, ghost: bool) -> void:
	var spots := [Vector3(0, 0, 0), Vector3(0.26, -0.08, 0.1), Vector3(-0.24, -0.04, 0.12), Vector3(0.05, 0.22, -0.08),
			Vector3(-0.1, -0.12, -0.24), Vector3(0.16, 0.08, 0.26), Vector3(-0.2, 0.16, 0.0)]
	var greens := [LEAF, LEAF_DARK, LEAF_LIGHT]
	for i in spots.size():
		_sphere(root, radius * (0.82 - 0.06 * (i % 3)), at + spots[i] * (radius / 0.42), greens[i % 3], ghost)
	# Hojas sueltas que rompen el contorno de las bolas.
	for i in 16:
		var y := 1.0 - 2.0 * (i + 0.5) / 16.0
		var a := i * 2.4
		var flat := sqrt(1.0 - y * y)
		Shapes.leaf(root, radius * 0.36, radius * 0.24, 0.05, 0.1, -a, at + Vector3(cos(a) * flat, y, sin(a) * flat) * radius * 1.05, greens[(i + 1) % 3], ghost)


## Flores de colores repartidas por encima.
static func _flower_bed(root: Node3D, at: Vector3, spread: float, count: int, ghost: bool) -> void:
	for i in count:
		var h := float((i * 37) % 17) / 17.0
		var p := at + Vector3((h * 2.0 - 1.0) * spread, ((i * 13) % 5) * 0.02, (float((i * 53) % 11) / 11.0 - 0.5) * 0.25)
		_sphere(root, 0.04 + 0.01 * (i % 2), p, FLOWERS[i % FLOWERS.size()], ghost)


## Material compartido de un color con su acabado. Nunca se cambia después: para una pieza
## que brilla o cambia, ver _emissive y _glow (que le dan uno propio).
static func _material(color: Color, ghost: bool, finish: String = "") -> StandardMaterial3D:
	if finish == "":
		finish = finish_of(color)
	var key := "%s|%s|%s" % [color.to_html(true), finish, "f" if ghost else ""]
	if _materials.has(key):
		return _materials[key]
	var f: Dictionary = finishes().get("acabados", {}).get(finish, {})
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = float(f.get("rugosidad", 0.72))
	mat.metallic = float(f.get("metalico", 0.0))
	mat.metallic_specular = float(f.get("especular", 0.5))
	if not ghost:
		PaintLook.paint(mat)
	if ghost:
		# El fantasma: algo transparente y con un brillo propio para que se lea sobre
		# cualquier suelo, también de noche. Escribe profundidad: así cada pieza tapa a las
		# de detrás (si no, las patas y el respaldo se ven a través del tablero).
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
		mat.albedo_color = Color(color, minf(color.a, 0.86))
		mat.emission_enabled = true
		mat.emission = color.lerp(Color.WHITE, 0.6)
		mat.emission_energy_multiplier = 0.4
	elif color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.set_meta("compartido", true)
	_materials[key] = mat
	return mat


## Cambia el acabado de una pieza (p. ej. el vinilo brillante de las sillas de diner).
static func _set_finish(m: MeshInstance3D, finish: String, ghost: bool) -> MeshInstance3D:
	m.material_override = _material(m.get_meta("color", Color.WHITE), ghost, finish)
	return m


## Luz fija de una pieza que no cambia con la hora (pantalla del ordenador, llamas, neones). El
## material se comparte, así que las piezas iguales se funden en un solo dibujo.
static func _shine(m: MeshInstance3D, color: Color, energy: float) -> void:
	var like := m.material_override as StandardMaterial3D
	var key := "luz|%s|%s|%.2f" % [like.albedo_color.to_html(true), color.to_html(true), energy]
	if not _materials.has(key):
		_materials[key] = _emissive(m, color, energy)
		_materials[key].set_meta("compartido", true)
	m.material_override = _materials[key]


## Da a la pieza un material propio que brilla con su color (pantallas de lámpara,
## bombillas, velas): DayLight lo cambia según la hora.
static func _emissive(m: MeshInstance3D, color: Color, energy: float) -> StandardMaterial3D:
	var mat := (m.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	mat.remove_meta("compartido")
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	m.material_override = mat
	return mat


static func _mesh(key: String, make: Callable) -> Mesh:
	if not _meshes.has(key):
		_meshes[key] = make.call()
	return _meshes[key]


static func _box(root: Node3D, size: Vector3, pos: Vector3, color: Color, ghost: bool) -> MeshInstance3D:
	var mesh := _mesh("b%.3f,%.3f,%.3f" % [size.x, size.y, size.z], func():
		var b := BoxMesh.new()
		b.size = size
		return b)
	return _add(root, mesh, pos, color, ghost)


static func _cyl(root: Node3D, top: float, bottom: float, height: float, pos: Vector3, color: Color, ghost: bool) -> MeshInstance3D:
	# Las piezas finas (patas, varillas) no necesitan 16 caras: no se distinguen.
	var widest := maxf(top, bottom)
	var segments := 8 if widest < 0.05 else (12 if widest < 0.15 else 16)
	var mesh := _mesh("c%.3f,%.3f,%.3f,%d" % [top, bottom, height, segments], func():
		var c := CylinderMesh.new()
		c.top_radius = top
		c.bottom_radius = bottom
		c.height = height
		c.radial_segments = segments
		c.rings = 1
		return c)
	return _add(root, mesh, pos, color, ghost)


static func _sphere(root: Node3D, radius: float, pos: Vector3, color: Color, ghost: bool) -> MeshInstance3D:
	var segments := 8 if radius < 0.05 else (12 if radius < 0.15 else 16)
	var mesh := _mesh("s%.3f,%d" % [radius, segments], func():
		var sp := SphereMesh.new()
		sp.radius = radius
		sp.height = radius * 2.0
		sp.radial_segments = segments
		sp.rings = segments / 2
		return sp)
	return _add(root, mesh, pos, color, ghost)


## Caja con los cantos achaflanados (`bevel` = ancho del chaflán). Cuesta 44 triángulos en
## vez de 12, pero cada arista coge luz y el mueble deja de parecer un bloque: se usa para
## tableros, cojines, mostradores y frentes, no para patas ni varillas.
static func _rbox(root: Node3D, size: Vector3, pos: Vector3, color: Color, ghost: bool, bevel: float = 0.02) -> MeshInstance3D:
	var mesh := _mesh("r%.3f,%.3f,%.3f,%.3f" % [size.x, size.y, size.z, bevel], func(): return MeshMerge.bevel_box_mesh(size, bevel))
	return _add(root, mesh, pos, color, ghost)


## Varilla redonda de `from` a `to` (patas abiertas, travesaños, barandillas).
static func _rod(root: Node3D, from: Vector3, to: Vector3, radius: float, color: Color, ghost: bool) -> MeshInstance3D:
	var m := _cyl(root, radius, radius, from.distance_to(to), (from + to) / 2.0, color, ghost)
	var dir := (to - from).normalized()
	if absf(dir.dot(Vector3.UP)) < 0.9999:
		m.quaternion = Quaternion(Vector3.UP, dir)
	elif dir.y < 0.0:
		m.rotation.x = PI
	return m


## Aro horizontal (reposapiés, bordes de bandeja).
static func _ring(root: Node3D, radius: float, thick: float, pos: Vector3, color: Color, ghost: bool) -> MeshInstance3D:
	var mesh := _mesh("t%.3f,%.3f" % [radius, thick], func():
		var t := TorusMesh.new()
		t.inner_radius = radius - thick
		t.outer_radius = radius + thick
		t.rings = 16
		t.ring_segments = 6
		return t)
	return _add(root, mesh, pos, color, ghost)


static func _add(root: Node3D, mesh: Mesh, pos: Vector3, color: Color, ghost: bool) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _material(color, ghost)
	m.set_meta("color", color)
	m.position = pos
	# El fantasma no hace sombra (es un plano de obra); las piezas pequeñas (flores, libros,
	# tazas) tampoco: no se notaría y cada sombra es dibujar la pieza otra vez.
	var size := mesh.get_aabb().size
	if ghost or maxf(size.x, maxf(size.y, size.z)) < float(finishes().get("sin_sombra_bajo", 0.16)):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)
	return m


## Hace que una pieza brille (pantallas de lámpara, velas...), con su propio material: la
## luz de cada lámpara la ajusta DayLight según la hora.
static func _glow(m: MeshInstance3D, ghost: bool) -> void:
	if ghost:
		return
	_emissive(m, WARM_LIGHT, 1.2)
	# De día brillan poco; de noche, a pleno (ver DayLight).
	m.set_meta("base", 1.6)
	m.set_meta("dia", 0.45)
	m.add_to_group("brillo")


static func _light(root: Node3D, pos: Vector3, reach: float, energy: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = WARM_LIGHT
	light.omni_range = reach
	light.light_energy = energy
	light.position = pos
	light.set_meta("base", energy)
	light.add_to_group("luz_ambiente")
	root.add_child(light)
