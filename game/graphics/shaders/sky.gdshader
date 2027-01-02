shader_type sky;
// Céu encoberto: duas camadas de nuvem com luz que vaza perto do sol e da linha do horizonte.
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 glow : source_color;
uniform float cover = 0.8;
uniform float flash = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

float clouds(vec2 p) {
	float n = textureLod(noise_tex, p * 0.13, 0.0).r * 0.5;
	n += textureLod(noise_tex, p * 0.31 + 0.3, 0.0).g * 0.28;
	n += textureLod(noise_tex, p * 0.83 + 0.7, 0.0).b * 0.15;
	n += textureLod(noise_tex, p * 2.1, 0.0).b * 0.07;
	return n;
}

void sky() {
	float y = max(EYEDIR.y, 0.0);
	vec3 col = mix(horizon, zenith, 1.0 - pow(1.0 - y, 2.6));
	float toward = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	col += glow * (pow(toward, 5.0) * 0.22 + pow(toward, 40.0) * 0.5) * (1.0 - y * 0.6);
	if (cover < 0.6) {
		col += LIGHT0_COLOR * smoothstep(0.99985, 0.99995, toward) * 18.0;
	}
	if (EYEDIR.y > 0.004) {
		vec2 p = EYEDIR.xz / (y + 0.16);
		float base = clouds(p);
		float density = smoothstep(0.78 - cover * 0.6, 1.02 - cover * 0.42, base);
		// Diferença na direção da luz: a borda voltada para o sol clareia.
		float lit = clamp((base - clouds(p + LIGHT0_DIRECTION.xz * 0.12)) * 3.4 + 0.5, 0.0, 1.0);
		vec3 shade = mix(zenith * 0.62 + horizon * 0.1, horizon * 1.12 + glow * (0.06 + pow(toward, 4.0) * 0.35), lit * 0.8 + 0.1);
		col = mix(col, shade, density * smoothstep(0.004, 0.16, y) * 0.9);
	} else {
		col = horizon * 0.72;
	}
	col += vec3(0.55, 0.62, 0.8) * flash * (0.25 + 0.5 * pow(1.0 - y, 2.0));
	COLOR = col;
}
