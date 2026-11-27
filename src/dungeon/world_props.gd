class_name WorldProps
extends RefCounted
## Interactive dungeon props: retractable door gates, destructible crates, explosive barrels,
## cycling floor spikes, animated light torches, and floor transition portal.

class DoorBarrier extends StaticBody2D:
	var is_locked: bool = false
	var _col: CollisionShape2D
	var _sprites: Array[AnimatedSprite2D] = []

	func setup(world_pos: Vector2, is_horizontal: bool, biome_id: String) -> void:
		global_position = world_pos
		z_index = 22
		collision_layer = (1 << 0)
		collision_mask = 0

		_col = CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(48, 12) if is_horizontal else Vector2(12, 48)
		_col.shape = rect
		_col.disabled = true
		add_child(_col)

		var sf := SpriteFramesBuilder.build_single_anim("res://assets/tilesets/%s/door_gate.png" % biome_id, "gate", 16, 16, 14.0, false)
		for i in range(-1, 2):
			var sp := AnimatedSprite2D.new()
			sp.sprite_frames = sf
			sp.animation = &"gate"
			sp.frame = 0
			sp.position = Vector2(i * 16, 0) if is_horizontal else Vector2(0, i * 16)
			add_child(sp)
			_sprites.append(sp)

	func set_locked(locked: bool) -> void:
		is_locked = locked
		_col.set_deferred("disabled", not locked)
		for sp in _sprites:
			if locked:
				sp.play(&"gate")
			else:
				sp.play_backwards(&"gate")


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
					if is_instance_valid(e) and e is Node2D and (e as Node2D).global_position.distance_to(global_position) <= 68.0:
						if e.has_method("apply_hit"):
							e.call("apply_hit", {"damage": 28, "is_crit": false, "knockback": ((e as Node2D).global_position - global_position).normalized() * 180.0, "element": WeaponData.ElementType.FIRE})
				for pl in get_tree().get_nodes_in_group("players"):
					if is_instance_valid(pl) and pl is Node2D and (pl as Node2D).global_position.distance_to(global_position) <= 58.0:
						if pl.has_method("apply_enemy_damage"):
							pl.call("apply_enemy_damage", 2, false, true)
				for prop in get_tree().get_nodes_in_group("destructibles"):
					if prop != self and is_instance_valid(prop) and prop is Node2D and (prop as Node2D).global_position.distance_to(global_position) <= 64.0:
						if prop.has_method("take_prop_damage"):
							prop.call("take_prop_damage", 25, global_position)
		else:
			VfxSpawner.spawn_anim(parent, "smoke", global_position, 0.0, Color("#D6B88D"), 0.85)
			AudioManager.play_sfx("hit_enemy", 0.12, -5.0)
			if NetworkManager.is_host() and randf() < 0.45:
				var pick := WorldItems.MagneticPickup.new()
				pick.setup("energy" if randf() < 0.6 else "coin", 1, global_position)
				parent.add_child(pick)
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
		_timer = fmod(_timer + delta, 3.2)
		if _timer < 1.5:
			_spr.frame = 0
			_extended = false
		elif _timer < 2.0:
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
						b.call("apply_enemy_damage", 2 if GameManager.difficulty == "chaos" else 1, true, false)
						_dmg_tick = 0.6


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
		var label := "Concluir Campanha!" if (GameManager.world_idx == 3 and GameManager.floor_idx == 3) else "Avançar para o Próximo Andar"
		return {"text": "[E] Entrar no Portal", "detail": label, "color": Color("#38BDF8")}

	func interact(_player: Node) -> bool:
		if not enabled or _triggered or not NetworkManager.is_host():
			return false
		_triggered = true
		AudioManager.play_sfx("portal", 0.04, 0.0)
		activated.emit()
		EventBus.portal_activated.emit()
		return true
