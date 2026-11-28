class_name Projectile
extends Area2D
## Unified projectile with continuous swept anti-tunneling hurtbox collision,
## wall & enemy ricochets, piercing, cluster split, sticky delayed fuse, gravitational suction,
## stationary energy/poison fields, damage trails, boomerang return, chain lightning & holy purge.

var proj_id: int = 0
var is_player_owned: bool = true
var owner_peer_id: int = 1
var is_visual_only: bool = false
var destructible_by_melee: bool = true

var direction: Vector2 = Vector2.RIGHT
var speed: float = 360.0
var hit_radius: float = 4.5
var damage: int = 6
var is_crit: bool = false
var knockback: float = 70.0
var max_range: float = 340.0
var traveled: float = 0.0

var pierce_left: int = 0
var bounces_left: int = 0
var enemy_bounces_left: int = 0
var homing_strength: float = 0.0
var explosion_radius: float = 0.0
var leaves_fire_pool: bool = false
var chain_lightning_targets: int = 0
var boomerang_return: bool = false
var _returning: bool = false

var split_count: int = 0
var split_damage_ratio: float = 0.45
var sticky_fuse_time: float = 0.0
var _stuck: bool = false
var _stuck_target: Node2D = null
var _stuck_offset: Vector2 = Vector2.ZERO
var _fuse_rem: float = 0.0

var vortex_pull_force: float = 0.0
var field_duration: float = 0.0
var leaves_damage_trail: bool = false
var _next_trail_dist: float = 28.0

var element: WeaponData.ElementType = WeaponData.ElementType.NONE
var element_chance: float = 0.0
var elemental_dmg_mult: float = 1.0
var applies_mark: bool = false
var syn_elemental_prism: bool = false
var crit_chain_lightning: bool = false
var owner_node: Node2D = null
var proj_color: Color = Color.WHITE
var proj_sprite_path: String = ""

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
	hit_radius = float(cfg.get("radius", 4.5))
	damage = int(cfg.get("damage", 6))
	is_crit = bool(cfg.get("is_crit", false))
	knockback = float(cfg.get("knockback", 70.0))
	max_range = float(cfg.get("range", 340.0))
	pierce_left = int(cfg.get("pierce", 0))
	bounces_left = int(cfg.get("bounces", 0))
	enemy_bounces_left = int(cfg.get("enemy_bounces", 0))
	homing_strength = float(cfg.get("homing", 0.0))
	explosion_radius = float(cfg.get("explosion_radius", 0.0))
	leaves_fire_pool = bool(cfg.get("fire_pool", false))
	chain_lightning_targets = int(cfg.get("chain_lightning", 0))
	boomerang_return = bool(cfg.get("boomerang", false))
	split_count = int(cfg.get("split_count", 0))
	split_damage_ratio = float(cfg.get("split_ratio", 0.45))
	sticky_fuse_time = float(cfg.get("sticky_fuse", 0.0))
	vortex_pull_force = float(cfg.get("vortex_pull", 0.0))
	field_duration = float(cfg.get("field_duration", 0.0))
	leaves_damage_trail = bool(cfg.get("damage_trail", false))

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

	collision_layer = (1 << 4) if is_player_owned else (1 << 5)
	collision_mask = (1 << 0) | (1 << 1) | ((1 << 3) if is_player_owned else (1 << 2))
	if not is_player_owned:
		add_to_group("enemy_projectiles")
	else:
		add_to_group("player_projectiles")

	var shape := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = hit_radius
	shape.shape = c
	add_child(shape)

	proj_sprite_path = String(cfg.get("sprite", "res://assets/projectiles/bullet_gold.png" if is_player_owned else "res://assets/projectiles/enemy_orb_red.png"))
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = SpriteFramesBuilder.build_single_anim(proj_sprite_path, "loop", 16, 16, 12.0, true)
	proj_color = cfg.get("color", Color.WHITE)
	if is_player_owned:
		_sprite.modulate = proj_color.lerp(Color.WHITE, 0.45)
	add_child(_sprite)
	_sprite.play(&"loop")

	# Preserved praised crisp tracer line
	_trail = Line2D.new()
	_trail.top_level = true
	_trail.z_index = 40
	_trail.width = 2.5 if is_player_owned else 2.0
	var tc: Color = proj_color if is_player_owned else Color(1.0, 0.22, 0.35, 0.7)
	_trail.default_color = Color(tc.r, tc.g, tc.b, 0.55)
	add_child(_trail)

	if not is_visual_only:
		body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return

	# Sticky bomb fuse countdown when attached to target or floor!
	if _stuck:
		if is_instance_valid(_stuck_target):
			global_position = _stuck_target.global_position + _stuck_offset
		_fuse_rem -= delta
		var blink := 1.8 if (int(_fuse_rem * 16.0) % 2 == 0) else 0.8
		_sprite.modulate = Color(blink, 0.35 * blink, 0.35 * blink, 1.0)
		if _fuse_rem <= 0.0:
			if not is_visual_only:
				_trigger_explosion()
				if split_count > 0:
					_spawn_split_children(true)
			_destroy_self()
		return

	# Homing logic toward enemy body center
	if not is_visual_only and homing_strength > 0.0 and is_player_owned and not _returning:
		var target := _find_nearest_enemy(195.0)
		if target != null:
			var tpos: Vector2 = target.call("get_hurtbox_center") if target.has_method("get_hurtbox_center") else target.global_position
			var desired := (tpos - global_position).normalized()
			direction = direction.lerp(desired, clampf(homing_strength * delta, 0.0, 1.0)).normalized()

	# In-flight gravitational pull (Singularity orbs gently tug nearby enemies!)
	if not is_visual_only and is_player_owned and vortex_pull_force > 0.0 and NetworkManager.is_host():
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e is Node2D and e.get("is_intangible") != true:
				var epos: Vector2 = e.call("get_hurtbox_center") if e.has_method("get_hurtbox_center") else (e as Node2D).global_position
				var d := epos.distance_to(global_position)
				if d > 8.0 and d < 76.0:
					(e as Node2D).global_position += (global_position - epos).normalized() * (vortex_pull_force * 0.45 * delta)

	# Boomerang return logic
	if boomerang_return and not _returning and traveled >= max_range * 0.52:
		_returning = true
		_hit_ids.clear()
	if _returning:
		if is_instance_valid(owner_node):
			var to_owner := (owner_node.global_position + Vector2(0, -4)) - global_position
			if to_owner.length() < 12.0:
				_destroy_self()
				return
			direction = to_owner.normalized()
		else:
			_destroy_self()
			return

	var prev_pos := global_position
	var step := direction * speed * delta
	var next_pos := prev_pos + step

	# 1. Raycast against walls & solid destructible props along [prev_pos, next_pos]
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(prev_pos, next_pos, (1 << 0) | (1 << 1))
	q.collide_with_areas = false
	var wall_hit := space.intersect_ray(q)
	var max_t := 1.0
	if not wall_hit.is_empty():
		var wpos := Vector2(wall_hit["position"])
		max_t = clampf(prev_pos.distance_to(wpos) / maxf(0.001, step.length()), 0.0, 1.0)

	var effective_end := prev_pos.lerp(next_pos, max_t)

	# 2. Continuous Swept Anti-Tunneling check against Anatomical Hurtboxes BEFORE wall impact!
	if not is_visual_only:
		if is_player_owned:
			if _sweep_enemies_along_segment(prev_pos, effective_end):
				return
		else:
			if _sweep_players_along_segment(prev_pos, effective_end):
				return

	# 3. Resolve wall / prop collision if reached
	if not wall_hit.is_empty():
		var collider: Object = wall_hit.get("collider")
		if not is_visual_only and collider != null and collider.has_method("take_prop_damage"):
			collider.call("take_prop_damage", damage, effective_end)
		if sticky_fuse_time > 0.0 and not is_visual_only:
			global_position = effective_end
			_arm_sticky(null)
			return
		if bounces_left > 0:
			bounces_left -= 1
			var n: Vector2 = wall_hit["normal"]
			direction = direction.bounce(n).normalized()
			global_position = effective_end + n * 2.5
			if syn_elemental_prism:
				damage = int(round(float(damage) * 1.25))
			AudioManager.play_sfx("deflect", 0.12, -6.0)
		else:
			global_position = effective_end
			_on_impact_solid()
			return
	else:
		global_position = next_pos

	rotation = direction.angle()
	traveled += step.length()

	# Leave damaging spark trail if configured
	if not is_visual_only and leaves_damage_trail and traveled >= _next_trail_dist and get_parent() != null:
		_next_trail_dist += 30.0
		var spark := SummonEntities.FirePoolHazard.new()
		spark.global_position = global_position
		spark.radius = 16.0
		spark.lifetime = 1.15
		spark.damage = maxi(2, int(round(float(damage) * 0.35)))
		spark.owner_peer_id = owner_peer_id
		get_parent().add_child(spark)

	_trail_points.append(global_position)
	if _trail_points.size() > 6:
		_trail_points.pop_front()
	_trail.points = PackedVector2Array(_trail_points)

	if traveled >= max_range * (1.7 if boomerang_return else 1.0):
		if not is_visual_only:
			if sticky_fuse_time > 0.0:
				_arm_sticky(null)
				return
			_spawn_impact_fields_and_splits(true)
			if explosion_radius > 0.0:
				_trigger_explosion()
		_destroy_self()

func _sweep_enemies_along_segment(p0: Vector2, p1: Vector2) -> bool:
	var candidates: Array[Dictionary] = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		if e.get("is_intangible") == true:
			continue
		var iid := e.get_instance_id()
		if _hit_ids.has(iid):
			continue
		if e.has_method("intersects_segment"):
			var res: Dictionary = e.call("intersects_segment", p0, p1, hit_radius)
			if bool(res.get("hit", false)):
				candidates.append({"enemy": e, "t": float(res.get("t", 0.0)), "point": Vector2(res.get("point", p1))})
		else:
			var closest := Geometry2D.get_closest_point_to_segment((e as Node2D).global_position, p0, p1)
			if closest.distance_to((e as Node2D).global_position) <= 10.0 + hit_radius:
				var t := p0.distance_to(closest) / maxf(0.001, p0.distance_to(p1))
				candidates.append({"enemy": e, "t": t, "point": closest})

	if candidates.is_empty():
		return false

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	for hit_info in candidates:
		var enemy: Node = hit_info["enemy"]
		if not is_instance_valid(enemy):
			continue
		global_position = hit_info["point"]
		if _apply_enemy_impact(enemy):
			return true # Projectile terminated, stuck, or redirected!
	return false

func _sweep_players_along_segment(p0: Vector2, p1: Vector2) -> bool:
	for pl in get_tree().get_nodes_in_group("players"):
		if not is_instance_valid(pl) or not (pl is Node2D):
			continue
		var iid := pl.get_instance_id()
		if _hit_ids.has(iid):
			continue
		var hc: HealthComponent = pl.get("health")
		if hc != null and (hc.is_downed or hc.is_dead):
			continue
		var pcenter := (pl as Node2D).global_position + Vector2(0, -5)
		var closest := Geometry2D.get_closest_point_to_segment(pcenter, p0, p1)
		if closest.distance_to(pcenter) <= 6.0 + hit_radius:
			_hit_ids[iid] = true
			global_position = closest
			if pl.has_method("apply_enemy_damage"):
				pl.call("apply_enemy_damage", damage, false, false)
			_destroy_self()
			return true
	return false

func _apply_enemy_impact(body: Node) -> bool:
	var iid := body.get_instance_id()
	if _hit_ids.has(iid):
		return false
	_hit_ids[iid] = true

	# Sticky fuse attaches to the hit enemy before detonating!
	if sticky_fuse_time > 0.0:
		_arm_sticky(body as Node2D)
		return true

	var final_dmg := damage if not _returning else maxi(1, int(round(float(damage) * 0.65)))
	var elem_applied := element if randf() <= maxf(element_chance, 1.0 if (is_crit and element != WeaponData.ElementType.NONE) else 0.0) else WeaponData.ElementType.NONE
	if body.has_method("apply_hit"):
		body.call("apply_hit", {
			"damage": final_dmg,
			"is_crit": is_crit,
			"knockback": direction * knockback,
			"element": elem_applied,
			"elemental_mult": elemental_dmg_mult,
			"applies_mark": applies_mark,
			"impact_pos": global_position,
			"attacker_peer_id": owner_peer_id,
		})

	# Holy critical/radiant smite purges nearby enemy bullets!
	if element == WeaponData.ElementType.HOLY and (is_crit or element_chance >= 0.45):
		_trigger_holy_purge(global_position, 40.0)

	if chain_lightning_targets > 0 or (is_crit and crit_chain_lightning):
		_trigger_chain_lightning(body as Node2D, maxi(2, chain_lightning_targets))

	_spawn_impact_fields_and_splits(false)

	if explosion_radius > 0.0:
		_trigger_explosion()
		_destroy_self()
		return true

	# Enemy-to-enemy ricochet!
	if enemy_bounces_left > 0:
		var nxt := _find_nearest_unhit_enemy(128.0)
		if nxt != null:
			enemy_bounces_left -= 1
			var npos: Vector2 = nxt.call("get_hurtbox_center") if nxt.has_method("get_hurtbox_center") else nxt.global_position
			direction = (npos - global_position).normalized()
			damage = int(round(float(damage) * 1.18))
			traveled = maxf(0.0, traveled - 90.0)
			AudioManager.play_sfx("deflect", 0.10, -5.0)
			return true

	if pierce_left > 0:
		pierce_left -= 1
		return false

	_destroy_self()
	return true

func _arm_sticky(target: Node2D) -> void:
	_stuck = true
	_fuse_rem = sticky_fuse_time
	_stuck_target = target
	if target != null:
		_stuck_offset = global_position - target.global_position
	AudioManager.play_sfx("ui_click", 0.1, -3.0)

func reflect_by_melee(new_dir: Vector2, new_owner_peer: int) -> void:
	if is_player_owned:
		return
	is_player_owned = true
	owner_peer_id = new_owner_peer
	destructible_by_melee = false
	direction = new_dir.normalized()
	speed = maxf(speed * 1.45, 290.0)
	damage = maxi(damage * 3, 12)
	traveled = 0.0
	_hit_ids.clear()
	remove_from_group("enemy_projectiles")
	add_to_group("player_projectiles")
	collision_layer = (1 << 4)
	collision_mask = (1 << 0) | (1 << 1) | (1 << 3)
	_sprite.modulate = Color("#67E8F9")
	_trail.default_color = Color(0.4, 0.9, 1.0, 0.7)

func _on_body_entered(body: Node) -> void:
	if is_visual_only or is_queued_for_deletion() or _stuck:
		return
	if is_player_owned and body.is_in_group("enemies"):
		_apply_enemy_impact(body)
	elif (not is_player_owned) and body.is_in_group("players"):
		var iid := body.get_instance_id()
		if _hit_ids.has(iid):
			return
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
	if not is_visual_only:
		_spawn_impact_fields_and_splits(true)
		if explosion_radius > 0.0:
			_trigger_explosion()
		elif is_instance_valid(get_parent()):
			VfxSpawner.spawn_anim(get_parent(), "smoke", global_position, 0.0, Color.WHITE, 0.45)
	_destroy_self()

func _spawn_impact_fields_and_splits(radial_split: bool) -> void:
	var parent := get_parent()
	if parent == null:
		return
	if field_duration > 0.0:
		if element == WeaponData.ElementType.POISON:
			var pp := SummonEntities.PoisonPoolHazard.new()
			pp.global_position = global_position
			pp.lifetime = field_duration
			pp.damage = maxi(2, int(round(float(damage) * 0.35 * elemental_dmg_mult)))
			pp.owner_peer_id = owner_peer_id
			parent.add_child(pp)
		else:
			var af := SummonEntities.ArcaneFieldZone.new()
			af.global_position = global_position
			af.lifetime = field_duration
			af.radius = maxf(42.0, explosion_radius if explosion_radius > 0.0 else 48.0)
			af.damage = maxi(3, int(round(float(damage) * 0.38 * elemental_dmg_mult)))
			af.pull_force = vortex_pull_force
			af.element = element if element != WeaponData.ElementType.NONE else WeaponData.ElementType.ARCANE
			af.color = proj_color
			af.owner_peer_id = owner_peer_id
			af.detonate_on_end = (vortex_pull_force > 0.0)
			parent.add_child(af)
		field_duration = 0.0

	if split_count > 0:
		_spawn_split_children(radial_split)

func _spawn_split_children(radial: bool) -> void:
	var parent := get_parent()
	if parent == null or split_count <= 0:
		return
	var n := split_count
	split_count = 0 # Prevent recursive infinite split
	var sub_dmg := maxi(2, int(round(float(damage) * split_damage_ratio)))
	for i in n:
		var ang := 0.0
		if radial or n >= 5:
			ang = direction.angle() + TAU * (float(i) / float(n))
		else:
			var t := float(i) / maxf(1.0, float(n - 1))
			ang = direction.angle() + lerpf(-0.48, 0.48, t)
		var sub := Projectile.new()
		sub.configure({
			"player_owned": is_player_owned,
			"owner_peer_id": owner_peer_id,
			"pos": global_position + Vector2.from_angle(ang) * 6.0,
			"dir": Vector2.from_angle(ang),
			"speed": speed * 0.92,
			"damage": sub_dmg,
			"is_crit": is_crit,
			"range": 150.0,
			"radius": 3.5,
			"element": element,
			"element_chance": element_chance * 0.75,
			"elemental_mult": elemental_dmg_mult,
			"sprite": proj_sprite_path,
			"color": proj_color,
		})
		sub._hit_ids = _hit_ids.duplicate()
		parent.add_child(sub)

func _trigger_explosion() -> void:
	var parent := get_parent()
	if parent == null:
		return
	VfxSpawner.spawn_anim(parent, "explosion", global_position, 0.0, Color.WHITE, clampf(explosion_radius / 38.0, 0.7, 2.2), true)
	AudioManager.play_sfx("explosion", 0.08, -2.0)
	EventBus.camera_shake_requested.emit(4.2, 0.18)
	CombatDebugOverlay.record_aoe(global_position, explosion_radius, "Blast")

	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		var hit_ok := bool(e.call("intersects_circle", global_position, explosion_radius)) if e.has_method("intersects_circle") else ((e as Node2D).global_position.distance_to(global_position) <= explosion_radius)
		if hit_ok and e.has_method("apply_hit"):
			var bpos: Vector2 = e.call("get_hurtbox_center") if e.has_method("get_hurtbox_center") else (e as Node2D).global_position
			var kb_dir := (bpos - global_position).normalized()
			e.call("apply_hit", {
				"damage": damage,
				"is_crit": is_crit,
				"knockback": kb_dir * (knockback * 1.35),
				"element": element,
				"elemental_mult": elemental_dmg_mult,
				"applies_mark": applies_mark,
				"impact_pos": bpos,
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

	if element == WeaponData.ElementType.HOLY:
		_trigger_holy_purge(global_position, explosion_radius + 14.0)

func _trigger_holy_purge(center: Vector2, rad: float) -> void:
	if get_parent() != null:
		VfxSpawner.spawn_anim(get_parent(), "heal_pulse", center, 0.0, Color("#FEF08A"), clampf(rad / 32.0, 0.7, 1.5), true)
	for p in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(p) and p is Node2D and (p as Node2D).global_position.distance_to(center) <= rad:
			p.queue_free()

func _trigger_chain_lightning(first_target: Node2D, max_jumps: int) -> void:
	var visited := {first_target.get_instance_id(): true}
	var current := first_target
	var cpos: Vector2 = current.call("get_hurtbox_center") if current.has_method("get_hurtbox_center") else current.global_position
	var pts := PackedVector2Array([cpos])
	var jump_dmg := maxi(2, int(round(float(damage) * 0.58 * elemental_dmg_mult)))
	for _i in max_jumps:
		var best: Node2D = null
		var best_d := 104.0
		for e in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e) or not (e is Node2D):
				continue
			if visited.has(e.get_instance_id()) or e.get("is_intangible") == true:
				continue
			var epos: Vector2 = e.call("get_hurtbox_center") if e.has_method("get_hurtbox_center") else (e as Node2D).global_position
			var d := epos.distance_to(cpos)
			if d < best_d:
				best_d = d
				best = e as Node2D
		if best == null:
			break
		visited[best.get_instance_id()] = true
		cpos = best.call("get_hurtbox_center") if best.has_method("get_hurtbox_center") else best.global_position
		pts.append(cpos)
		if best.has_method("apply_hit"):
			best.call("apply_hit", {
				"damage": jump_dmg,
				"is_crit": false,
				"knockback": Vector2.ZERO,
				"element": WeaponData.ElementType.LIGHTNING,
				"elemental_mult": elemental_dmg_mult,
				"impact_pos": cpos,
				"attacker_peer_id": owner_peer_id,
			})
		current = best
	if pts.size() >= 2 and get_parent() != null:
		VfxSpawner.spawn_laser_beam(get_parent(), pts, Color("#FDE047"), 2.2, 0.14)

func _find_nearest_enemy(radius: float) -> Node2D:
	var best: Node2D = null
	var best_d := radius
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not (e is Node2D) or e.get("is_intangible") == true:
			continue
		var epos: Vector2 = e.call("get_hurtbox_center") if e.has_method("get_hurtbox_center") else (e as Node2D).global_position
		var d := epos.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = e as Node2D
	return best

func _find_nearest_unhit_enemy(radius: float) -> Node2D:
	var best: Node2D = null
	var best_d := radius
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not (e is Node2D) or e.get("is_intangible") == true:
			continue
		if _hit_ids.has(e.get_instance_id()):
			continue
		var epos: Vector2 = e.call("get_hurtbox_center") if e.has_method("get_hurtbox_center") else (e as Node2D).global_position
		var d := epos.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = e as Node2D
	return best

func _destroy_self() -> void:
	if not is_queued_for_deletion():
		queue_free()
