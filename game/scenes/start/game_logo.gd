class_name GameLogo
extends VBoxContainer
## El logotipo del juego: la campana de servir en un círculo amarillo, «Gastrópolis» en
## grande y el lema debajo. Lo usa el menú principal.
## Tras la entrada (play_intro) queda «vivo» (start_idle): la campana respira, le salen
## ondas suaves y un brillo cruza el título de vez en cuando. Todo es barato: tweens y un
## shader de una línea, para el navegador del móvil.

const TITLE := "Gastrópolis"
const TAGLINE := "TU RESTAURANTE, TU BARRIO"
## Segundos entre dos pasadas del brillo por el título.
const SHINE_EVERY := 4.5

## Brillo que cruza el texto: una banda clara que avanza según `progress` (0 = izquierda,
## 1 = derecha). Se usa en el título y en el botón principal del menú.
const SHINE_SHADER := """
shader_type canvas_item;
uniform float progress = -1.0;
uniform float width_px = 800.0;
uniform float strength = 0.6;
uniform float slant = 0.35;
varying vec2 local_pos;
void vertex() { local_pos = VERTEX; }
void fragment() {
	float x = (local_pos.x + local_pos.y * slant) / width_px;
	float band = smoothstep(0.09, 0.0, abs(x - progress));
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), band * strength);
}
"""

var badge: Control
var title: Label
var tagline: Label
var _halo: Halo


## Ondas que salen de la campana, muy suaves, cada pocos segundos.
class Halo extends Control:
	var radius := 75.0
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		show_behind_parent = true

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var center := size / 2.0  # el PanelContainer de la campana lo estira a su tamaño
		draw_circle(center, radius * 1.5, Color(1.0, 0.95, 0.78, 0.35))
		for i in 2:
			var p := fposmod(_t / 3.2 + i * 0.5, 1.0)
			var r := radius * (1.0 + p * 0.9)
			draw_arc(center, r, 0.0, TAU, 96, Color(1.0, 0.81, 0.36, 0.45 * (1.0 - p)), 3.0, true)


func _init(scale_factor: float = 1.0) -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", int(8 * scale_factor))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_size := 150.0 * scale_factor
	badge = UiStyle.icon_badge("cloche", UiStyle.YELLOW, UiStyle.YELLOW_INK, badge_size)
	var badge_style: StyleBoxFlat = badge.get_theme_stylebox("panel").duplicate()
	badge_style.shadow_color = Color(UiStyle.YELLOW_DARK, 0.35)
	badge_style.shadow_size = int(26 * scale_factor)
	badge_style.shadow_offset = Vector2(0, 10 * scale_factor)
	badge.add_theme_stylebox_override("panel", badge_style)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.resized.connect(func(): badge.pivot_offset = badge.size / 2.0)
	add_child(badge)
	_halo = Halo.new()
	_halo.radius = badge_size / 2.0
	_halo.visible = false
	badge.add_child(_halo)

	title = UiStyle.label(TITLE, int(132 * scale_factor), UiStyle.NAVY, 900)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("outline_size", int(16 * scale_factor))
	title.add_theme_color_override("font_outline_color", Color.WHITE)
	title.add_theme_color_override("font_shadow_color", Color(0.14, 0.2, 0.3, 0.12))
	title.add_theme_constant_override("shadow_offset_y", int(10 * scale_factor))
	title.add_theme_constant_override("shadow_outline_size", int(16 * scale_factor))
	title.resized.connect(func(): title.pivot_offset = title.size / 2.0)
	var shine := ShaderMaterial.new()
	shine.shader = Shader.new()
	shine.shader.code = SHINE_SHADER
	shine.set_shader_parameter("progress", -1.0)  # si no se fija, el tween no la encuentra
	title.material = shine
	title.resized.connect(func(): shine.set_shader_parameter("width_px", maxf(title.size.x, 1.0)))
	add_child(title)

	tagline = UiStyle.label(TAGLINE, int(26 * scale_factor), UiStyle.BLUE_DARK, 800)
	var spaced := FontVariation.new()
	spaced.base_font = UiStyle.font(800)
	spaced.spacing_glyph = int(6 * scale_factor)
	tagline.add_theme_font_override("font", spaced)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(tagline)


## Entrada animada: la campana cae con rebote, el título crece y el lema aparece.
## Al acabar, el logotipo queda «vivo» (start_idle). Devuelve el tween por si se quiere
## esperar a que acabe.
func play_intro(delay: float = 0.0) -> Tween:
	badge.scale = Vector2.ZERO
	title.modulate.a = 0.0
	title.scale = Vector2.ONE * 0.85
	tagline.modulate.a = 0.0
	var t := create_tween()
	t.tween_interval(delay)
	t.tween_property(badge, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(badge, "rotation", 0.0, 0.6).from(-0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(title, "modulate:a", 1.0, 0.4)
	t.parallel().tween_property(title, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	t.tween_property(tagline, "modulate:a", 1.0, 0.45)
	t.tween_callback(start_idle)
	return t


## El logotipo en reposo: respira, ondas y un brillo que cruza el título.
func start_idle() -> void:
	_halo.visible = true
	_halo.modulate.a = 0.0
	create_tween().tween_property(_halo, "modulate:a", 1.0, 0.8)
	var breathe := create_tween().set_loops()
	breathe.tween_property(badge, "scale", Vector2.ONE * 1.04, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	breathe.parallel().tween_property(badge, "rotation", 0.05, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	breathe.tween_property(badge, "scale", Vector2.ONE, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	breathe.parallel().tween_property(badge, "rotation", -0.05, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var shine := create_tween().set_loops()
	shine.tween_property(title.material, "shader_parameter/progress", 1.25, 1.1).from(-0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	shine.tween_interval(SHINE_EVERY)
