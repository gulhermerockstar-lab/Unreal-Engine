extends Node
## Fluxo do jogo: menu -> carregamento -> partida -> resultado.

enum State { BOOT, MENU, LOADING, PLAYING, PAUSED, RESULT }

const MENU_SCENE := "res://ui/menu.tscn"
const LOADING_SCENE := "res://ui/loading.tscn"
const HUD_SCENE := "res://ui/hud.tscn"
const PLAYER_SCENE := "res://player/player.tscn"

## Mapas jogáveis. Um mapa só entra aqui quando está pronto.
const MAPS := {
	"industrial": {"name": "Complexo Industrial", "scene": "res://world/maps/industrial.tscn",
		"desc": "Siderúrgica desativada sob chuva. Galpões, pátio de contêineres e galerias."},
}
const MODES := {
	"campaign": {"name": "Campanha", "script": "res://modes/campaign.gd"},
	"survival": {"name": "Sobrevivência", "script": "res://modes/survival.gd"},
	"deathmatch": {"name": "Mata-mata", "script": "res://modes/deathmatch.gd"},
	"team_deathmatch": {"name": "Mata-mata em equipes", "script": "res://modes/team_deathmatch.gd"},
	"open_world": {"name": "Exploração livre", "script": "res://modes/open_world.gd"},
	"training": {"name": "Treinamento", "script": "res://modes/training.gd"},
}

var state := State.BOOT
## map, mode, difficulty (0 a 3), bots, mission
var config := {}
var world: Node3D        # o GameMap em uso
var mode: Node           # o GameMode em uso
var player: Node3D
var _root: Node
var _run := 0                # cada partida ou menu novo cancela o carregamento anterior
var _warm: Array = []


func setup(root: Node) -> void:
	_root = root


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func to_menu() -> void:
	get_tree().paused = false
	_clear()
	state = State.MENU
	_root.add_child((load(MENU_SCENE) as PackedScene).instantiate())


func start(new_config: Dictionary) -> void:
	config = {"map": "industrial", "mode": "deathmatch", "difficulty": 1, "bots": 8}
	config.merge(new_config, true)
	get_tree().paused = false
	_clear()
	state = State.LOADING
	var run := _run
	var loading := (load(LOADING_SCENE) as PackedScene).instantiate()
	_root.add_child(loading)
	var scene := await _load_async(MAPS[config.map].scene, 0.0, 0.7, "Carregando o mapa")
	var player_scene := await _load_async(PLAYER_SCENE, 0.7, 0.8, "Preparando o equipamento")
	if run != _run:
		return
	if scene == null or player_scene == null:
		to_menu()
		Events.message.emit("O mapa não pôde ser carregado.", 5.0)
		return
	world = scene.instantiate()
	_root.add_child(world)
	_root.move_child(world, 0)
	if world.has_method("prepare"):
		await world.prepare()
	if run != _run:
		return
	Events.loading_progress.emit(0.9, "Posicionando as equipes")
	await get_tree().process_frame
	if run != _run:
		return
	mode = (load(MODES[config.mode].script) as GDScript).new()
	mode.name = "Mode"
	mode.process_mode = Node.PROCESS_MODE_PAUSABLE
	player = player_scene.instantiate()
	world.add_child(player)
	_root.add_child(mode)
	_root.add_child((load(HUD_SCENE) as PackedScene).instantiate())
	mode.begin(config)
	# Alguns quadros atrás da tela de carregamento: sombras e shaders compilam aqui.
	for i in 12:
		await get_tree().process_frame
		if run != _run:
			return
	Events.loading_progress.emit(1.0, "")
	loading.queue_free()
	state = State.PLAYING
	Events.match_started.emit(config)


func restart() -> void:
	start(config.duplicate())


func finish(result: Dictionary) -> void:
	if state != State.PLAYING:
		return
	state = State.RESULT
	Profile.save()
	Events.match_ended.emit(result)


func set_paused(on: bool) -> void:
	if state not in [State.PLAYING, State.PAUSED]:
		return
	state = State.PAUSED if on else State.PLAYING
	get_tree().paused = on


func _clear() -> void:
	_run += 1
	world = null
	mode = null
	player = null
	for child in _root.get_children():
		_root.remove_child(child)
		child.queue_free()


## Scripts compilados por duas linhas ao mesmo tempo falham às vezes; estes ficam prontos antes.
func warm_scripts() -> void:
	if _warm.is_empty():
		for path: String in ["res://weapons/materials.gd", "res://weapons/catalog.gd", "res://world/things/things.gd", "res://world/baked_map.gd", "res://ai/bot_spawner.gd", "res://player/player.gd"]:
			_warm.append(load(path))


func _load_async(path: String, from: float, to: float, text: String) -> PackedScene:
	warm_scripts()
	if ResourceLoader.load_threaded_request(path) != OK:
		return load(path) as PackedScene
	var progress := []
	while true:
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			return ResourceLoader.load_threaded_get(path)
		if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			# Falhou no segundo plano: tenta de uma vez, antes de desistir.
			return load(path) as PackedScene
		Events.loading_progress.emit(lerpf(from, to, progress[0]), text)
		await get_tree().process_frame
	return null
