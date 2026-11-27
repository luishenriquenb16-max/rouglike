class_name WorldItems
extends RefCounted
## Loot pickups (magnetic coins, energy orbs, crystals, potions), chests, shop pedestals, and special NPCs.

class MagneticPickup extends Area2D:
	var kind: String = "coin" # coin, energy, crystal, potion_hp, potion_energy
	var value: int = 1
	var _age: float = 0.0
	var _vel: Vector2 = Vector2.ZERO
	var _collected: bool = false

	func setup(p_kind: String, p_val: int, world_pos: Vector2) -> void:
		kind = p_kind
		value = p_val
		global_position = world_pos
		z_index = 23
		_vel = Vector2.from_angle(randf() * TAU) * randf_range(35.0, 72.0)

		var col := CollisionShape2D.new()
		var sh := CircleShape2D.new()
		sh.radius = 8.0
		col.shape = sh
		add_child(col)

		if kind in ["coin", "energy", "crystal"]:
			var spr := AnimatedSprite2D.new()
			var path := "res://assets/tilesets/common/%s.png" % ("energy_orb" if kind == "energy" else kind)
			var sz := 16 if kind == "crystal" else 12
			spr.sprite_frames = SpriteFramesBuilder.build_single_anim(path, "spin", sz, sz, 10.0, true)
			add_child(spr)
			spr.play(&"spin")
		else:
			var spr := Sprite2D.new()
			spr.texture = SpriteFramesBuilder.load_texture("res://assets/tilesets/common/%s.png" % kind)
			add_child(spr)

	func _physics_process(delta: float) -> void:
		if _collected:
			return
		_age += delta
		if _vel.length() > 4.0:
			global_position += _vel * delta
			_vel = _vel.lerp(Vector2.ZERO, clampf(delta * 7.0, 0.0, 1.0))

		if _age < 0.25 or not NetworkManager.is_host():
			return

		var nearest: Node2D = null
		var best_d := 58.0 if kind in ["coin", "energy", "crystal"] else 24.0
		for pl in get_tree().get_nodes_in_group("players"):
			if not is_instance_valid(pl) or not (pl is Node2D):
				continue
			var hc: HealthComponent = pl.get("health")
			if hc != null and (hc.is_downed or hc.is_dead):
				continue
			var d := (pl as Node2D).global_position.distance_to(global_position)
			if d < best_d:
				best_d = d
				nearest = pl as Node2D

		if nearest != null:
			global_position += (nearest.global_position - global_position).normalized() * 195.0 * delta
			if global_position.distance_to(nearest.global_position) <= 12.0:
				_collect(nearest)

	func _collect(player: Node2D) -> void:
		_collected = true
		var hc: HealthComponent = player.get("health")
		var st: StatModifierComponent = player.get("stats")
		match kind:
			"coin":
				GameManager.run_coins += value
				EventBus.coins_changed.emit(GameManager.run_coins)
				EventBus.floating_text.emit(global_position, "+%dG" % value, Color("#FBBF24"))
				AudioManager.play_sfx("coin", 0.08, -4.0)
			"energy":
				var gain := int(round(float(value * 8) * (st.orb_energy_mult if st != null else 1.0)))
				if hc != null:
					hc.restore_energy(gain)
				EventBus.floating_text.emit(global_position, "+%d" % gain, Color("#38BDF8"))
				AudioManager.play_sfx("energy_orb", 0.08, -5.0)
			"crystal":
				GameManager.run_crystals_earned += value
				EventBus.floating_text.emit(global_position, "+%d Aether" % value, Color("#C084FC"))
				AudioManager.play_sfx("chest_open", 0.06, -3.0)
			"potion_hp":
				if hc != null:
					var h := hc.heal(maxi(2, value))
					EventBus.floating_text.emit(global_position, "+%d HP" % h, Color("#4ADE80"))
					AudioManager.play_sfx("heal", 0.05, -2.0)
			"potion_energy":
				if hc != null:
					var e := hc.restore_energy(maxi(60, value))
					EventBus.floating_text.emit(global_position, "+%d EN" % e, Color("#38BDF8"))
					AudioManager.play_sfx("energy_orb", 0.05, -2.0)
		queue_free()


class ChestEntity extends Area2D:
	var tier: String = "wood" # wood, blue, gold, boss
	var opened: bool = false
	var _spr: AnimatedSprite2D
	var _rng_seed: int = 1

	func setup(world_pos: Vector2, p_tier: String, p_seed: int) -> void:
		global_position = world_pos
		tier = p_tier
		_rng_seed = p_seed
		z_index = 24
		add_to_group("interactables")
		collision_layer = (1 << 6)
		collision_mask = 0

		var col := CollisionShape2D.new()
		var sh := CircleShape2D.new()
		sh.radius = 18.0
		col.shape = sh
		add_child(col)

		_spr = AnimatedSprite2D.new()
		_spr.sprite_frames = SpriteFramesBuilder.build_single_anim("res://assets/tilesets/common/chest_%s.png" % tier, "open", 24, 24, 10.0, false)
		_spr.animation = &"open"
		_spr.frame = 0
		add_child(_spr)

	func get_prompt_info() -> Dictionary:
		if opened:
			return {"text": "", "detail": "", "color": Color.WHITE}
		var names := {"wood": "Baú de Madeira", "blue": "Baú Arcano", "gold": "Baú Dourado", "boss": "Baú do Chefe"}
		var cols := {"wood": Color("#ECEFF4"), "blue": Color("#38BDF8"), "gold": Color("#FBBF24"), "boss": Color("#C084FC")}
		return {"text": "[E] Abrir %s" % names.get(tier, "Baú"), "detail": "Recompensa garantida", "color": cols.get(tier, Color.WHITE)}

	func interact(_player: Node) -> bool:
		if opened or not NetworkManager.is_host():
			return false
		opened = true
		_spr.play(&"open")
		AudioManager.play_sfx("chest_open", 0.05, 0.0)
		VfxSpawner.spawn_anim(get_parent(), "magic_cast", global_position, 0.0, Color("#FBBF24"), 1.2, true)
		_spawn_loot()
		return true

	func _spawn_loot() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = _rng_seed
		var parent := get_parent()
		var min_r := 0
		var weapon_count := 1
		var coin_count := 4
		match tier:
			"blue":
				min_r = 1
				coin_count = 6
			"gold":
				min_r = 2
				coin_count = 8
			"boss":
				min_r = 2
				weapon_count = NetworkManager.player_count() # 1 weapon per player in co-op!
				coin_count = 12

		for i in weapon_count:
			var wd := ContentDB.pick_random_weapon(rng, GameManager.world_idx, min_r)
			var wp := WeaponPickup.new()
			var offset := Vector2(lerpf(-20.0, 20.0, float(i) / maxf(1.0, float(weapon_count - 1))) if weapon_count > 1 else 0.0, 22.0)
			wp.setup(randi(), wd.id, global_position + offset)
			parent.add_child(wp)

		for _c in coin_count:
			var coin := MagneticPickup.new()
			coin.setup("coin", 2 + GameManager.world_idx, global_position + Vector2(randf_range(-10, 10), randf_range(-8, 8)))
			parent.add_child(coin)

		if tier in ["blue", "gold", "boss"] or rng.randf() < 0.5:
			var pot := MagneticPickup.new()
			pot.setup("potion_hp" if rng.randf() < 0.6 else "potion_energy", 3 if tier != "boss" else 4, global_position + Vector2(18, 10))
			parent.add_child(pot)


class ShopPedestal extends Area2D:
	var item_type: String = "weapon" # weapon, potion_hp, potion_energy, buff
	var item_id: String = ""
	var price: int = 30
	var sold: bool = false
	var _item_spr: Sprite2D
	var _price_lbl: Label

	func setup(world_pos: Vector2, p_type: String, p_id: String, p_price: int) -> void:
		global_position = world_pos
		item_type = p_type
		item_id = p_id
		price = p_price
		z_index = 24
		add_to_group("interactables")
		collision_layer = (1 << 6)
		collision_mask = 0

		var col := CollisionShape2D.new()
		var sh := CircleShape2D.new()
		sh.radius = 16.0
		col.shape = sh
		add_child(col)

		var base := Sprite2D.new()
		base.texture = SpriteFramesBuilder.load_texture("res://assets/tilesets/common/shop_pedestal.png")
		base.position = Vector2(0, 6)
		add_child(base)

		_item_spr = Sprite2D.new()
		_item_spr.position = Vector2(0, -4)
		if item_type == "weapon":
			var wd := ContentDB.get_weapon(item_id)
			if wd != null:
				var is_tall := wd.category in [WeaponData.Category.MELEE, WeaponData.Category.MAGIC]
				_item_spr.texture = SpriteFramesBuilder.get_frame_texture(wd.sprite_path, 0, 32, 32 if is_tall else 16)
		elif item_type == "potion_hp":
			_item_spr.texture = SpriteFramesBuilder.load_texture("res://assets/tilesets/common/potion_hp.png")
		elif item_type == "potion_energy":
			_item_spr.texture = SpriteFramesBuilder.load_texture("res://assets/tilesets/common/potion_energy.png")
		elif item_type == "buff":
			var bd := ContentDB.get_buff(item_id)
			if bd != null:
				_item_spr.texture = SpriteFramesBuilder.load_texture(bd.icon_path)
				_item_spr.scale = Vector2(0.75, 0.75)
		add_child(_item_spr)

		_price_lbl = Label.new()
		_price_lbl.text = "%dG" % price
		_price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_price_lbl.position = Vector2(-24, 12)
		_price_lbl.size = Vector2(48, 12)
		_price_lbl.add_theme_font_size_override("font_size", 7)
		_price_lbl.add_theme_color_override("font_color", Color("#FBBF24"))
		_price_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08, 1))
		_price_lbl.add_theme_constant_override("outline_size", 2)
		add_child(_price_lbl)

	func get_prompt_info() -> Dictionary:
		if sold:
			return {"text": "", "detail": "", "color": Color.WHITE}
		var title := "Poção de Vida"
		var detail := "Restaura +3 HP"
		var col := Color("#FBBF24")
		if item_type == "weapon":
			var wd := ContentDB.get_weapon(item_id)
			if wd != null:
				title = wd.display_name
				detail = "%s | Dano:%d | En:%d" % [WeaponData.rarity_name(wd.rarity), wd.damage * wd.pellets, wd.energy_cost]
				col = WeaponData.rarity_color(wd.rarity)
		elif item_type == "potion_energy":
			title = "Poção de Energia"
			detail = "Restaura +100 Energia"
			col = Color("#38BDF8")
		elif item_type == "buff":
			var bd := ContentDB.get_buff(item_id)
			if bd != null:
				title = "Buff: " + bd.display_name
				detail = bd.description
				col = WeaponData.rarity_color(bd.rarity)
		return {"text": "[E] Comprar %s (%dG)" % [title, price], "detail": detail, "color": col}

	func interact(player: Node) -> bool:
		if sold or not NetworkManager.is_host():
			return false
		if GameManager.run_coins < price:
			AudioManager.play_sfx("empty", 0.05)
			EventBus.floating_text.emit(global_position, "MOEDAS INSUFICIENTES!", Color("#EF4444"))
			return false

		GameManager.run_coins -= price
		EventBus.coins_changed.emit(GameManager.run_coins)
		sold = true
		_item_spr.visible = false
		_price_lbl.text = "VENDIDO"
		_price_lbl.add_theme_color_override("font_color", Color("#64748B"))
		AudioManager.play_sfx("coin", 0.04, 0.0)

		var hc: HealthComponent = player.get("health")
		match item_type:
			"weapon":
				var dropped: String = player.call("pickup_weapon", item_id)
				SaveManager.record_weapon_discovered(item_id)
				if dropped != "":
					var wp := WeaponPickup.new()
					wp.setup(randi(), dropped, global_position + Vector2(0, 22))
					get_parent().add_child(wp)
			"potion_hp":
				if hc != null:
					hc.heal(3)
				EventBus.floating_text.emit((player as Node2D).global_position, "+3 HP", Color("#4ADE80"))
			"potion_energy":
				if hc != null:
					hc.restore_energy(100)
				EventBus.floating_text.emit((player as Node2D).global_position, "+100 EN", Color("#38BDF8"))
			"buff":
				player.call("apply_buff", item_id)
				EventBus.floating_text.emit((player as Node2D).global_position, "BUFF ADQUIRIDO!", Color("#C084FC"))
		return true


class SpecialNpcProp extends Area2D:
	## Special / NPC / Event room interactable: Forge (reroll higher rarity weapon), Statue (blessing buff), Fountain (full heal).
	var npc_kind: String = "fountain" # fountain, statue, forge
	var used: bool = false
	var cost: int = 25

	func setup(world_pos: Vector2, p_kind: String) -> void:
		global_position = world_pos
		npc_kind = p_kind
		cost = 0 if p_kind == "fountain" else (25 if p_kind == "statue" else 35)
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
		var path := "res://assets/tilesets/common/%s.png" % ("forge_anvil" if npc_kind == "forge" else npc_kind)
		spr.texture = SpriteFramesBuilder.load_texture(path)
		add_child(spr)

		var light := PointLight2D.new()
		light.texture = VfxSpawner.get_radial_light_texture()
		light.color = Color("#22D3EE") if npc_kind != "forge" else Color("#F97316")
		light.energy = 0.85
		light.texture_scale = 1.6
		add_child(light)

	func get_prompt_info() -> Dictionary:
		if used:
			return {"text": "", "detail": "", "color": Color.WHITE}
		match npc_kind:
			"fountain":
				return {"text": "[E] Beber da Fonte de Aether", "detail": "Restaura toda Vida, Armadura e Energia da equipe", "color": Color("#22D3EE")}
			"statue":
				return {"text": "[E] Orar na Estátua (%dG)" % cost, "detail": "Concede um Buff aleatório instantâneo", "color": Color("#C084FC")}
			_:
				return {"text": "[E] Forja Arcana (%dG)" % cost, "detail": "Forja uma arma Rara ou superior garantida!", "color": Color("#F97316")}

	func interact(player: Node) -> bool:
		if used or not NetworkManager.is_host():
			return false
		if cost > 0 and GameManager.run_coins < cost:
			AudioManager.play_sfx("empty", 0.05)
			EventBus.floating_text.emit(global_position, "PRECISA DE %dG" % cost, Color("#EF4444"))
			return false
		if cost > 0:
			GameManager.run_coins -= cost
			EventBus.coins_changed.emit(GameManager.run_coins)
		used = true
		modulate = Color(0.55, 0.55, 0.6)

		match npc_kind:
			"fountain":
				for pl in get_tree().get_nodes_in_group("players"):
					var hc: HealthComponent = pl.get("health")
					if hc != null:
						if hc.is_downed:
							hc.revive(1.0, true)
						else:
							hc.heal(hc.max_hp)
							hc.add_armor(hc.max_armor)
							hc.restore_energy(hc.max_energy)
				AudioManager.play_sfx("heal", 0.04, 0.0)
				VfxSpawner.spawn_anim(get_parent(), "heal_pulse", global_position, 0.0, Color("#22D3EE"), 2.0, true)
				EventBus.floating_text.emit(global_position, "EQUIPE RESTAURADA!", Color("#22D3EE"))
			"statue":
				var rng := RandomNumberGenerator.new()
				rng.randomize()
				var st: StatModifierComponent = player.get("stats")
				var picks := ContentDB.pick_buff_choices(rng, st.owned_buff_ids if st != null else [], 1)
				if picks.size() > 0:
					player.call("apply_buff", picks[0].id)
					EventBus.floating_text.emit(global_position, "BÊNÇÃO: %s" % picks[0].display_name, Color("#C084FC"))
				AudioManager.play_sfx("chest_open", 0.05, 0.0)
			"forge":
				var rng := RandomNumberGenerator.new()
				rng.randomize()
				var wd := ContentDB.pick_random_weapon(rng, GameManager.world_idx + 1, 2)
				var wp := WeaponPickup.new()
				wp.setup(randi(), wd.id, global_position + Vector2(0, 22))
				get_parent().add_child(wp)
				AudioManager.play_sfx("chest_open", 0.05, 0.0)
				VfxSpawner.spawn_anim(get_parent(), "explosion", global_position, 0.0, Color("#F97316"), 0.9, true)
				EventBus.floating_text.emit(global_position, "FORJADO: %s!" % wd.display_name, WeaponData.rarity_color(wd.rarity))
		return true
