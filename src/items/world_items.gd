class_name WorldItems
extends RefCounted
## Rebalanced economy pickups, multi-tier treasure chests, strategic shop pedestals, and Universe NPCs.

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
		var names := {"wood": "Baú Comum", "blue": "Baú Raro", "gold": "Baú Épico Dourado", "boss": "Baú Relíquia do Chefe"}
		var dets := {"wood": "Arma Comum/Incomum + Moedas", "blue": "Arma Incomum/Rara+ garantida", "gold": "Arma Rara/Épica+ garantida", "boss": "Arsenal Superior para toda a Equipe!"}
		var cols := {"wood": Color("#ECEFF4"), "blue": Color("#38BDF8"), "gold": Color("#FBBF24"), "boss": Color("#FF3B6B")}
		return {"text": "[E] Abrir %s" % names.get(tier, "Baú"), "detail": dets.get(tier, ""), "color": cols.get(tier, Color.WHITE)}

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
		var max_r := 3
		var weapon_count := 1
		var total_gold := 4
		match tier:
			"wood":
				min_r = 0
				max_r = 2
				total_gold = 3 + int(GameManager.world_idx / 2)
			"blue":
				min_r = 1
				max_r = 4
				total_gold = 6 + GameManager.world_idx
			"gold":
				min_r = 2
				max_r = 5
				total_gold = 10 + GameManager.world_idx * 2
			"boss":
				min_r = 2 if GameManager.world_idx == 1 else 3
				max_r = 5
				weapon_count = NetworkManager.player_count()
				total_gold = 18 + GameManager.world_idx * 4

		var excluded: Array = []
		for pl in get_tree().get_nodes_in_group("players"):
			if is_instance_valid(pl) and pl.get("weapon_ids") != null:
				for wid in pl.get("weapon_ids"):
					excluded.append(String(wid))

		for i in weapon_count:
			var wd := ContentDB.pick_random_weapon(rng, GameManager.world_idx, min_r, excluded, max_r)
			excluded.append(wd.id)
			var wp := WeaponPickup.new()
			var offset := Vector2(lerpf(-22.0, 22.0, float(i) / maxf(1.0, float(weapon_count - 1))) if weapon_count > 1 else 0.0, 22.0)
			wp.setup(randi(), wd.id, global_position + offset)
			parent.add_child(wp)

		# Spawn exact total_gold coins (balanced economy without exponential runaway!)
		var drops := mini(total_gold, 6)
		var base_val := maxi(1, int(total_gold / maxi(1, drops)))
		var rem := total_gold - base_val * drops
		for ci in drops:
			var coin := MagneticPickup.new()
			coin.setup("coin", base_val + (1 if ci < rem else 0), global_position + Vector2(randf_range(-10, 10), randf_range(-8, 8)))
			parent.add_child(coin)

		if tier in ["blue", "gold", "boss"] or rng.randf() < 0.35:
			var pot := MagneticPickup.new()
			pot.setup("potion_hp" if rng.randf() < 0.55 else "potion_energy", 2 if tier != "boss" else 3, global_position + Vector2(18, 10))
			parent.add_child(pot)


class ShopPedestal extends Area2D:
	var item_type: String = "weapon" # weapon, potion_hp, potion_energy, armor_kit, buff
	var item_id: String = ""
	var price: int = 30
	var sold: bool = false
	var _item_spr: Sprite2D
	var _price_lbl: Label

	func setup(world_pos: Vector2, p_type: String, p_id: String, p_price: int) -> void:
		global_position = world_pos
		item_type = p_type
		item_id = p_id
		price = maxi(5, p_price)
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
				_item_spr.texture = SpriteFramesBuilder.get_weapon_frame_texture(wd, 0)
				_item_spr.scale = Vector2(0.5, 0.5)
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
		var title := "Elixir de Vida"
		var detail := "Restaura +3 HP"
		var col := Color("#4ADE80")
		if item_type == "weapon":
			var wd := ContentDB.get_weapon(item_id)
			if wd != null:
				title = wd.display_name
				var tags := wd.mechanic_tags()
				var t_str := (" · " + " / ".join(tags.slice(0, 2))) if tags.size() > 0 else ""
				detail = "%s · DPS:%d · EN:%d%s" % [WeaponData.rarity_name(wd.rarity), int(round(wd.estimate_dps())), wd.energy_cost, t_str]
				col = WeaponData.rarity_color(wd.rarity)
		elif item_type == "potion_energy":
			title = "Frasco de Aether"
			detail = "Restaura +100 Energia"
			col = Color("#38BDF8")
		elif item_type == "buff":
			var bd := ContentDB.get_buff(item_id)
			if bd != null:
				title = "Relíquia: " + bd.display_name
				detail = bd.description
				col = WeaponData.rarity_color(bd.rarity)
		return {"text": "[E] Comprar %s (%dG)" % [title, price], "detail": detail, "color": col}

	func interact(player: Node) -> bool:
		if sold or not NetworkManager.is_host():
			return false
		if GameManager.run_coins < price:
			AudioManager.play_sfx("empty", 0.05)
			EventBus.floating_text.emit(global_position, "MOEDAS INSUFICIENTES (%dG)" % price, Color("#EF4444"))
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
				EventBus.floating_text.emit((player as Node2D).global_position, "RELÍQUIA ADQUIRIDA!", Color("#C084FC"))
		return true


class SpecialNpcProp extends Area2D:
	var npc_kind: String = "fountain" # fountain, statue, forge
	var used: bool = false
	var cost: int = 30
	var _npc_spr: AnimatedSprite2D = null

	func setup(world_pos: Vector2, p_kind: String) -> void:
		global_position = world_pos
		npc_kind = p_kind
		var w_idx := maxi(1, GameManager.world_idx)
		if p_kind == "fountain":
			cost = 0 if w_idx == 1 else (12 + w_idx * 4)
		elif p_kind == "statue":
			cost = 30 + (w_idx - 1) * 8
		else:
			cost = 38 + (w_idx - 1) * 10
		z_index = 25
		add_to_group("interactables")
		collision_layer = (1 << 6)
		collision_mask = 0

		var col := CollisionShape2D.new()
		var sh := CircleShape2D.new()
		sh.radius = 24.0
		col.shape = sh
		add_child(col)

		var spr := Sprite2D.new()
		var path := "res://assets/tilesets/common/%s.png" % ("forge_anvil" if npc_kind == "forge" else npc_kind)
		spr.texture = SpriteFramesBuilder.load_texture(path)
		spr.position = Vector2(-10, 2)
		add_child(spr)

		var npc_id := "npc_medic" if npc_kind == "fountain" else ("npc_mystic" if npc_kind == "statue" else "npc_blacksmith")
		var npc_name := "Celina · Médica" if npc_kind == "fountain" else ("Umbra · Vidente" if npc_kind == "statue" else "Vulkar · Ferreiro")
		_npc_spr = AnimatedSprite2D.new()
		_npc_spr.sprite_frames = SpriteFramesBuilder.build_npc_frames(npc_id)
		_npc_spr.position = Vector2(14, -4)
		_npc_spr.flip_h = true
		add_child(_npc_spr)
		_npc_spr.play(&"idle")
		_npc_spr.animation_finished.connect(func() -> void:
			if is_instance_valid(_npc_spr) and _npc_spr.animation == &"interact":
				_npc_spr.play(&"idle")
		)

		var nlbl := Label.new()
		nlbl.text = npc_name
		nlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nlbl.position = Vector2(-48, -28)
		nlbl.size = Vector2(96, 12)
		nlbl.add_theme_font_size_override("font_size", 6)
		nlbl.add_theme_color_override("font_color", Color("#FDE68A"))
		nlbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08, 1))
		nlbl.add_theme_constant_override("outline_size", 2)
		add_child(nlbl)

		var light := PointLight2D.new()
		light.texture = VfxSpawner.get_radial_light_texture()
		light.color = Color("#22D3EE") if npc_kind == "fountain" else (Color("#C084FC") if npc_kind == "statue" else Color("#F97316"))
		light.energy = 0.85
		light.texture_scale = 1.6
		add_child(light)

	func get_prompt_info() -> Dictionary:
		if used:
			return {"text": "", "detail": "", "color": Color.WHITE}
		var cost_txt := "Grátis" if cost <= 0 else "%dG" % cost
		match npc_kind:
			"fountain":
				return {"text": "[E] Cuidado Médico de Celina (%s)" % cost_txt, "detail": "Restaura Vida, Armadura e Energia da equipe", "color": Color("#22D3EE")}
			"statue":
				return {"text": "[E] Oráculo de Umbra (%s)" % cost_txt, "detail": "Concede uma Bênção aleatória instantânea", "color": Color("#C084FC")}
			_:
				return {"text": "[E] Forja de Vulkar (%s)" % cost_txt, "detail": "Aprimora sua arma atual (+18% dano) + forja arma Rara+!", "color": Color("#F97316")}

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
		if is_instance_valid(_npc_spr) and _npc_spr.sprite_frames.has_animation(&"interact"):
			_npc_spr.play(&"interact")
		modulate = Color(0.82, 0.82, 0.88)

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
				if player.has_method("upgrade_active_weapon"):
					player.call("upgrade_active_weapon")
				var rng := RandomNumberGenerator.new()
				rng.randomize()
				var wd := ContentDB.pick_random_weapon(rng, GameManager.world_idx + 1, 2)
				var wp := WeaponPickup.new()
				wp.setup(randi(), wd.id, global_position + Vector2(0, 22))
				get_parent().add_child(wp)
				AudioManager.play_sfx("chest_open", 0.05, 0.0)
				VfxSpawner.spawn_anim(get_parent(), "explosion", global_position, 0.0, Color("#F97316"), 0.9, true)
				EventBus.floating_text.emit(global_position, "ARMA APRIMORADA + %s!" % wd.display_name, WeaponData.rarity_color(wd.rarity))
		return true
