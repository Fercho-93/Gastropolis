class_name CitySkyline
extends Control
## Fondo de las pantallas de inicio: ciudad plana en dos capas, nubes a la deriva y un poco
## de parallax con el ratón (o con el último toque, en el móvil).
##
## Rendimiento: los edificios y sus ventanas (~1.000 rectángulos) se dibujan una sola vez,
## al cambiar el tamaño de la pantalla; luego cada fotograma solo se mueven las capas y las
## nubes, sin volver a dibujar nada. Antes se redibujaba todo en cada fotograma, que es caro
## en el navegador del móvil.

const SEED := 7741
## Margen a cada lado para que el parallax nunca deje ver el borde de la ciudad.
const MARGIN := 220.0
const LAYERS: Array = [
	{"hmin": 0.20, "hmax": 0.42, "wmin": 70.0, "wmax": 140.0, "par": 12.0, "body": Color("d3e2f2"), "win": Color("e9f1fa")},
	{"hmin": 0.09, "hmax": 0.27, "wmin": 90.0, "wmax": 190.0, "par": 30.0, "body": Color("bccfe5"), "win": Color("dae6f3")},
]
const CLOUD_COUNT := 6
const GROUND_HEIGHT := 26.0
const GROUND_COLOR := Color("e6eef7")

var _layers: Array = []  # [{nodo: _Layer, par: float}]
var _clouds: Array = []  # [{nodo: _Cloud, x, y, v}]
var _ground: ColorRect
var _time := 0.0
var _par := 0.0


## Una capa de edificios, dibujada una vez.
class _Layer extends Control:
	var buildings: Array = []
	var body: Color
	var win: Color

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var base_y := size.y
		for b in buildings:
			var bx: float = b["x"]
			var bh: float = b["h"]
			var top := base_y - bh
			draw_rect(Rect2(bx, top, b["w"], bh + 2.0), body)
			for w in b["wins"]:
				var v: Vector2 = w
				draw_rect(Rect2(bx + v.x, top + v.y, 6.0, 10.0), win)


## Una nube, dibujada una vez alrededor de su origen.
class _Cloud extends Control:
	var s := 1.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var white := Color(1, 1, 1, 0.85)
		draw_circle(Vector2.ZERO, 26.0 * s, white)
		draw_circle(Vector2(30, 6) * s, 32.0 * s, white)
		draw_circle(Vector2(66, 8) * s, 24.0 * s, white)
		draw_rect(Rect2(Vector2(-20, 8) * s, Vector2(104, 22) * s), white)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(_build)


func _build() -> void:
	for n in get_children():
		n.queue_free()
	_layers.clear()
	_clouds.clear()
	_ground = null
	if size.x < 10.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var layer_specs: Array = []
	for spec in LAYERS:
		layer_specs.append(_buildings(rng, spec))
	# Mismo orden de dibujo que antes: nubes detrás, luego las dos capas y el suelo delante.
	for i in CLOUD_COUNT:
		var cloud := _Cloud.new()
		var c := {
			"x": rng.randf_range(0.0, size.x),
			"y": rng.randf_range(0.05, 0.38) * size.y,
			"v": rng.randf_range(6.0, 16.0),
		}
		cloud.s = rng.randf_range(0.7, 1.4)
		c["nodo"] = cloud
		add_child(cloud)
		_clouds.append(c)
	for i in LAYERS.size():
		var layer := _Layer.new()
		layer.buildings = layer_specs[i]
		layer.body = LAYERS[i]["body"]
		layer.win = LAYERS[i]["win"]
		layer.size = size
		add_child(layer)
		_layers.append({"nodo": layer, "par": float(LAYERS[i]["par"])})
	_ground = ColorRect.new()
	_ground.color = GROUND_COLOR
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ground.position = Vector2(0.0, size.y - GROUND_HEIGHT)
	_ground.size = Vector2(size.x, GROUND_HEIGHT)
	add_child(_ground)
	_place()


## Edificios de una capa, con sus ventanas, siempre iguales (semilla fija).
func _buildings(rng: RandomNumberGenerator, spec: Dictionary) -> Array:
	var buildings: Array = []
	var x := -MARGIN
	while x < size.x + MARGIN:
		var w: float = rng.randf_range(spec["wmin"], spec["wmax"])
		var h: float = rng.randf_range(spec["hmin"], spec["hmax"]) * size.y
		var wins: Array = []
		for cx in int(w / 20.0):
			for ry in int(h / 28.0):
				if rng.randf() < 0.55:
					wins.append(Vector2(cx * 20.0 + 8.0, ry * 28.0 + 14.0))
		buildings.append({"x": x, "w": w, "h": h, "wins": wins})
		x += w + rng.randf_range(0.0, 12.0)
	return buildings


func _process(delta: float) -> void:
	if _layers.is_empty() or not is_visible_in_tree():
		return
	_time += delta
	var target := clampf(get_local_mouse_position().x / size.x - 0.5, -0.5, 0.5)
	_par = lerpf(_par, target, minf(1.0, delta * 3.0))
	_place()


## Coloca capas y nubes. Mover un nodo no obliga a redibujarlo.
func _place() -> void:
	for layer in _layers:
		layer["nodo"].position = Vector2(-_par * float(layer["par"]), 0.0)
	for c in _clouds:
		var cx: float = fposmod(float(c["x"]) + _time * float(c["v"]), size.x + 400.0) - 200.0
		c["nodo"].position = Vector2(cx, c["y"])
