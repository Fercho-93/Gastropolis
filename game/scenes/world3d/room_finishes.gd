class_name RoomFinishes
extends Node3D
## Acabados del local en 3D: suelos con textura, paredes con ventanas, cuadros y luces.
## Se rehace entero cuando cambian los suelos o las paredes (es barato). La luz de las
## cristales cambian con la hora (set_night); las lámparas las enciende DayLight.

const STREET_COLOR := Color("fffaf0")
const FRAME_COLOR := Color("f4f1ea")
const WARM := Color("ffd9a0")
const THICKNESS := 0.2
## Lado (en casillas) de cada trozo del suelo.
const FLOOR_CHUNK := 4
const H := RestaurantLayout.WALL_HEIGHT
## Suelos y paredes: textura en coordenadas del mundo con relieve (ver finish.gdshader).
const FINISH_SHADER := preload("res://scenes/world3d/finish.gdshader")
## Rugosidad de las juntas (las caras de las piezas brillan más según su acabado).
const JOINT_ROUGHNESS := 0.92
## Fuerza del relieve con "relieve" = 1 en suelos.json o paredes.json.
const RELIEF_SCALE := 2.2

var sim: RestaurantSim
var night := 0.0
var _floor_root: Node3D
var _wall_root: Node3D
var _room_root: Node3D
var _show_plan := false
var _wall_mats := {}
var _glass_mat: StandardMaterial3D
var _frame_mat: StandardMaterial3D
var _highlight: MeshInstance3D
## Paredes de cada grupo ("N" fondo, "O" fachada, "I" interiores), enteras y bajadas (cuando
## tapan la vista se ve solo un murete bajo, como en los Sims; ver wall_mode).
var _side_full := {}
var _side_stub := {}
var _hidden_sides := {}
var _leaves: DoorLeaves
var _shelves := {}


func setup(restaurant_sim: RestaurantSim) -> void:
	sim = restaurant_sim
	_leaves = DoorLeaves.new(sim)
	_floor_root = Node3D.new()
	add_child(_floor_root)
	_wall_root = Node3D.new()
	add_child(_wall_root)
	_glass_mat = StandardMaterial3D.new()
	_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_mat.roughness = 0.1
	_glass_mat.metallic_specular = 0.8
	_glass_mat.emission_enabled = true
	_frame_mat = StandardMaterial3D.new()
	_frame_mat.albedo_color = FRAME_COLOR
	_frame_mat.roughness = 0.6
	PaintLook.paint(_frame_mat)
	_highlight = MeshInstance3D.new()
	_highlight.mesh = BoxMesh.new()
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(1.0, 0.85, 0.3, 0.55)
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_highlight.material_override = hm
	_highlight.visible = false
	add_child(_highlight)
	_room_root = Node3D.new()
	add_child(_room_root)
	sim.finishes_changed.connect(rebuild)
	sim.layout_changed.connect(_build_rooms)
	sim.layout_changed.connect(_sync_kitchen_shelves)
	sim.rooms_changed.connect(_build_rooms)
	rebuild()
	set_night(0.0)


func rebuild() -> void:
	for n in [_floor_root, _wall_root]:
		for child in n.get_children():
			child.queue_free()
	for side in ["N", "O", "E", "S", "I"]:
		_side_full[side] = Node3D.new()
		_wall_root.add_child(_side_full[side])
		_side_stub[side] = Node3D.new()
		_side_stub[side].visible = false
		_wall_root.add_child(_side_stub[side])
	_hidden_sides.clear()
	_leaves.clear()
	_shelves.clear()
	_build_floors()
	_build_walls()
	_sync_kitchen_shelves()
	_build_rooms()
	set_night(night)


# --- Suelos ------------------------------------------------------------------------------

func _build_floors() -> void:
	var layout := sim.layout
	var r := layout.region
	var groups := {}
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			var cell := Vector2i(x, y)
			var style := "calle"
			if x >= 0:
				style = layout.floors.get(cell, "zona")
			# En trozos de FLOOR_CHUNK casillas: cada pieza recibe un número limitado de
			# luces, y de noche cada lámpara tiene que alumbrar su trozo de suelo.
			var key := [style, Vector2i(floori(float(x) / FLOOR_CHUNK), floori(float(y) / FLOOR_CHUNK))]
			if not groups.has(key):
				groups[key] = []
			groups[key].append(cell)
	var mats := {}
	for group in groups:
		var key: String = group[0]
		var cells: Array = groups[group]
		if not mats.has(key):
			mats[key] = _floor_material(key)
		var mat: Material = mats[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var tile := BoxMesh.new()
		tile.size = Vector3(1.0, 0.1, 1.0)
		mm.mesh = tile
		mm.instance_count = cells.size()
		for i in cells.size():
			var c: Vector2i = cells[i]
			var height := -0.1 if c.x < 0 else -0.05
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(c.x, height, c.y)))
			var color := Color.WHITE
			if not layout.floor_catalog.has(key):
				color = STREET_COLOR if key == "calle" else _zone_color(c)
			mm.set_instance_color(i, color)
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = mat
		_floor_root.add_child(node)
	_wall_shade()


## Material de un estilo de suelo (lo comparten todos sus trozos).
func _floor_material(key: String) -> ShaderMaterial:
	var layout := sim.layout
	if key == LotPlan.GRASS:
		return Meadow.lot_material()
	var mat := ShaderMaterial.new()
	mat.shader = FINISH_SHADER
	mat.set_shader_parameter("brush_tex", PaintLook.BRUSH)
	mat.set_shader_parameter("use_color", true)
	if layout.floor_catalog.has(key):
		# Textura continua en coordenadas del mundo: el suelo es una sola pieza, sin
		# cuadrícula de casillas; cada textura cubre 2 × 2 casillas.
		var def: Dictionary = layout.floor_catalog[key]
		var surface := clampf(0.85 - 0.5 * float(def.get("brillo", 0.4)), 0.35, 0.9)
		_finish_params(mat, "f", key, surface, float(def.get("relieve", 0.0)), 0.5)
		mat.set_shader_parameter("specular", 0.6)
	elif key == "calle":
		# La acera, de losas de piedra.
		mat.set_shader_parameter("albedo_tex", PaintLook.SLABS)
		mat.set_shader_parameter("has_texture", true)
		mat.set_shader_parameter("uv_scale", 0.4)
		mat.set_shader_parameter("roughness", 0.95)
	else:
		mat.set_shader_parameter("roughness", 0.85)
	return mat


## Parámetros de finish.gdshader para un acabado con textura: `surface` es la rugosidad de
## la cara de las piezas; las juntas son siempre mates (JOINT_ROUGHNESS).
func _finish_params(mat: ShaderMaterial, kind: String, id: String, surface: float, relief: float, uv_scale: float) -> void:
	var texture := FinishTextures.floor_texture(id) if kind == "f" else FinishTextures.wall_texture(id)
	mat.set_shader_parameter("albedo_tex", texture)
	mat.set_shader_parameter("has_texture", texture != null)
	mat.set_shader_parameter("uv_scale", uv_scale)
	mat.set_shader_parameter("roughness", surface)
	var relief_tex: ImageTexture = null
	if relief > 0.0:
		relief_tex = FinishTextures.relief_texture(kind, id, surface / JOINT_ROUGHNESS)
	if relief_tex != null:
		mat.set_shader_parameter("relief_tex", relief_tex)
		mat.set_shader_parameter("has_relief", true)
		mat.set_shader_parameter("relief_strength", relief * RELIEF_SCALE)
		mat.set_shader_parameter("roughness", JOINT_ROUGHNESS)


## Sombra suave en el suelo al pie de las paredes (como la oclusión ambiental).
func _wall_shade() -> void:
	var layout := sim.layout
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = FinishTextures.edge_texture()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var depth := 0.7
	if layout.walls.is_empty():
		return
	# Pared del fondo: el lado oscuro del degradado pegado a la pared (z = -0.5).
	var north := _shade_quad(Vector2(layout.size.x, depth), Vector3(layout.size.x / 2.0 - 0.5, 0.004, -0.5 + depth / 2.0), 0.0, mat)
	north.name = "SombraFondo"
	var west := _shade_quad(Vector2(layout.size.y, depth), Vector3(-0.5 + depth / 2.0, 0.004, layout.size.y / 2.0 - 0.5), PI / 2.0, mat)
	west.name = "SombraFachada"


func _shade_quad(size: Vector2, pos: Vector3, yaw: float, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	m.mesh = plane
	m.material_override = mat
	m.position = pos
	m.rotation.y = yaw
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor_root.add_child(m)
	return m


func _zone_color(cell: Vector2i) -> Color:
	for zone in sim.layout.zones:
		if zone["rect"].has_point(cell):
			return zone["color"]
	return Color("dddddd")


# --- Paredes -----------------------------------------------------------------------------
# Cada tramo de pared va en un borde entre casillas (ver EdgeGrid). Las del local (fondo "N" y
# fachada "O") van por fuera del suelo; las demás ("I"), justo en el borde. Todo lo de un
# tramo (ventanas, cuadros, molduras) se coloca con _wpos: `u` a lo largo, `v` en altura y
# `w` hacia la cara que se ve (la de dentro del local, o la que da al comedor).

const NONE := Vector2i(-999, -999)
const INNER_THICKNESS := 0.16
## Altura de una pared bajada (se ve por dónde va sin tapar nada).
const STUB := 0.26
## Altura de una puerta interior.
const DOOR_TOP := 1.32
## Cómo se ven las paredes, como en los Sims: "subidas" (todas enteras), "cortadas" (las que
## tapan la vista se bajan: las de dentro y la del local que queda delante) o "bajadas".
const WALL_MODES := ["subidas", "cortadas", "bajadas"]
static var wall_mode := "cortadas"
## Mientras se elige lo de la fachada, la fachada no se baja aunque quede delante (si no,
## desde la calle no se vería lo que se pone). Lo activa el panel de construir.
static var show_facade := false


func _build_walls() -> void:
	var layout := sim.layout
	if layout.walls.is_empty():
		return
	_lot_corners()
	for key in layout.walls:
		var e: Vector2i = key
		var seg: Dictionary = layout.walls[e]
		if seg["tipo"] == "puerta":
			_door(e, seg)
		else:
			_segment(e, seg)
	_inner_posts()
	# Dintel y marco de la puerta de la fachada (si hay fachada a los lados). En un solar la
	# entrada es una puerta de verdad, de cristal y abierta hacia dentro.
	var rows := layout.door_rows
	if layout.open_plan and rows.size() == 1 and (layout.walls.has(WallPlan.front_edge(rows[0] - 1)) or layout.walls.has(WallPlan.front_edge(rows[0] + 1))):
		_street_door(rows[0])
	elif not rows.is_empty() and (layout.walls.has(WallPlan.front_edge(rows.min() - 1)) or layout.walls.has(WallPlan.front_edge(rows.max() + 1))):
		var first: int = rows.min()
		var span: int = rows.max() - first + 1
		_box(Vector3(THICKNESS, 0.3, span), Vector3(-0.6, H - 0.15, first + span / 2.0 - 0.5), _style_mat(_style_of(WallPlan.front_edge(first - 1))), _side_full["O"])
		for z in [first - 0.5, rows.max() + 0.5]:
			_box(Vector3(THICKNESS + 0.04, H, 0.08), Vector3(-0.6, H / 2.0, z), _frame_mat, _side_full["O"])
	_build_facade()


## Lo que el jugador ha puesto en la fachada (toldo, rótulo, banderola...): ver FacadeView.
func _build_facade() -> void:
	FacadeView.new(self).build()


func _segment(e: Vector2i, seg: Dictionary) -> void:
	var style: String = seg["estilo"]
	var in_kitchen := _group(e) == "N" and _is_kitchen_column(e.x / 2)
	# En la cocina, la pintura de serie se ve como azulejo blanco.
	if in_kitchen and not sim.layout.open_plan and style == "crema":
		style = "azulejo"
	var mat := _style_mat(style)
	var t := _thick(e)
	var opening: String = seg["abertura"]
	# El perímetro sigue impidiendo que los clientes atraviesen la cola de la calle.
	# Los adornos y ventanas instalados a mano siempre tienen prioridad.
	if opening == "" and seg["adorno"] == "":
		match _terrace_edge(e):
			"terraza":
				_railing(e, mat)
				return
			"galeria":
				opening = "ventanal"
	match opening:
		"ventana_pequena":
			_window(e, mat, 0.5, 0.95, 1.35)
		"ventana":
			_window(e, mat, 0.7, 0.7, 1.35)
		"ventanal":
			_window(e, mat, 0.9, 0.1, 1.45)
		WallPlan.HATCH:
			# La ventanilla del pase: un hueco a la altura del mostrador.
			_window(e, mat, 0.8, 0.9, 1.4, false)
		_:
			_wbox(e, 0.0, H / 2.0, 0.0, 1.0, H, t, mat)
	_trim(e, style, opening)
	var decor: String = seg["adorno"]
	if decor != "":
		_decor(e, decor)
	# Bajada: un murete con su remate.
	_wbox(e, 0.0, STUB / 2.0, 0.0, 1.0, STUB, t, mat, true)
	_wbox(e, 0.0, STUB + 0.015, 0.0, 1.0, 0.03, t + 0.02, _trim_mat("remate", Color("fbf8f2")), true)


## En el límite del solar las terrazas abiertas llevan barandilla. Las galerías
## dan al exterior o al comedor, nunca un ventanal hacia un baño o un almacén.
func _terrace_edge(e: Vector2i) -> String:
	var layout := sim.layout
	if WallPlan.is_railing(layout, e):
		return "terraza"
	var gallery := false
	for c in EdgeGrid.edge_cells(e):
		if not layout.inside(c):
			continue
		var room := layout.room_at(c)
		var tipo: String = room.get("tipo", "comedor")
		if not layout.dining_at(c):
			return ""
		if tipo == "galeria":
			gallery = true
	return "galeria" if gallery else ""


func _railing(e: Vector2i, mat: Material) -> void:
	var metal := _trim_mat("hierro_terraza", Color("304b48"))
	var wood := _trim_mat("pasamanos", Color("ad663d"))
	for low in [false, true]:
		var height := STUB if low else 0.63
		_wbox(e, 0, 0.06, 0, 1, 0.12, THICKNESS, mat, low)
		_wbox(e, 0, height, 0, 1, 0.065, 0.14, wood, low)
		for i in 4:
			_wbox(e, -0.375 + i * 0.25, height / 2.0, 0, 0.042, height, 0.042, metal, low)


func _pick_height(e: Vector2i) -> float:
	if side_hidden(_group(e)):
		return STUB
	var seg: Dictionary = sim.layout.walls.get(e, {})
	if seg.get("tipo", "") == "pared" and seg["abertura"] == "" and seg["adorno"] == "" and _terrace_edge(e) == "terraza":
		return 0.66
	return H


## Puerta (interior, trasera o la entrada): pared encima del dintel, las jambas y la hoja del
## modelo elegido (DoorStyles). Las de dentro están cerradas y se abren cuando pasa alguien
## (DoorLeaves); las traseras no las usa nadie y no se abren nunca.
func _door(e: Vector2i, seg: Dictionary) -> void:
	var def := DoorStyles.def_of(sim.layout, e)
	var opened := 0.0 if _group(e) != "I" else 82.0
	_door_model(e, def, _style_mat(seg["estilo"]), opened)


## Puerta de la calle de un solar: la de serie es de cristal, abierta hacia dentro (los
## clientes entran y salen sin que nadie la abra). Con un felpudo en la acera.
func _street_door(row: int) -> void:
	var e := WallPlan.front_edge(row)
	var layout := sim.layout
	var beside := WallPlan.front_edge(row - 1) if layout.walls.has(WallPlan.front_edge(row - 1)) else WallPlan.front_edge(row + 1)
	_door_model(e, DoorStyles.def_of(layout, e), _style_mat(_style_of(beside)), 68.0, false)
	_wbox(e, 0.0, 0.012, -_thick(e) / 2.0 - 0.3, 0.7, 0.02, 0.4, _trim_mat("felpudo", Color("8d6e4f")))


## `opened`: grados que abre la puerta. Con `moves` a falso se queda siempre así de abierta.
func _door_model(e: Vector2i, def: Dictionary, mat: Material, opened: float, moves := true) -> void:
	var t := _thick(e)
	var form: String = def.get("forma", "paso")
	var c1 := Color(def.get("color", "8a5a35"))
	var c2 := Color(def.get("color2", def.get("color", "6d4428")))
	var main := _trim_mat("puerta_" + c1.to_html(false), c1)
	var second := _trim_mat("puerta_" + c2.to_html(false), c2)
	var gold := _trim_mat("pomo", Color("d9b45a"))
	# Pared encima del dintel, los dos lados del hueco y el remate de arriba.
	_wbox(e, 0.0, (DOOR_TOP + H) / 2.0, 0.0, 1.0, H - DOOR_TOP, t, mat)
	for sign in [-1.0, 1.0]:
		_wbox(e, sign * 0.45, DOOR_TOP / 2.0, 0.0, 0.1, DOOR_TOP, t, mat)
	_wbox(e, 0.0, H + 0.03, 0.0, 1.0, 0.06, t + 0.08, _trim_mat("remate", Color("fbf8f2")))
	var arched := form in ["arco", "rustica"]
	if arched:
		_arch(e, mat, t)
	else:
		var frame := second if form in ["hoja", "rustica", "metal"] else main
		for sign in [-1.0, 1.0]:
			_wbox(e, sign * 0.39, DOOR_TOP / 2.0, 0.0, 0.05, DOOR_TOP, t + 0.04, frame)
		_wbox(e, 0.0, DOOR_TOP, 0.0, 0.86, 0.06, t + 0.04, frame)
	# Bajada: las jambas a media altura, y la hoja cortada igual (si es un paso, nada en medio).
	for sign in [-1.0, 1.0]:
		_wbox(e, sign * 0.43, DoorLeaves.LOW / 2.0, 0.0, 0.14, DoorLeaves.LOW, t + 0.04, main if form != "cristal" else second, true)
	var hi := DOOR_TOP - 0.03
	match form:
		"hoja":
			_leaf(e, -0.36, 1.0, opened, [
				[0.36, hi / 2.0, 0.72, hi, 0.05, main],
				[0.36, hi * 0.72, 0.5, hi * 0.34, 0.065, second],
				[0.36, hi * 0.27, 0.5, hi * 0.34, 0.065, second],
				[0.62, 0.55, 0.06, 0.06, 0.12, gold]], moves)
		"cristal":
			_leaf(e, -0.36, 1.0, opened, _glass_leaf(0.72, hi, main), moves)
		"doble":
			_leaf(e, -0.36, 1.0, opened, _glass_leaf(0.36, hi, main), moves)
			_leaf(e, 0.36, -1.0, opened, _glass_leaf(0.36, hi, main), moves)
		"vaiven":
			for side in [[-0.36, 1.0], [0.36, -1.0]]:
				var parts := [[0.18, 0.75, 0.35, 0.62, 0.04, main]]
				for k in 4:
					parts.append([0.18, 0.5 + k * 0.16, 0.33, 0.05, 0.055, second])
				_leaf(e, side[0], side[1], opened, parts, moves)
		"rustica":
			var planks := []
			for k in 4:
				planks.append([0.09 + k * 0.18, (hi - 0.08) / 2.0, 0.17, hi - 0.08, 0.06, main])
			for v in [0.3, hi - 0.4]:
				planks.append([0.36, v, 0.72, 0.05, 0.075, second])
			planks.append([0.62, 0.55, 0.05, 0.12, 0.12, second])
			_leaf(e, -0.36, 1.0, opened, planks, moves)
		"metal":
			_leaf(e, -0.36, 1.0, opened, [
				[0.36, hi / 2.0, 0.72, hi, 0.05, main],
				[0.36, hi * 0.72, 0.26, 0.26, 0.06, second],
				[0.36, hi * 0.72, 0.18, 0.18, 0.07, _glass_mat],
				[0.36, 0.12, 0.72, 0.2, 0.06, second],
				[0.64, 0.62, 0.04, 0.3, 0.1, second]], moves)
		"corredera":
			# La hoja corre sobre la pared de al lado por la cara de dentro, con su guía.
			_wbox(e, 0.3, DOOR_TOP + 0.04, t / 2.0 + 0.04, 1.6, 0.05, 0.05, main)
			_leaves.add(e, _leaf_nodes(e, _glass_leaf(0.76, hi, main)), _wpos(e, -0.38, 0.0, t / 2.0 + 0.06), _along(e), _inward(e),
					0.72 if opened > 0.0 else 0.0, true, moves)
		"cortina":
			_wbox(e, 0.0, DOOR_TOP - 0.02, 0.0, 0.8, 0.04, t + 0.02, second)
			for k in 9:
				var strip := _wbox(e, -0.36 + k * 0.09, DOOR_TOP / 2.0, 0.0, 0.07, DOOR_TOP - 0.08, 0.015, main if k % 2 == 0 else second)
				strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_wbox(e, -0.36 + k * 0.09, DoorLeaves.LOW / 2.0, 0.0, 0.07, DoorLeaves.LOW - 0.04, 0.015, main if k % 2 == 0 else second, true)


## Las piezas de una hoja de cristal con perfil (en coordenadas de la hoja: desde la bisagra).
func _glass_leaf(width: float, height: float, profile: Material) -> Array:
	return [
		[width / 2.0, height / 2.0, width - 0.08, height - 0.16, 0.02, _glass_mat],
		[0.02, height / 2.0, 0.05, height, 0.05, profile],
		[width - 0.02, height / 2.0, 0.05, height, 0.05, profile],
		[width / 2.0, height - 0.03, width, 0.06, 0.05, profile],
		[width / 2.0, 0.07, width, 0.12, 0.05, profile],
		[width - 0.12, 0.62, 0.03, 0.4, 0.07, _trim_mat("tirador", Color("c9ccd1"))],
	]


## Una hoja de puerta con la bisagra en `hinge_u`, que sale hacia `side` = +1 o −1 a lo largo de
## la pared y abre `degrees` hacia dentro. `parts`: [desde la bisagra, altura, ancho, alto,
## grosor, material].
func _leaf(e: Vector2i, hinge_u: float, side: float, degrees: float, parts: Array, moves: bool) -> void:
	_leaves.add(e, _leaf_nodes(e, parts), _wpos(e, hinge_u, 0.0, _thick(e) / 2.0 - 0.03), _along(e) * side, _inward(e), degrees, false, moves)


## Las piezas de una hoja, entera y cortada a media altura (para las paredes bajadas).
func _leaf_nodes(e: Vector2i, parts: Array) -> Array[Node3D]:
	var whole := Node3D.new()
	_full_node(e).add_child(whole)
	var low := Node3D.new()
	_side_stub[_group(e)].add_child(low)
	for part in parts:
		var bottom: float = part[1] - part[3] / 2.0
		var pieces := [_box(Vector3(part[2], part[3], part[4]), Vector3(part[0], part[1], 0.0), part[5], whole)]
		if bottom < DoorLeaves.LOW - 0.02:
			var top := minf(part[1] + part[3] / 2.0, DoorLeaves.LOW)
			pieces.append(_box(Vector3(part[2], top - bottom, part[4]), Vector3(part[0], (top + bottom) / 2.0, 0.0), part[5], low))
		if part[5] == _glass_mat:
			for piece: MeshInstance3D in pieces:
				piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return [whole, low]


## Remate en arco: rellena de pared las esquinas de arriba del hueco, en escalones finos.
func _arch(e: Vector2i, mat: Material, t: float) -> void:
	var r := 0.4
	var spring := DOOR_TOP - r
	var steps := 10
	for k in steps:
		var u := -r + (k + 0.5) * (2.0 * r / steps)
		var y := spring + sqrt(maxf(r * r - u * u, 0.0))
		if DOOR_TOP - y > 0.005:
			_wbox(e, u, (y + DOOR_TOP) / 2.0, 0.0, 2.0 * r / steps + 0.002, DOOR_TOP - y, t, mat)


## Esquinas del edificio: un poste donde se juntan dos paredes de fuera (las del contorno van
## por fuera del suelo y no llegan a tocarse).
func _lot_corners() -> void:
	var layout := sim.layout
	var w := layout.size.x
	var h := layout.size.y
	var corners := [
		[WallPlan.back_edge(0), WallPlan.front_edge(0), Vector3(-0.6, 0, -0.6), "N"],
		[WallPlan.back_edge(w - 1), Vector2i(2 * w - 1, 0), Vector3(w - 0.4, 0, -0.6), "N"],
		[Vector2i(0, 2 * h - 1), WallPlan.front_edge(h - 1), Vector3(-0.6, 0, h - 0.4), "S"],
		[Vector2i(2 * (w - 1), 2 * h - 1), Vector2i(2 * w - 1, 2 * (h - 1)), Vector3(w - 0.4, 0, h - 0.4), "S"],
	]
	for c in corners:
		if not (layout.walls.has(c[0]) or layout.walls.has(c[1])):
			continue
		var key: Vector2i = c[0] if layout.walls.has(c[0]) else c[1]
		# Si se unen una valla y un muro, el pilar remata el lado alto.
		if WallPlan.is_railing(layout, key) and layout.walls.has(c[1]) and not WallPlan.is_railing(layout, c[1]):
			key = c[1]
		var mat := _style_mat(_style_of(key))
		var at: Vector3 = c[2]
		var height := 0.66 if WallPlan.is_railing(layout, key) else H
		_box(Vector3(THICKNESS, height, THICKNESS), at + Vector3(0, height / 2.0, 0), mat, _side_full[c[3]])
		_box(Vector3(THICKNESS, STUB, THICKNESS), at + Vector3(0, STUB / 2.0, 0), mat, _side_stub[c[3]])


## Postes en los vértices donde acaban o se cruzan paredes interiores (tapan la junta).
func _inner_posts() -> void:
	var layout := sim.layout
	var posts := {}
	var tall := {}
	for key in layout.walls:
		var e: Vector2i = key
		if _group(e) != "I":
			continue
		var step := Vector2i(1, 0) if EdgeGrid.runs_along_x(e) else Vector2i(0, 1)
		for v in [e - step, e + step]:
			if not layout.walls[e].get("barandilla", false):
				tall[v] = true
			if not posts.has(v) or not layout.walls[e].get("barandilla", false):
				posts[v] = layout.walls[e]["estilo"]
	for v in posts:
		var pos := Vector3(v.x / 2.0, 0.0, v.y / 2.0)
		var mat := _style_mat(posts[v])
		var height := H + 0.06 if tall.has(v) else 0.68
		_box(Vector3(INNER_THICKNESS + 0.02, height, INNER_THICKNESS + 0.02), pos + Vector3(0, height / 2.0, 0), mat, _side_full["I"])
		_box(Vector3(INNER_THICKNESS + 0.02, STUB + 0.03, INNER_THICKNESS + 0.02), pos + Vector3(0, (STUB + 0.03) / 2.0, 0), mat, _side_stub["I"])


## El zócalo forma parte de la pintura. Solo sobresalen el rodapié y la moldura.
func _trim(e: Vector2i, style: String, opening: String) -> void:
	var t := _thick(e)
	var faces := [1.0, -1.0] if _group(e) == "I" else [1.0]
	var def: Dictionary = sim.layout.wall_catalog.get("estilos", {}).get(style, {})
	_wbox(e, 0.0, H + 0.03, 0.0, 1.0, 0.06, t + 0.08, _trim_mat("remate", Color("fbf8f2")))
	for sign in faces:
		var face: float = sign * t / 2.0
		_wbox(e, 0.0, 0.06, face + sign * 0.015, 1.0, 0.12, 0.03, _trim_mat("rodapie", Color("8a5a35")))
		if def.has("zocalo") and opening != "ventanal":
			_wbox(e, 0.0, 0.67, face + sign * 0.02, 1.0, 0.04, 0.04, _trim_mat("moldura", Color("fbf8f2")))


func _is_kitchen_column(x: int) -> bool:
	return sim.layout.zone_name_at(Vector2i(x, 0)) == "Cocina"


## La balda acompaña a cada encimera baja apoyada en una pared libre, también en tabiques
## interiores. Se quita al separar o girar el mueble, colgar una campana o abrir una ventana.
func _sync_kitchen_shelves() -> void:
	var layout := sim.layout
	var overhead := {}
	var needed := {}
	for item in layout.furniture:
		if layout.catalog.get(item["tipo"], {}).get("techo", false):
			overhead[item["celda"]] = true
	for item in layout.furniture:
		var cell: Vector2i = item["celda"]
		if overhead.has(cell) or item["tipo"] not in ["fogon", "fogon_4", "horno", "plancha", "mesa_acero", "freidora", "nevera_bajo"]:
			continue
		var front := RestaurantLayout.rotate_cell(Vector2i.DOWN, item["rot"])
		var edge := EdgeGrid.edge_between(cell, cell - front)
		var seg: Dictionary = layout.walls.get(edge, {})
		if seg.get("tipo", "") != "pared" or seg["abertura"] != "" or seg["adorno"] != "" or _terrace_edge(edge) == "terraza":
			continue
		var key := Vector3i(cell.x, cell.y, item["rot"])
		needed[key] = true
		if not _shelves.has(key):
			_shelves[key] = _kitchen_shelf(edge, Vector3(front.x, 0, front.y))
	for key in _shelves.keys():
		if not needed.has(key):
			_shelves[key].queue_free()
			_shelves.erase(key)


func _kitchen_shelf(e: Vector2i, front: Vector3) -> Node3D:
	var shelf := Node3D.new()
	shelf.position = _origin(e) + front * _thick(e) / 2.0
	shelf.rotation.y = atan2(front.x, front.z)
	_full_node(e).add_child(shelf)
	Shapes.pad(shelf, Vector3(0.86, 0.03, 0.2), 0.025, 0.008, Vector3(0, 1.36, 0.1), KitchenModels.STEEL, false)
	KitchenModels._spice_row(shelf, Vector3(-0.15, 1.375, 0.1), 4, false)
	KitchenModels._condiments(shelf, Vector3(0.17, 1.375, 0.1), false)
	var pan := Node3D.new()
	pan.position = Vector3(0.08, 1.065, 0.08)
	pan.rotation.x = -PI / 2.0
	shelf.add_child(pan)
	DishModels._pan(pan, 0.09, true)
	FurnitureModels._cyl(pan, 0.065, 0.065, 0.006, Vector3(0, -0.002, 0), Color("b76e48"), false)
	MeshMerge.merge(shelf, "balda_cocina")
	return shelf


func _trim_mat(key: String, color: Color) -> StandardMaterial3D:
	if not _wall_mats.has("trim_" + key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.75
		PaintLook.paint(mat)
		_wall_mats["trim_" + key] = mat
	return _wall_mats["trim_" + key]


## Pared con un hueco de `width` entre las alturas `bottom` y `top`, con cristal (o sin él,
## en la ventanilla del pase) y marco.
func _window(e: Vector2i, mat: Material, width: float, bottom: float, top: float, glazed := true) -> void:
	var t := _thick(e)
	_wbox(e, 0.0, bottom / 2.0, 0.0, 1.0, bottom, t, mat)
	_wbox(e, 0.0, (top + H) / 2.0, 0.0, 1.0, H - top, t, mat)
	var side_w := (1.0 - width) / 2.0
	if side_w > 0.001:
		for sign in [-1.0, 1.0]:
			_wbox(e, sign * (width + side_w) / 2.0, (bottom + top) / 2.0, 0.0, side_w, top - bottom, t, mat)
	if glazed:
		var glass := _wbox(e, 0.0, (bottom + top) / 2.0, 0.0, width, top - bottom, 0.03, _glass_mat)
		glass.name = "Cristal"
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Marco blanco por el lado de dentro.
	var inner := t / 2.0 + 0.01
	_wbox(e, 0.0, bottom, inner, width + 0.06, 0.05, 0.05, _frame_mat)
	_wbox(e, 0.0, top, inner, width + 0.06, 0.05, 0.05, _frame_mat)
	for sign in [-1.0, 1.0]:
		_wbox(e, sign * (width / 2.0 + 0.015), (bottom + top) / 2.0, inner, 0.05, top - bottom, 0.05, _frame_mat)
	if width > 0.6 and glazed:
		_wbox(e, 0.0, (bottom + top) / 2.0, inner, 0.03, top - bottom, 0.03, _frame_mat)


func _decor(e: Vector2i, id: String) -> void:
	var face := _thick(e) / 2.0 + 0.02  # sobre la cara que se ve
	match id:
		"cuadro_paisaje", "cuadro_abstracto":
			_wbox(e, 0.0, 1.0, face - 0.01, 0.66, 0.5, 0.04, Color("5e3a1c"))
			_art(e, id, 0.0, 1.0, face + 0.015, 0.56, 0.42)
		"fotos":
			_art(e, id, 0.0, 1.0, face, 0.92, 0.69)
		"espejo":
			_wbox(e, 0.0, 0.95, face - 0.01, 0.58, 0.88, 0.04, Color("c9a15a"))
			_art(e, id, 0.0, 0.95, face + 0.015, 0.5, 0.8)
		"reloj":
			_art(e, id, 0.0, 1.15, face, 0.5, 0.375)
		"aplique":
			_wbox(e, 0.0, 1.05, face, 0.12, 0.2, 0.06, Color("37474f"))
			var shade := _wbox(e, 0.0, 1.22, face + 0.07, 0.2, 0.22, 0.12, Color(WARM))
			_glow(shade, WARM)
			_wall_light(e, 1.15, face + 0.4, WARM, 0.9, 2.8)
		"estante_plantas":
			_wbox(e, 0.0, 1.1, face + 0.12, 0.9, 0.04, 0.24, Color("a8764a"))
			for k in 3:
				var u := -0.3 + k * 0.3
				var pot := Color("f3efe7") if k != 1 else Color("c46a3c")
				_wbox(e, u, 1.2, face + 0.12, 0.14, 0.16, 0.14, pot)
				for leaf in 3:
					var p := _wpos(e, u + (leaf - 1) * 0.06, 1.34 + (leaf % 2) * 0.05, face + 0.12)
					_ball(p, 0.08, Color("5d9e4f") if (k + leaf) % 2 == 0 else Color("8cc063"), e)
		"planta_colgante":
			_wbox(e, 0.0, 1.45, face + 0.12, 0.26, 0.16, 0.2, Color("f3efe7"))
			for k in 9:
				var u := -0.36 + k * 0.09
				var drop := 0.35 + float((k * 7) % 5) * 0.12
				for j in int(drop / 0.12):
					var p := _wpos(e, u + sin(j * 1.3 + k) * 0.03, 1.48 - j * 0.12, face + 0.08 + (k % 2) * 0.04)
					_ball(p, 0.05, Color("4f8f3f") if (j + k) % 3 == 0 else Color("6aa84f"), e)
		"neon":
			_wbox(e, 0.0, 1.05, face - 0.01, 0.9, 0.34, 0.03, Color("2b2f3a"))
			var label := Label3D.new()
			label.text = "ABIERTO"
			label.font_size = 64
			label.pixel_size = 0.0045
			label.modulate = Color("ff6fb5")
			label.shaded = false
			label.outline_size = 0
			label.position = _wpos(e, 0.0, 1.05, face + 0.03)
			label.rotation.y = _yaw(e)
			_full_node(e).add_child(label)
			_wall_light(e, 1.05, face + 0.5, Color("ff6fb5"), 0.5, 2.4)


func _ball(pos: Vector3, radius: float, color: Color, e: Vector2i) -> void:
	var m := MeshInstance3D.new()
	var key := "bola%.3f" % radius
	if not _box_meshes.has(key):
		var mesh := SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0
		mesh.radial_segments = 10
		mesh.rings = 5
		_box_meshes[key] = mesh
	m.mesh = _box_meshes[key]
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.material_override = _trim_mat("hoja_" + color.to_html(), color)
	m.position = pos
	_full_node(e).add_child(m)


func _art(e: Vector2i, id: String, u: float, v: float, w: float, width: float, height: float) -> void:
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(width, height)
	quad.mesh = mesh
	if not _wall_mats.has("arte_" + id):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = FinishTextures.art_texture(id)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.roughness = 0.2 if id == "espejo" else 0.6
		_wall_mats["arte_" + id] = mat
	quad.material_override = _wall_mats["arte_" + id]
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.position = _wpos(e, u, v, w)
	quad.rotation.y = _yaw(e)
	_full_node(e).add_child(quad)


func _wall_light(e: Vector2i, v: float, w: float, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = reach
	light.light_energy = energy
	light.position = _wpos(e, 0.0, v, w)
	light.set_meta("base", energy)
	light.add_to_group("luz_ambiente")
	_full_node(e).add_child(light)


## "N" (pared del fondo), "O" (fachada), "E" (lado derecho), "S" (lado de abajo) o "I"
## (pared interior). Las de fuera se bajan cuando quedan entre la cámara y el local.
func _group(e: Vector2i) -> String:
	if e.y == -1:
		return "N"
	if e.x == -1:
		return "O"
	if e.x == 2 * sim.layout.size.x - 1:
		return "E"
	if e.y == 2 * sim.layout.size.y - 1:
		return "S"
	return "I"


func _thick(e: Vector2i) -> float:
	return INNER_THICKNESS if _group(e) == "I" else THICKNESS


## Centro del tramo a ras de suelo. Las paredes del local van por fuera del suelo.
func _origin(e: Vector2i) -> Vector3:
	var at := Vector3(e.x / 2.0, 0.0, e.y / 2.0)
	if _group(e) == "I":
		return at
	return at - _inward(e) * (THICKNESS / 2.0)


func _along(e: Vector2i) -> Vector3:
	return Vector3(1, 0, 0) if EdgeGrid.runs_along_x(e) else Vector3(0, 0, 1)


## Hacia dónde mira la cara que se decora: hacia dentro del local o, en una pared interior,
## hacia el lado que no es de una habitación (el comedor); si no, hacia la cámara de serie.
func _inward(e: Vector2i) -> Vector3:
	match _group(e):
		"N":
			return Vector3(0, 0, 1)
		"O":
			return Vector3(1, 0, 0)
		"E":
			return Vector3(-1, 0, 0)
		"S":
			return Vector3(0, 0, -1)
	var normal := Vector3(0, 0, 1) if EdgeGrid.runs_along_x(e) else Vector3(1, 0, 0)
	var cells := EdgeGrid.edge_cells(e)
	if sim.layout.room_at(cells[0]).is_empty() and not sim.layout.room_at(cells[1]).is_empty():
		return -normal
	return normal


func _yaw(e: Vector2i) -> float:
	var n := _inward(e)
	return atan2(n.x, n.z)


func _full_node(e: Vector2i) -> Node3D:
	return _side_full[_group(e)]


## Posición en el mundo de un punto de un tramo de pared: `u` a lo largo, `v` en altura y
## `w` hacia la cara que se ve (0 = centro del muro).
func _wpos(e: Vector2i, u: float, v: float, w: float) -> Vector3:
	return _origin(e) + _along(e) * u + Vector3(0, v, 0) + _inward(e) * w


func _wbox(e: Vector2i, u: float, v: float, w: float, size_u: float, size_v: float, size_w: float, material: Variant, stub := false) -> MeshInstance3D:
	var size := Vector3(size_u, size_v, size_w) if EdgeGrid.runs_along_x(e) else Vector3(size_w, size_v, size_u)
	var parent: Node3D = _side_stub[_group(e)] if stub else _side_full[_group(e)]
	return _box(size, _wpos(e, u, v, w), material, parent)


## Cajas compartidas por medidas: las paredes repiten muchísimo las mismas piezas (tramos,
## marcos, remates), y cada malla distinta es memoria y un envío más a la tarjeta gráfica.
static var _box_meshes := {}


static func box_mesh(size: Vector3) -> BoxMesh:
	var key := "%.3f,%.3f,%.3f" % [size.x, size.y, size.z]
	if not _box_meshes.has(key):
		var mesh := BoxMesh.new()
		mesh.size = size
		_box_meshes[key] = mesh
	return _box_meshes[key]


func _box(size: Vector3, pos: Vector3, material: Variant, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = box_mesh(size)
	if material is Material:
		m.material_override = material
	else:
		m.material_override = _trim_mat("color_" + (material as Color).to_html(), material)
	m.position = pos
	(parent if parent != null else _wall_root).add_child(m)
	return m


func _glow(m: MeshInstance3D, color: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.3
	m.material_override = mat
	m.set_meta("base", 1.8)
	m.set_meta("dia", 0.3)
	m.add_to_group("brillo")


## El estilo de un tramo de pared (para la esquina y el dintel, que van a juego), o el de serie.
func _style_of(key: Vector2i) -> String:
	return sim.layout.walls.get(key, {}).get("estilo", RestaurantLayout.DEFAULT_WALL)


func _style_mat(id: String) -> Material:
	if _wall_mats.has(id):
		return _wall_mats[id]
	var def: Dictionary = sim.layout.wall_catalog.get("estilos", {}).get(id, {})
	var mat := ShaderMaterial.new()
	mat.shader = FINISH_SHADER
	mat.set_shader_parameter("brush_tex", PaintLook.BRUSH)
	if def.has("zocalo"):
		# La altura del panel tiene que coincidir con la de la moldura, incluso en los
		# trozos de pared que rodean una ventana o se ven al bajar los muros.
		mat.set_shader_parameter("albedo_tex", FinishTextures.wall_sample(def))
		mat.set_shader_parameter("has_texture", true)
		mat.set_shader_parameter("uv_scale", 1.0 / H)
	elif FinishTextures.wall_texture(id) != null:
		_finish_params(mat, "w", id, float(def.get("rugosidad", 0.85)), float(def.get("relieve", 0.0)), 1.0)
	else:
		mat.set_shader_parameter("albedo", Color(def.get("color", "f3e6d3")))
		mat.set_shader_parameter("roughness", 0.85)
	_wall_mats[id] = mat
	return mat


# --- Día y noche, paredes subidas o bajadas, selección de tramos -------------------------

## 0 = de día, 1 = de noche: de día los cristales reflejan el cielo; de noche se oscurecen
## y cogen un poco del calor de dentro (el local encendido visto desde la calle).
func set_night(value: float) -> void:
	night = value
	if _glass_mat == null:
		return
	_glass_mat.albedo_color = Color(0.78, 0.88, 0.95, 0.3).lerp(Color(0.12, 0.12, 0.2, 0.5), night)
	# La emisión va siempre encendida (a cero de día): encenderla y apagarla obliga a
	# rehacer el sombreador y daba un tirón al anochecer.
	_glass_mat.emission = Color(1.0, 0.72, 0.4) * 0.22 * night


## Cambia cómo se ven las paredes (subidas, cortadas o bajadas) y devuelve el modo nuevo.
static func next_wall_mode() -> String:
	wall_mode = WALL_MODES[(WALL_MODES.find(wall_mode) + 1) % WALL_MODES.size()]
	return wall_mode


## Según la cámara y el modo, cada grupo de paredes se ve entero o bajado: como en los Sims,
## con las paredes cortadas se baja la del local que queda delante y las de dentro.
func _process(delta: float) -> void:
	_leaves.update(delta)
	var camera := get_viewport().get_camera_3d()
	if camera == null or _side_full.is_empty():
		return
	# El plano dibuja sus propios límites y rótulos en horizontal.
	_room_root.visible = not (camera is IsoCamera and camera.plan_view)
	var back := camera.global_transform.basis.z
	var hide := {
		"N": wall_mode == "bajadas" or (wall_mode == "cortadas" and _facing("N", -back.z)),
		"O": wall_mode == "bajadas" or (wall_mode == "cortadas" and _facing("O", -back.x) and not show_facade),
		"E": wall_mode == "bajadas" or (wall_mode == "cortadas" and _facing("E", back.x)),
		"S": wall_mode == "bajadas" or (wall_mode == "cortadas" and _facing("S", back.z)),
		"I": wall_mode != "subidas",
	}
	for side in hide:
		if (_hidden_sides.has(side) and _hidden_sides[side] == hide[side]) or not is_instance_valid(_side_full[side]):
			continue
		_hidden_sides[side] = hide[side]
		_side_full[side].visible = not hide[side]
		_side_stub[side].visible = hide[side]


## Con las paredes cortadas, ¿queda ese lado delante de la cámara? Con dos umbrales: al girar
## despacio cerca del límite, la pared no se pone a subir y bajar sin parar.
const CUT_HIDE := 0.25
const CUT_SHOW := 0.12

func _facing(side: String, toward: float) -> bool:
	var was: bool = _hidden_sides.get(side, false) and wall_mode == "cortadas"
	return toward > (CUT_SHOW if was else CUT_HIDE)


## ¿Está bajada la pared de ese grupo? ("N", "O" o "I")
func side_hidden(side: String) -> bool:
	return _hidden_sides.get(side, false)


## En planta el rayo es paralelo al muro. En 3D el centro del muro exterior
## queda fuera de la solera, así que también se admite tocar su base visible.
func _pick_base(camera: IsoCamera, screen_pos: Vector2, extra: Array[Vector2i]) -> Vector2i:
	var ground := camera.screen_to_ground(screen_pos)
	var at := Vector2(ground.x, ground.z)
	var edge := EdgeGrid.nearest_edge(at)
	if not sim.layout.walls.has(edge) and not extra.has(edge):
		return NONE
	var delta := (EdgeGrid.world_center(edge) - at).abs()
	var tolerance := 0.23 if camera.plan_view else _thick(edge) * 0.5 + 0.03
	return edge if (delta.y if EdgeGrid.runs_along_x(edge) else delta.x) <= tolerance else NONE


## Tramo de pared (su borde) bajo un punto de la pantalla, o NONE.
func pick_wall(camera: Camera3D, screen_pos: Vector2, extra: Array[Vector2i] = []) -> Vector2i:
	if camera is IsoCamera and camera.plan_view:
		return _pick_base(camera, screen_pos, extra)
	var origin := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	var best_t := INF
	var best := NONE
	for key in sim.layout.walls.keys() + extra:
		var e: Vector2i = key
		var n := _inward(e)
		var denom := dir.dot(n)
		if absf(denom) < 0.0001:
			continue
		var o := _origin(e)
		var t := (o - origin).dot(n) / denom
		if t <= 0.0 or t >= best_t:
			continue
		var p := origin + dir * t
		var top := _pick_height(e)
		if absf((p - o).dot(_along(e))) <= 0.5 and p.y >= 0.0 and p.y <= top + 0.05:
			best_t = t
			best = e
	if best == NONE and camera is IsoCamera:
		return _pick_base(camera, screen_pos, extra)
	return best


## Marca un tramo de pared (para enseñar sobre cuál se está actuando).
func highlight_wall(key: Vector2i) -> void:
	if key == NONE:
		_highlight.visible = false
		return
	var top := _pick_height(key)
	var t := _thick(key) + 0.06
	(_highlight.mesh as BoxMesh).size = Vector3(1.0, top, t) if EdgeGrid.runs_along_x(key) else Vector3(t, top, 1.0)
	_highlight.position = _wpos(key, 0.0, top / 2.0, 0.0)
	_highlight.visible = true


# --- Habitaciones ------------------------------------------------------------------------

## Las guías y rótulos pertenecen al plano. Durante el servicio solo quedan avisos.
func show_plan(on: bool) -> void:
	if on != _show_plan:
		_show_plan = on
		_build_rooms()


## El plano y la vista 3D usan los mismos recortes. Se agrupan las casillas
## contiguas para no dibujar una malla independiente por cada metro de sala.
static func room_parts(layout: RestaurantLayout, room: Dictionary) -> Array[Rect2i]:
	var rect: Rect2i = room.rect
	var parts: Array[Rect2i] = []
	if not layout.room_has_insets(room):
		parts.append(rect)
		return parts
	var previous := {}
	for y in range(rect.position.y, rect.end.y):
		var row := {}
		var x := rect.position.x
		while x < rect.end.x:
			if not layout.room_contains(room, Vector2i(x, y)):
				x += 1
				continue
			var start := x
			while x < rect.end.x and layout.room_contains(room, Vector2i(x, y)):
				x += 1
			var span := Vector2i(start, x)
			if previous.has(span):
				var i: int = previous[span]
				parts[i].size.y += 1
				row[span] = i
			else:
				row[span] = parts.size()
				parts.append(Rect2i(start, y, x - start, 1))
		previous = row
	return parts


## Los cuartos interiores ya dibujan su propio borde. Solo se marca el
## perímetro exterior que le sigue perteneciendo a la sala original.
static func room_outline(parts: Array[Rect2i], rect: Rect2i) -> Array[Rect2i]:
	var lines: Array[Rect2i] = []
	for part in parts:
		var horizontal := Vector2i(part.size.x, 0)
		var vertical := Vector2i(0, part.size.y)
		if part.position.y == rect.position.y:
			lines.append(Rect2i(part.position, horizontal))
		if part.end.y == rect.end.y:
			lines.append(Rect2i(part.position + vertical, horizontal))
		if part.position.x == rect.position.x:
			lines.append(Rect2i(part.position, vertical))
		if part.end.x == rect.end.x:
			lines.append(Rect2i(part.position + horizontal, vertical))
	return lines


## Cada habitación: suelo teñido con su color, cinta en el borde y un rótulo en el suelo
## (en rojo si le falta equipo para funcionar).
func _build_rooms() -> void:
	if _room_root == null:
		return
	for child in _room_root.get_children():
		child.queue_free()
	var layout := sim.layout
	for room in layout.rooms:
		var def: Dictionary = layout.room_types.get(room["tipo"], {})
		if not _show_plan and layout.room_ready(room) and (room["tipo"] != "aseos" or sim.wc_dirt.get(room["id"], 0) < RestaurantSim.WC_CLEAN_AT):
			continue
		var color := Color(def.get("color", "cccccc"))
		var rect: Rect2i = room["rect"]
		var parts := room_parts(layout, room)
		if parts.is_empty():
			continue
		var tint_mat := _flat(Color(color, 0.10))
		var center := Vector2.ZERO
		var space := 0
		var area := 0
		for part in parts:
			area += part.get_area()
			var point := Rect2(part).get_center() - Vector2(0.5, 0.5)
			var tint := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(part.size)
			tint.mesh = plane
			tint.material_override = tint_mat
			tint.position = Vector3(point.x, 0.008, point.y)
			tint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_room_root.add_child(tint)
			# La etiqueta girada a 45° necesita una zona cuadrada libre.
			var side := mini(part.size.x, part.size.y)
			if side > space:
				space = side
				center = point
		var tape := _flat(Color(color.darkened(0.15), 0.9))
		for edge in room_outline(parts, rect):
			var point := Rect2(edge).get_center() - Vector2(0.5, 0.5)
			var strip := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(maxf(0.07, edge.size.x), 0.012, maxf(0.07, edge.size.y))
			strip.mesh = box
			strip.material_override = tape
			strip.position = Vector3(point.x, 0.01, point.y)
			strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_room_root.add_child(strip)
		var label := Label3D.new()
		var missing := layout.room_missing(room)
		var text: String = def.get("nombre", "").to_upper()
		if room.get("libre", false) and room["tipo"] == RoomUsage.DEFAULT and area == rect.get_area():
			# Habitación libre sin equipo: aún no es nada (sus muebles lo decidirán).
			text = "SALA"
		if room["tipo"] == "aseos":
			var public := Bathrooms.public_of(layout, room)
			if public != Bathrooms.EVERYONE:
				text = public.to_upper()
			elif Bathrooms.capacity(layout, room) > 1:
				text = "BAÑOS MIXTOS"
		if _show_plan:
			text += " · %d m²" % area
		var warn := not missing.is_empty()
		if warn:
			text += "\nfalta: " + ", ".join(missing).to_lower()
		elif room["tipo"] == "aseos":
			var dirt: int = sim.wc_dirt.get(room["id"], 0)
			var stalls := layout.stall_cells(room).size()
			text += "\n%d puesto%s" % [stalls, "" if stalls == 1 else "s"]
			if dirt >= RestaurantSim.WC_MAX_DIRT:
				text += " · fuera de servicio"
				warn = true
			elif dirt >= RestaurantSim.WC_CLEAN_AT:
				text += " · sucios"
				warn = true
		label.text = text
		label.font_size = 40
		label.pixel_size = 0.013 if _show_plan else 0.006
		label.modulate = color.darkened(0.55) if not warn else Color("b23b3b")
		label.outline_size = 5 if _show_plan else 0
		label.outline_modulate = Color("fff9ea")
		label.shaded = false
		label.rotation = Vector3(-PI / 2.0, PI / 4.0, 0)
		# En el centro y encogido lo que haga falta: girado 45°, el texto ocupa en cada eje la
		# suma de su ancho y su alto entre √2, y no debe salirse de las paredes.
		var room_for := space - 0.3
		var lines := text.split("\n")
		var wide := 0.0
		for line in lines:
			wide = maxf(wide, UiStyle.font(800).get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x)
		var takes := (wide + lines.size() * 48.0) * label.pixel_size / sqrt(2.0)
		label.font = UiStyle.font(800)
		label.pixel_size *= minf(1.0, room_for / takes)
		label.position = Vector3(center.x, 0.03, center.y)
		_room_root.add_child(label)


func _flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat
