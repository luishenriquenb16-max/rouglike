class_name GameplayHUD
extends CanvasLayer
## Full PC Gameplay HUD faithful to Soul Knight's visual clarity + Multiplayer Ally Panel,
## Live Graph Minimap, Weapon Deck, Pause Buff Inspector, Buff Selection Modal, and Run Summary.

var dungeon_ref: DungeonRunController = null

var _hp_bar: ProgressBar
var _hp_lbl: Label
var _armor_bar: ProgressBar
var _armor_lbl: Label
var _en_bar: ProgressBar
var _en_lbl: Label
var _stage_lbl: Label
var _coins_lbl: Label

var _ally_box: VBoxContainer
var _ally_rows: Dictionary = {} # peer_id -> Dictionary of labels/bars

var _boss_box: VBoxContainer
var _boss_name_lbl: Label
var _boss_bar: ProgressBar

var _weapon_slots_box: HBoxContainer
var _skill_icon_rect: TextureRect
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
	EventBus.room_cleared.connect(func(_id: int) -> void: show_banner("CLEAR!", Color("#FBBF24")))
	EventBus.interact_prompt_changed.connect(_on_prompt_changed)
	EventBus.minimap_updated.connect(func(d: Dictionary) -> void: _minimap.update_data(d))
	EventBus.buff_selection_requested.connect(_open_buff_modal)
	EventBus.synergy_activated.connect(_on_synergy_activated)
	EventBus.run_ended.connect(_open_run_summary)
	EventBus.network_status_message.connect(_show_toast)

func _build_hud() -> void:
	# 1. Top-Left Status Panel (HP / Armor / Energy)
	var status_panel := _make_panel(Vector2(6, 6), Vector2(114, 46), Color("#475569"))
	add_child(status_panel)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 2)
	status_panel.add_child(sv)

	var hp_row := _make_stat_bar("res://assets/ui/icon_hp.png", Color("#EF4444"))
	_hp_bar = hp_row["bar"]
	_hp_lbl = hp_row["lbl"]
	sv.add_child(hp_row["node"])

	var ar_row := _make_stat_bar("res://assets/ui/icon_armor.png", Color("#94A3B8"))
	_armor_bar = ar_row["bar"]
	_armor_lbl = ar_row["lbl"]
	sv.add_child(ar_row["node"])

	var en_row := _make_stat_bar("res://assets/ui/icon_energy.png", Color("#38BDF8"))
	_en_bar = en_row["bar"]
	_en_lbl = en_row["lbl"]
	sv.add_child(en_row["node"])

	# Stage subtitle under status panel
	_stage_lbl = Label.new()
	_stage_lbl.position = Vector2(8, 54)
	_stage_lbl.add_theme_font_size_override("font_size", 7)
	_stage_lbl.add_theme_color_override("font_color", Color("#CBD5E1"))
	_stage_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08, 1))
	_stage_lbl.add_theme_constant_override("outline_size", 2)
	add_child(_stage_lbl)

	# Co-op Allies Panel (left side below stage label)
	_ally_box = VBoxContainer.new()
	_ally_box.position = Vector2(6, 68)
	_ally_box.custom_minimum_size = Vector2(106, 0)
	_ally_box.add_theme_constant_override("separation", 3)
	add_child(_ally_box)

	# 2. Top-Center Boss HP Bar
	_boss_box = VBoxContainer.new()
	_boss_box.position = Vector2(138, 6)
	_boss_box.size = Vector2(204, 24)
	_boss_box.visible = false
	add_child(_boss_box)
	_boss_name_lbl = Label.new()
	_boss_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_lbl.add_theme_font_size_override("font_size", 8)
	_boss_name_lbl.add_theme_color_override("font_color", Color("#FCA5A5"))
	_boss_name_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08, 1))
	_boss_name_lbl.add_theme_constant_override("outline_size", 2)
	_boss_box.add_child(_boss_name_lbl)
	_boss_bar = _styled_bar(Color("#DC2626"), 8)
	_boss_box.add_child(_boss_bar)

	# 3. Top-Right: Coins + Pause Button + Minimap
	var tr_row := HBoxContainer.new()
	tr_row.position = Vector2(382, 6)
	tr_row.size = Vector2(92, 18)
	tr_row.alignment = BoxContainer.ALIGNMENT_END
	tr_row.add_theme_constant_override("separation", 4)
	add_child(tr_row)

	var c_ico := TextureRect.new()
	c_ico.texture = SpriteFramesBuilder.load_texture("res://assets/ui/icon_coin.png")
	c_ico.custom_minimum_size = Vector2(12, 12)
	c_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr_row.add_child(c_ico)

	_coins_lbl = Label.new()
	_coins_lbl.text = "0"
	_coins_lbl.add_theme_font_size_override("font_size", 8)
	_coins_lbl.add_theme_color_override("font_color", Color("#FBBF24"))
	_coins_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08, 1))
	_coins_lbl.add_theme_constant_override("outline_size", 2)
	tr_row.add_child(_coins_lbl)

	var pause_btn := Button.new()
	pause_btn.text = "||"
	pause_btn.custom_minimum_size = Vector2(20, 16)
	pause_btn.add_theme_font_size_override("font_size", 7)
	pause_btn.pressed.connect(toggle_pause)
	tr_row.add_child(pause_btn)

	_minimap = _MinimapDraw.new()
	_minimap.position = Vector2(404, 26)
	_minimap.size = Vector2(70, 56)
	add_child(_minimap)

	# 4. Bottom-Right: Weapon Slots + Skill Button Indicator
	var deck := HBoxContainer.new()
	deck.position = Vector2(276, 228)
	deck.size = Vector2(198, 36)
	deck.alignment = BoxContainer.ALIGNMENT_END
	deck.add_theme_constant_override("separation", 4)
	add_child(deck)

	_weapon_slots_box = HBoxContainer.new()
	_weapon_slots_box.add_theme_constant_override("separation", 3)
	deck.add_child(_weapon_slots_box)

	var sk_panel := _make_panel(Vector2.ZERO, Vector2(36, 36), Color("#38BDF8"))
	sk_panel.custom_minimum_size = Vector2(36, 36)
	deck.add_child(sk_panel)
	var sk_box := Control.new()
	sk_box.custom_minimum_size = Vector2(30, 30)
	sk_panel.add_child(sk_box)
	_skill_icon_rect = TextureRect.new()
	_skill_icon_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_skill_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sk_box.add_child(_skill_icon_rect)
	_skill_cd_lbl = Label.new()
	_skill_cd_lbl.text = "RMB"
	_skill_cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skill_cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_skill_cd_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_skill_cd_lbl.add_theme_font_size_override("font_size", 7)
	_skill_cd_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08, 1))
	_skill_cd_lbl.add_theme_constant_override("outline_size", 2)
	sk_box.add_child(_skill_cd_lbl)

	# 5. Bottom-Left Interaction Prompt & Weapon Comparison Card
	_prompt_panel = _make_panel(Vector2(6, 232), Vector2(256, 32), Color("#FBBF24"))
	_prompt_panel.visible = false
	add_child(_prompt_panel)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 1)
	_prompt_panel.add_child(pv)
	_prompt_title = Label.new()
	_prompt_title.add_theme_font_size_override("font_size", 8)
	pv.add_child(_prompt_title)
	_prompt_detail = Label.new()
	_prompt_detail.add_theme_font_size_override("font_size", 6)
	_prompt_detail.add_theme_color_override("font_color", Color("#CBD5E1"))
	pv.add_child(_prompt_detail)

	# 6. Center Banner ("CLEAR!", "FASE 2", etc.) + Network Toast
	_banner_lbl = Label.new()
	_banner_lbl.position = Vector2(90, 86)
	_banner_lbl.size = Vector2(300, 32)
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.add_theme_font_size_override("font_size", 18)
	_banner_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.08, 1))
	_banner_lbl.add_theme_constant_override("outline_size", 4)
	_banner_lbl.visible = false
	add_child(_banner_lbl)

	_toast_lbl = Label.new()
	_toast_lbl.position = Vector2(110, 212)
	_toast_lbl.size = Vector2(260, 16)
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_font_size_override("font_size", 7)
	_toast_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.08, 1))
	_toast_lbl.add_theme_constant_override("outline_size", 2)
	_toast_lbl.visible = false
	add_child(_toast_lbl)

	# 7. Crisp Pixel Crosshair following mouse
	_crosshair = TextureRect.new()
	_crosshair.texture = SpriteFramesBuilder.load_texture("res://assets/ui/crosshair.png")
	_crosshair.size = Vector2(16, 16)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_crosshair)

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

func _make_panel(pos: Vector2, sz: Vector2, border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.position = pos
	p.size = sz
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.07, 0.14, 0.86)
	st.border_color = border
	st.set_border_width_all(1)
	st.set_corner_radius_all(3)
	st.set_content_margin_all(3)
	p.add_theme_stylebox_override("panel", st)
	return p

func _styled_bar(col: Color, h: int = 10) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.14, 0.12, 0.22, 0.95)
	bg.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(2)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fill)
	return b

func _make_stat_bar(icon_path: String, col: Color) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	var ico := TextureRect.new()
	ico.texture = SpriteFramesBuilder.load_texture(icon_path)
	ico.custom_minimum_size = Vector2(10, 10)
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(ico)

	var bar := _styled_bar(col, 10)
	row.add_child(bar)

	var lbl := Label.new()
	lbl.text = "0/0"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.08, 1))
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
		var p := _make_panel(Vector2.ZERO, Vector2(102, 24), Color("#38BDF8"))
		p.custom_minimum_size = Vector2(102, 24)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 1)
		p.add_child(vb)
		var nl := Label.new()
		nl.add_theme_font_size_override("font_size", 6)
		vb.add_child(nl)
		var hb := _styled_bar(Color("#EF4444"), 4)
		vb.add_child(hb)
		var ab := _styled_bar(Color("#94A3B8"), 3)
		vb.add_child(ab)
		_ally_box.add_child(p)
		_ally_rows[pid] = {"panel": p, "name": nl, "hp": hb, "armor": ab}

	var r: Dictionary = _ally_rows[pid]
	var downed := bool(st.get("downed", false))
	var ping := int(NetworkManager.peers.get(pid, {}).get("ping_ms", 0))
	(r["name"] as Label).text = "%s%s (%dms)" % [String(st.get("name", "Aliado")), " [CAÍDO!]" if downed else "", ping]
	(r["name"] as Label).add_theme_color_override("font_color", Color("#F43F5E") if downed else Color("#E2E8F0"))
	(r["hp"] as ProgressBar).max_value = maxi(1, int(st["max_hp"]))
	(r["hp"] as ProgressBar).value = int(st["hp"])
	(r["armor"] as ProgressBar).max_value = maxi(1, int(st["max_armor"]))
	(r["armor"] as ProgressBar).value = int(st["armor"])

func _on_player_weapon_changed(pid: int, active_idx: int, weapons: Array, ammo: Array) -> void:
	if pid != NetworkManager.local_peer_id():
		return
	for c in _weapon_slots_box.get_children():
		c.queue_free()
	for i in weapons.size():
		var wd := ContentDB.get_weapon(String(weapons[i]))
		if wd == null:
			continue
		var is_act := (i == active_idx)
		var slot := _make_panel(Vector2.ZERO, Vector2(50, 36), WeaponData.rarity_color(wd.rarity) if is_act else Color("#334155"))
		slot.custom_minimum_size = Vector2(50, 36)
		slot.modulate.a = 1.0 if is_act else 0.65
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 0)
		slot.add_child(vb)

		var ico := TextureRect.new()
		var is_tall := wd.category in [WeaponData.Category.MELEE, WeaponData.Category.MAGIC]
		ico.texture = SpriteFramesBuilder.get_frame_texture(wd.sprite_path, 0, 32, 32 if is_tall else 16)
		ico.custom_minimum_size = Vector2(42, 18)
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		vb.add_child(ico)

		var info := Label.new()
		var ammo_txt := "%d/%d" % [int(ammo[i]), wd.magazine_size] if wd.magazine_size > 0 else "∞"
		info.text = "%s · E%d" % [ammo_txt, wd.energy_cost]
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info.add_theme_font_size_override("font_size", 6)
		info.add_theme_color_override("font_color", Color("#E2E8F0"))
		vb.add_child(info)
		_weapon_slots_box.add_child(slot)

func _on_skill_cooldown(pid: int, rem: float, _total: float) -> void:
	if pid != NetworkManager.local_peer_id():
		return
	if rem > 0.05:
		_skill_cd_lbl.text = "%.1fs" % rem
		_skill_icon_rect.modulate = Color(0.45, 0.45, 0.55)
	else:
		_skill_cd_lbl.text = "RMB"
		_skill_icon_rect.modulate = Color.WHITE

func _on_floor_changed(w: int, f: int, bname: String) -> void:
	_stage_lbl.text = "%d-%d · %s" % [w, f, bname]
	_boss_box.visible = false
	show_banner("%d-%d  %s" % [w, f, bname.to_upper()], Color("#38BDF8"))

func _on_boss_started(bname: String, max_hp: int) -> void:
	_boss_box.visible = true
	_boss_name_lbl.text = "%s · FASE 1" % bname.to_upper()
	_boss_bar.max_value = max_hp
	_boss_bar.value = max_hp
	show_banner("CHEFE: " + bname.to_upper(), Color("#FF2A4B"))

func _on_boss_hp_changed(cur: int, max_hp: int, phase: int) -> void:
	_boss_bar.max_value = maxi(1, max_hp)
	_boss_bar.value = maxi(0, cur)
	var base := _boss_name_lbl.text.split(" · ")[0]
	_boss_name_lbl.text = "%s · FASE %d" % [base, phase]

func _on_boss_defeated(bname: String) -> void:
	_boss_box.visible = false
	show_banner("%s DERROTADO!" % bname.to_upper(), Color("#FBBF24"))

func _on_prompt_changed(vis: bool, text: String, detail: String, accent: Color) -> void:
	_prompt_panel.visible = vis and text != ""
	if _prompt_panel.visible:
		_prompt_title.text = text
		_prompt_title.add_theme_color_override("font_color", accent)
		_prompt_detail.text = detail

func _on_synergy_activated(pid: int, sname: String, _desc: String) -> void:
	if pid == NetworkManager.local_peer_id():
		show_banner("SINERGIA: " + sname.to_upper(), Color("#C084FC"))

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
	_toast_lbl.add_theme_color_override("font_color", Color("#F43F5E") if is_err else Color("#38BDF8"))
	_toast_lbl.visible = true
	_toast_lbl.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.5)
	tw.tween_property(_toast_lbl, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func() -> void: _toast_lbl.visible = false)

# --- Pause Overlay (with clickable Hexagonal Buff Inspector faithful to video 01:19-01:20!) ---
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
	add_child(ov)
	_pause_overlay = ov

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.07, 0.78)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(bg)

	var p := _make_panel(Vector2(70, 26), Vector2(340, 218), Color("#EF4444"))
	ov.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	p.add_child(vb)

	var title := Label.new()
	title.text = "PAUSA · %s" % GameManager.stage_label()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", Color("#F87171"))
	vb.add_child(title)

	var b_hdr := Label.new()
	b_hdr.text = "BUFFS E SINERGIAS ATIVAS (CLIQUE PARA INSPECIONAR)"
	b_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_hdr.add_theme_font_size_override("font_size", 7)
	b_hdr.add_theme_color_override("font_color", Color("#FBBF24"))
	vb.add_child(b_hdr)

	var desc_lbl := Label.new()
	desc_lbl.text = "Nenhum buff coletado ainda — avance pelo portal para escolher melhorias!" if _local_buff_ids.is_empty() else "Clique em um ícone acima para ver detalhes do buff."
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.custom_minimum_size = Vector2(300, 26)
	desc_lbl.add_theme_font_size_override("font_size", 7)
	desc_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))

	var buff_row := HFlowContainer.new()
	buff_row.alignment = FlowContainer.ALIGNMENT_CENTER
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
		sl.text = "Sinergias: " + ", ".join(syn_names)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.add_theme_font_size_override("font_size", 7)
		sl.add_theme_color_override("font_color", Color("#C084FC"))
		vb.add_child(sl)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 8)
	vb.add_child(btns)

	var b_cont := Button.new()
	b_cont.text = "Continuar"
	b_cont.add_theme_font_size_override("font_size", 8)
	b_cont.pressed.connect(toggle_pause)
	btns.add_child(b_cont)

	var b_cfg := Button.new()
	b_cfg.text = "Configurações"
	b_cfg.add_theme_font_size_override("font_size", 8)
	b_cfg.pressed.connect(func() -> void: ov.add_child(SettingsModal.new()))
	btns.add_child(b_cfg)

	var b_lob := Button.new()
	b_lob.text = "Voltar ao Lobby"
	b_lob.add_theme_font_size_override("font_size", 8)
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
	add_child(ov)
	_buff_modal = ov

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.07, 0.85)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(bg)

	var title := Label.new()
	title.text = "ESCOLHA UMA MELHORIA PARA O PRÓXIMO ANDAR"
	title.position = Vector2(40, 26)
	title.size = Vector2(400, 18)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color("#FBBF24"))
	ov.add_child(title)

	var row := HBoxContainer.new()
	row.position = Vector2(24, 58)
	row.size = Vector2(432, 164)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	ov.add_child(row)

	for bid_var in buff_ids:
		var bd := ContentDB.get_buff(String(bid_var))
		if bd == null:
			continue
		var card := _make_panel(Vector2.ZERO, Vector2(134, 156), WeaponData.rarity_color(bd.rarity))
		card.custom_minimum_size = Vector2(134, 156)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)
		card.add_child(vb)

		var ico := TextureRect.new()
		ico.texture = SpriteFramesBuilder.load_texture(bd.icon_path)
		ico.custom_minimum_size = Vector2(32, 32)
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
		tag.add_theme_color_override("font_color", Color("#94A3B8"))
		vb.add_child(tag)

		var desc := Label.new()
		desc.text = bd.description
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc.add_theme_font_size_override("font_size", 7)
		vb.add_child(desc)

		var pick_btn := Button.new()
		pick_btn.text = "Escolher"
		pick_btn.add_theme_font_size_override("font_size", 8)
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
	add_child(ov)
	_summary_modal = ov

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.07, 0.88)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(bg)

	var p := _make_panel(Vector2(100, 34), Vector2(280, 200), Color("#FBBF24") if victory else Color("#EF4444"))
	ov.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	p.add_child(vb)

	var t := Label.new()
	var defeat_txt := "EQUIPE DERROTADA" if NetworkManager.is_multiplayer_active() else "VOCÊ MORREU!"
	t.text = "VITÓRIA NA CRIPTA!" if victory else defeat_txt
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 13)
	t.add_theme_color_override("font_color", Color("#FBBF24") if victory else Color("#F43F5E"))
	vb.add_child(t)

	var stats_lbl := Label.new()
	stats_lbl.text = "Andar Alcançado: %s (%s)\nInimigos Derrotados: %d\nChefes Derrotados: %d\nMoedas da Run: %dG\nCristais de Aether Ganhos: +%d\nTempo: %ds" % [
		String(summary.get("stage", "1-1")),
		String(summary.get("difficulty", "normal")).capitalize(),
		int(summary.get("kills", 0)),
		int(summary.get("bosses", 0)),
		int(summary.get("coins", 0)),
		int(summary.get("crystals", 0)),
		int(summary.get("duration_s", 0)),
	]
	stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_lbl.add_theme_font_size_override("font_size", 8)
	vb.add_child(stats_lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)

	var lobby_btn := Button.new()
	lobby_btn.text = "Voltar ao Lobby"
	lobby_btn.add_theme_font_size_override("font_size", 8)
	lobby_btn.pressed.connect(func() -> void:
		NetworkManager.leave_session()
		GameManager.go_to_lobby()
	)
	row.add_child(lobby_btn)

	if NetworkManager.is_host():
		var retry_btn := Button.new()
		retry_btn.text = "Nova Partida"
		retry_btn.add_theme_font_size_override("font_size", 8)
		retry_btn.pressed.connect(func() -> void:
			NetworkManager.host_start_match(int(Time.get_unix_time_from_system()) ^ randi())
		)
		row.add_child(retry_btn)


class _MinimapDraw extends Control:
	var data: Dictionary = {}
	var expanded: bool = false

	func update_data(d: Dictionary) -> void:
		data = d
		queue_redraw()

	func _draw() -> void:
		var box_sz := Vector2(128, 100) if expanded else size
		var origin_off := Vector2(-58, 0) if expanded else Vector2.ZERO
		draw_rect(Rect2(origin_off, box_sz), Color(0.05, 0.04, 0.10, 0.78), true)
		draw_rect(Rect2(origin_off, box_sz), Color(0.32, 0.36, 0.55, 0.9), false, 1.0)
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

		# Draw corridor lines
		for r in rooms:
			if not bool(r["visible"]):
				continue
			var p1 := center + Vector2(Vector2i(r["grid"]) - cur_grid) * step
			for nid in r["neighbors"]:
				var nb: Dictionary = by_id.get(int(nid), {})
				if not nb.is_empty() and bool(nb["visible"]):
					var p2 := center + Vector2(Vector2i(nb["grid"]) - cur_grid) * step
					draw_line(p1, p2, Color(0.45, 0.52, 0.70, 0.85), 1.5)

		# Draw room squares by type
		for r in rooms:
			if not bool(r["visible"]):
				continue
			var pos := center + Vector2(Vector2i(r["grid"]) - cur_grid) * step - rsz * 0.5
			var col := Color("#64748B")
			match String(r["type"]):
				"START": col = Color("#4ADE80")
				"TREASURE": col = Color("#FBBF24")
				"SHOP": col = Color("#38BDF8")
				"NPC", "SPECIAL", "EVENT": col = Color("#C084FC")
				"PORTAL": col = Color("#22D3EE")
				"BOSS": col = Color("#EF4444")
				_: col = Color("#94A3B8") if bool(r["cleared"]) else Color("#475569")
			if not bool(r["visited"]):
				col = col.darkened(0.45)
			draw_rect(Rect2(pos, rsz), col, true)
			if int(r["id"]) == cur_id:
				draw_rect(Rect2(pos - Vector2(1, 1), rsz + Vector2(2, 2)), Color.WHITE, false, 1.5)
