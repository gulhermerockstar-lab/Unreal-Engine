extends MeshKit
## Árvore sem folhas: galhos que se dividem, com raízes abertas.

func grow(seed_value: int, height: float) -> void:
	rng.seed = seed_value
	_branch(Vector3.ZERO, Vector3(rand(-0.08, 0.08), 1, rand(-0.08, 0.08)).normalized(), height * 0.42, height * 0.021, 0)


func _branch(from: Vector3, dir: Vector3, length: float, radius: float, level: int) -> void:
	var points: Array = [from]
	var steps := 4 if level < 2 else 3
	var heading := dir
	for i in steps:
		heading = (heading + Vector3(rand(-0.16, 0.16), 0.05 + 0.03 * level, rand(-0.16, 0.16))).normalized()
		points.append(points[-1] + heading * length / steps)
	var widths: Array = []
	for i in steps + 1:
		widths.append(radius * (1.45 if level == 0 and i == 0 else lerpf(1.0, 0.58, float(i) / steps)))
	tube(points, widths, "bark", {"sides": [9, 6, 4, 3, 3][level]})
	if level >= 4:
		return
	var count := 3 if level < 3 else 2
	for i in count:
		var turn := TAU * i / count + rand(-0.6, 0.6)
		var side := Vector3(cos(turn), 0, sin(turn))
		var tilt: float = rand(0.35, 0.75)
		_branch(points[-1] if i < 2 else points[-2], (heading * (1.0 - tilt * 0.5) + side * tilt).normalized(), length * rand(0.6, 0.82), widths[-1] * 0.78, level + 1)
