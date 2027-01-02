shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Cartões de folhas: recorte por alfa e balanço pelo vento.
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 tone;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.4;
	float sway = sin(t + w.x * 0.3) * 0.05 + sin(t * 2.3 + w.z * 1.7 + w.y) * 0.025;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(sway, sway * 0.4, sway * 0.7, 0.0)).xyz * COLOR.a;
	tone = COLOR.rgb;
}

void fragment() {
	vec4 c = texture(leaf_tex, UV);
	ALBEDO = c.rgb * tone;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 0.5;
	SPECULAR = 0.3;
	BACKLIGHT = c.rgb * tone * 0.45;
}
