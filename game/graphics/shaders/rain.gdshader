shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix, fog_disabled;
uniform sampler2D cover_tex : filter_nearest, repeat_disable, hint_default_black;
uniform vec4 cover_rect = vec4(0.0);
varying float fade;

vec3 hash3(float n) {
	return fract(sin(vec3(n * 12.9898, n * 78.233, n * 39.425)) * 43758.5453);
}

void vertex() {
	vec3 h = hash3(float(INSTANCE_ID) + 1.0);
	// Um terço cai bem perto, para dar profundidade.
	vec3 box = h.y < 0.33 ? vec3(7.0, 8.0, 7.0) : vec3(26.0, 16.0, 26.0);
	float speed = 9.5 + h.x * 2.5;
	vec3 wind = vec3(1.3, -speed, 0.7);
	vec3 p = h * box * 7.0 + wind * TIME;
	p = mod(p - CAMERA_POSITION_WORLD, box) - box * 0.5 + CAMERA_POSITION_WORLD;
	float roof = cover_rect.z > 0.0 ? textureLod(cover_tex, (p.xz - cover_rect.xy) * cover_rect.zw, 0.0).r : -100.0;
	vec3 to_eye = CAMERA_POSITION_WORLD - p;
	vec3 dir = normalize(wind);
	vec3 side = normalize(cross(dir, to_eye));
	float dist = length(to_eye);
	float width = 0.0016 + dist * 0.00055;
	float len = 0.20 + h.z * 0.14;
	vec3 w = p + side * VERTEX.x * width * 2.0 + dir * VERTEX.y * len * 2.0;
	float on = step(roof, p.y) * smoothstep(0.35, 1.1, dist) * (1.0 - smoothstep(box.x * 0.38, box.x * 0.5, length(to_eye.xz)));
	fade = on;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(mix(CAMERA_POSITION_WORLD, w, step(0.01, on)), 1.0)).xyz;
}

void fragment() {
	float edge = 1.0 - abs(UV.x - 0.5) * 2.0;
	ALBEDO = vec3(0.62, 0.68, 0.74) * 0.6;
	ALPHA = edge * smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.7, UV.y) * fade * 0.26;
}
