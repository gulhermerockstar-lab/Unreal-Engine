extends Node3D
## Vistoria de mapa: -- map=industrial view=0 quality=alto   (ou at=x,y,z to=x,y,z)
const VIEWS := [
	[Vector3(-26.5, 1.9, 6.5), Vector3(0, 3, -6)], [Vector3(38, 1.7, 12), Vector3(55, 1.5, -10)], [Vector3(-70, 1.7, 24), Vector3(-40, 4, 0)],
	[Vector3(-45, 1.7, -13.4), Vector3(-34, 1.4, -13.6)], [Vector3(-44.5, 5.3, -20), Vector3(-38, 4.6, -24)], [Vector3(-6, -2.8, 18.6), Vector3(20, -3, 18.4)],
	[Vector3(-16, 1.7, 40), Vector3(6, 2, 28)], [Vector3(-30, 1.7, -29), Vector3(10, 4, -36)], [Vector3(4, 5.3, 10), Vector3(-12, 3, -12)], [Vector3(-12, -2.8, 2.5), Vector3(-15, -3.4, 10)],
]

func _ready() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		if "=" in arg:
			args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	Settings._values.quality = args.get("quality", "alto")
	Settings._values.bodycam = args.has("body")
	Graphics._choose()
	var map: GameMap = load(Game.MAPS[args.get("map", "industrial")].scene).instantiate()
	add_child(map)
	var view: Array = VIEWS[int(args.get("view", "0"))]
	var camera := Camera3D.new()
	camera.fov = 78
	camera.far = 600
	add_child(camera)
	if args.has("at"):
		view = [str_to_var("Vector3(%s)" % args.at), str_to_var("Vector3(%s)" % args.to)]
	camera.look_at_from_position(view[0], view[1])
	camera.make_current()
	await map.prepare()
