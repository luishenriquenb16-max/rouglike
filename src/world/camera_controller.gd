class_name CameraController
extends Camera2D
## Smooth top-down follow camera with mouse look-ahead and trauma-based screen shake.

var target: Node2D = null
var _shake_intensity: float = 0.0
var _shake_time: float = 0.0
var _shake_total: float = 0.1

func _ready() -> void:
	zoom = Vector2(1.15, 1.15)
	position_smoothing_enabled = false
	EventBus.camera_shake_requested.connect(add_shake)

func add_shake(intensity: float, duration: float) -> void:
	if not bool(SaveManager.profile.get("video", {}).get("screen_shake", true)):
		return
	if intensity >= _shake_intensity:
		_shake_intensity = intensity
		_shake_time = duration
		_shake_total = maxf(0.05, duration)

func _physics_process(delta: float) -> void:
	if is_instance_valid(target):
		var mouse_world := get_global_mouse_position()
		var look_ahead := (mouse_world - target.global_position) * 0.12
		if look_ahead.length() > 24.0:
			look_ahead = look_ahead.normalized() * 24.0
		var desired := target.global_position + look_ahead
		global_position = global_position.lerp(desired, clampf(delta * 10.0, 0.0, 1.0))

	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		var mag := _shake_intensity * (_shake_time / _shake_total)
		offset = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
	else:
		_shake_intensity = 0.0
		offset = Vector2.ZERO
