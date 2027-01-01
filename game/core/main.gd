extends Node
## Raiz. Argumentos após "--": --start map=industrial mode=deathmatch bots=8

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.setup(self)
	var args := OS.get_cmdline_user_args()
	if "--start" in args:
		var config := {}
		for arg in args:
			var pair := arg.split("=")
			if pair.size() == 2:
				config[pair[0]] = int(pair[1]) if pair[1].is_valid_int() else pair[1]
		Game.start(config)
	else:
		Game.to_menu()
