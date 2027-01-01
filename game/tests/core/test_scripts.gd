extends "res://tests/lib/caso.gd"
## Carrega todo script e cena do projeto: acha erro também no que nenhum outro teste usa.


func run() -> void:
	var total := 0
	for path in _files("res://"):
		total += 1
		var resource := load(path)
		if resource == null or (resource is GDScript and not resource.can_instantiate() and not resource.is_abstract()):
			check(false, "carrega " + path)
	check(total > 10, "%d scripts e cenas carregados" % total)
	for id: String in Game.MAPS:
		check(ResourceLoader.exists(Game.MAPS[id].scene), "existe a cena do mapa " + id)
	for id: String in Game.MODES:
		check(ResourceLoader.exists(Game.MODES[id].script), "existe o modo " + id)


func _files(folder: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() in ["gd", "tscn"]:
			found.append(folder.path_join(file))
	for child in DirAccess.get_directories_at(folder):
		if not child.begins_with(".") and child not in ["tests", "tools"]:
			found.append_array(_files(folder.path_join(child)))
	return found
