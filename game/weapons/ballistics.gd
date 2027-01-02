class_name Ballistics
extends RefCounted
## Um projétil: raio em trechos com queda, penetração em material fino, dano por distância.

const STEP := 70.0
const GRAVITY := 9.8
const MAX_LAYERS := 4
## Quanto da penetração da arma vale em cada material.
const SOFTNESS := {"wood": 0.8, "plaster": 1.0, "glass": 3.0, "flesh": 1.2, "grass": 0.5, "dirt": 0.35, "gravel": 0.3, "water": 1.0, "concrete": 0.16, "metal": 0.07}
const PART_DAMAGE := {"head": 1.0, "torso": 1.0, "limb": 0.72}


static func fire(shooter: Node3D, origin: Vector3, direction: Vector3, weapon: WeaponData) -> Dictionary:
	var result := trace(shooter, origin, direction, weapon)
	Events.shot_fired.emit(shooter, weapon, origin, result.end)
	Events.noise_made.emit(origin, weapon.noise_radius, shooter, "shot")
	return result


## Vários chumbos de um tiro: um barulho só. Junta os resultados.
static func fire_pellets(shooter: Node3D, origin: Vector3, aim: Basis, spread_deg: float, weapon: WeaponData) -> Dictionary:
	var total := {}
	for i in maxi(1, weapon.pellets):
		var one := trace(shooter, origin, scatter(aim, spread_deg), weapon)
		if total.is_empty():
			total = one
		elif one.hit:
			total.end = one.end
			total.collider = one.collider
			for key: String in ["hit", "killed", "headshot"]:
				total[key] = total[key] or one[key]
	Events.shot_fired.emit(shooter, weapon, origin, total.end)
	Events.noise_made.emit(origin, weapon.noise_radius, shooter, "shot")
	return total


## Direção sorteada no cone, mais densa no centro.
static func scatter(aim: Basis, spread_deg: float) -> Vector3:
	var radius := tan(deg_to_rad(spread_deg)) * sqrt(randf()) * randf_range(0.55, 1.0)
	var angle := randf() * TAU
	return (-aim.z + aim.x * cos(angle) * radius + aim.y * sin(angle) * radius).normalized()


static func damage_at(weapon: WeaponData, distance: float) -> float:
	var fade := clampf((distance - weapon.falloff_start) / maxf(1.0, weapon.range_m - weapon.falloff_start), 0.0, 1.0)
	return weapon.damage * lerpf(1.0, 0.35, sqrt(fade))


static func trace(shooter: Node3D, origin: Vector3, direction: Vector3, weapon: WeaponData) -> Dictionary:
	var result := {"end": origin + direction * weapon.range_m, "collider": null, "hit": false, "killed": false, "headshot": false}
	var space := shooter.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = Layers.BULLET
	query.collide_with_areas = true
	query.hit_from_inside = false
	var exclude: Array[RID] = _rids_of(shooter)
	var travelled := 0.0
	var power := 1.0
	var layers := 0
	var from := origin
	while travelled < weapon.range_m and power > 0.12:
		var reach := minf(weapon.range_m, travelled + STEP)
		var time := reach / weapon.muzzle_velocity
		var to := origin + direction * reach + Vector3.DOWN * 0.5 * GRAVITY * time * time
		query.from = from
		query.to = to
		query.exclude = exclude
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			from = to
			travelled = reach
			result.end = to
			continue
		var heading := (to - from).normalized()
		var distance := origin.distance_to(hit.position)
		result.end = hit.position
		var victim := _hurt(shooter, hit, heading, distance, power, weapon, result)
		if victim:
			# As outras hitboxes do mesmo corpo não contam de novo.
			exclude.append_array(_rids_of(victim))
		layers += 1
		if layers >= MAX_LAYERS:
			break
		var surface := "flesh" if victim else Surfaces.of(hit.collider)
		var limit: float = weapon.penetration * SOFTNESS.get(surface, 0.2)
		var exit := _exit_point(space, hit, heading, limit, victim != null)
		if exit.is_empty():
			break
		if not victim:
			Fx.impact(exit.position, heading, surface)
			if hit.collider is CollisionObject3D and not hit.collider is StaticBody3D:
				exclude.append((hit.collider as CollisionObject3D).get_rid())
		power *= 1.0 - 0.75 * clampf(float(exit.depth) / maxf(limit, 0.001), 0.15, 1.0)
		from = exit.position + heading * 0.002
		travelled = distance + exit.depth
	return result


static func _hurt(shooter: Node3D, hit: Dictionary, heading: Vector3, distance: float, power: float, weapon: WeaponData, result: Dictionary) -> Node:
	var collider: Object = hit.collider
	if result.collider == null:
		result.collider = collider
	var info := DamageInfo.new()
	info.source = shooter
	info.weapon_id = weapon.id
	info.position = hit.position
	info.normal = hit.normal
	info.direction = heading
	info.amount = damage_at(weapon, distance) * power
	info.impulse = weapon.damage * 0.11 * power
	var victim: Node = collider.get_meta("combatant") if collider.has_meta("combatant") else null
	if victim == null or not is_instance_valid(victim):
		Fx.impact(hit.position, hit.normal, Surfaces.of(collider))
		Sfx.play_at("impact_" + Surfaces.of(collider), hit.position)
		Events.noise_made.emit(hit.position, 9.0, shooter, "impact")
		if collider is RigidBody3D:
			var body := collider as RigidBody3D
			body.apply_impulse(heading * info.impulse, hit.position - body.global_position)
		if collider.has_method("take_damage"):
			collider.take_damage(info)
		return null
	if not victim.alive or same_side(shooter, victim):
		return victim
	var where: String = collider.get_meta("part", "torso")
	info.headshot = where == "head"
	info.amount *= weapon.headshot_mult if info.headshot else PART_DAMAGE.get(where, 1.0)
	Fx.blood(hit.position, heading)
	Sfx.play_at("impact_flesh", hit.position)
	victim.take_damage(info)
	result.hit = true
	result.headshot = result.headshot or info.headshot
	result.killed = result.killed or not victim.alive
	return victim


static func same_side(a: Node, b: Node) -> bool:
	return a != b and is_instance_valid(a) and "team" in a and "team" in b and a.team == b.team


## Procura a saída do outro lado, até o limite de espessura.
static func _exit_point(space: PhysicsDirectSpaceState3D, hit: Dictionary, heading: Vector3, limit: float, through_body: bool) -> Dictionary:
	if through_body:
		return {"position": hit.position + heading * 0.05, "depth": limit * 0.5} if limit > 0.1 else {}
	if limit < 0.004:
		return {}
	var back := PhysicsRayQueryParameters3D.create(hit.position + heading * (limit + 0.01), hit.position, Layers.BULLET)
	back.collide_with_areas = false
	var exit := space.intersect_ray(back)
	# Outro corpo no meio do caminho quer dizer que não dá para saber a espessura.
	if exit.is_empty() or exit.collider != hit.collider or exit.normal.dot(heading) < 0.0:
		return {}
	return {"position": exit.position, "depth": hit.position.distance_to(exit.position)}


static func _rids_of(node: Node) -> Array[RID]:
	if node and node.has_meta("bullet_rids"):
		# Uma cópia: quem chama acrescenta os corpos já atravessados, e isso vale só para aquele tiro.
		return (node.get_meta("bullet_rids") as Array[RID]).duplicate()
	var list: Array[RID] = []
	if node is CollisionObject3D:
		list.append((node as CollisionObject3D).get_rid())
	if node and node.is_inside_tree():
		for area in node.find_children("*", "Area3D", true, false):
			list.append((area as Area3D).get_rid())
		if list.size() > 1:  # procurar na árvore a cada tiro sairia caro
			node.set_meta("bullet_rids", list.duplicate())
	return list


## Explosão com cobertura: quantos pontos do corpo enxergam o centro decide o dano.
static func explode(source: Node3D, center: Vector3, radius: float, weapon: WeaponData) -> void:
	var space := source.get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = center
	query.collision_mask = Layers.PLAYER | Layers.BOTS | Layers.PROPS | Layers.WORLD | Layers.DEBRIS
	Fx.explosion(center, radius)
	Sfx.play_at("explosion", center, 6.0)
	Events.explosion.emit(center, radius)
	Events.noise_made.emit(center, weapon.noise_radius, source, "explosion")
	var seen := {}
	for found in space.intersect_shape(query, 64):
		var body: Node3D = found.collider as Node3D
		if body == null or seen.has(body):
			continue
		seen[body] = true
		var fighter := body.is_in_group("combatants")
		var target: Vector3 = body.aim_point() if fighter else body.global_position
		var exposure := _exposure(space, center, body, target, fighter)
		if exposure <= 0.0:
			continue
		var away := target - center
		var fade := 1.0 - clampf(away.length() / radius, 0.0, 1.0)
		var info := DamageInfo.new()
		info.source = source
		info.weapon_id = weapon.id
		info.position = target
		info.direction = away.normalized() if away.length() > 0.01 else Vector3.UP
		info.normal = -info.direction
		info.amount = weapon.damage * pow(fade, 1.2) * exposure
		info.impulse = 9.0 * fade * exposure
		info.explosive = true
		if body is RigidBody3D:
			(body as RigidBody3D).apply_central_impulse((info.direction + Vector3.UP * 0.4) * info.impulse * minf(2.0, sqrt((body as RigidBody3D).mass)))
		if fighter and (not body.alive or same_side(source, body)):
			continue
		if body.has_method("take_damage"):
			var was_alive: bool = fighter and body.alive
			body.take_damage(info)
			if was_alive and body != source and source.is_in_group("player"):
				Events.hit_marker.emit(false, not body.alive)


static func _exposure(space: PhysicsDirectSpaceState3D, center: Vector3, body: Node3D, target: Vector3, fighter: bool) -> float:
	var points: Array[Vector3] = [target]
	if fighter:
		points = [target, body.eye_position(), body.global_position + Vector3.UP * 0.25]
	var open := 0.0
	for point in points:
		var ray := PhysicsRayQueryParameters3D.create(center + Vector3.UP * 0.08, point, Layers.WORLD)
		if body is CollisionObject3D:
			ray.exclude = [(body as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			open += 1.0
		# Parede fina ainda deixa passar parte da onda.
		elif Surfaces.of(hit.collider) in ["glass", "plaster", "wood"]:
			open += 0.4
	return open / points.size()
