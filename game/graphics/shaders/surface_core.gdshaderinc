// Superfície PBR projetada em metros: sem UV nas malhas, com sujeira em grande escala e chuva.
// Variantes: FULL (três projeções, sem repetição visível, ondas de gota) e a barata.
// LOCAL projeta no espaço do objeto, para o que se move.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
// Altura do primeiro obstáculo visto do céu: separa o que molha do que está abrigado.
uniform sampler2D cover_tex : filter_linear, repeat_disable, hint_default_black;
uniform vec4 cover_rect = vec4(0.0, 0.0, 0.0, 0.0); // origem xz e 1/tamanho; zero = sem mapa
uniform vec4 tint : source_color = vec4(1.0);
uniform float meters = 2.0;
uniform float normal_strength = 1.0;
uniform float macro_strength = 0.5;
uniform float break_tiles = 0.0;
uniform float porosity = 0.6;
uniform float puddles = 0.0;
uniform float specular_level = 0.5;
uniform float wetness = 0.0;
uniform float rain = 0.0;
uniform float now = 0.0;
uniform float shade_indoor = 0.0;

varying vec3 p_tex;
varying vec3 n_tex;
varying vec3 p_world;
varying vec3 n_world;

void vertex() {
	p_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
#ifdef LOCAL
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	p_tex = VERTEX * size;
	n_tex = normalize(NORMAL / size);
#else
	p_tex = p_world;
	n_tex = n_world;
#endif
}

vec3 unpack_normal(vec3 c) {
	vec3 n;
	n.xy = c.xy * 2.0 - 1.0;
	n.z = sqrt(max(0.0, 1.0 - dot(n.xy, n.xy)));
	return n;
}

// Duas amostras com deslocamentos sorteados por uma mancha de ruído: some a grade de repetição.
void sample_plane(vec2 uv, float patch, out vec3 a, out vec3 n, out vec3 orm) {
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
#ifdef FULL
	if (break_tiles > 0.5) {
		float l = patch * 7.0;
		float i = floor(l);
		float f = fract(l);
		vec2 o1 = sin(vec2(3.0, 7.0) * (i + 1.0)) * 0.5;
		vec2 o2 = sin(vec2(3.0, 7.0) * (i + 2.0)) * 0.5;
		vec3 a1 = textureGrad(albedo_tex, uv + o1, dx, dy).rgb;
		vec3 a2 = textureGrad(albedo_tex, uv + o2, dx, dy).rgb;
		float k = smoothstep(0.35, 0.65, f - 0.25 * dot(a1 - a2, vec3(1.0)));
		a = mix(a1, a2, k);
		n = mix(unpack_normal(textureGrad(normal_tex, uv + o1, dx, dy).xyz), unpack_normal(textureGrad(normal_tex, uv + o2, dx, dy).xyz), k);
		orm = mix(textureGrad(orm_tex, uv + o1, dx, dy).rgb, textureGrad(orm_tex, uv + o2, dx, dy).rgb, k);
		return;
	}
#endif
	a = textureGrad(albedo_tex, uv, dx, dy).rgb;
	n = unpack_normal(textureGrad(normal_tex, uv, dx, dy).xyz);
	orm = textureGrad(orm_tex, uv, dx, dy).rgb;
}

float cover_height(vec2 xz) {
	return textureLod(cover_tex, (xz - cover_rect.xy) * cover_rect.zw, 0.0).r;
}

vec2 hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

// Anéis de gota numa grade: cada célula tem sua hora e seu lugar.
vec2 drop_rings(vec2 p, float t) {
	vec2 sum = vec2(0.0);
	for (int layer = 0; layer < 2; layer++) {
		vec2 q = p * (layer == 0 ? 3.3 : 5.1) + float(layer) * 17.3;
		vec2 cell = floor(q);
		vec2 h = hash2(cell);
		float time = t * 1.3 + h.x * 7.0;
		vec2 h2 = hash2(cell + floor(time) * 3.7);
		vec2 d = fract(q) - 0.3 - 0.4 * h2;
		float age = fract(time);
		float r = length(d);
		float wave = sin((r - age * 0.55) * 42.0) * exp(-abs(r - age * 0.55) * 16.0) * (1.0 - age);
		sum += d / max(r, 0.01) * wave * step(0.25, h2.y);
	}
	return sum;
}

void fragment() {
	vec3 gn = normalize(n_tex);
	vec3 w = abs(gn);
#ifdef FULL
	w = pow(w, vec3(6.0));
	w /= w.x + w.y + w.z;
#else
	w = (w.y >= w.x && w.y >= w.z) ? vec3(0.0, 1.0, 0.0) : (w.x > w.z ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0));
#endif
	vec3 albedo = vec3(0.0);
	vec3 orm = vec3(0.0);
	vec3 bump = vec3(0.0);
	vec3 a; vec3 n; vec3 o;
	vec2 wall = vec2(p_tex.x + p_tex.z, p_tex.y);
	vec4 macro = texture(macro_tex, (w.y > 0.5 ? p_tex.xz : wall) / 11.0);
	vec4 macro_fine = texture(macro_tex, (w.y > 0.5 ? p_tex.zx : wall.yx) / 2.7 + 0.37);
	float patch = macro.r;
	float s = 1.0 / meters;
	if (w.x > 0.02) {
		float d = gn.x < 0.0 ? -1.0 : 1.0;
		sample_plane(vec2(-p_tex.z * d, -p_tex.y) * s, patch, a, n, o);
		albedo += a * w.x; orm += o * w.x;
		bump += (vec3(0.0, 0.0, -d) * n.x + vec3(0.0, 1.0, 0.0) * n.y) * w.x;
	}
	if (w.y > 0.02) {
		sample_plane(p_tex.xz * s, patch, a, n, o);
		albedo += a * w.y; orm += o * w.y;
		bump += (vec3(1.0, 0.0, 0.0) * n.x + vec3(0.0, 0.0, -1.0) * n.y) * w.y;
	}
	if (w.z > 0.02) {
		float d = gn.z < 0.0 ? -1.0 : 1.0;
		sample_plane(vec2(p_tex.x * d, -p_tex.y) * s, patch, a, n, o);
		albedo += a * w.z; orm += o * w.z;
		bump += (vec3(d, 0.0, 0.0) * n.x + vec3(0.0, 1.0, 0.0) * n.y) * w.z;
	}

	// A cor pinta só a parte neutra da textura: ferrugem e terra continuam como são.
	float top = max(albedo.r, max(albedo.g, albedo.b));
	float sat = (top - min(albedo.r, min(albedo.g, albedo.b))) / max(top, 0.001);
	albedo *= mix(tint.rgb, vec3(1.0), smoothstep(0.25, 0.5, sat) * 0.85);
	albedo *= COLOR.rgb;

	// Variação em grande escala: brilho, sujeira acumulada e roçado.
	float broad = macro.g * 0.65 + macro_fine.r * 0.35;
	albedo *= mix(1.0, 0.62 + 0.76 * broad, macro_strength);
	float grime = smoothstep(0.52, 0.85, macro.b * 0.7 + macro_fine.g * 0.3) * macro_strength;
	albedo = mix(albedo, albedo * vec3(0.55, 0.49, 0.42), grime * 0.7);
	float rough = clamp(orm.g + (broad - 0.5) * 0.25 * macro_strength, 0.04, 1.0);

	vec3 wn = normalize(n_world);
	float open = 1.0;
	if (cover_rect.z > 0.0) {
		vec2 at = p_world.xz + wn.xz * 0.7;
		float soft = (macro_fine.b - 0.5) * 0.5;
		open = smoothstep(-0.75, -0.35, p_world.y - cover_height(at) + soft * 0.4);
	}
	float wet = wetness * open;
	float up = smoothstep(0.55, 0.95, wn.y);
	float ao = orm.r;
	float spec = specular_level;
	if (wet > 0.01) {
		// Parede molha em escorridos; chão molha por inteiro.
		float streak = smoothstep(0.25, 0.75, macro_fine.b * 0.5 + macro.a * 0.6);
		float damp = wet * mix(0.45 + 0.55 * streak, 1.0, up);
		albedo *= mix(1.0, mix(0.92, 0.48, porosity), damp);
		rough = mix(rough, rough * mix(0.5, 0.42, up) + 0.04, damp);
		float level = puddles * wet;
		if (level > 0.01) {
			float hollow = macro.a * 0.75 + macro_fine.g * 0.17 + (1.0 - orm.r) * 0.25;
			float pool = smoothstep(0.66 - 0.2 * level, 0.73 - 0.2 * level, hollow) * smoothstep(0.93, 0.985, wn.y);
			albedo *= mix(1.0, 0.55, pool);
			rough = mix(rough, 0.035, pool);
			bump *= 1.0 - pool * 0.96;
			ao = mix(ao, 1.0, pool);
			spec = mix(spec, 0.42, pool);
#ifdef FULL
			if (rain > 0.01 && VERTEX.z > -22.0) {
				vec2 ring = drop_rings(p_world.xz, now) * rain * smoothstep(-22.0, -8.0, VERTEX.z);
				bump += vec3(ring.x, 0.0, ring.y) * mix(0.05, 0.2, pool) * up;
			}
#endif
		}
	}
#ifdef LOCAL
	bump = normalize(MODEL_NORMAL_MATRIX * bump + vec3(1e-6)) * length(bump);
#endif
	wn = normalize(wn + bump * normal_strength);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	// Sem iluminação global calculada, o interior receberia o céu inteiro: fecha o ambiente aqui.
	if (shade_indoor > 0.0 && cover_rect.z > 0.0) {
		float sky = 0.0;
#ifdef FULL
		for (int i = 0; i < 4; i++) {
			vec2 dir = vec2(i < 2 ? -1.0 : 1.0, (i & 1) == 0 ? -1.0 : 1.0) * 2.6 + wn.xz * 1.6;
			sky += smoothstep(-2.5, -0.3, p_world.y - cover_height(p_world.xz + dir)) * 0.25;
		}
		sky = max(sky, open);
#else
		sky = open;
#endif
		ao *= mix(1.0 - shade_indoor, 1.0, sky);
		spec *= mix(1.0 - shade_indoor * 0.7, 1.0, sky);
	}
	ALBEDO = albedo;
	ROUGHNESS = rough;
	METALLIC = orm.b;
	SPECULAR = spec;
	AO = ao;
	AO_LIGHT_AFFECT = 0.15;
}
