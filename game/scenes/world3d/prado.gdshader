// Suelo de fuera: prado con pinceladas y la calle de adoquines, todo en una pieza. Con
// `fading`, el prado se deshace en la bruma del fondo.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert_wrap, specular_disabled;
#include "res://scenes/world3d/prado.gdshaderinc"

uniform sampler2D brush : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cobbles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// La calle ocupa de x = street.x a street.y.
uniform vec2 street = vec2(-8.0, -4.0);

varying vec3 w_pos;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = w_pos.xz;
	vec3 stroke = texture(brush, at * 0.4).rgb;
	float n = textureLod(blotches, at * 0.16, 0.0).g;
	vec3 color = meadow_color(at) * (stroke * 1.9 - 0.9);
	// Borde comido por la hierba, con tierra entre las dos cosas.
	float inside = min(at.x - street.x, street.y - at.x) + (n - 0.5) * 0.9;
	color = mix(color, vec3(0.36, 0.27, 0.17) * stroke, smoothstep(-0.22, 0.0, inside) * 0.6);
	color = mix(color, texture(cobbles, at * 0.42).rgb, smoothstep(0.0, 0.16, inside));
	ALBEDO = color;
	ROUGHNESS = 1.0;
}
