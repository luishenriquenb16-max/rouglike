class_name MeleeSlash
extends Area2D
## Diverse Melee Weapon Hitbox & Visual Renderer supporting:
## - Broadsword / Katana Crescent Slash ("slash")
## - Twin Fang Rapid Cross-Slash ("twin_daggers")
## - Long Piercing Lance Thrust ("spear_thrust")
## - Fiery Chain Whip Crack ("whip_crack")
## - 360° Scythe / Greataxe Spin & Suction Reap ("scythe_reap", "spin_360")
## - Heavy Warhammer Seismic Slam ("hammer_slam")
## Queries anatomical enemy hurtboxes and cuts/reflects enemy bullets.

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
var melee_style: String = "slash"
var element: WeaponData.ElementType = WeaponData.ElementType.NONE
var element_chance: float = 0.0
var elemental_mult: float = 1.0
var applies_mark: bool = false
var pull_inward: float = 0.0
var slash_color: Color = Color("#67E8F9")
var is_visual_only: bool = false

var _hit_ids: Dictionary = {}
var _life: float = 0.16
var _max_life: float = 0.16

func configure(cfg: Dictionary) -> void:
	owner_peer_id = int(cfg.get("owner_peer_id", 1))
	aim_dir = Vector2(cfg.get("dir", Vector2.RIGHT)).normalized()
	if aim_dir == Vector2.ZERO:
		aim_dir = Vector2.RIGHT
	reach = float(cfg.get("reach", 44.0))
	arc_half_rad = deg_to_rad(float(cfg.get("arc_deg", 120.0)) * 0.5)
	damage = int(cfg.get("damage", 10))
	is_crit = bool(cfg.get("is_crit", false))
	knockback = float(cfg.get("knockback", 110.0))
	stun_duration = float(cfg.get("stun", 0.0))
	destroys_projectiles = bool(cfg.get("cut_bullets", true))
	reflects_projectiles = bool(cfg.get("reflect_bullets", false))
	melee_style = String(cfg.get("style", "slash"))
	element = int(cfg.get("element", WeaponData.ElementType.NONE)) as WeaponData.ElementType
	element_chance = float(cfg.get("element_chance", 0.0))
	elemental_mult = float(cfg.get("elemental_mult", 1.0))
	applies_mark = bool(cfg.get("applies_mark", false))
	pull_inward = float(cfg.get("pull_inward", 0.0))
	slash_color = Color(cfg.get("color", Color("#67E8F9")))
	is_visual_only = bool(cfg.get("visual_only", false))

	global_position = Vector2(cfg.get("pos", Vector2.ZERO))
	rotation = aim_dir.angle()
	z_index = 55

	# Style-specific visual presentation!
	if melee_style in ["slash", "greataxe_cleave", "hammer_slam"]:
		var spr := AnimatedSprite2D.new()
		spr.sprite_frames = SpriteFramesBuilder.build_single_anim("res://assets/effects/melee_slash.png", "play", 48, 48, 24.0, false)
		spr.position = Vector2(reach * 0.45, 0.0)
		var sc := clampf(reach / 38.0, 0.85, 1.95)
		spr.scale = Vector2(sc, sc * (1.25 if melee_style == "greataxe_cleave" else 1.0))
		spr.modulate = slash_color
		add_child(spr)
		spr.play(&"play")
	elif melee_style == "twin_daggers":
		for flip_s in [-1.0, 1.0]:
			var spr := AnimatedSprite2D.new()
			spr.sprite_frames = SpriteFramesBuilder.build_single_anim("res://assets/effects/melee_slash.png", "play", 48, 48, 28.0, false)
			spr.position = Vector2(reach * 0.48, flip_s * 3.0)
			spr.scale = Vector2(0.78, 0.65 * flip_s)
			spr.modulate = slash_color
			add_child(spr)
			spr.play(&"play")

	_life = 0.20 if melee_style in ["whip_crack", "scythe_reap", "spin_360", "spear_thrust"] else 0.14
	_max_life = _life

	if not is_visual_only:
		call_deferred("_execute_sweep")

func _execute_sweep() -> void:
	if is_queued_for_deletion():
		return
	CombatDebugOverlay.record_attack_arc(global_position, aim_dir, reach, arc_half_rad, melee_style)

	# 1. Hit enemies intersecting anatomical melee arc / spear line / whip corridor!
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		var iid := e.get_instance_id()
		if _hit_ids.has(iid):
			continue
		var hit_ok := false
		if melee_style in ["spear_thrust", "whip_crack"]:
			var end_pt := global_position + aim_dir * reach
			var seg_w := 11.0 if melee_style == "spear_thrust" else 14.0
			if e.has_method("intersects_segment"):
				hit_ok = bool(e.call("intersects_segment", global_position, end_pt, seg_w).get("hit", false))
			else:
				hit_ok = Geometry2D.get_closest_point_to_segment((e as Node2D).global_position, global_position, end_pt).distance_to((e as Node2D).global_position) <= seg_w + 8.0
		elif e.has_method("intersects_melee_arc"):
			hit_ok = bool(e.call("intersects_melee_arc", global_position, aim_dir, reach, arc_half_rad))
		else:
			var delta_v := (e as Node2D).global_position - global_position
			var dist := delta_v.length()
			if dist <= reach + 10.0:
				var ang := absf(aim_dir.angle_to(delta_v.normalized())) if dist > 1.0 else 0.0
				hit_ok = (ang <= arc_half_rad or dist <= 16.0)

		if hit_ok:
			_hit_ids[iid] = true
			var bpos: Vector2 = e.call("get_hurtbox_center") if e.has_method("get_hurtbox_center") else (e as Node2D).global_position
			var kb_vec := (bpos - global_position).normalized() * knockback
			if pull_inward > 0.0:
				kb_vec = (global_position - bpos).normalized() * pull_inward
			var elem_applied := element if (element != WeaponData.ElementType.NONE and randf() <= maxf(element_chance, 1.0 if is_crit else 0.0)) else WeaponData.ElementType.NONE
			if e.has_method("apply_hit"):
				e.call("apply_hit", {
					"damage": damage,
					"is_crit": is_crit,
					"knockback": kb_vec,
					"stun": stun_duration,
					"element": elem_applied,
					"elemental_mult": elemental_mult,
					"applies_mark": applies_mark,
					"impact_pos": bpos,
					"attacker_peer_id": owner_peer_id,
				})

	# 2. Break destructible crates/barrels
	for prop in get_tree().get_nodes_in_group("destructibles"):
		if not is_instance_valid(prop) or not (prop is Node2D):
			continue
		var delta_p := (prop as Node2D).global_position - global_position
		if delta_p.length() <= reach + 8.0:
			var ang_p := absf(aim_dir.angle_to(delta_p.normalized())) if delta_p.length() > 1.0 else 0.0
			if ang_p <= arc_half_rad + 0.35 or delta_p.length() <= 18.0:
				if prop.has_method("take_prop_damage"):
					prop.call("take_prop_damage", damage, global_position)

	# 3. Cut or reflect enemy projectiles (Soul Knight signature mechanic!)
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
						VfxSpawner.spawn_anim(get_parent(), "smoke", proj.global_position, 0.0, slash_color, 0.5)
						proj.queue_free()
		if deflected_any:
			AudioManager.play_sfx("deflect", 0.08, -2.0)

func _process(delta: float) -> void:
	_life -= delta
	if melee_style in ["spear_thrust", "whip_crack", "scythe_reap", "spin_360", "hammer_slam"]:
		queue_redraw()
	if _life <= 0.0:
		queue_free()

func _draw() -> void:
	var t := clampf(_life / maxf(0.01, _max_life), 0.0, 1.0)
	var c := Color(slash_color.r, slash_color.g, slash_color.b, 0.90 * t)
	var cw := Color(1.0, 1.0, 1.0, 0.90 * t)
	if melee_style == "spear_thrust":
		draw_line(Vector2(6, 0), Vector2(reach, 0), c, 4.5 * t)
		draw_line(Vector2(10, 0), Vector2(reach + 4, 0), cw, 2.0 * t)
	elif melee_style == "whip_crack":
		var pts := PackedVector2Array()
		for i in 7:
			var frac := float(i) / 6.0
			var wy := sin(frac * PI * 2.5 + (1.0 - t) * 9.0) * (5.5 * (1.0 - frac * 0.4))
			pts.append(Vector2(frac * reach, wy))
		draw_polyline(pts, c, 3.2 * t)
		draw_polyline(pts, cw, 1.3 * t)
	elif melee_style in ["scythe_reap", "spin_360"]:
		draw_arc(Vector2.ZERO, reach * 0.88, -arc_half_rad, arc_half_rad, 28, c, 5.0 * t)
		draw_arc(Vector2.ZERO, reach * 0.92, -arc_half_rad * 0.85, arc_half_rad * 0.85, 24, cw, 2.0 * t)
	elif melee_style == "hammer_slam":
		draw_arc(Vector2(reach * 0.55, 0), reach * 0.48, 0.0, TAU, 22, c, 2.5 * t)
