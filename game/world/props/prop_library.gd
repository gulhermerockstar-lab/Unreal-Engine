class_name PropLibrary
extends RefCounted
## Adereços heroicos: o .glb do Pagespool quando existe, senão o mesmo roteiro montado em código.
## Nome com variante de cor: "car#4a5a68".

const PALETTE := {
	"yellow": "metal_painted#c08a22", "green": "metal_painted#5f7b69", "grey": "metal_painted#a4a9a8",
	"dark": "metal_painted#45494c", "steel": "metal_bare", "rust": "metal_rust", "blue": "metal_painted#47647c",
	"rubber": "rubber", "planks": "planks", "plywood": "plywood", "white": "plaster#cfcabb",
	"black": "rubber:c8c8c8", "glass": "glass", "cloth": "fabric:8a929c", "paper": "paper", "screen": "screen",
	"red": "metal_painted#8f2a20", "amber": "metal_painted#c08a22", "cardboard": "cardboard",
	"body": "metal_painted#47647c", "drum": "metal_painted#47647c",
}

static var _cache := {}


static func build(id: String, keep_parts := false) -> MeshKit:
	var kit: MeshKit = (load("res://world/props/models/%s.gd" % id.get_slice("#", 0)) as GDScript).new()
	kit.palette = PALETTE.duplicate()
	if "#" in id:
		kit.palette["body"] = "metal_painted#" + id.get_slice("#", 1)
		kit.palette["drum"] = kit.palette["body"]
	kit.rng.seed = id.hash()
	kit.keep_parts = keep_parts
	kit.call("build")
	return kit


## {mesh, mats}; mats vazio quer dizer que a malha já traz seus materiais.
static func mesh(id: String) -> Dictionary:
	if not _cache.has(id):
		_cache[id] = _from_model(id) if Assets.has_model(id.get_slice("#", 0)) and not "#" in id else build(id).to_mesh()
	return _cache[id]


static func _from_model(id: String) -> Dictionary:
	var root := Assets.model(id)
	var joined := SurfaceTool.new()
	var out := ArrayMesh.new()
	for child: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var place := Transform3D.IDENTITY
		var up: Node = child
		while up != root and up is Node3D:
			place = (up as Node3D).transform * place
			up = up.get_parent()
		for s in child.mesh.get_surface_count():
			joined.clear()
			joined.append_from(child.mesh, s, place)
			joined.set_material(child.mesh.surface_get_material(s))
			joined.commit(out)
	root.free()
	return {"mesh": out, "mats": PackedStringArray()}
