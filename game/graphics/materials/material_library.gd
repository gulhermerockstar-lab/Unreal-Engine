class_name MaterialLibrary
extends RefCounted
## Biblioteca de materiais PBR em metros. Um material por nome (e por cor), para juntar desenhos.

const DIR := "res://assets/textures/%s/%s.%s"
const EXTENSIONS := ["webp", "jpg", "png", "ktx2"]
## metros: lado da textura no mundo. pocas: 0 a 1. cor: usada se a textura faltar.
const SPECS := {
	"concrete": {"metros": 2.6, "cor": "8a8782", "quebra": 1, "poros": 0.75, "macro": 0.7},
	"concrete_floor": {"metros": 3.0, "cor": "77756f", "quebra": 1, "poros": 0.7, "pocas": 0.9, "macro": 0.75},
	"asphalt_wet": {"metros": 2.4, "cor": "3b3b3c", "quebra": 1, "poros": 0.55, "pocas": 1.0, "macro": 0.6},
	"asphalt": {"textura": "asphalt_wet", "metros": 2.4, "cor": "3b3b3c", "quebra": 1, "poros": 0.55, "pocas": 0.8, "macro": 0.6},
	"brick": {"metros": 1.6, "cor": "7d5344", "poros": 0.7, "macro": 0.65},
	"plaster": {"metros": 2.8, "cor": "a8a397", "quebra": 1, "poros": 0.6, "macro": 0.7},
	"metal_painted": {"metros": 2.0, "cor": "8b9192", "quebra": 1, "poros": 0.1, "macro": 0.5},
	"metal_rust": {"metros": 1.8, "cor": "6e4630", "quebra": 1, "poros": 0.45, "macro": 0.6},
	"metal_bare": {"metros": 1.6, "cor": "7c7f82", "quebra": 1, "poros": 0.1, "macro": 0.4},
	"metal_floor": {"metros": 1.0, "cor": "6a6c6e", "poros": 0.1, "pocas": 0.3, "macro": 0.5},
	"corrugated": {"metros": 2.0, "cor": "7f8789", "poros": 0.15, "macro": 0.6},
	"wood": {"metros": 1.4, "cor": "7a5c3f", "poros": 0.65, "macro": 0.45},
	"planks": {"metros": 1.8, "cor": "6f5a45", "poros": 0.65, "pocas": 0.2, "macro": 0.55},
	"plywood": {"metros": 2.4, "cor": "a07f55", "poros": 0.6, "macro": 0.4},
	"tiles": {"metros": 1.2, "cor": "b0b1aa", "poros": 0.15, "pocas": 0.4, "macro": 0.5},
	"dirt": {"metros": 2.4, "cor": "5a4836", "quebra": 1, "poros": 0.8, "pocas": 0.9, "macro": 0.6},
	"grass": {"metros": 2.0, "cor": "4a5630", "quebra": 1, "poros": 0.35, "pocas": 0.15, "macro": 0.7},
	"gravel": {"metros": 1.6, "cor": "77736b", "quebra": 1, "poros": 0.65, "pocas": 0.6, "macro": 0.55},
	"rock": {"metros": 3.0, "cor": "716d66", "quebra": 1, "poros": 0.6, "macro": 0.6},
	"rubber": {"metros": 0.8, "cor": "1d1d1e", "quebra": 1, "poros": 0.2, "macro": 0.3},
	"roof": {"metros": 2.2, "cor": "4c4b4a", "quebra": 1, "poros": 0.6, "pocas": 0.8, "macro": 0.6},
	"fabric": {"metros": 0.7, "cor": "6c6650", "poros": 0.7, "macro": 0.4},
	"cardboard": {"metros": 1.0, "cor": "9a7a52", "quebra": 1, "poros": 0.8, "macro": 0.4},
	"bark": {"metros": 1.2, "cor": "54473a", "poros": 0.6, "macro": 0.5},
}
const ALIASES := {
	"metal": "metal_painted", "rust": "metal_rust", "steel": "metal_bare", "metal_galvanized": "metal_bare",
	"concrete_wall": "concrete", "floor": "concrete_floor", "stone": "rock", "mud": "dirt", "sand": "dirt",
	"tile": "tiles", "ceramic": "tiles", "sandbag": "fabric", "canvas": "fabric", "metal_grate": "metal_floor",
	"corrugated_metal": "corrugated", "ceiling": "plaster", "paint": "plaster", "plastic": "metal_painted",
}

var _cache := {}
var _shared := {}   # parâmetros comuns a todos (chuva, mapa de cobertura, sombra interna)
var _lite := false
var _warned := {}


## id aceita cor: "metal_painted#8a2f1e". moving: projeta no objeto, para o que se mexe.
func get_material(id: String, moving := false) -> Material:
	var key := id + ("@" if moving else "")
	if _cache.has(key):
		return _cache[key]
	var parts := id.split("#")
	var base: String = ALIASES.get(parts[0], parts[0])
	var made: Material
	if base == "glass":
		made = _glass(Color(parts[1]) if parts.size() > 1 else Color(0.62, 0.7, 0.68))
	else:
		if not SPECS.has(base):
			if not _warned.has(base):
				_warned[base] = true
				push_warning("Material desconhecido: %s (usando concrete)" % base)
			base = "concrete"
		made = _surface(base, Color(parts[1]) if parts.size() > 1 else Color.WHITE, moving)
	made.resource_name = id
	_cache[key] = made
	return made


func set_shared(param: StringName, value: Variant) -> void:
	_shared[param] = value
	for made: Material in _cache.values():
		if made is ShaderMaterial:
			made.set_shader_parameter(param, value)


## Perfis baixos trocam o shader sem trocar o material que as malhas já usam.
func set_lite(on: bool) -> void:
	if on == _lite:
		return
	_lite = on
	for made: Material in _cache.values():
		if made is ShaderMaterial and made.has_meta("moving"):
			(made as ShaderMaterial).shader = _shader(made.get_meta("moving"))


func _shader(moving: bool) -> Shader:
	return load("res://graphics/shaders/surface%s%s.gdshader" % ["_local" if moving else "", "_lite" if _lite else ""])


func _surface(base: String, color: Color, moving: bool) -> ShaderMaterial:
	var spec: Dictionary = SPECS[base]
	var folder: String = spec.get("textura", base)
	var made := ShaderMaterial.new()
	made.shader = _shader(moving)
	made.set_meta("moving", moving)
	var albedo := texture(folder, "albedo")
	if albedo:
		made.set_shader_parameter("albedo_tex", albedo)
		made.set_shader_parameter("normal_tex", texture(folder, "normal"))
		made.set_shader_parameter("orm_tex", texture(folder, "orm"))
	else:
		color *= Color(spec.cor)
	made.set_shader_parameter("macro_tex", texture("_macro", "macro"))
	made.set_shader_parameter("tint", color)
	made.set_shader_parameter("meters", spec.metros)
	made.set_shader_parameter("break_tiles", float(spec.get("quebra", 0)))
	made.set_shader_parameter("porosity", spec.poros)
	made.set_shader_parameter("puddles", spec.get("pocas", 0.0))
	made.set_shader_parameter("macro_strength", spec.macro)
	for param: StringName in _shared:
		made.set_shader_parameter(param, _shared[param])
	return made


func _glass(color: Color) -> Material:
	var made := StandardMaterial3D.new()
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	made.albedo_color = Color(color, 0.16)
	made.roughness = 0.06
	made.metallic_specular = 0.7
	made.cull_mode = BaseMaterial3D.CULL_DISABLED
	return made


static func texture(folder: String, map: String) -> Texture2D:
	for extension: String in EXTENSIONS:
		var path := DIR % [folder, map, extension]
		if ResourceLoader.exists(path):
			return load(path)
	return null
