class_name AiHub
extends Node
## Um por mundo: reparte o pensamento e os raios entre os quadros, leva os sons aos ouvidos dos bots,
## guarda reservas de cobertura e os esquadrões. Nasce com o primeiro bot e morre com o mundo.

const THINKS_PER_TICK := 3
const SOUND_REFRESH := 0.25

static var _current: AiHub

var time := 0.0
var bots: Array[Bot] = []
var combatants: Array[Node3D] = []
var squads := {}                 # time -> BotSquad
var director := BotDirector.new()
var light := BotLight.new()
var grenades: Array[Node3D] = []
var ray_budget := 26
## Medidas para testes e para o painel de desempenho.
var rays_total := 0
var thinks_total := 0
var think_usec := 0
var _rays := 0
var _next_scan := 0.0
var _cursor := 0
var _covers := {}                # célula -> bot
var _markers := {}
var _query := PhysicsRayQueryParameters3D.new()
var _step_heard := {}
var _corpses: Array[BotBody] = []


## O hub do mundo, criado se preciso. Chame antes de pôr o bot na árvore.
static func of(world: Node) -> AiHub:
	if is_instance_valid(_current) and _current.get_parent() == world:
		return _current
	_current = AiHub.new()
	_current.name = "AiHub"
	world.add_child(_current)
	return _current


func _ready() -> void:
	process_physics_priority = -10
	if OS.has_feature("mobile") or OS.has_feature("web"):
		ray_budget = 16
	director.hub = self
	light.world = get_parent()
	Events.noise_made.connect(_on_noise)
	Events.shot_fired.connect(_on_shot)
	Events.explosion.connect(_on_explosion)
	Events.combatant_died.connect(_on_died)
	Events.combatant_hit.connect(director.on_hit)


func add_bot(bot: Bot) -> void:
	bots.append(bot)
	if not squads.has(bot.team):
		squads[bot.team] = BotSquad.new(self, bot.team)
	bot.squad = squads[bot.team]
	bot.squad.members.append(bot)
	# Espalha os primeiros pensamentos para não caírem todos no mesmo quadro.
	bot.next_think = time + 0.05 + 0.021 * (bots.size() % 12)
	_next_scan = 0.0


func remove_bot(bot: Bot) -> void:
	bots.erase(bot)
	combatants.erase(bot)
	release_cover(bot)
	if bot.squad:
		bot.squad.members.erase(bot)


func _physics_process(delta: float) -> void:
	time += delta
	_rays = ray_budget
	if time >= _next_scan:
		_next_scan = time + 0.25
		_scan()
	director.tick(delta)
	for team: int in squads:
		squads[team].tick(time)
	var started := Time.get_ticks_usec()
	var done := 0
	for i in bots.size():
		var bot := bots[(_cursor + i) % bots.size()]
		if bot.alive and time >= bot.next_think:
			bot.think(time - bot.last_think)
			bot.last_think = time
			bot.next_think = time + bot.think_interval() * randf_range(0.9, 1.1)
			done += 1
			if done >= THINKS_PER_TICK:
				_cursor = (_cursor + i + 1) % bots.size()
				break
	thinks_total += done
	think_usec += Time.get_ticks_usec() - started


func _scan() -> void:
	combatants.clear()
	for node in get_tree().get_nodes_in_group("combatants"):
		if node is Node3D and node.is_inside_tree():
			combatants.append(node)
	grenades.clear()
	for node in get_tree().get_nodes_in_group("grenades"):
		if node is Node3D:
			grenades.append(node)
	light.tick(time)
	var camera := get_viewport().get_camera_3d()
	for bot in bots:
		bot.viewer_distance = camera.global_position.distance_to(bot.global_position) if camera else 10.0


## --- Raios

func can_ray(count := 1) -> bool:
	return _rays >= count


## Primeiro obstáculo entre dois pontos. Vidro não esconde ninguém.
func ray(from: Vector3, to: Vector3, mask := Layers.SIGHT, exclude: Array[RID] = []) -> Dictionary:
	_rays -= 1
	rays_total += 1
	_query.from = from
	_query.to = to
	_query.collision_mask = mask
	_query.exclude = exclude
	_query.collide_with_areas = false
	var space := (get_parent() as Node3D).get_world_3d().direct_space_state
	var hit := space.intersect_ray(_query)
	if mask == Layers.SIGHT and hit and Surfaces.of(hit.collider) == "glass":
		_query.exclude = exclude + [hit.rid]
		hit = space.intersect_ray(_query)
	return hit


func clear_line(from: Vector3, to: Vector3) -> bool:
	return ray(from, to).is_empty()


## --- Cobertura

static func _cell(at: Vector3) -> Vector3i:
	return Vector3i((at / 1.3).round())


func cover_free(at: Vector3, bot: Bot) -> bool:
	var cell := _cell(at)
	for x in range(-1, 2):
		for z in range(-1, 2):
			var owner_bot: Variant = _covers.get(cell + Vector3i(x, 0, z))
			if owner_bot != null and is_instance_valid(owner_bot) and owner_bot != bot and owner_bot.alive:
				return false
	return true


func reserve_cover(at: Vector3, bot: Bot) -> void:
	release_cover(bot)
	_covers[_cell(at)] = bot


func release_cover(bot: Bot) -> void:
	for cell: Vector3i in _covers.keys():
		if not is_instance_valid(_covers[cell]) or _covers[cell] == bot:
			_covers.erase(cell)


func markers(group: String) -> Array:
	if not _markers.has(group):
		_markers[group] = get_tree().get_nodes_in_group(group).filter(
			func(node: Node) -> bool: return node is Node3D and get_parent().is_ancestor_of(node))
	return _markers[group]


## --- Acontecimentos

func _on_noise(at: Vector3, radius: float, source: Node, kind: String) -> void:
	# Passos chegam a cada pisada; um por fonte a cada 0,25 s basta.
	if kind == "step" and source:
		var id := source.get_instance_id()
		if time - _step_heard.get(id, -1.0) < SOUND_REFRESH:
			return
		_step_heard[id] = time
	for bot in bots:
		if bot.alive and bot != source:
			bot.senses.hear(at, radius, source, kind)


func _on_shot(shooter: Node, _weapon: WeaponData, origin: Vector3, end: Vector3) -> void:
	director.on_shot(shooter, origin, end)
	for bot in bots:
		if not bot.alive or bot == shooter or not is_instance_valid(shooter) or shooter.get("team") == bot.team:
			continue
		var near := Geometry3D.get_closest_point_to_segment(bot.eye_position(), origin, end)
		var distance := near.distance_to(bot.eye_position())
		if distance < 2.6:
			bot.near_miss(shooter as Node3D, origin, 1.0 - distance / 2.6)


func _on_explosion(at: Vector3, radius: float) -> void:
	for bot in bots:
		if bot.alive:
			var distance := bot.global_position.distance_to(at)
			if distance < radius * 3.0:
				bot.suppression = minf(1.0, bot.suppression + 1.0 - distance / (radius * 3.0))
			bot.senses.hear(at, maxf(70.0, radius * 8.0), null, "explosion")


func _on_died(victim: Node, info: DamageInfo) -> void:
	director.on_died(victim, info)
	release_cover(victim as Bot) if victim is Bot else null
	for bot in bots:
		if bot.alive and bot != victim:
			bot.comrade_down(victim as Node3D, info)


## Corpos de quem já renasceu ficam no chão; os mais antigos saem.
func keep_corpse(body: BotBody) -> void:
	_corpses = _corpses.filter(func(b: Variant) -> bool: return is_instance_valid(b))
	_corpses.append(body)
	body.reparent(self)
	while _corpses.size() > (4 if ray_budget < 20 else 8):
		_corpses.pop_front().queue_free()
