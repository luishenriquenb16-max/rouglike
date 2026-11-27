class_name SummonEntities
extends RefCounted
## Autonomous summoned units, cooperative defensive/healing zones, fire pools, stellar orbs, and allied pet.

class TurretSummon extends Node2D:
	var owner_peer_id: int = 1
	var lifetime: float = 12.0
	var fire_timer: float = 0.0
	var damage: int = 7
	var detect_radius: float = 190.0
	var _spr: AnimatedSprite2D

	func _ready() -> void:
		add_to_group("player_summons")
		z_index = 35
		_spr = AnimatedSprite2D.new()
		_spr.sprite_frames = SpriteFramesBuilder.build_single_anim("res://assets/effects/summon_turret.png", "idle", 32, 32, 8.0, true)
		add_child(_spr)
		_spr.play(&"idle")

	func _physics_process(delta: float) -> void:
		lifetime -= delta
		if lifetime <= 0.0:
			_explode_on_expire()
			queue_free()
			return
		if not NetworkManager.is_host():
			return
		fire_timer -= delta
		if fire_timer <= 0.0:
			var target := _find_enemy()
			if target != null:
				fire_timer = 0.28
				var dir := (target.global_position - global_position).normalized()
				_spr.flip_h = dir.x < 0.0
				var p := Projectile.new()
				p.configure({
					"player_owned": true,
					"owner_peer_id": owner_peer_id,
					"pos": global_position + dir * 10.0,
					"dir": dir,
					"speed": 400.0,
					"damage": damage,
					"range": 220.0,
					"sprite": "res://assets/projectiles/bullet_gold.png",
					"color": Color("#F59E0B"),
				})
				get_parent().add_child(p)
				AudioManager.play_sfx("pistol", 0.1, -6.0)

	func _explode_on_expire() -> void:
		if get_parent() == null:
			return
		VfxSpawner.spawn_anim(get_parent(), "explosion", global_position, 0.0, Color.WHITE, 1.1, true)
		AudioManager.play_sfx("explosion", 0.08, -3.0)
		if NetworkManager.is_host():
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e is Node2D and (e as Node2D).global_position.distance_to(global_position) <= 64.0:
					if e.has_method("apply_hit"):
						e.call("apply_hit", {"damage": 24, "is_crit": false, "knockback": ((e as Node2D).global_position - global_position).normalized() * 140.0, "attacker_peer_id": owner_peer_id})

	func _find_enemy() -> Node2D:
		var best: Node2D = null
		var bd := detect_radius
		for e in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e) or not (e is Node2D) or e.get("is_intangible") == true:
				continue
			var d := (e as Node2D).global_position.distance_to(global_position)
			if d < bd:
				bd = d
				best = e as Node2D
		return best


class DroneSummon extends Node2D:
	var owner_peer_id: int = 1
	var lifetime: float = 14.0
	var fire_timer: float = 0.0
	var damage: int = 8
	var _angle: float = 0.0
	var _spr: AnimatedSprite2D

	func _ready() -> void:
		add_to_group("player_summons")
		z_index = 42
		_spr = AnimatedSprite2D.new()
		_spr.sprite_frames = SpriteFramesBuilder.build_single_anim("res://assets/effects/summon_drone.png", "idle", 24, 24, 10.0, true)
		add_child(_spr)
		_spr.play(&"idle")

	func _physics_process(delta: float) -> void:
		lifetime -= delta
		if lifetime <= 0.0:
			VfxSpawner.spawn_anim(get_parent(), "smoke", global_position, 0.0, Color("#38BDF8"), 0.8)
			queue_free()
			return
		_angle += delta * 2.6
		var ally := _find_lowest_hp_ally()
		if ally != null:
			var desired := ally.global_position + Vector2(cos(_angle), sin(_angle)) * 26.0
			global_position = global_position.lerp(desired, clampf(delta * 6.0, 0.0, 1.0))
		if not NetworkManager.is_host():
			return
		fire_timer -= delta
		if fire_timer <= 0.0:
			var target := _find_enemy()
			if target != null:
				fire_timer = 0.55
				var dir := (target.global_position - global_position).normalized()
				var p := Projectile.new()
				p.configure({
					"player_owned": true,
					"owner_peer_id": owner_peer_id,
					"pos": global_position,
					"dir": dir,
					"speed": 420.0,
					"damage": damage,
					"range": 200.0,
					"element": WeaponData.ElementType.LIGHTNING,
					"element_chance": 0.35,
					"sprite": "res://assets/projectiles/lightning_bolt.png",
					"color": Color("#38BDF8"),
				})
				get_parent().add_child(p)
				AudioManager.play_sfx("laser", 0.12, -8.0)

	func _find_lowest_hp_ally() -> Node2D:
		var best: Node2D = null
		var low_ratio := 99.0
		for pl in get_tree().get_nodes_in_group("players"):
			if not is_instance_valid(pl) or not (pl is Node2D):
				continue
			var hc: HealthComponent = pl.get("health")
			if hc != null and not hc.is_dead:
				var r := float(hc.hp) / maxf(1.0, float(hc.max_hp))
				if r < low_ratio:
					low_ratio = r
					best = pl as Node2D
		return best

	func _find_enemy() -> Node2D:
		var best: Node2D = null
		var bd := 175.0
		for e in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e) or not (e is Node2D) or e.get("is_intangible") == true:
				continue
			var d := (e as Node2D).global_position.distance_to(global_position)
			if d < bd:
				bd = d
				best = e as Node2D
		return best


class SanctuaryDome extends Node2D:
	## Protective co-op dome following Sera: destroys enemy bullets and boosts ally armor regen!
	var follow_target: Node2D = null
	var radius: float = 72.0
	var lifetime: float = 5.0
	var _spr: AnimatedSprite2D

	func _ready() -> void:
		z_index = 48
		_spr = AnimatedSprite2D.new()
		_spr.sprite_frames = SpriteFramesBuilder.build_single_anim("res://assets/effects/shield_dome.png", "play", 64, 64, 10.0, true)
		var sc := radius / 30.0
		_spr.scale = Vector2(sc, sc)
		add_child(_spr)
		_spr.play(&"play")

	func _physics_process(delta: float) -> void:
		lifetime -= delta
		if lifetime <= 0.0 or not is_instance_valid(follow_target):
			for pl in get_tree().get_nodes_in_group("players"):
				var hc: HealthComponent = pl.get("health")
				if hc != null:
					hc.temp_shield_bonus = 0.0
			queue_free()
			return
		global_position = follow_target.global_position
		if not NetworkManager.is_host():
			return
		# Destroy incoming enemy bullets
		for p in get_tree().get_nodes_in_group("enemy_projectiles"):
			if is_instance_valid(p) and p is Node2D:
				if (p as Node2D).global_position.distance_to(global_position) <= radius:
					VfxSpawner.spawn_anim(get_parent(), "smoke", (p as Node2D).global_position, 0.0, Color("#60A5FA"), 0.45)
					p.queue_free()
		# Boost armor regen for all allies inside dome
		for pl in get_tree().get_nodes_in_group("players"):
			if is_instance_valid(pl) and pl is Node2D:
				var hc: HealthComponent = pl.get("health")
				if hc != null:
					hc.temp_shield_bonus = 1.6 if (pl as Node2D).global_position.distance_to(global_position) <= radius else 0.0


class VitalSanctuaryZone extends Node2D:
	## Cooperative healing & energy restoration sanctuary zone.
	var radius: float = 84.0
	var lifetime: float = 4.0
	var _tick_t: float = 0.0

	func _ready() -> void:
		z_index = 18

	func _physics_process(delta: float) -> void:
		lifetime -= delta
		queue_redraw()
		if lifetime <= 0.0:
			queue_free()
			return
		if not NetworkManager.is_host():
			return
		_tick_t += delta
		if _tick_t >= 1.0:
			_tick_t = 0.0
			for pl in get_tree().get_nodes_in_group("players"):
				if is_instance_valid(pl) and pl is Node2D and (pl as Node2D).global_position.distance_to(global_position) <= radius:
					var hc: HealthComponent = pl.get("health")
					var st: StatusEffectComponent = pl.get("status_effects")
					if st != null:
						st.cleanse()
					if hc != null and not hc.is_downed and not hc.is_dead:
						var healed := hc.heal(1)
						var en := hc.restore_energy(18)
						if healed > 0:
							EventBus.floating_text.emit((pl as Node2D).global_position, "+%d HP" % healed, Color("#4ADE80"))
						elif en > 0:
							EventBus.floating_text.emit((pl as Node2D).global_position, "+%d EN" % en, Color("#38BDF8"))
						AudioManager.play_sfx("heal", 0.05, -6.0)

	func _draw() -> void:
		draw_circle(Vector2.ZERO, radius, Color(0.28, 0.87, 0.50, 0.16))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(0.28, 0.87, 0.50, 0.85), 2.0)


class FirePoolHazard extends Node2D:
	var radius: float = 24.0
	var lifetime: float = 2.6
	var damage: int = 3
	var owner_peer_id: int = 1
	var _tick: float = 0.0
	var _spr: AnimatedSprite2D

	func _ready() -> void:
		z_index = 14
		_spr = AnimatedSprite2D.new()
		_spr.sprite_frames = SpriteFramesBuilder.build_single_anim("res://assets/effects/fire_pool.png", "play", 32, 32, 10.0, true)
		_spr.scale = Vector2(1.4, 1.4)
		add_child(_spr)
		_spr.play(&"play")

	func _physics_process(delta: float) -> void:
		lifetime -= delta
		if lifetime <= 0.0:
			queue_free()
			return
		if not NetworkManager.is_host():
			return
		_tick += delta
		if _tick >= 0.45:
			_tick = 0.0
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e is Node2D and (e as Node2D).global_position.distance_to(global_position) <= radius:
					if e.has_method("apply_hit"):
						e.call("apply_hit", {"damage": damage, "is_crit": false, "knockback": Vector2.ZERO, "element": WeaponData.ElementType.FIRE, "attacker_peer_id": owner_peer_id})


class StellarOrbController extends Node2D:
	## 3 Orbiting Stars (direct homage to Astromancer's Stellar Streak observed in video 00:00-00:54!)
	var follow_player: Node2D = null
	var owner_peer_id: int = 1
	var lifetime: float = 7.0
	var orb_count: int = 3
	var orbit_radius: float = 26.0
	var _angle: float = 0.0
	var _orbs: Array[AnimatedSprite2D] = []
	var _strike_cd: float = 0.0

	func _ready() -> void:
		z_index = 50
		for i in orb_count:
			var spr := AnimatedSprite2D.new()
			spr.sprite_frames = SpriteFramesBuilder.build_single_anim("res://assets/effects/stellar_orb.png", "loop", 16, 16, 12.0, true)
			add_child(spr)
			spr.play(&"loop")
			_orbs.append(spr)

	func _physics_process(delta: float) -> void:
		lifetime -= delta
		_strike_cd = maxf(0.0, _strike_cd - delta)
		if lifetime <= 0.0 or not is_instance_valid(follow_player):
			queue_free()
			return
		global_position = follow_player.global_position
		_angle += delta * 3.8
		for i in _orbs.size():
			var a := _angle + float(i) * (TAU / float(_orbs.size()))
			_orbs[i].position = Vector2(cos(a), sin(a)) * orbit_radius

	func trigger_coordinated_strike(aim_dir: Vector2, weapon: WeaponData, dmg_mult: float) -> void:
		if _strike_cd > 0.0 or not NetworkManager.is_host() or get_parent() == null:
			return
		_strike_cd = 0.35
		for orb in _orbs:
			var origin := orb.global_position
			if weapon != null and weapon.fire_mode in [WeaponData.FireMode.LASER, WeaponData.FireMode.CONTINUOUS_LASER]:
				var end_pt := origin + aim_dir * 220.0
				VfxSpawner.spawn_laser_beam(get_parent(), PackedVector2Array([origin, end_pt]), Color("#2DD4BF"), 2.4, 0.12)
				for e in get_tree().get_nodes_in_group("enemies"):
					if is_instance_valid(e) and e is Node2D:
						var closest := Geometry2D.get_closest_point_to_segment((e as Node2D).global_position, origin, end_pt)
						if closest.distance_to((e as Node2D).global_position) <= 16.0 and e.has_method("apply_hit"):
							e.call("apply_hit", {"damage": int(round(9.0 * dmg_mult)), "is_crit": false, "knockback": aim_dir * 45.0, "attacker_peer_id": owner_peer_id})
			else:
				var p := Projectile.new()
				p.configure({
					"player_owned": true,
					"owner_peer_id": owner_peer_id,
					"pos": origin,
					"dir": aim_dir,
					"speed": 390.0,
					"damage": int(round(8.0 * dmg_mult)),
					"range": 280.0,
					"homing": 5.5,
					"sprite": "res://assets/projectiles/star_orb.png",
					"color": Color("#2DD4BF"),
				})
				get_parent().add_child(p)


class AetherPupPet extends Node2D:
	## Loyal allied pet companion following the hero and nibbling nearby enemies (observed in reference video!).
	var follow_player: Node2D = null
	var owner_peer_id: int = 1
	var _spr: AnimatedSprite2D
	var _atk_cd: float = 0.0

	func _ready() -> void:
		z_index = 32
		_spr = AnimatedSprite2D.new()
		var sf := SpriteFrames.new()
		if sf.has_animation(&"default"):
			sf.remove_animation(&"default")
		SpriteFramesBuilder.add_sheet_animation(sf, "res://assets/characters/pet/aether_pup_idle.png", "idle", 16, 16, 6.0, true)
		SpriteFramesBuilder.add_sheet_animation(sf, "res://assets/characters/pet/aether_pup_walk.png", "walk", 16, 16, 10.0, true)
		SpriteFramesBuilder.add_sheet_animation(sf, "res://assets/characters/pet/aether_pup_attack.png", "attack", 16, 16, 12.0, false)
		_spr.sprite_frames = sf
		add_child(_spr)
		_spr.play(&"idle")

	func _physics_process(delta: float) -> void:
		if not is_instance_valid(follow_player):
			queue_free()
			return
		_atk_cd = maxf(0.0, _atk_cd - delta)
		var target_enemy := _find_enemy_near_owner()
		var dest := follow_player.global_position + Vector2(-18, 10)
		var speed := 95.0
		if target_enemy != null:
			dest = target_enemy.global_position
			speed = 115.0

		var delta_v := dest - global_position
		if delta_v.length() > 120.0:
			global_position = follow_player.global_position + Vector2(-16, 8)
		elif delta_v.length() > 10.0:
			var step := delta_v.normalized() * speed * delta
			global_position += step
			_spr.flip_h = step.x < 0.0
			if _spr.animation != &"attack" or not _spr.is_playing():
				_spr.play(&"walk")
		else:
			if _spr.animation != &"attack" or not _spr.is_playing():
				_spr.play(&"idle")

		if NetworkManager.is_host() and target_enemy != null and _atk_cd <= 0.0:
			if target_enemy.global_position.distance_to(global_position) <= 18.0:
				_atk_cd = 1.15
				_spr.play(&"attack")
				var pet_lvl := int(SaveManager.profile["lobby_upgrades"].get("pet_training", 0))
				var dmg := 4 + pet_lvl * 2
				if target_enemy.has_method("apply_hit"):
					target_enemy.call("apply_hit", {"damage": dmg, "is_crit": false, "knockback": (target_enemy.global_position - global_position).normalized() * 55.0, "attacker_peer_id": owner_peer_id})

	func _find_enemy_near_owner() -> Node2D:
		var best: Node2D = null
		var bd := 115.0
		for e in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e) or not (e is Node2D) or e.get("is_intangible") == true:
				continue
			var d := (e as Node2D).global_position.distance_to(follow_player.global_position)
			if d < bd:
				bd = d
				best = e as Node2D
		return best
