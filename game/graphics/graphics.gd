extends Node
## Fachada dos gráficos: perfil em uso, ambientes e materiais.

signal profile_changed

var materials := MaterialLibrary.new()

func profile() -> Dictionary:
	return {}

func material(id: String, moving := false) -> Material:
	return materials.get_material(id, moving)

func make_environment(_preset: String) -> Node3D:
	var root := Node3D.new()
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	world.environment = env
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 40, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	return root
