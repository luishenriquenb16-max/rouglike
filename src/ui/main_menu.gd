class_name MainMenuController
extends Control
## Atmospheric Pixel-Art Main Menu:
## - Illustrated 480x270 Citadel Archway backdrop with flickering wall torches
## - Sculpted title plaque + live animated showcase of all 6 original chibi heroes
## - 9-slice videogame buttons, progress crest, and crisp pixel crosshair.

var _notice_lbl: Label
var _crosshair: TextureRect

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = PixelTheme.get_theme()
	AudioManager.play_music("lobby")
	_build_ui()
	EventBus.host_disconnected.connect(func(msg: String) -> void:
		if is_instance_valid(_notice_lbl):
			_notice_lbl.text = msg
			_notice_lbl.visible = true
	)

func _process(_delta: float) -> void:
	if is_instance_valid(_crosshair):
		_crosshair.position = get_viewport().get_mouse_position() - Vector2(8, 8)

func _build_ui() -> void:
	# 1. Pixel-art Torchlit Citadel Archway Backdrop
	var bg := TextureRect.new()
	bg.texture = SpriteFramesBuilder.load_texture("res://assets/ui/menu_backdrop.png")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(bg)

	# Live flickering pixel torches on the two gothic pillars + animated 6-hero squad!
	var world_layer := Node2D.new()
	add_child(world_layer)
	for tpos in [Vector2(89, 76), Vector2(391, 76), Vector2(89, 140), Vector2(391, 140)]:
		var torch := WorldProps.TorchLight.new()
		torch.setup(tpos, "crypt", Color("#FB923C"))
		world_layer.add_child(torch)

	for i in ContentDB.character_order.size():
		var cid := ContentDB.character_order[i]
		var ch := ContentDB.get_character(cid)
		var hx := 68.0 + float(i) * 69.0
		var sp := AnimatedSprite2D.new()
		sp.sprite_frames = SpriteFramesBuilder.build_character_frames(cid)
		sp.position = Vector2(hx, 219)
		sp.scale = Vector2(1.4, 1.4)
		sp.flip_h = (i >= 3)
		world_layer.add_child(sp)
		sp.play(&"idle")

		if ch != null:
			var nlbl := Label.new()
			nlbl.text = ch.display_name
			nlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nlbl.position = Vector2(hx - 28.0, 236.0)
			nlbl.size = Vector2(56, 12)
			nlbl.add_theme_font_size_override("font_size", 6)
			nlbl.add_theme_color_override("font_color", ch.accent_color.lightened(0.25))
			add_child(nlbl)

	# 2. Emblazoned Title Crest Plaque
	var crest := PixelTheme.make_hud_plaque(Vector2(106, 8), Vector2(268, 48), 4)
	add_child(crest)
	var cv := VBoxContainer.new()
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_theme_constant_override("separation", 1)
	crest.add_child(cv)

	var title := Label.new()
	title.text = "★ AETHER CRYPT ★"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", PixelTheme.COL_CYAN)
	title.add_theme_color_override("font_outline_color", PixelTheme.COL_OUTLINE)
	title.add_theme_constant_override("outline_size", 4)
	cv.add_child(title)

	var sub := Label.new()
	sub.text = "ACTION ROGUELIKE · PC SOLO & MULTIPLAYER LAN"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 6)
	sub.add_theme_color_override("font_color", PixelTheme.COL_GOLD)
	cv.add_child(sub)

	_notice_lbl = Label.new()
	_notice_lbl.position = Vector2(60, 57)
	_notice_lbl.size = Vector2(360, 13)
	_notice_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_lbl.add_theme_font_size_override("font_size", 7)
	_notice_lbl.add_theme_color_override("font_color", PixelTheme.COL_RED)
	_notice_lbl.visible = false
	add_child(_notice_lbl)

	# 3. Center Videogame Menu Plaque
	var menu_plaque := PixelTheme.make_window_plaque(Vector2(142, 70), Vector2(196, 124), 6)
	add_child(menu_plaque)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 3)
	menu_plaque.add_child(box)

	_add_menu_button(box, "▶ Entrar no Santuário (Jogar)", _on_play_lobby)
	_add_menu_button(box, "Multiplayer LAN (2–4 Jogadores)", _on_open_lan)
	_add_menu_button(box, "Configurações & Controles", _on_open_settings)
	_add_menu_button(box, "Créditos", _on_open_credits)
	_add_menu_button(box, "Sair para a Área de Trabalho", func() -> void: get_tree().quit())

	# 4. Bottom Progression Bar Plaque
	var st: Dictionary = SaveManager.profile.get("stats", {})
	var foot_plaque := PixelTheme.make_hud_plaque(Vector2(24, 249), Vector2(432, 18), 2)
	add_child(foot_plaque)
	var frow := HBoxContainer.new()
	frow.alignment = BoxContainer.ALIGNMENT_CENTER
	frow.add_theme_constant_override("separation", 6)
	foot_plaque.add_child(frow)

	var c_ico := TextureRect.new()
	c_ico.texture = SpriteFramesBuilder.load_texture("res://assets/ui/icon_crystal.png")
	c_ico.custom_minimum_size = Vector2(12, 12)
	c_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frow.add_child(c_ico)

	var footer := Label.new()
	footer.text = "Cristais: %d   |   Melhor Andar: %s   |   Vitórias: %d   |   Arsenal Descoberto: %d/24" % [
		int(SaveManager.profile.get("crystals", 0)),
		String(st.get("best_stage", "1-1")),
		int(st.get("runs_won", 0)),
		(st.get("weapons_discovered", []) as Array).size(),
	]
	footer.add_theme_font_size_override("font_size", 7)
	footer.add_theme_color_override("font_color", PixelTheme.COL_CREAM)
	frow.add_child(footer)

	_crosshair = TextureRect.new()
	_crosshair.texture = SpriteFramesBuilder.load_texture("res://assets/ui/crosshair.png")
	_crosshair.size = Vector2(16, 16)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_crosshair)

func _add_menu_button(parent: VBoxContainer, label_text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = label_text
	b.custom_minimum_size = Vector2(180, 20)
	b.add_theme_font_size_override("font_size", 7)
	b.pressed.connect(cb)
	parent.add_child(b)

func _on_play_lobby() -> void:
	AudioManager.play_ui()
	GameManager.go_to_lobby()

func _on_open_lan() -> void:
	AudioManager.play_ui()
	add_child(LanLobbyModal.new())

func _on_open_settings() -> void:
	AudioManager.play_ui()
	add_child(SettingsModal.new())

func _on_open_credits() -> void:
	AudioManager.play_ui()
	_open_credits()

func _open_credits() -> void:
	var ov := Control.new()
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.theme = PixelTheme.get_theme()
	add_child(ov)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.07, 0.88)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(bg)

	var p := PixelTheme.make_window_plaque(Vector2(76, 38), Vector2(328, 194), 8)
	ov.add_child(p)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	p.add_child(vb)

	var t := Label.new()
	t.text = "★ CRÉDITOS — AETHER CRYPT ★"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 11)
	t.add_theme_color_override("font_color", PixelTheme.COL_GOLD)
	vb.add_child(t)

	var body := Label.new()
	body.text = "Action-Roguelike Top-Down em Pixel Art Original (Godot 4.7.2)\nDireção Artística & Experiência inspiradas em clássicos do gênero.\n\n• 6 Heróis Chibi com 10 Animações & 12 Habilidades Únicas\n• 6 NPCs Animados do Universo + Pet Aliado Aether Pup\n• 24 Armas Esculpidas em 10 Categorias + 16 Buffs & Sinergias\n• 3 Biomas 2.5D Autotile + 11 Inimigos + 3 Chefes Multi-Fase\n• Multiplayer Cooperativo LAN Host-Authoritative (2–4 PCs)"
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("font_size", 7)
	vb.add_child(body)

	var ok := Button.new()
	ok.text = "Fechar"
	ok.custom_minimum_size = Vector2(100, 22)
	ok.pressed.connect(ov.queue_free)
	vb.add_child(ok)
