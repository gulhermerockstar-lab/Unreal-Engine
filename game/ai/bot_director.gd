class_name BotDirector
extends RefCounted
## Mede como o jogador joga e ajusta pressão e táticas do outro lado, sempre dentro de limites.
## Não mexe na vida nem no dano de ninguém.

const LIMIT := 0.22            # variação máxima de reação e erro

var hub: AiHub
## 0 o jogador sofre, 1 domina. Começa no meio.
var skill := 0.5
var camping := 0.0             # 0 a 1
var sniping := 0.0
var _shots := 0.0
var _hits := 0.0
var _kills := 0.0
var _deaths := 0.0
var _life := 0.0
var _anchor := Vector3.INF
var _still := 0.0
var _range := 0.0
var _sides := {-1: 0.0, 1: 0.0}   # de que lado o jogador tem derrubado gente
var _next := 0.0


func player() -> Node3D:
	return Game.player if is_instance_valid(Game.player) and Game.player.is_inside_tree() else null


func tick(delta: float) -> void:
	_next -= delta
	_life += delta
	if _next > 0.0:
		return
	_next = 1.0
	var who := player()
	if who == null or not who.get("alive"):
		return
	# Parado é não sair de um círculo de 6 m.
	if _anchor.distance_to(who.global_position) > 6.0:
		_anchor = who.global_position
		_still = 0.0
	else:
		_still += 1.0
	camping = clampf((_still - 14.0) / 25.0, 0.0, 1.0)
	sniping = clampf((_range - 28.0) / 30.0, 0.0, 1.0)
	var accuracy := _hits / _shots if _shots > 12.0 else 0.25
	var ratio := (_kills + 1.0) / (_kills + _deaths * 2.0 + 2.0)
	var target := clampf(accuracy * 0.9 + ratio * 0.7 + minf(_life, 120.0) / 120.0 * 0.15 - 0.15, 0.0, 1.0)
	skill = move_toward(skill, target, 0.012)
	# O passado pesa cada vez menos.
	for side: int in _sides:
		_sides[side] *= 0.985
	_shots *= 0.995
	_hits *= 0.995
	_kills *= 0.996
	_deaths *= 0.996


func on_shot(shooter: Node, _origin: Vector3, _end: Vector3) -> void:
	if shooter == player():
		_shots += 1.0


func on_hit(_victim: Node, info: DamageInfo) -> void:
	var who := player()
	if who and info.source == who and not info.explosive:
		_hits += 1.0


func on_died(victim: Node, info: DamageInfo) -> void:
	var who := player()
	if who == null:
		return
	if victim == who:
		_deaths += 1.0
		_life = 0.0
		_still = 0.0
	elif info.source == who and victim is Node3D:
		_kills += 1.0
		var offset: Vector3 = (victim as Node3D).global_position - who.global_position
		_range = lerpf(_range, offset.length(), 0.3)
		if victim is Bot and victim.brain.action == "flank":
			_sides[int(signf(victim.brain.flank_dir))] += 1.0


func _against(target: Node3D) -> bool:
	return target != null and target == player()


func _tilt() -> float:
	return clampf((skill - 0.5) * 2.0, -1.0, 1.0)


## Menor que 1 deixa o inimigo mais rápido.
func react_scale(target: Node3D) -> float:
	return 1.0 - _tilt() * LIMIT if _against(target) else 1.0


func error_scale(target: Node3D) -> float:
	# Entre bots a mira é mais firme: quem decide a dificuldade sentida é o jogador, não eles.
	return 1.0 - _tilt() * LIMIT if _against(target) else 0.6


func extra_shooters() -> int:
	return 1 if skill > 0.75 else 0


func extra_flankers(target: Node3D) -> int:
	return 1 if _against(target) and (camping > 0.3 or sniping > 0.6) else 0


## Somado à vontade de avançar, contornar e lançar granadas.
func urge(kind: String, target: Node3D) -> float:
	if not _against(target):
		return 0.0
	match kind:
		"grenade": return camping * 0.35
		"flank": return camping * 0.15 + sniping * 0.15
		"cover": return sniping * 0.2
		"push": return _tilt() * 0.12 - sniping * 0.1
	return 0.0


func safer_side(target: Node3D, _bot: Bot) -> float:
	if not _against(target) or absf(_sides[1] - _sides[-1]) < 0.8:
		return 0.0
	return -1.0 if _sides[1] > _sides[-1] else 1.0
