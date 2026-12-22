// El verde del prado según el sitio: lo usan el suelo y la hierba, así las briznas nacen del
// mismo color que la tierra que pisan y no se ve dónde acaba una cosa y empieza la otra.
uniform sampler2D blotches : filter_linear_mipmap, repeat_enable;
uniform vec3 green_cool : source_color = vec3(0.36, 0.55, 0.30);
uniform vec3 green_mid : source_color = vec3(0.52, 0.68, 0.32);
uniform vec3 green_warm : source_color = vec3(0.76, 0.78, 0.40);

vec3 meadow_color(vec2 at) {
	vec4 n = textureLod(blotches, at * 0.045, 0.0);
	float t = n.r * 0.75 + n.g * 0.25;
	return mix(mix(green_cool, green_mid, smoothstep(0.25, 0.5, t)), green_warm, smoothstep(0.5, 0.82, t) * 0.8);
}
