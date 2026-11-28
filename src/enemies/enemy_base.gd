class_name EnemyController
extends CharacterBody2D
## Modular AI Enemy & Multi-Phase Boss Controller (Host-Authoritative).
## Features:
## - Dedicated Anatomical Hurtboxes (Circle, Rect, Capsule) separated from foot wall-collider
## - Smart raycast obstacle-avoidance & LOS repositioning
## - 18 tactical enemy AI behaviors, Elite Champion variants, and 5 Multi-Phase World Bosses!

signal enemy_died(enemy: EnemyController)

var enemy_net_id: int = 0
var enemy_id: String = "skeleton_acolyte"
var data: EnemyData
var room_bounds: Rect2 = Rect2()
var health: HealthComponent
var status_effects: StatusEffectComponent

var is_elite: bool = false
var is_summoned_minion: bool = false
var is_intangible: bool = false
var _intangible_timer: float = 0.0
var _enraged: bool = false
var _guardian_shield_active: bool = false
var boss_phase: int = 1
var _state: String = "CHASE" # CHASE, TELEGRAPH, ATTACK, RECOVER, PHASE_DASH
var _state_timer: float = 0.0
var _atk_cd: float = 0.8
var _strafe_dir: float = 1.0
var _strafe_switch_t: float = 1.4
var _knockback_vel: Vector2 = Vector2.ZERO
var _hit_flash_t: float = 0.0
var _spiral_angle: float = 0.0
var _boss_pattern_idx: int = 0
var _summoned_count: int = 0
var _last_attacker_peer: int = 1
var _sync_t: float = 0.0
var _target_net_pos: Vector2 = Vector2.ZERO
var _has_net_pos: bool = false

var _sprite: AnimatedSprite2D
var _hp_bar: Node2D
var _proj_parent: Node = null
var _world_ref: Node = null

func setup(p_net_id: int, p_enemy_id: String, world_pos: Vector2, p_bounds: Rect2, proj_parent: Node, world_ref: Node, p_elite: bool = false, p_summoned: bool = false) -> void:
	enemy_net_id = p_net_id
	enemy_id = p_enemy_id
	is_elite = p_elite
	is_summoned_minion = p_summoned
	data = ContentDB.get_enemy(enemy_id)
	if data == null:
		data = ContentDB.get_enemy("skeleton_acolyte")
	room_bounds = p_bounds
	_proj_parent = proj_parent
	_world_ref = world_ref

	name = "Enemy_%d" % enemy_net_id
	global_position = world_pos
	add_to_group("enemies")
	if data.is_boss:
		add_to_group("bosses")
	if data.ai_type == EnemyData.AIType.GUARDIAN_PROTECTOR:
		add_to_group("enemy_guardians")
	z_index = 34 if not data.is_boss else 38
	collision_layer = (1 << 3)
	collision_mask = (1 << 0) if data.ai_type in [EnemyData.AIType.BOSS_SPECTER, EnemyData.AIType.BLINK_ASSASSIN] else ((1 << 0) | (1 << 1))

	var hp_mult := GameManager.get_boss_hp_mult() if data.is_boss else GameManager.get_difficulty_hp_mult()
	if is_elite and not data.is_boss:
		hp_mult *= 1.55
	var scaled_hp := maxi(6, int(round(float(data.max_hp) * hp_mult)))

	health = HealthComponent.new()
	add_child(health)
	health.configure(scaled_hp, data.max_armor + (4 if is_elite else 0), 0, false)
	health.died.connect(_on_died)

	status_effects = StatusEffectComponent.new()
	status_effects.is_boss = data.is_boss
	add_child(status_effects)
	status_effects.dot_tick.connect(_on_dot_tick)
	status_effects.reaction_triggered.connect(_on_elemental_reaction)

	_strafe_dir = 1.0 if randf() > 0.5 else -1.0
	_atk_cd = randf_range(0.45, data.attack_cooldown * 0.85)

	_build_visuals()
	if data.is_boss:
		EventBus.boss_started.emit(data.display_name, health.max_hp)
		EventBus.boss_hp_changed.emit(health.hp, health.max_hp, 1)
		AudioManager.play_sfx("boss_roar", 0.04, 0.0)

func _build_visuals() -> void:
	# Compact navigation collider at feet (0, 0) so enemies never snag on doorways/pillars
	var col := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = data.collision_radius
	col.shape = sh
	add_child(col)

	var shadow := _ShadowDisc.new()
	shadow.radius = data.collision_radius + 3.0
	shadow.is_elite = is_elite
	shadow.position = Vector2(0, 2.0)
	add_child(shadow)

	_sprite = AnimatedSprite2D.new()
	if data.is_boss:
		_sprite.sprite_frames = SpriteFramesBuilder.build_boss_frames(data.id)
		_sprite.offset = Vector2(0, -10)
	else:
		var cell := data.sprite_cell_size if data.sprite_cell_size > 0 else (48 if data.id in ["iron_colossus", "dread_juggernaut"] else 32)
		_sprite.sprite_frames = SpriteFramesBuilder.build_enemy_frames(data.biome_id, data.id, cell)
		_sprite.offset = Vector2(0, -10 if cell == 32 else -16)
		if is_elite:
			_sprite.scale = Vector2(1.12, 1.12)
	add_child(_sprite)
	_sprite.play(&"idle")

	if not data.is_boss:
		_hp_bar = _MiniHpBar.new()
		_hp_bar.enemy_ref = self
		var cell_h := data.sprite_cell_size if data.sprite_cell_size > 0 else 32
		_hp_bar.position = Vector2(0, -25 if cell_h == 32 else -39)
		_hp_bar.z_index = 12
		add_child(_hp_bar)

# --- Exact Anatomical Hurtbox Geometry Queries (Zero-Tunneling!) ---
func get_hurtbox_center() -> Vector2:
	var scale_f := 1.12 if (is_elite and not data.is_boss) else 1.0
	return global_position + data.hurtbox_offset * scale_f

func get_hurtbox_extents() -> Vector2:
	var scale_f := 1.12 if (is_elite and not data.is_boss) else 1.0
	return data.hurtbox_size * scale_f

func intersects_segment(p0: Vector2, p1: Vector2, proj_radius: float) -> Dictionary:
	var c := get_hurtbox_center()
	var sz := get_hurtbox_extents()
	var seg_len := p0.distance_to(p1)

	if data.hurtbox_shape == EnemyData.HurtboxShape.CIRCLE:
		var r := sz.x * 0.5 + proj_radius
		var q := Geometry2D.get_closest_point_to_segment(c, p0, p1)
		if q.distance_to(c) <= r:
			var t := p0.distance_to(q) / maxf(0.001, seg_len)
			return {"hit": true, "t": clampf(t, 0.0, 1.0), "point": q}
		return {"hit": false}

	elif data.hurtbox_shape == EnemyData.HurtboxShape.RECT:
		var exp_rect := Rect2(c - sz * 0.5 - Vector2(proj_radius, proj_radius), sz + Vector2(proj_radius * 2.0, proj_radius * 2.0))
		if exp_rect.has_point(p0):
			return {"hit": true, "t": 0.0, "point": p0}
		# Slab clipping (Liang-Barsky) for segment [p0, p1] against Minkowski-expanded AABB!
		var d := p1 - p0
		var tmin := 0.0
		var tmax := 1.0
		for axis in 2:
			var origin_a := p0[axis]
			var dir_a := d[axis]
			var min_a := exp_rect.position[axis]
			var max_a := exp_rect.end[axis]
			if absf(dir_a) < 0.0001:
				if origin_a < min_a or origin_a > max_a:
					return {"hit": false}
			else:
				var inv := 1.0 / dir_a
				var t1 := (min_a - origin_a) * inv
				var t2 := (max_a - origin_a) * inv
				if t1 > t2:
					var tmp := t1
					t1 = t2
					t2 = tmp
				tmin = maxf(tmin, t1)
				tmax = minf(tmax, t2)
				if tmin > tmax:
					return {"hit": false}
		var hit_pt := p0 + d * clampf(tmin, 0.0, 1.0)
		return {"hit": true, "t": clampf(tmin, 0.0, 1.0), "point": hit_pt}

	else: # CAPSULE (vertical spine segment [top_c, bot_c] with radius r)
		var r := sz.x * 0.5 + proj_radius
		var hh := maxf(0.0, sz.y * 0.5 - sz.x * 0.5)
		var s0 := c - Vector2(0, hh)
		var s1 := c + Vector2(0, hh)
		var pair := Geometry2D.get_closest_points_between_segments(p0, p1, s0, s1)
		if pair.size() >= 2 and pair[0].distance_to(pair[1]) <= r:
			var t := p0.distance_to(pair[0]) / maxf(0.001, seg_len)
			return {"hit": true, "t": clampf(t, 0.0, 1.0), "point": pair[0]}
		return {"hit": false}

func intersects_circle(center: Vector2, radius: float) -> bool:
	return bool(intersects_segment(center, center, radius).get("hit", false))

func intersects_melee_arc(origin: Vector2, aim_dir: Vector2, reach: float, arc_half_rad: float) -> bool:
	var c := get_hurtbox_center()
	var sz := get_hurtbox_extents()
	var body_rad := maxf(sz.x, sz.y) * 0.45
	var delta_v := c - origin
	var dist := delta_v.length()
	if dist > reach + body_rad:
		return false
	if dist <= 16.0 + sz.x * 0.35 or arc_half_rad >= PI - 0.05:
		return true
	var ang := absf(aim_dir.angle_to(delta_v.normalized()))
	# Allow angular tolerance proportional to hurtbox width at current distance!
	var angular_pad := atan2(sz.x * 0.55, maxf(8.0, dist))
	return ang <= (arc_half_rad + angular_pad)

# --- Physics & AI ---
func _physics_process(delta: float) -> void:
	if health.is_dead:
		return

	if _hit_flash_t > 0.0:
		_hit_flash_t = maxf(0.0, _hit_flash_t - delta)

	if not NetworkManager.is_host():
		if _has_net_pos:
			global_position = global_position.lerp(_target_net_pos, clampf(delta * 14.0, 0.0, 1.0))
		_update_tint()
		return

	status_effects.tick(delta)
	_atk_cd = maxf(0.0, _atk_cd - delta)

	# Check Guardian Protector aura from nearby Moss Golem / Dread Juggernaut
	_guardian_shield_active = false
	if data.ai_type != EnemyData.AIType.GUARDIAN_PROTECTOR and not data.is_boss:
		for g in get_tree().get_nodes_in_group("enemy_guardians"):
			if is_instance_valid(g) and g != self and (g as Node2D).global_position.distance_to(global_position) <= 95.0:
				_guardian_shield_active = true
				break

	# Low-HP Enrage for Berserk / Hopper / Colossus enemies!
	var hp_ratio := float(health.hp) / maxf(1.0, float(health.max_hp))
	if not _enraged and not data.is_boss and hp_ratio <= 0.45:
		if data.ai_type in [EnemyData.AIType.BERSERK_CASTER, EnemyData.AIType.ARMORED_COLOSSUS, EnemyData.AIType.EXPLODING_HOPPER]:
			_enraged = true
			EventBus.floating_text.emit(get_hurtbox_center(), "FÚRIA!", Color("#FF2A4B"))

	# Hard failsafe: boss/enemy can NEVER remain intangible indefinitely
	if is_intangible:
		_intangible_timer -= delta
		if _intangible_timer <= 0.0:
			is_intangible = false
			if _state == "PHASE_DASH":
				_state = "RECOVER"
				_state_timer = 0.60
			if _proj_parent != null:
				VfxSpawner.spawn_anim(_proj_parent, "magic_cast", get_hurtbox_center(), 0.0, Color("#C084FC"), 1.0)

	if _knockback_vel.length() > 2.0:
		_knockback_vel = _knockback_vel.lerp(Vector2.ZERO, clampf(delta * 10.0, 0.0, 1.0))
	else:
		_knockback_vel = Vector2.ZERO

	if status_effects.is_immobilized():
		velocity = _knockback_vel
		move_and_slide()
		_update_tint()
		return

	var target := _find_nearest_visible_player()
	if data.is_boss:
		_tick_boss_ai(delta, target)
	else:
		_tick_common_ai(delta, target)

	if room_bounds.size != Vector2.ZERO:
		global_position.x = clampf(global_position.x, room_bounds.position.x + 12.0, room_bounds.end.x - 12.0)
		global_position.y = clampf(global_position.y, room_bounds.position.y + 12.0, room_bounds.end.y - 12.0)

	_update_tint()
	if _hp_bar != null:
		_hp_bar.queue_redraw()

	if NetworkManager.is_multiplayer_active():
		_sync_t += delta
		if _sync_t >= 0.05:
			_sync_t = 0.0
			_rpc_sync_enemy.rpc(global_position, _sprite.flip_h, String(_sprite.animation), health.hp, health.armor, is_intangible, boss_phase)

func _steer_around_obstacles(desired_dir: Vector2) -> Vector2:
	if desired_dir.length_squared() < 0.01:
		return Vector2.ZERO
	var space := get_world_2d().direct_space_state
	var mask := (1 << 0) | (1 << 1)
	var q0 := PhysicsRayQueryParameters2D.create(global_position, global_position + desired_dir * 20.0, mask)
	q0.exclude = [get_rid()]
	if space.intersect_ray(q0).is_empty():
		return desired_dir
	for angle_deg in [42.0 * _strafe_dir, -42.0 * _strafe_dir, 82.0 * _strafe_dir, -82.0 * _strafe_dir]:
		var cand := desired_dir.rotated(deg_to_rad(angle_deg))
		var qc := PhysicsRayQueryParameters2D.create(global_position, global_position + cand * 20.0, mask)
		qc.exclude = [get_rid()]
		if space.intersect_ray(qc).is_empty():
			return cand
	return -desired_dir * 0.5

func _has_line_of_sight(target: Node2D) -> bool:
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(get_hurtbox_center(), target.global_position + Vector2(0, -5), (1 << 0) | (1 << 1))
	q.exclude = [get_rid()]
	return space.intersect_ray(q).is_empty()

func _tick_common_ai(delta: float, target: Node2D) -> void:
	if target == null:
		velocity = _knockback_vel
		move_and_slide()
		_play_anim(&"idle")
		return

	var to_t := target.global_position - global_position
	var dist := to_t.length()
	var dir := to_t.normalized() if dist > 1.0 else Vector2.RIGHT
	_sprite.flip_h = dir.x < 0.0
	var enrage_spd := 1.28 if _enraged else 1.0
	var spd := data.move_speed * enrage_spd * GameManager.get_difficulty_speed_mult() * status_effects.get_speed_multiplier()

	if _state == "TELEGRAPH":
		_state_timer -= delta
		velocity = _knockback_vel * 0.45
		move_and_slide()
		if _state_timer <= 0.0:
			_execute_common_attack(target, dir)
			_state = "CHASE"
			var cd_scale := (0.72 if _enraged else 1.0) * (0.85 if is_elite else 1.0)
			_atk_cd = (data.attack_cooldown * cd_scale) / GameManager.get_difficulty_speed_mult()
		return

	var dodge_vec := Vector2.ZERO
	if data.ai_type in [EnemyData.AIType.DODGING_ZAPPER, EnemyData.AIType.BLINK_ASSASSIN]:
		dodge_vec = _compute_projectile_dodge()

	var move_dir := Vector2.ZERO
	var has_los := _has_line_of_sight(target)

	match data.ai_type:
		EnemyData.AIType.STATIC_TURRET:
			move_dir = Vector2.ZERO
		EnemyData.AIType.FLANK_SWARMER:
			# Surrounds player along a wide flanking curve until close!
			var flank_angle := clampf((dist - 28.0) / 95.0, 0.0, 1.0) * (PI * 0.36 * _strafe_dir)
			move_dir = dir.rotated(flank_angle)
		EnemyData.AIType.GUARDIAN_PROTECTOR:
			# Advances steadily between allies and player
			move_dir = dir if dist > data.preferred_distance else dir.rotated(PI * 0.5 * _strafe_dir) * 0.4
		EnemyData.AIType.MELEE_CHASER, EnemyData.AIType.EXPLODING_HOPPER, EnemyData.AIType.SHIELD_CORSAIR, EnemyData.AIType.ARMORED_COLOSSUS, EnemyData.AIType.BLINK_ASSASSIN:
			if dist > data.preferred_distance:
				move_dir = dir
			else:
				move_dir = dir.rotated(PI * 0.5 * _strafe_dir) * 0.5
		_:
			_strafe_switch_t -= delta
			if _strafe_switch_t <= 0.0:
				_strafe_switch_t = randf_range(1.0, 2.0)
				_strafe_dir = -_strafe_dir
			if not has_los:
				move_dir = dir.rotated(PI * 0.42 * _strafe_dir)
			elif dist > data.preferred_distance + 24.0:
				move_dir = dir
			elif dist < data.preferred_distance - 26.0:
				move_dir = -dir * 0.85
			else:
				move_dir = dir.rotated(PI * 0.5 * _strafe_dir) * 0.80

	if dodge_vec != Vector2.ZERO:
		move_dir = (move_dir * 0.35 + dodge_vec * 1.15).normalized()
	elif move_dir != Vector2.ZERO:
		move_dir = _steer_around_obstacles(move_dir.normalized())

	velocity = move_dir * spd + _knockback_vel
	move_and_slide()
	_play_anim(&"walk" if velocity.length() > 5.0 else &"idle")

	if _atk_cd <= 0.0 and dist <= data.attack_range and (has_los or data.ai_type in [EnemyData.AIType.BOMB_LOBBER, EnemyData.AIType.HAZARD_CASTER, EnemyData.AIType.DRONE_SUMMONER, EnemyData.AIType.BLINK_ASSASSIN]):
		_state = "TELEGRAPH"
		_state_timer = data.telegraph_time
		_play_anim(&"attack")
		if data.ai_type == EnemyData.AIType.LASER_SNIPER:
			BulletPatternEmitter.spawn_telegraphed_laser(_proj_parent, get_hurtbox_center(), dir, 275.0, data.telegraph_time, data.damage)
		elif data.ai_type == EnemyData.AIType.BLINK_ASSASSIN:
			VfxSpawner.spawn_ground_warning(_proj_parent, target.global_position - dir * 24.0, 20.0, data.telegraph_time, Color(0.75, 0.25, 1.0, 0.9))

func _execute_common_attack(target: Node2D, dir: Vector2) -> void:
	if not is_instance_valid(target):
		return
	var origin := get_hurtbox_center()
	var pspd := data.projectile_speed * GameManager.get_difficulty_speed_mult()
	var elite_bonus := 1 if is_elite else 0

	match data.ai_type:
		EnemyData.AIType.MELEE_CHASER, EnemyData.AIType.EXPLODING_HOPPER, EnemyData.AIType.FLANK_SWARMER:
			if target.global_position.distance_to(global_position) <= data.attack_range + 14.0:
				if target.has_method("apply_enemy_damage"):
					target.call("apply_enemy_damage", data.damage, true, false)
			_knockback_vel = dir * 105.0
			if is_elite:
				BulletPatternEmitter.fire_fan(_proj_parent, origin, dir, 3, 36.0, 145.0, maxi(1, data.damage - 1), true)

		EnemyData.AIType.GUARDIAN_PROTECTOR:
			BulletPatternEmitter.fire_ring(_proj_parent, origin, 6 + elite_bonus * 2, pspd * 0.85, data.damage, _spiral_angle, false)
			_spiral_angle += 0.4
			VfxSpawner.spawn_anim(_proj_parent, "heal_pulse", origin, 0.0, Color("#4ADE80"), 0.85)

		EnemyData.AIType.HAZARD_CASTER:
			var lpos := target.global_position + Vector2(randf_range(-16, 16), randf_range(-16, 16))
			var sp := SummonEntities.PoisonPoolHazard.new()
			sp.global_position = lpos
			sp.radius = 28.0
			sp.lifetime = 3.4
			sp.damage = maxi(1, data.damage - 1)
			sp.is_enemy_hazard = true
			if _proj_parent != null:
				_proj_parent.add_child(sp)
			BulletPatternEmitter.fire_fan(_proj_parent, origin, dir, 2 + elite_bonus, 24.0, pspd, data.damage, false)

		EnemyData.AIType.RANGED_STRAFER:
			BulletPatternEmitter.fire_fan(_proj_parent, origin + dir * 8.0, dir, 1 + elite_bonus, 14.0, pspd, data.damage, true)

		EnemyData.AIType.COVER_BURSTER:
			BulletPatternEmitter.fire_fan(_proj_parent, origin + dir * 8.0, dir, 3 + elite_bonus, 30.0, pspd, data.damage, false)

		EnemyData.AIType.SHIELD_CORSAIR:
			if target.global_position.distance_to(global_position) <= 30.0 and target.has_method("apply_enemy_damage"):
				target.call("apply_enemy_damage", data.damage, true, false)
			else:
				BulletPatternEmitter.fire_fan(_proj_parent, origin + dir * 8.0, dir, 2 + elite_bonus, 18.0, pspd, data.damage, true)

		EnemyData.AIType.BOMB_LOBBER:
			var lead_pos := target.global_position + Vector2(randf_range(-16.0, 16.0), randf_range(-16.0, 16.0))
			BulletPatternEmitter.spawn_telegraphed_bomb(_proj_parent, lead_pos, 30.0, 0.82, data.damage)

		EnemyData.AIType.STATIC_TURRET:
			_boss_pattern_idx += 1
			if _boss_pattern_idx % 2 == 0:
				BulletPatternEmitter.fire_ring(_proj_parent, origin, 8 + elite_bonus * 2, pspd * 0.88, data.damage, _spiral_angle, false)
				_spiral_angle += 0.35
			else:
				BulletPatternEmitter.fire_fan(_proj_parent, origin, dir, 3 + elite_bonus, 22.0, pspd, data.damage, true)

		EnemyData.AIType.DODGING_ZAPPER:
			BulletPatternEmitter.fire_fan(_proj_parent, origin + dir * 8.0, dir, 3 + elite_bonus, 20.0, pspd, data.damage, true)

		EnemyData.AIType.LASER_SNIPER:
			pass

		EnemyData.AIType.ELEMENTAL_WEAVER:
			_boss_pattern_idx += 1
			if _boss_pattern_idx % 2 == 0:
				BulletPatternEmitter.fire_ring(_proj_parent, origin, 4 + elite_bonus * 2, pspd, data.damage, dir.angle(), true)
			else:
				BulletPatternEmitter.fire_fan(_proj_parent, origin, dir, 4 + elite_bonus, 44.0, pspd * 0.92, data.damage, false)

		EnemyData.AIType.DRONE_SUMMONER:
			BulletPatternEmitter.fire_ring(_proj_parent, origin, 6 + elite_bonus * 2, pspd * 0.82, data.damage, 0.0, false)
			if _summoned_count < 2 and _world_ref != null and _world_ref.has_method("spawn_minion_near"):
				_summoned_count += 1
				_world_ref.call("spawn_minion_near", "laser_sentinel", global_position + Vector2(randf_range(-28, 28), randf_range(-28, 28)), room_bounds)

		EnemyData.AIType.ARMORED_COLOSSUS:
			var n_ring := 10 + (4 if _enraged else 0) + elite_bonus * 2
			BulletPatternEmitter.fire_ring(_proj_parent, origin, n_ring, pspd * 0.88, data.damage, _spiral_angle, false)
			_spiral_angle += 0.32
			VfxSpawner.spawn_anim(_proj_parent, "smoke", origin, 0.0, Color("#FF2A4B"), 1.5)

		EnemyData.AIType.BLINK_ASSASSIN:
			if room_bounds.size != Vector2.ZERO:
				VfxSpawner.spawn_anim(_proj_parent, "teleport_fx", origin, 0.0, Color("#A855F7"), 1.0)
				var dest := target.global_position - dir * 24.0
				dest.x = clampf(dest.x, room_bounds.position.x + 18.0, room_bounds.end.x - 18.0)
				dest.y = clampf(dest.y, room_bounds.position.y + 18.0, room_bounds.end.y - 18.0)
				global_position = dest
				VfxSpawner.spawn_anim(_proj_parent, "teleport_fx", get_hurtbox_center(), 0.0, Color("#A855F7"), 1.0)
			var ndir := (target.global_position - global_position).normalized()
			BulletPatternEmitter.fire_fan(_proj_parent, get_hurtbox_center(), ndir, 3 + elite_bonus * 2, 48.0, pspd * 1.05, data.damage, true)

		EnemyData.AIType.BERSERK_CASTER:
			var shots := 5 if _enraged else 3
			BulletPatternEmitter.fire_fan(_proj_parent, origin, dir, shots + elite_bonus, 52.0, pspd * (1.15 if _enraged else 1.0), data.damage, false)
			if _enraged:
				BulletPatternEmitter.spawn_telegraphed_bomb(_proj_parent, target.global_position, 26.0, 0.75, data.damage)

		EnemyData.AIType.VOID_SUPPRESSOR:
			BulletPatternEmitter.fire_fan(_proj_parent, origin, dir, 4 + elite_bonus, 34.0, pspd, data.damage, true)
			BulletPatternEmitter.fire_ring(_proj_parent, origin, 6, pspd * 0.72, data.damage, _spiral_angle, false)
			_spiral_angle += 0.5

# --- 5 Multi-Phase World Bosses ---
func _check_boss_phase_transition() -> void:
	if not data.is_boss or health.is_dead:
		return
	var hp_ratio := float(health.hp) / maxf(1.0, float(health.max_hp))
	var desired_phase := 1
	if data.ai_type in [EnemyData.AIType.BOSS_ARCHON, EnemyData.AIType.BOSS_SOVEREIGN] and hp_ratio <= 0.28:
		desired_phase = 3
	elif hp_ratio <= 0.55:
		desired_phase = 2
	if desired_phase > boss_phase:
		boss_phase = desired_phase
		_play_anim(&"phase_shift")
		AudioManager.play_sfx("boss_roar", 0.03, 1.0)
		EventBus.camera_shake_requested.emit(6.0, 0.35)
		EventBus.floating_text.emit(get_hurtbox_center(), "FASE %d!" % boss_phase, Color("#FF2A4B"))
		EventBus.boss_hp_changed.emit(health.hp, health.max_hp, boss_phase)
		_atk_cd = 0.60

func _tick_boss_ai(delta: float, target: Node2D) -> void:
	_check_boss_phase_transition()
	if target == null:
		return

	var to_t := target.global_position - global_position
	var dist := to_t.length()
	var dir := to_t.normalized() if dist > 1.0 else Vector2.RIGHT
	_sprite.flip_h = dir.x < 0.0
	var spd := data.move_speed * (1.0 + 0.18 * float(boss_phase - 1)) * status_effects.get_speed_multiplier()

	if _state == "PHASE_DASH":
		_state_timer -= delta
		velocity = dir * (spd * 2.1)
		move_and_slide()
		if _state_timer <= 0.0:
			is_intangible = false
			_intangible_timer = 0.0
			_state = "RECOVER"
			_state_timer = 0.65
			_play_anim(&"recover")
		return

	if _state == "TELEGRAPH":
		_state_timer -= delta
		velocity = Vector2.ZERO
		if _state_timer <= 0.0:
			_execute_boss_pattern(target, dir)
			if _state == "TELEGRAPH":
				_state = "RECOVER"
				_state_timer = maxf(0.42, 1.10 - 0.20 * float(boss_phase - 1))
				_play_anim(&"recover")
		return

	if _state == "RECOVER":
		_state_timer -= delta
		velocity = dir.rotated(PI * 0.5 * _strafe_dir) * (spd * 0.35)
		move_and_slide()
		if _state_timer <= 0.0:
			_state = "CHASE"
			_atk_cd = maxf(0.42, data.attack_cooldown - 0.30 * float(boss_phase - 1))
		return

	var mv := dir if dist > data.preferred_distance else dir.rotated(PI * 0.5 * _strafe_dir)
	velocity = mv * spd + _knockback_vel * 0.25
	move_and_slide()
	_play_anim(&"move")

	if _atk_cd <= 0.0:
		_state = "TELEGRAPH"
		_state_timer = maxf(0.30, data.telegraph_time - 0.07 * float(boss_phase - 1))
		_play_anim(&"telegraph")

func _execute_boss_pattern(target: Node2D, dir: Vector2) -> void:
	_play_anim(&"attack")
	_boss_pattern_idx += 1
	var origin := get_hurtbox_center()
	var pspd := data.projectile_speed * (1.0 + 0.12 * float(boss_phase - 1)) * GameManager.get_difficulty_speed_mult()

	match data.ai_type:
		EnemyData.AIType.BOSS_TREANT:
			# World 1 Boss: Ancient Sylvan Colossus (roots, spore bursts, imp summons!)
			var pat := _boss_pattern_idx % 3
			if pat == 0:
				BulletPatternEmitter.fire_ring(_proj_parent, origin, 10 + boss_phase * 2, pspd * 0.88, data.damage, _spiral_angle, false)
				_spiral_angle += 0.38
			elif pat == 1:
				for i in (2 + boss_phase):
					var bpt := target.global_position + Vector2(randf_range(-60, 60), randf_range(-48, 48))
					BulletPatternEmitter.spawn_telegraphed_bomb(_proj_parent, bpt, 28.0, 0.85, data.damage)
				BulletPatternEmitter.fire_fan(_proj_parent, origin, dir, 5, 62.0, pspd, data.damage, true)
			else:
				_knockback_vel = dir * 210.0
				BulletPatternEmitter.fire_fan(_proj_parent, origin, dir, 6 + boss_phase, 80.0, pspd * 1.05, data.damage, false)
				if boss_phase >= 2 and _summoned_count < 2 and _world_ref != null and _world_ref.has_method("spawn_minion_near"):
					_summoned_count += 1
					_world_ref.call("spawn_minion_near", "thorn_imp", global_position + Vector2(36, 0), room_bounds)

		EnemyData.AIType.BOSS_SPECTER:
			var pat := _boss_pattern_idx % 3
			if pat == 0:
				is_intangible = true
				_intangible_timer = 0.85
				_state = "PHASE_DASH"
				_state_timer = 0.85
				BulletPatternEmitter.fire_ring(_proj_parent, origin, 10 + boss_phase * 2, pspd * 0.85, data.damage, _spiral_angle, true)
				_spiral_angle += 0.45
			elif pat == 1:
				BulletPatternEmitter.fire_ring(_proj_parent, origin, 12, pspd, data.damage, _spiral_angle, true)
				if boss_phase >= 2:
					BulletPatternEmitter.fire_ring(_proj_parent, origin, 12, pspd * 0.72, data.damage, _spiral_angle + 0.26, false)
				_spiral_angle += 0.35
			else:
				BulletPatternEmitter.fire_fan(_proj_parent, origin, dir, 5 + boss_phase * 2, 72.0, pspd * 1.1, data.damage, true)
				if boss_phase >= 2 and _summoned_count < 2 and _world_ref != null and _world_ref.has_method("spawn_minion_near"):
					_summoned_count += 1
					_world_ref.call("spawn_minion_near", "skeleton_acolyte", global_position + Vector2(36, 0), room_bounds)

		EnemyData.AIType.BOSS_CORSAIR:
			var pat := _boss_pattern_idx % 3
			if pat == 0:
				var bombs := 3 + boss_phase * 2
				for i in bombs:
					var offset := Vector2(randf_range(-85.0, 85.0), randf_range(-65.0, 65.0))
					var pt := target.global_position + offset if i > 0 else target.global_position
					if room_bounds.size != Vector2.ZERO:
						pt.x = clampf(pt.x, room_bounds.position.x + 20.0, room_bounds.end.x - 20.0)
						pt.y = clampf(pt.y, room_bounds.position.y + 20.0, room_bounds.end.y - 20.0)
					BulletPatternEmitter.spawn_telegraphed_bomb(_proj_parent, pt, 32.0, 0.80 + float(i) * 0.10, data.damage)
			elif pat == 1:
				BulletPatternEmitter.fire_fan(_proj_parent, origin, dir, 7, 65.0, pspd * 1.15, data.damage, false)
				if boss_phase >= 2:
					BulletPatternEmitter.fire_ring(_proj_parent, origin, 10, pspd * 0.85, data.damage, _spiral_angle, true)
					_spiral_angle += 0.4
			else:
				_knockback_vel = dir * 240.0
				BulletPatternEmitter.fire_ring(_proj_parent, origin, 8 + boss_phase * 2, pspd * 0.9, data.damage, 0.0, false)

		EnemyData.AIType.BOSS_ARCHON:
			var pat := _boss_pattern_idx % 3
			if pat == 0:
				var beams := 4 if boss_phase < 3 else 6
				for i in beams:
					var ang := _spiral_angle + TAU * float(i) / float(beams)
					BulletPatternEmitter.spawn_telegraphed_laser(_proj_parent, origin, Vector2.from_angle(ang), 340.0, 0.70, data.damage)
				_spiral_angle += 0.35
			elif pat == 1:
				BulletPatternEmitter.fire_ring(_proj_parent, origin, 14 + boss_phase * 2, pspd, data.damage, _spiral_angle, true)
				BulletPatternEmitter.fire_ring(_proj_parent, origin, 10, pspd * 0.7, data.damage, -_spiral_angle, false)
				_spiral_angle += 0.42
			else:
				if room_bounds.size != Vector2.ZERO:
					VfxSpawner.spawn_anim(_proj_parent, "teleport_fx", origin, 0.0, Color("#22D3EE"), 1.8)
					global_position = Vector2(
						randf_range(room_bounds.position.x + 48.0, room_bounds.end.x - 48.0),
						randf_range(room_bounds.position.y + 48.0, room_bounds.end.y - 48.0)
					)
					VfxSpawner.spawn_anim(_proj_parent, "teleport_fx", get_hurtbox_center(), 0.0, Color("#22D3EE"), 1.8)
				for i in (3 + boss_phase):
					BulletPatternEmitter.spawn_telegraphed_bomb(_proj_parent, target.global_position + Vector2(randf_range(-70, 70), randf_range(-55, 55)), 30.0, 0.85, data.damage)

		EnemyData.AIType.BOSS_SOVEREIGN:
			# World 5 Final Boss: Abyssal Sovereign (3 Phases — Cross Lasers + Spiral Needles + Meteor Rifts + Summons!)
			var pat := _boss_pattern_idx % 4
			if pat == 0:
				var beams := 4 + boss_phase * 2
				for i in beams:
					var ang := _spiral_angle + TAU * float(i) / float(beams)
					BulletPatternEmitter.spawn_telegraphed_laser(_proj_parent, origin, Vector2.from_angle(ang), 360.0, 0.68, data.damage)
				_spiral_angle += 0.32
			elif pat == 1:
				BulletPatternEmitter.fire_ring(_proj_parent, origin, 14 + boss_phase * 3, pspd * 1.05, data.damage, _spiral_angle, true)
				BulletPatternEmitter.fire_ring(_proj_parent, origin, 12 + boss_phase * 2, pspd * 0.72, data.damage, -_spiral_angle + 0.2, false)
				_spiral_angle += 0.44
			elif pat == 2:
				if room_bounds.size != Vector2.ZERO:
					VfxSpawner.spawn_anim(_proj_parent, "teleport_fx", origin, 0.0, Color("#FF2A4B"), 2.0)
					global_position = Vector2(
						randf_range(room_bounds.position.x + 52.0, room_bounds.end.x - 52.0),
						randf_range(room_bounds.position.y + 52.0, room_bounds.end.y - 52.0)
					)
					VfxSpawner.spawn_anim(_proj_parent, "teleport_fx", get_hurtbox_center(), 0.0, Color("#FF2A4B"), 2.0)
				for i in (4 + boss_phase * 2):
					var pt := target.global_position + Vector2(randf_range(-85, 85), randf_range(-65, 65))
					if room_bounds.size != Vector2.ZERO:
						pt.x = clampf(pt.x, room_bounds.position.x + 22.0, room_bounds.end.x - 22.0)
						pt.y = clampf(pt.y, room_bounds.position.y + 22.0, room_bounds.end.y - 22.0)
					BulletPatternEmitter.spawn_telegraphed_bomb(_proj_parent, pt, 32.0, 0.76 + float(i) * 0.08, data.damage)
			else:
				BulletPatternEmitter.fire_fan(_proj_parent, origin, dir, 7 + boss_phase * 2, 85.0, pspd * 1.18, data.damage, true)
				if boss_phase >= 2 and _summoned_count < 3 and _world_ref != null and _world_ref.has_method("spawn_minion_near"):
					_summoned_count += 1
					_world_ref.call("spawn_minion_near", "void_stalker", global_position + Vector2(44, 0), room_bounds)

# --- Damage, Elemental Reactions & Death ---
func apply_hit(hit: Dictionary) -> void:
	if health.is_dead or is_intangible or not NetworkManager.is_host():
		return
	var dmg := int(hit.get("damage", 1))
	var is_crit := bool(hit.get("is_crit", false))
	var kb: Vector2 = hit.get("knockback", Vector2.ZERO)
	var elem: WeaponData.ElementType = int(hit.get("element", WeaponData.ElementType.NONE)) as WeaponData.ElementType
	var elem_mult := float(hit.get("elemental_mult", 1.0))
	var stun := float(hit.get("stun", 0.0))
	_last_attacker_peer = int(hit.get("attacker_peer_id", 1))

	dmg = maxi(1, int(round(float(dmg) * status_effects.get_damage_taken_multiplier())))
	if _guardian_shield_active:
		dmg = maxi(1, int(round(float(dmg) * 0.70)))
	if data.ai_type in [EnemyData.AIType.SHIELD_CORSAIR, EnemyData.AIType.BOSS_CORSAIR] and health.armor > 0:
		dmg = maxi(1, int(round(float(dmg) * 0.65)))

	if bool(hit.get("applies_mark", false)):
		status_effects.apply_mark(4.5)
	if elem != WeaponData.ElementType.NONE:
		var rx := status_effects.apply_element(elem, 1.0 + (elem_mult - 1.0) * 0.5, elem_mult)
		var bonus_rx := int(rx.get("bonus_dmg", 0))
		if bonus_rx > 0:
			dmg += bonus_rx
	if stun > 0.0:
		status_effects.apply_stun(stun)

	health.take_damage(dmg, false, false)
	_hit_flash_t = 0.12
	_knockback_vel += kb * (0.2 if data.is_boss else 1.0)

	var impact_pt: Vector2 = hit.get("impact_pos", get_hurtbox_center())
	CombatDebugOverlay.record_impact(impact_pt, "%s#%d" % [data.id, enemy_net_id], dmg)

	var col := Color("#FBBF24") if is_crit else Color.WHITE
	EventBus.damage_dealt.emit(get_hurtbox_center(), dmg, is_crit, col)
	AudioManager.play_sfx("crit" if is_crit else "hit_enemy", 0.08, -2.0)

	if data.is_boss:
		_check_boss_phase_transition()
		EventBus.boss_hp_changed.emit(health.hp, health.max_hp, boss_phase)
	if NetworkManager.is_multiplayer_active():
		_rpc_enemy_hit_fx.rpc(dmg, is_crit, get_hurtbox_center())

func _on_elemental_reaction(rname: String, _bdmg: int, elem: WeaponData.ElementType) -> void:
	if not NetworkManager.is_host():
		return
	var col := WeaponData.element_color(elem)
	EventBus.floating_text.emit(get_hurtbox_center() + Vector2(0, -10), rname, col)
	if _proj_parent != null:
		VfxSpawner.spawn_anim(_proj_parent, "magic_cast", get_hurtbox_center(), 0.0, col, 1.0)

func _on_dot_tick(dmg: int, elem: WeaponData.ElementType) -> void:
	if health.is_dead or not NetworkManager.is_host():
		return
	health.take_damage(dmg, true, false)
	EventBus.damage_dealt.emit(get_hurtbox_center(), dmg, false, WeaponData.element_color(elem))
	if data.is_boss:
		_check_boss_phase_transition()
		EventBus.boss_hp_changed.emit(health.hp, health.max_hp, boss_phase)

func _on_died() -> void:
	var cpos := get_hurtbox_center()
	AudioManager.play_sfx("enemy_death", 0.08, -1.0)
	VfxSpawner.spawn_anim(_proj_parent, "explosion" if data.is_boss else "death_poof", cpos, 0.0, Color.WHITE, 2.2 if data.is_boss else 1.0, data.is_boss)

	if NetworkManager.is_host():
		if data.ai_type == EnemyData.AIType.EXPLODING_HOPPER:
			BulletPatternEmitter.fire_ring(_proj_parent, cpos, 8, 135.0, data.damage, 0.0, false)
			VfxSpawner.spawn_anim(_proj_parent, "explosion", cpos, 0.0, Color("#84CC16"), 1.2, true)
			AudioManager.play_sfx("explosion", 0.1, -3.0)

		# Poisoned enemies burst into a small corrosive cloud on death!
		if status_effects.poison_time > 0.0 and _proj_parent != null:
			var pp := SummonEntities.PoisonPoolHazard.new()
			pp.global_position = global_position
			pp.radius = 24.0
			pp.lifetime = 2.0
			pp.damage = 3
			pp.owner_peer_id = _last_attacker_peer
			_proj_parent.add_child(pp)

		# Shadow-cursed enemies restore +8 Energy to killer and detonate a dark echo!
		var was_cursed := status_effects.is_shadow_cursed()

		GameManager.run_kills += 1
		if data.is_boss:
			GameManager.run_bosses_killed += 1
			EventBus.boss_defeated.emit(data.display_name)
		for pl in get_tree().get_nodes_in_group("players"):
			if is_instance_valid(pl) and int(pl.get("peer_id")) == _last_attacker_peer:
				if pl.has_method("on_enemy_killed_by_me"):
					pl.call("on_enemy_killed_by_me")
				if was_cursed:
					var hc: HealthComponent = pl.get("health")
					if hc != null:
						hc.restore_energy(8)
						EventBus.floating_text.emit((pl as Node2D).global_position, "+8 EN SOMBRIA", Color("#C084FC"))

	enemy_died.emit(self)
	if NetworkManager.is_multiplayer_active() and NetworkManager.is_host():
		_rpc_enemy_died.rpc()
	queue_free()

func _compute_projectile_dodge() -> Vector2:
	for p in get_tree().get_nodes_in_group("player_projectiles"):
		if is_instance_valid(p) and p is Projectile:
			var dist := (p as Projectile).global_position.distance_to(get_hurtbox_center())
			if dist < 48.0:
				var pdir := (p as Projectile).direction
				return pdir.rotated(PI * 0.5 * _strafe_dir)
	return Vector2.ZERO

func _find_nearest_visible_player() -> Node2D:
	var best: Node2D = null
	var bd := data.detection_range * (2.2 if data.is_boss else 1.2)
	for pl in get_tree().get_nodes_in_group("players"):
		if not is_instance_valid(pl) or not (pl is Node2D):
			continue
		var hc: HealthComponent = pl.get("health")
		if hc != null and (hc.is_downed or hc.is_dead):
			continue
		if pl.get("is_invisible") == true:
			continue
		var d := (pl as Node2D).global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = pl as Node2D
	return best

func _play_anim(an: StringName) -> void:
	if _sprite != null and _sprite.sprite_frames.has_animation(an) and _sprite.animation != an:
		_sprite.play(an)

func _update_tint() -> void:
	if _sprite == null:
		return
	if _hit_flash_t > 0.0:
		_sprite.modulate = Color(2.4, 2.4, 2.4, 1.0)
	else:
		var c := status_effects.get_visual_tint()
		if _enraged or (boss_phase >= 2 and data.is_boss):
			c = c.lerp(Color(1.0, 0.65, 0.72), 0.35)
		elif is_elite:
			c = c.lerp(Color(1.0, 0.92, 0.68), 0.22)
		c.a = 0.38 if is_intangible else 1.0
		_sprite.modulate = c

@rpc("authority", "unreliable_ordered")
func _rpc_sync_enemy(pos: Vector2, fliph: bool, anim: String, hp: int, arm: int, intang: bool, phase: int) -> void:
	_target_net_pos = pos
	_has_net_pos = true
	if _sprite != null:
		_sprite.flip_h = fliph
		_play_anim(StringName(anim))
	health.hp = hp
	health.armor = arm
	is_intangible = intang
	boss_phase = phase
	if data.is_boss:
		_check_boss_phase_transition()
		EventBus.boss_hp_changed.emit(health.hp, health.max_hp, boss_phase)
	if _hp_bar != null:
		_hp_bar.queue_redraw()

@rpc("authority", "reliable")
func _rpc_enemy_hit_fx(dmg: int, is_crit: bool, pos: Vector2) -> void:
	if NetworkManager.is_host():
		return
	_hit_flash_t = 0.12
	EventBus.damage_dealt.emit(pos, dmg, is_crit, Color("#FBBF24") if is_crit else Color.WHITE)
	AudioManager.play_sfx("crit" if is_crit else "hit_enemy", 0.08, -4.0)

@rpc("authority", "reliable")
func _rpc_enemy_died() -> void:
	if NetworkManager.is_host():
		return
	if _proj_parent != null:
		VfxSpawner.spawn_anim(_proj_parent, "explosion" if data.is_boss else "death_poof", get_hurtbox_center(), 0.0, Color.WHITE, 2.0 if data.is_boss else 1.0, data.is_boss)
	AudioManager.play_sfx("enemy_death", 0.08, -3.0)
	if data.is_boss:
		EventBus.boss_defeated.emit(data.display_name)
	queue_free()

class _ShadowDisc extends Node2D:
	var radius: float = 8.0
	var is_elite: bool = false
	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, radius, Color(0.04, 0.03, 0.08, 0.48))
		if is_elite:
			draw_arc(Vector2.ZERO, radius + 3.0, 0.0, TAU, 20, Color(0.98, 0.75, 0.15, 0.85), 1.6)

class _MiniHpBar extends Node2D:
	var enemy_ref: EnemyController
	func _draw() -> void:
		if enemy_ref == null:
			return
		var show_bar := enemy_ref.health.hp < enemy_ref.health.max_hp or enemy_ref.is_elite
		if not show_bar:
			return
		var frac := clampf(float(enemy_ref.health.hp) / maxf(1.0, float(enemy_ref.health.max_hp)), 0.0, 1.0)
		draw_rect(Rect2(-12, -2, 24, 3.5), Color(0.06, 0.05, 0.1, 0.88))
		var bar_col := Color("#FBBF24") if enemy_ref.is_elite else Color("#EF4444")
		draw_rect(Rect2(-11, -1, 22.0 * frac, 2.0), bar_col)
		if enemy_ref._guardian_shield_active:
			draw_rect(Rect2(-12, -4, 24, 1.2), Color("#4ADE80"))
