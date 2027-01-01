class_name DamageInfo
extends RefCounted
## Um golpe recebido. Quem pode ser ferido implementa take_damage(info).

var amount := 0.0
var source: Node = null
var weapon_id := ""
var position := Vector3.ZERO
var normal := Vector3.UP
var direction := Vector3.FORWARD
var impulse := 0.0
var headshot := false
var explosive := false
