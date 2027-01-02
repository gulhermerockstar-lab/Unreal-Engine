extends GameMode
## Passo a passo dos controles, com alvos de aço. Depois, tiro livre.

var _step := -1
var _from := Vector3.ZERO
var _count := 0
var _targets: Array[SteelTarget] = []
var _wait := 0.0
var _steps: Array = []


func _begin() -> void:
	var at: Transform3D = Game.world.points("objective_defesa")[0].global_transform
	Game.player.respawn(Transform3D(Basis(Vector3.UP, 0.0), at.origin + Vector3(-22, 0.05, 0.4)))
	Game.player.yaw = -PI * 0.5
	Game.player.view.infinite = true
	Game.player.view._tell_ammo()
	for spot: Vector3 in [Vector3(-10, 0, -2.5), Vector3(-6.4, 0, -6.2), Vector3(1.5, 0, 0.2), Vector3(7.5, 0, -4.5), Vector3(20.5, 0, -5.2)]:
		var target := SteelTarget.new()
		target.position = spot
		Game.world.add_child(target)
		target.look_at(Vector3(-22, 0, -2), Vector3.UP)
		target.fell.connect(func() -> void: _count += 1)
		_targets.append(target)
	var key := func(action: String) -> String: return Controls.action_label(action) if not Controls.is_touch() else "o botão"
	_steps = [
		["Ande até o meio do galpão. Use %s, %s, %s e %s." % [key.call("move_forward"), key.call("move_left"), key.call("move_back"), key.call("move_right")] if not Controls.is_touch() else "Ande com o joystick da esquerda e olhe arrastando o lado direito.",
			func() -> bool: return Game.player.global_position.distance_to(_from) > 4.0],
		["Corra com %s. O fôlego é a barra fina, embaixo." % key.call("sprint"), func() -> bool: return Game.player.sprinting],
		["Agache com %s. Assim seus passos quase não se ouvem." % key.call("crouch"), func() -> bool: return Game.player.crouched],
		["Mire com %s e derrube três alvos de aço." % key.call("aim"), func() -> bool: return _count >= 3],
		["Recarregue com %s." % key.call("reload"), func() -> bool: return Game.player.view.act == ViewModel.Act.RELOAD],
		["Troque de arma com %s." % key.call("weapon_2"), func() -> bool: return Game.player.view.current == 1],
		["Lance uma granada com %s. Segure para escolher a hora." % key.call("grenade"), func() -> bool: return Game.player.view.grenades < 2],
		["Abra uma porta com %s." % key.call("interact"), func() -> bool: return get_tree().get_nodes_in_group("doors_opened").size() > 0],
	]
	_next()


func _next() -> void:
	_step += 1
	_from = Game.player.global_position
	_count = 0
	_wait = 0.6
	if _step >= _steps.size():
		gain(XP.step * 5)
		Profile.save()
		Events.message.emit("Treinamento completo. O lugar é seu para praticar.", 4.0)
		Events.objective_changed.emit("Tiro livre. Os alvos levantam sozinhos. Saia pela pausa.", null)
		return
	Events.objective_changed.emit(_steps[_step][0], null)


func _tick(delta: float) -> void:
	_wait -= delta
	if Game.player.view.grenades < 2 and (_step > 6 or _step >= _steps.size()):
		Game.player.view.grenades = 2
	if _step < _steps.size() and _wait <= 0.0 and _steps[_step][1].call():
		gain(XP.step)
		Sfx.ui("objective")
		_next()


func _died(victim: Node, _info: DamageInfo) -> void:
	come_back(victim, 2.0)


func status() -> Dictionary:
	return {"middle": "%d de %d" % [_step + 1, _steps.size()] if _step < _steps.size() else "Tiro livre"}
