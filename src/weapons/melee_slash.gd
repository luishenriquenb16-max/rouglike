class_name MeleeSlash
extends Area2D
## Sweeping melee arc hitbox that damages enemies once per swing, applies knockback/stun,
## and cuts or reflects enemy projectiles (faithful to Soul Knight reference video 00:14-00:20).

var owner_peer_id: int = 1
var aim_dir: Vector2 = Vector2.RIGHT
var arc_half_rad: float = deg_to_rad(60.0)
var reach: float = 44.0
var damage: int = 10
var is_crit: bool = false
var knockback: float = 110.0
var stun_duration: float = 0.0
var destroys_projectiles: bool = true
var reflects_projectiles: bool = false
var is_visual_only: bool = false

var _hit_ids: Dictionary = {}
var _life: float = 0.14

func configure(cfg: Dictionary) -> void:
	owner_peer_id = int(cfg.get("owner_peer_id", 1))
	aim_dir = Vector2(cfg.get("dir", Vector2.RIGHT)).normalized()
	reach = float(cfg.get("reach", 44.0))
	arc_half_rad = deg_to_rad(float(cfg.get("arc_deg", 120.0)) * 0.5)
	damage = int(cfg.get("damage", 10))
	is_crit = bool(cfg.get("is_crit", false))
	knockback = float(cfg.get("knockback", 110.0))
	stun_duration = float(cfg.get("stun", 0.0))
	destroys_projectiles = bool(cfg.get("cut_bullets", true))
	reflects_projectiles = bool(cfg.get("reflect_bullets", false))
	is_visual_only = bool(cfg.get("visual_only", false))

	global_position = Vector2(cfg.get("pos", Vector2.ZERO))
	rotation = aim_dir.angle()
	z_index = 55

	# Animated crescent slash sprite
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = SpriteFramesBuilder.build_single_anim("res://assets/effects/melee_slash.png", "play", 48, 48, 24.0, false)
	spr.position = Vector2(reach * 0.45, 0.0)
	var sc := clampf(reach / 38.0, 0.85, 1.85)
	spr.scale = Vector2(sc, sc)
	spr.modulate = Color(cfg.get("color", Color("#67E8F9")))
	add_child(spr)
	spr.play(&"play")

	if not is_visual_only:
		call_deferred("_execute_sweep")

func _execute_sweep() -> void:
	if is_queued_for_deletion():
		return
	# 1. Hit enemies inside arc
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		var iid := e.get_instance_id()
		if _hit_ids.has(iid):
			continue
		var delta_v := (e as Node2D).global_position - global_position
		var dist := delta_v.length()
		if dist <= reach + 10.0:
			var ang := absf(aim_dir.angle_to(delta_v.normalized())) if dist > 1.0 else 0.0
			if ang <= arc_half_rad or dist <= 16.0:
				_hit_ids[iid] = true
				if e.has_method("apply_hit"):
					e.call("apply_hit", {
						"damage": damage,
						"is_crit": is_crit,
						"knockback": delta_v.normalized() * knockback,
						"stun": stun_duration,
						"attacker_peer_id": owner_peer_id,
					})

	# 2. Break destructible crates/barrels
	for prop in get_tree().get_nodes_in_group("destructibles"):
		if not is_instance_valid(prop) or not (prop is Node2D):
			continue
		var delta_p := (prop as Node2D).global_position - global_position
		if delta_p.length() <= reach + 8.0:
			if prop.has_method("take_prop_damage"):
				prop.call("take_prop_damage", damage, global_position)

	# 3. Cut or reflect enemy projectiles (Signature Soul Knight mechanic!)
	if destroys_projectiles or reflects_projectiles:
		var deflected_any := false
		for p in get_tree().get_nodes_in_group("enemy_projectiles"):
			if not is_instance_valid(p) or not (p is Projectile):
				continue
			var proj := p as Projectile
			if not proj.destructible_by_melee:
				continue
			var delta_b := proj.global_position - global_position
			if delta_b.length() <= reach + 10.0:
				var ang := absf(aim_dir.angle_to(delta_b.normalized())) if delta_b.length() > 1.0 else 0.0
				if ang <= arc_half_rad + 0.25 or delta_b.length() <= 16.0:
					deflected_any = true
					if reflects_projectiles:
						proj.reflect_by_melee(aim_dir, owner_peer_id)
					else:
						VfxSpawner.spawn_anim(get_parent(), "smoke", proj.global_position, 0.0, Color("#67E8F9"), 0.5)
						proj.queue_free()
		if deflected_any:
			AudioManager.play_sfx("deflect", 0.08, -2.0)

func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
