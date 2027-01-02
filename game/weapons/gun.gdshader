shader_type spatial;
// Metal, polímero e tecido das armas e luvas: cor, aspereza, metal, grão e desgaste vêm dos vértices.
// fp > 0 desenha com o campo de visão próprio da mão, para o zoom da mira não esticar a arma.
uniform int camo = 0;
uniform vec3 camo_a : source_color = vec3(0.2);
uniform vec3 camo_b : source_color = vec3(0.1);
uniform vec3 camo_c : source_color = vec3(0.3);
uniform bool fp = false;
uniform float wet = 0.0;
global uniform float vm_zoom;

varying vec3 local;
varying vec3 local_n;
varying vec2 grain_camo;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	local = VERTEX;
	local_n = NORMAL;
	grain_camo = UV2;
	// Escrever POSITION num ramo só deixaria o outro indefinido.
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.xy *= fp ? vm_zoom : 1.0;
}

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float metal = UV.y;
	float rough = UV.x;
	float soft = noise(local * 38.0);
	float fine = noise(local * 420.0);
	if (camo > 0 && grain_camo.y > 0.5) {
		float a = noise(local * vec3(26.0, 30.0, 15.0) + 3.0) + 0.35 * noise(local * 90.0);
		float b = noise(local * vec3(20.0, 24.0, 12.0) + 11.0) + 0.3 * noise(local * 70.0);
		base = camo_a;
		base = mix(base, camo_b, smoothstep(0.66, 0.69, a));
		base = mix(base, camo_c, smoothstep(0.74, 0.77, b));
		metal *= 0.25;
		rough = max(rough, 0.6);
	}
	// Riscos finos do metal escovado
	float brushed = step(1.5, grain_camo.x);
	float streak = noise(vec3(local.x * 900.0, local.y * 900.0, local.z * 24.0));
	rough += (streak - 0.5) * 0.16 * brushed;
	// Grão do polímero: o relevo vira variação de aspereza e da normal.
	float grain = min(grain_camo.x, 1.0) * (1.0 - brushed);
	float far = smoothstep(1.6, 0.4, length(VERTEX));
	vec3 bump = vec3(noise(local * 1500.0), noise(local * 1500.0 + 31.0), noise(local * 1500.0 + 77.0)) - 0.5;
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * bump * 0.22 * grain * far);
	// Quina gasta mostra metal claro; frestas guardam pó.
	float worn = COLOR.a * smoothstep(0.56, 0.86, noise(local * 95.0) * 0.7 + fine * 0.35);
	base = mix(base, metal > 0.3 ? vec3(0.20, 0.195, 0.185) : base * 1.35, worn * 0.55);
	rough = mix(rough, 0.3, worn * step(0.3, metal));
	base *= 0.82 + 0.3 * soft;
	rough += (fine - 0.5) * 0.1 + (soft - 0.5) * 0.12;
	// Gotas de chuva: pontos lisos.
	float drop = smoothstep(0.74, 0.8, noise(local * 260.0)) * wet * step(0.0, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y + 0.35);
	ALBEDO = base;
	ROUGHNESS = clamp(mix(rough - wet * 0.12, 0.08, drop), 0.06, 1.0);
	METALLIC = clamp(metal, 0.0, 1.0);
	SPECULAR = 0.5;
}
