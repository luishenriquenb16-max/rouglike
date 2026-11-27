class_name MainMenuController
extends Control
## Atmospheric pixel-art Main Menu with animated hero showcase, Solo Lobby, LAN Multiplayer,
## Settings (Audio/Video/Keybinds), and Credits.

var _notice_lbl: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	AudioManager.play_music("lobby")
	_build_ui()
	EventBus.host_disconnected.connect(func(msg: String) -> void:
		if is_instance_valid(_notice_lbl):
			_notice_lbl.text = msg
			_notice_lbl.visible = true
	)

func _build_ui() -> void:
	# Deep crypt gradient background
	var bg := ColorRect.new()
	bg.color = Color("#0D0A18")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# Decorative pixel floor strip at bottom
	var floor_strip := ColorRect.new()
	floor_strip.color = Color("#1B152C")
	floor_strip.position = Vector2(0, 198)
	floor_strip.size = Vector2(480, 72)
	add_child(floor_strip)

	# Animated showcase of all 6 original heroes standing along the bottom!
	var showcase := Node2D.new()
	add_child(showcase)
	for i in ContentDB.character_order.size():
		var cid := ContentDB.character_order[i]
		var sp := AnimatedSprite2D.new()
		sp.sprite_frames = SpriteFramesBuilder.build_character_frames(cid)
		sp.position = Vector2(65 + i * 70, 212)
		sp.scale = Vector2(1.5, 1.5)
		showcase.add_child(sp)
		sp.play(&"idle")

	# Title Banner
	var title := Label.new()
	title.text = "AETHER CRYPT"
	title.position = Vector2(40, 18)
	title.size = Vector2(400, 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("#38BDF8"))
	title.add_theme_color_override("font_outline_color", Color("#1E1B4B"))
	title.add_theme_constant_override("outline_size", 5)
	add_child(title)

	var sub := Label.new()
	sub.text = "ACTION ROGUELIKE · PC & MULTIPLAYER LAN (2–4 JOGADORES)"
	sub.position = Vector2(40, 48)
	sub.size = Vector2(400, 14)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 7)
	sub.add_theme_color_override("font_color", Color("#FBBF24"))
	add_child(sub)

	_notice_lbl = Label.new()
	_notice_lbl.position = Vector2(60, 62)
	_notice_lbl.size = Vector2(360, 14)
	_notice_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_lbl.add_theme_font_size_override("font_size", 7)
	_notice_lbl.add_theme_color_override("font_color", Color("#F43F5E"))
	_notice_lbl.visible = false
	add_child(_notice_lbl)

	# Center Menu Buttons
	var box := VBoxContainer.new()
	box.position = Vector2(150, 78)
	box.size = Vector2(180, 118)
	box.add_theme_constant_override("separation", 4)
	add_child(box)

	_add_menu_button(box, "Entrar no Lobby (Jogar)", _on_play_lobby)
	_add_menu_button(box, "Multiplayer LAN (2–4 Jogadores)", _on_open_lan)
	_add_menu_button(box, "Configurações & Controles", _on_open_settings)
	_add_menu_button(box, "Créditos", _on_open_credits)
	_add_menu_button(box, "Sair", func() -> void: get_tree().quit())

	# Bottom stats summary
	var st: Dictionary = SaveManager.profile.get("stats", {})
	var footer := Label.new()
	footer.text = "Cristais: %d  |  Melhor Andar: %s  |  Vitórias: %d  |  Armas Descobertas: %d/24" % [
		int(SaveManager.profile.get("crystals", 0)),
		String(st.get("best_stage", "1-1")),
		int(st.get("runs_won", 0)),
		(st.get("weapons_discovered", []) as Array).size(),
	]
	footer.position = Vector2(10, 254)
	footer.size = Vector2(460, 14)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 7)
	footer.add_theme_color_override("font_color", Color("#94A3B8"))
	add_child(footer)

func _add_menu_button(parent: VBoxContainer, label_text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = label_text
	b.custom_minimum_size = Vector2(180, 20)
	b.add_theme_font_size_override("font_size", 8)
	b.pressed.connect(cb)
	parent.add_child(b)

func _on_play_lobby() -> void:
	AudioManager.play_ui()
	GameManager.go_to_lobby()

func _on_open_lan() -> void:
	AudioManager.play_ui()
	var lan := LanLobbyModal.new()
	add_child(lan)

func _on_open_settings() -> void:
	AudioManager.play_ui()
	var sm := SettingsModal.new()
	add_child(sm)

func _on_open_credits() -> void:
	AudioManager.play_ui()
	_open_credits()

func _open_credits() -> void:
	var ov := Control.new()
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ov)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.07, 0.88)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(bg)

	var p := PanelContainer.new()
	p.position = Vector2(80, 44)
	p.size = Vector2(320, 180)
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#161326")
	s.border_color = Color("#FBBF24")
	s.set_border_width_all(2)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", s)
	ov.add_child(p)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	p.add_child(vb)

	var t := Label.new()
	t.text = "CRÉDITOS — AETHER CRYPT"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 11)
	t.add_theme_color_override("font_color", Color("#FBBF24"))
	vb.add_child(t)

	var body := Label.new()
	body.text = "Projeto original desenvolvido em Godot 4.7.2 (GDScript)\nInspiração comportamental: gênero Action-Roguelike Top-Down.\n\n• 6 Personagens & 12 Habilidades Originais\n• 24 Armas em 10 Categorias + 16 Buffs com Sinergias\n• 3 Biomas Procedurais + 11 Inimigos + 3 Chefes Multi-Fase\n• Multiplayer Cooperativo LAN Host-Authoritative (ENet UDP)\n• 100% Spritesheets Pixel Art & Áudio Sintetizado Originais"
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", 7)
	vb.add_child(body)

	var ok := Button.new()
	ok.text = "Fechar"
	ok.add_theme_font_size_override("font_size", 8)
	ok.pressed.connect(ov.queue_free)
	vb.add_child(ok)
