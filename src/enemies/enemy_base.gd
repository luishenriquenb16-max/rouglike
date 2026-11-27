class_name EnemyController
extends CharacterBody2D
## Modular AI Enemy & Multi-Phase Boss Controller (Host-Authoritative).
## Covers all 11 biome enemies and all 3 multi-phase bosses with telegraphed attacks and loot drops.

signal enemy_died(enemy: EnemyController)

var enemy_net_id: int = 0
var enemy_id: String = "skeleton_acolyte"
var data: EnemyData
var room_bounds: Rect2 = Rect2()
var health: HealthComponent
var status_effects: StatusEffectComponent

var is_intangible: bool = false
var _intangible_timer: float = 0.0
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

func setup(p_net_id: int, p_enemy_id: String, world_pos: Vector2, p_bounds: Rect2, proj_parent: Node, world_ref: Node) -> void:
	enemy_net_id = p_net_id
	enemy_id = p_enemy_id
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
	z_index = 34 if not data.is_boss else 38
	collision_layer = (1 << 3)
	collision_mask = (1 << 0) if data.ai_type == EnemyData.AIType.BOSS_SPECTER else ((1 << 0) | (1 << 1))

	var hp_mult := GameManager.get_boss_hp_mult() if data.is_boss else GameManager.get_difficulty_hp_mult()
	var scaled_hp := maxi(6, int(round(float(data.max_hp) * hp_mult)))

	health = HealthComponent.new()
	add_child(health)
	health.configure(scaled_hp, data.max_armor, 0, false)
	health.died.connect(_on_died)

	status_effects = StatusEffectComponent.new()
	status_effects.is_boss = data.is_boss
	add_child(status_effects)
	status_effects.dot_tick.connect(_on_dot_tick)

	_strafe_dir = 1.0 if randf() > 0.5 else -1.0
	_atk_cd = randf_range(0.55, data.attack_cooldown)

	_build_visuals()
	if data.is_boss:
		EventBus.boss_started.emit(data.display_name, health.max_hp)
		EventBus.boss_hp_changed.emit(health.hp, health.max_hp, 1)
		AudioManager.play_sfx("boss_roar", 0.04, 0.0)

func _build_visuals() -> void:
	var col := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = data.collision_radius
	col.shape = sh
	add_child(col)

	var shadow := _ShadowDisc.new()
	shadow.radius = data.collision_radius + 2.0
	shadow.position = Vector2(0, data.collision_radius * 0.7)
	add_child(shadow)

	_sprite = AnimatedSprite2D.new()
	if data.is_boss:
		_sprite.sprite_frames = SpriteFramesBuilder.build_boss_frames(data.id)
		_sprite.offset = Vector2(0, -10)
	else:
		var cell := 48 if data.id == "iron_colossus" else 32
		_sprite.sprite_frames = SpriteFramesBuilder.build_enemy_frames(data.biome_id, data.id, cell)
		_sprite.offset = Vector2(0, -10 if cell == 32 else -16)
	add_child(_sprite)
	_sprite.play(&"idle")

	if not data.is_boss:
		_hp_bar = _MiniHpBar.new()
		_hp_bar.enemy_ref = self
		_hp_bar.position = Vector2(0, -24 if data.id != "iron_colossus" else -38)
		_hp_bar.z_index = 12
		add_child(_hp_bar)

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

	# Hard failsafe: boss/enemy can NEVER remain intangible indefinitely
	if is_intangible:
		_intangible_timer -= delta
		if _intangible_timer <= 0.0:
			is_intangible = false
			if _state == "PHASE_DASH":
				_state = "RECOVER"
				_state_timer = 0.65
			if _proj_parent != null:
				VfxSpawner.spawn_anim(_proj_parent, "magic_cast", global_position, 0.0, Color("#C084FC"), 1.0)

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

	# Keep inside room bounds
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
	var spd := data.move_speed * GameManager.get_difficulty_speed_mult() * status_effects.get_speed_multiplier()

	# Telegraph countdown before attack
	if _state == "TELEGRAPH":
		_state_timer -= delta
		velocity = _knockback_vel * 0.5
		move_and_slide()
		if _state_timer <= 0.0:
			_execute_common_attack(target, dir)
			_state = "CHASE"
			_atk_cd = data.attack_cooldown / GameManager.get_difficulty_speed_mult()
		return

	# Dodge incoming player projectiles for DODGING_ZAPPER
	var dodge_vec := Vector2.ZERO
	if data.ai_type == EnemyData.AIType.DODGING_ZAPPER:
		dodge_vec = _compute_projectile_dodge()

	# Movement decision by AI archetype
	var move_dir := Vector2.ZERO
	if data.ai_type == EnemyData.AIType.STATIC_TURRET:
		move_dir = Vector2.ZERO
	elif data.ai_type in [EnemyData.AIType.MELEE_CHASER, EnemyData.AIType.EXPLODING_HOPPER, EnemyData.AIType.SHIELD_CORSAIR, EnemyData.AIType.ARMORED_COLOSSUS]:
		if dist > data.preferred_distance:
			move_dir = dir
		else:
			move_dir = dir.rotated(PI * 0.5 * _strafe_dir) * 0.45
	else:
		_strafe_switch_t -= delta
		if _strafe_switch_t <= 0.0:
			_strafe_switch_t = randf_range(1.1, 2.2)
			_strafe_dir = -_strafe_dir
		if dist > data.preferred_distance + 24.0:
			move_dir = dir
		elif dist < data.preferred_distance - 28.0:
			move_dir = -dir * 0.85
		else:
			move_dir = dir.rotated(PI * 0.5 * _strafe_dir) * 0.75

	if dodge_vec != Vector2.ZERO:
		move_dir = (move_dir * 0.35 + dodge_vec * 1.15).normalized()

	velocity = move_dir * spd + _knockback_vel
	move_and_slide()
	_play_anim(&"walk" if velocity.length() > 5.0 else &"idle")

	# Attack trigger
	if _atk_cd <= 0.0 and dist <= data.attack_range:
		_state = "TELEGRAPH"
		_state_timer = data.telegraph_time
		_play_anim(&"attack")
		if data.ai_type == EnemyData.AIType.LASER_SNIPER:
			BulletPatternEmitter.spawn_telegraphed_laser(_proj_parent, global_position, dir, 260.0, data.telegraph_time, data.damage)

func _execute_common_attack(target: Node2D, dir: Vector2) -> void:
	if not is_instance_valid(target):
		return
	var pspd := data.projectile_speed * GameManager.get_difficulty_speed_mult()
	match data.ai_type:
		EnemyData.AIType.MELEE_CHASER, EnemyData.AIType.EXPLODING_HOPPER:
			if target.global_position.distance_to(global_position) <= data.attack_range + 12.0:
				if target.has_method("apply_enemy_damage"):
					target.call("apply_enemy_damage", data.damage, true, false)
			_knockback_vel = dir * 90.0
		EnemyData.AIType.RANGED_STRAFER:
			BulletPatternEmitter.spawn_enemy_bullet(_proj_parent, global_position + dir * 8.0, dir, pspd, data.damage, 300.0, true)
		EnemyData.AIType.COVER_BURSTER:
			BulletPatternEmitter.fire_fan(_proj_parent, global_position + dir * 8.0, dir, 3, 28.0, pspd, data.damage, false)
		EnemyData.AIType.SHIELD_CORSAIR:
			if target.global_position.distance_to(global_position) <= 28.0 and target.has_method("apply_enemy_damage"):
				target.call("apply_enemy_damage", data.damage, true, false)
			else:
				BulletPatternEmitter.fire_fan(_proj_parent, global_position + dir * 8.0, dir, 2, 16.0, pspd, data.damage, true)
		EnemyData.AIType.BOMB_LOBBER:
			var lead_pos := target.global_position + Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))
			BulletPatternEmitter.spawn_telegraphed_bomb(_proj_parent, lead_pos, 28.0, 0.85, data.damage)
		EnemyData.AIType.STATIC_TURRET:
			_boss_pattern_idx += 1
			if _boss_pattern_idx % 2 == 0:
				BulletPatternEmitter.fire_ring(_proj_parent, global_position, 8, pspd * 0.85, data.damage, _spiral_angle, false)
				_spiral_angle += 0.35
			else:
				BulletPatternEmitter.fire_fan(_proj_parent, global_position, dir, 3, 22.0, pspd, data.damage, true)
		EnemyData.AIType.DODGING_ZAPPER:
			BulletPatternEmitter.fire_fan(_proj_parent, global_position + dir * 8.0, dir, 3, 18.0, pspd, data.damage, true)
		EnemyData.AIType.LASER_SNIPER:
			pass # Fired via delayed laser started in telegraph
		EnemyData.AIType.DRONE_SUMMONER:
			BulletPatternEmitter.fire_ring(_proj_parent, global_position, 6, pspd * 0.8, data.damage, 0.0, false)
			if _summoned_count < 2 and _world_ref != null and _world_ref.has_method("spawn_minion_near"):
				_summoned_count += 1
				_world_ref.call("spawn_minion_near", "laser_sentinel", global_position + Vector2(randf_range(-28, 28), randf_range(-28, 28)), room_bounds)
		EnemyData.AIType.ARMORED_COLOSSUS:
			BulletPatternEmitter.fire_ring(_proj_parent, global_position, 10, pspd * 0.85, data.damage, _spiral_angle, false)
			_spiral_angle += 0.3
			VfxSpawner.spawn_anim(_proj_parent, "smoke", global_position, 0.0, Color("#FF2A4B"), 1.6)

# --- Multi-Phase Boss AI ---
func _check_boss_phase_transition() -> void:
	if not data.is_boss or health.is_dead:
		return
	var hp_ratio := float(health.hp) / maxf(1.0, float(health.max_hp))
	var desired_phase := 1
	if data.ai_type == EnemyData.AIType.BOSS_ARCHON and hp_ratio <= 0.25:
		desired_phase = 3
	elif hp_ratio <= 0.55:
		desired_phase = 2
	if desired_phase > boss_phase:
		boss_phase = desired_phase
		_play_anim(&"phase_shift")
		AudioManager.play_sfx("boss_roar", 0.03, 1.0)
		EventBus.camera_shake_requested.emit(6.0, 0.35)
		EventBus.floating_text.emit(global_position, "FASE %d!" % boss_phase, Color("#FF2A4B"))
		EventBus.boss_hp_changed.emit(health.hp, health.max_hp, boss_phase)
		_atk_cd = 0.65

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
				_state_timer = maxf(0.45, 1.15 - 0.22 * float(boss_phase - 1))
				_play_anim(&"recover")
		return

	if _state == "RECOVER":
		_state_timer -= delta
		velocity = dir.rotated(PI * 0.5 * _strafe_dir) * (spd * 0.35)
		move_and_slide()
		if _state_timer <= 0.0:
			_state = "CHASE"
			_atk_cd = maxf(0.45, data.attack_cooldown - 0.35 * float(boss_phase - 1))
		return

	# Chase / orbit arena
	var mv := dir if dist > data.preferred_distance else dir.rotated(PI * 0.5 * _strafe_dir)
	velocity = mv * spd + _knockback_vel * 0.25
	move_and_slide()
	_play_anim(&"move")

	if _atk_cd <= 0.0:
		_state = "TELEGRAPH"
		_state_timer = maxf(0.32, data.telegraph_time - 0.08 * float(boss_phase - 1))
		_play_anim(&"telegraph")

func _execute_boss_pattern(target: Node2D, dir: Vector2) -> void:
	_play_anim(&"attack")
	_boss_pattern_idx += 1
	var pspd := data.projectile_speed * (1.0 + 0.12 * float(boss_phase - 1)) * GameManager.get_difficulty_speed_mult()

	match data.ai_type:
		EnemyData.AIType.BOSS_SPECTER:
			var pat := _boss_pattern_idx % 3
			if pat == 0:
				# Ghost phasing reposition + ring on arrival (like video 00:40-00:46!)
				is_intangible = true
				_intangible_timer = 0.85
				_state = "PHASE_DASH"
				_state_timer = 0.85
				BulletPatternEmitter.fire_ring(_proj_parent, global_position, 10 + boss_phase * 2, pspd * 0.85, data.damage, _spiral_angle, true)
				_spiral_angle += 0.45
			elif pat == 1:
				# Dense crimson needle ring + counter-ring in Phase 2
				BulletPatternEmitter.fire_ring(_proj_parent, global_position, 12, pspd, data.damage, _spiral_angle, true)
				if boss_phase >= 2:
					BulletPatternEmitter.fire_ring(_proj_parent, global_position, 12, pspd * 0.72, data.damage, _spiral_angle + 0.26, false)
				_spiral_angle += 0.35
			else:
				BulletPatternEmitter.fire_fan(_proj_parent, global_position, dir, 5 + boss_phase * 2, 72.0, pspd * 1.1, data.damage, true)
				if boss_phase >= 2 and _summoned_count < 2 and _world_ref != null and _world_ref.has_method("spawn_minion_near"):
					_summoned_count += 1
					_world_ref.call("spawn_minion_near", "skeleton_acolyte", global_position + Vector2(36, 0), room_bounds)

		EnemyData.AIType.BOSS_CORSAIR:
			var pat := _boss_pattern_idx % 3
			if pat == 0:
				# Bomb barrage with floor target rings (like video 01:08-01:11!)
				var bombs := 3 + boss_phase * 2
				for i in bombs:
					var offset := Vector2(randf_range(-85.0, 85.0), randf_range(-65.0, 65.0))
					var pt := target.global_position + offset if i > 0 else target.global_position
					if room_bounds.size != Vector2.ZERO:
						pt.x = clampf(pt.x, room_bounds.position.x + 20.0, room_bounds.end.x - 20.0)
						pt.y = clampf(pt.y, room_bounds.position.y + 20.0, room_bounds.end.y - 20.0)
					BulletPatternEmitter.spawn_telegraphed_bomb(_proj_parent, pt, 32.0, 0.80 + float(i) * 0.10, data.damage)
			elif pat == 1:
				BulletPatternEmitter.fire_fan(_proj_parent, global_position, dir, 7, 65.0, pspd * 1.15, data.damage, false)
				if boss_phase >= 2:
					BulletPatternEmitter.fire_ring(_proj_parent, global_position, 10, pspd * 0.85, data.damage, _spiral_angle, true)
					_spiral_angle += 0.4
			else:
				# Armored charge + radial salvo
				_knockback_vel = dir * 240.0
				BulletPatternEmitter.fire_ring(_proj_parent, global_position, 8 + boss_phase * 2, pspd * 0.9, data.damage, 0.0, false)

		EnemyData.AIType.BOSS_ARCHON:
			var pat := _boss_pattern_idx % 3
			if pat == 0:
				# 4 rotating telegraphed laser beams!
				var beams := 4 if boss_phase < 3 else 6
				for i in beams:
					var ang := _spiral_angle + TAU * float(i) / float(beams)
					BulletPatternEmitter.spawn_telegraphed_laser(_proj_parent, global_position, Vector2.from_angle(ang), 340.0, 0.70, data.damage)
				_spiral_angle += 0.35
			elif pat == 1:
				BulletPatternEmitter.fire_ring(_proj_parent, global_position, 14 + boss_phase * 2, pspd, data.damage, _spiral_angle, true)
				BulletPatternEmitter.fire_ring(_proj_parent, global_position, 10, pspd * 0.7, data.damage, -_spiral_angle, false)
				_spiral_angle += 0.42
			else:
				# Teleport + meteor bombs
				if room_bounds.size != Vector2.ZERO:
					VfxSpawner.spawn_anim(_proj_parent, "teleport_fx", global_position, 0.0, Color("#22D3EE"), 1.8)
					global_position = Vector2(
						randf_range(room_bounds.position.x + 48.0, room_bounds.end.x - 48.0),
						randf_range(room_bounds.position.y + 48.0, room_bounds.end.y - 48.0)
					)
					VfxSpawner.spawn_anim(_proj_parent, "teleport_fx", global_position, 0.0, Color("#22D3EE"), 1.8)
				for i in (3 + boss_phase):
					BulletPatternEmitter.spawn_telegraphed_bomb(_proj_parent, target.global_position + Vector2(randf_range(-70, 70), randf_range(-55, 55)), 30.0, 0.85, data.damage)

# --- Damage & Death ---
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

	# Marked enemies take +25% damage
	dmg = maxi(1, int(round(float(dmg) * status_effects.get_damage_taken_multiplier())))
	# Shield Corsair / Iron Corsair frontal armor mitigation
	if data.ai_type in [EnemyData.AIType.SHIELD_CORSAIR, EnemyData.AIType.BOSS_CORSAIR] and health.armor > 0:
		dmg = maxi(1, int(round(float(dmg) * 0.65)))

	if bool(hit.get("applies_mark", false)):
		status_effects.apply_mark(4.5)
	if elem != WeaponData.ElementType.NONE:
		status_effects.apply_element(elem, 1.0 + (elem_mult - 1.0) * 0.5, elem_mult)
	if stun > 0.0:
		status_effects.apply_stun(stun)

	health.take_damage(dmg, false, false)
	_hit_flash_t = 0.12
	_knockback_vel += kb * (0.2 if data.is_boss else 1.0)

	var col := Color("#FBBF24") if is_crit else Color.WHITE
	EventBus.damage_dealt.emit(global_position, dmg, is_crit, col)
	AudioManager.play_sfx("crit" if is_crit else "hit_enemy", 0.08, -2.0)

	if data.is_boss:
		_check_boss_phase_transition()
		EventBus.boss_hp_changed.emit(health.hp, health.max_hp, boss_phase)
	if NetworkManager.is_multiplayer_active():
		_rpc_enemy_hit_fx.rpc(dmg, is_crit, global_position)

func _on_dot_tick(dmg: int, elem: WeaponData.ElementType) -> void:
	if health.is_dead or not NetworkManager.is_host():
		return
	health.take_damage(dmg, true, false)
	var c := Color("#F97316") if elem == WeaponData.ElementType.FIRE else Color("#4ADE80")
	EventBus.damage_dealt.emit(global_position, dmg, false, c)
	if data.is_boss:
		_check_boss_phase_transition()
		EventBus.boss_hp_changed.emit(health.hp, health.max_hp, boss_phase)

func _on_died() -> void:
	AudioManager.play_sfx("enemy_death", 0.08, -1.0)
	VfxSpawner.spawn_anim(_proj_parent, "explosion" if data.is_boss else "death_poof", global_position, 0.0, Color.WHITE, 2.2 if data.is_boss else 1.0, data.is_boss)

	# Volatile Slime explodes into a 6-bullet red ring on death!
	if NetworkManager.is_host() and data.ai_type == EnemyData.AIType.EXPLODING_HOPPER:
		BulletPatternEmitter.fire_ring(_proj_parent, global_position, 6, 130.0, data.damage, 0.0, false)
		VfxSpawner.spawn_anim(_proj_parent, "explosion", global_position, 0.0, Color("#84CC16"), 1.2, true)
		AudioManager.play_sfx("explosion", 0.1, -3.0)

	# Notify killer player (for passives & Siphon buff)
	if NetworkManager.is_host():
		GameManager.run_kills += 1
		if data.is_boss:
			GameManager.run_bosses_killed += 1
			EventBus.boss_defeated.emit(data.display_name)
		for pl in get_tree().get_nodes_in_group("players"):
			if is_instance_valid(pl) and int(pl.get("peer_id")) == _last_attacker_peer and pl.has_method("on_enemy_killed_by_me"):
				pl.call("on_enemy_killed_by_me")

	enemy_died.emit(self)
	if NetworkManager.is_multiplayer_active() and NetworkManager.is_host():
		_rpc_enemy_died.rpc()
	queue_free()

func _compute_projectile_dodge() -> Vector2:
	for p in get_tree().get_nodes_in_group("player_projectiles"):
		if is_instance_valid(p) and p is Projectile:
			var dist := (p as Projectile).global_position.distance_to(global_position)
			if dist < 44.0:
				var pdir := (p as Projectile).direction
				return pdir.rotated(PI * 0.5 * _strafe_dir)
	return Vector2.ZERO

func _find_nearest_visible_player() -> Node2D:
	var best: Node2D = null
	var bd := data.detection_range * (2.0 if data.is_boss else 1.0)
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
		if boss_phase >= 2 and data.is_boss:
			c = c.lerp(Color(1.0, 0.72, 0.78), 0.35)
		c.a = 0.38 if is_intangible else 1.0
		_sprite.modulate = c

# --- Multiplayer RPCs ---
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
		VfxSpawner.spawn_anim(_proj_parent, "explosion" if data.is_boss else "death_poof", global_position, 0.0, Color.WHITE, 2.0 if data.is_boss else 1.0, data.is_boss)
	AudioManager.play_sfx("enemy_death", 0.08, -3.0)
	if data.is_boss:
		EventBus.boss_defeated.emit(data.display_name)
	queue_free()

class _ShadowDisc extends Node2D:
	var radius: float = 8.0
	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, radius, Color(0.04, 0.03, 0.08, 0.48))

class _MiniHpBar extends Node2D:
	var enemy_ref: EnemyController
	func _draw() -> void:
		if enemy_ref == null or enemy_ref.health.hp >= enemy_ref.health.max_hp:
			return
		var frac := clampf(float(enemy_ref.health.hp) / maxf(1.0, float(enemy_ref.health.max_hp)), 0.0, 1.0)
		draw_rect(Rect2(-11, -2, 22, 3.5), Color(0.06, 0.05, 0.1, 0.85))
		draw_rect(Rect2(-10, -1, 20.0 * frac, 2.0), Color("#EF4444"))
