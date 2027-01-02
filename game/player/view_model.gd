class_name ViewModel
extends Node3D
## Armas em primeira pessoa: mãos, mira, tiro, recuo, recarga em etapas, troca, faca e granada.

enum Act { READY, DRAW, HOLSTER, RELOAD, MELEE, THROW, INSPECT, CYCLE }

const HIP := Vector3(0.098, -0.188, -0.315)
const RIGHT_ELBOW := Vector3(0.30, -0.46, 0.16)
const LEFT_ELBOW := Vector3(-0.30, -0.46, 0.06)
const CASINGS := 14
const CASING := {"rifle": [0.0045, 0.040], "smg": [0.0048, 0.019], "pistol": [0.0048, 0.019], "sniper": [0.006, 0.058], "lmg": [0.0052, 0.046], "shotgun": [0.010, 0.060]}

var player: Player
## [{id, data, pieces, mag, reserve, model}]
var slots: Array[Dictionary] = []
var current := 0
var grenades := 2
var infinite := false          # treino: a reserva não acaba
var ads := 0.0
var act := Act.DRAW
var _t := 0.0                  # 0 a 1 dentro da ação
var _length := 1.0
var _next_slot := -1
var _next_shot := 0.0
var _clock := 0.0
var _rig := Node3D.new()
var _gun: Node3D
var _right: Node3D
var _left: Node3D
var _right_arm: Node3D
var _left_arm: Node3D
var _tool: Node3D              # faca ou granada na mão
var _tool_hand: Node3D
var _flash := Node3D.new()
var _grips := {}
var _rest := {}                # posições de repouso das peças móveis
var _recoil := Vector3.ZERO
var _recoil_speed := Vector3.ZERO
var _turn := Vector3.ZERO
var _turn_speed := Vector3.ZERO
var _sway := Vector2.ZERO
var _bolt := 0.0
var _run := 0.0
var _wall := 0.0
var _reach := 0.0
var _empty_reload := false
var _done := {}                # sons já tocados nesta ação
var _heat := 0.0               # rajada longa abre o espalhamento
var _casings: Array[Dictionary] = []
var _next_casing := 0
var _cooking := false
var _trigger_was := false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_rig)
	add_child(_flash)
	_right = HandModels.hand(false, 0.0165, Profile.data.look, true)
	_left = HandModels.hand(true, 0.0255, Profile.data.look, false, true)
	_right_arm = HandModels.forearm(Profile.data.look)
	_left_arm = HandModels.forearm(Profile.data.look)
	for part: Node3D in [_right, _left, _right_arm, _left_arm]:
		_rig.add_child(part)
	_tool_hand = HandModels.hand(false, 0.014, Profile.data.look)
	_tool_hand.visible = false
	_rig.add_child(_tool_hand)
	_make_casings()
	if slots.is_empty():
		equip_loadout()


func equip_loadout() -> void:
	var loadout: Dictionary = Profile.data.loadout
	equip([loadout.primary, loadout.secondary])


func equip(ids: Array) -> void:
	for slot in slots:
		(slot.model as Node3D).queue_free()
	slots.clear()
	for id: String in ids:
		var pieces := WeaponCatalog.equipped_attachments(id)
		var data := WeaponCatalog.with_attachments(id, pieces)
		var model := WeaponModels.build(id, pieces, int(Profile.data.look.camo), true)
		model.visible = false
		_rig.add_child(model)
		slots.append({"id": id, "data": data, "pieces": pieces, "mag": data.mag_size, "reserve": data.reserve, "model": model})
	grenades = 2
	current = 0
	_draw(0)


func data() -> WeaponData:
	return slots[current].data


func put_away() -> void:
	visible = false
	act = Act.HOLSTER
	_cooking = false
	player.scoped = false


func resupply() -> bool:
	var used := false
	for slot in slots:
		var most: int = slot.data.reserve
		if slot.reserve < most:
			slot.reserve = most
			used = true
	if grenades < 2:
		grenades = 2
		used = true
	_tell_ammo()
	return used


func weight() -> float:
	return {"lmg": 0.84, "sniper": 0.91, "pistol": 1.05, "smg": 1.04}.get(data().kind, 1.0)


func blocks_sprint() -> bool:
	return act in [Act.THROW, Act.MELEE] or _clock < _next_shot and Input.is_action_pressed("fire")


func reach_out() -> void:
	_reach = 1.0


func _tell_ammo() -> void:
	var slot := slots[current]
	Events.ammo_changed.emit(slot.mag, -1 if infinite else slot.reserve)


# --- Ações ---

func _start(what: Act, seconds: float) -> void:
	act = what
	_t = 0.0
	_length = maxf(seconds, 0.05)
	_done.clear()


func _draw(index: int) -> void:
	current = index
	for i in slots.size():
		(slots[i].model as Node3D).visible = i == index
	visible = true
	_gun = slots[index].model
	_rest.clear()
	for part: String in ["bolt", "mag", "charging", "pump", "slide", "cover", "trigger"]:
		if _gun.has_node(part):
			_rest[part] = (_gun.get_node(part) as Node3D).transform
	_set_grips()
	_start(Act.DRAW, 0.42 if data().kind == "pistol" else 0.58)
	Sfx.play("aim", -8.0, 0.8)
	Events.weapon_changed.emit(data())
	_tell_ammo()


func select(index: int) -> void:
	if index == current or index < 0 or index >= slots.size() or act in [Act.THROW, Act.HOLSTER]:
		return
	_next_slot = index
	player.aiming = false
	_start(Act.HOLSTER, 0.24)


func reload() -> void:
	var slot := slots[current]
	if act != Act.READY or slot.mag >= slot.data.mag_size or (slot.reserve <= 0 and not infinite):
		return
	_empty_reload = slot.mag == 0
	player.aiming = false if data().kind in ["sniper", "shotgun"] else player.aiming
	var seconds: float = slot.data.reload_time * (1.0 if _empty_reload or data().kind == "shotgun" else 0.86)
	_start(Act.RELOAD, seconds)
	Events.noise_made.emit(player.global_position, 8.0, player, "reload")


func _finish_reload() -> void:
	var slot := slots[current]
	var need: int = slot.data.mag_size - slot.mag
	if data().kind == "shotgun":
		need = 1
	var got := need if infinite else mini(need, slot.reserve)
	slot.mag += got
	if not infinite:
		slot.reserve -= got
	_tell_ammo()
	act = Act.READY
	if data().kind == "shotgun":
		# Cartucho a cartucho; atirar interrompe.
		if slot.mag < slot.data.mag_size and (slot.reserve > 0 or infinite) and not Input.is_action_pressed("fire"):
			reload()
		elif _empty_reload:
			_start(Act.CYCLE, 0.5)


func _melee() -> void:
	_start(Act.MELEE, 0.62)
	player.aiming = false
	_hold_tool("knife")
	Sfx.play("melee", -4.0)


func _strike() -> void:
	var eye := player.eye_position()
	var knife := WeaponCatalog.get_weapon("knife")
	var space := player.get_world_3d().direct_space_state
	var best := {}
	# Três raios: a faca perdoa um pouco a mira.
	for side: float in [0.0, -0.14, 0.14]:
		var dir := (player.aim_basis() * Vector3(side, 0, -1)).normalized()
		var query := PhysicsRayQueryParameters3D.create(eye, eye + dir * knife.range_m, Layers.BULLET, [player.get_rid()])
		query.collide_with_areas = true
		query.exclude = Ballistics._rids_of(player)
		var hit := space.intersect_ray(query)
		if hit and (best.is_empty() or hit.collider.has_meta("combatant") and not best.collider.has_meta("combatant")):
			best = hit
			best.dir = dir
	if best.is_empty():
		return
	var info := DamageInfo.new()
	info.source = player
	info.weapon_id = "knife"
	info.position = best.position
	info.normal = best.normal
	info.direction = best.dir
	info.impulse = 4.0
	info.amount = knife.damage
	var victim: Node = best.collider.get_meta("combatant") if best.collider.has_meta("combatant") else null
	if victim:
		if victim.team == player.team or not victim.alive:
			return
		# Pelas costas é fatal.
		if (-victim.global_basis.z).dot(best.dir) > 0.4:
			info.amount = 400.0
		Fx.blood(best.position, best.dir)
		Sfx.play_at("impact_flesh", best.position)
		victim.take_damage(info)
		Events.hit_marker.emit(false, not victim.alive)
	else:
		Fx.impact(best.position, best.normal, Surfaces.of(best.collider))
		Sfx.play_at("impact_" + Surfaces.of(best.collider), best.position)
		if best.collider.has_method("take_damage"):
			best.collider.take_damage(info)
	Controls.vibrate(0.3, 0.5, 0.08)


func _release_grenade() -> void:
	grenades -= 1
	var grenade := Grenade.new()
	grenade.thrower = player
	var frame := player.aim_basis()
	grenade.position = player.eye_position() + frame * Vector3(0.16, -0.04, -0.35)
	player.get_parent().add_child(grenade)
	grenade.linear_velocity = frame * Vector3(0, 0.2, -1).normalized() * 15.5 + player.velocity * 0.6
	grenade.angular_velocity = Vector3(randf_range(-10, 10), randf_range(-4, 4), randf_range(-10, 10))
	Sfx.play("grenade_throw", -3.0)
	_tell_ammo()
	if _tool:
		_tool.visible = false


func _hold_tool(id: String) -> void:
	if _tool:
		_tool.queue_free()
	_tool = WeaponModels.build(id, {}, 0, true)
	_tool_hand.add_child(_tool)
	if id == "knife":
		_tool.transform = Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0, 0)), Vector3(0, 0.02, 0))
	else:
		_tool.position = Vector3(0, 0.012, -0.012)
		_tool.scale = Vector3.ONE * 0.95


func _fire() -> void:
	var slot := slots[current]
	var gun := data()
	if slot.mag <= 0:
		if not _trigger_was:
			Sfx.play("dry", -6.0)
			if slot.reserve > 0 or infinite:
				reload()
		return
	slot.mag -= 1
	_next_shot = _clock + 60.0 / gun.rpm
	var eye := player.eye_position()
	var spread := lerpf(gun.spread_hip, gun.spread_ads, smoothstep(0.5, 1.0, ads))
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	spread += speed * 0.16 * (1.0 - ads * 0.6) + _heat * 0.5 * (1.0 - ads * 0.7)
	if player.crouched:
		spread *= 0.8
	if not player.is_on_floor():
		spread += 2.5
	var result := Ballistics.fire_pellets(player, eye, player.aim_basis(), spread, gun)
	_heat = minf(1.0, _heat + 0.11)
	Profile.add_stat("shots")
	if result.hit:
		Profile.add_stat("hits")
		Events.hit_marker.emit(result.headshot, result.killed)
	Sfx.shot(gun, eye, true)
	Fx.muzzle(_flash, gun)
	Fx.tracer(_flash.global_position, result.end)
	if gun.kind not in ["sniper", "shotgun"]:
		_eject()
	var calm := (0.72 if player.crouched else 1.0) * lerpf(1.0, 0.8, ads)
	# O recuo sobe a mira de verdade; quem joga puxa de volta.
	player.pitch = clampf(player.pitch + deg_to_rad(gun.recoil.x * calm) * randf_range(0.8, 1.1), -1.48, 1.48)
	player.yaw += deg_to_rad(gun.recoil.y * calm) * randf_range(-1.0, 1.0)
	var heavy := clampf(gun.recoil.x, 0.4, 3.0)
	player.add_kick(Vector3(heavy * 5.0, randf_range(-2.0, 2.0), randf_range(-4.0, 4.0)) * calm)
	_recoil_speed += Vector3(randf_range(-0.05, 0.05), 0.12, 1.15 + heavy * 0.35) * lerpf(1.0, 0.72, ads)
	_turn_speed += Vector3(1.5 + heavy * 1.1, randf_range(-0.6, 0.6), randf_range(-1.2, 1.2)) * lerpf(1.0, 0.35, ads)
	_bolt = 1.0
	Controls.vibrate(0.25 + heavy * 0.1, 0.15 + heavy * 0.2, 0.05 + heavy * 0.02)
	_tell_ammo()
	if gun.kind in ["sniper", "shotgun"] and slot.mag > 0:
		_start(Act.CYCLE, 60.0 / gun.rpm * 0.94)


# --- Cada quadro ---

func tick(delta: float, look: Vector2) -> void:
	if slots.is_empty() or _gun == null or not player.alive:
		return
	var step := minf(delta, 0.05)
	_clock += delta
	_heat = maxf(0.0, _heat - delta * 1.5)
	if Game.state == Game.State.PLAYING and not player.frozen and not Controls.look_blocked:
		_commands()
	_advance(delta)
	_pose(step, look)
	_trigger_was = Input.is_action_pressed("fire")


func _commands() -> void:
	if Settings.value("toggle_ads"):
		if Input.is_action_just_pressed("aim"):
			player.aiming = not player.aiming
	else:
		player.aiming = Input.is_action_pressed("aim")
	if player.sprinting or act in [Act.DRAW, Act.HOLSTER, Act.MELEE, Act.THROW, Act.INSPECT] or act == Act.RELOAD and data().kind != "pistol":
		player.aiming = false
	if act in [Act.READY, Act.INSPECT, Act.CYCLE]:
		if Input.is_action_just_pressed("melee"):
			_melee()
			return
		if Input.is_action_just_pressed("grenade"):
			if grenades > 0:
				_start(Act.THROW, 1.05)
				_cooking = true
				player.aiming = false
				_hold_tool("frag")
				return
			Events.message.emit("Sem granadas.", 1.5)
	if act == Act.READY or act == Act.INSPECT:
		if Input.is_action_just_pressed("reload"):
			act = Act.READY
			reload()
		elif Input.is_action_just_pressed("inspect") and act == Act.READY:
			_start(Act.INSPECT, 3.0)
	if Input.is_action_just_pressed("weapon_1"):
		select(0)
	elif Input.is_action_just_pressed("weapon_2"):
		select(1)
	elif Input.is_action_just_pressed("next_weapon"):
		select((current + 1) % slots.size())
	elif Input.is_action_just_pressed("prev_weapon"):
		select((current - 1 + slots.size()) % slots.size())
	var pulled := Input.is_action_pressed("fire") and (data().automatic or not _trigger_was)
	if pulled and act == Act.RELOAD and data().kind == "shotgun" and slots[current].mag > 0:
		act = Act.READY
	if pulled and act == Act.INSPECT:
		act = Act.READY
	if pulled and act == Act.READY and _clock >= _next_shot and _run < 0.35 and not (player.sprinting and player.stamina > 2.0 and not Input.is_action_just_pressed("fire")):
		_fire()
	elif act == Act.READY and slots[current].mag == 0 and _clock > _next_shot + 0.25 and (slots[current].reserve > 0 or infinite):
		reload()


func _advance(delta: float) -> void:
	if act == Act.READY:
		return
	# A granada espera na mão enquanto o botão está apertado.
	if act == Act.THROW and _cooking and _t >= 0.42 and Input.is_action_pressed("grenade"):
		_t = 0.42
		return
	_t += delta / _length
	match act:
		Act.RELOAD: _reload_sounds()
		Act.MELEE:
			if _t > 0.3: _once("strike", _strike)
		Act.THROW:
			if _t > 0.1: _once("pin", func() -> void: Sfx.play("reload_out", -8.0, 1.4))
			if _t > 0.62: _once("go", _release_grenade)
		Act.CYCLE:
			if _t > 0.22: _once("open", func() -> void:
				Sfx.play("bolt", -4.0, 0.95)
				_eject())
			if _t > 0.6: _once("shut", func() -> void: Sfx.play("bolt", -6.0, 1.1))
	if _t < 1.0:
		return
	match act:
		Act.HOLSTER:
			if _next_slot >= 0:
				_draw(_next_slot)
				_next_slot = -1
			return
		Act.RELOAD:
			_finish_reload()
			return
		Act.THROW, Act.MELEE:
			_cooking = false
			_start(Act.DRAW, 0.3)
			return
	act = Act.READY


func _once(key: String, what: Callable) -> void:
	if not _done.has(key):
		_done[key] = true
		what.call()


func _reload_sounds() -> void:
	if data().kind == "shotgun":
		if _t > 0.55: _once("in", func() -> void: Sfx.play("reload_in", -5.0, 1.25))
		return
	if _t > 0.2: _once("out", func() -> void: Sfx.play("reload_out", -3.0))
	if _t > 0.6: _once("in", func() -> void: Sfx.play("reload_in", -2.0))
	if _empty_reload and _t > 0.8: _once("bolt", func() -> void: Sfx.play("bolt", -3.0))


func camera_fov(wanted: float, _step: float) -> float:
	if slots.is_empty():
		return wanted
	var zoom := wanted * data().ads_fov / 78.0 if data().ads_fov > 30.0 else data().ads_fov
	var fov := lerpf(wanted, zoom, smoothstep(0.0, 1.0, ads))
	var hand := lerpf(54.0, 46.0, ads)
	RenderingServer.global_shader_parameter_set(&"vm_zoom", tan(deg_to_rad(fov) * 0.5) / tan(deg_to_rad(hand) * 0.5))
	_zoom = tan(deg_to_rad(fov) * 0.5) / tan(deg_to_rad(hand) * 0.5)
	return fov


var _zoom := 1.0


func _pose(step: float, look: Vector2) -> void:
	var gun := data()
	ads = move_toward(ads, 1.0 if player.aiming else 0.0, step / gun.ads_time)
	var aim := smoothstep(0.0, 1.0, ads)
	var long_scope: bool = gun.ads_fov < 30.0
	player.scoped = long_scope and ads > 0.9
	visible = not player.scoped
	if Graphics.stage():
		Graphics.stage().set_near_blur(0.0)
	_run = move_toward(_run, 1.0 if player.sprinting and act in [Act.READY, Act.DRAW] else 0.0, step * 4.5)
	var run := smoothstep(0.0, 1.0, _run)
	# Molas do recuo
	_recoil_speed += (-_recoil * 260.0 - _recoil_speed * 22.0) * step
	_recoil += _recoil_speed * step
	_turn_speed += (-_turn * 210.0 - _turn_speed * 19.0) * step
	_turn += _turn_speed * step
	_bolt = maxf(0.0, _bolt - step * 15.0)
	# A arma chega um pouco depois do olhar
	_sway = _sway.lerp((look / maxf(step, 0.001) * 0.02).limit_length(0.09), 1.0 - exp(-10.0 * step))
	# Perto da parede, recolhe
	var eye := player.eye_position()
	var hit := player._ray(eye, eye - player.aim_basis().z * 0.85, Layers.WORLD)
	var near := clampf(1.0 - (eye.distance_to(hit.position) - 0.25) / 0.6, 0.0, 1.0) if hit else 0.0
	_wall = lerpf(_wall, near, 1.0 - exp(-10.0 * step))
	_reach = maxf(0.0, _reach - step * 2.6)
	var speed := Vector2(player.velocity.x, player.velocity.z).length() if player.is_on_floor() else 0.0
	var phase := player.bob * PI / (1.38 if player.sprinting else 1.05)
	var pace := clampf(speed / 3.5, 0.0, 1.7) * (1.0 - aim * 0.82)
	var breath := _clock * 1.5
	var loose := lerpf(1.0, 0.13, aim) * (1.0 + (1.0 - player.stamina / 100.0) * 1.6)

	var mark := (_gun.get_node("Eye") as Node3D).position
	var hip := HIP + (Vector3(0, 0.028, -0.07) if gun.kind == "pistol" else Vector3.ZERO)
	if player.crouched:
		hip += Vector3(-0.012, 0.012, 0.012)
	var sight := -mark
	var at := hip.lerp(sight, aim)
	var tilt := Vector3(0.012, 0.035, -0.03).lerp(Vector3.ZERO, aim)
	at += Vector3(sin(breath * 0.5) * 0.0016, sin(breath) * 0.0026, 0) * loose
	tilt += Vector3(sin(breath + 0.6) * 0.0045, cos(breath * 0.5) * 0.0045, 0) * loose
	at += Vector3(cos(phase) * 0.008, -absf(sin(phase)) * 0.011 + 0.005, 0) * pace
	tilt += Vector3(absf(sin(phase)) * 0.012, cos(phase) * 0.012, cos(phase) * 0.018) * pace
	at += Vector3(-_sway.x * 0.10, _sway.y * 0.10, 0) * lerpf(1.0, 0.25, aim)
	tilt += Vector3(-_sway.y * 0.5, -_sway.x * 0.7, -_sway.x * 0.55) * lerpf(1.0, 0.22, aim)
	# Correndo: arma baixa e atravessada
	at = at.lerp(Vector3(0.02, -0.235, -0.235), run)
	tilt = tilt.lerp(Vector3(-0.30, 0.92, 0.25), run)
	if gun.kind == "pistol":
		tilt = tilt.lerp(Vector3(0.75, 0.1, 0.0), run)
	at += Vector3(cos(phase) * 0.024, absf(sin(phase)) * 0.018, 0) * run
	var back := _wall * (1.0 - aim * 0.5)
	at += Vector3(-0.01, -0.03, 0.17) * back
	tilt += Vector3(0.42, 0.25, 0) * back
	at += _recoil + Vector3(0, 0, 0)
	tilt += _turn
	var drop := 0.0
	match act:
		Act.DRAW: drop = 1.0 - smoothstep(0.0, 1.0, _t)
		Act.HOLSTER: drop = smoothstep(0.0, 1.0, _t)
		Act.MELEE, Act.THROW: drop = 0.75
	at += Vector3(0.03, -0.26, 0.06) * drop
	tilt += Vector3(-0.75, 0.3, 0.35) * drop
	var left := _left_hand_plan()
	at += left.at
	tilt += left.tilt
	_gun.transform = Transform3D(Basis.from_euler(tilt), at)
	_move_parts(left)
	# Na câmera de peito, a arma aponta para onde se olha e a imagem vem atrás.
	_rig.transform = Transform3D(player.camera.global_basis.orthonormalized().inverse() * player.aim_basis() * Basis.from_euler(Vector3(player._kick.x * 0.014, player._kick.y * 0.012, 0)), Vector3.ZERO) if Settings.value("bodycam") else Transform3D.IDENTITY
	if Settings.value("bodycam"):
		_rig.position = Vector3(0, 0.03 * (1.0 - aim), 0)
	_place_hands(left)
	_place_tool()
	# A boca do cano na imagem não é a boca no mundo: a mão tem outro campo de visão.
	var tip := _rig.transform * _gun.transform * (_gun.get_node("Muzzle") as Node3D).position
	_flash.transform = Transform3D(_rig.transform.basis * _gun.transform.basis, Vector3(tip.x * _zoom, tip.y * _zoom, tip.z))
	_fly_casings(step)


## Onde a mão esquerda está na recarga: uma lista de [momento, pose], com suavização entre elas.
func _left_hand_plan() -> Dictionary:
	var plan := {"at": Vector3.ZERO, "tilt": Vector3.ZERO, "from": "grip", "to": "grip", "mix": 0.0, "mag": 0.0, "mag_hidden": false, "pull": 0.0}
	var keys: Array = []
	match act:
		Act.RELOAD:
			if data().kind == "shotgun":
				keys = [[0.0, "grip"], [0.3, "pouch"], [0.62, "mag"], [0.72, "mag"], [1.0, "grip" if slots[current].mag + 1 >= data().mag_size else "pouch"]]
			elif _empty_reload:
				keys = [[0.0, "grip"], [0.16, "mag"], [0.22, "mag"], [0.37, "pouch"], [0.44, "pouch"], [0.60, "mag"], [0.66, "mag"], [0.78, "charge"], [0.86, "charge"], [1.0, "grip"]]
			else:
				keys = [[0.0, "grip"], [0.18, "mag"], [0.25, "mag"], [0.42, "pouch"], [0.5, "pouch"], [0.68, "mag"], [0.76, "mag"], [1.0, "grip"]]
			var deep := smoothstep(0.0, 0.16, _t) * (1.0 - smoothstep(0.86, 1.0, _t))
			if data().kind == "shotgun":
				deep = 0.8
			plan.at = Vector3(-0.022, 0.045, 0.028) * deep
			plan.tilt = Vector3(0.28, 0.20, -0.42 if data().kind != "shotgun" else 0.35) * deep
			# Tranco quando o carregador entra
			var bump := exp(-pow((_t - 0.64) * 26.0, 2.0))
			plan.at += Vector3(0, 0.014, 0) * bump
			if _empty_reload:
				plan.pull = smoothstep(0.78, 0.84, _t) * (1.0 - smoothstep(0.86, 0.89, _t))
		Act.CYCLE:
			if data().kind == "shotgun":
				plan.pull = smoothstep(0.15, 0.38, _t) * (1.0 - smoothstep(0.45, 0.7, _t))
				plan.tilt = Vector3(0.05, 0, -0.06) * sin(_t * PI)
			else:
				# No ferrolho quem trabalha é a mão direita.
				plan.pull = smoothstep(0.2, 0.42, _t) * (1.0 - smoothstep(0.5, 0.72, _t))
				plan.tilt = Vector3(-0.05, 0.05, 0.16) * sin(_t * PI)
		Act.INSPECT:
			var s := sin(clampf(_t, 0.0, 1.0) * PI)
			var turn := sin(_t * TAU)
			plan.at = Vector3(-0.05, 0.05, 0.0) * s
			plan.tilt = Vector3(0.25 * s, 0.75 * s, 0.9 * turn * s)
	for i in range(keys.size() - 1):
		if _t >= keys[i][0] and _t <= keys[i + 1][0]:
			plan.from = keys[i][1]
			plan.to = keys[i + 1][1]
			plan.mix = smoothstep(0.0, 1.0, (_t - keys[i][0]) / (keys[i + 1][0] - keys[i][0]))
			break
	if act == Act.RELOAD and data().kind != "shotgun":
		var a: float = keys[2][0]
		var b: float = keys[3][0]
		var c: float = keys[4][0]
		var d: float = keys[5][0]
		plan.mag = smoothstep(a, b, _t) if _t < c else 1.0 - smoothstep(c, d, _t)
		plan.mag_hidden = _t > b - 0.02 and _t < c
	if _reach > 0.0 and act == Act.READY:
		plan.to = "touch"
		plan.mix = sin(_reach * PI)
	return plan


func _set_grips() -> void:
	var gun := data()
	var pistol: bool = gun.kind == "pistol"
	var spot := func(name: String) -> Vector3: return (_gun.get_node(name) as Node3D).position
	_grips.right = Transform3D(Basis.from_euler(Vector3(-0.33, 0, 0)), Vector3(0.0, -0.032, 0.012))
	if pistol:
		_grips.right = Transform3D(Basis.from_euler(Vector3(-0.24, 0, 0)), Vector3(0.0, -0.018, 0.010))
		_grips.grip = Transform3D(Basis.from_euler(Vector3(-0.35, -0.95, 0.0)), Vector3(-0.007, -0.034, 0.0))
	elif slots[current].pieces.get("grip", "") == "foregrip":
		_grips.grip = Transform3D(Basis.from_euler(Vector3(0, -0.35, 0)), spot.call("Under") + Vector3(0, -0.052, 0.003))
	else:
		# Mão por baixo do guarda-mão, indicador para a frente.
		_grips.grip = Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0)).rotated(Vector3.FORWARD, 0.25), spot.call("GripL") + Vector3(0, 0.021, 0))
	_grips.mag = Transform3D(Basis.from_euler(Vector3(0.1, -0.55, 0)), spot.call("MagHand") + Vector3(0, -0.012, 0.0))
	if gun.kind == "shotgun":
		_grips.mag = Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0)), spot.call("MagHand") + Vector3(0, -0.02, 0))
	_grips.charge = Transform3D(Basis.from_euler(Vector3(-1.2, -1.2, 0.3)), spot.call("Charge") + Vector3(-0.028, 0.006, 0.0))
	_grips.pouch = Transform3D(Basis.from_euler(Vector3(0.6, -0.4, 0.5)), Vector3(-0.20, -0.33, 0.02))
	_grips.touch = Transform3D(Basis.from_euler(Vector3(-1.3, 0.1, 0.2)), Vector3(-0.17, 0.02, -0.24))


func _place_hands(plan: Dictionary) -> void:
	var a: Transform3D = _grips[plan.from]
	var b: Transform3D = _grips[plan.to]
	var hold := a.interpolate_with(b, plan.mix)
	if plan.from == "charge" or plan.to == "charge":
		hold.origin.z += plan.pull * 0.065
	if act == Act.CYCLE and data().kind == "shotgun":
		hold.origin.z += plan.pull * 0.085
	_left.transform = _gun.transform * hold
	var right: Transform3D = _grips.right
	if act == Act.CYCLE and data().kind == "sniper":
		var reach := smoothstep(0.0, 0.18, _t) * (1.0 - smoothstep(0.75, 1.0, _t))
		var bolt := Transform3D(Basis.from_euler(Vector3(-0.9, 0.9, 0)), (_gun.get_node("Charge") as Node3D).position + Vector3(0.01, 0.0, 0.012 + plan.pull * 0.085))
		right = right.interpolate_with(bolt, reach)
	_right.transform = _gun.transform * right
	var busy := act in [Act.MELEE, Act.THROW]
	_tool_hand.visible = busy
	_right.visible = not busy
	if busy:
		return
	_aim_arm(_right_arm, _right.transform * Vector3(-0.002, -0.010, 0.095), RIGHT_ELBOW)
	_aim_arm(_left_arm, _left.transform * Vector3(0.002, -0.010, 0.103), LEFT_ELBOW)


func _aim_arm(arm: Node3D, wrist: Vector3, elbow: Vector3) -> void:
	# O cotovelo acompanha um pouco a mão, como num braço de verdade.
	var goal := elbow + (wrist - HIP) * 0.35
	arm.transform = Transform3D(Basis.looking_at(wrist - goal, Vector3.UP), wrist)


func _place_tool() -> void:
	if act not in [Act.MELEE, Act.THROW]:
		return
	var from := Transform3D(Basis.from_euler(Vector3(0.2, 0.5, 0.0)), Vector3(0.30, -0.36, -0.15))
	var ready_pose := Transform3D(Basis.from_euler(Vector3(0.5, 0.2, -0.5)), Vector3(0.21, -0.05, -0.27))
	var hit := Transform3D(Basis.from_euler(Vector3(-0.9, 0.55, 0.7)), Vector3(-0.05, -0.12, -0.46))
	var pose: Transform3D
	if act == Act.MELEE:
		if _t < 0.22:
			pose = from.interpolate_with(ready_pose, smoothstep(0.0, 0.22, _t))
		elif _t < 0.4:
			pose = ready_pose.interpolate_with(hit, smoothstep(0.22, 0.38, _t))
		else:
			pose = hit.interpolate_with(from, smoothstep(0.45, 1.0, _t))
	else:
		var wind := Transform3D(Basis.from_euler(Vector3(0.9, 0.2, -0.2)), Vector3(0.22, 0.03, -0.16))
		var loose := Transform3D(Basis.from_euler(Vector3(-0.9, 0.1, 0.0)), Vector3(0.10, -0.05, -0.48))
		if _t < 0.4:
			pose = from.interpolate_with(wind, smoothstep(0.05, 0.4, _t))
		elif _t < 0.64:
			pose = wind.interpolate_with(loose, smoothstep(0.42, 0.64, _t))
		else:
			pose = loose.interpolate_with(from, smoothstep(0.66, 1.0, _t))
	_tool_hand.transform = pose
	_aim_arm(_right_arm, pose * Vector3(-0.002, -0.010, 0.095), RIGHT_ELBOW)


func _move_parts(plan: Dictionary) -> void:
	var empty: bool = slots[current].mag == 0 and not (act == Act.RELOAD and _t > 0.86)
	for part: String in _rest:
		var node := _gun.get_node(part) as Node3D
		var rest: Transform3D = _rest[part]
		var shift := Vector3.ZERO
		var turn := Vector3.ZERO
		match part:
			"bolt":
				if data().kind == "sniper":
					shift.z = plan.pull * 0.085
					turn.z = smoothstep(0.1, 0.2, _t) * (1.0 - smoothstep(0.72, 0.82, _t)) * 1.0 if act == Act.CYCLE else 0.0
				else:
					shift.z = maxf(_bolt, maxf(plan.pull, 1.0 if empty and data().kind != "shotgun" else 0.0)) * 0.05
			"slide": shift.z = maxf(_bolt, maxf(plan.pull * 1.0, 1.0 if empty else 0.0)) * 0.036
			"charging": shift.z = plan.pull * 0.06
			"pump": shift.z = plan.pull * 0.085 if act == Act.CYCLE else 0.0
			"cover": turn.x = (smoothstep(0.03, 0.14, _t) * (1.0 - smoothstep(0.7, 0.78, _t))) * 1.15 if act == Act.RELOAD else 0.0
			"trigger": turn.x = -0.22 if Input.is_action_pressed("fire") and act == Act.READY else 0.0
			"mag":
				shift = Vector3(-0.05, -0.28, 0.06) * plan.mag
				turn = Vector3(0.35, 0, 0.3) * plan.mag
				node.visible = not plan.mag_hidden
		node.transform = Transform3D(rest.basis * Basis.from_euler(turn), rest.origin + shift)


# --- Cápsulas ---

func _make_casings() -> void:
	for i in CASINGS:
		var mesh := MeshInstance3D.new()
		mesh.mesh = CylinderMesh.new()
		mesh.mesh.radial_segments = 10
		mesh.mesh.rings = 0
		mesh.visible = false
		mesh.top_level = true
		mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var skin := StandardMaterial3D.new()
		skin.albedo_color = Color("b8924a")
		skin.metallic = 1.0
		skin.roughness = 0.3
		mesh.material_override = skin
		add_child(mesh)
		_casings.append({"node": mesh, "speed": Vector3.ZERO, "spin": Vector3.ZERO, "left": 0.0, "rang": false})


func _eject() -> void:
	var shape: Array = CASING.get(data().kind, CASING.rifle)
	var c := _casings[_next_casing]
	_next_casing = (_next_casing + 1) % CASINGS
	var node: MeshInstance3D = c.node
	(node.mesh as CylinderMesh).top_radius = shape[0]
	(node.mesh as CylinderMesh).bottom_radius = shape[0]
	(node.mesh as CylinderMesh).height = shape[1]
	(node.material_override as StandardMaterial3D).albedo_color = Color("8e2a1c") if data().kind == "shotgun" else Color("b8924a")
	(node.material_override as StandardMaterial3D).metallic = 0.0 if data().kind == "shotgun" else 1.0
	var spot := _gun.transform * (_gun.get_node("Eject") as Node3D).position
	var frame := player.camera.global_transform
	node.global_transform = Transform3D(frame.basis * _gun.transform.basis * Basis.from_euler(Vector3(PI * 0.5, 0, 0)), frame * Vector3(spot.x * _zoom, spot.y * _zoom, spot.z))
	c.speed = frame.basis * Vector3(randf_range(1.5, 2.4), randf_range(1.0, 1.9), randf_range(0.0, 0.6)) + player.velocity
	c.spin = Vector3(randf_range(-22, 22), randf_range(-12, 12), randf_range(-22, 22))
	c.left = 3.0
	c.rang = false
	node.visible = true


func _fly_casings(step: float) -> void:
	var floor_y := player.global_position.y + 0.008
	for c in _casings:
		if c.left <= 0.0:
			continue
		c.left -= step
		var node: MeshInstance3D = c.node
		if c.left <= 0.0:
			node.visible = false
			continue
		c.speed.y -= 9.8 * step
		node.global_position += c.speed * step
		if node.global_position.y < floor_y and c.speed.y < 0.0:
			node.global_position.y = floor_y
			if not c.rang:
				c.rang = true
				Sfx.play_at("casing", node.global_position, -12.0, 0.7 if data().kind == "shotgun" else 1.0)
			c.speed = Vector3(c.speed.x * 0.45, -c.speed.y * 0.3 if c.speed.y < -0.8 else 0.0, c.speed.z * 0.45)
			c.spin *= 0.4
		if c.spin.length() > 0.3:
			node.global_basis = Basis(c.spin.normalized(), c.spin.length() * step) * node.global_basis
