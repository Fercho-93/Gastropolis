// Hojas de árboles, arbustos y setos: cada hoja mira hacia fuera de la copa (no hacia donde
// esté girada), así la copa coge luz como un volumen mullido. Al trasluz se encienden.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform float wind = 0.035;
varying vec3 puff;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 1.1 + at.x * 0.9 + at.z * 0.7) + 0.5 * sin(TIME * 3.1 + at.x * 5.0 + at.y * 4.0);
	VERTEX.xz += vec2(sway, sway * 0.6) * wind * clamp(at.y, 0.0, 1.5);
	puff = (MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(puff), 0.0)).xyz);
	ALBEDO = COLOR.rgb;
	BACKLIGHT = COLOR.rgb * 0.35;
	ROUGHNESS = 1.0;
}
