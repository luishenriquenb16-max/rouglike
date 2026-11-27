class_name PlayerController
extends CharacterBody2D
## Playable Hero Controller supporting:
## - 8-direction normalized WASD + gamepad movement
## - Independent 360-degree mouse/right-stick aiming
## - 2-3 slot weapon inventory with all 10 categories & 7 fire modes (semi, auto, burst, charge, melee, laser, continuous laser)
## - Active skill + Dash + Passive + Buffs/Synergies + Downed/Co-op Revive
## - Host-Authoritative LAN input/state synchronization & smooth client interpolation

var peer_id: int = 1
var player_name: String = "Explorador"
var character_id: String = "vanguard"
var skill_id: String = "seismic_rush"
var char_level: int = 1

var char_data: CharacterData
var skill_data: SkillData
var health: HealthComponent
var status_effects: StatusEffectComponent
var stats: StatModifierComponent

# Weapons & Combat state
var weapon_ids: Array[String] = []
var weapon_ammo: Array[int] = []
var active_slot: int = 0
var _fire_cd: float = 0.0
var _reload_timer: float = 0.0
var _reloading: bool = false
var _charge_time: float = 0.0
var _charging: bool = false
var _burst_remaining: int = 0
var _burst_timer: float = 0.0
var _spinup_time: float = 0.0
var _siphon_kill_counter: int = 0

# Skills, Dash & Special states
var skill_cd: float = 0.0
var dash_cd: float = 0.0
var _dash_timer: float = 0.0
var _dash_dir: Vector2 = Vector2.ZERO
var _seismic_rush_timer: float = 0.0
var _seismic_rush_dir: Vector2 = Vector2.ZERO
var _seismic_rush_dmg: int = 20
var _seismic_hit_ids: Dictionary = {}
var is_invisible: bool = false
var _invis_timer: float = 0.0
var guaranteed_crit_next: bool = false
var active_stellar_orbs: Node = null
var pet_node: Node2D = null

# Aiming & Input (Host receives client inputs here)
var aim_angle: float = 0.0
var move_input: Vector2 = Vector2.ZERO
var remote_input: Dictionary = {
	"move": Vector2.ZERO,
	"aim": 0.0,
	"fire_held": false,
	"interact_held": false,
}
var _net_send_accum: float = 0.0
var _target_net_pos: Vector2 = Vector2.ZERO
var _has_net_pos: bool = false
var _current_anim: StringName = &"idle"

# Visual Nodes
var _sprite: AnimatedSprite2D
var _weapon_pivot: Node2D
var _weapon_sprite: AnimatedSprite2D
var _name_label: Label
var _bar_draw: Node2D
var _shadow: Node2D
var _world_effects_parent: Node = null

func setup(p_peer_id: int, p_name: String, p_char_id: String, p_skill_id: String, p_level: int, saved_state: Dictionary = {}) -> void:
	peer_id = p_peer_id
	player_name = p_name
	character_id = p_char_id
	char_level = clampi(p_level, 1, 5)
	char_data = ContentDB.get_character(character_id)
	skill_id = p_skill_id if p_skill_id != "" else (char_data.skill_ids[0] if char_data.skill_ids.size() > 0 else "seismic_rush")
	skill_data = ContentDB.get_skill(skill_id)
	if skill_data == null and char_data.skill_ids.size() > 0:
		skill_id = char_data.skill_ids[0]
		skill_data = ContentDB.get_skill(skill_id)

	name = "Player_%d" % peer_id
	add_to_group("players")
	z_index = 35
	collision_layer = (1 << 2)
	collision_mask = (1 << 0) | (1 << 1)

	# Components
	stats = StatModifierComponent.new()
	add_child(stats)
	stats.setup(char_data.passive_id, char_level)

	health = HealthComponent.new()
	add_child(health)
	var hp_max := char_data.get_upgraded_max_hp(char_level) + stats.bonus_max_hp
	var arm_max := char_data.get_upgraded_max_armor(char_level) + stats.bonus_max_armor
	var en_max := char_data.get_upgraded_max_energy(char_level) + stats.bonus_max_energy
	health.configure(hp_max, arm_max, en_max, true, char_data.armor_regen_delay, char_data.armor_regen_interval)
	if char_data.passive_id == "iron_skin":
		health.extra_iframe_bonus = 0.4
	health.stats_changed.connect(_emit_stats_changed)
	health.armor_broken.connect(_on_armor_broken)
	health.armor_regenerated.connect(func() -> void: AudioManager.play_sfx("armor_regen", 0.05, -7.0))
	health.downed_state_changed.connect(_on_downed_changed)
	health.died.connect(_on_died)

	status_effects = StatusEffectComponent.new()
	add_child(status_effects)
	status_effects.fire_immune = stats.fire_and_blast_shield
	status_effects.dot_tick.connect(_on_dot_tick)

	# Weapons
	if not saved_state.is_empty():
		var sb: Array = saved_state.get("buffs", [])
		for bid in sb:
			stats.add_buff(String(bid), peer_id)
		_recompute_max_stats(false)
		health.hp = clampi(int(saved_state.get("hp", health.max_hp)), 1, health.max_hp)
		health.armor = health.max_armor
		health.energy = clampi(int(saved_state.get("energy", health.max_energy)), 0, health.max_energy)
		weapon_ids.clear()
		for wid in saved_state.get("weapons", [char_data.starter_weapon_id]):
			weapon_ids.append(String(wid))
		weapon_ammo.clear()
		for am in saved_state.get("ammo", [0]):
			weapon_ammo.append(int(am))
		active_slot = clampi(int(saved_state.get("active_slot", 0)), 0, maxi(0, weapon_ids.size() - 1))
	else:
		weapon_ids = [char_data.starter_weapon_id]
		var w0 := ContentDB.get_weapon(char_data.starter_weapon_id)
		weapon_ammo = [w0.magazine_size if w0 != null else 0]
		active_slot = 0

	_build_visuals()
	_refresh_weapon_visual()
	call_deferred("_emit_initial_ui")

func _build_visuals() -> void:
	# Fixed foot collider (independent of animation!)
	var col := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 5.5
	col.shape = sh
	col.position = Vector2(0, 2)
	add_child(col)

	_shadow = _OvalShadow.new()
	_shadow.position = Vector2(0, 6)
	add_child(_shadow)

	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = SpriteFramesBuilder.build_character_frames(character_id)
	_sprite.offset = Vector2(0, -10)
	add_child(_sprite)
	_sprite.play(&"idle")

	_weapon_pivot = Node2D.new()
	_weapon_pivot.position = Vector2(0, -4)
	_weapon_pivot.z_index = 2
	add_child(_weapon_pivot)

	_weapon_sprite = AnimatedSprite2D.new()
	_weapon_sprite.position = Vector2(8, 0)
	_weapon_pivot.add_child(_weapon_sprite)

	_bar_draw = _OverheadBars.new()
	_bar_draw.player_ref = self
	_bar_draw.position = Vector2(0, -24)
	_bar_draw.z_index = 10
	add_child(_bar_draw)

	if NetworkManager.is_multiplayer_active():
		_name_label = Label.new()
		_name_label.text = player_name
		_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name_label.position = Vector2(-40, -35)
		_name_label.size = Vector2(80, 12)
		_name_label.add_theme_font_size_override("font_size", 7)
		_name_label.add_theme_color_override("font_color", char_data.accent_color if is_local_controlled() else Color("#E2E8F0"))
		_name_label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08, 1))
		_name_label.add_theme_constant_override("outline_size", 2)
		add_child(_name_label)

func _emit_initial_ui() -> void:
	_emit_stats_changed()
	_emit_weapon_changed()
	EventBus.player_spawned.emit(peer_id, self)

func spawn_pet_in(parent: Node) -> void:
	if is_instance_valid(pet_node):
		pet_node.queue_free()
	var pet := SummonEntities.AetherPupPet.new()
	pet.follow_player = self
	pet.owner_peer_id = peer_id
	pet.global_position = global_position + Vector2(-16, 8)
	parent.add_child(pet)
	pet_node = pet

func is_local_controlled() -> bool:
	return peer_id == NetworkManager.local_peer_id()

func get_effects_parent() -> Node:
	if is_instance_valid(_world_effects_parent):
		return _world_effects_parent
	return get_parent()

func get_active_weapon() -> WeaponData:
	if weapon_ids.is_empty():
		return ContentDB.get_weapon("aether_pistol")
	return ContentDB.get_weapon(weapon_ids[clampi(active_slot, 0, weapon_ids.size() - 1)])

func _unhandled_input(event: InputEvent) -> void:
	if not is_local_controlled() or get_tree().paused:
		return
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			request_swap_weapon()

func _physics_process(delta: float) -> void:
	if is_local_controlled():
		_process_local_controls(delta)
	elif not NetworkManager.is_host():
		# Smooth interpolation for remote players on clients
		if _has_net_pos:
			global_position = global_position.lerp(_target_net_pos, clampf(delta * 16.0, 0.0, 1.0))
		_update_visual_orientation()
		return

	if NetworkManager.is_host():
		_simulate_host_tick(delta)
	else:
		# Client-side prediction for responsive feel + smooth host reconciliation
		var spd := _effective_move_speed()
		velocity = move_input * spd
		move_and_slide()
		if _has_net_pos:
			var err := global_position.distance_to(_target_net_pos)
			if err > 36.0:
				global_position = _target_net_pos
			elif err > 2.0:
				global_position = global_position.lerp(_target_net_pos, clampf(delta * 12.0, 0.0, 1.0))
		_update_visual_orientation()
		_update_move_anim(move_input.length() > 0.1)

func _process_local_controls(delta: float) -> void:
	# 8-direction normalized movement
	var mv := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_up", "move_down")
	)
	if mv.length() > 1.0:
		mv = mv.normalized()
	move_input = mv

	# Aim via mouse (or right gamepad stick if moved)
	var joy_aim := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if joy_aim.length() > 0.3:
		aim_angle = joy_aim.angle()
	else:
		aim_angle = (get_global_mouse_position() - global_position).angle()

	var fire_held := Input.is_action_pressed("attack")
	var fire_just := Input.is_action_just_pressed("attack")
	var fire_rel := Input.is_action_just_released("attack")
	var interact_held := Input.is_action_pressed("interact")
	var interact_just := Input.is_action_just_pressed("interact")

	if Input.is_action_just_pressed("swap_weapon"):
		request_swap_weapon()
	if Input.is_action_just_pressed("reload"):
		request_reload()
	if Input.is_action_just_pressed("skill"):
		request_skill()
	if Input.is_action_just_pressed("dash"):
		request_dash()
	if interact_just:
		request_interact()

	if NetworkManager.is_host():
		remote_input["move"] = mv
		remote_input["aim"] = aim_angle
		remote_input["fire_held"] = fire_held
		remote_input["interact_held"] = interact_held
		if fire_just:
			_on_fire_pressed()
		if fire_rel:
			_on_fire_released()
	else:
		if fire_just:
			_rpc_client_action.rpc_id(1, "fire_press", aim_angle)
		if fire_rel:
			_rpc_client_action.rpc_id(1, "fire_release", aim_angle)
		_net_send_accum += delta
		if _net_send_accum >= 0.04:
			_net_send_accum = 0.0
			_rpc_client_input.rpc_id(1, mv, aim_angle, fire_held, interact_held)

	_update_local_interact_prompt()

func _simulate_host_tick(delta: float) -> void:
	health.armor_regen_speed_mult = stats.armor_regen_speed_mult
	health.tick(delta)
	status_effects.tick(delta)

	if skill_cd > 0.0:
		skill_cd = maxf(0.0, skill_cd - delta)
		EventBus.player_skill_cooldown.emit(peer_id, skill_cd, _effective_skill_cooldown())
	if dash_cd > 0.0:
		dash_cd = maxf(0.0, dash_cd - delta)
	if _fire_cd > 0.0:
		_fire_cd = maxf(0.0, _fire_cd - delta)

	# Invisibility timer (Shadow Veil)
	if is_invisible:
		_invis_timer -= delta
		if _invis_timer <= 0.0:
			is_invisible = false
			stats.set_temp_bonuses(0.0, 0.0)
			_sprite.modulate.a = 1.0

	# Reload timer
	if _reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()

	# Burst fire queue
	if _burst_remaining > 0:
		_burst_timer -= delta
		if _burst_timer <= 0.0:
			_burst_remaining -= 1
			var w := get_active_weapon()
			_burst_timer = w.burst_interval if w != null else 0.07
			_perform_weapon_fire(1.0)

	var mv: Vector2 = remote_input.get("move", Vector2.ZERO)
	aim_angle = float(remote_input.get("aim", aim_angle))
	var fire_held: bool = bool(remote_input.get("fire_held", false))
	var interact_held: bool = bool(remote_input.get("interact_held", false))

	# Movement execution
	if health.is_dead:
		_seismic_rush_timer = 0.0
		_dash_timer = 0.0
		velocity = Vector2.ZERO
	elif _seismic_rush_timer > 0.0:
		_seismic_rush_timer -= delta
		velocity = _seismic_rush_dir * 320.0
		move_and_slide()
		_tick_seismic_rush_hits()
	elif _dash_timer > 0.0:
		_dash_timer -= delta
		velocity = _dash_dir * (char_data.dash_distance / 0.16)
		move_and_slide()
	else:
		velocity = mv * _effective_move_speed()
		move_and_slide()

	# Combat inputs (only when alive & not downed)
	if not health.is_downed and not health.is_dead:
		var w := get_active_weapon()
		if w != null:
			if fire_held:
				if w.fire_mode in [WeaponData.FireMode.AUTO, WeaponData.FireMode.CONTINUOUS_LASER]:
					_spinup_time = minf(2.0, _spinup_time + delta)
					if _fire_cd <= 0.0 and not _reloading:
						_try_trigger_fire()
				elif w.fire_mode == WeaponData.FireMode.CHARGE:
					_charging = true
					_charge_time = minf(w.charge_time, _charge_time + delta)
			else:
				_spinup_time = maxf(0.0, _spinup_time - delta * 2.0)
				if _charging:
					_release_charge_shot()

		# Co-op Revive handling (hold E near downed ally)
		if interact_held:
			_try_revive_nearby_ally(delta)

	_update_visual_orientation()
	_update_move_anim(velocity.length() > 4.0)
	_bar_draw.queue_redraw()

	# Replicate snapshot to clients in LAN
	if NetworkManager.is_multiplayer_active():
		_net_send_accum += delta
		if _net_send_accum >= 0.04:
			_net_send_accum = 0.0
			_rpc_sync_state.rpc(global_position, aim_angle, String(_current_anim), is_invisible, health.hp, health.max_hp, health.armor, health.max_armor, health.energy, health.max_energy, health.is_downed, health.revive_progress, skill_cd)

func _effective_move_speed() -> float:
	if health.is_dead:
		return 0.0
	if health.is_downed:
		return char_data.move_speed * 0.25
	var sp := char_data.move_speed * stats.move_speed_mult * status_effects.get_speed_multiplier()
	if _charging:
		sp *= 0.72
	return sp

func _effective_skill_cooldown() -> float:
	if skill_data == null:
		return 5.0
	return maxf(1.5, skill_data.cooldown * stats.cooldown_mult)

# --- Weapon Firing ---
func _on_fire_pressed() -> void:
	if health.is_downed or health.is_dead or _reloading:
		return
	var w := get_active_weapon()
	if w == null:
		return
	if w.fire_mode == WeaponData.FireMode.CHARGE:
		_charging = true
		_charge_time = 0.0
	elif _fire_cd <= 0.0:
		_try_trigger_fire()

func _on_fire_released() -> void:
	if _charging:
		_release_charge_shot()

func _release_charge_shot() -> void:
	_charging = false
	var w := get_active_weapon()
	if w == null or _fire_cd > 0.0:
		_charge_time = 0.0
		return
	var ratio := clampf(_charge_time / maxf(0.1, w.charge_time), 0.35, 1.0)
	_charge_time = 0.0
	_try_trigger_fire(ratio)

func _try_trigger_fire(charge_ratio: float = 1.0) -> void:
	var w := get_active_weapon()
	if w == null or health.is_downed or health.is_dead:
		return
	# Check magazine
	if w.magazine_size > 0 and weapon_ammo[active_slot] <= 0:
		_start_reload()
		return
	# Check energy
	if w.energy_cost > 0 and not health.spend_energy(w.energy_cost):
		AudioManager.play_sfx("empty", 0.05, -2.0)
		EventBus.floating_text.emit(global_position, "SEM ENERGIA", Color("#38BDF8"))
		_fire_cd = 0.28
		return

	var spin_bonus := (w.spinup_max_bonus * (_spinup_time / 2.0)) if w.spinup_max_bonus > 0.0 else 0.0
	var eff_rate := maxf(0.25, w.fire_rate * stats.fire_rate_mult * (1.0 + spin_bonus))
	_fire_cd = 1.0 / eff_rate

	if w.fire_mode == WeaponData.FireMode.BURST and w.burst_count > 1:
		_burst_remaining = w.burst_count - 1
		_burst_timer = w.burst_interval

	_perform_weapon_fire(charge_ratio)

func _perform_weapon_fire(charge_ratio: float) -> void:
	var w := get_active_weapon()
	if w == null:
		return
	var is_last_bullet := false
	if w.magazine_size > 0:
		weapon_ammo[active_slot] = maxi(0, weapon_ammo[active_slot] - 1)
		is_last_bullet = (weapon_ammo[active_slot] == 0)
		_emit_weapon_changed()

	var aim_dir := Vector2.from_angle(aim_angle)
	var muzzle := global_position + Vector2(0, -4) + aim_dir * 12.0

	# Crit calculation
	var crit_chance := char_data.base_crit_chance + w.crit_chance + stats.crit_chance_add
	var is_crit := guaranteed_crit_next or (randf() < crit_chance)
	var crit_mult := w.crit_multiplier
	if guaranteed_crit_next:
		crit_mult = 2.5
		guaranteed_crit_next = false
		if is_invisible:
			is_invisible = false
			stats.set_temp_bonuses(0.0, 0.0)
			_sprite.modulate.a = 1.0

	var raw_dmg := float(w.damage) * stats.damage_mult * charge_ratio
	if is_last_bullet and w.last_shot_bonus > 1.0:
		raw_dmg *= w.last_shot_bonus
	if w.element != WeaponData.ElementType.NONE:
		raw_dmg *= stats.elemental_damage_mult
	if is_crit:
		raw_dmg *= crit_mult
	var final_dmg := maxi(1, int(round(raw_dmg)))

	var world := get_effects_parent()
	AudioManager.play_sfx(w.sfx_fire, 0.08, -2.0)
	_play_attack_anim(w.fire_mode == WeaponData.FireMode.MELEE)

	if w.fire_mode == WeaponData.FireMode.MELEE:
		var sl := MeleeSlash.new()
		sl.configure({
			"owner_peer_id": peer_id,
			"pos": global_position + Vector2(0, -4),
			"dir": aim_dir,
			"reach": w.attack_range * stats.melee_range_mult,
			"arc_deg": w.melee_arc_degrees,
			"damage": final_dmg,
			"is_crit": is_crit,
			"knockback": w.knockback,
			"stun": w.stun_duration,
			"cut_bullets": w.destroys_projectiles,
			"reflect_bullets": stats.melee_reflects_bullets,
			"color": w.projectile_color,
		})
		world.add_child(sl)
		# Phantom Slash synergy: melee crits fire a flying piercing slash wave!
		if is_crit and stats.syn_phantom_slash:
			var wave := Projectile.new()
			wave.configure({
				"player_owned": true, "owner_peer_id": peer_id, "pos": muzzle, "dir": aim_dir,
				"speed": 420.0, "damage": final_dmg, "is_crit": true, "range": 260.0, "pierce": 3,
				"sprite": "res://assets/projectiles/sniper_beam.png", "color": Color("#2DD4BF"),
			})
			world.add_child(wave)
	elif w.fire_mode in [WeaponData.FireMode.LASER, WeaponData.FireMode.CONTINUOUS_LASER]:
		_fire_bouncing_laser(muzzle, aim_dir, w, final_dmg, is_crit, world)
	else:
		VfxSpawner.spawn_anim(world, "muzzle_flash", muzzle, aim_angle, w.projectile_color, 0.9)
		var count := maxi(1, w.pellets)
		var spread_rad := deg_to_rad(w.spread_degrees * stats.spread_mult)
		for i in count:
			var ang := aim_angle
			if count > 1:
				ang += lerpf(-spread_rad * 0.5, spread_rad * 0.5, float(i) / float(count - 1)) + randf_range(-0.03, 0.03)
			else:
				ang += randf_range(-spread_rad * 0.5, spread_rad * 0.5)
			var pdir := Vector2.from_angle(ang)
			var p := Projectile.new()
			p.configure({
				"player_owned": true,
				"owner_peer_id": peer_id,
				"owner_node": self,
				"pos": muzzle,
				"dir": pdir,
				"speed": w.projectile_speed * stats.projectile_speed_mult * (1.2 if charge_ratio >= 0.95 else 1.0),
				"damage": final_dmg,
				"is_crit": is_crit,
				"knockback": w.knockback,
				"range": w.attack_range,
				"pierce": w.pierce_count + (1 if charge_ratio >= 0.95 and w.fire_mode == WeaponData.FireMode.CHARGE else 0),
				"bounces": w.bounce_count + stats.extra_bounces,
				"homing": w.homing_strength,
				"explosion_radius": w.explosion_radius,
				"fire_pool": w.leaves_fire_pool,
				"chain_lightning": w.chain_lightning_targets,
				"boomerang": w.boomerang_return,
				"element": w.element,
				"element_chance": w.element_chance,
				"elemental_mult": stats.elemental_damage_mult,
				"syn_prism": stats.syn_elemental_prism,
				"crit_chain": stats.crit_chain_lightning,
				"sprite": w.projectile_sprite_path,
				"color": w.projectile_color,
			})
			world.add_child(p)
			if NetworkManager.is_multiplayer_active():
				_rpc_visual_projectile.rpc(muzzle, pdir, w.projectile_speed * stats.projectile_speed_mult, w.attack_range, w.projectile_sprite_path, w.projectile_color, w.sfx_fire)

	# Trigger Stellar Orbs synergy if active!
	if is_instance_valid(active_stellar_orbs) and active_stellar_orbs.has_method("trigger_coordinated_strike"):
		active_stellar_orbs.call("trigger_coordinated_strike", aim_dir, w, stats.damage_mult)

	if w.magazine_size > 0 and weapon_ammo[active_slot] <= 0:
		_start_reload()

func _fire_bouncing_laser(origin: Vector2, dir: Vector2, w: WeaponData, dmg: int, is_crit: bool, world: Node) -> void:
	var pts := PackedVector2Array([origin])
	var cur_pos := origin
	var cur_dir := dir.normalized()
	var remaining := w.attack_range
	var bounces := w.bounce_count + stats.extra_bounces
	var space := get_world_2d().direct_space_state
	var seg_dmg := dmg

	for _step in (bounces + 1):
		var end_pt := cur_pos + cur_dir * remaining
		var q := PhysicsRayQueryParameters2D.create(cur_pos, end_pt, (1 << 0) | (1 << 1))
		var hit := space.intersect_ray(q)
		var seg_end := end_pt
		if not hit.is_empty():
			seg_end = Vector2(hit["position"])
		pts.append(seg_end)

		# Hit every enemy intersecting this laser segment
		for e in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e) or not (e is Node2D):
				continue
			var closest := Geometry2D.get_closest_point_to_segment((e as Node2D).global_position, cur_pos, seg_end)
			if closest.distance_to((e as Node2D).global_position) <= 13.0 and e.has_method("apply_hit"):
				e.call("apply_hit", {
					"damage": seg_dmg,
					"is_crit": is_crit,
					"knockback": cur_dir * 45.0,
					"element": w.element if randf() <= maxf(w.element_chance, 0.5) else WeaponData.ElementType.NONE,
					"elemental_mult": stats.elemental_damage_mult,
					"attacker_peer_id": peer_id,
				})

		if hit.is_empty():
			break
		var dist := cur_pos.distance_to(seg_end)
		remaining -= dist
		if remaining <= 12.0:
			break
		var n: Vector2 = hit["normal"]
		cur_dir = cur_dir.bounce(n).normalized()
		cur_pos = seg_end + n * 2.0
		if stats.syn_elemental_prism:
			seg_dmg = int(round(float(seg_dmg) * 1.25))

	VfxSpawner.spawn_laser_beam(world, pts, w.projectile_color, 4.0 if w.fire_mode == WeaponData.FireMode.LASER else 5.0, 0.16)
	if NetworkManager.is_multiplayer_active():
		_rpc_visual_laser.rpc(pts, w.projectile_color, w.sfx_fire)

# --- Reload, Weapon Swap & Pickup ---
func _start_reload() -> void:
	var w := get_active_weapon()
	if w == null or w.magazine_size <= 0 or _reloading:
		return
	if weapon_ammo[active_slot] >= w.magazine_size:
		return
	_reloading = true
	_reload_timer = maxf(0.25, w.reload_time / maxf(0.5, stats.fire_rate_mult))
	AudioManager.play_sfx("reload", 0.05, -2.0)

func _finish_reload() -> void:
	_reloading = false
	var w := get_active_weapon()
	if w != null and w.magazine_size > 0:
		weapon_ammo[active_slot] = w.magazine_size
		_emit_weapon_changed()

func request_reload() -> void:
	if NetworkManager.is_host():
		_start_reload()
	else:
		_rpc_client_action.rpc_id(1, "reload", aim_angle)

func request_swap_weapon() -> void:
	if NetworkManager.is_host():
		_do_swap_weapon()
	else:
		_rpc_client_action.rpc_id(1, "swap", aim_angle)

func _do_swap_weapon() -> void:
	if weapon_ids.size() <= 1:
		return
	_reloading = false
	_charging = false
	active_slot = (active_slot + 1) % weapon_ids.size()
	_refresh_weapon_visual()
	_emit_weapon_changed()
	AudioManager.play_sfx("ui_hover", 0.06, -3.0)
	if NetworkManager.is_multiplayer_active():
		_rpc_sync_weapons.rpc(weapon_ids, weapon_ammo, active_slot)

func pickup_weapon(new_weapon_id: String) -> String:
	var wd := ContentDB.get_weapon(new_weapon_id)
	if wd == null:
		return ""
	var dropped := ""
	if weapon_ids.size() < stats.max_weapon_slots:
		weapon_ids.append(new_weapon_id)
		weapon_ammo.append(wd.magazine_size)
		active_slot = weapon_ids.size() - 1
	else:
		dropped = weapon_ids[active_slot]
		weapon_ids[active_slot] = new_weapon_id
		weapon_ammo[active_slot] = wd.magazine_size
	_reloading = false
	_refresh_weapon_visual()
	_emit_weapon_changed()
	if NetworkManager.is_multiplayer_active():
		_rpc_sync_weapons.rpc(weapon_ids, weapon_ammo, active_slot)
	return dropped

# --- Skill, Dash, Interact & Buffs ---
func request_skill() -> void:
	if NetworkManager.is_host():
		_do_cast_skill()
	else:
		_rpc_client_action.rpc_id(1, "skill", aim_angle)

func _do_cast_skill() -> void:
	if health.is_downed or health.is_dead or skill_data == null or skill_cd > 0.0:
		return
	if skill_data.energy_cost > 0 and not health.spend_energy(skill_data.energy_cost):
		AudioManager.play_sfx("empty", 0.05)
		return
	skill_cd = _effective_skill_cooldown()
	_sprite.play(&"skill")
	SkillExecutor.execute(self, skill_data, Vector2.from_angle(aim_angle), get_effects_parent())
	EventBus.player_skill_cooldown.emit(peer_id, skill_cd, _effective_skill_cooldown())

func start_seismic_rush(dir: Vector2, dmg: int, dur: float) -> void:
	_seismic_rush_dir = dir.normalized()
	_seismic_rush_dmg = dmg
	_seismic_rush_timer = dur
	_seismic_hit_ids.clear()
	health.invuln_timer = maxf(health.invuln_timer, dur + 0.15)

func _tick_seismic_rush_hits() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e is Node2D and not _seismic_hit_ids.has(e.get_instance_id()):
			if (e as Node2D).global_position.distance_to(global_position) <= 26.0:
				_seismic_hit_ids[e.get_instance_id()] = true
				if e.has_method("apply_hit"):
					e.call("apply_hit", {"damage": _seismic_rush_dmg, "is_crit": false, "knockback": _seismic_rush_dir * 210.0, "stun": 0.4, "attacker_peer_id": peer_id})
	for p in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(p) and p is Node2D and (p as Node2D).global_position.distance_to(global_position) <= 26.0:
			p.queue_free()

func activate_shadow_veil(dur: float) -> void:
	is_invisible = true
	_invis_timer = dur
	guaranteed_crit_next = true
	stats.set_temp_bonuses(0.35, 0.0)
	_sprite.modulate.a = 0.42

func request_dash() -> void:
	if NetworkManager.is_host():
		_do_dash()
	else:
		_rpc_client_action.rpc_id(1, "dash", aim_angle)

func _do_dash() -> void:
	if not char_data.has_dash or dash_cd > 0.0 or health.is_downed or health.is_dead:
		return
	var mv: Vector2 = remote_input.get("move", Vector2.ZERO)
	_dash_dir = mv.normalized() if mv.length() > 0.1 else Vector2.from_angle(aim_angle)
	_dash_timer = 0.16
	dash_cd = maxf(0.6, char_data.dash_cooldown * stats.cooldown_mult)
	health.invuln_timer = maxf(health.invuln_timer, 0.22)
	VfxSpawner.spawn_anim(get_effects_parent(), "smoke", global_position, 0.0, Color.WHITE, 0.7)
	AudioManager.play_sfx("melee", 0.12, -7.0)

func request_interact() -> void:
	if NetworkManager.is_host():
		_do_interact()
	else:
		_rpc_client_action.rpc_id(1, "interact", aim_angle)

func _do_interact() -> void:
	if health.is_downed or health.is_dead:
		return
	var best: Node = _find_nearest_interactable()
	if best != null and best.has_method("interact"):
		best.call("interact", self)

func _try_revive_nearby_ally(delta: float) -> void:
	for pl in get_tree().get_nodes_in_group("players"):
		if pl == self or not is_instance_valid(pl):
			continue
		var other := pl as PlayerController
		if other == null or not other.health.is_downed:
			continue
		if other.global_position.distance_to(global_position) <= 34.0:
			var done := other.health.advance_revive(delta, stats.revive_speed_mult)
			EventBus.player_downed_changed.emit(other.peer_id, other.health.is_downed, other.health.revive_progress)
			if done:
				if char_data.passive_id == "solar_oath":
					other.health.add_armor(2)
				AudioManager.play_sfx("revive", 0.04, 0.0)
				VfxSpawner.spawn_anim(get_effects_parent(), "heal_pulse", other.global_position, 0.0, Color("#4ADE80"), 1.6, true)
				EventBus.floating_text.emit(other.global_position, "REVIVIDO!", Color("#4ADE80"))
			break

func apply_buff(buff_id: String) -> void:
	stats.add_buff(buff_id, peer_id)
	var b := ContentDB.get_buff(buff_id)
	_recompute_max_stats(true)
	if b != null and b.bonus_max_hp > 0:
		health.heal(b.bonus_max_hp)
	status_effects.fire_immune = stats.fire_and_blast_shield
	EventBus.buff_applied.emit(peer_id, buff_id)
	if NetworkManager.is_multiplayer_active() and NetworkManager.is_host():
		_rpc_sync_buffs.rpc(stats.owned_buff_ids)

func _recompute_max_stats(preserve_ratio: bool) -> void:
	var new_hp := char_data.get_upgraded_max_hp(char_level) + stats.bonus_max_hp
	var new_arm := char_data.get_upgraded_max_armor(char_level) + stats.bonus_max_armor
	var new_en := char_data.get_upgraded_max_energy(char_level) + stats.bonus_max_energy
	health.max_hp = new_hp
	health.max_armor = new_arm
	health.max_energy = new_en
	if not preserve_ratio:
		health.hp = mini(health.hp, health.max_hp)
	health.armor = mini(health.armor, health.max_armor)
	health.energy = mini(health.energy, health.max_energy)
	_emit_stats_changed()

func on_enemy_killed_by_me() -> void:
	if char_data.passive_id == "shadow_agility":
		skill_cd = maxf(0.0, skill_cd - 1.0)
		dash_cd = maxf(0.0, dash_cd - 1.0)
	if stats.siphon_on_kills:
		_siphon_kill_counter += 1
		if _siphon_kill_counter >= 10:
			_siphon_kill_counter = 0
			health.heal(1)
			health.restore_energy(15)
			EventBus.floating_text.emit(global_position, "+1 HP +15 EN", Color("#4ADE80"))

func apply_enemy_damage(amount: int, is_trap_or_contact: bool = false, is_fire_or_blast: bool = false) -> void:
	if not NetworkManager.is_host():
		return
	if is_trap_or_contact and stats.trap_and_contact_immune:
		return
	var dmg := amount
	if is_fire_or_blast and stats.fire_and_blast_shield:
		dmg = maxi(0, int(floor(float(amount) * 0.5)))
		if dmg == 0:
			return
	var has_alive_ally := false
	for pl in get_tree().get_nodes_in_group("players"):
		if pl != self and is_instance_valid(pl):
			var hc: HealthComponent = pl.get("health")
			if hc != null and not hc.is_downed and not hc.is_dead:
				has_alive_ally = true
				break
	var res := health.take_damage(dmg, false, has_alive_ally)
	if int(res["applied"]) <= 0:
		return
	_sprite.play(&"hurt")
	EventBus.camera_shake_requested.emit(3.5 if res["hit_hp"] else 1.8, 0.14)
	if res["armor_broke"]:
		AudioManager.play_sfx("armor_break", 0.05, 0.0)
		EventBus.floating_text.emit(global_position, "ESCUDO QUEBRADO", Color("#94A3B8"))
	elif res["hit_hp"]:
		AudioManager.play_sfx("player_hurt", 0.06, 0.0)
		EventBus.damage_dealt.emit(global_position, dmg, false, Color("#FF2A4B"))
	else:
		AudioManager.play_sfx("armor_hit", 0.06, -2.0)

func _on_armor_broken() -> void:
	if stats.syn_bulwark_pulse and NetworkManager.is_host():
		VfxSpawner.spawn_anim(get_effects_parent(), "shield_dome", global_position, 0.0, Color("#60A5FA"), 1.6)
		for p in get_tree().get_nodes_in_group("enemy_projectiles"):
			if is_instance_valid(p) and p is Node2D and (p as Node2D).global_position.distance_to(global_position) <= 84.0:
				p.queue_free()

func _on_dot_tick(dmg: int, _elem: WeaponData.ElementType) -> void:
	apply_enemy_damage(dmg, false, true)

func _on_downed_changed(downed: bool) -> void:
	if downed:
		_sprite.play(&"death")
		EventBus.floating_text.emit(global_position, "CAÍDO!", Color("#F43F5E"))
	EventBus.player_downed_changed.emit(peer_id, downed, health.revive_progress)

func _on_died() -> void:
	_reloading = false
	_charging = false
	_burst_remaining = 0
	_dash_timer = 0.0
	_seismic_rush_timer = 0.0
	velocity = Vector2.ZERO
	_current_anim = &"death"
	if _sprite != null and _sprite.sprite_frames.has_animation(&"death"):
		_sprite.play(&"death")
	EventBus.floating_text.emit(global_position, "VOCÊ MORREU!", Color("#F43F5E"))
	EventBus.player_downed_changed.emit(peer_id, true, 0.0)

# --- Visuals & Prompts ---
func _refresh_weapon_visual() -> void:
	var w := get_active_weapon()
	if w == null or _weapon_sprite == null:
		return
	var is_tall := w.category in [WeaponData.Category.MELEE, WeaponData.Category.MAGIC]
	var sf := SpriteFramesBuilder.build_single_anim(w.sprite_path, "fire", 32, 32 if is_tall else 16, 18.0, false)
	_weapon_sprite.sprite_frames = sf
	_weapon_sprite.animation = &"fire"
	_weapon_sprite.frame = 0
	_weapon_sprite.stop()

func _play_attack_anim(is_melee: bool) -> void:
	if _weapon_sprite != null:
		_weapon_sprite.frame = 0
		_weapon_sprite.play(&"fire")
	if not health.is_downed:
		_current_anim = &"attack" if is_melee else &"shoot"
		_sprite.play(_current_anim)

func _update_visual_orientation() -> void:
	var facing_left := cos(aim_angle) < 0.0
	_sprite.flip_h = facing_left
	_sprite.modulate = status_effects.get_visual_tint()
	if is_invisible:
		_sprite.modulate.a = 0.42
	elif health.invuln_timer > 0.0:
		_sprite.modulate.a = 0.55 if (int(Time.get_ticks_msec() / 60) % 2 == 0) else 1.0
	else:
		_sprite.modulate.a = 1.0

	_weapon_pivot.visible = not health.is_downed and not health.is_dead
	_weapon_pivot.rotation = aim_angle
	_weapon_sprite.flip_v = facing_left

func _update_move_anim(is_moving: bool) -> void:
	if health.is_downed or health.is_dead:
		return
	if _sprite.animation in [&"attack", &"shoot", &"skill", &"hurt"] and _sprite.is_playing():
		return
	var target: StringName = &"walk" if is_moving else &"idle"
	if _sprite.animation != target:
		_current_anim = target
		_sprite.play(target)

func _find_nearest_interactable() -> Node:
	var best: Node = null
	var bd := 32.0
	for it in get_tree().get_nodes_in_group("interactables"):
		if not is_instance_valid(it) or not (it is Node2D):
			continue
		var d := (it as Node2D).global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = it
	return best

func _update_local_interact_prompt() -> void:
	# Check downed ally revive prompt first
	for pl in get_tree().get_nodes_in_group("players"):
		if pl != self and is_instance_valid(pl):
			var other := pl as PlayerController
			if other != null and other.health.is_downed and other.global_position.distance_to(global_position) <= 34.0:
				EventBus.interact_prompt_changed.emit(true, "[Segurar E] Reviver %s (%d%%)" % [other.player_name, int(other.health.revive_progress * 100.0)], "Ressuscita com 50% HP", Color("#4ADE80"))
				return
	var inter := _find_nearest_interactable()
	if inter != null and inter.has_method("get_prompt_info"):
		var info: Dictionary = inter.call("get_prompt_info")
		EventBus.interact_prompt_changed.emit(true, String(info.get("text", "[E] Interagir")), String(info.get("detail", "")), Color(info.get("color", Color.WHITE)))
	else:
		EventBus.interact_prompt_changed.emit(false, "", "", Color.WHITE)

func _emit_stats_changed() -> void:
	var d := health.to_dict()
	d["name"] = player_name
	d["character_id"] = character_id
	d["skill_id"] = skill_id
	d["buffs"] = stats.owned_buff_ids.duplicate()
	d["synergies"] = stats.active_synergies.duplicate(true)
	EventBus.player_stats_changed.emit(peer_id, d)

func _emit_weapon_changed() -> void:
	EventBus.player_weapon_changed.emit(peer_id, active_slot, weapon_ids.duplicate(), weapon_ammo.duplicate())

func export_run_state() -> Dictionary:
	return {
		"hp": health.hp,
		"energy": health.energy,
		"weapons": weapon_ids.duplicate(),
		"ammo": weapon_ammo.duplicate(),
		"active_slot": active_slot,
		"buffs": stats.owned_buff_ids.duplicate(),
	}

# --- Multiplayer RPCs ---
@rpc("any_peer", "unreliable_ordered")
func _rpc_client_input(mv: Vector2, aim: float, fire_h: bool, inter_h: bool) -> void:
	if not NetworkManager.is_host() or multiplayer.get_remote_sender_id() != peer_id:
		return
	remote_input["move"] = mv.limit_length(1.0)
	remote_input["aim"] = aim
	remote_input["fire_held"] = fire_h
	remote_input["interact_held"] = inter_h

@rpc("any_peer", "reliable")
func _rpc_client_action(act: String, aim: float) -> void:
	if not NetworkManager.is_host() or multiplayer.get_remote_sender_id() != peer_id:
		return
	aim_angle = aim
	remote_input["aim"] = aim
	match act:
		"fire_press": _on_fire_pressed()
		"fire_release": _on_fire_released()
		"swap": _do_swap_weapon()
		"reload": _start_reload()
		"skill": _do_cast_skill()
		"dash": _do_dash()
		"interact": _do_interact()

@rpc("authority", "unreliable_ordered")
func _rpc_sync_state(pos: Vector2, aim: float, anim: String, invis: bool, hp: int, mhp: int, arm: int, marm: int, en: int, men: int, downed: bool, rev: float, sk_cd: float) -> void:
	_target_net_pos = pos
	_has_net_pos = true
	if not is_local_controlled():
		aim_angle = aim
		var an := StringName(anim)
		if _sprite != null and _sprite.sprite_frames.has_animation(an) and _sprite.animation != an:
			_sprite.play(an)
	is_invisible = invis
	var changed := (health.hp != hp or health.armor != arm or health.energy != en or health.is_downed != downed)
	health.hp = hp
	health.max_hp = mhp
	health.armor = arm
	health.max_armor = marm
	health.energy = en
	health.max_energy = men
	health.is_downed = downed
	health.is_dead = (hp <= 0 and not downed)
	health.revive_progress = rev
	skill_cd = sk_cd
	if changed:
		_emit_stats_changed()
	EventBus.player_skill_cooldown.emit(peer_id, skill_cd, _effective_skill_cooldown())
	_bar_draw.queue_redraw()

@rpc("authority", "reliable")
func _rpc_sync_weapons(wids: Array, ammo: Array, slot: int) -> void:
	weapon_ids.clear()
	for w in wids:
		weapon_ids.append(String(w))
	weapon_ammo.clear()
	for a in ammo:
		weapon_ammo.append(int(a))
	active_slot = slot
	_refresh_weapon_visual()
	_emit_weapon_changed()

@rpc("authority", "reliable")
func _rpc_sync_buffs(buff_ids: Array) -> void:
	stats.owned_buff_ids.clear()
	for b in buff_ids:
		stats.owned_buff_ids.append(String(b))
	stats.recalculate()
	_emit_stats_changed()

@rpc("authority", "reliable")
func _rpc_visual_projectile(pos: Vector2, dir: Vector2, spd: float, rng: float, spr: String, col: Color, sfx: String) -> void:
	if NetworkManager.is_host():
		return
	AudioManager.play_sfx(sfx, 0.08, -4.0)
	var p := Projectile.new()
	p.configure({
		"player_owned": true, "visual_only": true, "pos": pos, "dir": dir,
		"speed": spd, "range": rng, "sprite": spr, "color": col,
	})
	get_effects_parent().add_child(p)

@rpc("authority", "reliable")
func _rpc_visual_laser(pts: PackedVector2Array, col: Color, sfx: String) -> void:
	if NetworkManager.is_host():
		return
	AudioManager.play_sfx(sfx, 0.06, -3.0)
	VfxSpawner.spawn_laser_beam(get_effects_parent(), pts, col, 4.0, 0.16)

class _OvalShadow extends Node2D:
	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, 7.0, Color(0.04, 0.03, 0.08, 0.45))

class _OverheadBars extends Node2D:
	var player_ref: PlayerController
	func _draw() -> void:
		if player_ref == null:
			return
		# Reload progress bar
		if player_ref._reloading:
			var w := player_ref.get_active_weapon()
			var total := maxf(0.1, w.reload_time) if w != null else 1.0
			var t := 1.0 - clampf(player_ref._reload_timer / total, 0.0, 1.0)
			draw_rect(Rect2(-12, -2, 24, 3), Color(0.1, 0.1, 0.15, 0.85))
			draw_rect(Rect2(-11, -1, 22.0 * t, 1.5), Color("#FBBF24"))
		# Charge weapon bar
		elif player_ref._charging:
			var w := player_ref.get_active_weapon()
			var t := clampf(player_ref._charge_time / maxf(0.1, w.charge_time if w != null else 0.7), 0.0, 1.0)
			draw_rect(Rect2(-12, -2, 24, 3), Color(0.1, 0.1, 0.15, 0.85))
			draw_rect(Rect2(-11, -1, 22.0 * t, 1.5), Color("#22D3EE"))
		# Downed revive ring
		if player_ref.health.is_downed:
			draw_arc(Vector2(0, 14), 11.0, -PI * 0.5, -PI * 0.5 + TAU * player_ref.health.revive_progress, 24, Color("#4ADE80"), 2.5)
			draw_arc(Vector2(0, 14), 11.0, 0.0, TAU, 24, Color(0.95, 0.25, 0.35, 0.45), 1.2)
