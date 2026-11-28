class_name WorldProps
extends RefCounted
## Interactive dungeon props: mathematically centered N/S/E/W retractable portcullis gates,
## destructible crates, explosive barrels, cycling floor spikes, wall torches, Challenge Totems & Portals.

class DoorBarrier extends StaticBody2D:
	var is_locked: bool = false
	var is_horizontal: bool = true
	var door_dir: Vector2i = Vector2i(0, -1)
	var _col: CollisionShape2D
	var _sprites: Array[AnimatedSprite2D] = []

	func setup(world_pos: Vector2, p_horizontal: bool, biome_id: String, p_dir: Vector2i = Vector2i.ZERO) -> void:
		global_position = world_pos
		is_horizontal = p_horizontal
		door_dir = p_dir
		z_index = 22
		collision_layer = (1 << 0)
		collision_mask = 0

		_col = CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		# Exact 3-tile (48px) span across corridor opening, 16px wall thickness!
		rect.size = Vector2(48, 16) if is_horizontal else Vector2(16, 48)
		_col.shape = rect
		_col.disabled = true
		add_child(_col)

		var v_path := "res://assets/tilesets/%s/door_gate_v.png" % biome_id
		var h_path := "res://assets/tilesets/%s/door_gate.png" % biome_id
		var use_v_tex := (not is_horizontal) and (ResourceLoader.exists(v_path) or FileAccess.file_exists(ProjectSettings.globalize_path(v_path)))
		var sf := SpriteFramesBuilder.build_single_anim(v_path if use_v_tex else h_path, "gate", 16, 16, 14.0, false)

		for i in range(-1, 2):
			var sp := AnimatedSprite2D.new()
			sp.sprite_frames = sf
			sp.animation = &"gate"
			sp.frame = 0
			if is_horizontal:
				sp.position = Vector2(i * 16, 0)
			else:
				sp.position = Vector2(0, i * 16)
				if not use_v_tex:
					sp.rotation = PI * 0.5
			add_child(sp)
			_sprites.append(sp)

		# Subtle stone jamb trim on doorway edges so gate connects flush with adjacent walls
		var jamb := _GateJambDecor.new()
		jamb.is_horizontal = is_horizontal
		add_child(jamb)

	func set_locked(locked: bool) -> void:
		is_locked = locked
		_col.set_deferred("disabled", not locked)
		for sp in _sprites:
			if locked:
				sp.play(&"gate")
			else:
				sp.play_backwards(&"gate")


class _GateJambDecor extends Node2D:
	var is_horizontal: bool = true
	func _draw() -> void:
		var c_dk := Color(0.08, 0.06, 0.14, 0.85)
		var c_lt := Color(0.55, 0.62, 0.78, 0.65)
		if is_horizontal:
			draw_rect(Rect2(-24, -8, 2, 16), c_dk, true)
			draw_rect(Rect2(-23, -7, 1, 14), c_lt, true)
			draw_rect(Rect2(22, -8, 2, 16), c_dk, true)
			draw_rect(Rect2(22, -7, 1, 14), c_lt, true)
		else:
			draw_rect(Rect2(-8, -24, 16, 2), c_dk, true)
			draw_rect(Rect2(-7, -23, 14, 1), c_lt, true)
			draw_rect(Rect2(-8, 22, 16, 2), c_dk, true)
			draw_rect(Rect2(-7, 22, 14, 1), c_lt, true)


class DestructibleProp extends StaticBody2D:
	var is_explosive: bool = false
	var hp: int = 16
	var _broken: bool = false

	func setup(world_pos: Vector2, biome_id: String, explosive: bool) -> void:
		global_position = world_pos
		is_explosive = explosive
		hp = 10 if explosive else 18
		z_index = 26
		add_to_group("destructibles")
		collision_layer = (1 << 1)
		collision_mask = 0

		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(14, 14)
		col.shape = sh
		add_child(col)

		var spr := Sprite2D.new()
		var p := "res://assets/tilesets/%s/%s.png" % [biome_id, "barrel_explosive" if explosive else "crate"]
		spr.texture = SpriteFramesBuilder.load_texture(p)
		add_child(spr)

	func take_prop_damage(amount: int, _from_pos: Vector2) -> void:
		if _broken:
			return
		hp -= amount
		modulate = Color(1.6, 1.4, 1.4)
		var tw := create_tween()
		tw.tween_property(self, "modulate", Color.WHITE, 0.1)
		if hp <= 0:
			_break_prop()

	func _break_prop() -> void:
		_broken = true
		var parent := get_parent()
		if is_explosive:
			VfxSpawner.spawn_anim(parent, "explosion", global_position, 0.0, Color.WHITE, 1.5, true)
			AudioManager.play_sfx("explosion", 0.08, -1.0)
			EventBus.camera_shake_requested.emit(4.5, 0.2)
			if NetworkManager.is_host():
				for e in get_tree().get_nodes_in_group("enemies"):
					if is_instance_valid(e) and e is Node2D:
						var hit_ok := bool(e.call("intersects_circle", global_position, 68.0)) if e.has_method("intersects_circle") else ((e as Node2D).global_position.distance_to(global_position) <= 68.0)
						if hit_ok and e.has_method("apply_hit"):
							e.call("apply_hit", {"damage": 28, "is_crit": false, "knockback": ((e as Node2D).global_position - global_position).normalized() * 180.0, "element": WeaponData.ElementType.FIRE})
				for pl in get_tree().get_nodes_in_group("players"):
					if is_instance_valid(pl) and pl is Node2D and (pl as Node2D).global_position.distance_to(global_position) <= 56.0:
						if pl.has_method("apply_enemy_damage"):
							pl.call("apply_enemy_damage", 2, false, true)
				for prop in get_tree().get_nodes_in_group("destructibles"):
					if prop != self and is_instance_valid(prop) and prop is Node2D and (prop as Node2D).global_position.distance_to(global_position) <= 64.0:
						if prop.has_method("take_prop_damage"):
							prop.call("take_prop_damage", 25, global_position)
		else:
			VfxSpawner.spawn_anim(parent, "smoke", global_position, 0.0, Color("#D6B88D"), 0.85)
			AudioManager.play_sfx("hit_enemy", 0.12, -5.0)
			# Balanced crate sustain: mostly energy orbs, rare 1G coin
			if NetworkManager.is_host():
				var r := randf()
				if r < 0.30:
					var pick := WorldItems.MagneticPickup.new()
					pick.setup("energy", 1, global_position)
					parent.add_child(pick)
				elif r < 0.40:
					var cpick := WorldItems.MagneticPickup.new()
					cpick.setup("coin", 1, global_position)
					parent.add_child(cpick)
		queue_free()


class FloorSpikesTrap extends Area2D:
	var _spr: AnimatedSprite2D
	var _timer: float = 0.0
	var _extended: bool = false
	var _dmg_tick: float = 0.0

	func setup(world_pos: Vector2, biome_id: String, phase_offset: float = 0.0) -> void:
		global_position = world_pos
		_timer = phase_offset
		z_index = 12
		collision_layer = (1 << 7)
		collision_mask = (1 << 2)

		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(12, 12)
		col.shape = sh
		add_child(col)

		_spr = AnimatedSprite2D.new()
		_spr.sprite_frames = SpriteFramesBuilder.build_single_anim("res://assets/tilesets/%s/spikes.png" % biome_id, "spikes", 16, 16, 6.0, false)
		_spr.animation = &"spikes"
		_spr.frame = 0
		add_child(_spr)

	func _physics_process(delta: float) -> void:
		_timer = fmod(_timer + delta, 3.0)
		if _timer < 1.35:
			_spr.frame = 0
			_extended = false
		elif _timer < 1.85:
			_spr.frame = 1
			_extended = false
		else:
			_spr.frame = 2
			_extended = true

		if _extended and NetworkManager.is_host():
			_dmg_tick -= delta
			if _dmg_tick <= 0.0:
				for b in get_overlapping_bodies():
					if b.is_in_group("players") and b.has_method("apply_enemy_damage"):
						b.call("apply_enemy_damage", 2 if GameManager.difficulty in ["chaos", "nightmare"] else 1, true, false)
						_dmg_tick = 0.55


class TorchLight extends Node2D:
	var _light: PointLight2D
	var _t: float = 0.0

	func setup(world_pos: Vector2, biome_id: String, glow_color: Color) -> void:
		global_position = world_pos
		z_index = 24
		var spr := AnimatedSprite2D.new()
		spr.sprite_frames = SpriteFramesBuilder.build_single_anim("res://assets/tilesets/%s/torch.png" % biome_id, "burn", 16, 16, 10.0, true)
		add_child(spr)
		spr.play(&"burn")

		_light = PointLight2D.new()
		_light.texture = VfxSpawner.get_radial_light_texture()
		_light.color = glow_color
		_light.energy = 0.72
		_light.texture_scale = 1.65
		add_child(_light)
		_t = randf() * TAU

	func _process(delta: float) -> void:
		_t += delta * 6.5
		if _light != null:
			_light.energy = 0.68 + sin(_t) * 0.08


class ChallengeTotemProp extends Area2D:
	## Optional Challenge Room Obelisk: player activates to fight 2 elite waves for a Gold Chest + bonus coins!
	signal challenge_started(room_id: int)
	var room_id: int = 0
	var used: bool = false
	var _t: float = 0.0

	func setup(world_pos: Vector2, p_room_id: int) -> void:
		global_position = world_pos
		room_id = p_room_id
		z_index = 25
		add_to_group("interactables")
		collision_layer = (1 << 6)
		collision_mask = 0

		var col := CollisionShape2D.new()
		var sh := CircleShape2D.new()
		sh.radius = 22.0
		col.shape = sh
		add_child(col)

		var spr := Sprite2D.new()
		spr.texture = SpriteFramesBuilder.load_texture("res://assets/tilesets/common/statue.png")
		spr.modulate = Color(1.0, 0.45, 0.55)
		add_child(spr)

		var light := PointLight2D.new()
		light.texture = VfxSpawner.get_radial_light_texture()
		light.color = Color("#FF2A4B")
		light.energy = 0.95
		light.texture_scale = 1.6
		add_child(light)

	func _process(delta: float) -> void:
		_t += delta * 4.0
		queue_redraw()

	func _draw() -> void:
		if not used:
			var a := 0.35 + 0.25 * absf(sin(_t))
			draw_arc(Vector2(0, 4), 16.0, 0.0, TAU, 24, Color(1.0, 0.18, 0.32, a), 1.5)

	func get_prompt_info() -> Dictionary:
		if used:
			return {"text": "", "detail": "", "color": Color.WHITE}
		return {
			"text": "[E] Ativar Totem de Desafio",
			"detail": "2 Ondas de Elite -> Baú Dourado + Moedas Bônus!",
			"color": Color("#FF3B6B"),
		}

	func interact(_player: Node) -> bool:
		if used or not NetworkManager.is_host():
			return false
		used = true
		modulate = Color(0.65, 0.55, 0.60)
		AudioManager.play_sfx("boss_roar", 0.05, -2.0)
		challenge_started.emit(room_id)
		return true


class PortalEntity extends Area2D:
	signal activated()
	var enabled: bool = true
	var _triggered: bool = false

	func setup(world_pos: Vector2, start_enabled: bool = true) -> void:
		global_position = world_pos
		enabled = start_enabled
		visible = start_enabled
		z_index = 24
		add_to_group("interactables")
		collision_layer = (1 << 6)
		collision_mask = 0

		var col := CollisionShape2D.new()
		var sh := CircleShape2D.new()
		sh.radius = 22.0
		col.shape = sh
		add_child(col)

		var spr := AnimatedSprite2D.new()
		spr.sprite_frames = SpriteFramesBuilder.build_single_anim("res://assets/effects/portal_loop.png", "loop", 48, 48, 10.0, true)
		add_child(spr)
		spr.play(&"loop")

		var light := PointLight2D.new()
		light.texture = VfxSpawner.get_radial_light_texture()
		light.color = Color("#38BDF8")
		light.energy = 1.15
		light.texture_scale = 2.0
		add_child(light)

	func unlock() -> void:
		enabled = true
		visible = true
		AudioManager.play_sfx("portal", 0.05, -2.0)

	func get_prompt_info() -> Dictionary:
		if not enabled:
			return {"text": "", "detail": "", "color": Color.WHITE}
		var label := "Concluir Campanha (5-3)!" if GameManager.is_final_campaign_stage() else "Avançar para o Próximo Andar"
		return {"text": "[E] Entrar no Portal", "detail": label, "color": Color("#38BDF8")}

	func interact(_player: Node) -> bool:
		if not enabled or _triggered or not NetworkManager.is_host():
			return false
		_triggered = true
		AudioManager.play_sfx("portal", 0.04, 0.0)
		activated.emit()
		EventBus.portal_activated.emit()
		return true
