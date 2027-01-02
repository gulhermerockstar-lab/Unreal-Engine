extends Node
## Foto das telas: -- page=home|play|missions|loadout|settings|keys|career|credits|hud|pause|result|touch|editor mode=... at=segundos

func _ready() -> void:
	var opts := {"page": "home", "mode": "team_deathmatch"}
	for arg in OS.get_cmdline_user_args():
		var bits := arg.split("=")
		if bits.size() == 2:
			opts[bits[0]] = bits[1]
	Settings.change("quality", opts.get("quality", "medio"))
	Game.setup(self)
	if opts.page in ["touch", "editor"]:
		Settings.change("touch_controls", "on")
	if opts.page in ["hud", "pause", "result", "touch"]:
		Game.start({"mode": opts.mode, "map": "industrial", "bots": 9, "difficulty": 1, "mission": opts.get("mission", "chegada")})
		while Game.state != Game.State.PLAYING:
			await get_tree().process_frame
		print("> jogando no quadro ", Engine.get_frames_drawn())
		if opts.page == "pause":
			get_node("Hud")._pause()
		elif opts.page == "result":
			Game.mode.kills = 14
			Game.mode.end(true)
		return
	Game.to_menu()
	var menu: Node = get_child(get_child_count() - 1)
	await get_tree().process_frame
	match opts.page:
		"play": menu.show_play()
		"missions":
			menu._last.mode = "campaign"
			menu.show_play()
		"loadout": menu.show_loadout()
		"settings": menu.show_settings()
		"keys":
			menu.show_settings()
			menu._settings._show_tab(3)
		"career": menu.show_career()
		"credits": menu.show_credits()
		"editor": menu.add_child(TouchEditor.new())
