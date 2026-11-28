extends Node
## Defines all PC keyboard/mouse/gamepad input actions and handles user remapping.

const DEFAULT_ACTIONS := {
	"move_up": {"key": KEY_W, "alt_key": KEY_UP, "joy_axis": JOY_AXIS_LEFT_Y, "joy_axis_val": -1.0},
	"move_down": {"key": KEY_S, "alt_key": KEY_DOWN, "joy_axis": JOY_AXIS_LEFT_Y, "joy_axis_val": 1.0},
	"move_left": {"key": KEY_A, "alt_key": KEY_LEFT, "joy_axis": JOY_AXIS_LEFT_X, "joy_axis_val": -1.0},
	"move_right": {"key": KEY_D, "alt_key": KEY_RIGHT, "joy_axis": JOY_AXIS_LEFT_X, "joy_axis_val": 1.0},
	"attack": {"mouse": MOUSE_BUTTON_LEFT, "joy_btn": JOY_BUTTON_RIGHT_SHOULDER},
	"skill": {"mouse": MOUSE_BUTTON_RIGHT, "joy_btn": JOY_BUTTON_LEFT_SHOULDER},
	"dash": {"key": KEY_SPACE, "joy_btn": JOY_BUTTON_A},
	"swap_weapon": {"key": KEY_Q, "joy_btn": JOY_BUTTON_Y},
	"reload": {"key": KEY_R, "joy_btn": JOY_BUTTON_X},
	"interact": {"key": KEY_E, "joy_btn": JOY_BUTTON_B},
	"drop_weapon": {"key": KEY_G},
	"toggle_hitbox_debug": {"key": KEY_F3},
	"minimap": {"key": KEY_TAB, "joy_btn": JOY_BUTTON_BACK},
	"pause": {"key": KEY_ESCAPE, "joy_btn": JOY_BUTTON_START},
}

const ACTION_LABELS := {
	"move_up": "Mover Cima",
	"move_down": "Mover Baixo",
	"move_left": "Mover Esquerda",
	"move_right": "Mover Direita",
	"attack": "Atacar / Disparar",
	"skill": "Habilidade Especial",
	"dash": "Esquiva / Dash",
	"swap_weapon": "Alternar Arma",
	"reload": "Recarregar",
	"interact": "Interagir / Reviver",
	"drop_weapon": "Descartar Arma",
	"toggle_hitbox_debug": "Debug Hitboxes [F3]",
	"minimap": "Expandir Minimapa",
	"pause": "Pausa",
}

func _ready() -> void:
	apply_all_bindings()

func apply_all_bindings() -> void:
	var saved_binds: Dictionary = SaveManager.profile.get("keybinds", {})
	for action_name in DEFAULT_ACTIONS.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name, 0.2)
		InputMap.action_erase_events(action_name)

		var spec: Dictionary = DEFAULT_ACTIONS[action_name]
		if saved_binds.has(action_name):
			var custom: Dictionary = saved_binds[action_name]
			if custom.has("key"):
				_add_key_event(action_name, int(custom["key"]))
			elif custom.has("mouse"):
				_add_mouse_event(action_name, int(custom["mouse"]))
		else:
			if spec.has("key"):
				_add_key_event(action_name, int(spec["key"]))
			if spec.has("alt_key"):
				_add_key_event(action_name, int(spec["alt_key"]))
			if spec.has("mouse"):
				_add_mouse_event(action_name, int(spec["mouse"]))

		# Keep gamepad support active alongside keyboard/mouse
		if spec.has("joy_axis"):
			var ev := InputEventJoypadMotion.new()
			ev.axis = int(spec["joy_axis"]) as JoyAxis
			ev.axis_value = float(spec["joy_axis_val"])
			InputMap.action_add_event(action_name, ev)
		if spec.has("joy_btn"):
			var evb := InputEventJoypadButton.new()
			evb.button_index = int(spec["joy_btn"]) as JoyButton
			InputMap.action_add_event(action_name, evb)

func _add_key_event(action_name: String, keycode: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode as Key
	InputMap.action_add_event(action_name, ev)

func _add_mouse_event(action_name: String, button_index: int) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button_index as MouseButton
	InputMap.action_add_event(action_name, ev)

func rebind_action(action_name: String, event: InputEvent) -> void:
	if not DEFAULT_ACTIONS.has(action_name):
		return
	var saved_binds: Dictionary = SaveManager.profile.get("keybinds", {})
	if event is InputEventKey:
		var k := (event as InputEventKey).physical_keycode
		if k == KEY_NONE:
			k = (event as InputEventKey).keycode
		saved_binds[action_name] = {"key": int(k)}
	elif event is InputEventMouseButton:
		saved_binds[action_name] = {"mouse": int((event as InputEventMouseButton).button_index)}
	SaveManager.profile["keybinds"] = saved_binds
	SaveManager.save_profile()
	apply_all_bindings()

func reset_defaults() -> void:
	SaveManager.profile["keybinds"] = {}
	SaveManager.save_profile()
	apply_all_bindings()

func get_binding_display(action_name: String) -> String:
	if not InputMap.has_action(action_name):
		return "-"
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventKey:
			var k := (ev as InputEventKey).physical_keycode
			if k == KEY_NONE:
				k = (ev as InputEventKey).keycode
			return OS.get_keycode_string(k)
		if ev is InputEventMouseButton:
			match (ev as InputEventMouseButton).button_index:
				MOUSE_BUTTON_LEFT: return "Botão Esq."
				MOUSE_BUTTON_RIGHT: return "Botão Dir."
				MOUSE_BUTTON_MIDDLE: return "Botão Meio"
				_: return "Mouse %d" % int((ev as InputEventMouseButton).button_index)
	return "-"
