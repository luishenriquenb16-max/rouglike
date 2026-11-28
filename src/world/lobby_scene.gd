class_name LobbySceneController
extends Node2D
## Playable Top-Down Sanctuary Hub:
## - Autotiled 2.5D gothic hall with royal sanctuary carpet & ambient-occlusion lighting
## - Living animated Universe NPCs (Commander Thorne, Archivist Lyss, Emissary Zafir)
## - Live Training Dummy, Hero Showcase & Skill Medallion Selector, Permanent Upgrades & LAN Portal!

const TILE := 16

var player: PlayerController
var camera: CameraController
var world_fx: Node2D
var _ui_layer: CanvasLayer
var _ui_root: Control
var _crystals_lbl: Label
var _hero_lbl: Label
var _prompt_panel: PanelContainer
var _prompt_lbl: Label
var _crosshair: TextureRect
var _active_modal: Control = null

func _ready() -> void:
	AudioManager.play_music("lobby")
	_build_lobby_room()
	_spawn_lobby_player()
	_build_lobby_ui()
	EventBus.damage_dealt.connect(func(pos: Vector2, amt: int, crit: bool, col: Color) -> void:
		VfxSpawner.spawn_damage_number(world_fx, pos, amt, crit, col)
	)
	EventBus.floating_text.connect(func(pos: Vector2, txt: String, col: Color) -> void:
		VfxSpawner.spawn_floating_text(world_fx, pos, txt, col)
	)
	EventBus.crystals_changed.connect(func(c: int) -> void:
		if is_instance_valid(_crystals_lbl):
			_crystals_lbl.text = "%d" % c
	)
	EventBus.interact_prompt_changed.connect(func(vis: bool, txt: String, det: String, col: Color) -> void:
		if is_instance_valid(_prompt_panel):
			_prompt_panel.visible = vis and txt != ""
			_prompt_lbl.text = txt + (" — " + det if det != "" else "")
			_prompt_lbl.add_theme_color_override("font_color", col)
	)

func _process(_delta: float) -> void:
	if is_instance_valid(_crosshair):
		_crosshair.visible = not is_instance_valid(_active_modal)
		_crosshair.position = get_viewport().get_mouse_position() - Vector2(8, 8)

func _build_lobby_room() -> void:
	var cm := CanvasModulate.new()
	cm.color = Color(0.88, 0.86, 0.98)
	add_child(cm)

	# 1. Beveled Flagstone Floor Layer (19 x 13 tiles)
	var fl := TileMapLayer.new()
	var f_ts := TileSet.new()
	f_ts.tile_size = Vector2i(TILE, TILE)
	var f_src := TileSetAtlasSource.new()
	f_src.texture = SpriteFramesBuilder.load_texture("res://assets/tilesets/crypt/floor_tiles.png")
	f_src.texture_region_size = Vector2i(TILE, TILE)
	for i in 6:
		f_src.create_tile(Vector2i(i, 0))
	f_ts.add_source(f_src, 0)
	fl.tile_set = f_ts
	add_child(fl)

	# 2. 16-Mask Autotiled Wall Top + 4-Variant 2.5D Wall Front
	var wl := TileMapLayer.new()
	var w_ts := TileSet.new()
	w_ts.tile_size = Vector2i(TILE, TILE)
	w_ts.add_physics_layer(0)
	w_ts.set_physics_layer_collision_layer(0, 1 << 0)

	var wt_src := TileSetAtlasSource.new()
	wt_src.texture = SpriteFramesBuilder.load_texture("res://assets/tilesets/crypt/wall_top_autotile.png")
	wt_src.texture_region_size = Vector2i(TILE, TILE)
	w_ts.add_source(wt_src, 0)
	for ti in 16:
		wt_src.create_tile(Vector2i(ti, 0))
		var td0 := wt_src.get_tile_data(Vector2i(ti, 0), 0)
		td0.add_collision_polygon(0)
		td0.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)]))

	var wf_src := TileSetAtlasSource.new()
	wf_src.texture = SpriteFramesBuilder.load_texture("res://assets/tilesets/crypt/wall_front_variants.png")
	wf_src.texture_region_size = Vector2i(TILE, 24)
	w_ts.add_source(wf_src, 1)
	for fi in 4:
		wf_src.create_tile(Vector2i(fi, 0))
		var td1 := wf_src.get_tile_data(Vector2i(fi, 0), 0)
		td1.texture_origin = Vector2i(0, 4)
		td1.add_collision_polygon(0)
		td1.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)]))
	wl.tile_set = w_ts
	wl.z_index = 4
	add_child(wl)

	var floor_cells := {}
	for tx in range(-8, 9):
		for ty in range(-5, 6):
			floor_cells[Vector2i(tx, ty)] = true
			fl.set_cell(Vector2i(tx, ty), 0, Vector2i(absi(tx * 7 + ty * 13) % 6, 0))

	for tx in range(-9, 10):
		for ty in range(-6, 7):
			var c := Vector2i(tx, ty)
			if floor_cells.has(c):
				continue
			if floor_cells.has(c + Vector2i(0, 1)):
				wl.set_cell(c, 1, Vector2i(absi(tx + 9) % 4, 0))
			else:
				var mask := 0
				if floor_cells.has(c + Vector2i(0, -1)): mask |= 1
				if floor_cells.has(c + Vector2i(1, 0)):  mask |= 2
				if floor_cells.has(c + Vector2i(0, 1)):  mask |= 4
				if floor_cells.has(c + Vector2i(-1, 0)): mask |= 8
				wl.set_cell(c, 0, Vector2i(mask, 0))

	# Sanctuary Royal Carpet & Wall AO Shadows
	var carpet := _SanctuaryDecor.new()
	carpet.z_index = 2
	add_child(carpet)

	# Warm Sanctuary Braziers
	for pos in [Vector2(-116, -68), Vector2(116, -68), Vector2(-116, 68), Vector2(116, 68), Vector2(-42, -68), Vector2(42, -68)]:
		var torch := WorldProps.TorchLight.new()
		torch.setup(pos, "crypt", Color("#FB923C"))
		add_child(torch)

	world_fx = Node2D.new()
	world_fx.z_index = 45
	add_child(world_fx)

	# 3. Living NPC Stations inside Sanctuary!
	_add_station(Vector2(-92, -18), "res://assets/tilesets/common/statue.png", "npc_warden", false, "[E] Mestre Thorne · Heróis", "Selecionar, desbloquear e evoluir os 6 heróis", PixelTheme.COL_CYAN, _open_hero_modal)
	_add_station(Vector2(-92, 38), "res://assets/tilesets/common/forge_anvil.png", "npc_archivist", false, "[E] Arquivista Lyss · Upgrades", "Investir Cristais de Aether em bônus permanentes", PixelTheme.COL_GOLD, _open_upgrades_modal)
	_add_station(Vector2(92, 38), "res://assets/tilesets/common/fountain.png", "npc_merchant", true, "[E] Emissário Zafir · LAN Co-op", "Criar sala ou encontrar amigos na rede local", PixelTheme.COL_GREEN, _open_lan_modal)

	# 4. Dungeon Entry Portal at North Altar
	var portal := WorldProps.PortalEntity.new()
	portal.setup(Vector2(0, -46), true)
	portal.activated.connect(func() -> void:
		if NetworkManager.is_multiplayer_active():
			if NetworkManager.is_host():
				NetworkManager.host_start_match(int(Time.get_unix_time_from_system()) ^ randi())
		else:
			GameManager.start_solo_run()
	)
	add_child(portal)

	# 5. Live Combat Training Dummy & Hitbox Debug Overlay
	var dummy := _TrainingDummy.new()
	dummy.global_position = Vector2(92, -18)
	add_child(dummy)

	var dbg_ov := CombatDebugOverlay.new()
	add_child(dbg_ov)

	camera = CameraController.new()
	add_child(camera)
	camera.make_current()

func _add_station(pos: Vector2, tex_path: String, npc_id: String, flip_npc: bool, title: String, detail: String, col: Color, cb: Callable) -> void:
	var st := _LobbyStation.new()
	st.setup(pos, tex_path, npc_id, flip_npc, title, detail, col, cb)
	add_child(st)

func _spawn_lobby_player() -> void:
	if is_instance_valid(player):
		if is_instance_valid(player.pet_node):
			player.pet_node.queue_free()
		player.queue_free()
	var cid := String(SaveManager.profile.get("selected_character", "vanguard"))
	var sel_sk: Dictionary = SaveManager.profile.get("selected_skills", {})
	var ch := ContentDB.get_character(cid)
	var sid := String(sel_sk.get(cid, ch.skill_ids[0] if ch != null and ch.skill_ids.size() > 0 else "seismic_rush"))

	player = PlayerController.new()
	player.setup(1, String(SaveManager.profile.get("player_name", "Explorador")), cid, sid, SaveManager.get_character_level(cid))
	player._world_effects_parent = world_fx
	player.global_position = Vector2(0, 18)
	add_child(player)
	player.spawn_pet_in(self)
	camera.target = player
	camera.global_position = player.global_position
	if is_instance_valid(_hero_lbl) and ch != null:
		var sk := ContentDB.get_skill(sid)
		_hero_lbl.text = "★ %s (%s · Nv.%d) · Skill: %s" % [ch.display_name, ch.archetype, SaveManager.get_character_level(cid), sk.display_name if sk != null else "-"]

func _build_lobby_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 15
	add_child(_ui_layer)

	_ui_root = Control.new()
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.theme = PixelTheme.get_theme()
	_ui_layer.add_child(_ui_root)

	# Top Action Bar Plaque
	var top := HBoxContainer.new()
	top.position = Vector2(6, 5)
	top.size = Vector2(468, 20)
	top.add_theme_constant_override("separation", 4)
	_ui_root.add_child(top)

	for spec in [
		["Heróis", _open_hero_modal],
		["Arsenal", _open_arsenal_modal],
		["Upgrades", _open_upgrades_modal],
		["LAN Co-op", _open_lan_modal],
		["Config", _open_settings],
		["Menu", func() -> void: GameManager.go_to_main_menu()],
	]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(0, 20)
		b.add_theme_font_size_override("font_size", 7)
		b.pressed.connect(func() -> void:
			AudioManager.play_ui()
			spec[1].call()
		)
		top.add_child(b)

	var diff_opt := OptionButton.new()
	diff_opt.custom_minimum_size = Vector2(0, 20)
	diff_opt.add_theme_font_size_override("font_size", 7)
	diff_opt.add_item("Normal")
	diff_opt.add_item("Veterano")
	diff_opt.add_item("Caos")
	diff_opt.add_item("Extremo")
	var diffs := ["normal", "veteran", "chaos", "nightmare"]
	var cur_d := String(SaveManager.profile.get("difficulty", "normal"))
	diff_opt.selected = maxi(0, diffs.find(cur_d))
	diff_opt.item_selected.connect(func(idx: int) -> void:
		SaveManager.profile["difficulty"] = diffs[clampi(idx, 0, diffs.size() - 1)]
		SaveManager.save_profile()
		AudioManager.play_ui()
	)
	top.add_child(diff_opt)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(spacer)

	# Crystal Counter Pill
	var cry_plaque := PixelTheme.make_hud_plaque(Vector2.ZERO, Vector2(68, 20), 2)
	cry_plaque.custom_minimum_size = Vector2(68, 20)
	var crow := HBoxContainer.new()
	crow.alignment = BoxContainer.ALIGNMENT_CENTER
	crow.add_theme_constant_override("separation", 3)
	cry_plaque.add_child(crow)
	var c_ico := TextureRect.new()
	c_ico.texture = SpriteFramesBuilder.load_texture("res://assets/ui/icon_crystal.png")
	c_ico.custom_minimum_size = Vector2(12, 12)
	c_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crow.add_child(c_ico)
	_crystals_lbl = Label.new()
	_crystals_lbl.text = "%d" % int(SaveManager.profile.get("crystals", 0))
	_crystals_lbl.add_theme_font_size_override("font_size", 8)
	_crystals_lbl.add_theme_color_override("font_color", PixelTheme.COL_PURPLE)
	crow.add_child(_crystals_lbl)
	top.add_child(cry_plaque)

	var play_btn := Button.new()
	play_btn.text = "Iniciar Solo ▶"
	play_btn.custom_minimum_size = Vector2(78, 20)
	play_btn.add_theme_font_size_override("font_size", 7)
	play_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("portal", 0.05)
		GameManager.start_solo_run()
	)
	top.add_child(play_btn)

	_hero_lbl = Label.new()
	_hero_lbl.position = Vector2(8, 27)
	_hero_lbl.add_theme_font_size_override("font_size", 7)
	_hero_lbl.add_theme_color_override("font_color", PixelTheme.COL_GOLD_LT)
	_ui_root.add_child(_hero_lbl)
	_spawn_lobby_player()

	_prompt_panel = PanelContainer.new()
	_prompt_panel.position = Vector2(54, 232)
	_prompt_panel.size = Vector2(372, 22)
	_prompt_panel.add_theme_stylebox_override("panel", PixelTheme.make_9slice("res://assets/ui/panel_card.png", 5, 3))
	_prompt_panel.visible = false
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_prompt_panel)

	_prompt_lbl = Label.new()
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_font_size_override("font_size", 7)
	_prompt_panel.add_child(_prompt_lbl)

	var hint := Label.new()
	hint.text = "WASD: Mover | LMB: Testar Arma | RMB: Skill | G: Largar | E: Interagir | F3: Hitboxes"
	hint.position = Vector2(10, 256)
	hint.size = Vector2(460, 12)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 6)
	hint.add_theme_color_override("font_color", PixelTheme.COL_MUTED)
	_ui_root.add_child(hint)

	_crosshair = TextureRect.new()
	_crosshair.texture = SpriteFramesBuilder.load_texture("res://assets/ui/crosshair.png")
	_crosshair.size = Vector2(16, 16)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_crosshair)

func _clear_modal() -> void:
	if is_instance_valid(_active_modal):
		_active_modal.queue_free()
		_active_modal = null

func _open_hero_modal() -> void:
	_clear_modal()
	var ov := Control.new()
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.theme = PixelTheme.get_theme()
	_ui_root.add_child(ov)
	_active_modal = ov

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.07, 0.88)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(bg)

	var p := PixelTheme.make_window_plaque(Vector2(14, 10), Vector2(452, 250), 6)
	ov.add_child(p)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	p.add_child(root)

	var hdr := HBoxContainer.new()
	var t := Label.new()
	t.text = "★ GALERIA DE HERÓIS & HABILIDADES (Cristais: %d)" % int(SaveManager.profile.get("crystals", 0))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 9)
	t.add_theme_color_override("font_color", PixelTheme.COL_GOLD)
	hdr.add_child(t)

	var sb_chk := CheckBox.new()
	sb_chk.text = "Modo Sandbox (Liberar Todos)"
	sb_chk.button_pressed = bool(SaveManager.profile["lobby_upgrades"].get("unlock_all_sandbox", false))
	sb_chk.add_theme_font_size_override("font_size", 7)
	sb_chk.toggled.connect(func(on: bool) -> void:
		SaveManager.profile["lobby_upgrades"]["unlock_all_sandbox"] = on
		SaveManager.save_profile()
		_open_hero_modal()
	)
	hdr.add_child(sb_chk)

	var cb := Button.new()
	cb.text = "Fechar"
	cb.custom_minimum_size = Vector2(54, 18)
	cb.add_theme_font_size_override("font_size", 7)
	cb.pressed.connect(_clear_modal)
	hdr.add_child(cb)
	root.add_child(hdr)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 8)
	root.add_child(cols)

	# Left: 6 Hero Portrait Buttons
	var list := VBoxContainer.new()
	list.custom_minimum_size = Vector2(142, 0)
	list.add_theme_constant_override("separation", 3)
	cols.add_child(list)

	# Right: Rich Animated Hero Showcase & Skill Medallions
	var detail_box := VBoxContainer.new()
	detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_box.add_theme_constant_override("separation", 4)
	cols.add_child(detail_box)

	var render_detail := func(cid: String) -> void:
		for ch_node in detail_box.get_children():
			ch_node.queue_free()
		var ch := ContentDB.get_character(cid)
		if ch == null:
			return
		var unlocked := SaveManager.is_character_unlocked(cid)
		var lvl := SaveManager.get_character_level(cid)

		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 8)

		# Live Animated Hero Stage Box!
		var stage_frame := PixelTheme.make_slot_plaque(Vector2(58, 58), true)
		var stage_ctrl := Control.new()
		stage_ctrl.custom_minimum_size = Vector2(52, 52)
		stage_frame.add_child(stage_ctrl)
		var live_spr := AnimatedSprite2D.new()
		live_spr.sprite_frames = SpriteFramesBuilder.build_character_frames(cid)
		live_spr.position = Vector2(26, 32)
		live_spr.scale = Vector2(1.45, 1.45)
		stage_ctrl.add_child(live_spr)
		live_spr.play(&"idle")
		top_r.add_child(stage_frame)

		var meta_vb := VBoxContainer.new()
		meta_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meta_vb.add_theme_constant_override("separation", 2)

		var h_title := Label.new()
		h_title.text = "%s — %s (%s · Nível %d/5)" % [ch.display_name, ch.title, ch.archetype, lvl]
		h_title.add_theme_font_size_override("font_size", 8)
		h_title.add_theme_color_override("font_color", ch.accent_color.lightened(0.25))
		meta_vb.add_child(h_title)

		var w0 := ContentDB.get_weapon(ch.starter_weapon_id)
		var stats_txt := Label.new()
		stats_txt.text = "HP: %d   |   Armadura: %d   |   Energia: %d   |   Vel: %d   |   Crit: %d%%\nArma Inicial: %s   |   Passiva (%s): %s" % [
			ch.get_upgraded_max_hp(lvl), ch.get_upgraded_max_armor(lvl), ch.get_upgraded_max_energy(lvl),
			int(ch.move_speed), int(round(ch.base_crit_chance * 100.0)),
			w0.display_name if w0 != null else ch.starter_weapon_id,
			ch.passive_name, ch.passive_description,
		]
		stats_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stats_txt.add_theme_font_size_override("font_size", 6)
		meta_vb.add_child(stats_txt)

		var lore := Label.new()
		lore.text = ch.lore
		lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lore.add_theme_font_size_override("font_size", 6)
		lore.add_theme_color_override("font_color", PixelTheme.COL_MUTED)
		meta_vb.add_child(lore)

		top_r.add_child(meta_vb)
		detail_box.add_child(top_r)

		var sk_hdr := Label.new()
		sk_hdr.text = "HABILIDADES ATIVAS (ESCOLHA 1 PARA A PARTIDA):"
		sk_hdr.add_theme_font_size_override("font_size", 7)
		sk_hdr.add_theme_color_override("font_color", PixelTheme.COL_GOLD)
		detail_box.add_child(sk_hdr)

		var sel_skills: Dictionary = SaveManager.profile.get("selected_skills", {})
		var cur_sid := String(sel_skills.get(cid, ch.skill_ids[0]))
		for sk in ContentDB.get_skills_for_character(cid):
			var sk_card := PixelTheme.make_slot_plaque(Vector2(0, 34), cur_sid == sk.id)
			var sk_row := HBoxContainer.new()
			sk_row.add_theme_constant_override("separation", 6)
			sk_card.add_child(sk_row)

			var sk_ico := TextureRect.new()
			sk_ico.texture = SpriteFramesBuilder.load_texture(sk.icon_path)
			sk_ico.custom_minimum_size = Vector2(24, 24)
			sk_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			sk_row.add_child(sk_ico)

			var sk_lbl := Label.new()
			sk_lbl.text = "%s (CD %.1fs)\n%s" % [sk.display_name, sk.cooldown, sk.description]
			sk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sk_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sk_lbl.add_theme_font_size_override("font_size", 6)
			sk_row.add_child(sk_lbl)

			var sk_btn := Button.new()
			sk_btn.custom_minimum_size = Vector2(68, 22)
			sk_btn.add_theme_font_size_override("font_size", 7)
			if SaveManager.is_skill_unlocked(sk.id):
				sk_btn.text = "Equipada" if cur_sid == sk.id else "Equipar"
				sk_btn.disabled = (cur_sid == sk.id) or not unlocked
				var target_sid := sk.id
				sk_btn.pressed.connect(func() -> void:
					SaveManager.profile["selected_skills"][cid] = target_sid
					SaveManager.save_profile()
					if String(SaveManager.profile.get("selected_character")) == cid:
						_spawn_lobby_player()
					_open_hero_modal()
				)
			else:
				sk_btn.text = "Desbl. (%d)" % sk.unlock_cost
				var target_sid := sk.id
				var target_cost := sk.unlock_cost
				sk_btn.pressed.connect(func() -> void:
					if SaveManager.unlock_skill(target_sid, target_cost):
						AudioManager.play_sfx("chest_open", 0.05)
						_open_hero_modal()
					else:
						AudioManager.play_sfx("empty", 0.05)
				)
			sk_row.add_child(sk_btn)
			detail_box.add_child(sk_card)

		var spacer2 := Control.new()
		spacer2.size_flags_vertical = Control.SIZE_EXPAND_FILL
		detail_box.add_child(spacer2)

		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 8)
		detail_box.add_child(actions)

		if unlocked:
			var sel_btn := Button.new()
			var is_sel := String(SaveManager.profile.get("selected_character")) == cid
			sel_btn.text = "✓ Herói Selecionado" if is_sel else "Selecionar Herói"
			sel_btn.disabled = is_sel
			sel_btn.custom_minimum_size = Vector2(126, 22)
			sel_btn.pressed.connect(func() -> void:
				SaveManager.profile["selected_character"] = cid
				SaveManager.save_profile()
				_spawn_lobby_player()
				AudioManager.play_ui()
				_open_hero_modal()
			)
			actions.add_child(sel_btn)

			var up_btn := Button.new()
			up_btn.custom_minimum_size = Vector2(148, 22)
			if lvl < 5:
				up_btn.text = "Evoluir Nv.%d (%d Cristais)" % [lvl + 1, 60 * lvl]
				up_btn.pressed.connect(func() -> void:
					if SaveManager.upgrade_character(cid):
						AudioManager.play_sfx("chest_open", 0.05)
						_spawn_lobby_player()
						_open_hero_modal()
					else:
						AudioManager.play_sfx("empty", 0.05)
				)
			else:
				up_btn.text = "★ Nível Máximo ★"
				up_btn.disabled = true
			actions.add_child(up_btn)
		else:
			var unl_btn := Button.new()
			unl_btn.text = "Desbloquear %s (%d Cristais)" % [ch.display_name, ch.unlock_cost]
			unl_btn.custom_minimum_size = Vector2(210, 22)
			unl_btn.pressed.connect(func() -> void:
				if SaveManager.unlock_character(cid, ch.unlock_cost):
					SaveManager.profile["selected_character"] = cid
					SaveManager.save_profile()
					AudioManager.play_sfx("chest_open", 0.05)
					_spawn_lobby_player()
					_open_hero_modal()
				else:
					AudioManager.play_sfx("empty", 0.05)
			)
			actions.add_child(unl_btn)

	for cid in ContentDB.character_order:
		var ch := ContentDB.get_character(cid)
		if ch == null:
			continue
		var btn := Button.new()
		btn.icon = SpriteFramesBuilder.get_frame_texture("res://assets/characters/%s/%s_idle.png" % [cid, cid], 0, 32, 32)
		btn.expand_icon = true
		btn.custom_minimum_size = Vector2(140, 28)
		var lock_txt := "" if SaveManager.is_character_unlocked(cid) else " [Bloq]"
		btn.text = "%s · %s%s" % [ch.display_name, ch.archetype, lock_txt]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 7)
		var captured_id := cid
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui()
			render_detail.call(captured_id)
		)
		list.add_child(btn)

	render_detail.call(String(SaveManager.profile.get("selected_character", "vanguard")))

func _open_upgrades_modal() -> void:
	_clear_modal()
	var ov := Control.new()
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.theme = PixelTheme.get_theme()
	_ui_root.add_child(ov)
	_active_modal = ov

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.07, 0.86)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(bg)

	var p := PixelTheme.make_window_plaque(Vector2(56, 30), Vector2(368, 208), 8)
	ov.add_child(p)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	p.add_child(vb)

	var hdr := HBoxContainer.new()
	var t := Label.new()
	t.text = "★ ALTAR DE MELHORIAS PERMANENTES (Cristais: %d)" % int(SaveManager.profile.get("crystals", 0))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 9)
	t.add_theme_color_override("font_color", PixelTheme.COL_GOLD)
	hdr.add_child(t)
	var cb := Button.new()
	cb.text = "Fechar"
	cb.custom_minimum_size = Vector2(54, 18)
	cb.add_theme_font_size_override("font_size", 7)
	cb.pressed.connect(_clear_modal)
	hdr.add_child(cb)
	vb.add_child(hdr)

	var perks := [
		["starting_coins", "Cofre Real de Ouro", "+15 moedas iniciais em todas as partidas", "res://assets/ui/icon_coin.png"],
		["energy_well", "Poço Astral de Aether", "+10 Energia Máxima permanente para todos os heróis", "res://assets/ui/icon_energy.png"],
		["pet_training", "Vínculo do Aether Pup", "+2 dano de ataque para seu mascote leal", "res://assets/ui/icon_crystal.png"],
	]
	for pk in perks:
		var pid: String = pk[0]
		var lvl := int(SaveManager.profile["lobby_upgrades"].get(pid, 0))
		var card := PixelTheme.make_slot_plaque(Vector2(0, 44), lvl > 0)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var ico := TextureRect.new()
		ico.texture = SpriteFramesBuilder.load_texture(pk[3])
		ico.custom_minimum_size = Vector2(20, 20)
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(ico)

		var stars := "★".repeat(lvl) + "☆".repeat(5 - lvl)
		var lbl := Label.new()
		lbl.text = "%s  [%s]\n%s" % [pk[1], stars, pk[2]]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 7)
		row.add_child(lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(88, 22)
		btn.add_theme_font_size_override("font_size", 7)
		if lvl < 5:
			btn.text = "Aprimorar (%d)" % (50 * (lvl + 1))
			btn.pressed.connect(func() -> void:
				if SaveManager.upgrade_lobby_perk(pid):
					AudioManager.play_sfx("chest_open", 0.05)
					_spawn_lobby_player()
					_open_upgrades_modal()
				else:
					AudioManager.play_sfx("empty", 0.05)
			)
		else:
			btn.text = "MÁXIMO"
			btn.disabled = true
		row.add_child(btn)
		vb.add_child(card)

func _open_arsenal_modal() -> void:
	_clear_modal()
	var ov := Control.new()
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.theme = PixelTheme.get_theme()
	_ui_root.add_child(ov)
	_active_modal = ov

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.07, 0.90)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(bg)

	var p := PixelTheme.make_window_plaque(Vector2(14, 10), Vector2(452, 250), 6)
	ov.add_child(p)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	p.add_child(root)

	var hdr := HBoxContainer.new()
	var all_weapons := ContentDB.get_all_weapons()
	var t := Label.new()
	t.text = "★ ARSENAL REAL DE VALDORA (%d ARMAS · 6 RARIDADES · 8 ELEMENTOS)" % all_weapons.size()
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 8)
	t.add_theme_color_override("font_color", PixelTheme.COL_GOLD)
	hdr.add_child(t)

	var cb := Button.new()
	cb.text = "Fechar"
	cb.custom_minimum_size = Vector2(54, 18)
	cb.add_theme_font_size_override("font_size", 7)
	cb.pressed.connect(_clear_modal)
	hdr.add_child(cb)
	root.add_child(hdr)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 8)
	root.add_child(cols)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(186, 0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 2)
	scroll.add_child(list)

	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation", 4)
	cols.add_child(detail)

	var render_weapon := func(wd: WeaponData) -> void:
		for ch_n in detail.get_children():
			ch_n.queue_free()
		if wd == null:
			return
		var card := PixelTheme.make_slot_plaque(Vector2(0, 52), true)
		var crow := HBoxContainer.new()
		crow.add_theme_constant_override("separation", 8)
		card.add_child(crow)
		var ico := TextureRect.new()
		ico.texture = SpriteFramesBuilder.get_weapon_icon_texture(wd)
		ico.custom_minimum_size = Vector2(52, 36)
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		crow.add_child(ico)

		var mv := VBoxContainer.new()
		mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm := Label.new()
		nm.text = wd.display_name
		nm.add_theme_font_size_override("font_size", 9)
		nm.add_theme_color_override("font_color", WeaponData.rarity_color(wd.rarity))
		mv.add_child(nm)
		var sub := Label.new()
		sub.text = "%s · %s · Elemento: %s" % [
			WeaponData.rarity_name(wd.rarity),
			wd.subfamily if wd.subfamily != "" else WeaponData.category_name(wd.category),
			WeaponData.element_name(wd.element),
		]
		sub.add_theme_font_size_override("font_size", 6)
		sub.add_theme_color_override("font_color", WeaponData.element_color(wd.element))
		mv.add_child(sub)
		crow.add_child(mv)
		detail.add_child(card)

		var st_lbl := Label.new()
		var mag_s := "%d tiros (Rec %.1fs)" % [wd.magazine_size, wd.reload_time] if wd.magazine_size > 0 else "Contínuo / Sem Pente"
		st_lbl.text = "Dano Base: %d%s   |   DPS Estimado: %.1f\nCadência: %.2f/s   |   Custo de Energia: %d\nCrítico: %d%%   |   Alcance: %.0fpx   |   Munição: %s" % [
			wd.damage,
			(" x%d" % wd.pellets) if wd.pellets > 1 else "",
			wd.estimate_dps(),
			wd.fire_rate,
			wd.energy_cost,
			int(round(wd.crit_chance * 100.0)),
			wd.attack_range,
			mag_s,
		]
		st_lbl.add_theme_font_size_override("font_size", 7)
		detail.add_child(st_lbl)

		var tags := wd.mechanic_tags()
		if not tags.is_empty():
			var tl := Label.new()
			tl.text = "Mecânicas: " + " · ".join(tags)
			tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tl.add_theme_font_size_override("font_size", 6)
			tl.add_theme_color_override("font_color", PixelTheme.COL_CYAN)
			detail.add_child(tl)

		var dl := Label.new()
		dl.text = wd.description
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		dl.add_theme_font_size_override("font_size", 7)
		dl.add_theme_color_override("font_color", PixelTheme.COL_MUTED)
		detail.add_child(dl)

		var test_btn := Button.new()
		test_btn.text = "Equipar para Treino no Santuário"
		test_btn.custom_minimum_size = Vector2(0, 22)
		test_btn.pressed.connect(func() -> void:
			if is_instance_valid(player):
				player.pickup_weapon(wd.id)
				AudioManager.play_sfx("pickup", 0.05)
				_clear_modal()
		)
		detail.add_child(test_btn)

	all_weapons.sort_custom(func(a: WeaponData, b: WeaponData) -> bool:
		if a.rarity != b.rarity:
			return a.rarity < b.rarity
		return a.display_name < b.display_name
	)
	for wd in all_weapons:
		var b := Button.new()
		b.icon = SpriteFramesBuilder.get_weapon_icon_texture(wd)
		b.expand_icon = true
		b.custom_minimum_size = Vector2(170, 22)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = "%s" % wd.display_name
		b.add_theme_font_size_override("font_size", 6)
		b.add_theme_color_override("font_color", WeaponData.rarity_color(wd.rarity))
		var cap_wd := wd
		b.pressed.connect(func() -> void:
			AudioManager.play_ui()
			render_weapon.call(cap_wd)
		)
		list.add_child(b)
	if not all_weapons.is_empty():
		render_weapon.call(all_weapons[0])

func _open_lan_modal() -> void:
	_clear_modal()
	var lan := LanLobbyModal.new()
	_ui_root.add_child(lan)
	_active_modal = lan

func _open_settings() -> void:
	_clear_modal()
	var sm := SettingsModal.new()
	_ui_root.add_child(sm)
	_active_modal = sm


class _SanctuaryDecor extends Node2D:
	func _draw() -> void:
		# Wall AO shadows
		draw_rect(Rect2(Vector2(-136, -88), Vector2(272, 6)), Color(0.03, 0.02, 0.07, 0.38), true)
		draw_rect(Rect2(Vector2(-136, -88), Vector2(5, 176)), Color(0.03, 0.02, 0.07, 0.24), true)
		# North-South Royal Carpet leading to Dungeon Portal
		var v_rug := Rect2(Vector2(-20, -56), Vector2(40, 118))
		draw_rect(v_rug, Color(0.42, 0.10, 0.16, 0.72), true)
		draw_rect(v_rug.grow(-2.0), Color(0.96, 0.74, 0.20, 0.65), false, 1.0)
		draw_arc(Vector2(0, 18), 18.0, 0.0, TAU, 24, Color(0.22, 0.74, 0.98, 0.35), 1.5)


class _LobbyStation extends Area2D:
	var _title: String = ""
	var _detail: String = ""
	var _color: Color = Color.WHITE
	var _cb: Callable
	var _npc_spr: AnimatedSprite2D

	func setup(pos: Vector2, tex_path: String, npc_id: String, flip_npc: bool, title: String, detail: String, col: Color, cb: Callable) -> void:
		global_position = pos
		_title = title
		_detail = detail
		_color = col
		_cb = cb
		z_index = 24
		add_to_group("interactables")
		collision_layer = (1 << 6)
		collision_mask = 0

		var shape := CollisionShape2D.new()
		var c := CircleShape2D.new()
		c.radius = 24.0
		shape.shape = c
		add_child(shape)

		var spr := Sprite2D.new()
		spr.texture = SpriteFramesBuilder.load_texture(tex_path)
		spr.position = Vector2(-10 if not flip_npc else 10, 2)
		add_child(spr)

		_npc_spr = AnimatedSprite2D.new()
		_npc_spr.sprite_frames = SpriteFramesBuilder.build_npc_frames(npc_id)
		_npc_spr.position = Vector2(12 if not flip_npc else -12, -3)
		_npc_spr.flip_h = flip_npc
		add_child(_npc_spr)
		_npc_spr.play(&"idle")
		_npc_spr.animation_finished.connect(func() -> void:
			if is_instance_valid(_npc_spr) and _npc_spr.animation == &"interact":
				_npc_spr.play(&"idle")
		)

		var lbl := Label.new()
		lbl.text = title.replace("[E] ", "")
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.position = Vector2(-56, -27)
		lbl.size = Vector2(112, 12)
		lbl.add_theme_font_size_override("font_size", 6)
		lbl.add_theme_color_override("font_color", col)
		lbl.add_theme_color_override("font_outline_color", PixelTheme.COL_OUTLINE)
		lbl.add_theme_constant_override("outline_size", 2)
		add_child(lbl)

	func get_prompt_info() -> Dictionary:
		return {"text": _title, "detail": _detail, "color": _color}

	func interact(_player: Node) -> bool:
		if is_instance_valid(_npc_spr) and _npc_spr.sprite_frames.has_animation(&"interact"):
			_npc_spr.play(&"interact")
		if _cb.is_valid():
			_cb.call()
		return true


class _TrainingDummy extends StaticBody2D:
	var data: EnemyData = null
	var enemy_net_id: int = 999
	var is_intangible: bool = false
	var status_effects: StatusEffectComponent
	var _spr: AnimatedSprite2D
	var _hit_flash_t: float = 0.0

	func _ready() -> void:
		data = ContentDB.get_enemy("skeleton_acolyte")
		add_to_group("enemies")
		z_index = 26
		collision_layer = (1 << 3)
		collision_mask = 0
		var col := CollisionShape2D.new()
		var sh := CircleShape2D.new()
		sh.radius = 6.0
		col.shape = sh
		add_child(col)

		status_effects = StatusEffectComponent.new()
		add_child(status_effects)
		status_effects.dot_tick.connect(func(dmg: int, elem: WeaponData.ElementType) -> void:
			EventBus.damage_dealt.emit(get_hurtbox_center(), dmg, false, WeaponData.element_color(elem))
		)

		_spr = AnimatedSprite2D.new()
		_spr.sprite_frames = SpriteFramesBuilder.build_enemy_frames("crypt", "skeleton_acolyte", 32)
		_spr.offset = Vector2(0, -10)
		_spr.flip_h = true
		add_child(_spr)
		_spr.play(&"idle")

		var lbl := Label.new()
		lbl.text = "Boneco de Treino"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.position = Vector2(-42, -30)
		lbl.size = Vector2(84, 12)
		lbl.add_theme_font_size_override("font_size", 6)
		lbl.add_theme_color_override("font_color", Color("#FCA5A5"))
		lbl.add_theme_color_override("font_outline_color", PixelTheme.COL_OUTLINE)
		lbl.add_theme_constant_override("outline_size", 2)
		add_child(lbl)

	func get_hurtbox_center() -> Vector2:
		return global_position + (data.hurtbox_offset if data != null else Vector2(0, -10))

	func intersects_circle(world_pt: Vector2, radius: float) -> bool:
		var hc := get_hurtbox_center()
		var hs := data.hurtbox_size if data != null else Vector2(15, 22)
		var half := hs * 0.5
		var closest := Vector2(clampf(world_pt.x, hc.x - half.x, hc.x + half.x), clampf(world_pt.y, hc.y - half.y, hc.y + half.y))
		return world_pt.distance_squared_to(closest) <= radius * radius

	func intersects_segment(p0: Vector2, p1: Vector2, radius: float) -> Dictionary:
		var hc := get_hurtbox_center()
		var hs := (data.hurtbox_size if data != null else Vector2(15, 22)) * 0.5 + Vector2(radius, radius)
		var d := p1 - p0
		var tmin := 0.0
		var tmax := 1.0
		var bmin := hc - hs
		var bmax := hc + hs
		for axis in 2:
			var orig := p0[axis]
			var dir_a := d[axis]
			if absf(dir_a) < 0.00001:
				if orig < bmin[axis] or orig > bmax[axis]:
					return {"hit": false, "t": 1.0, "point": p1}
			else:
				var inv := 1.0 / dir_a
				var t1 := (bmin[axis] - orig) * inv
				var t2 := (bmax[axis] - orig) * inv
				if t1 > t2:
					var tmp := t1
					t1 = t2
					t2 = tmp
				tmin = maxf(tmin, t1)
				tmax = minf(tmax, t2)
				if tmin > tmax:
					return {"hit": false, "t": 1.0, "point": p1}
		return {"hit": true, "t": tmin, "point": p0 + d * tmin}

	func intersects_melee_arc(origin: Vector2, aim_dir: Vector2, reach: float, half_arc_rad: float) -> bool:
		var hc := get_hurtbox_center()
		for pt: Vector2 in [hc, hc + Vector2(0, -8), hc + Vector2(0, 8)]:
			var to_pt: Vector2 = pt - origin
			var dist: float = to_pt.length()
			if dist <= reach + 6.0:
				if dist < 8.0 or absf(aim_dir.angle_to(to_pt.normalized())) <= half_arc_rad + 0.14:
					return true
		return false

	func _process(delta: float) -> void:
		if _hit_flash_t > 0.0:
			_hit_flash_t -= delta
			_spr.modulate = Color(2.2, 2.2, 2.2) if _hit_flash_t > 0.0 else Color.WHITE
		status_effects.tick(delta)

	func apply_hit(hit: Dictionary) -> void:
		_hit_flash_t = 0.14
		var dmg := int(hit.get("damage", 1))
		var crit := bool(hit.get("is_crit", false))
		var elem := int(hit.get("element", WeaponData.ElementType.NONE))
		var s_ch := float(hit.get("status_chance", 0.0))
		if elem != WeaponData.ElementType.NONE and s_ch > 0.0 and randf() <= s_ch:
			var rx := status_effects.apply_element(elem as WeaponData.ElementType, 1.0, 1.0)
			var rx_name := String(rx.get("reaction", ""))
			if rx_name != "":
				var bonus := int(rx.get("bonus_dmg", 0))
				var rcol := WeaponData.element_color(elem as WeaponData.ElementType)
				if bonus > 0:
					EventBus.damage_dealt.emit(get_hurtbox_center() + Vector2(0, -10), bonus, true, rcol)
				EventBus.floating_text.emit(get_hurtbox_center() + Vector2(0, -18), rx_name, rcol)
		CombatDebugOverlay.record_impact(hit.get("impact_pos", get_hurtbox_center()), "training_dummy", dmg)
		EventBus.damage_dealt.emit(get_hurtbox_center(), dmg, crit, PixelTheme.COL_GOLD if crit else Color.WHITE)
		AudioManager.play_sfx("crit" if crit else "hit_enemy", 0.08, -2.0)
