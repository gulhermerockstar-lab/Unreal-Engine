shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, shadows_disabled;
// Retículo colimado: fica no infinito, parado no alvo enquanto a janela balança.
uniform bool fp = false;
uniform vec3 color : source_color = vec3(1.0, 0.12, 0.06);
global uniform float vm_zoom;
varying vec3 local;
varying vec3 eye;

void vertex() {
	local = VERTEX;
	eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	// Escrever POSITION num ramo só deixaria o outro indefinido.
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.xy *= fp ? vm_zoom : 1.0;
}

void fragment() {
	vec3 d = normalize(local - eye);
	vec2 a = d.xy / max(-d.z, 0.001);
	float r = length(a);
	float line = fwidth(r) * 0.8;
	float ring = smoothstep(0.0013 + line, 0.0004, abs(r - 0.021));
	float dot_ = smoothstep(0.0024 + line, 0.0012, r);
	float ticks = smoothstep(0.0011 + line, 0.0004, min(abs(a.x), abs(a.y))) * step(0.021, r) * step(r, 0.028);
	float lit = max(max(ring * 0.85, dot_), ticks) * step(d.z, -0.5);
	ALBEDO = mix(vec3(0.05, 0.09, 0.10), color * 3.2, lit);
	ALPHA = max(0.07, lit);
}
