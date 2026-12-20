class_name FxLibrary
extends RefCounted
## Fabrica los efectos visuales (partículas) a partir de las recetas de data/efectos.json.
## Siempre CPUParticles3D con pocas partículas: en el navegador del móvil (GL Compatibility)
## son más fiables que las de la tarjeta gráfica. Las texturas se dibujan por código y las
## mallas y materiales se comparten entre todos los efectos iguales.

const CONFIG_PATH := "res://data/efectos.json"
## Tamaño de la textura de la nube suave (píxeles).
const SOFT_SIZE := 64

static var _cfg := {}
static var _meshes := {}
static var _soft_texture: Texture2D


## El contenido de efectos.json (se lee una sola vez).
static func config() -> Dictionary:
	if _cfg.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH)) if FileAccess.file_exists(CONFIG_PATH) else null
		_cfg = parsed if parsed is Dictionary else {}
	return _cfg


## Un efecto listo para añadir a la escena. `amount` ya viene de FxMix.amount (según la
## calidad). Los de un solo disparo se borran solos al acabar (señal `finished`); los
## continuos se quedan y se encienden o apagan con `emitting`.
static func make(id: String, amount: int) -> CPUParticles3D:
	var r: Dictionary = config().get("efectos", {}).get(id, {})
	var p := CPUParticles3D.new()
	p.name = id
	if r.is_empty():
		return p
	p.amount = maxi(1, amount)
	p.lifetime = float(r["vida_s"])
	p.one_shot = not r.get("continuo", false)
	p.explosiveness = float(r.get("explosividad", 0.0))
	p.randomness = 0.6
	p.emitting = false
	# Las partículas se quedan donde nacen aunque el emisor se mueva, y siguen el tiempo
	# real (no el del juego): a x16 no se hace una nube.
	p.local_coords = false
	p.fixed_fps = 30
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.mesh = _mesh(String(r.get("forma", "suave")), String(r.get("mezcla", "mezcla")))

	var radius := float(r.get("radio", 0.0))
	if radius > 0.0:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = radius
	var dir: Array = r.get("direccion", [0, 1, 0])
	p.direction = Vector3(float(dir[0]), float(dir[1]), float(dir[2]))
	p.spread = float(r.get("apertura", 30.0))
	# En el JSON, positivo cae y negativo sube; en Godot es al revés.
	p.gravity = Vector3(0.0, -float(r.get("gravedad", 0.0)), 0.0)
	p.initial_velocity_min = float(r["velocidad"][0])
	p.initial_velocity_max = float(r["velocidad"][1])
	p.scale_amount_min = float(r["tamano"][0])
	p.scale_amount_max = float(r["tamano"][1])
	var end_scale := float(r.get("escala_final", 1.0))
	if not is_equal_approx(end_scale, 1.0):
		var curve := Curve.new()
		curve.add_point(Vector2(0.0, 1.0))
		curve.add_point(Vector2(1.0, end_scale))
		p.scale_amount_curve = curve
	if r.has("giro"):
		p.angular_velocity_min = float(r["giro"][0])
		p.angular_velocity_max = float(r["giro"][1])
		p.angle_min = 0.0
		p.angle_max = 360.0

	# Color: se multiplican el del nacimiento (al azar de la lista, si la hay) y el que va
	# del principio al final de la vida (casi siempre, desvanecerse).
	var ramp := Gradient.new()
	ramp.set_color(0, Color.html(String(r["color_inicio"])))
	ramp.set_color(1, Color.html(String(r["color_fin"])))
	p.color_ramp = ramp
	if r.has("colores"):
		var list: Array = r["colores"]
		var initial := Gradient.new()
		initial.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		var offsets := PackedFloat32Array()
		var colors := PackedColorArray()
		for i in list.size():
			offsets.append(float(i) / float(list.size()))
			colors.append(Color.html(String(list[i])))
		initial.offsets = offsets
		initial.colors = colors
		p.color_initial_ramp = initial
	return p


## Cuadrado de 1 × 1 m que mira siempre a la cámara, con la forma y la mezcla pedidas.
static func _mesh(shape: String, blend: String) -> Mesh:
	var key := "%s_%s" % [shape, blend]
	if _meshes.has(key):
		return _meshes[key]
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if blend == "suma" else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	if shape == "suave":
		m.albedo_texture = _soft()
	quad.material = m
	_meshes[key] = quad
	return quad


## Nube redonda que se difumina hacia el borde, dibujada por código.
static func _soft() -> Texture2D:
	if _soft_texture == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = SOFT_SIZE
		t.height = SOFT_SIZE
		_soft_texture = t
	return _soft_texture
