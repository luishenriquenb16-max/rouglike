class_name VfxSpawner
extends RefCounted
## Spawns animated pixel-art VFX spritesheets, laser beams, chain lightning, ground warnings, and lights.

static var _radial_light_tex: Texture2D = null

static func get_radial_light_texture() -> Texture2D:
	if _radial_light_tex != null:
		return _radial_light_tex
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	_radial_light_tex = tex
	return tex

static func spawn_anim(parent: Node, fx_name: String, world_pos: Vector2, rot: float = 0.0, tint: Color = Color.WHITE, scale_mult: float = 1.0, add_light: bool = false) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var meta := _fx_meta(fx_name)
	var sf := SpriteFramesBuilder.build_single_anim(meta["path"], "play", meta["w"], meta["h"], meta["fps"], false)
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = sf
	spr.global_position = world_pos
	spr.rotation = rot
	spr.modulate = tint
	spr.scale = Vector2(scale_mult, scale_mult)
	spr.z_index = 60
	parent.add_child(spr)
	spr.play(&"play")
	spr.animation_finished.connect(spr.queue_free)

	if add_light:
		var light := PointLight2D.new()
		light.texture = get_radial_light_texture()
		light.color = tint if tint != Color.WHITE else Color(1.0, 0.72, 0.32)
		light.energy = 1.15
		light.texture_scale = 1.6 * scale_mult
		spr.add_child(light)

static func spawn_laser_beam(parent: Node, points: PackedVector2Array, color: Color, width: float = 4.0, duration: float = 0.16) -> void:
	if parent == null or points.size() < 2:
		return
	var holder := Node2D.new()
	holder.z_index = 65
	parent.add_child(holder)

	var outer := Line2D.new()
	outer.points = points
	outer.width = width * 1.9
	outer.default_color = Color(color.r, color.g, color.b, 0.65)
	outer.begin_cap_mode = Line2D.LINE_CAP_ROUND
	outer.end_cap_mode = Line2D.LINE_CAP_ROUND
	holder.add_child(outer)

	var inner := Line2D.new()
	inner.points = points
	inner.width = maxf(1.5, width * 0.75)
	inner.default_color = Color(1, 1, 1, 0.95)
	inner.begin_cap_mode = Line2D.LINE_CAP_ROUND
	inner.end_cap_mode = Line2D.LINE_CAP_ROUND
	holder.add_child(inner)

	var tw := holder.create_tween()
	tw.tween_property(holder, "modulate:a", 0.0, duration)
	tw.tween_callback(holder.queue_free)

static func spawn_ground_warning(parent: Node, world_pos: Vector2, radius: float, duration: float, color: Color = Color(1.0, 0.22, 0.32, 0.85)) -> Node2D:
	var ring := _TelegraphRing.new()
	ring.global_position = world_pos
	ring.radius = radius
	ring.duration = duration
	ring.ring_color = color
	ring.z_index = 15
	parent.add_child(ring)
	return ring

static func spawn_damage_number(parent: Node, world_pos: Vector2, amount: int, is_crit: bool = false, color: Color = Color.WHITE) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var dn := DamageNumber.new()
	dn.global_position = world_pos + Vector2(randf_range(-5.0, 5.0), -10.0)
	dn.setup(str(amount), color, is_crit)
	parent.add_child(dn)

static func spawn_floating_text(parent: Node, world_pos: Vector2, text: String, color: Color = Color.WHITE) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var dn := DamageNumber.new()
	dn.global_position = world_pos + Vector2(0.0, -14.0)
	dn.setup(text, color, false)
	parent.add_child(dn)

static func _fx_meta(fx_name: String) -> Dictionary:
	match fx_name:
		"explosion": return {"path": "res://assets/effects/explosion.png", "w": 64, "h": 64, "fps": 16.0}
		"melee_slash": return {"path": "res://assets/effects/melee_slash.png", "w": 48, "h": 48, "fps": 22.0}
		"ice_nova": return {"path": "res://assets/effects/ice_nova.png", "w": 64, "h": 64, "fps": 14.0}
		"heal_pulse": return {"path": "res://assets/effects/heal_pulse.png", "w": 64, "h": 64, "fps": 12.0}
		"shield_dome": return {"path": "res://assets/effects/shield_dome.png", "w": 64, "h": 64, "fps": 10.0}
		"muzzle_flash": return {"path": "res://assets/effects/muzzle_flash.png", "w": 16, "h": 16, "fps": 26.0}
		"spawn_alert": return {"path": "res://assets/effects/spawn_alert.png", "w": 32, "h": 64, "fps": 10.0}
		"smoke": return {"path": "res://assets/effects/smoke.png", "w": 32, "h": 32, "fps": 14.0}
		"fire_pool": return {"path": "res://assets/effects/fire_pool.png", "w": 32, "h": 32, "fps": 12.0}
		"lightning_arc": return {"path": "res://assets/effects/lightning_arc.png", "w": 32, "h": 32, "fps": 18.0}
		"magic_cast": return {"path": "res://assets/effects/magic_cast.png", "w": 32, "h": 32, "fps": 16.0}
		"teleport_fx": return {"path": "res://assets/effects/teleport_fx.png", "w": 32, "h": 32, "fps": 16.0}
		_: return {"path": "res://assets/effects/death_poof.png", "w": 32, "h": 32, "fps": 14.0}

class _TelegraphRing extends Node2D:
	var radius: float = 28.0
	var duration: float = 0.7
	var ring_color: Color = Color(1.0, 0.22, 0.32, 0.85)
	var _elapsed: float = 0.0

	func _process(delta: float) -> void:
		_elapsed += delta
		queue_redraw()
		if _elapsed >= duration:
			queue_free()

	func _draw() -> void:
		var t := clampf(_elapsed / maxf(0.05, duration), 0.0, 1.0)
		draw_circle(Vector2.ZERO, radius * t, Color(ring_color.r, ring_color.g, ring_color.b, 0.28))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, ring_color, 1.5)
