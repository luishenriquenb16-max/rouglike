class_name SettingsModal
extends Control
## Complete Settings panel: Individual Audio Bus volume sliders (Master/Music/SFX/UI),
## Video options (Fullscreen, Screen Shake), and full PC keybind remapping.

signal closed()

var _rebinding_action: String = ""
var _bind_buttons: Dictionary = {}
var _rebind_hint: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.03, 0.08, 0.86)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var panel := PanelContainer.new()
	panel.position = Vector2(36, 16)
	panel.size = Vector2(408, 238)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#161326")
	style.border_color = Color("#38BDF8")
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	panel.add_child(root)

	var hdr := HBoxContainer.new()
	var title := Label.new()
	title.text = "CONFIGURAÇÕES"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", Color("#38BDF8"))
	hdr.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "Fechar [ESC]"
	close_btn.add_theme_font_size_override("font_size", 8)
	close_btn.pressed.connect(_close)
	hdr.add_child(close_btn)
	root.add_child(hdr)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	root.add_child(cols)

	# Left column: Audio & Video
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 5)
	cols.add_child(left)

	var sec_a := Label.new()
	sec_a.text = "ÁUDIO (VOLUMES INDIVIDUAIS)"
	sec_a.add_theme_font_size_override("font_size", 8)
	sec_a.add_theme_color_override("font_color", Color("#FBBF24"))
	left.add_child(sec_a)

	var audio_cfg: Dictionary = SaveManager.profile.get("audio", {})
	for pair in [["Master", "Geral"], ["Music", "Música"], ["SFX", "Efeitos (SFX)"], ["UI", "Interface"]]:
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = pair[1]
		lbl.custom_minimum_size = Vector2(64, 0)
		lbl.add_theme_font_size_override("font_size", 7)
		row.add_child(lbl)

		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = float(audio_cfg.get(String(pair[0]).to_lower(), 0.85))
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bus_name: String = pair[0]
		slider.value_changed.connect(func(v: float) -> void:
			AudioManager.set_bus_volume(bus_name, v)
			SaveManager.save_profile()
		)
		row.add_child(slider)
		left.add_child(row)

	var sec_v := Label.new()
	sec_v.text = "VÍDEO & CONFORTO"
	sec_v.add_theme_font_size_override("font_size", 8)
	sec_v.add_theme_color_override("font_color", Color("#FBBF24"))
	left.add_child(sec_v)

	var fs_chk := CheckBox.new()
	fs_chk.text = "Tela Cheia"
	fs_chk.add_theme_font_size_override("font_size", 8)
	fs_chk.button_pressed = bool(SaveManager.profile.get("video", {}).get("fullscreen", false))
	fs_chk.toggled.connect(func(on: bool) -> void:
		SaveManager.profile["video"]["fullscreen"] = on
		SaveManager.save_profile()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	)
	left.add_child(fs_chk)

	var shake_chk := CheckBox.new()
	shake_chk.text = "Tremor de Câmera (Screen Shake)"
	shake_chk.add_theme_font_size_override("font_size", 8)
	shake_chk.button_pressed = bool(SaveManager.profile.get("video", {}).get("screen_shake", true))
	shake_chk.toggled.connect(func(on: bool) -> void:
		SaveManager.profile["video"]["screen_shake"] = on
		SaveManager.save_profile()
	)
	left.add_child(shake_chk)

	var name_row := HBoxContainer.new()
	var nlbl := Label.new()
	nlbl.text = "Nome LAN:"
	nlbl.add_theme_font_size_override("font_size", 7)
	name_row.add_child(nlbl)
	var nedit := LineEdit.new()
	nedit.text = String(SaveManager.profile.get("player_name", "Explorador"))
	nedit.max_length = 16
	nedit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nedit.add_theme_font_size_override("font_size", 7)
	nedit.text_changed.connect(func(t: String) -> void:
		SaveManager.profile["player_name"] = t.strip_edges() if t.strip_edges() != "" else "Explorador"
		SaveManager.save_profile()
	)
	name_row.add_child(nedit)
	left.add_child(name_row)

	# Right column: Keybind Remapping
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 3)
	cols.add_child(right)

	var sec_k := Label.new()
	sec_k.text = "CONTROLES (CLIQUE PARA REMAPEAR)"
	sec_k.add_theme_font_size_override("font_size", 8)
	sec_k.add_theme_color_override("font_color", Color("#FBBF24"))
	right.add_child(sec_k)

	_rebind_hint = Label.new()
	_rebind_hint.text = "Gamepad também suportado automaticamente."
	_rebind_hint.add_theme_font_size_override("font_size", 6)
	_rebind_hint.add_theme_color_override("font_color", Color("#94A3B8"))
	right.add_child(_rebind_hint)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(scroll)

	var bind_list := VBoxContainer.new()
	bind_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bind_list.add_theme_constant_override("separation", 2)
	scroll.add_child(bind_list)

	for act in InputConfigManager.ACTION_LABELS.keys():
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = String(InputConfigManager.ACTION_LABELS[act])
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 7)
		row.add_child(lbl)

		var btn := Button.new()
		btn.text = InputConfigManager.get_binding_display(act)
		btn.custom_minimum_size = Vector2(68, 16)
		btn.add_theme_font_size_override("font_size", 7)
		var action_key: String = act
		btn.pressed.connect(func() -> void:
			_rebinding_action = action_key
			_rebind_hint.text = "Pressione uma tecla ou botão do mouse para: %s..." % InputConfigManager.ACTION_LABELS[action_key]
			_rebind_hint.add_theme_color_override("font_color", Color("#4ADE80"))
		)
		row.add_child(btn)
		_bind_buttons[act] = btn
		bind_list.add_child(row)

	var reset_btn := Button.new()
	reset_btn.text = "Restaurar Padrões"
	reset_btn.add_theme_font_size_override("font_size", 7)
	reset_btn.pressed.connect(func() -> void:
		InputConfigManager.reset_defaults()
		_refresh_bind_labels()
		AudioManager.play_ui()
	)
	right.add_child(reset_btn)

func _refresh_bind_labels() -> void:
	for act in _bind_buttons.keys():
		(_bind_buttons[act] as Button).text = InputConfigManager.get_binding_display(act)

func _input(event: InputEvent) -> void:
	if _rebinding_action != "":
		if (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed):
			InputConfigManager.rebind_action(_rebinding_action, event)
			_rebinding_action = ""
			_refresh_bind_labels()
			_rebind_hint.text = "Tecla atualizada com sucesso!"
			_rebind_hint.add_theme_color_override("font_color", Color("#38BDF8"))
			AudioManager.play_ui()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()

func _close() -> void:
	AudioManager.play_ui()
	closed.emit()
	queue_free()
