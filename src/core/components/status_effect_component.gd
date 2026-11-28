class_name StatusEffectComponent
extends Node
## Manages 8 Elemental Status Effects & Cross-Element Reactions on enemies and players:
## - FIRE: Burn DoT + Shatter reaction on Frozen targets
## - ICE: Chill slow -> Freeze immobilization + Overload vulnerability
## - LIGHTNING: Shock micro-stun + Superconduct bonus on Chilled/Marked targets
## - POISON: Stacking Venom DoT + Armor Corrosion (+18% incoming damage)
## - ARCANE: Resonance stacks -> 3 stacks trigger Arcane Rupture burst!
## - SHADOW: Shadow Curse (+25% incoming damage + leech energy/echo on kill)
## - HOLY: Radiant Smite burst + projectile purge

signal dot_tick(damage: int, element: WeaponData.ElementType)
signal reaction_triggered(reaction_name: String, bonus_damage: int, element: WeaponData.ElementType)

var is_boss: bool = false
var fire_immune: bool = false

var burn_time: float = 0.0
var _burn_tick: float = 0.0
var burn_dmg: int = 2

var poison_time: float = 0.0
var _poison_tick: float = 0.0
var poison_dmg: int = 2
var poison_stacks: int = 0

var freeze_time: float = 0.0
var slow_time: float = 0.0
var _chill_stacks: int = 0

var stun_time: float = 0.0
var marked_time: float = 0.0
var shadow_curse_time: float = 0.0
var arcane_stacks: int = 0
var arcane_decay_t: float = 0.0

func apply_element(elem: WeaponData.ElementType, duration_mult: float = 1.0, dmg_mult: float = 1.0) -> Dictionary:
	var boss_scale := 0.45 if is_boss else 1.0
	var out := {"reaction": "", "bonus_dmg": 0}

	match elem:
		WeaponData.ElementType.FIRE:
			if fire_immune:
				return out
			# Cross-reaction: FIRE hitting FROZEN enemy -> SHATTER (Estilhaçar Térmico)!
			if freeze_time > 0.0:
				freeze_time = 0.0
				var sh_dmg := maxi(6, int(round(12.0 * dmg_mult)))
				out["reaction"] = "ESTILHAÇAR!"
				out["bonus_dmg"] = sh_dmg
				reaction_triggered.emit("ESTILHAÇAR!", sh_dmg, elem)
			burn_time = maxf(burn_time, 3.0 * duration_mult)
			burn_dmg = maxi(1, int(round(2.2 * dmg_mult)))

		WeaponData.ElementType.ICE:
			_chill_stacks += 1
			slow_time = maxf(slow_time, 3.4 * duration_mult)
			if freeze_time <= 0.0 and (_chill_stacks >= 2 or not is_boss):
				_chill_stacks = 0
				freeze_time = maxf(freeze_time, 1.55 * duration_mult * boss_scale)

		WeaponData.ElementType.LIGHTNING:
			stun_time = maxf(stun_time, 0.32 * duration_mult * boss_scale)
			# Cross-reaction: LIGHTNING on Chilled/Frozen or Poisoned target -> SOBRECARGA!
			if slow_time > 0.0 or poison_time > 0.0:
				var ov_dmg := maxi(4, int(round(8.0 * dmg_mult)))
				out["reaction"] = "SOBRECARGA!"
				out["bonus_dmg"] = ov_dmg
				reaction_triggered.emit("SOBRECARGA!", ov_dmg, elem)

		WeaponData.ElementType.POISON:
			poison_stacks = mini(4, poison_stacks + 1)
			poison_time = maxf(poison_time, 4.2 * duration_mult)
			poison_dmg = maxi(1, int(round((1.5 + 0.8 * float(poison_stacks)) * dmg_mult)))

		WeaponData.ElementType.ARCANE:
			arcane_stacks += 1
			arcane_decay_t = 4.0 * duration_mult
			if arcane_stacks >= 3:
				arcane_stacks = 0
				arcane_decay_t = 0.0
				var arc_dmg := maxi(8, int(round(14.0 * dmg_mult)))
				out["reaction"] = "RUPTURA ARCANA!"
				out["bonus_dmg"] = arc_dmg
				reaction_triggered.emit("RUPTURA ARCANA!", arc_dmg, elem)

		WeaponData.ElementType.SHADOW:
			shadow_curse_time = maxf(shadow_curse_time, 4.5 * duration_mult)
			marked_time = maxf(marked_time, 4.5 * duration_mult)

		WeaponData.ElementType.HOLY:
			var smite := maxi(3, int(round(5.0 * dmg_mult)))
			if shadow_curse_time > 0.0:
				shadow_curse_time = 0.0
				smite *= 2
				out["reaction"] = "EXPURGO SOLAR!"
			out["bonus_dmg"] = smite

	return out

func apply_stun(dur: float) -> void:
	var boss_scale := 0.35 if is_boss else 1.0
	stun_time = maxf(stun_time, dur * boss_scale)

func apply_mark(dur: float) -> void:
	marked_time = maxf(marked_time, dur)

func is_shadow_cursed() -> bool:
	return shadow_curse_time > 0.0

func cleanse() -> void:
	burn_time = 0.0
	poison_time = 0.0
	poison_stacks = 0
	freeze_time = 0.0
	slow_time = 0.0
	stun_time = 0.0
	shadow_curse_time = 0.0
	arcane_stacks = 0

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
		if _poison_tick >= 0.55:
			_poison_tick = 0.0
			dot_tick.emit(poison_dmg, WeaponData.ElementType.POISON)
		if poison_time <= 0.0:
			poison_stacks = 0

	if arcane_decay_t > 0.0:
		arcane_decay_t = maxf(0.0, arcane_decay_t - delta)
		if arcane_decay_t <= 0.0:
			arcane_stacks = 0

	if freeze_time > 0.0:
		freeze_time = maxf(0.0, freeze_time - delta)
	if slow_time > 0.0:
		slow_time = maxf(0.0, slow_time - delta)
	if stun_time > 0.0:
		stun_time = maxf(0.0, stun_time - delta)
	if marked_time > 0.0:
		marked_time = maxf(0.0, marked_time - delta)
	if shadow_curse_time > 0.0:
		shadow_curse_time = maxf(0.0, shadow_curse_time - delta)

func is_immobilized() -> bool:
	return freeze_time > 0.0 or stun_time > 0.0

func get_speed_multiplier() -> float:
	if is_immobilized():
		return 0.0
	var mult := 1.0
	if slow_time > 0.0:
		mult *= 0.54
	if poison_time > 0.0:
		mult *= 0.84
	return mult

func get_damage_taken_multiplier() -> float:
	var mult := 1.0
	if marked_time > 0.0 or shadow_curse_time > 0.0:
		mult += 0.25
	if poison_time > 0.0:
		mult += 0.18 # Armor corrosion
	return mult

func get_visual_tint() -> Color:
	if freeze_time > 0.0:
		return Color(0.55, 0.86, 1.0)
	if burn_time > 0.0:
		return Color(1.0, 0.65, 0.44)
	if shadow_curse_time > 0.0:
		return Color(0.84, 0.62, 1.0)
	if poison_time > 0.0:
		return Color(0.65, 1.0, 0.55)
	if arcane_stacks > 0:
		return Color(0.62, 0.98, 0.92)
	if marked_time > 0.0:
		return Color(1.0, 0.78, 0.88)
	if stun_time > 0.0:
		return Color(1.0, 1.0, 0.6)
	return Color.WHITE
