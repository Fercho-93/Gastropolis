// Acabados del local (suelos y paredes): la textura se proyecta en coordenadas del mundo,
// así el suelo y las paredes son continuos, sin cuadrícula de casillas.
//
// Sustituye a la proyección «triplanar» de StandardMaterial3D, que lee cada textura tres
// veces por píxel: aquí cada cara elige su plano (suelo: x-z; pared: a lo largo y en
// altura) y lee una vez. Con eso sobra para añadir el relieve (juntas hundidas, vetas,
// ladrillos) sin gastar más que antes, algo que importa en el móvil porque el suelo
// cubre casi toda la pantalla.
//
// La textura de relieve guarda en R y G la pendiente de la altura (0,5 = plano) y en A
// cuánto brilla cada punto (1 = la rugosidad entera, como en las juntas; menos = más
// pulido, como la cara de una baldosa).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_texture = false;
// Pinceladas que multiplican el color (ver PaintLook).
uniform sampler2D brush_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D relief_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_relief = false;
uniform float relief_strength = 1.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.85;
uniform float specular : hint_range(0.0, 1.0) = 0.5;
// Texturas por metro: 0,5 = una textura cada 2 × 2 casillas.
uniform float uv_scale = 1.0;
// Tinte por instancia (las zonas sin suelo y la calle, con el color de la MultiMesh).
uniform bool use_color = false;

varying vec3 w_pos;
varying vec3 w_nrm;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 an = abs(w_nrm);
	bool flat_face = an.y > 0.5;
	bool along_x = an.z >= an.x;
	// Direcciones del mundo en las que crecen u y v (para inclinar la normal con el relieve).
	vec3 tu = flat_face ? vec3(1.0, 0.0, 0.0) : (along_x ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0));
	vec3 tv = flat_face ? vec3(0.0, 0.0, 1.0) : vec3(0.0, -1.0, 0.0);
	vec2 uv = vec2(dot(w_pos, tu), dot(w_pos, tv)) * uv_scale;
	vec3 color = albedo.rgb;
	if (has_texture) {
		color *= texture(albedo_tex, uv).rgb;
	}
	color *= texture(brush_tex, vec2(dot(w_pos, tu), dot(w_pos, tv)) * 0.37).rgb;
	if (use_color) {
		color *= COLOR.rgb;
	}
	ALBEDO = color;
	SPECULAR = specular;
	ROUGHNESS = roughness;
	if (has_relief) {
		vec4 r = texture(relief_tex, uv);
		vec2 slope = (r.rg * 2.0 - 1.0) * relief_strength;
		vec3 n = normalize(w_nrm - slope.x * tu - slope.y * tv);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		ROUGHNESS = roughness * r.a;
	}
}
