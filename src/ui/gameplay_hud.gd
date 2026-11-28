class_name GameplayHUD
extends CanvasLayer
## Soul Knight-inspired Pixel-Art Videogame HUD:
## - Beveled 9-slice stone & gold status plaque (HP / Armor / Energy)
## - Framed radar minimap with room-type markers & Tab expansion
## - Sleek weapon holster slots + Skill Medallion with visual cooldown wipe
## - Centered RPG interaction & weapon-comparison banner
## - Boss health crest, Pause Hex-Buff Inspector, 1-of-3 Shrine Cards, and Run Summary.

var dungeon_ref: DungeonRunController = null

var _ui_root: Control
var _hp_bar: ProgressBar
var _hp_lbl: Label
var _armor_bar: ProgressBar
var _armor_lbl: Label
var _en_bar: ProgressBar
var _en_lbl: Label
var _stage_lbl: Label
var _coins_lbl: Label

var _ally_box: VBoxContainer
var _ally_rows: Dictionary = {} # peer_id -> Dictionary

var _boss_panel: PanelContainer
var _boss_name_lbl: Label
var _boss_bar: ProgressBar

var _weapon_slots_box: HBoxContainer
var _skill_panel: PanelContainer
var _skill_icon_rect: TextureRect
var _skill_wipe_rect: ColorRect
var _skill_cd_lbl: Label

var _prompt_panel: PanelContainer
var _prompt_title: Label
var _prompt_detail: Label
var _banner_lbl: Label
var _crosshair: TextureRect
var _minimap: _MinimapDraw

var _pause_overlay: Control
var _buff_modal: Control
var _summary_modal: Control
var _toast_lbl: Label
var _local_buff_ids: Array = []
var _local_synergies: Array = []
var _local_weapons: Array = []
var _local_ammo: Array = []
var _local_active_slot: int = 0

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_hud()
	_connect_signals()

func _connect_signals() -> void:
	EventBus.player_stats_changed.connect(_on_player_stats_changed)
	EventBus.player_weapon_changed.connect(_on_player_weapon_changed)
	EventBus.player_skill_cooldown.connect(_on_skill_cooldown)
	EventBus.coins_changed.connect(func(c: int) -> void: _coins_lbl.text = "%d" % c)
	EventBus.floor_changed.connect(_on_floor_changed)
	EventBus.boss_started.connect(_on_boss_started)
	EventBus.boss_hp_changed.connect(_on_boss_hp_changed)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.room_cleared.connect(func(_id: int) -> void: show_banner("SALA LIMPA!", PixelTheme.COL_GOLD))
	EventBus.interact_prompt_changed.connect(_on_prompt_changed)
	EventBus.minimap_updated.connect(func(d: Dictionary) -> void: _minimap.update_data(d))
	EventBus.buff_selection_requested.connect(_open_buff_modal)
	EventBus.synergy_activated.connect(_on_synergy_activated)
	EventBus.run_ended.connect(_open_run_summary)
	EventBus.network_status_message.connect(_show_toast)

func _build_hud() -> void:
	_ui_root = Control.new()
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.theme = PixelTheme.get_theme()
	add_child(_ui_root)

	# 1. Top-Left Hero Status Plaque (Soul Knight compact beveled plate)
	var status_panel := PixelTheme.make_hud_plaque(Vector2(5, 5), Vector2(116, 46), 4)
	status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(status_panel)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 2)
	status_panel.add_child(sv)

	var hp_row := _make_stat_bar("res://assets/ui/icon_hp.png", "bar_hp")
	_hp_bar = hp_row["bar"]
	_hp_lbl = hp_row["lbl"]
	sv.add_child(hp_row["node"])

	var ar_row := _make_stat_bar("res://assets/ui/icon_armor.png", "bar_armor")
	_armor_bar = ar_row["bar"]
	_armor_lbl = ar_row["lbl"]
	sv.add_child(ar_row["node"])

	var en_row := _make_stat_bar("res://assets/ui/icon_energy.png", "bar_energy")
	_en_bar = en_row["bar"]
	_en_lbl = en_row["lbl"]
	sv.add_child(en_row["node"])

	# Stage badge directly beneath status plaque
	_stage_lbl = Label.new()
	_stage_lbl.position = Vector2(7, 54)
	_stage_lbl.add_theme_font_size_override("font_size", 7)
	_stage_lbl.add_theme_color_override("font_color", PixelTheme.COL_GOLD_LT)
	_ui_root.add_child(_stage_lbl)

	# Co-op Allies Panel (left side below stage label)
	_ally_box = VBoxContainer.new()
	_ally_box.position = Vector2(5, 67)
	_ally_box.custom_minimum_size = Vector2(108, 0)
	_ally_box.add_theme_constant_override("separation", 3)
	_ui_root.add_child(_ally_box)

	# 2. Top-Center Boss Health Crest
	_boss_panel = PixelTheme.make_hud_plaque(Vector2(134, 5), Vector2(212, 26), 3)
	_boss_panel.visible = false
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_boss_panel)
	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 1)
	_boss_panel.add_child(bvb)
	_boss_name_lbl = Label.new()
	_boss_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_lbl.add_theme_font_size_override("font_size", 7)
	_boss_name_lbl.add_theme_color_override("font_color", Color("#FDA4AF"))
	bvb.add_child(_boss_name_lbl)
	_boss_bar = PixelTheme.make_pixel_bar("bar_boss", 8)
	bvb.add_child(_boss_bar)

	# 3. Top-Right: Framed Coin Counter + Pause Button + Radar Minimap
	var coin_plaque := PixelTheme.make_hud_plaque(Vector2(382, 5), Vector2(68, 18), 2)
	coin_plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(coin_plaque)
	var crow := HBoxContainer.new()
	crow.alignment = BoxContainer.ALIGNMENT_CENTER
	crow.add_theme_constant_override("separation", 3)
	coin_plaque.add_child(crow)

	var c_ico := TextureRect.new()
	c_ico.texture = SpriteFramesBuilder.load_texture("res://assets/ui/icon_coin.png")
	c_ico.custom_minimum_size = Vector2(12, 12)
	c_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crow.add_child(c_ico)

	_coins_lbl = Label.new()
	_coins_lbl.text = "0"
	_coins_lbl.add_theme_font_size_override("font_size", 8)
	_coins_lbl.add_theme_color_override("font_color", PixelTheme.COL_GOLD)
	crow.add_child(_coins_lbl)

	var pause_btn := Button.new()
	pause_btn.text = "II"
	pause_btn.position = Vector2(453, 5)
	pause_btn.size = Vector2(22, 18)
	pause_btn.add_theme_font_size_override("font_size", 7)
	pause_btn.pressed.connect(toggle_pause)
	_ui_root.add_child(pause_btn)

	_minimap = _MinimapDraw.new()
	_minimap.position = Vector2(401, 26)
	_minimap.size = Vector2(74, 56)
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_minimap)

	# 4. Bottom-Right: Weapon Holster Deck + Skill Medallion
	var deck := HBoxContainer.new()
	deck.position = Vector2(244, 228)
	deck.size = Vector2(230, 36)
	deck.alignment = BoxContainer.ALIGNMENT_END
	deck.add_theme_constant_override("separation", 4)
	deck.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(deck)

	_weapon_slots_box = HBoxContainer.new()
	_weapon_slots_box.add_theme_constant_override("separation", 3)
	deck.add_child(_weapon_slots_box)

	_skill_panel = PixelTheme.make_slot_plaque(Vector2(36, 36), true)
	deck.add_child(_skill_panel)
	var sk_box := Control.new()
	sk_box.custom_minimum_size = Vector2(30, 30)
	_skill_panel.add_child(sk_box)

	_skill_icon_rect = TextureRect.new()
	_skill_icon_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_skill_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sk_box.add_child(_skill_icon_rect)

	_skill_wipe_rect = ColorRect.new()
	_skill_wipe_rect.color = Color(0.04, 0.03, 0.09, 0.72)
	_skill_wipe_rect.position = Vector2.ZERO
	_skill_wipe_rect.size = Vector2(30, 0)
	sk_box.add_child(_skill_wipe_rect)

	_skill_cd_lbl = Label.new()
	_skill_cd_lbl.text = "RMB"
	_skill_cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skill_cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_skill_cd_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_skill_cd_lbl.add_theme_font_size_override("font_size", 6)
	_skill_cd_lbl.add_theme_color_override("font_color", PixelTheme.COL_GOLD_LT)
	sk_box.add_child(_skill_cd_lbl)

	# 5. Bottom-Left Compact RPG Interaction & Weapon Comparison Card
	_prompt_panel = PanelContainer.new()
	_prompt_panel.position = Vector2(6, 226)
	_prompt_panel.custom_minimum_size = Vector2(228, 38)
	_prompt_panel.size = Vector2(228, 38)
	_prompt_panel.add_theme_stylebox_override("panel", PixelTheme.make_9slice("res://assets/ui/panel_card.png", 5, 4))
	_prompt_panel.visible = false
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_prompt_panel)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 1)
	_prompt_panel.add_child(pv)
	_prompt_title = Label.new()
	_prompt_title.add_theme_font_size_override("font_size", 7)
	pv.add_child(_prompt_title)
	_prompt_detail = Label.new()
	_prompt_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_detail.custom_minimum_size = Vector2(216, 0)
	_prompt_detail.add_theme_font_size_override("font_size", 6)
	_prompt_detail.add_theme_color_override("font_color", Color("#CBD5E1"))
	pv.add_child(_prompt_detail)

	# 6. Center Banner & Network Toast
	_banner_lbl = Label.new()
	_banner_lbl.position = Vector2(70, 82)
	_banner_lbl.size = Vector2(340, 32)
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.add_theme_font_size_override("font_size", 15)
	_banner_lbl.add_theme_color_override("font_outline_color", PixelTheme.COL_OUTLINE)
	_banner_lbl.add_theme_constant_override("outline_size", 4)
	_banner_lbl.visible = false
	_banner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_banner_lbl)

	_toast_lbl = Label.new()
	_toast_lbl.position = Vector2(90, 212)
	_toast_lbl.size = Vector2(300, 16)
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_font_size_override("font_size", 7)
	_toast_lbl.visible = false
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_toast_lbl)

	# 7. Crisp Pixel Crosshair
	_crosshair = TextureRect.new()
	_crosshair.texture = SpriteFramesBuilder.load_texture("res://assets/ui/crosshair.png")
	_crosshair.size = Vector2(16, 16)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_crosshair)

func _process(_delta: float) -> void:
	var any_modal := is_instance_valid(_pause_overlay) or is_instance_valid(_buff_modal) or is_instance_valid(_summary_modal)
	_crosshair.visible = not any_modal
	if _crosshair.visible:
		_crosshair.position = get_viewport().get_mouse_position() - Vector2(8, 8)
	_minimap.expanded = Input.is_action_pressed("minimap")
	_minimap.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if is_instance_valid(_buff_modal) or is_instance_valid(_summary_modal):
			return
		toggle_pause()
		get_viewport().set_input_as_handled()

func _make_stat_bar(icon_path: String, bar_tex: String) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	var ico := TextureRect.new()
	ico.texture = SpriteFramesBuilder.load_texture(icon_path)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.custom_minimum_size = Vector2(11, 11)
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(ico)

	var bar := PixelTheme.make_pixel_bar(bar_tex, 10)
	row.add_child(bar)

	var lbl := Label.new()
	lbl.text = "0/0"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_outline_color", PixelTheme.COL_OUTLINE)
	lbl.add_theme_constant_override("outline_size", 2)
	bar.add_child(lbl)
	return {"node": row, "bar": bar, "lbl": lbl}

func _on_player_stats_changed(pid: int, st: Dictionary) -> void:
	if pid == NetworkManager.local_peer_id():
		_hp_bar.max_value = maxi(1, int(st["max_hp"]))
		_hp_bar.value = int(st["hp"])
		_hp_lbl.text = "%d/%d" % [int(st["hp"]), int(st["max_hp"])]

		_armor_bar.max_value = maxi(1, int(st["max_armor"]))
		_armor_bar.value = int(st["armor"])
		_armor_lbl.text = "%d/%d" % [int(st["armor"]), int(st["max_armor"])]

		_en_bar.max_value = maxi(1, int(st["max_energy"]))
		_en_bar.value = int(st["energy"])
		_en_lbl.text = "%d/%d" % [int(st["energy"]), int(st["max_energy"])]

		_local_buff_ids = st.get("buffs", [])
		_local_synergies = st.get("synergies", [])
		var sk := ContentDB.get_skill(String(st.get("skill_id", "")))
		if sk != null:
			_skill_icon_rect.texture = SpriteFramesBuilder.load_texture(sk.icon_path)
	else:
		_update_ally_row(pid, st)

func _update_ally_row(pid: int, st: Dictionary) -> void:
	if not _ally_rows.has(pid):
		var p := PixelTheme.make_hud_plaque(Vector2.ZERO, Vector2(106, 26), 3)
		p.custom_minimum_size = Vector2(106, 26)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 1)
		p.add_child(vb)
		var nl := Label.new()
		nl.add_theme_font_size_override("font_size", 6)
		vb.add_child(nl)
		var hb := PixelTheme.make_pixel_bar("bar_hp", 5)
		vb.add_child(hb)
		var ab := PixelTheme.make_pixel_bar("bar_armor", 4)
		vb.add_child(ab)
		_ally_box.add_child(p)
		_ally_rows[pid] = {"panel": p, "name": nl, "hp": hb, "armor": ab}

	var r: Dictionary = _ally_rows[pid]
	var downed := bool(st.get("downed", false))
	var ping := int(NetworkManager.peers.get(pid, {}).get("ping_ms", 0))
	(r["name"] as Label).text = "%s%s · %dms" % [String(st.get("name", "Aliado")), " [CAÍDO]" if downed else "", ping]
	(r["name"] as Label).add_theme_color_override("font_color", PixelTheme.COL_RED if downed else PixelTheme.COL_CREAM)
	(r["hp"] as ProgressBar).max_value = maxi(1, int(st["max_hp"]))
	(r["hp"] as ProgressBar).value = int(st["hp"])
	(r["armor"] as ProgressBar).max_value = maxi(1, int(st["max_armor"]))
	(r["armor"] as ProgressBar).value = int(st["armor"])

func _on_player_weapon_changed(pid: int, active_idx: int, weapons: Array, ammo: Array) -> void:
	if pid != NetworkManager.local_peer_id():
		return
	_local_active_slot = active_idx
	_local_weapons = weapons.duplicate()
	_local_ammo = ammo.duplicate()
	var upg_map: Dictionary = {}
	if dungeon_ref != null and dungeon_ref.players_by_peer.has(pid):
		var lp: PlayerController = dungeon_ref.players_by_peer[pid]
		if is_instance_valid(lp):
			upg_map = lp.weapon_upgrades
	for c in _weapon_slots_box.get_children():
		c.queue_free()
	for i in weapons.size():
		var wd := ContentDB.get_weapon(String(weapons[i]))
		if wd == null:
			continue
		var is_act := (i == active_idx)
		var upg_lvl := int(upg_map.get(wd.id, 0))
		var slot := PixelTheme.make_slot_plaque(Vector2(54, 36), is_act)
		slot.modulate.a = 1.0 if is_act else 0.72
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 0)
		slot.add_child(vb)

		var ico := TextureRect.new()
		ico.texture = SpriteFramesBuilder.get_weapon_icon_texture(wd)
		ico.custom_minimum_size = Vector2(48, 18)
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		vb.add_child(ico)

		var info := Label.new()
		var ammo_txt := "%d/%d" % [int(ammo[i]), wd.magazine_size] if wd.magazine_size > 0 else "∞"
		var upg_txt := "+%d " % upg_lvl if upg_lvl > 0 else ""
		info.text = "%s%s·E%d" % [upg_txt, ammo_txt, wd.energy_cost]
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info.add_theme_font_size_override("font_size", 6)
		info.add_theme_color_override("font_color", WeaponData.rarity_color(wd.rarity) if is_act else PixelTheme.COL_MUTED)
		vb.add_child(info)
		_weapon_slots_box.add_child(slot)

func _on_skill_cooldown(pid: int, rem: float, total: float) -> void:
	if pid != NetworkManager.local_peer_id():
		return
	if rem > 0.05:
		var frac := clampf(rem / maxf(0.1, total), 0.0, 1.0)
		_skill_cd_lbl.text = "%.1fs" % rem
		_skill_cd_lbl.add_theme_color_override("font_color", Color("#FCA5A5"))
		_skill_wipe_rect.size = Vector2(30, 30.0 * frac)
		_skill_panel.add_theme_stylebox_override("panel", PixelTheme.make_9slice("res://assets/ui/slot_normal.png", 4, 2))
	else:
		_skill_cd_lbl.text = "RMB"
		_skill_cd_lbl.add_theme_color_override("font_color", PixelTheme.COL_GOLD_LT)
		_skill_wipe_rect.size = Vector2(30, 0)
		_skill_panel.add_theme_stylebox_override("panel", PixelTheme.make_9slice("res://assets/ui/slot_active.png", 4, 2))

func _on_floor_changed(_w: int, _f: int, bname: String) -> void:
	var st_lbl := GameManager.stage_label()
	_stage_lbl.text = "%s · %s" % [st_lbl, bname]
	_boss_panel.visible = false
	show_banner("%s  %s" % [st_lbl, bname.to_upper()], PixelTheme.COL_CYAN)

func _on_boss_started(bname: String, max_hp: int) -> void:
	_boss_panel.visible = true
	_boss_name_lbl.text = "★ %s · FASE 1 ★" % bname.to_upper()
	_boss_bar.max_value = max_hp
	_boss_bar.value = max_hp
	show_banner("CHEFE: " + bname.to_upper(), PixelTheme.COL_RED)

func _on_boss_hp_changed(cur: int, max_hp: int, phase: int) -> void:
	_boss_bar.max_value = maxi(1, max_hp)
	_boss_bar.value = maxi(0, cur)
	var clean := _boss_name_lbl.text.replace("★ ", "").replace(" ★", "").split(" · ")[0]
	_boss_name_lbl.text = "★ %s · FASE %d ★" % [clean, phase]

func _on_boss_defeated(bname: String) -> void:
	_boss_panel.visible = false
	show_banner("%s DERROTADO!" % bname.to_upper(), PixelTheme.COL_GOLD)

func _on_prompt_changed(vis: bool, text: String, detail: String, accent: Color) -> void:
	_prompt_panel.visible = vis and text != ""
	if _prompt_panel.visible:
		_prompt_title.text = text
		_prompt_title.add_theme_color_override("font_color", accent)
		_prompt_detail.text = detail
		_prompt_panel.reset_size()

func _on_synergy_activated(pid: int, sname: String, _desc: String) -> void:
	if pid == NetworkManager.local_peer_id():
		show_banner("SINERGIA: " + sname.to_upper(), PixelTheme.COL_PURPLE)

func show_banner(text: String, col: Color) -> void:
	_banner_lbl.text = text
	_banner_lbl.add_theme_color_override("font_color", col)
	_banner_lbl.visible = true
	_banner_lbl.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.2)
	tw.tween_property(_banner_lbl, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func() -> void: _banner_lbl.visible = false)

func _show_toast(msg: String, is_err: bool) -> void:
	_toast_lbl.text = msg
	_toast_lbl.add_theme_color_override("font_color", PixelTheme.COL_RED if is_err else PixelTheme.COL_CYAN)
	_toast_lbl.visible = true
	_toast_lbl.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.5)
	tw.tween_property(_toast_lbl, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func() -> void: _toast_lbl.visible = false)

# --- Pause Overlay (with Equipped Arsenal Inspector, Hex-Buff Inspector & Hitbox Debug Toggle) ---
func toggle_pause() -> void:
	if is_instance_valid(_pause_overlay):
		_pause_overlay.queue_free()
		_pause_overlay = null
		if not NetworkManager.is_multiplayer_active():
			get_tree().paused = false
		return

	if not NetworkManager.is_multiplayer_active():
		get_tree().paused = true

	var ov := Control.new()
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.theme = PixelTheme.get_theme()
	_ui_root.add_child(ov)
	_pause_overlay = ov

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.07, 0.82)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(bg)

	var p := PixelTheme.make_window_plaque(Vector2(44, 14), Vector2(392, 242), 7)
	ov.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	p.add_child(vb)

	var title := Label.new()
	title.text = "PAUSA · ANDAR %s (%s)" % [GameManager.stage_label(), GameManager.difficulty.to_upper()]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", PixelTheme.COL_GOLD)
	vb.add_child(title)

	var desc_lbl := Label.new()
	desc_lbl.text = "Clique em uma arma equipada ou emblema de bênção para inspecionar todos os atributos."
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.custom_minimum_size = Vector2(360, 36)
	desc_lbl.add_theme_font_size_override("font_size", 6)
	desc_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))

	# Equipped Arsenal Row
	var w_hdr := Label.new()
	w_hdr.text = "ARSENAL EQUIPADO ([G] LARGAR ARMA ATUAL)"
	w_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	w_hdr.add_theme_font_size_override("font_size", 7)
	w_hdr.add_theme_color_override("font_color", PixelTheme.COL_GOLD_LT)
	vb.add_child(w_hdr)

	var w_row := HBoxContainer.new()
	w_row.alignment = BoxContainer.ALIGNMENT_CENTER
	w_row.add_theme_constant_override("separation", 6)
	var upg_map: Dictionary = {}
	var lpid := NetworkManager.local_peer_id()
	if dungeon_ref != null and dungeon_ref.players_by_peer.has(lpid):
		var lp: PlayerController = dungeon_ref.players_by_peer[lpid]
		if is_instance_valid(lp):
			upg_map = lp.weapon_upgrades

	for i in _local_weapons.size():
		var wd := ContentDB.get_weapon(String(_local_weapons[i]))
		if wd == null:
			continue
		var upg_lvl := int(upg_map.get(wd.id, 0))
		var upg_mult := 1.0 + 0.18 * float(upg_lvl)
		var w_btn := Button.new()
		w_btn.icon = SpriteFramesBuilder.get_weapon_icon_texture(wd)
		w_btn.text = "%s%s" % [wd.display_name, (" +%d" % upg_lvl) if upg_lvl > 0 else ""]
		w_btn.custom_minimum_size = Vector2(112, 24)
		w_btn.add_theme_font_size_override("font_size", 6)
		w_btn.add_theme_color_override("font_color", WeaponData.rarity_color(wd.rarity))
		var show_wd := func() -> void:
			var tags := ", ".join(wd.mechanic_tags())
			var m_str := (" | Mecânicas: " + tags) if tags != "" else ""
			desc_lbl.text = "%s [%s · %s · %s] — Dano %d | DPS %.0f | Cad %.1f/s | Energia %d | Crit %d%%%s\n%s" % [
				wd.display_name + ((" +%d" % upg_lvl) if upg_lvl > 0 else ""),
				WeaponData.rarity_name(wd.rarity),
				wd.subfamily if wd.subfamily != "" else WeaponData.category_name(wd.category),
				WeaponData.element_name(wd.element),
				int(round(float(wd.damage) * upg_mult)),
				wd.estimate_dps() * upg_mult,
				wd.fire_rate,
				wd.energy_cost,
				int(round(wd.crit_chance * 100.0)),
				m_str,
				wd.description,
			]
		w_btn.pressed.connect(func() -> void:
			show_wd.call()
			AudioManager.play_ui()
		)
		if i == _local_active_slot:
			show_wd.call()
		w_row.add_child(w_btn)
	vb.add_child(w_row)

	var b_hdr := Label.new()
	b_hdr.text = "RELÍQUIAS E SINERGIAS ATIVAS"
	b_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_hdr.add_theme_font_size_override("font_size", 7)
	b_hdr.add_theme_color_override("font_color", PixelTheme.COL_CYAN)
	vb.add_child(b_hdr)

	var buff_row := HFlowContainer.new()
	buff_row.alignment = FlowContainer.ALIGNMENT_CENTER
	buff_row.custom_minimum_size = Vector2(0, 24)
	for bid in _local_buff_ids:
		var bd := ContentDB.get_buff(String(bid))
		if bd == null:
			continue
		var bt := TextureButton.new()
		bt.texture_normal = SpriteFramesBuilder.load_texture(bd.icon_path)
		bt.custom_minimum_size = Vector2(22, 22)
		bt.pressed.connect(func() -> void:
			desc_lbl.text = "%s (%s): %s" % [bd.display_name, bd.category, bd.description]
			AudioManager.play_ui()
		)
		buff_row.add_child(bt)
	vb.add_child(buff_row)
	vb.add_child(desc_lbl)

	if not _local_synergies.is_empty():
		var syn_names: PackedStringArray = PackedStringArray()
		for s in _local_synergies:
			syn_names.append(String(s["name"]))
		var sl := Label.new()
		sl.text = "Sinergias Ativas: " + ", ".join(syn_names)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.add_theme_font_size_override("font_size", 6)
		sl.add_theme_color_override("font_color", PixelTheme.COL_PURPLE)
		vb.add_child(sl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 6)
	vb.add_child(btns)

	var b_cont := Button.new()
	b_cont.text = "Continuar"
	b_cont.custom_minimum_size = Vector2(78, 22)
	b_cont.pressed.connect(toggle_pause)
	btns.add_child(b_cont)

	var b_dbg := Button.new()
	b_dbg.text = "Hitboxes: ON" if CombatDebugOverlay.enabled else "Hitboxes [F3]"
	b_dbg.custom_minimum_size = Vector2(92, 22)
	b_dbg.pressed.connect(func() -> void:
		var on := CombatDebugOverlay.toggle()
		b_dbg.text = "Hitboxes: ON" if on else "Hitboxes [F3]"
		AudioManager.play_ui()
	)
	btns.add_child(b_dbg)

	var b_cfg := Button.new()
	b_cfg.text = "Config"
	b_cfg.custom_minimum_size = Vector2(72, 22)
	b_cfg.pressed.connect(func() -> void: ov.add_child(SettingsModal.new()))
	btns.add_child(b_cfg)

	var b_lob := Button.new()
	b_lob.text = "Santuário"
	b_lob.custom_minimum_size = Vector2(88, 22)
	b_lob.pressed.connect(_exit_to_lobby)
	btns.add_child(b_lob)

func _exit_to_lobby() -> void:
	NetworkManager.leave_session()
	GameManager.go_to_lobby()

# --- Buff Selection Modal (1 of 3 between floors) ---
func _open_buff_modal(buff_ids: Array) -> void:
	if is_instance_valid(_buff_modal):
		_buff_modal.queue_free()
	var ov := Control.new()
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.theme = PixelTheme.get_theme()
	_ui_root.add_child(ov)
	_buff_modal = ov

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.07, 0.86)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(bg)

	var title := Label.new()
	title.text = "ESCOLHA UMA BÊNÇÃO DE AETHER PARA O PRÓXIMO ANDAR"
	title.position = Vector2(30, 20)
	title.size = Vector2(420, 18)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", PixelTheme.COL_GOLD)
	ov.add_child(title)

	var row := HBoxContainer.new()
	row.position = Vector2(20, 48)
	row.size = Vector2(440, 178)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	ov.add_child(row)

	for bid_var in buff_ids:
		var bd := ContentDB.get_buff(String(bid_var))
		if bd == null:
			continue
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(138, 172)
		card.add_theme_stylebox_override("panel", PixelTheme.make_9slice("res://assets/ui/panel_card.png", 5, 6))
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)

		var ico := TextureRect.new()
		ico.texture = SpriteFramesBuilder.load_texture(bd.icon_path)
		ico.custom_minimum_size = Vector2(36, 36)
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		vb.add_child(ico)

		var nm := Label.new()
		nm.text = bd.display_name
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.add_theme_font_size_override("font_size", 8)
		nm.add_theme_color_override("font_color", WeaponData.rarity_color(bd.rarity))
		vb.add_child(nm)

		var tag := Label.new()
		tag.text = "%s · [%s]" % [bd.category, bd.synergy_tag]
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.add_theme_font_size_override("font_size", 6)
		tag.add_theme_color_override("font_color", PixelTheme.COL_MUTED)
		vb.add_child(tag)

		var desc := Label.new()
		desc.text = bd.description
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc.add_theme_font_size_override("font_size", 7)
		vb.add_child(desc)

		var pick_btn := Button.new()
		pick_btn.text = "Escolher Bênção"
		pick_btn.custom_minimum_size = Vector2(0, 22)
		var chosen_id := bd.id
		pick_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("chest_open", 0.05)
			ov.queue_free()
			_buff_modal = null
			if dungeon_ref != null:
				dungeon_ref.submit_local_buff_choice(chosen_id)
		)
		vb.add_child(pick_btn)
		row.add_child(card)

# --- End of Run Summary (Victory / Defeat) ---
func _open_run_summary(victory: bool, summary: Dictionary) -> void:
	if is_instance_valid(_summary_modal):
		return
	if not NetworkManager.is_multiplayer_active():
		get_tree().paused = true
	var ov := Control.new()
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.theme = PixelTheme.get_theme()
	_ui_root.add_child(ov)
	_summary_modal = ov

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.07, 0.88)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(bg)

	var p := PixelTheme.make_window_plaque(Vector2(66, 26), Vector2(348, 216), 8)
	ov.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	p.add_child(vb)

	var t := Label.new()
	var defeat_txt := "EQUIPE DERROTADA" if NetworkManager.is_multiplayer_active() else "FIM DA EXPEDIÇÃO"
	t.text = "★ VITÓRIA SOBRE O ABISMO! ★" if victory else defeat_txt
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 12)
	t.add_theme_color_override("font_color", PixelTheme.COL_GOLD if victory else PixelTheme.COL_RED)
	vb.add_child(t)

	var stats_lbl := Label.new()
	stats_lbl.text = "Andar Alcançado: %s (%s)\nInimigos Derrotados: %d\nChefes Derrotados: %d\nMoedas Coletadas: %dG\nCristais de Aether: +%d\nTempo de Jogo: %ds" % [
		String(summary.get("stage", "1-1")),
		String(summary.get("difficulty", "normal")).capitalize(),
		int(summary.get("kills", 0)),
		int(summary.get("bosses", 0)),
		int(summary.get("coins", 0)),
		int(summary.get("crystals", 0)),
		int(summary.get("duration_s", 0)),
	]
	stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_lbl.add_theme_font_size_override("font_size", 8)
	vb.add_child(stats_lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	vb.add_child(row)

	var lobby_btn := Button.new()
	lobby_btn.text = "Santuário"
	lobby_btn.custom_minimum_size = Vector2(94, 22)
	lobby_btn.pressed.connect(func() -> void:
		NetworkManager.leave_session()
		GameManager.go_to_lobby()
	)
	row.add_child(lobby_btn)

	if NetworkManager.is_host():
		if victory and dungeon_ref != null:
			var loop_btn := Button.new()
			loop_btn.text = "Ciclo Abissal +%d ▶" % (GameManager.loop_cycle + 1)
			loop_btn.custom_minimum_size = Vector2(124, 22)
			loop_btn.pressed.connect(func() -> void:
				AudioManager.play_sfx("portal", 0.05)
				ov.queue_free()
				_summary_modal = null
				get_tree().paused = false
				dungeon_ref.continue_endless_from_summary()
			)
			row.add_child(loop_btn)

		var retry_btn := Button.new()
		retry_btn.text = "Nova Partida"
		retry_btn.custom_minimum_size = Vector2(98, 22)
		retry_btn.pressed.connect(func() -> void:
			NetworkManager.host_start_match(int(Time.get_unix_time_from_system()) ^ randi())
		)
		row.add_child(retry_btn)


class _MinimapDraw extends Control:
	var data: Dictionary = {}
	var expanded: bool = false
	var _frame_sb: StyleBoxTexture = null

	func update_data(d: Dictionary) -> void:
		data = d
		queue_redraw()

	func _draw() -> void:
		if _frame_sb == null:
			_frame_sb = PixelTheme.make_9slice("res://assets/ui/panel_hud.png", 5, 3)
		var box_sz := Vector2(134, 104) if expanded else size
		var origin_off := Vector2(-60, 0) if expanded else Vector2.ZERO
		var rbox := Rect2(origin_off, box_sz)
		draw_style_box(_frame_sb, rbox)

		var rooms: Array = data.get("rooms", [])
		if rooms.is_empty():
			return
		var cur_id := int(data.get("current_id", 0))
		var cur_grid := Vector2i.ZERO
		var by_id := {}
		for r in rooms:
			by_id[int(r["id"])] = r
			if int(r["id"]) == cur_id:
				cur_grid = Vector2i(r["grid"])

		var center := origin_off + box_sz * 0.5
		var step := 15.0 if expanded else 11.0
		var rsz := Vector2(10, 8) if expanded else Vector2(7, 6)

		for r in rooms:
			if not bool(r["visible"]):
				continue
			var p1 := center + Vector2(Vector2i(r["grid"]) - cur_grid) * step
			for nid in r["neighbors"]:
				var nb: Dictionary = by_id.get(int(nid), {})
				if not nb.is_empty() and bool(nb["visible"]):
					var p2 := center + Vector2(Vector2i(nb["grid"]) - cur_grid) * step
					draw_line(p1, p2, Color(0.55, 0.62, 0.80, 0.85), 1.5)

		for r in rooms:
			if not bool(r["visible"]):
				continue
			var pos := center + Vector2(Vector2i(r["grid"]) - cur_grid) * step - rsz * 0.5
			var col := Color("#64748B")
			match String(r["type"]):
				"START": col = Color("#4ADE80")
				"TREASURE": col = Color("#FBBF24")
				"SHOP": col = Color("#38BDF8")
				"REST": col = Color("#2DD4BF")
				"NPC", "SPECIAL", "EVENT": col = Color("#C084FC")
				"CHALLENGE": col = Color("#F43F5E")
				"TRAP": col = Color("#F97316")
				"SECRET": col = Color("#E879F9")
				"PORTAL": col = Color("#22D3EE")
				"BOSS": col = Color("#EF4444")
				_: col = Color("#94A3B8") if bool(r["cleared"]) else Color("#475569")
			if not bool(r["visited"]):
				col = col.darkened(0.42)
			draw_rect(Rect2(pos, rsz), Color(0.06, 0.04, 0.12, 1.0), true)
			draw_rect(Rect2(pos + Vector2(1, 1), rsz - Vector2(2, 2)), col, true)
			if int(r["id"]) == cur_id:
				draw_rect(Rect2(pos - Vector2(1, 1), rsz + Vector2(2, 2)), Color.WHITE, false, 1.0)
