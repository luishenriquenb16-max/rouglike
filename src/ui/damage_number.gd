class_name DamageNumber
extends Node2D
## Floating pixel-crisp combat text (white = normal, gold = crit, green = heal/energy, red = damage taken).

var _vel: Vector2 = Vector2(0.0, -34.0)
var _life: float = 0.65
var _age: float = 0.0
var _label: Label

func setup(text: String, color: Color, is_crit: bool = false) -> void:
	z_index = 120
	_label = Label.new()
	_label.text = text + ("!" if is_crit else "")
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-24, -10)
	_label.size = Vector2(48, 16)
	_label.add_theme_color_override("font_color", color)
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08, 1.0))
	_label.add_theme_constant_override("outline_size", 3)
	_label.add_theme_font_size_override("font_size", 10 if is_crit else 8)
	add_child(_label)
	_vel = Vector2(randf_range(-14.0, 14.0), -42.0 if is_crit else -30.0)
	if is_crit:
		scale = Vector2(1.25, 1.25)

func _process(delta: float) -> void:
	_age += delta
	position += _vel * delta
	_vel.y += 65.0 * delta
	if is_crit_scale():
		scale = scale.lerp(Vector2.ONE, minf(1.0, delta * 10.0))
	modulate.a = clampf(1.0 - (_age / _life) * 0.9, 0.0, 1.0)
	if _age >= _life:
		queue_free()

func is_crit_scale() -> bool:
	return scale.x > 1.01
