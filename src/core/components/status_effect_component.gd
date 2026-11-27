class_name StatusEffectComponent
extends Node
## Manages Burn, Freeze, Shock, Poison, Stun, and Marked status effects on players and enemies.

signal dot_tick(damage: int, element: WeaponData.ElementType)

var is_boss: bool = false
var fire_immune: bool = false

var burn_time: float = 0.0
var _burn_tick: float = 0.0
var burn_dmg: int = 2

var poison_time: float = 0.0
var _poison_tick: float = 0.0
var poison_dmg: int = 2

var freeze_time: float = 0.0
var slow_time: float = 0.0
var stun_time: float = 0.0
var marked_time: float = 0.0

func apply_element(elem: WeaponData.ElementType, duration_mult: float = 1.0, dmg_mult: float = 1.0) -> void:
	var boss_scale := 0.45 if is_boss else 1.0
	match elem:
		WeaponData.ElementType.FIRE:
			if fire_immune:
				return
			burn_time = maxf(burn_time, 3.0 * duration_mult)
			burn_dmg = maxi(1, int(round(2.0 * dmg_mult)))
		WeaponData.ElementType.ICE:
			if freeze_time <= 0.0 and slow_time <= 0.0:
				freeze_time = maxf(freeze_time, 1.8 * duration_mult * boss_scale)
			slow_time = maxf(slow_time, 3.2 * duration_mult)
		WeaponData.ElementType.LIGHTNING:
			stun_time = maxf(stun_time, 0.35 * duration_mult * boss_scale)
		WeaponData.ElementType.POISON:
			poison_time = maxf(poison_time, 4.0 * duration_mult)
			poison_dmg = maxi(1, int(round(2.0 * dmg_mult)))

func apply_stun(dur: float) -> void:
	var boss_scale := 0.35 if is_boss else 1.0
	stun_time = maxf(stun_time, dur * boss_scale)

func apply_mark(dur: float) -> void:
	marked_time = maxf(marked_time, dur)

func cleanse() -> void:
	burn_time = 0.0
	poison_time = 0.0
	freeze_time = 0.0
	slow_time = 0.0
	stun_time = 0.0

func tick(delta: float) -> void:
	if burn_time > 0.0:
		burn_time = maxf(0.0, burn_time - delta)
		_burn_tick += delta
		if _burn_tick >= 0.5:
			_burn_tick = 0.0
			dot_tick.emit(burn_dmg, WeaponData.ElementType.FIRE)

	if poison_time > 0.0:
		poison_time = maxf(0.0, poison_time - delta)
		_poison_tick += delta
		if _poison_tick >= 0.6:
			_poison_tick = 0.0
			dot_tick.emit(poison_dmg, WeaponData.ElementType.POISON)

	if freeze_time > 0.0:
		freeze_time = maxf(0.0, freeze_time - delta)
	if slow_time > 0.0:
		slow_time = maxf(0.0, slow_time - delta)
	if stun_time > 0.0:
		stun_time = maxf(0.0, stun_time - delta)
	if marked_time > 0.0:
		marked_time = maxf(0.0, marked_time - delta)

func is_immobilized() -> bool:
	return freeze_time > 0.0 or stun_time > 0.0

func get_speed_multiplier() -> float:
	if is_immobilized():
		return 0.0
	var mult := 1.0
	if slow_time > 0.0:
		mult *= 0.55
	if poison_time > 0.0:
		mult *= 0.80
	return mult

func get_damage_taken_multiplier() -> float:
	return 1.25 if marked_time > 0.0 else 1.0

func get_visual_tint() -> Color:
	if freeze_time > 0.0:
		return Color(0.55, 0.85, 1.0)
	if burn_time > 0.0:
		return Color(1.0, 0.65, 0.45)
	if poison_time > 0.0:
		return Color(0.65, 1.0, 0.55)
	if marked_time > 0.0:
		return Color(1.0, 0.78, 0.88)
	if stun_time > 0.0:
		return Color(1.0, 1.0, 0.6)
	return Color.WHITE
