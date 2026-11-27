class_name LobbySceneController
extends Node2D
## Playable Top-Down Lobby Hub (Section 7):
## Walk around with your hero, test weapons & skills on training dummies, select/unlock/upgrade heroes & skills,
## buy permanent meta-upgrades with Aether Crystals, set difficulty, host/join LAN, and enter the Dungeon Portal!

const TILE := 16

var player: PlayerController
var camera: CameraController
var world_fx: Node2D
var _ui_layer: CanvasLayer
var _crystals_lbl: Label
var _hero_lbl: Label
var _prompt_lbl: Label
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
			_crystals_lbl.text = "Cristais: %d" % c
	)
	EventBus.interact_prompt_changed.connect(func(vis: bool, txt: String, det: String, col: Color) -> void:
		if is_instance_valid(_prompt_lbl):
			_prompt_lbl.visible = vis and txt != ""
			_prompt_lbl.text = txt + (" — " + det if det != "" else "")
			_prompt_lbl.add_theme_color_override("font_color", col)
	)

func _build_lobby_room() -> void:
	var cm := CanvasModulate.new()
	cm.color = Color(0.86, 0.84, 0.96)
	add_child(cm)

	# TileMapLayer Lobby Hall (19 x 13 tiles)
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

	var wl := TileMapLayer.new()
	var w_ts := TileSet.new()
	w_ts.tile_size = Vector2i(TILE, TILE)
	w_ts.add_physics_layer(0)
	w_ts.set_physics_layer_collision_layer(0, 1 << 0)
	var wt_src := TileSetAtlasSource.new()
	wt_src.texture = SpriteFramesBuilder.load_texture("res://assets/tilesets/crypt/wall_top.png")
	wt_src.texture_region_size = Vector2i(TILE, TILE)
	w_ts.add_source(wt_src, 0)
	wt_src.create_tile(Vector2i(0, 0))
	var td0 := wt_src.get_tile_data(Vector2i(0, 0), 0)
	td0.add_collision_polygon(0)
	td0.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)]))

	var wf_src := TileSetAtlasSource.new()
	wf_src.texture = SpriteFramesBuilder.load_texture("res://assets/tilesets/crypt/wall_front.png")
	wf_src.texture_region_size = Vector2i(TILE, 24)
	w_ts.add_source(wf_src, 1)
	wf_src.create_tile(Vector2i(0, 0))
	var td1 := wf_src.get_tile_data(Vector2i(0, 0), 0)
	td1.texture_origin = Vector2i(0, 4)
	td1.add_collision_polygon(0)
	td1.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)]))
	wl.tile_set = w_ts
	wl.z_index = 4
	add_child(wl)

	for tx in range(-9, 10):
		for ty in range(-6, 7):
			if tx == -9 or tx == 9 or ty == -6 or ty == 6:
				wl.set_cell(Vector2i(tx, ty), 1 if ty == -6 else 0, Vector2i(0, 0))
			else:
				fl.set_cell(Vector2i(tx, ty), 0, Vector2i(absi(tx * 7 + ty * 13) % 6, 0))

	# Warm torches
	for pos in [Vector2(-112, -72), Vector2(112, -72), Vector2(-112, 64), Vector2(112, 64), Vector2(0, -72)]:
		var torch := WorldProps.TorchLight.new()
		torch.setup(pos, "crypt", Color("#8B5CF6"))
		add_child(torch)

	world_fx = Node2D.new()
	world_fx.z_index = 45
	add_child(world_fx)

	# 1. Interactive Stations inside Lobby
	_add_station(Vector2(-96, -24), "res://assets/tilesets/common/statue.png", "[E] Heróis & Habilidades", "Selecionar, desbloquear e evoluir os 6 heróis", Color("#38BDF8"), _open_hero_modal)
	_add_station(Vector2(-96, 36), "res://assets/tilesets/common/forge_anvil.png", "[E] Melhorias Permanentes", "Usar Cristais de Aether em bônus permanentes", Color("#FBBF24"), _open_upgrades_modal)
	_add_station(Vector2(96, 36), "res://assets/tilesets/common/fountain.png", "[E] Terminal Multiplayer LAN", "Criar sala ou encontrar partidas na rede local", Color("#4ADE80"), _open_lan_modal)

	# 2. Dungeon Entry Portal at top center
	var portal := WorldProps.PortalEntity.new()
	portal.setup(Vector2(0, -48), true)
	portal.activated.connect(func() -> void:
		if NetworkManager.is_multiplayer_active():
			if NetworkManager.is_host():
				NetworkManager.host_start_match(int(Time.get_unix_time_from_system()) ^ randi())
		else:
			GameManager.start_solo_run()
	)
	add_child(portal)

	# 3. Live Combat Training Dummy (shoot/slash/cast skills right in the Lobby!)
	var dummy := _TrainingDummy.new()
	dummy.global_position = Vector2(96, -24)
	add_child(dummy)

	camera = CameraController.new()
	add_child(camera)
	camera.make_current()

func _add_station(pos: Vector2, tex_path: String, title: String, detail: String, col: Color, cb: Callable) -> void:
	var st := _LobbyStation.new()
	st.setup(pos, tex_path, title, detail, col, cb)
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
	player.global_position = Vector2(0, 20)
	add_child(player)
	player.spawn_pet_in(self)
	camera.target = player
	camera.global_position = player.global_position
	if is_instance_valid(_hero_lbl) and ch != null:
		var sk := ContentDB.get_skill(sid)
		_hero_lbl.text = "%s (%s · Nv.%d) · Skill: %s" % [ch.display_name, ch.archetype, SaveManager.get_character_level(cid), sk.display_name if sk != null else "-"]

func _build_lobby_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 15
	add_child(_ui_layer)

	# Top Bar with quick actions so players can click OR walk up to stations!
	var top := HBoxContainer.new()
	top.position = Vector2(6, 6)
	top.size = Vector2(468, 22)
	top.add_theme_constant_override("separation", 4)
	_ui_layer.add_child(top)

	for spec in [
		["Heróis", _open_hero_modal],
		["Upgrades", _open_upgrades_modal],
		["LAN Co-op", _open_lan_modal],
		["Config", _open_settings],
		["Menu", func() -> void: GameManager.go_to_main_menu()],
	]:
		var b := Button.new()
		b.text = spec[0]
		b.add_theme_font_size_override("font_size", 7)
		b.pressed.connect(func() -> void:
			AudioManager.play_ui()
			spec[1].call()
		)
		top.add_child(b)

	var diff_opt := OptionButton.new()
	diff_opt.add_theme_font_size_override("font_size", 7)
	diff_opt.add_item("Normal")
	diff_opt.add_item("Veterano")
	diff_opt.add_item("Caos")
	var cur_d := String(SaveManager.profile.get("difficulty", "normal"))
	diff_opt.selected = 0 if cur_d == "normal" else (1 if cur_d == "veteran" else 2)
	diff_opt.item_selected.connect(func(idx: int) -> void:
		SaveManager.profile["difficulty"] = ["normal", "veteran", "chaos"][idx]
		SaveManager.save_profile()
		AudioManager.play_ui()
	)
	top.add_child(diff_opt)

	var play_btn := Button.new()
	play_btn.text = "Iniciar Solo ▶"
	play_btn.add_theme_font_size_override("font_size", 7)
	play_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("portal", 0.05)
		GameManager.start_solo_run()
	)
	top.add_child(play_btn)

	_crystals_lbl = Label.new()
	_crystals_lbl.text = "Cristais: %d" % int(SaveManager.profile.get("crystals", 0))
	_crystals_lbl.position = Vector2(374, 30)
	_crystals_lbl.size = Vector2(100, 14)
	_crystals_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_crystals_lbl.add_theme_font_size_override("font_size", 8)
	_crystals_lbl.add_theme_color_override("font_color", Color("#C084FC"))
	_crystals_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08, 1))
	_crystals_lbl.add_theme_constant_override("outline_size", 2)
	_ui_layer.add_child(_crystals_lbl)

	_hero_lbl = Label.new()
	_hero_lbl.position = Vector2(8, 30)
	_hero_lbl.add_theme_font_size_override("font_size", 7)
	_hero_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
	_hero_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08, 1))
	_hero_lbl.add_theme_constant_override("outline_size", 2)
	_ui_layer.add_child(_hero_lbl)
	_spawn_lobby_player()

	_prompt_lbl = Label.new()
	_prompt_lbl.position = Vector2(40, 246)
	_prompt_lbl.size = Vector2(400, 18)
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_font_size_override("font_size", 8)
	_prompt_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08, 1))
	_prompt_lbl.add_theme_constant_override("outline_size", 2)
	_prompt_lbl.visible = false
	_ui_layer.add_child(_prompt_lbl)

	var hint := Label.new()
	hint.text = "WASD: Mover | Mouse/LMB: Testar Arma no Boneco | RMB: Testar Skill | E: Interagir com Altares/Portal"
	hint.position = Vector2(10, 258)
	hint.size = Vector2(460, 12)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 6)
	hint.add_theme_color_override("font_color", Color("#94A3B8"))
	_ui_layer.add_child(hint)

func _clear_modal() -> void:
	if is_instance_valid(_active_modal):
		_active_modal.queue_free()
		_active_modal = null

func _open_hero_modal() -> void:
	_clear_modal()
	var ov := Control.new()
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_layer.add_child(ov)
	_active_modal = ov

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.07, 0.88)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(bg)

	var p := PanelContainer.new()
	p.position = Vector2(20, 14)
	p.size = Vector2(440, 242)
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#161326")
	s.border_color = Color("#38BDF8")
	s.set_border_width_all(2)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(6)
	p.add_theme_stylebox_override("panel", s)
	ov.add_child(p)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	p.add_child(root)

	var hdr := HBoxContainer.new()
	var t := Label.new()
	t.text = "SELEÇÃO E EVOLUÇÃO DE HERÓIS (Cristais: %d)" % int(SaveManager.profile.get("crystals", 0))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 9)
	t.add_theme_color_override("font_color", Color("#38BDF8"))
	hdr.add_child(t)

	var sb_chk := CheckBox.new()
	sb_chk.text = "Liberar Todos (Teste)"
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
	cb.add_theme_font_size_override("font_size", 7)
	cb.pressed.connect(_clear_modal)
	hdr.add_child(cb)
	root.add_child(hdr)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 8)
	root.add_child(cols)

	# Left: 6 heroes list
	var list := VBoxContainer.new()
	list.custom_minimum_size = Vector2(138, 0)
	list.add_theme_constant_override("separation", 3)
	cols.add_child(list)

	# Right: detail inspector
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
		var av := TextureRect.new()
		av.texture = SpriteFramesBuilder.get_frame_texture("res://assets/characters/%s/%s_idle.png" % [cid, cid], 0, 32, 32)
		av.custom_minimum_size = Vector2(44, 44)
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		top_r.add_child(av)

		var meta := Label.new()
		meta.text = "%s — %s (%s) · Nível %d/5\nHP:%d  Arm:%d  En:%d  Vel:%d  Crit:%d%%\nPassiva (%s): %s" % [
			ch.display_name, ch.title, ch.archetype, lvl,
			ch.get_upgraded_max_hp(lvl), ch.get_upgraded_max_armor(lvl), ch.get_upgraded_max_energy(lvl),
			int(ch.move_speed), int(round(ch.base_crit_chance * 100.0)),
			ch.passive_name, ch.passive_description,
		]
		meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meta.add_theme_font_size_override("font_size", 7)
		top_r.add_child(meta)
		detail_box.add_child(top_r)

		var lore := Label.new()
		lore.text = ch.lore
		lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lore.add_theme_font_size_override("font_size", 6)
		lore.add_theme_color_override("font_color", Color("#94A3B8"))
		detail_box.add_child(lore)

		# Skills selection (Skill 1 & Skill 2)
		var sk_hdr := Label.new()
		sk_hdr.text = "HABILIDADES DISPONÍVEIS:"
		sk_hdr.add_theme_font_size_override("font_size", 7)
		sk_hdr.add_theme_color_override("font_color", Color("#FBBF24"))
		detail_box.add_child(sk_hdr)

		var sel_skills: Dictionary = SaveManager.profile.get("selected_skills", {})
		var cur_sid := String(sel_skills.get(cid, ch.skill_ids[0]))
		for sk in ContentDB.get_skills_for_character(cid):
			var sk_row := HBoxContainer.new()
			var sk_lbl := Label.new()
			sk_lbl.text = "%s (CD %.1fs): %s" % [sk.display_name, sk.cooldown, sk.description]
			sk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sk_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sk_lbl.add_theme_font_size_override("font_size", 6)
			sk_row.add_child(sk_lbl)

			var sk_btn := Button.new()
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
			detail_box.add_child(sk_row)

		# Action buttons (Select / Unlock / Upgrade Level)
		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 8)
		detail_box.add_child(actions)

		if unlocked:
			var sel_btn := Button.new()
			var is_sel := String(SaveManager.profile.get("selected_character")) == cid
			sel_btn.text = "Selecionado" if is_sel else "Selecionar Herói"
			sel_btn.disabled = is_sel
			sel_btn.add_theme_font_size_override("font_size", 8)
			sel_btn.pressed.connect(func() -> void:
				SaveManager.profile["selected_character"] = cid
				SaveManager.save_profile()
				_spawn_lobby_player()
				AudioManager.play_ui()
				_open_hero_modal()
			)
			actions.add_child(sel_btn)

			var up_btn := Button.new()
			up_btn.add_theme_font_size_override("font_size", 8)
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
				up_btn.text = "Nível Máximo!"
				up_btn.disabled = true
			actions.add_child(up_btn)
		else:
			var unl_btn := Button.new()
			unl_btn.text = "Desbloquear %s (%d Cristais)" % [ch.display_name, ch.unlock_cost]
			unl_btn.add_theme_font_size_override("font_size", 8)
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
		var lock_txt := "" if SaveManager.is_character_unlocked(cid) else " [Bloq.]"
		btn.text = "%s (%s)%s" % [ch.display_name, ch.archetype, lock_txt]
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
	_ui_layer.add_child(ov)
	_active_modal = ov

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.07, 0.86)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(bg)

	var p := PanelContainer.new()
	p.position = Vector2(68, 38)
	p.size = Vector2(344, 192)
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#161326")
	s.border_color = Color("#FBBF24")
	s.set_border_width_all(2)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", s)
	ov.add_child(p)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	p.add_child(vb)

	var hdr := HBoxContainer.new()
	var t := Label.new()
	t.text = "MELHORIAS PERMANENTES (Cristais: %d)" % int(SaveManager.profile.get("crystals", 0))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 9)
	t.add_theme_color_override("font_color", Color("#FBBF24"))
	hdr.add_child(t)
	var cb := Button.new()
	cb.text = "Fechar"
	cb.add_theme_font_size_override("font_size", 7)
	cb.pressed.connect(_clear_modal)
	hdr.add_child(cb)
	vb.add_child(hdr)

	var perks := [
		["starting_coins", "Cofre de Ouro", "+15 moedas extras ao iniciar cada run"],
		["energy_well", "Poço de Aether", "+10 Energia Máxima permanente para todos os heróis"],
		["pet_training", "Treino do Pet", "+2 dano para o mascote aliado Aether Pup"],
	]
	for pk in perks:
		var pid: String = pk[0]
		var lvl := int(SaveManager.profile["lobby_upgrades"].get(pid, 0))
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "%s (Nv.%d/5)\n%s" % [pk[1], lvl, pk[2]]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 7)
		row.add_child(lbl)

		var btn := Button.new()
		btn.add_theme_font_size_override("font_size", 7)
		if lvl < 5:
			btn.text = "Comprar (%d)" % (50 * (lvl + 1))
			btn.pressed.connect(func() -> void:
				if SaveManager.upgrade_lobby_perk(pid):
					AudioManager.play_sfx("chest_open", 0.05)
					_spawn_lobby_player()
					_open_upgrades_modal()
				else:
					AudioManager.play_sfx("empty", 0.05)
			)
		else:
			btn.text = "MÁX"
			btn.disabled = true
		row.add_child(btn)
		vb.add_child(row)

func _open_lan_modal() -> void:
	_clear_modal()
	var lan := LanLobbyModal.new()
	_ui_layer.add_child(lan)
	_active_modal = lan

func _open_settings() -> void:
	_clear_modal()
	var sm := SettingsModal.new()
	_ui_layer.add_child(sm)
	_active_modal = sm


class _LobbyStation extends Area2D:
	var _title: String = ""
	var _detail: String = ""
	var _color: Color = Color.WHITE
	var _cb: Callable

	func setup(pos: Vector2, tex_path: String, title: String, detail: String, col: Color, cb: Callable) -> void:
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
		c.radius = 22.0
		shape.shape = c
		add_child(shape)

		var spr := Sprite2D.new()
		spr.texture = SpriteFramesBuilder.load_texture(tex_path)
		add_child(spr)

		var lbl := Label.new()
		lbl.text = title.replace("[E] ", "")
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.position = Vector2(-46, -24)
		lbl.size = Vector2(92, 12)
		lbl.add_theme_font_size_override("font_size", 6)
		lbl.add_theme_color_override("font_color", col)
		lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08, 1))
		lbl.add_theme_constant_override("outline_size", 2)
		add_child(lbl)

	func get_prompt_info() -> Dictionary:
		return {"text": _title, "detail": _detail, "color": _color}

	func interact(_player: Node) -> bool:
		if _cb.is_valid():
			_cb.call()
		return true


class _TrainingDummy extends StaticBody2D:
	## Shootable/slashable dummy in the Lobby for live DPS & skill testing!
	var _spr: AnimatedSprite2D
	var _flash_t: float = 0.0

	func _ready() -> void:
		add_to_group("enemies")
		z_index = 26
		collision_layer = (1 << 3)
		collision_mask = 0
		var col := CollisionShape2D.new()
		var sh := CircleShape2D.new()
		sh.radius = 8.0
		col.shape = sh
		add_child(col)

		_spr = AnimatedSprite2D.new()
		_spr.sprite_frames = SpriteFramesBuilder.build_enemy_frames("crypt", "skeleton_acolyte", 32)
		_spr.offset = Vector2(0, -10)
		add_child(_spr)
		_spr.play(&"idle")

		var lbl := Label.new()
		lbl.text = "Alvo de Treino"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.position = Vector2(-34, -28)
		lbl.size = Vector2(68, 12)
		lbl.add_theme_font_size_override("font_size", 6)
		lbl.add_theme_color_override("font_color", Color("#FCA5A5"))
		add_child(lbl)

	func _process(delta: float) -> void:
		if _flash_t > 0.0:
			_flash_t -= delta
			_spr.modulate = Color(2.2, 2.2, 2.2) if _flash_t > 0.0 else Color.WHITE

	func apply_hit(hit: Dictionary) -> void:
		_flash_t = 0.12
		var dmg := int(hit.get("damage", 1))
		var crit := bool(hit.get("is_crit", false))
		EventBus.damage_dealt.emit(global_position, dmg, crit, Color("#FBBF24") if crit else Color.WHITE)
		AudioManager.play_sfx("crit" if crit else "hit_enemy", 0.08, -2.0)
