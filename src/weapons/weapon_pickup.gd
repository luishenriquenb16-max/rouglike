class_name WeaponPickup
extends Area2D
## Ground weapon interactable showing weapon sprite, rarity halo, element gem,
## and live DPS / attribute / mechanic comparison against the player's equipped weapon.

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
	_ring.elem_color = WeaponData.element_color(wd.element) if wd != null else Color.WHITE
	add_child(_ring)

	_spr = Sprite2D.new()
	if wd != null:
		_spr.texture = SpriteFramesBuilder.get_weapon_frame_texture(wd, 0)
		_spr.scale = Vector2(0.5, 0.5)
	add_child(_spr)

	var lbl := Label.new()
	lbl.text = wd.display_name if wd != null else weapon_id
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(-56, -22)
	lbl.size = Vector2(112, 12)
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
	return get_comparison_prompt(null)

func get_comparison_prompt(equipped: WeaponData) -> Dictionary:
	var wd := ContentDB.get_weapon(weapon_id)
	if wd == null:
		return {"text": "[E] Pegar Arma", "detail": "", "color": Color.WHITE}
	var dps_new := int(round(wd.estimate_dps()))
	var dps_cmp := ""
	if equipped != null and equipped.id != wd.id:
		var diff := dps_new - int(round(equipped.estimate_dps()))
		if diff > 0:
			dps_cmp = " (▲+%d DPS)" % diff
		elif diff < 0:
			dps_cmp = " (▼%d DPS)" % diff
		else:
			dps_cmp = " (=DPS)"

	var tags := wd.mechanic_tags()
	var tag_str := ""
	if tags.size() > 0:
		var top_tags := PackedStringArray()
		for i in mini(3, tags.size()):
			top_tags.append(tags[i])
		tag_str = " · [" + " | ".join(top_tags) + "]"

	var detail := "%s · Dano:%d%s · DPS:%d%s · EN:%d · Crit:%d%%%s" % [
		WeaponData.rarity_name(wd.rarity),
		wd.damage,
		("x%d" % wd.pellets) if wd.pellets > 1 else "",
		dps_new,
		dps_cmp,
		wd.energy_cost,
		int(round(wd.crit_chance * 100.0)),
		tag_str,
	]
	return {
		"text": "[E] Equipar %s  ([G] Descartar Atual)" % wd.display_name,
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
	var elem_color: Color = Color.WHITE
	func _draw() -> void:
		draw_arc(Vector2(0, 4), 10.5, 0.0, TAU, 20, Color(color.r, color.g, color.b, 0.80), 1.6)
		draw_circle(Vector2(0, 4), 8.0, Color(color.r, color.g, color.b, 0.16))
		if elem_color != Color("#CBD5E1"):
			draw_circle(Vector2(0, 14), 2.0, elem_color)
