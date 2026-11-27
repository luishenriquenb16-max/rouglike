class_name BulletPatternEmitter
extends RefCounted
## Parametric bullet-hell emitter for enemies and multi-phase bosses (rings, fans, spirals, bombs, lasers).

static func spawn_enemy_bullet(parent: Node, pos: Vector2, dir: Vector2, speed: float, damage: int, range_px: float = 320.0, needle: bool = false, visual_only: bool = false) -> void:
	if parent == null:
		return
	var p := Projectile.new()
	p.configure({
		"player_owned": false,
		"visual_only": visual_only,
		"destructible": true,
		"pos": pos,
		"dir": dir,
		"speed": speed,
		"damage": damage,
		"range": range_px,
		"radius": 4.5,
		"sprite": "res://assets/projectiles/enemy_needle_red.png" if needle else "res://assets/projectiles/enemy_orb_red.png",
		"color": Color("#FF2A4B"),
	})
	parent.add_child(p)

static func fire_ring(parent: Node, pos: Vector2, count: int, speed: float, damage: int, angle_offset: float = 0.0, needle: bool = false) -> void:
	for i in count:
		var ang := angle_offset + (TAU * float(i) / float(maxi(1, count)))
		spawn_enemy_bullet(parent, pos, Vector2.from_angle(ang), speed, damage, 360.0, needle)

static func fire_fan(parent: Node, pos: Vector2, dir: Vector2, count: int, spread_deg: float, speed: float, damage: int, needle: bool = false) -> void:
	var base := dir.angle()
	var spread := deg_to_rad(spread_deg)
	if count <= 1:
		spawn_enemy_bullet(parent, pos, dir, speed, damage, 340.0, needle)
		return
	for i in count:
		var t := float(i) / float(count - 1)
		var ang := base + lerpf(-spread * 0.5, spread * 0.5, t)
		spawn_enemy_bullet(parent, pos, Vector2.from_angle(ang), speed, damage, 340.0, needle)

static func spawn_telegraphed_bomb(parent: Node, target_pos: Vector2, radius: float, delay: float, damage: int) -> void:
	if parent == null:
		return
	VfxSpawner.spawn_ground_warning(parent, target_pos, radius, delay, Color(1.0, 0.22, 0.35, 0.9))
	var bomb := _DelayedBomb.new()
	bomb.global_position = target_pos
	bomb.radius = radius
	bomb.delay = delay
	bomb.damage = damage
	parent.add_child(bomb)

static func spawn_telegraphed_laser(parent: Node, origin: Vector2, dir: Vector2, max_len: float, delay: float, damage: int) -> void:
	if parent == null:
		return
	var laser := _DelayedLaser.new()
	laser.origin = origin
	laser.dir = dir.normalized()
	laser.max_len = max_len
	laser.delay = delay
	laser.damage = damage
	parent.add_child(laser)

class _DelayedBomb extends Node2D:
	var radius: float = 30.0
	var delay: float = 0.75
	var damage: int = 4
	var _t: float = 0.0
	var _spr: AnimatedSprite2D

	func _ready() -> void:
		z_index = 50
		_spr = AnimatedSprite2D.new()
		_spr.sprite_frames = SpriteFramesBuilder.build_single_anim("res://assets/projectiles/enemy_bomb.png", "loop", 16, 16, 10.0, true)
		_spr.position = Vector2(0, -42)
		add_child(_spr)
		_spr.play(&"loop")

	func _process(delta: float) -> void:
		_t += delta
		var frac := clampf(_t / maxf(0.05, delay), 0.0, 1.0)
		# Parabolic fall onto target ring
		_spr.position.y = lerpf(-42.0, 0.0, frac * frac)
		if _t >= delay:
			_detonate()
			queue_free()

	func _detonate() -> void:
		if get_parent() == null:
			return
		VfxSpawner.spawn_anim(get_parent(), "explosion", global_position, 0.0, Color.WHITE, clampf(radius / 26.0, 0.9, 1.8), true)
		AudioManager.play_sfx("explosion", 0.08, -2.0)
		EventBus.camera_shake_requested.emit(3.5, 0.16)
		if NetworkManager.is_host():
			for pl in get_tree().get_nodes_in_group("players"):
				if is_instance_valid(pl) and pl is Node2D and (pl as Node2D).global_position.distance_to(global_position) <= radius:
					if pl.has_method("apply_enemy_damage"):
						pl.call("apply_enemy_damage", damage, false, true)

class _DelayedLaser extends Node2D:
	var origin: Vector2 = Vector2.ZERO
	var dir: Vector2 = Vector2.RIGHT
	var max_len: float = 280.0
	var delay: float = 0.65
	var damage: int = 4
	var _t: float = 0.0
	var _end_pt: Vector2 = Vector2.ZERO

	func _ready() -> void:
		z_index = 58
		_compute_end()

	func _compute_end() -> void:
		var space := get_world_2d().direct_space_state
		var q := PhysicsRayQueryParameters2D.create(origin, origin + dir * max_len, (1 << 0) | (1 << 1))
		var hit := space.intersect_ray(q)
		_end_pt = Vector2(hit["position"]) if not hit.is_empty() else (origin + dir * max_len)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t >= delay:
			_fire_beam()
			queue_free()

	func _draw() -> void:
		var blink := 0.35 + 0.65 * absf(sin(_t * 28.0))
		draw_line(origin, _end_pt, Color(1.0, 0.12, 0.25, blink), 1.5)

	func _fire_beam() -> void:
		if get_parent() == null:
			return
		VfxSpawner.spawn_laser_beam(get_parent(), PackedVector2Array([origin, _end_pt]), Color("#FF1E42"), 5.5, 0.22)
		AudioManager.play_sfx("laser", 0.06, -1.0)
		if NetworkManager.is_host():
			for pl in get_tree().get_nodes_in_group("players"):
				if is_instance_valid(pl) and pl is Node2D:
					var closest := Geometry2D.get_closest_point_to_segment((pl as Node2D).global_position, origin, _end_pt)
					if closest.distance_to((pl as Node2D).global_position) <= 10.0 and pl.has_method("apply_enemy_damage"):
						pl.call("apply_enemy_damage", damage, false, false)
