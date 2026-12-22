class_name DayLight
extends Node
## Luz del día en la escena principal: mueve el sol (y de noche la luna), tiñe el cielo y la
## luz ambiente y enciende las lámparas del local y de la calle según la hora (LightCycle).
##
## Las lámparas se apuntan solas a estos grupos al crearse:
## - "luz_ambiente": OmniLight3D. Meta "base" (energía a pleno) y "dia" (qué parte de esa
##   energía tiene de día: las de dentro siguen algo encendidas, las farolas no).
## - "brillo": MeshInstance3D que brillan (bombillas, pantallas). Meta "base" (brillo a pleno)
##   y "dia" (igual que arriba).
## No se encienden todas a la vez: cada una tiene su momento (según dónde está), como en
## una calle de verdad al anochecer.

## Cada cuánto (segundos reales) se repasan las lámparas: así las que se acaban de poner
## (un mueble nuevo) toman enseguida la luz que toca.
const LAMP_REFRESH := 0.25
## Qué parte de su energía tienen de día las lámparas que no dicen otra cosa.
const DEFAULT_DAY := 0.35
## Fuerza del color del cielo de fondo. Con el tono y el resplandor de la escena, el color
## de iluminacion.json a fuerza 1 sale blanco puro; así queda un cielo suave alrededor de la
## parcela (que es lo único que hay fuera del restaurante).
const BACKGROUND_ENERGY := 0.24
## De noche el cielo es muy oscuro: se le da más fuerza para que quede azul noche, no negro.
const BACKGROUND_ENERGY_NIGHT := 0.34

var cycle: LightCycle
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var env: Environment
var world: Node3D
## Última luz aplicada (la de LightCycle.sample).
var state: Dictionary = {}
var _hour := -1.0
var _lamps := -1.0
var _refresh_left := 0.0


func setup(sun_light: DirectionalLight3D, fill_light: DirectionalLight3D, environment: Environment, restaurant_world: Node3D) -> void:
	cycle = LightCycle.new(GameData.iluminacion)
	sun = sun_light
	fill = fill_light
	env = environment
	world = restaurant_world
	env.adjustment_color_correction = PaintLook.grading()


func _process(delta: float) -> void:
	if cycle == null:
		return
	var hour := Game.clock.get_hour() + fposmod(Game.clock.total_minutes, 60.0) / 60.0
	if absf(hour - _hour) > 0.004:
		_hour = hour
		apply(cycle.sample(hour))
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_refresh_left = LAMP_REFRESH
		_apply_lamps(true)


## Pone la luz de una hora (sol, cielo y ambiente; las lámparas, si cambian).
func apply(s: Dictionary) -> void:
	state = s
	# Sol: cuanto más bajo, más largas las sombras. Por debajo de unos grados se aplana
	# para que la sombra no se estire hasta el infinito.
	sun.rotation_degrees = Vector3(-maxf(s["sol_altura"], 4.0), s["sol_rumbo"], 0.0)
	sun.light_color = s["sol_color"]
	sun.light_energy = s["sol_energia"]
	fill.light_color = s["relleno_color"]
	fill.light_energy = s["relleno_energia"]
	# El relleno viene siempre del lado contrario al sol: las caras en sombra no quedan planas.
	fill.rotation_degrees = Vector3(-35.0, s["sol_rumbo"] + 180.0, 0.0)
	env.background_color = s["cielo"]
	env.background_energy_multiplier = lerpf(BACKGROUND_ENERGY, BACKGROUND_ENERGY_NIGHT, s["noche"])
	env.ambient_light_color = s["ambiente_color"]
	env.ambient_light_energy = s["ambiente_energia"]
	env.tonemap_exposure = s["exposicion"]
	env.adjustment_saturation = s["saturacion"]
	env.adjustment_contrast = s["contraste"]
	env.glow_intensity = s["resplandor"]
	if world != null and world.get("finishes") != null:
		world.finishes.set_night(s["noche"])
	if absf(s["lamparas"] - _lamps) > 0.002:
		_apply_lamps(false)


## Enciende o apaga cada lámpara según la hora. `only_new`: solo las que aún no se han
## ajustado (las recién creadas); el resto ya está bien hasta que cambie la hora.
func _apply_lamps(only_new: bool) -> void:
	if state.is_empty():
		return
	var lamps: float = state["lamparas"]
	if not only_new:
		_lamps = lamps
	for light in get_tree().get_nodes_in_group("luz_ambiente"):
		if only_new and light.has_meta("ajustada"):
			continue
		light.set_meta("ajustada", true)
		var on := switch_level(lamps, light)
		light.light_energy = float(light.get_meta("base", 1.0)) * lerpf(float(light.get_meta("dia", DEFAULT_DAY)), 1.0, on)
		light.visible = light.light_energy > 0.01
	for mesh in get_tree().get_nodes_in_group("brillo"):
		if only_new and mesh.has_meta("ajustada"):
			continue
		var mat := (mesh as MeshInstance3D).material_override as StandardMaterial3D
		if mat == null:
			continue
		mesh.set_meta("ajustada", true)
		var on := switch_level(lamps, mesh)
		mat.emission_energy_multiplier = float(mesh.get_meta("base", 1.2)) * lerpf(float(mesh.get_meta("dia", DEFAULT_DAY)), 1.0, on)


## Cuánto está encendida (0-1) una lámpara cuando el conjunto va por `lamps`. Cada una
## tiene su umbral según la casilla donde está (las piezas de una misma lámpara van a la
## vez), y se enciende deprisa al llegar a él.
static func switch_level(lamps: float, node: Node) -> float:
	var p := Vector3.ZERO
	if node is Node3D and node.is_inside_tree():
		p = (node as Node3D).global_position
	return LightCycle.switch_at(lamps, p)
