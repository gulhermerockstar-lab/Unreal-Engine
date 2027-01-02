extends "res://tests/lib/caso.gd"
## O jogador de verdade, com as ações de entrada: anda, pula, agacha, atira, recarrega, lança, cai e volta.


func run() -> void:
	Settings.reset()
	await play({"mode": "training"})
	var me: Player = Game.player
	await seconds(1.0)
	var from := me.global_position
	await hold("move_forward", 1.5)
	check(me.global_position.distance_to(from) > 3.0, "anda: %.1f m" % me.global_position.distance_to(from))
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await seconds(0.8)
	check(me.sprinting, "corre")
	var pace := Vector2(me.velocity.x, me.velocity.z).length()
	check(pace > 4.5, "corre mais rápido: %.1f m/s" % pace)
	check(me.stamina < 100.0, "correr gasta fôlego")
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await seconds(1.5)
	var ground := me.global_position.y
	await hold("jump", 0.1)
	var top := ground
	for i in 30:
		await get_tree().physics_frame
		top = maxf(top, me.global_position.y)
	check(top > ground + 0.5, "pula: %.2f m" % (top - ground))
	await seconds(0.8)
	check(Settings.value("toggle_crouch"), "de fábrica, agachar alterna")
	await hold("crouch", 0.5)
	check(me.crouched, "agacha")
	await hold("crouch", 0.1)
	await seconds(0.8)
	check(not me.crouched, "levanta")
	var view := me.view
	view.infinite = false
	var full := ammo(me)
	await hold("fire", 0.5)
	await seconds(0.1)
	check(ammo(me) < full - 2, "a carabina dispara em rajada: %d para %d" % [full, ammo(me)])
	await hold("reload", 0.1)
	check(view.act == ViewModel.Act.RELOAD, "recarrega")
	check(await until(func() -> bool: return view.act == ViewModel.Act.READY, 6.0), "termina de recarregar")
	check(ammo(me) >= full - 1, "o carregador volta cheio: %d" % ammo(me))
	await hold("aim", 0.05)
	Input.action_press("aim")
	await seconds(0.8)
	check(view.ads > 0.99, "mira")
	Input.action_release("aim")
	await seconds(0.6)
	await hold("weapon_2", 0.1)
	check(await until(func() -> bool: return view.current == 1 and view.act == ViewModel.Act.READY, 4.0), "troca para a pistola")
	var before := view.grenades
	var blasts := [0]
	Events.explosion.connect(func(_at: Vector3, _r: float) -> void: blasts[0] += 1)
	await hold("grenade", 0.3)
	check(await until(func() -> bool: return blasts[0] > 0, 8.0), "a granada explode")
	check(view.grenades == before - 1, "gasta uma granada")
	await seconds(1.5)
	me.health = 100.0
	var hurt := DamageInfo.new()
	hurt.amount = 40.0
	hurt.position = me.global_position
	me.take_damage(hurt)
	check(is_equal_approx(me.health, 60.0) or me.health < 70.0, "perde vida: %d" % me.health)
	kill(me, null)
	check(not me.alive, "cai")
	check(await until(func() -> bool: return me.alive, 6.0), "volta ao jogo")
	check(me.health > 99.0, "volta com a vida cheia")
	await door(me)


func ammo(me: Player) -> int:
	return int(me.view.slots[me.view.current].mag)


func hold(action: String, time: float) -> void:
	Input.action_press(action)
	await seconds(time)
	Input.action_release(action)
	await seconds(0.05)


func door(me: Player) -> void:
	var doors := Game.world.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Door)
	check(doors.size() > 3, "o mapa tem portas: %d" % doors.size())
	var opened := 0
	for node: Door in doors:
		var was: bool = node.is_open
		node.interact(me)
		await seconds(0.2)
		opened += int(node.is_open != was)
	check(opened >= doors.size() - 1, "as portas abrem: %d de %d" % [opened, doors.size()])
