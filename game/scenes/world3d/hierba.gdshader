// Briznas de hierba: por abajo, el color del suelo; por arriba, más claras. Cogen la luz como
// el suelo (normal hacia arriba), así el prado es una alfombra y no un montón de láminas.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert_wrap, specular_disabled;
#include "res://scenes/world3d/prado.gdshaderinc"

uniform float wind = 0.05;
varying vec3 tint;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float tall = UV.y;
	float gust = sin(TIME * 1.3 + root.x * 0.55 + root.z * 0.8) + 0.4 * sin(TIME * 2.9 + root.x * 1.9);
	VERTEX += (vec4(gust, 0.0, gust * 0.5, 0.0) * MODEL_MATRIX).xyz * wind * tall * tall;
	NORMAL = vec3(0.0, 1.0, 0.0);
	// COLOR.a = 0: brizna (color del prado); 1: flor, con su color.
	vec3 grass = meadow_color(root.xz) * mix(0.86, 1.0 + COLOR.r * 0.5, tall);
	tint = COLOR.a > 0.5 ? COLOR.rgb : grass;
}

void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = tint;
	ROUGHNESS = 1.0;
}
