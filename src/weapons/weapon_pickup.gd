class_name WeaponPickup
extends Area2D
## Ground weapon interactable showing weapon sprite, rarity halo, and full comparison tooltip on proximity.

var pickup_id: int = 0
var weapon_id: String = "aether_pistol"
var _bob_t: float = 0.0
var _spr: Sprite2D
var _ring: Node2D
var _consumed: bool = false

func setup(p_id: int, w_id: String, world_pos: Vector2) -> void:
	pickup_id = p_id
	weapon_id = w_id
	global_position = world_pos
	z_index = 25
	add_to_group("interactables")
	collision_layer = (1 << 6)
	collision_mask = 0

	var shape := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 16.0
	shape.shape = c
	add_child(shape)

	var wd := ContentDB.get_weapon(weapon_id)
	var r_col := WeaponData.rarity_color(wd.rarity) if wd != null else Color.WHITE

	_ring = _HaloRing.new()
	_ring.color = r_col
	add_child(_ring)

	_spr = Sprite2D.new()
	if wd != null:
		var is_tall := wd.category in [WeaponData.Category.MELEE, WeaponData.Category.MAGIC]
		_spr.texture = SpriteFramesBuilder.get_frame_texture(wd.sprite_path, 0, 32, 32 if is_tall else 16)
	add_child(_spr)

	var lbl := Label.new()
	lbl.text = wd.display_name if wd != null else weapon_id
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(-48, -22)
	lbl.size = Vector2(96, 12)
	lbl.add_theme_color_override("font_color", r_col)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08, 1))
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.add_theme_font_size_override("font_size", 7)
	add_child(lbl)

func _process(delta: float) -> void:
	_bob_t += delta * 4.0
	if _spr != null:
		_spr.position.y = sin(_bob_t) * 2.0

func get_prompt_info() -> Dictionary:
	var wd := ContentDB.get_weapon(weapon_id)
	if wd == null:
		return {"text": "[E] Pegar Arma", "detail": "", "color": Color.WHITE}
	var detail := "%s · %s | Dano:%d | En:%d | Crit:%d%%" % [
		WeaponData.rarity_name(wd.rarity),
		WeaponData.category_name(wd.category),
		wd.damage * wd.pellets,
		wd.energy_cost,
		int(round(wd.crit_chance * 100.0)),
	]
	return {
		"text": "[E] Equipar %s" % wd.display_name,
		"detail": detail,
		"color": WeaponData.rarity_color(wd.rarity),
	}

func interact(player: Node) -> bool:
	if _consumed or not NetworkManager.is_host():
		return false
	if not player.has_method("pickup_weapon"):
		return false
	_consumed = true
	var dropped_id: String = player.call("pickup_weapon", weapon_id)
	SaveManager.record_weapon_discovered(weapon_id)
	AudioManager.play_sfx("reload", 0.05, -2.0)
	if dropped_id != "":
		# Replace self cleanly with the dropped weapon!
		_consumed = false
		weapon_id = dropped_id
		for ch in get_children():
			ch.queue_free()
		setup(pickup_id, dropped_id, global_position)
	else:
		queue_free()
	return true

class _HaloRing extends Node2D:
	var color: Color = Color.WHITE
	func _draw() -> void:
		draw_arc(Vector2(0, 4), 10.0, 0.0, TAU, 20, Color(color.r, color.g, color.b, 0.75), 1.5)
		draw_circle(Vector2(0, 4), 8.0, Color(color.r, color.g, color.b, 0.16))
