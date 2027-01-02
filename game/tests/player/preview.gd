extends Node3D
## Vitrine de armas em primeira pessoa e de combatentes.
## -- gun=ar_m7 pose=hip|ads|reload|run|melee|throw t=0.5   |   who=1 act=aim|walk|run|crouch|reload|dead
var _args := {}

class FakeBot extends Bot:
	func _ready() -> void:
		pass
	func _exit_tree() -> void:
		pass
	func _physics_process(_d: float) -> void:
		pass

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if "=" in arg:
			_args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	Settings._values.quality = _args.get("quality", "medio")
	Settings._values.bodycam = false
	Graphics._choose()
	add_child(Graphics.make_environment(_args.get("env", "overcast")))
	var ground := StaticBody3D.new()
	ground.add_child(Things.box_shape(Vector3(60, 1, 60), Vector3(0, -0.5, 0)))
	ground.add_child(Things.box_mesh(Vector3(60, 1, 60), Vector3(0, -0.5, 0), "concrete_floor"))
	ground.add_child(Things.box_mesh(Vector3(20, 5, 0.3), Vector3(0, 2.5, -7), "brick"))
	add_child(ground)
	if _args.has("who"):
		_people()
		return
	if _args.has("pieces"):
		Profile.data.loadout.attachments = {_args.gun: str_to_var(_args.pieces)}
	Profile.data.look.camo = int(_args.get("camo", "0"))
	Profile.data.loadout.primary = _args.get("gun", "ar_m7")
	Game.state = Game.State.PLAYING
	var player: Player = load("res://player/player.tscn").instantiate()
	add_child(player)
	if _args.get("gun") == "pistol_p9":
		player.view._draw(1)
	await get_tree().process_frame
	_hold(player)

func _hold(player: Player) -> void:
	while true:
		var view := player.view
		view.act = ViewModel.Act.READY
		match _args.get("pose", "hip"):
			"ads": Input.action_press("aim")
			"run": view._run = 1.0; player.sprinting = true
			"reload": view.act = ViewModel.Act.RELOAD; view._t = float(_args.t); view._length = 999.0; view._empty_reload = true
			"cycle": view.act = ViewModel.Act.CYCLE; view._t = float(_args.t); view._length = 999.0
			"melee": view.act = ViewModel.Act.MELEE; view._t = float(_args.t); view._length = 999.0; if not view._tool: view._hold_tool("knife")
			"throw": view.act = ViewModel.Act.THROW; view._t = float(_args.t); view._length = 999.0; view._done["go"] = true; if not view._tool: view._hold_tool("frag")
		await get_tree().process_frame

func _people() -> void:
	var camera := Camera3D.new()
	camera.fov = 45
	add_child(camera)
	var near := float(_args.get("near", "4.9"))
	camera.look_at_from_position(Vector3(0.0, 1.35, near), Vector3(0, 1.3 if near < 3.0 else 0.95, 0))
	camera.make_current()
	var hub := AiHub.of(self)
	var acts := ["aim", "walk", "run", "crouch", "reload", "throw", "idle", "dead"]
	if _args.has("act"):
		acts = str(_args.act).split(",")
	for i in acts.size():
		var bot := FakeBot.new()
		bot.hub = hub
		bot.difficulty = 1
		bot.setup({"model": ["hostile_rifleman", "friendly_operator", "hostile_heavy"][i % 3]})
		bot.weapon = WeaponCatalog.get_weapon(["ar_m7", "smg_k5", "lmg_6", "ar_m7", "ar_m7", "sg_12", "pistol_p9", "ar_m7"][i % 8])
		bot.position = Vector3((i - (acts.size() - 1) * 0.5) * 0.95, 0, 0)
		bot.rotation.y = PI + float(_args.get("yaw", "-0.6"))
		add_child(bot)
		bot.motor = BotMotor.new(bot)
		bot.gun = BotGun.new(bot)
		bot._make_body()
		bot.look_dir = -bot.global_basis.z
		bot.gun.aim_dir = bot.look_dir
		bot.viewer_distance = 1.0
		var act: String = acts[i]
		if act in ["aim", "crouch", "reload", "throw", "dead"]: bot.gun.raised = true
		if act == "walk": bot.velocity = bot.look_dir * 1.6
		if act == "run": bot.velocity = bot.look_dir * 5.2
		if act == "crouch": bot.crouch_ratio = 1.0
		for k in 47: bot.body.tick(1.0 / 60.0)
		if act in ["reload", "throw"]:
			bot.body.play(act, 2.0)
			for k in 50: bot.body.tick(1.0 / 60.0)
		if _args.has("dump"): print("> ", act, " ", bot.global_position, " ", bot.body._points, " gun ", bot.body.gun.transform)
		if act == "dead":
			var info := DamageInfo.new()
			info.direction = Vector3(0.3, 0, -1).normalized()
			info.position = bot.aim_point()
			info.impulse = 5.0
			bot.body.die(info, Vector3.ZERO)
