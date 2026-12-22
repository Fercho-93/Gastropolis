class_name PaintLook
extends RefCounted
## El aspecto de cuadro del juego (GDD 6): cada superficie lleva pinceladas y la luz la rodea
## con suavidad en vez de cortarla en seco. Va en los materiales y no en un filtro sobre la
## pantalla entera, que en el móvil costaría mucho más.

const BRUSH := preload("res://scenes/world3d/texturas/pinceladas.png")
const COBBLES := preload("res://scenes/world3d/texturas/adoquines.png")
const SLABS := preload("res://scenes/world3d/texturas/losas.png")
const BLOTCHES := preload("res://scenes/world3d/texturas/manchas.png")
## Repeticiones de la textura de pinceladas por metro.
const STROKES := 0.62

static var _grading: GradientTexture1D


## Pinta un material: trazos proyectados desde los tres ejes (las mallas no llevan UV) y luz
## envolvente. Vale también con el color en los vértices.
static func paint(mat: StandardMaterial3D, scale := STROKES) -> void:
	mat.albedo_texture = BRUSH
	mat.uv1_triplanar = true
	mat.uv1_triplanar_sharpness = 4.0
	mat.uv1_scale = Vector3.ONE * scale
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP


## Virado de color de la imagen final: ni negros puros ni blancos quemados; las sombras tiran
## a azul violeta y las luces a crema, como en una acuarela.
static func grading() -> GradientTexture1D:
	if _grading == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		g.colors = PackedColorArray([Color(0.07, 0.07, 0.15), Color(0.285, 0.27, 0.325), Color(0.615, 0.6, 0.59), Color(1.0, 0.985, 0.945)])
		_grading = GradientTexture1D.new()
		_grading.gradient = g
		_grading.width = 256
	return _grading
