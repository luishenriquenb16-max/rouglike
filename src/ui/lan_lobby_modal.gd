class_name LanLobbyModal
extends Control
## Pixel-Art Videogame LAN Multiplayer Room Creator, Auto-Discovery Browser (UDP Broadcast),
## Manual IP Connect, and Party Waiting Room with Hero Portraits & Host/Ready Badges (2-4 players).

signal closed()

var _status_lbl: Label
var _rooms_list: VBoxContainer
var _roster_list: VBoxContainer
var _room_name_edit: LineEdit
var _port_edit: LineEdit
var _ip_edit: LineEdit
var _join_port_edit: LineEdit
var _diff_opt: OptionButton
var _shared_chk: CheckBox
var _char_opt: OptionButton
var _skill_opt: OptionButton
var _ready_btn: Button
var _start_btn: Button
var _host_ip_lbl: Label
var _connect_view: Control
var _waiting_view: Control
var _local_ready: bool = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = PixelTheme.get_theme()
	_build_ui()
	EventBus.lan_rooms_updated.connect(_refresh_discovered_rooms)
	EventBus.lobby_roster_updated.connect(_refresh_roster)
	EventBus.network_status_message.connect(_on_status_msg)
	if not NetworkManager.is_multiplayer_active():
		LanDiscovery.start_listening()
	_refresh_view_mode()
	_refresh_roster(NetworkManager.peers)

func _exit_tree() -> void:
	if not NetworkManager.is_multiplayer_active():
		LanDiscovery.stop_all()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.07, 0.90)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var panel := PixelTheme.make_window_plaque(Vector2(14, 10), Vector2(452, 250), 7)
	add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	panel.add_child(root)

	# Header
	var hdr := HBoxContainer.new()
	var title := Label.new()
	title.text = "★ SALÃO MULTIPLAYER COOPERATIVO LAN (2–4 JOGADORES)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 9)
	title.add_theme_color_override("font_color", PixelTheme.COL_CYAN)
	hdr.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "Voltar"
	close_btn.custom_minimum_size = Vector2(56, 18)
	close_btn.add_theme_font_size_override("font_size", 7)
	close_btn.pressed.connect(_close)
	hdr.add_child(close_btn)
	root.add_child(hdr)

	_status_lbl = Label.new()
	_status_lbl.text = "Buscando salas ativas na rede local (UDP 47777)..."
	_status_lbl.add_theme_font_size_override("font_size", 7)
	_status_lbl.add_theme_color_override("font_color", PixelTheme.COL_MUTED)
	root.add_child(_status_lbl)

	# --- VIEW 1: Create / Discover / Join ---
	_connect_view = HBoxContainer.new()
	_connect_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	(_connect_view as HBoxContainer).add_theme_constant_override("separation", 8)
	root.add_child(_connect_view)

	# Left Plaque: Host Room
	var host_card := PixelTheme.make_hud_plaque(Vector2.ZERO, Vector2.ZERO, 5)
	host_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_connect_view.add_child(host_card)

	var host_box := VBoxContainer.new()
	host_box.add_theme_constant_override("separation", 4)
	host_card.add_child(host_box)

	var h_lbl := Label.new()
	h_lbl.text = "CRIAR SALA (ANFITRIÃO)"
	h_lbl.add_theme_font_size_override("font_size", 8)
	h_lbl.add_theme_color_override("font_color", PixelTheme.COL_GOLD)
	host_box.add_child(h_lbl)

	_room_name_edit = LineEdit.new()
	_room_name_edit.text = "Expedição de %s" % String(SaveManager.profile.get("player_name", "Host"))
	_room_name_edit.placeholder_text = "Nome da sala"
	_room_name_edit.add_theme_font_size_override("font_size", 7)
	host_box.add_child(_room_name_edit)

	var pr_row := HBoxContainer.new()
	var plbl := Label.new()
	plbl.text = "Porta UDP:"
	plbl.add_theme_font_size_override("font_size", 7)
	pr_row.add_child(plbl)
	_port_edit = LineEdit.new()
	_port_edit.text = str(NetworkManager.DEFAULT_PORT)
	_port_edit.custom_minimum_size = Vector2(54, 0)
	_port_edit.add_theme_font_size_override("font_size", 7)
	pr_row.add_child(_port_edit)
	host_box.add_child(pr_row)

	var d_row := HBoxContainer.new()
	var dlbl := Label.new()
	dlbl.text = "Dificuldade:"
	dlbl.add_theme_font_size_override("font_size", 7)
	d_row.add_child(dlbl)
	_diff_opt = OptionButton.new()
	_diff_opt.add_theme_font_size_override("font_size", 7)
	_diff_opt.add_item("Normal", 0)
	_diff_opt.add_item("Veterano", 1)
	_diff_opt.add_item("Caos", 2)
	_diff_opt.add_item("Extremo", 3)
	d_row.add_child(_diff_opt)
	host_box.add_child(d_row)

	_shared_chk = CheckBox.new()
	_shared_chk.text = "Compartilhar Moedas Co-op"
	_shared_chk.button_pressed = true
	_shared_chk.add_theme_font_size_override("font_size", 7)
	host_box.add_child(_shared_chk)

	var ip_info := Label.new()
	ip_info.text = "Seu IP LAN: %s" % NetworkManager.get_local_lan_ips()[0]
	ip_info.add_theme_font_size_override("font_size", 7)
	ip_info.add_theme_color_override("font_color", PixelTheme.COL_GREEN)
	host_box.add_child(ip_info)

	var create_btn := Button.new()
	create_btn.text = "▶ Criar Sala LAN"
	create_btn.custom_minimum_size = Vector2(0, 22)
	create_btn.pressed.connect(_on_host_pressed)
	host_box.add_child(create_btn)

	# Right Plaque: Discover & Manual Join
	var join_card := PixelTheme.make_hud_plaque(Vector2.ZERO, Vector2.ZERO, 5)
	join_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_connect_view.add_child(join_card)

	var join_box := VBoxContainer.new()
	join_box.add_theme_constant_override("separation", 4)
	join_card.add_child(join_box)

	var j_lbl := Label.new()
	j_lbl.text = "SALAS ENCONTRADAS NA REDE"
	j_lbl.add_theme_font_size_override("font_size", 8)
	j_lbl.add_theme_color_override("font_color", PixelTheme.COL_GOLD)
	join_box.add_child(j_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 82)
	join_box.add_child(scroll)

	_rooms_list = VBoxContainer.new()
	_rooms_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rooms_list.add_theme_constant_override("separation", 3)
	scroll.add_child(_rooms_list)

	var m_lbl := Label.new()
	m_lbl.text = "CONEXÃO DIRETA POR IP:"
	m_lbl.add_theme_font_size_override("font_size", 7)
	m_lbl.add_theme_color_override("font_color", PixelTheme.COL_CYAN)
	join_box.add_child(m_lbl)

	var m_row := HBoxContainer.new()
	m_row.add_theme_constant_override("separation", 3)
	_ip_edit = LineEdit.new()
	_ip_edit.text = "127.0.0.1"
	_ip_edit.placeholder_text = "192.168.1.X"
	_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ip_edit.add_theme_font_size_override("font_size", 7)
	m_row.add_child(_ip_edit)
	_join_port_edit = LineEdit.new()
	_join_port_edit.text = str(NetworkManager.DEFAULT_PORT)
	_join_port_edit.custom_minimum_size = Vector2(46, 0)
	_join_port_edit.add_theme_font_size_override("font_size", 7)
	m_row.add_child(_join_port_edit)
	var join_btn := Button.new()
	join_btn.text = "Entrar"
	join_btn.custom_minimum_size = Vector2(52, 20)
	join_btn.pressed.connect(func() -> void:
		AudioManager.play_ui()
		NetworkManager.join_lan_room(_ip_edit.text, int(_join_port_edit.text))
		_refresh_view_mode()
	)
	m_row.add_child(join_btn)
	join_box.add_child(m_row)

	# --- VIEW 2: Connected Party Waiting Room ---
	_waiting_view = VBoxContainer.new()
	_waiting_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	(_waiting_view as VBoxContainer).add_theme_constant_override("separation", 4)
	_waiting_view.visible = false
	root.add_child(_waiting_view)

	_host_ip_lbl = Label.new()
	_host_ip_lbl.add_theme_font_size_override("font_size", 8)
	_host_ip_lbl.add_theme_color_override("font_color", PixelTheme.COL_GREEN)
	_waiting_view.add_child(_host_ip_lbl)

	var r_scroll := ScrollContainer.new()
	r_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_waiting_view.add_child(r_scroll)
	_roster_list = VBoxContainer.new()
	_roster_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roster_list.add_theme_constant_override("separation", 3)
	r_scroll.add_child(_roster_list)

	# Local Loadout Selector in Waiting Room
	var load_row := HBoxContainer.new()
	load_row.add_theme_constant_override("separation", 6)
	_waiting_view.add_child(load_row)

	var cl := Label.new()
	cl.text = "Seu Herói:"
	cl.add_theme_font_size_override("font_size", 7)
	load_row.add_child(cl)
	_char_opt = OptionButton.new()
	_char_opt.add_theme_font_size_override("font_size", 7)
	for cid in ContentDB.character_order:
		var ch := ContentDB.get_character(cid)
		if ch != null and SaveManager.is_character_unlocked(cid):
			_char_opt.add_item("%s (%s)" % [ch.display_name, ch.archetype])
			_char_opt.set_item_metadata(_char_opt.item_count - 1, cid)
	_char_opt.item_selected.connect(func(_i: int) -> void:
		_populate_skill_opt()
		_push_local_loadout()
	)
	load_row.add_child(_char_opt)

	var sl := Label.new()
	sl.text = "Habilidade:"
	sl.add_theme_font_size_override("font_size", 7)
	load_row.add_child(sl)
	_skill_opt = OptionButton.new()
	_skill_opt.add_theme_font_size_override("font_size", 7)
	_skill_opt.item_selected.connect(func(_i: int) -> void: _push_local_loadout())
	load_row.add_child(_skill_opt)
	_populate_skill_opt()

	var act_row := HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_END
	act_row.add_theme_constant_override("separation", 8)
	_waiting_view.add_child(act_row)

	var leave_btn := Button.new()
	leave_btn.text = "Sair da Sala"
	leave_btn.custom_minimum_size = Vector2(90, 22)
	leave_btn.pressed.connect(func() -> void:
		AudioManager.play_ui()
		NetworkManager.leave_session()
		LanDiscovery.start_listening()
		_refresh_view_mode()
	)
	act_row.add_child(leave_btn)

	_ready_btn = Button.new()
	_ready_btn.text = "Marcar Pronto"
	_ready_btn.custom_minimum_size = Vector2(110, 22)
	_ready_btn.pressed.connect(func() -> void:
		AudioManager.play_ui()
		_local_ready = not _local_ready
		_ready_btn.text = "✓ Pronto!" if _local_ready else "Marcar Pronto"
		_push_local_loadout()
	)
	act_row.add_child(_ready_btn)

	_start_btn = Button.new()
	_start_btn.text = "▶ Iniciar Partida LAN"
	_start_btn.custom_minimum_size = Vector2(138, 22)
	_start_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("portal", 0.05)
		NetworkManager.host_start_match(int(Time.get_unix_time_from_system()) ^ randi())
	)
	act_row.add_child(_start_btn)

func _populate_skill_opt() -> void:
	_skill_opt.clear()
	if _char_opt.item_count == 0:
		return
	var cid := String(_char_opt.get_item_metadata(_char_opt.selected))
	for sk in ContentDB.get_skills_for_character(cid):
		if SaveManager.is_skill_unlocked(sk.id):
			_skill_opt.add_item(sk.display_name)
			_skill_opt.set_item_metadata(_skill_opt.item_count - 1, sk.id)

func _push_local_loadout() -> void:
	if _char_opt.item_count == 0 or _skill_opt.item_count == 0:
		return
	var cid := String(_char_opt.get_item_metadata(_char_opt.selected))
	var sid := String(_skill_opt.get_item_metadata(_skill_opt.selected))
	SaveManager.profile["selected_character"] = cid
	SaveManager.profile["selected_skills"][cid] = sid
	SaveManager.save_profile()
	NetworkManager.update_local_loadout(String(SaveManager.profile.get("player_name", "Explorador")), cid, sid, true if NetworkManager.is_host() else _local_ready)

func _on_host_pressed() -> void:
	AudioManager.play_ui()
	var diffs := ["normal", "veteran", "chaos", "nightmare"]
	var diff: String = diffs[clampi(_diff_opt.selected, 0, diffs.size() - 1)]
	var port := clampi(int(_port_edit.text), 1024, 65535)
	var err := NetworkManager.host_lan_room(_room_name_edit.text, port, diff, _shared_chk.button_pressed)
	if err == OK:
		_refresh_view_mode()
		_push_local_loadout()

func _refresh_view_mode() -> void:
	var connected := NetworkManager.is_multiplayer_active()
	_connect_view.visible = not connected
	_waiting_view.visible = connected
	if connected:
		var is_h := NetworkManager.is_host()
		_start_btn.visible = is_h
		_ready_btn.visible = not is_h
		_host_ip_lbl.text = "Sala: %s  |  Endereço Host: %s:%d  |  Modo: %s" % [
			NetworkManager.room_name,
			NetworkManager.get_local_lan_ips()[0] if is_h else _ip_edit.text,
			NetworkManager.active_port,
			NetworkManager.difficulty.capitalize(),
		]

func _refresh_discovered_rooms(rooms: Array) -> void:
	if not is_instance_valid(_rooms_list):
		return
	for c in _rooms_list.get_children():
		c.queue_free()
	if rooms.is_empty():
		var empty := Label.new()
		empty.text = "Nenhuma sala ativa detectada no momento..."
		empty.add_theme_font_size_override("font_size", 7)
		empty.add_theme_color_override("font_color", PixelTheme.COL_MUTED)
		_rooms_list.add_child(empty)
		return
	for r in rooms:
		var card := PixelTheme.make_slot_plaque(Vector2(0, 24), not bool(r["in_game"]))
		var row := HBoxContainer.new()
		card.add_child(row)
		var info := Label.new()
		info.text = "%s (%s) · %d/%d · %s" % [String(r["room_name"]), String(r["ip"]), int(r["players"]), int(r["max_players"]), String(r["difficulty"]).capitalize()]
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_font_size_override("font_size", 7)
		row.add_child(info)
		var btn := Button.new()
		btn.text = "Em Jogo" if bool(r["in_game"]) else "Entrar"
		btn.disabled = bool(r["in_game"]) or int(r["players"]) >= int(r["max_players"])
		btn.custom_minimum_size = Vector2(54, 18)
		btn.add_theme_font_size_override("font_size", 7)
		var target_ip := String(r["ip"])
		var target_port := int(r["port"])
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui()
			_ip_edit.text = target_ip
			NetworkManager.join_lan_room(target_ip, target_port)
			_refresh_view_mode()
		)
		row.add_child(btn)
		_rooms_list.add_child(card)

func _refresh_roster(peers: Dictionary) -> void:
	if not is_instance_valid(_roster_list):
		return
	_refresh_view_mode()
	for c in _roster_list.get_children():
		c.queue_free()
	var ids := peers.keys()
	ids.sort()
	for pid in ids:
		var p: Dictionary = peers[pid]
		var cid := String(p.get("character_id", "vanguard"))
		var ch := ContentDB.get_character(cid)
		var sk := ContentDB.get_skill(String(p.get("skill_id", "")))
		var is_h := bool(p.get("is_host", false))
		var rdy := bool(p.get("ready", false))

		var card := PixelTheme.make_slot_plaque(Vector2(0, 32), is_h or rdy)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var av := TextureRect.new()
		av.texture = SpriteFramesBuilder.get_frame_texture("res://assets/characters/%s/%s_idle.png" % [cid, cid], 0, 32, 32)
		av.custom_minimum_size = Vector2(26, 26)
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(av)

		var badge := "[★ HOST]" if is_h else ("[✓ PRONTO]" if rdy else "[AGUARDANDO]")
		var lbl := Label.new()
		lbl.text = "%s %s  —  %s (%s)  ·  Skill: %s" % [
			String(p.get("name", "Jogador")),
			badge,
			ch.display_name if ch != null else "?",
			ch.archetype if ch != null else "?",
			sk.display_name if sk != null else "-",
		]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 7)
		lbl.add_theme_color_override("font_color", PixelTheme.COL_GOLD if is_h else (PixelTheme.COL_GREEN if rdy else PixelTheme.COL_CREAM))
		row.add_child(lbl)

		if sk != null:
			var sk_ico := TextureRect.new()
			sk_ico.texture = SpriteFramesBuilder.load_texture(sk.icon_path)
			sk_ico.custom_minimum_size = Vector2(20, 20)
			sk_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(sk_ico)

		var ping_lbl := Label.new()
		ping_lbl.text = "%dms" % int(p.get("ping_ms", 0))
		ping_lbl.add_theme_font_size_override("font_size", 7)
		ping_lbl.add_theme_color_override("font_color", PixelTheme.COL_CYAN)
		row.add_child(ping_lbl)

		_roster_list.add_child(card)

func _on_status_msg(msg: String, is_err: bool) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", PixelTheme.COL_RED if is_err else PixelTheme.COL_GREEN)

func _close() -> void:
	AudioManager.play_ui()
	if not NetworkManager.is_multiplayer_active():
		LanDiscovery.stop_all()
	closed.emit()
	queue_free()
