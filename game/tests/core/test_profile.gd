extends "res://tests/lib/caso.gd"
# erros esperados: Parse JSON failed|parse_json|core/io/json
## Gravação do perfil: ida e volta, arquivo estragado, cópia reserva e formato antigo.

const Perfil := preload("res://core/profile.gd")


func run() -> void:
	var path: String = Perfil.PATH
	_wipe(path)
	var first := _open()
	check(first.data == Perfil._fresh(), "sem arquivo, começa do zero")
	first.add_xp(600)
	first.add_stat("kills", 7)
	first.data.loadout.primary = "smg_teste"
	first.save()
	first.free()

	var second := _open()
	check(int(second.data.xp) == 600, "a experiência volta do arquivo")
	check(int(second.data.stats.kills) == 7, "as estatísticas voltam")
	check(second.data.loadout.primary == "smg_teste", "o equipamento volta")
	check(second.level() == 2, "600 de experiência é nível 2")
	second.add_xp(10)
	second.save()
	second.free()
	check(FileAccess.file_exists(path + ".bak"), "a gravação anterior fica de reserva")
	check(not FileAccess.file_exists(path + ".tmp"), "não sobra arquivo temporário")

	_write(path, "{\"xp\": 99, \"stats\": {")
	var third := _open()
	check(int(third.data.xp) == 600, "arquivo cortado ao meio: usa a reserva")
	third.free()

	_write(path, "")
	_write(path + ".bak", "lixo")
	var fourth := _open()
	check(fourth.data == Perfil._fresh(), "os dois estragados: começa do zero sem travar")
	fourth.free()

	# Versão antiga: sem chaves novas, com tipos trocados e com uma chave que não existe mais.
	_wipe(path)
	_write(path, JSON.stringify({"xp": 1500.0, "name": 12, "stats": {"kills": 3, "seconds": "x"}, "velho": true}))
	var fifth := _open()
	check(fifth.data.xp is int and fifth.data.xp == 1500, "migração: mantém a experiência")
	check(fifth.data.name == "Operador", "migração: tipo errado volta ao padrão")
	check(fifth.data.stats.kills == 3 and fifth.data.stats.deaths == 0, "migração: completa as estatísticas")
	check(fifth.data.stats.seconds == 0.0, "migração: estatística inválida volta ao padrão")
	check(fifth.data.campaign.done is Array and fifth.data.loadout.has("primary"), "migração: ganha os campos novos")
	fifth.free()
	_wipe(path)


func _open() -> Node:
	var profile: Node = Perfil.new()
	add_child(profile)
	return profile


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _wipe(path: String) -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
