extends Node
## Progresso do jogador: nível, estatísticas, equipamento e campanha.

const PATH := "user://profile.json"

signal changed
signal leveled_up(level: int)

var data := _fresh()
var _dirty := false


static func _fresh() -> Dictionary:
	return {
		"version": 1, "name": "Operador", "xp": 0,
		"stats": {"kills": 0, "deaths": 0, "headshots": 0, "shots": 0, "hits": 0,
			"matches": 0, "wins": 0, "seconds": 0.0, "best_wave": 0},
		"loadout": {"primary": "ar_m7", "secondary": "pistol_p9", "attachments": {}},
		"look": {"gloves": 0, "sleeves": 0, "camo": 0},
		"campaign": {"done": []},
	}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# O arquivo novo só troca o antigo depois de completo; se sobrou um, o antigo ainda vale.
	for path: String in [PATH, PATH + ".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if read is Dictionary:
			_merge(data, read)
			break
	var timer := Timer.new()
	timer.wait_time = 15.0
	timer.autostart = true
	timer.timeout.connect(func() -> void:
		if _dirty:
			save())
	add_child(timer)


static func _merge(into: Dictionary, from: Dictionary) -> void:
	for key: String in from:
		if into.get(key) is Dictionary and from[key] is Dictionary:
			_merge(into[key], from[key])
		elif not into.has(key) or typeof(into[key]) == typeof(from[key]):
			into[key] = from[key]
		elif into[key] is int and from[key] is float:
			into[key] = int(from[key])


static func xp_for_level(level: int) -> int:
	return 250 * (level - 1) * level


func level() -> int:
	var result := 1
	while result < 60 and int(data.xp) >= xp_for_level(result + 1):
		result += 1
	return result


func add_xp(amount: int) -> void:
	var before := level()
	data.xp = int(data.xp) + amount
	touch()
	if level() > before:
		leveled_up.emit(level())


func add_stat(key: String, amount: float = 1.0) -> void:
	data.stats[key] = data.stats.get(key, 0) + amount
	_dirty = true


func touch() -> void:
	_dirty = true
	changed.emit()


func save() -> void:
	_dirty = false
	var file := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if file == null:
		push_warning("perfil não foi salvo: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	var dir := DirAccess.open("user://")
	if dir.file_exists(PATH):
		dir.rename(PATH, PATH + ".bak")
	dir.rename(PATH + ".tmp", PATH)


func _notification(what: int) -> void:
	if _dirty and what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED]:
		save()
