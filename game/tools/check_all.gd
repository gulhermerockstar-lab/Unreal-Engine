extends Node
## Compila tudo, com os autoloads no ar. Roda como cena: res://tools/check_all.tscn
func _ready() -> void:
	var bad := 0
	for path in _files("res://"):
		var r := load(path)
		if r == null or r is GDScript and not r.can_instantiate() and not r.is_abstract():
			bad += 1
			print("> falhou: ", path)
	print("> scripts com erro: %d" % bad)
	get_tree().quit(mini(bad, 1))

func _files(folder: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() == "gd":
			found.append(folder.path_join(file))
	for child in DirAccess.get_directories_at(folder):
		if not child.begins_with(".") and child not in ["tests", "tools"]:
			found.append_array(_files(folder.path_join(child)))
	return found
