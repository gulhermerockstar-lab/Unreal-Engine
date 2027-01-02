shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D cover_tex : filter_nearest, repeat_disable, hint_default_black;
uniform vec4 cover_rect = vec4(0.0);
varying float age;
varying float seen;

vec3 hash3(float n) {
	return fract(sin(vec3(n * 12.9898, n * 78.233, n * 39.425)) * 43758.5453);
}

void vertex() {
	float id = float(INSTANCE_ID) + 1.0;
	float t = TIME * 3.4 + hash3(id).x;
	age = fract(t);
	vec3 h = hash3(id + floor(t) * 1.37);
	vec2 xz = CAMERA_POSITION_WORLD.xz + (h.xz - 0.5) * 22.0;
	float ground = cover_rect.z > 0.0 ? textureLod(cover_tex, (xz - cover_rect.xy) * cover_rect.zw, 0.0).r : -100.0;
	vec3 p = vec3(xz.x, ground, xz.y);
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	float size = (0.035 + 0.05 * h.y) * (0.45 + age);
	seen = step(-4.0, ground) * step(abs(ground - CAMERA_POSITION_WORLD.y), 9.0);
	vec3 w = p + right * VERTEX.x * size * 2.0 + vec3(0.0, (VERTEX.y + 0.5) * size * 1.5, 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(mix(CAMERA_POSITION_WORLD, w, seen), 1.0)).xyz;
}

void fragment() {
	// Coroa de gotinhas que sobe e se abre.
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	float ring = smoothstep(0.1, 0.0, abs(length(vec2(p.x, p.y * 0.7)) - 0.15 - age * 0.28));
	float beads = smoothstep(0.1, 0.8, sin(atan(p.x, p.y + 0.02) * 15.0) * 0.5 + 0.5);
	ALBEDO = vec3(0.7, 0.75, 0.8) * 0.65;
	ALPHA = ring * beads * (1.0 - age) * 0.45 * seen;
}
