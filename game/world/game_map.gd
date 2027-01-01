class_name GameMap
extends Node3D
## Base de todo mapa. Os pontos são Marker3D em grupos, e -Z é a frente:
## "spawn_a", "spawn_b", "spawn_ffa", "cover", "patrol", "objective_<nome>"
## "cover": ponto atrás de uma cobertura, com -Z para o lado de onde ela protege.

@export var map_id := ""
## Limites do jogável, para o minimapa e para quem cai do mapa.
@export var bounds := AABB(Vector3(-100, -20, -100), Vector3(200, 60, 200))


## Trabalho que só dá para fazer depois de entrar na árvore (navegação, sondas).
func prepare() -> void:
	pass


func points(group: String) -> Array[Marker3D]:
	var found: Array[Marker3D] = []
	for node in get_tree().get_nodes_in_group(group):
		if node is Marker3D and is_ancestor_of(node):
			found.append(node)
	return found


## O ponto do grupo mais longe de quem está vivo e é inimigo daquele time.
func best_spawn(group: String, team: int) -> Transform3D:
	var best: Marker3D = null
	var best_score := -INF
	for point in points(group):
		var nearest := 200.0
		for other in get_tree().get_nodes_in_group("combatants"):
			if other.alive and other.is_inside_tree():
				var distance := point.global_position.distance_to(other.global_position)
				nearest = minf(nearest, distance if other.team != team else distance * 4.0)
		var score := minf(nearest, 60.0) + randf() * 15.0
		if score > best_score:
			best_score = score
			best = point
	return best.global_transform if best else Transform3D(Basis.IDENTITY, Vector3.UP)
