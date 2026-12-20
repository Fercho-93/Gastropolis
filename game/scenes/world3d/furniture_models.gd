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
static func build(def: Dictionary, rot: int = 0, ghost: bool = false, variant: String = "") -> Node3D:
	_pal = variant_colors(def, variant)
	_slot_of = {}
	var root := Node3D.new()
	root.rotation.y = -rot * PI / 2.0
	_build_style(root, def, ghost)
	if not ghost and not def.get("techo", false):
		_contact_shadow(root, def)
	_pal = {}
	_slot_of = {}
	return root


static func _build_style(root: Node3D, def: Dictionary, ghost: bool) -> void:
	match def.get("estilo", ""):
		"madera", "elegante", "bistro", "roble", "redonda", "diner", "baja", "marmol", "industrial":
			_table(root, def, ghost)
		"planta":
			_pot(root, Vector3.ZERO, 0.17, 0.3, _c("maceta", CERAMIC), ghost)
			_bush(root, Vector3(0, 0.42, 0), 0.24, 7, ghost)
			_leaf_fan(root, Vector3(0, 0.32, 0), 6, 0.32, ghost)
		"ficus":
			# Árbol en jardinera de madera, con flores.
			_box(root, Vector3(0.7, 0.34, 0.7), Vector3(0, 0.17, 0), WOOD.darkened(0.1), ghost)
			_box(root, Vector3(0.76, 0.05, 0.76), Vector3(0, 0.355, 0), LIGHT_WOOD, ghost)
			_box(root, Vector3(0.62, 0.03, 0.62), Vector3(0, 0.37, 0), Color("6b4a30"), ghost)
			_flower_bed(root, Vector3(0, 0.4, 0), 0.28, 8, ghost)
			_cyl(root, 0.045, 0.06, 0.8, Vector3(0, 0.75, 0), DARK_WOOD, ghost)
			_cyl(root, 0.025, 0.03, 0.3, Vector3(0.1, 1.0, 0.0), DARK_WOOD, ghost).rotation.z = -0.6
			_canopy(root, Vector3(0, 1.3, 0), 0.42, ghost)
		"estanteria":
			var c := Vector3(0.5, 0, 0)
			var wood := _c("madera", WOOD)
			# Mueble abierto por delante: fondo, costados, techo y zócalo.
			_box(root, Vector3(1.9, 1.5, 0.04), c + Vector3(0, 0.75, -0.19), wood.darkened(0.15), ghost)
			for x in [-0.93, 0.93]:
				_box(root, Vector3(0.05, 1.5, 0.42), c + Vector3(x, 0.75, 0), wood, ghost)
			_box(root, Vector3(1.9, 0.05, 0.44), c + Vector3(0, 1.5, 0), wood, ghost)
			_box(root, Vector3(1.86, 0.12, 0.42), c + Vector3(0, 0.06, 0), wood.darkened(0.25), ghost)
			for shelf in 3:
				var y := 0.35 + shelf * 0.45
				_box(root, Vector3(1.8, 0.04, 0.44), c + Vector3(0, y - 0.18, 0), wood.darkened(0.35), ghost)
				for i in 7:
					var colors := [Color("d1495b"), Color("edae49"), Color("00798c"), Color("30638e"), Color("66a182")]
					var h := 0.22 + float((i * 7 + shelf * 3) % 5) * 0.025
					_box(root, Vector3(0.11, h, 0.3), c + Vector3(-0.75 + i * 0.22, y - 0.16 + h / 2.0, 0.04), colors[(i + shelf) % colors.size()], ghost)
		"acuario":
			var c := Vector3(0.5, 0, 0)
			_box(root, Vector3(1.8, 0.5, 0.5), c + Vector3(0, 0.25, 0), DARK_WOOD, ghost)
			var glass := _box(root, Vector3(1.7, 0.6, 0.44), c + Vector3(0, 0.8, 0), Color(0.45, 0.75, 0.95, 0.45), true)
			if not ghost:
				_emissive(glass, Color("3d8fd1"), 0.4)
			_box(root, Vector3(1.7, 0.06, 0.44), c + Vector3(0, 0.53, 0), Color("e8d8a8"), ghost)
			for i in 4:
				var fish := Vector3(-0.55 + i * 0.36, 0.72 + (i % 2) * 0.14, -0.05 + (i % 3) * 0.06)
				_box(root, Vector3(0.12, 0.07, 0.04), c + fish, [Color("ff8c42"), Color("ffd23f"), Color("ee4266")][i % 3], ghost)
			_box(root, Vector3(1.76, 0.05, 0.48), c + Vector3(0, 1.12, 0), Color("263238"), ghost)
		"lampara":
			var metal := _c("metal", BRASS)
			_cyl(root, 0.16, 0.18, 0.04, Vector3(0, 0.02, 0), metal.darkened(0.2), ghost)
			_cyl(root, 0.02, 0.02, 1.3, Vector3(0, 0.67, 0), metal, ghost)
			_glow(_cyl(root, 0.13, 0.22, 0.28, Vector3(0, 1.4, 0), Color("fbe9c8"), ghost), ghost)
			_cyl(root, 0.135, 0.135, 0.02, Vector3(0, 1.54, 0), metal, ghost)
			if not ghost:
				_light(root, Vector3(0, 1.3, 0), 2.6, 0.9)
		"farolillo":
			# Mesita auxiliar redonda con un farol.
			_cyl(root, 0.24, 0.24, 0.04, Vector3(0, 0.5, 0), LIGHT_WOOD, ghost)
			_cyl(root, 0.03, 0.03, 0.48, Vector3(0, 0.25, 0), IRON, ghost)
			_cyl(root, 0.14, 0.16, 0.02, Vector3(0, 0.01, 0), IRON, ghost)
			_box(root, Vector3(0.16, 0.02, 0.16), Vector3(0, 0.53, 0), IRON, ghost)
			for c in [Vector3(-0.07, 0, -0.07), Vector3(0.07, 0, -0.07), Vector3(-0.07, 0, 0.07), Vector3(0.07, 0, 0.07)]:
				_box(root, Vector3(0.015, 0.2, 0.015), c + Vector3(0, 0.64, 0), IRON, ghost)
			_glow(_cyl(root, 0.035, 0.035, 0.08, Vector3(0, 0.6, 0), WARM_LIGHT, ghost), ghost)
			_cyl(root, 0.0, 0.11, 0.07, Vector3(0, 0.77, 0), IRON, ghost)
			if not ghost:
				_light(root, Vector3(0, 0.7, 0), 1.8, 0.6)
		"inodoro":
			var porcelain := Color("f4f6f7")
			_box(root, Vector3(0.4, 0.5, 0.2), Vector3(0, 0.25, -0.3), porcelain, ghost)
			_cyl(root, 0.2, 0.15, 0.3, Vector3(0, 0.2, -0.05), porcelain, ghost)
			_cyl(root, 0.22, 0.22, 0.04, Vector3(0, 0.37, -0.05), Color("dfe5e8"), ghost)
			_box(root, Vector3(0.1, 0.05, 0.05), Vector3(0, 0.53, -0.4), Color("b0bec5"), ghost)
		"lavabo":
			_box(root, Vector3(0.7, 0.55, 0.4), Vector3(0, 0.275, -0.25), Color("e9ecef"), ghost)
			_box(root, Vector3(0.6, 0.06, 0.34), Vector3(0, 0.58, -0.25), Color("fbfbfb"), ghost)
			_box(root, Vector3(0.05, 0.14, 0.05), Vector3(0, 0.68, -0.38), Color("b0bec5"), ghost)
			_box(root, Vector3(0.5, 0.45, 0.04), Vector3(0, 1.05, -0.46), Color(0.78, 0.9, 0.96, 0.9), true if ghost else false)
		"perchero":
			_cyl(root, 0.18, 0.2, 0.06, Vector3(0, 0.03, 0), DARK_WOOD, ghost)
			_cyl(root, 0.03, 0.03, 1.6, Vector3(0, 0.83, 0), DARK_WOOD, ghost)
			for i in 3:
				var coat: Color = [Color("37474f"), Color("8e3b46"), Color("5a7d9a")][i]
				var a := i * TAU / 3.0
				_box(root, Vector3(0.05, 0.05, 0.28), Vector3(sin(a) * 0.14, 1.5, cos(a) * 0.14), DARK_WOOD, ghost)
				_box(root, Vector3(0.16, 0.5, 0.1), Vector3(sin(a) * 0.26, 1.2, cos(a) * 0.26), coat, ghost)
		"barra_bar":
			_box(root, Vector3(0.98, 0.9, 0.98), Vector3(0, 0.45, 0), DARK_WOOD, ghost)
			_box(root, Vector3(1.0, 0.07, 1.0), Vector3(0, 0.93, 0), Color("c9a15a"), ghost)
			_box(root, Vector3(0.98, 0.04, 0.3), Vector3(0, 0.99, 0.25), Color("e9d9b0"), ghost)
		"taburete":
			_cyl(root, 0.2, 0.2, 0.07, Vector3(0, 0.62, 0), VELVET, ghost)
			for i in 4:
				var a := i * TAU / 4.0 + PI / 4.0
				_box(root, Vector3(0.04, 0.6, 0.04), Vector3(sin(a) * 0.14, 0.3, cos(a) * 0.14), Color("37474f"), ghost)
		"ordenador":
			# Mesa con ordenador mirando a la silla, que está en la casilla de uso (a la izquierda).
			_box(root, Vector3(0.8, 0.06, 0.8), Vector3(0, 0.46, 0), WOOD.lightened(0.15), ghost)
			for corner in [Vector3(-0.33, 0, -0.33), Vector3(0.33, 0, -0.33), Vector3(-0.33, 0, 0.33), Vector3(0.33, 0, 0.33)]:
				_box(root, Vector3(0.06, 0.44, 0.06), corner + Vector3(0, 0.22, 0), DARK_WOOD, ghost)
			_box(root, Vector3(0.05, 0.3, 0.46), Vector3(0.12, 0.68, 0), Color("2a2d34"), ghost)
			var screen := _box(root, Vector3(0.03, 0.25, 0.4), Vector3(0.095, 0.68, 0), Color("7fc8f0"), ghost)
			if not ghost:
				_emissive(screen, Color("7fc8f0"), 0.8)
			_box(root, Vector3(0.08, 0.16, 0.08), Vector3(0.12, 0.55, 0), Color("2a2d34"), ghost)
			_box(root, Vector3(0.12, 0.02, 0.3), Vector3(-0.15, 0.5, 0), Color("dfe3e8"), ghost)
			_box(root, Vector3(0.38, 0.06, 0.38), Vector3(-1, 0.16, 0), Color("3b4a63"), ghost)
			_box(root, Vector3(0.06, 0.4, 0.38), Vector3(-1.19, 0.36, 0), Color("3b4a63"), ghost)
		"colgante":
			_cyl(root, 0.01, 0.01, 0.95, Vector3(0, 2.08, 0), IRON, ghost)
			_cyl(root, 0.03, 0.03, 0.06, Vector3(0, 1.62, 0), _c("metal", BRASS), ghost)
			var dome := _sphere(root, 0.22, Vector3(0, 1.45, 0), _c("metal", BRASS), ghost)
			dome.scale = Vector3(1, 0.62, 1)
			_glow(_sphere(root, 0.09, Vector3(0, 1.36, 0), WARM_LIGHT, ghost), ghost)
			if not ghost:
				_light(root, Vector3(0, 1.25, 0), 3.4, 1.0)
		"sofa":
			# Banco corrido tapizado, como los de los restaurantes.
			var c := Vector3(0.5, 0, 0)
			var fabric := _c("tela", Color("e2928c"))
			_box(root, Vector3(1.86, 0.1, 0.78), c + Vector3(0, 0.05, 0), DARK_WOOD, ghost)
			_box(root, Vector3(1.8, 0.2, 0.74), c + Vector3(0, 0.2, 0.02), fabric.darkened(0.15), ghost)
			for i in 2:
				_box(root, Vector3(0.86, 0.1, 0.62), c + Vector3(-0.45 + i * 0.9, 0.34, 0.07), fabric, ghost)
			for i in 4:
				var tuft := _box(root, Vector3(0.42, 0.5, 0.14), c + Vector3(-0.67 + i * 0.446, 0.62, -0.3), fabric.lightened(0.04 * (i % 2)), ghost)
				tuft.rotation.x = -0.12
			_box(root, Vector3(1.86, 0.08, 0.2), c + Vector3(0, 0.9, -0.33), DARK_WOOD, ghost)
			for sign in [-1.0, 1.0]:
				_box(root, Vector3(0.1, 0.5, 0.78), c + Vector3(sign * 0.88, 0.3, 0), DARK_WOOD, ghost)
		"macetero":
			# Jardinera de madera con setos y flores.
			var c := Vector3(0.5, 0, 0)
			_box(root, Vector3(1.8, 0.36, 0.46), c + Vector3(0, 0.18, 0), WOOD.darkened(0.12), ghost)
			for i in 6:
				_box(root, Vector3(0.02, 0.32, 0.47), c + Vector3(-0.75 + i * 0.3, 0.18, 0), DARK_WOOD, ghost)
			_box(root, Vector3(1.86, 0.05, 0.52), c + Vector3(0, 0.38, 0), LIGHT_WOOD, ghost)
			for i in 4:
				_bush(root, c + Vector3(-0.66 + i * 0.44, 0.52, 0), 0.22, 5, ghost)
			_flower_bed(root, c + Vector3(0, 0.62, 0.05), 0.75, 14, ghost)
		"fogon", "fogon_4", "horno", "plancha", "nevera", "mesa_acero", "fregadero", "lavavajillas", "campana":
			_kitchen_item(root, def.get("estilo", ""), ghost)
		"pase":
			# Mostrador de acero con encimera de mármol: los platos salen hacia el frente (+z).
			_box(root, Vector3(0.96, 0.86, 0.7), Vector3(0, 0.43, -0.1), Color("c7ccd1"), ghost)
			_box(root, Vector3(0.9, 0.08, 0.04), Vector3(0, 0.12, 0.26), Color("8e979f"), ghost)
			_box(root, Vector3(1.0, 0.05, 0.84), Vector3(0, 0.885, -0.02), Color("f5f3ee"), ghost)
			# Lámparas que mantienen calientes los platos.
			for dx in [-0.25, 0.25]:
				_cyl(root, 0.012, 0.012, 0.5, Vector3(dx, 1.15, -0.25), Color("90a4ae"), ghost)
			_glow(_box(root, Vector3(0.8, 0.05, 0.16), Vector3(0, 1.4, -0.2), Color("ffb36b"), ghost), ghost)
			for k in 2:
				_cyl(root, 0.12, 0.1, 0.03, Vector3(-0.2 + k * 0.4, 0.925, -0.05), CERAMIC, ghost)
				_sphere(root, 0.06, Vector3(-0.2 + k * 0.4, 0.96, -0.05), [Color("e2a35a"), Color("7fb069")][k], ghost)
			if not ghost:
				_light(root, Vector3(0, 1.25, -0.1), 1.6, 0.5)
		"cafetera":
			# Mueble bajo de acero con la cafetera encima y unas tazas.
			_box(root, Vector3(0.9, 0.82, 0.8), Vector3(0, 0.41, -0.05), Color("dfe3e6"), ghost)
			_box(root, Vector3(0.94, 0.04, 0.84), Vector3(0, 0.84, -0.05), Color("f5f3ee"), ghost)
			_box(root, Vector3(0.46, 0.44, 0.36), Vector3(0.05, 1.08, -0.15), Color("37474f"), ghost)
			_box(root, Vector3(0.48, 0.06, 0.38), Vector3(0.05, 1.33, -0.15), Color("263238"), ghost)
			_box(root, Vector3(0.06, 0.12, 0.06), Vector3(0.05, 0.95, 0.06), Color("90a4ae"), ghost)
			_glow(_box(root, Vector3(0.05, 0.05, 0.02), Vector3(-0.12, 1.2, 0.04), Color("ef5350"), ghost), ghost)
			for k in 3:
				_cyl(root, 0.045, 0.04, 0.08, Vector3(-0.3 + k * 0.1, 0.9, 0.18), Color("fafafa"), ghost)
		"despensa":
			# Estantería metálica con cajas, sacos y botes, apoyada en la pared del fondo (-z).
			var metal := Color("9aa4ad")
			for corner in [Vector3(-0.44, 0, -0.38), Vector3(0.44, 0, -0.38), Vector3(-0.44, 0, 0.1), Vector3(0.44, 0, 0.1)]:
				_box(root, Vector3(0.04, 1.5, 0.04), corner + Vector3(0, 0.75, 0), metal, ghost)
			var goods := [Color("c49a6c"), Color("d8b386"), Color("e8d9c0"), Color("b5885a"), Color("d1495b"), Color("66a182")]
			for shelf in 4:
				var y := 0.08 + shelf * 0.44
				_box(root, Vector3(0.92, 0.03, 0.52), Vector3(0, y, -0.14), metal.lightened(0.15), ghost)
				if shelf == 3:
					continue
				for i in 3:
					var col: Color = goods[(i + shelf * 2) % goods.size()]
					var hgt := 0.18 + float((i + shelf) % 3) * 0.05
					if (i + shelf) % 3 == 1:
						_cyl(root, 0.08, 0.08, hgt, Vector3(-0.28 + i * 0.28, y + hgt / 2.0 + 0.015, -0.14), col, ghost)
					else:
						_box(root, Vector3(0.24, hgt, 0.34), Vector3(-0.28 + i * 0.28, y + hgt / 2.0 + 0.015, -0.14), col, ghost)
		_:
			if not DecorModels.build(root, def.get("estilo", ""), ghost):
				_box(root, Vector3(0.8, 0.8, 0.8), Vector3(0, 0.4, 0), Color("b0bec5"), ghost)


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


## Equipos de cocina de acero. Sin girar, el frente mira hacia la cámara del juego.
static func _kitchen_item(parent: Node3D, style: String, ghost: bool) -> void:
	# Se modela con el frente hacia -x y se gira para que mire hacia la cámara (+z).
	var root := Node3D.new()
	root.rotation.y = PI / 2.0
	parent.add_child(root)
	var steel := Color("c7ccd1")
	var dark := Color("3d4248")
	match style:
		"fogon":
			_box(root, Vector3(0.92, 0.78, 0.92), Vector3(0, 0.39, 0), dark, ghost)
			_box(root, Vector3(0.94, 0.03, 0.94), Vector3(0, 0.795, 0), steel, ghost)
			for dz in [-0.2, 0.2]:
				_glow(_box(root, Vector3(0.26, 0.02, 0.26), Vector3(0, 0.82, dz), Color("e2553b"), ghost), ghost)
			_cyl(root, 0.13, 0.12, 0.16, Vector3(0, 0.91, -0.2), Color("b8bec4"), ghost)
			_cyl(root, 0.14, 0.12, 0.05, Vector3(0, 0.85, 0.2), Color("2a2d34"), ghost)
			for dz in [-0.2, 0.2]:
				_box(root, Vector3(0.04, 0.05, 0.05), Vector3(-0.46, 0.62, dz), Color("b0bec5"), ghost)
			# Campana encima.
			_box(root, Vector3(0.8, 0.16, 0.8), Vector3(0.05, 1.55, 0), steel, ghost)
			_box(root, Vector3(0.26, 0.5, 0.26), Vector3(0.15, 1.85, 0), Color("aab1b7"), ghost)
		"fogon_4":
			_box(root, Vector3(0.92, 0.78, 0.92), Vector3(0, 0.39, 0), dark, ghost)
			for dx in [-0.2, 0.2]:
				for dz in [-0.2, 0.2]:
					_glow(_box(root, Vector3(0.24, 0.02, 0.24), Vector3(dx, 0.79, dz), Color("e2553b"), ghost), ghost)
			_cyl(root, 0.13, 0.12, 0.16, Vector3(0.2, 0.88, -0.2), Color("b8bec4"), ghost)
			_cyl(root, 0.14, 0.14, 0.02, Vector3(0.2, 0.97, -0.2), Color("9aa2a9"), ghost)
			_cyl(root, 0.14, 0.12, 0.05, Vector3(-0.2, 0.82, 0.2), Color("2a2d34"), ghost)
			_box(root, Vector3(0.24, 0.02, 0.03), Vector3(-0.2, 0.84, 0.42), Color("2a2d34"), ghost)
			for dz in [-0.3, -0.1, 0.1, 0.3]:
				_box(root, Vector3(0.04, 0.05, 0.05), Vector3(-0.46, 0.62, dz), Color("b0bec5"), ghost)
		"horno":
			_box(root, Vector3(0.92, 0.95, 0.92), Vector3(0, 0.475, 0), steel, ghost)
			_box(root, Vector3(0.03, 0.4, 0.7), Vector3(-0.47, 0.42, 0), Color("2a2d34"), ghost)
			_box(root, Vector3(0.05, 0.04, 0.6), Vector3(-0.5, 0.68, 0), Color("90a4ae"), ghost)
			_box(root, Vector3(0.04, 0.06, 0.04), Vector3(-0.47, 0.85, -0.25), Color("37474f"), ghost)
			_box(root, Vector3(0.04, 0.06, 0.04), Vector3(-0.47, 0.85, 0.25), Color("37474f"), ghost)
			_glow(_box(root, Vector3(0.02, 0.04, 0.1), Vector3(-0.47, 0.85, 0.0), Color("ffb74d"), ghost), ghost)
		"plancha":
			_box(root, Vector3(0.92, 0.78, 0.92), Vector3(0, 0.39, 0), dark, ghost)
			_box(root, Vector3(0.86, 0.04, 0.86), Vector3(0, 0.8, 0), Color("22262b"), ghost)
			for i in 5:
				_box(root, Vector3(0.84, 0.015, 0.03), Vector3(0, 0.83, -0.32 + i * 0.16), Color("5b6168"), ghost)
			for dz in [-0.25, 0.0, 0.25]:
				_box(root, Vector3(0.04, 0.06, 0.06), Vector3(-0.46, 0.6, dz), Color("b0bec5"), ghost)
		"nevera":
			_box(root, Vector3(0.9, 1.7, 0.86), Vector3(0, 0.85, 0), Color("e9ecef"), ghost)
			_box(root, Vector3(0.02, 0.02, 0.84), Vector3(-0.46, 0.95, 0), Color("90a4ae"), ghost)
			_box(root, Vector3(0.04, 0.36, 0.04), Vector3(-0.47, 1.25, 0.32), Color("78909c"), ghost)
			_box(root, Vector3(0.04, 0.36, 0.04), Vector3(-0.47, 0.65, 0.32), Color("78909c"), ghost)
			_glow(_box(root, Vector3(0.02, 0.04, 0.04), Vector3(-0.47, 1.6, -0.3), Color("81d4fa"), ghost), ghost)
		"mesa_acero":
			_box(root, Vector3(0.92, 0.05, 0.92), Vector3(0, 0.85, 0), Color("dfe3e6"), ghost)
			_box(root, Vector3(0.88, 0.03, 0.88), Vector3(0, 0.3, 0), steel, ghost)
			for corner in [Vector3(-0.42, 0, -0.42), Vector3(0.42, 0, -0.42), Vector3(-0.42, 0, 0.42), Vector3(0.42, 0, 0.42)]:
				_box(root, Vector3(0.05, 0.84, 0.05), corner + Vector3(0, 0.42, 0), Color("90a4ae"), ghost)
			_box(root, Vector3(0.3, 0.04, 0.2), Vector3(0.1, 0.9, 0.1), Color("a0673a"), ghost)
		"fregadero":
			_box(root, Vector3(0.92, 0.8, 0.92), Vector3(0, 0.4, 0), steel, ghost)
			_box(root, Vector3(0.7, 0.05, 0.7), Vector3(0, 0.82, 0), Color("dfe3e6"), ghost)
			_box(root, Vector3(0.5, 0.02, 0.5), Vector3(0, 0.84, 0), Color("78909c"), ghost)
			_cyl(root, 0.03, 0.03, 0.4, Vector3(0.3, 1.0, 0), Color("b0bec5"), ghost)
			_box(root, Vector3(0.22, 0.03, 0.03), Vector3(0.2, 1.19, 0), Color("b0bec5"), ghost)
		"lavavajillas":
			_box(root, Vector3(0.92, 0.9, 0.92), Vector3(0, 0.45, 0), Color("dfe3e6"), ghost)
			_box(root, Vector3(0.03, 0.6, 0.8), Vector3(-0.47, 0.42, 0), steel, ghost)
			_box(root, Vector3(0.03, 0.12, 0.8), Vector3(-0.47, 0.8, 0), Color("2a2d34"), ghost)
			_glow(_box(root, Vector3(0.02, 0.04, 0.04), Vector3(-0.49, 0.8, 0.28), Color("81c784"), ghost), ghost)
			_box(root, Vector3(0.05, 0.04, 0.5), Vector3(-0.5, 0.68, 0), Color("90a4ae"), ghost)
		"campana":
			# Cuelga del techo sobre los fogones; la gente pasa por debajo.
			_box(root, Vector3(0.95, 0.22, 0.95), Vector3(0, 1.52, 0), steel, ghost)
			_box(root, Vector3(0.7, 0.14, 0.7), Vector3(0, 1.67, 0), Color("b0bec5"), ghost)
			_box(root, Vector3(0.3, 0.7, 0.3), Vector3(0, 2.1, 0), Color("90a4ae"), ghost)


## Mesa con sus sillas alrededor (respaldo hacia fuera). Cada estilo tiene su tablero, su pie
## y su modelo de silla; el tablero queda siempre a la misma altura (0,43) y el asiento a la
## de los personajes sentados.
static func _table(root: Node3D, def: Dictionary, ghost: bool) -> void:
	var style: String = def.get("estilo", "madera")
	var chair := "listones"
	match style:
		"elegante":
			_cyl(root, 0.2, 0.22, 0.03, Vector3(0, 0.015, 0), IRON, ghost)
			_cyl(root, 0.035, 0.035, 0.38, Vector3(0, 0.21, 0), IRON, ghost)
			# Mantel blanco que cae por los lados, vela y flores.
			_box(root, Vector3(0.74, 0.04, 0.74), Vector3(0, 0.42, 0), DARK_WOOD, ghost)
			_box(root, Vector3(0.82, 0.02, 0.82), Vector3(0, 0.45, 0), Color.WHITE, ghost)
			_box(root, Vector3(0.83, 0.2, 0.83), Vector3(0, 0.35, 0), Color("f7f5ef"), ghost)
			_candle(root, Vector3(0.14, 0.46, 0.1), ghost)
			chair = "terciopelo"
		"bistro":
			# Tablero redondo con canto de latón sobre pie de hierro con cruceta.
			var metal := _c("metal", IRON)
			_cyl(root, 0.2, 0.2, 0.02, Vector3(0, 0.01, 0), metal, ghost)
			_cyl(root, 0.03, 0.035, 0.4, Vector3(0, 0.22, 0), metal, ghost)
			for k in 2:
				_box(root, Vector3(0.36, 0.02, 0.03), Vector3(0, 0.39, 0), metal, ghost).rotation.y = k * PI / 2.0
			_cyl(root, 0.37, 0.37, 0.025, Vector3(0, 0.41, 0), BRASS, ghost)
			_cyl(root, 0.36, 0.36, 0.03, Vector3(0, 0.435, 0), Color("f3efe7"), ghost)
			chair = "rejilla"
		"roble":
			var oak := Color("b07a4a")
			_cyl(root, 0.2, 0.22, 0.03, Vector3(0, 0.015, 0), IRON, ghost)
			_cyl(root, 0.035, 0.035, 0.38, Vector3(0, 0.21, 0), IRON, ghost)
			_box(root, Vector3(0.8, 0.05, 0.8), Vector3(0, 0.425, 0), oak, ghost)
			for k in 3:
				_box(root, Vector3(0.8, 0.002, 0.012), Vector3(0, 0.451, -0.22 + k * 0.22), oak.darkened(0.18), ghost)
			chair = "tapizada"
		"redonda":
			# Tablero redondo sobre tres patas abiertas.
			var wood := _c("madera", LIGHT_WOOD)
			_cyl(root, 0.42, 0.42, 0.045, Vector3(0, 0.43, 0), wood, ghost)
			for k in 3:
				var a := k * TAU / 3.0
				var leg := _cyl(root, 0.022, 0.03, 0.44, Vector3(sin(a) * 0.12, 0.2, cos(a) * 0.12), wood.darkened(0.15), ghost)
				leg.rotation = Vector3(cos(a) * 0.22, 0, -sin(a) * 0.22)
			chair = "carcasa"
		"diner":
			# Tablero blanco con canto cromado ondulado y pie de columna.
			var chrome := Color("d8dde2")
			_cyl(root, 0.22, 0.24, 0.03, Vector3(0, 0.015, 0), chrome, ghost)
			_cyl(root, 0.04, 0.04, 0.38, Vector3(0, 0.21, 0), chrome, ghost)
			_box(root, Vector3(0.8, 0.045, 0.8), Vector3(0, 0.425, 0), chrome, ghost)
			_box(root, Vector3(0.76, 0.02, 0.76), Vector3(0, 0.455, 0), _c("acento", Color("f2f0eb")), ghost)
			_cyl(root, 0.03, 0.03, 0.1, Vector3(-0.22, 0.51, -0.2), Color("d1342f"), ghost)
			_cyl(root, 0.03, 0.03, 0.1, Vector3(-0.15, 0.51, -0.2), Color("ffd166"), ghost)
			chair = "vinilo"
		"baja":
			# Losa gruesa de madera sobre patas cortas y anchas, con cojines.
			var wood := _c("madera", Color("b07a4a"))
			_box(root, Vector3(0.84, 0.08, 0.7), Vector3(0, 0.41, 0), wood, ghost)
			for x in [-0.34, 0.34]:
				_box(root, Vector3(0.1, 0.37, 0.6), Vector3(x, 0.185, 0), wood.darkened(0.2), ghost)
			_cyl(root, 0.05, 0.04, 0.07, Vector3(0.12, 0.485, 0.05), Color("f3efe7"), ghost)
			chair = "cojin"
		"marmol":
			var stone := _c("piedra", Color("f2f0eb"))
			_cyl(root, 0.05, 0.22, 0.4, Vector3(0, 0.2, 0), BRASS, ghost)
			_box(root, Vector3(0.84, 0.02, 0.84), Vector3(0, 0.395, 0), BRASS, ghost)
			_box(root, Vector3(0.82, 0.05, 0.82), Vector3(0, 0.425, 0), stone, ghost)
			for k in 3:
				var vein := _box(root, Vector3(0.6 - k * 0.12, 0.003, 0.014), Vector3(-0.05 + k * 0.06, 0.451, -0.2 + k * 0.18), stone.darkened(0.38) if stone.v > 0.5 else stone.lightened(0.55), ghost)
				vein.rotation.y = 0.5 - k * 0.3
			_candle(root, Vector3(0.14, 0.45, 0.1), ghost)
			chair = "concha"
		"industrial":
			# Marco de tubo y tablero de madera recuperada.
			var metal := _c("metal", Color("5b6168"))
			var wood := _c("madera", Color("8a5a35"))
			for corner in [Vector3(-0.33, 0, -0.33), Vector3(0.33, 0, -0.33), Vector3(-0.33, 0, 0.33), Vector3(0.33, 0, 0.33)]:
				_cyl(root, 0.022, 0.022, 0.41, corner + Vector3(0, 0.205, 0), metal, ghost)
			_box(root, Vector3(0.7, 0.025, 0.025), Vector3(0, 0.1, -0.33), metal, ghost)
			_box(root, Vector3(0.7, 0.025, 0.025), Vector3(0, 0.1, 0.33), metal, ghost)
			for k in 4:
				_box(root, Vector3(0.78, 0.04, 0.19), Vector3(0, 0.43, -0.29 + k * 0.195), wood.lightened(0.05 * (k % 2)), ghost)
			chair = "chapa"
		_:
			# Pino: tablero cuadrado de cuatro patas.
			var wood := _c("madera", LIGHT_WOOD)
			var edge := _c("borde", WOOD)
			_box(root, Vector3(0.78, 0.02, 0.78), Vector3(0, 0.4, 0), edge, ghost)
			_box(root, Vector3(0.76, 0.04, 0.76), Vector3(0, 0.43, 0), wood, ghost)
			for corner in [Vector3(-0.32, 0, -0.32), Vector3(0.32, 0, -0.32), Vector3(-0.32, 0, 0.32), Vector3(0.32, 0, 0.32)]:
				_box(root, Vector3(0.05, 0.4, 0.05), corner + Vector3(0, 0.2, 0), edge, ghost)
	if style != "baja" and style != "diner":
		_vase(root, Vector3(0, 0.45, 0), ghost)
	for offset in RestaurantLayout.SEAT_OFFSETS[int(def.get("plazas", 2))]:
		var s := Vector3(offset.x, 0, offset.y)
		var away := s.normalized()
		_chair(root, s, away, chair, ghost)


static func _candle(root: Node3D, at: Vector3, ghost: bool) -> void:
	_cyl(root, 0.025, 0.03, 0.03, at + Vector3(0, 0.015, 0), BRASS, ghost)
	_glow(_cyl(root, 0.018, 0.018, 0.09, at + Vector3(0, 0.07, 0), Color("fff4dc"), ghost), ghost)


## Una silla en `s` con el respaldo hacia `away` (lejos de la mesa).
static func _chair(root: Node3D, s: Vector3, away: Vector3, kind: String, ghost: bool) -> void:
	var side := Vector3(away.z, 0, away.x)
	var across_x := absf(away.x) > 0.5
	# Tamaño de una pieza que va "a lo ancho" del respaldo.
	var wide := func(w: float, h: float, d: float) -> Vector3:
		return Vector3(d, h, w) if across_x else Vector3(w, h, d)
	var legs := func(color: Color, h: float, spread: float, thick: float) -> void:
		for a in [-1.0, 1.0]:
			for b in [-1.0, 1.0]:
				_box(root, Vector3(thick, h, thick), s + side * a * spread + away * b * spread + Vector3(0, h / 2.0, 0), color, ghost)
	match kind:
		"terciopelo", "concha":
			var fabric := _c("tela", VELVET)
			legs.call(BRASS, 0.12, 0.14, 0.035)
			_box(root, Vector3(0.38, 0.03, 0.38), s + Vector3(0, 0.125, 0), BRASS, ghost)
			_box(root, Vector3(0.36, 0.07, 0.36), s + Vector3(0, 0.165, 0), fabric, ghost)
			if kind == "concha":
				# Respaldo en concha: gajos en abanico.
				for k in 5:
					var t := (k - 2) / 2.0
					var g := _box(root, wide.call(0.09, 0.34 - absf(t) * 0.08, 0.06), s + side * t * 0.13 + away * (0.16 + absf(t) * 0.02) + Vector3(0, 0.36 - absf(t) * 0.04, 0), fabric.lightened(0.04 * (k % 2)), ghost)
					if across_x:
						g.rotation.x = -t * 0.25
					else:
						g.rotation.z = t * 0.25
			else:
				for a2 in [-1.0, 1.0]:
					_box(root, Vector3(0.035, 0.46, 0.035), s + side * a2 * 0.16 + away * 0.17 + Vector3(0, 0.37, 0), BRASS, ghost)
				_box(root, wide.call(0.36, 0.04, 0.035), s + away * 0.17 + Vector3(0, 0.6, 0), BRASS, ghost)
				_box(root, wide.call(0.3, 0.3, 0.07), s + away * 0.16 + Vector3(0, 0.4, 0), fabric, ghost)
		"rejilla":
			# Asiento redondo de mimbre con aro y respaldo curvado de varilla.
			var metal := _c("metal", IRON)
			var cane := _c("tela", Color("d8b67a"))
			for a in [-1.0, 1.0]:
				for b in [-1.0, 1.0]:
					_cyl(root, 0.014, 0.014, 0.15, s + side * a * 0.12 + away * b * 0.12 + Vector3(0, 0.07, 0), metal, ghost)
			_cyl(root, 0.19, 0.19, 0.03, s + Vector3(0, 0.15, 0), metal, ghost)
			_cyl(root, 0.175, 0.175, 0.035, s + Vector3(0, 0.165, 0), cane, ghost)
			for k in 5:
				var t := (k - 2) / 2.0
				_box(root, Vector3(0.018, 0.34, 0.018), s + side * t * 0.15 + away * (0.16 - absf(t) * 0.03) + Vector3(0, 0.34, 0), metal, ghost)
			_box(root, wide.call(0.34, 0.12, 0.03), s + away * 0.15 + Vector3(0, 0.46, 0), cane, ghost)
			_box(root, wide.call(0.36, 0.025, 0.03), s + away * 0.15 + Vector3(0, 0.53, 0), metal, ghost)
		"tapizada":
			var fabric := _c("tela", Color("2f6b5e"))
			var oak := Color("8a5a35")
			legs.call(oak, 0.13, 0.15, 0.04)
			_box(root, Vector3(0.38, 0.03, 0.38), s + Vector3(0, 0.13, 0), oak, ghost)
			_box(root, Vector3(0.37, 0.07, 0.37), s + Vector3(0, 0.175, 0), fabric, ghost)
			_box(root, wide.call(0.36, 0.36, 0.08), s + away * 0.16 + Vector3(0, 0.38, 0), fabric, ghost)
			_box(root, wide.call(0.38, 0.04, 0.09), s + away * 0.16 + Vector3(0, 0.58, 0), oak, ghost)
		"carcasa":
			# Asiento de carcasa redondeada sobre cuatro patas de madera abiertas.
			var fabric := _c("tela", Color("9fb7a6"))
			var wood := _c("madera", LIGHT_WOOD)
			for a in [-1.0, 1.0]:
				for b in [-1.0, 1.0]:
					_cyl(root, 0.015, 0.02, 0.16, s + side * a * 0.13 + away * b * 0.13 + Vector3(0, 0.075, 0), wood, ghost)
			var seat := _sphere(root, 0.2, s + Vector3(0, 0.17, 0), fabric, ghost)
			seat.scale = Vector3(1.0, 0.22, 1.0)
			var shell := _sphere(root, 0.2, s + away * 0.13 + Vector3(0, 0.33, 0), fabric, ghost)
			shell.scale = wide.call(1.0, 0.85, 0.3)
		"vinilo":
			# Vinilo brillante con patas cromadas.
			var fabric := _c("tela", Color("b5443b"))
			var chrome := Color("d8dde2")
			legs.call(chrome, 0.13, 0.14, 0.03)
			_set_finish(_cyl(root, 0.19, 0.19, 0.07, s + Vector3(0, 0.165, 0), fabric, ghost), "vinilo", ghost)
			for a2 in [-1.0, 1.0]:
				_box(root, Vector3(0.03, 0.3, 0.03), s + side * a2 * 0.15 + away * 0.15 + Vector3(0, 0.3, 0), chrome, ghost)
			_set_finish(_box(root, wide.call(0.34, 0.2, 0.07), s + away * 0.16 + Vector3(0, 0.42, 0), fabric, ghost), "vinilo", ghost)
		"chapa":
			# Silla de chapa con respaldo de lamas.
			var metal := _c("metal", Color("5b6168"))
			legs.call(metal, 0.14, 0.14, 0.025)
			_box(root, Vector3(0.36, 0.03, 0.36), s + Vector3(0, 0.155, 0), metal, ghost)
			for a2 in [-1.0, 1.0]:
				_box(root, Vector3(0.025, 0.42, 0.025), s + side * a2 * 0.16 + away * 0.17 + Vector3(0, 0.36, 0), metal, ghost)
			for k in 3:
				_box(root, wide.call(0.32, 0.05, 0.02), s + away * 0.17 + Vector3(0, 0.36 + k * 0.08, 0), metal.lightened(0.1), ghost)
		"cojin":
			# Dos cojines apilados en el suelo y un respaldo bajo.
			var fabric := _c("tela", Color("5d7a4f"))
			_box(root, Vector3(0.42, 0.07, 0.42), s + Vector3(0, 0.035, 0), fabric.darkened(0.2), ghost)
			_box(root, Vector3(0.38, 0.08, 0.38), s + Vector3(0, 0.11, 0), fabric, ghost)
			_box(root, wide.call(0.38, 0.24, 0.06), s + away * 0.18 + Vector3(0, 0.2, 0), Color("b07a4a"), ghost)
		_:
			# Pino: asiento de madera y respaldo de tres listones.
			var wood := _c("madera", LIGHT_WOOD)
			var cushion := _c("tela", CUSHION)
			var dark := _c("borde", WOOD)
			legs.call(dark, 0.13, 0.15, 0.04)
			_box(root, Vector3(0.38, 0.035, 0.38), s + Vector3(0, 0.14, 0), wood, ghost)
			_box(root, Vector3(0.3, 0.03, 0.3), s + Vector3(0, 0.17, 0), cushion, ghost)
			for a2 in [-1.0, 1.0]:
				_box(root, Vector3(0.04, 0.46, 0.04), s + side * a2 * 0.16 + away * 0.17 + Vector3(0, 0.37, 0), dark, ghost)
			for k in 3:
				_box(root, Vector3(0.035, 0.3, 0.035), s + side * (k - 1) * 0.08 + away * 0.17 + Vector3(0, 0.42, 0), wood, ghost)
			_box(root, wide.call(0.36, 0.05, 0.04), s + away * 0.17 + Vector3(0, 0.6, 0), dark, ghost)


## Florero pequeño con una flor (sobre las mesas).
static func _vase(root: Node3D, at: Vector3, ghost: bool) -> void:
	_cyl(root, 0.035, 0.03, 0.09, at + Vector3(0, 0.045, 0), Color("e8f1f8", 0.95), ghost)
	_cyl(root, 0.006, 0.006, 0.1, at + Vector3(0, 0.12, 0), LEAF_DARK, ghost)
	_sphere(root, 0.04, at + Vector3(0, 0.18, 0), FLOWERS[0], ghost)
	_sphere(root, 0.03, at + Vector3(0.04, 0.15, 0.01), FLOWERS[3], ghost)
	var leaf := _sphere(root, 0.03, at + Vector3(-0.03, 0.13, 0), LEAF, ghost)
	leaf.scale = Vector3(1.4, 0.5, 0.8)


## Maceta con borde y tierra.
static func _pot(root: Node3D, at: Vector3, radius: float, height: float, color: Color, ghost: bool) -> void:
	_cyl(root, radius, radius * 0.75, height, at + Vector3(0, height / 2.0, 0), color, ghost)
	_cyl(root, radius * 1.08, radius * 1.08, 0.05, at + Vector3(0, height - 0.02, 0), color.darkened(0.06), ghost)
	_cyl(root, radius * 0.95, radius * 0.95, 0.02, at + Vector3(0, height, 0), Color("5b3d26"), ghost)


## Mata de hojas: varias bolas en tres verdes.
static func _bush(root: Node3D, at: Vector3, radius: float, count: int, ghost: bool) -> void:
	var greens := [LEAF, LEAF_DARK, LEAF_LIGHT]
	_sphere(root, radius, at, LEAF, ghost)
	for i in count:
		var a := i * TAU / count + 0.4
		var r := radius * (0.55 + 0.1 * (i % 3))
		var p := at + Vector3(cos(a) * radius * 0.7, (i % 2) * radius * 0.35 - 0.05, sin(a) * radius * 0.7)
		_sphere(root, r, p, greens[i % 3], ghost)


## Hojas alargadas que salen de la maceta en abanico.
static func _leaf_fan(root: Node3D, at: Vector3, count: int, length: float, ghost: bool) -> void:
	for i in count:
		var a := i * TAU / count
		var leaf := _sphere(root, 0.08, at + Vector3(cos(a) * length * 0.55, 0.12, sin(a) * length * 0.55), LEAF_DARK if i % 2 == 0 else LEAF, ghost)
		leaf.scale = Vector3(length / 0.16, 0.25, 0.5)
		leaf.rotation = Vector3(0, -a, 0.5)


## Copa de árbol: bolas grandes en tres verdes.
static func _canopy(root: Node3D, at: Vector3, radius: float, ghost: bool) -> void:
	var spots := [Vector3(0, 0, 0), Vector3(0.26, -0.08, 0.1), Vector3(-0.24, -0.04, 0.12), Vector3(0.05, 0.22, -0.08),
			Vector3(-0.1, -0.12, -0.24), Vector3(0.16, 0.08, 0.26), Vector3(-0.2, 0.16, 0.0)]
	var greens := [LEAF, LEAF_DARK, LEAF_LIGHT]
	for i in spots.size():
		_sphere(root, radius * (0.82 - 0.06 * (i % 3)), at + spots[i] * (radius / 0.42), greens[i % 3], ghost)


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
	_materials[key] = mat
	return mat


## Cambia el acabado de una pieza (p. ej. el vinilo brillante de las sillas de diner).
static func _set_finish(m: MeshInstance3D, finish: String, ghost: bool) -> MeshInstance3D:
	m.material_override = _material(m.get_meta("color", Color.WHITE), ghost, finish)
	return m


## Da a la pieza un material propio que brilla con su color (pantallas, bombillas, llamas).
static func _emissive(m: MeshInstance3D, color: Color, energy: float) -> StandardMaterial3D:
	var mat := (m.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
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
