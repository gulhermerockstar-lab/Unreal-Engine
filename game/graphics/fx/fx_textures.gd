class_name FxTextures
extends RefCounted
## Texturas dos efeitos, desenhadas uma vez na abertura.

static func smoke(seed_value: int, side := 128) -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.022
	noise.fractal_octaves = 5
	return _paint(side, func(p: Vector2, x: int, y: int) -> Color:
		var n := noise.get_noise_2d(x, y)
		var a := clampf(1.0 - p.length() * (1.12 - n * 0.9), 0.0, 1.0)
		var lit := clampf(0.74 + n * 0.7 - p.y * 0.2, 0.0, 1.0)
		return Color(lit, lit, lit, smoothstep(0.0, 0.85, a) * (0.7 + n * 0.5)))


static func flash() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.frequency = 1.1
	return _paint(128, func(p: Vector2, _x: int, _y: int) -> Color:
		var d := p.length()
		var ray := noise.get_noise_1d(p.angle() * 3.0) * 0.5 + 0.5
		var a := pow(clampf(1.0 - d / (0.3 + ray * 0.7), 0.0, 1.0), 1.5)
		return Color(1.0, 0.62 + a * 0.38, 0.24 + a * 0.7, a))


static func spark() -> ImageTexture:
	return _paint(32, func(p: Vector2, _x: int, _y: int) -> Color:
		return Color(1, 1, 1, pow(clampf(1.0 - Vector2(p.x * 2.5, p.y).length(), 0.0, 1.0), 1.3)))


static func chip() -> ImageTexture:
	return _paint(32, func(p: Vector2, _x: int, _y: int) -> Color:
		return Color(1, 1, 1, 1.0 if absf(p.x) * 1.2 + absf(p.y + p.x * 0.4) < 0.7 else 0.0))


## Furo de bala: miolo escuro, borda lascada e pó em volta.
static func hole() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.9
	var fine := FastNoiseLite.new()
	fine.frequency = 0.11
	return _paint(128, func(p: Vector2, x: int, y: int) -> Color:
		var d := p.length()
		var edge := 0.34 + noise.get_noise_1d(p.angle() * 2.4) * 0.22
		if d < 0.15:
			return Color(0.02, 0.02, 0.02, 1.0)
		if d < edge:
			var t := (d - 0.15) / maxf(edge - 0.15, 0.01)
			var tone := 0.25 + t * 0.8 + fine.get_noise_2d(x, y) * 0.35
			return Color(tone, tone, tone, 0.95)
		var dust := clampf(1.0 - (d - edge) / 0.5, 0.0, 1.0)
		return Color(0.2, 0.2, 0.2, dust * dust * 0.4 * (0.7 + fine.get_noise_2d(x, y))))


static func _paint(side: int, pixel: Callable) -> ImageTexture:
	var image := Image.create(side, side, false, Image.FORMAT_RGBA8)
	for y in side:
		for x in side:
			image.set_pixel(x, y, pixel.call(Vector2(x + 0.5, y + 0.5) / side * 2.0 - Vector2.ONE, x, y))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
