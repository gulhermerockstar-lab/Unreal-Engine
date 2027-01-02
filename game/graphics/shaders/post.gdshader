shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float bodycam = 0.0;
uniform float grain = 1.0;
uniform float hurt = 0.0;
uniform float low = 0.0;
uniform float blast = 0.0;
uniform vec2 motion = vec2(0.0);

float rand(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

vec3 tap(vec2 uv, float split, vec2 dir) {
	return vec3(textureLod(screen, uv + dir * split, 0.0).r, textureLod(screen, uv, 0.0).g, textureLod(screen, uv - dir * split, 0.0).b);
}

void fragment() {
	float ratio = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 c = SCREEN_UV - 0.5;
	vec2 q = vec2(c.x * ratio, c.y);
	float r2 = dot(q, q);
	// Barril da câmera de corpo; o fator compensa para a borda não sair da imagem.
	float k = 0.30 * bodycam;
	float corner = 0.25 * (ratio * ratio + 1.0);
	vec2 uv = 0.5 + c * (1.0 + k * r2) / (1.0 + k * corner);
	float split = mix(0.0008, 0.0036, bodycam) * r2 + blast * 0.006;
	vec3 col;
	if (dot(motion, motion) > 0.000004) {
		col = vec3(0.0);
		float j = rand(FRAGCOORD.xy + fract(TIME)) - 0.5;
		for (int i = 0; i < 6; i++) {
			col += tap(uv + motion * ((float(i) + j) / 5.0 - 0.5), split, c) / 6.0;
		}
	} else {
		col = tap(uv, split, c);
	}
	if (blast > 0.01) {
		vec2 o = vec2(blast * 0.008, 0.0);
		col = mix(col, (textureLod(screen, uv + o, 0.0).rgb + textureLod(screen, uv - o, 0.0).rgb + textureLod(screen, uv + o.yx, 0.0).rgb + textureLod(screen, uv - o.yx, 0.0).rgb) * 0.25, min(blast * 1.5, 0.9));
		col = mix(col, vec3(dot(col, vec3(0.3, 0.59, 0.11))) * 1.15, blast * 0.6);
	}
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	// Sensor pequeno: sombra leitosa, branco cortado cedo, cor lavada e nitidez exagerada.
	if (bodycam > 0.5) {
		vec2 px = SCREEN_PIXEL_SIZE * 1.3;
		float around = dot(textureLod(screen, uv + vec2(px.x, 0.0), 0.0).rgb + textureLod(screen, uv - vec2(px.x, 0.0), 0.0).rgb
			+ textureLod(screen, uv + vec2(0.0, px.y), 0.0).rgb + textureLod(screen, uv - vec2(0.0, px.y), 0.0).rgb, vec3(0.299, 0.587, 0.114)) * 0.25;
		col += clamp(luma - around, -0.08, 0.08) * 0.8;
		col = mix(vec3(luma), col, 0.78);
		col = col * 1.08 + 0.014;
		col *= vec3(0.985, 1.0, 0.99);
	}
	float n = rand(floor(FRAGCOORD.xy / mix(1.0, 1.6, bodycam)) + fract(TIME * 7.3) * 91.0) - 0.5;
	col += n * grain * mix(0.022, 0.06, bodycam) * (1.0 - luma * 0.7);
	float vig = smoothstep(mix(0.45, 0.28, bodycam), 1.25, sqrt(r2));
	col *= 1.0 - vig * mix(0.42, 0.85, bodycam);
	// Ferido: a borda escurece para o vermelho e a cor some.
	float pulse = low * (0.8 + 0.2 * sin(TIME * 5.0));
	col = mix(col, vec3(luma) * vec3(1.0, 0.94, 0.93), low * 0.6);
	col = mix(col, col * vec3(0.55, 0.09, 0.07), clamp(smoothstep(0.25, 0.95, sqrt(r2)) * (hurt * 0.85 + pulse * 0.6), 0.0, 0.9));
	COLOR = vec4(col, 1.0);
}
