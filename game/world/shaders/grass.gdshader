shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Capim em lâminas de verdade; o vento dobra a ponta (COLOR.a = altura na lâmina).
uniform float wind = 1.0;
varying vec3 shade;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 1.1 + w.x * 0.35 + w.z * 0.22) * 0.6 + sin(TIME * 2.7 + w.x * 1.3 - w.z * 0.9) * 0.3;
	float bend = COLOR.a * COLOR.a * wind;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(0.13 * gust + 0.06, 0.0, 0.07 * gust, 0.0)).xyz * bend;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.65));
	shade = COLOR.rgb * mix(0.35, 1.0, COLOR.a);
}

void fragment() {
	ALBEDO = shade;
	ROUGHNESS = 0.42;
	SPECULAR = 0.35;
	BACKLIGHT = shade * 0.5;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
