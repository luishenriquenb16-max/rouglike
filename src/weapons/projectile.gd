class_name Projectile
extends Area2D
## Unified projectile for players, summons, enemies, and bosses.
## Supports homing, wall ricochet, piercing, boomerang return, explosions, fire pools, chain lightning, and melee cutting.

var proj_id: int = 0
var is_player_owned: bool = true
var owner_peer_id: int = 1
var is_visual_only: bool = false
var destructible_by_melee: bool = true

var direction: Vector2 = Vector2.RIGHT
var speed: float = 360.0
var damage: int = 6
var is_crit: bool = false
var knockback: float = 70.0
var max_range: float = 340.0
var traveled: float = 0.0

var pierce_left: int = 0
var bounces_left: int = 0
var homing_strength: float = 0.0
var explosion_radius: float = 0.0
var leaves_fire_pool: bool = false
var chain_lightning_targets: int = 0
var boomerang_return: bool = false
var _returning: bool = false
var element: WeaponData.ElementType = WeaponData.ElementType.NONE
var element_chance: float = 0.0
var elemental_dmg_mult: float = 1.0
var applies_mark: bool = false
var syn_elemental_prism: bool = false
var crit_chain_lightning: bool = false
var owner_node: Node2D = null

var _hit_ids: Dictionary = {}
var _sprite: AnimatedSprite2D
var _trail: Line2D
var _trail_points: Array[Vector2] = []

func configure(cfg: Dictionary) -> void:
	proj_id = int(cfg.get("id", 0))
	is_player_owned = bool(cfg.get("player_owned", true))
	owner_peer_id = int(cfg.get("owner_peer_id", 1))
	is_visual_only = bool(cfg.get("visual_only", false))
	destructible_by_melee = bool(cfg.get("destructible", not is_player_owned))

	direction = Vector2(cfg.get("dir", Vector2.RIGHT)).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	speed = float(cfg.get("speed", 360.0))
	damage = int(cfg.get("damage", 6))
	is_crit = bool(cfg.get("is_crit", false))
	knockback = float(cfg.get("knockback", 70.0))
	max_range = float(cfg.get("range", 340.0))
	pierce_left = int(cfg.get("pierce", 0))
	bounces_left = int(cfg.get("bounces", 0))
	homing_strength = float(cfg.get("homing", 0.0))
	explosion_radius = float(cfg.get("explosion_radius", 0.0))
	leaves_fire_pool = bool(cfg.get("fire_pool", false))
	chain_lightning_targets = int(cfg.get("chain_lightning", 0))
	boomerang_return = bool(cfg.get("boomerang", false))
	element = int(cfg.get("element", WeaponData.ElementType.NONE)) as WeaponData.ElementType
	element_chance = float(cfg.get("element_chance", 0.0))
	elemental_dmg_mult = float(cfg.get("elemental_mult", 1.0))
	applies_mark = bool(cfg.get("applies_mark", false))
	syn_elemental_prism = bool(cfg.get("syn_prism", false))
	crit_chain_lightning = bool(cfg.get("crit_chain", false))
	owner_node = cfg.get("owner_node", null) as Node2D

	global_position = Vector2(cfg.get("pos", Vector2.ZERO))
	rotation = direction.angle()
	z_index = 45

	# Layers
	collision_layer = (1 << 4) if is_player_owned else (1 << 5)
	collision_mask = (1 << 0) | (1 << 1) | ((1 << 3) if is_player_owned else (1 << 2))
	if not is_player_owned:
		add_to_group("enemy_projectiles")
	else:
		add_to_group("player_projectiles")

	var shape := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = float(cfg.get("radius", 4.5))
	shape.shape = c
	add_child(shape)

	var sprite_path := String(cfg.get("sprite", "res://assets/projectiles/bullet_gold.png" if is_player_owned else "res://assets/projectiles/enemy_orb_red.png"))
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = SpriteFramesBuilder.build_single_anim(sprite_path, "loop", 16, 16, 12.0, true)
	var col: Color = cfg.get("color", Color.WHITE)
	if is_player_owned:
		_sprite.modulate = col.lerp(Color.WHITE, 0.45)
	add_child(_sprite)
	_sprite.play(&"loop")

	# Crisp tracer line
	_trail = Line2D.new()
	_trail.top_level = true
	_trail.z_index = 40
	_trail.width = 2.5 if is_player_owned else 2.0
	var tc: Color = col if is_player_owned else Color(1.0, 0.22, 0.35, 0.7)
	_trail.default_color = Color(tc.r, tc.g, tc.b, 0.55)
	add_child(_trail)

	if not is_visual_only:
		body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return

	# Homing logic
	if not is_visual_only and homing_strength > 0.0 and is_player_owned and not _returning:
		var target := _find_nearest_enemy(180.0)
		if target != null:
			var desired := (target.global_position - global_position).normalized()
			direction = direction.lerp(desired, clampf(homing_strength * delta, 0.0, 1.0)).normalized()

	# Boomerang return logic
	if boomerang_return and not _returning and traveled >= max_range * 0.52:
		_returning = true
		_hit_ids.clear()
	if _returning:
		if is_instance_valid(owner_node):
			var to_owner := owner_node.global_position - global_position
			if to_owner.length() < 12.0:
				_destroy_self()
				return
			direction = to_owner.normalized()
		else:
			_destroy_self()
			return

	var step := direction * speed * delta
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(global_position, global_position + step, (1 << 0) | (1 << 1))
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var collider: Object = hit.get("collider")
		if not is_visual_only and collider != null and collider.has_method("take_prop_damage"):
			collider.call("take_prop_damage", damage, global_position)
		if bounces_left > 0:
			bounces_left -= 1
			var n: Vector2 = hit["normal"]
			direction = direction.bounce(n).normalized()
			global_position = Vector2(hit["position"]) + n * 2.5
			if syn_elemental_prism:
				damage = int(round(float(damage) * 1.25))
			AudioManager.play_sfx("deflect", 0.12, -6.0)
		else:
			global_position = Vector2(hit["position"])
			_on_impact_solid()
			return
	else:
		global_position += step

	rotation = direction.angle()
	traveled += step.length()

	_trail_points.append(global_position)
	if _trail_points.size() > 6:
		_trail_points.pop_front()
	_trail.points = PackedVector2Array(_trail_points)

	if traveled >= max_range * (1.7 if boomerang_return else 1.0):
		if explosion_radius > 0.0 and not is_visual_only:
			_trigger_explosion()
		_destroy_self()

func reflect_by_melee(new_dir: Vector2, new_owner_peer: int) -> void:
	if is_player_owned:
		return
	is_player_owned = true
	owner_peer_id = new_owner_peer
	destructible_by_melee = false
	direction = new_dir.normalized()
	speed = maxf(speed * 1.45, 280.0)
	damage = maxi(damage * 3, 10)
	traveled = 0.0
	_hit_ids.clear()
	remove_from_group("enemy_projectiles")
	add_to_group("player_projectiles")
	collision_layer = (1 << 4)
	collision_mask = (1 << 0) | (1 << 1) | (1 << 3)
	_sprite.modulate = Color("#67E8F9")
	_trail.default_color = Color(0.4, 0.9, 1.0, 0.7)

func _on_body_entered(body: Node) -> void:
	if is_visual_only or is_queued_for_deletion():
		return
	var iid := body.get_instance_id()
	if _hit_ids.has(iid):
		return

	if is_player_owned and body.is_in_group("enemies"):
		_hit_ids[iid] = true
		var final_dmg := damage if not _returning else maxi(1, int(round(float(damage) * 0.6)))
		if body.has_method("apply_hit"):
			body.call("apply_hit", {
				"damage": final_dmg,
				"is_crit": is_crit,
				"knockback": direction * knockback,
				"element": element if randf() <= maxf(element_chance, 1.0 if is_crit and element != WeaponData.ElementType.NONE else 0.0) else WeaponData.ElementType.NONE,
				"elemental_mult": elemental_dmg_mult,
				"applies_mark": applies_mark,
				"attacker_peer_id": owner_peer_id,
			})
		if chain_lightning_targets > 0 or (is_crit and crit_chain_lightning):
			_trigger_chain_lightning(body as Node2D, maxi(2, chain_lightning_targets))
		if explosion_radius > 0.0:
			_trigger_explosion()
			_destroy_self()
			return
		if pierce_left > 0:
			pierce_left -= 1
		else:
			_destroy_self()
	elif (not is_player_owned) and body.is_in_group("players"):
		_hit_ids[iid] = true
		if body.has_method("apply_enemy_damage"):
			body.call("apply_enemy_damage", damage, false, false)
		_destroy_self()
	elif body.has_method("take_prop_damage"):
		body.call("take_prop_damage", damage, global_position)
		if explosion_radius > 0.0:
			_trigger_explosion()
		if bounces_left <= 0:
			_destroy_self()

func _on_impact_solid() -> void:
	if not is_visual_only and explosion_radius > 0.0:
		_trigger_explosion()
	elif is_instance_valid(get_parent()):
		VfxSpawner.spawn_anim(get_parent(), "smoke", global_position, 0.0, Color.WHITE, 0.45)
	_destroy_self()

func _trigger_explosion() -> void:
	var parent := get_parent()
	if parent == null:
		return
	VfxSpawner.spawn_anim(parent, "explosion", global_position, 0.0, Color.WHITE, clampf(explosion_radius / 38.0, 0.7, 2.2), true)
	AudioManager.play_sfx("explosion", 0.08, -2.0)
	EventBus.camera_shake_requested.emit(4.5, 0.20)

	var enemies := get_tree().get_nodes_in_group("enemies")
	for e in enemies:
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		var dist := (e as Node2D).global_position.distance_to(global_position)
		if dist <= explosion_radius and e.has_method("apply_hit"):
			var kb_dir := ((e as Node2D).global_position - global_position).normalized()
			e.call("apply_hit", {
				"damage": damage,
				"is_crit": is_crit,
				"knockback": kb_dir * (knockback * 1.4),
				"element": element,
				"elemental_mult": elemental_dmg_mult,
				"attacker_peer_id": owner_peer_id,
			})

	for prop in get_tree().get_nodes_in_group("destructibles"):
		if is_instance_valid(prop) and prop is Node2D:
			if (prop as Node2D).global_position.distance_to(global_position) <= explosion_radius:
				if prop.has_method("take_prop_damage"):
					prop.call("take_prop_damage", damage * 2, global_position)

	if leaves_fire_pool:
		var pool := SummonEntities.FirePoolHazard.new()
		pool.global_position = global_position
		pool.damage = maxi(2, int(round(3.0 * elemental_dmg_mult)))
		pool.owner_peer_id = owner_peer_id
		parent.add_child(pool)

func _trigger_chain_lightning(first_target: Node2D, max_jumps: int) -> void:
	var visited := {first_target.get_instance_id(): true}
	var current := first_target
	var pts := PackedVector2Array([current.global_position])
	var jump_dmg := maxi(2, int(round(float(damage) * 0.55 * elemental_dmg_mult)))
	for _i in max_jumps:
		var best: Node2D = null
		var best_d := 96.0
		for e in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e) or not (e is Node2D):
				continue
			if visited.has(e.get_instance_id()):
				continue
			var d := (e as Node2D).global_position.distance_to(current.global_position)
			if d < best_d:
				best_d = d
				best = e as Node2D
		if best == null:
			break
		visited[best.get_instance_id()] = true
		pts.append(best.global_position)
		if best.has_method("apply_hit"):
			best.call("apply_hit", {
				"damage": jump_dmg,
				"is_crit": false,
				"knockback": Vector2.ZERO,
				"element": WeaponData.ElementType.LIGHTNING,
				"elemental_mult": elemental_dmg_mult,
				"attacker_peer_id": owner_peer_id,
			})
		current = best
	if pts.size() >= 2 and get_parent() != null:
		VfxSpawner.spawn_laser_beam(get_parent(), pts, Color("#FDE047"), 2.2, 0.14)

func _find_nearest_enemy(radius: float) -> Node2D:
	var best: Node2D = null
	var best_d := radius
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		if e.get("is_intangible") == true:
			continue
		var d := (e as Node2D).global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = e as Node2D
	return best

func _destroy_self() -> void:
	if not is_queued_for_deletion():
		queue_free()
