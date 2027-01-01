extends SceneTree
## Carrega um caso de teste depois dos autoloads. Uso: --script este -- res://tests/x.gd

func _initialize() -> void:
	await process_frame
	var path: String = OS.get_cmdline_user_args()[0]
	var script := load(path) as GDScript
	if script == null or not script.can_instantiate():
		print("FALHA não carregou ", path)
		quit(2)
		return
	var case: Node = script.new()
	case.name = "Caso"
	root.add_child(case)
	await case.execute()
	var failures: int = case.failures
	case.free()
	# Os nós na fila de remoção saem antes de encerrar, senão viram falso vazamento.
	for i in 3:
		await process_frame
	quit(1 if failures > 0 else 0)
