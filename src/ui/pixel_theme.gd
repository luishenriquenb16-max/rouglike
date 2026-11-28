class_name PixelTheme
extends RefCounted
## Unified Pixel-Art Videogame Theme & UI Factory (Soul Knight-inspired).
## Replaces generic flat dashboard rectangles with 9-slice beveled pixel plaques,
## sculpted status bars, crisp un-blurred pixel typography, and cohesive gold/obsidian styling.

static var _cached_theme: Theme = null
static var _pixel_font: Font = null

const COL_GOLD := Color("#FBBF24")
const COL_GOLD_LT := Color("#FEF08A")
const COL_CYAN := Color("#38BDF8")
const COL_CREAM := Color("#F8FAFC")
const COL_MUTED := Color("#94A3B8")
const COL_RED := Color("#F43F5E")
const COL_GREEN := Color("#4ADE80")
const COL_PURPLE := Color("#C084FC")
const COL_OUTLINE := Color(0.05, 0.03, 0.10, 1.0)

static func get_pixel_font() -> Font:
	if _pixel_font != null:
		return _pixel_font
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Consolas", "Lucida Console", "Trebuchet MS", "Segoe UI"])
	sf.font_weight = 700
	sf.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	sf.hinting = TextServer.HINTING_NORMAL
	sf.multichannel_signed_distance_field = false
	_pixel_font = sf
	return _pixel_font

static func make_9slice(res_path: String, margin: int = 5, content_pad: int = 4, modulate_col: Color = Color.WHITE) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = SpriteFramesBuilder.load_texture(res_path)
	sb.texture_margin_left = margin
	sb.texture_margin_top = margin
	sb.texture_margin_right = margin
	sb.texture_margin_bottom = margin
	sb.content_margin_left = content_pad
	sb.content_margin_top = content_pad
	sb.content_margin_right = content_pad
	sb.content_margin_bottom = content_pad
	sb.modulate_color = modulate_col
	return sb

static func get_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme

	var th := Theme.new()
	var fnt := get_pixel_font()
	th.default_font = fnt
	th.default_font_size = 8

	# Label defaults: crisp dark pixel outline on all text
	th.set_color("font_color", "Label", COL_CREAM)
	th.set_color("font_outline_color", "Label", COL_OUTLINE)
	th.set_constant("outline_size", "Label", 2)

	# Button 9-slice videogame states
	var btn_n := make_9slice("res://assets/ui/btn_normal.png", 5, 4)
	var btn_h := make_9slice("res://assets/ui/btn_hover.png", 5, 4)
	var btn_p := make_9slice("res://assets/ui/btn_pressed.png", 5, 4)
	var btn_d := make_9slice("res://assets/ui/btn_disabled.png", 5, 4)
	for cls in ["Button", "OptionButton"]:
		th.set_stylebox("normal", cls, btn_n)
		th.set_stylebox("hover", cls, btn_h)
		th.set_stylebox("pressed", cls, btn_p)
		th.set_stylebox("focus", cls, btn_h)
		th.set_stylebox("disabled", cls, btn_d)
		th.set_color("font_color", cls, COL_CREAM)
		th.set_color("font_hover_color", cls, COL_GOLD_LT)
		th.set_color("font_pressed_color", cls, COL_GOLD)
		th.set_color("font_disabled_color", cls, Color("#64748B"))
		th.set_color("font_outline_color", cls, COL_OUTLINE)
		th.set_constant("outline_size", cls, 2)

	# CheckBox styling
	th.set_color("font_color", "CheckBox", COL_CREAM)
	th.set_color("font_hover_color", "CheckBox", COL_GOLD_LT)
	th.set_color("font_pressed_color", "CheckBox", COL_GREEN)
	th.set_color("font_outline_color", "CheckBox", COL_OUTLINE)
	th.set_constant("outline_size", "CheckBox", 2)

	# LineEdit styling
	var le_bg := make_9slice("res://assets/ui/slot_normal.png", 4, 4)
	var le_fc := make_9slice("res://assets/ui/slot_active.png", 4, 4)
	th.set_stylebox("normal", "LineEdit", le_bg)
	th.set_stylebox("focus", "LineEdit", le_fc)
	th.set_color("font_color", "LineEdit", COL_CREAM)
	th.set_color("caret_color", "LineEdit", COL_GOLD)

	# PanelContainer default
	th.set_stylebox("panel", "PanelContainer", make_9slice("res://assets/ui/panel_window.png", 6, 6))

	# PopupMenu (for OptionButton dropdowns!)
	th.set_stylebox("panel", "PopupMenu", make_9slice("res://assets/ui/panel_hud.png", 5, 4))
	th.set_stylebox("hover", "PopupMenu", make_9slice("res://assets/ui/btn_hover.png", 4, 2))
	th.set_color("font_color", "PopupMenu", COL_CREAM)
	th.set_color("font_hover_color", "PopupMenu", COL_GOLD_LT)

	_cached_theme = th
	return th

static func make_hud_plaque(pos: Vector2, sz: Vector2, pad: int = 4) -> PanelContainer:
	var p := PanelContainer.new()
	p.position = pos
	p.size = sz
	p.theme = get_theme()
	p.add_theme_stylebox_override("panel", make_9slice("res://assets/ui/panel_hud.png", 5, pad))
	return p

static func make_window_plaque(pos: Vector2, sz: Vector2, pad: int = 7) -> PanelContainer:
	var p := PanelContainer.new()
	p.position = pos
	p.size = sz
	p.theme = get_theme()
	p.add_theme_stylebox_override("panel", make_9slice("res://assets/ui/panel_window.png", 6, pad))
	return p

static func make_slot_plaque(sz: Vector2, is_active: bool, tint: Color = Color.WHITE) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = sz
	p.theme = get_theme()
	var tex_path := "res://assets/ui/slot_active.png" if is_active else "res://assets/ui/slot_normal.png"
	p.add_theme_stylebox_override("panel", make_9slice(tex_path, 4, 2, tint))
	return p

static func make_pixel_bar(bar_tex_name: String, height: int = 9) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_stylebox_override("background", make_9slice("res://assets/ui/bar_bg.png", 2, 0))
	b.add_theme_stylebox_override("fill", make_9slice("res://assets/ui/%s.png" % bar_tex_name, 2, 0))
	return b
