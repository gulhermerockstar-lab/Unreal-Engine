class_name Assets
extends RefCounted
## Modelos importados, com cache.

static var _cache := {}


static func has_model(id: String) -> bool:
	return ResourceLoader.exists("res://assets/models/%s.glb" % id)


static func model(id: String) -> Node3D:
	if not _cache.has(id):
		_cache[id] = load("res://assets/models/%s.glb" % id) if has_model(id) else null
	return (_cache[id] as PackedScene).instantiate() if _cache[id] else null
