class_name BotLight
extends RefCounted
## Estima quanto um ponto está iluminado, para a visão dos bots. Não lê a imagem: soma as luzes do mapa.

var world: Node
var base := 1.0
var _lamps: Array[Light3D] = []
var _next := 0.0


func tick(time: float) -> void:
	if time < _next or world == null:
		return
	_next = time + 12.0
	_lamps.clear()
	var sun := 0.0
	var suns := 0
	for node in world.find_children("*", "Light3D", true, false):
		if node is DirectionalLight3D:
			suns += 1
			if node.is_visible_in_tree():
				sun += node.light_energy * node.light_color.get_luminance()
		else:
			_lamps.append(node)
	# Sem sol no mapa (testes, interiores sem céu) não há como dizer que está escuro.
	base = 1.0 if suns == 0 and _lamps.is_empty() else clampf(0.3 + sun * 0.9, 0.3, 1.0)


## 0,3 (breu) a 1 (bem iluminado)
func at(point: Vector3) -> float:
	var total := base
	for lamp in _lamps:
		if not is_instance_valid(lamp) or total >= 1.0:
			continue
		var reach: float = lamp.omni_range if lamp is OmniLight3D else (lamp as SpotLight3D).spot_range
		var offset := point - lamp.global_position
		var distance := offset.length()
		if distance > reach or not lamp.is_visible_in_tree():
			continue
		if lamp is SpotLight3D and distance > 0.1 and (offset / distance).dot(-lamp.global_basis.z) < cos(deg_to_rad(lamp.spot_angle)):
			continue
		total += minf(lamp.light_energy, 3.0) * 0.5 * (1.0 - distance / reach)
	return minf(total, 1.0)
