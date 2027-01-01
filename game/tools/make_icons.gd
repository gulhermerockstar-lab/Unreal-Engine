extends SceneTree
## Gera os PNG dos ícones a partir dos SVG: godot --headless --path game --script res://tools/make_icons.gd

const OUT := "res://icons/"


func _initialize() -> void:
	var back := _render("fundo")
	var front := _render("frente")
	back.save_png(OUT + "adaptativo_fundo.png")
	front.save_png(OUT + "adaptativo_frente.png")
	_render("mono").save_png(OUT + "adaptativo_mono.png")
	# O adaptativo perde as bordas no recorte do sistema; o ícone comum usa só o miolo.
	var full := _render("fundo", 1536)
	full.blend_rect(_render("frente", 1536), Rect2i(0, 0, 1536, 1536), Vector2i.ZERO)
	full = full.get_region(Rect2i(256, 256, 1024, 1024))
	full.convert(Image.FORMAT_RGB8)
	full.save_png(OUT + "icone_1024.png")
	for size: int in [256, 192]:
		var small := full.duplicate() as Image
		small.resize(size, size, Image.INTERPOLATE_LANCZOS)
		small.save_png(OUT + "icone_%d.png" % size)
	quit()


func _render(file: String, size := 432) -> Image:
	var image := Image.new()
	var error := image.load_svg_from_string(FileAccess.get_file_as_string(OUT + "src/%s.svg" % file), size / 432.0)
	assert(error == OK)
	image.convert(Image.FORMAT_RGBA8)
	return image
