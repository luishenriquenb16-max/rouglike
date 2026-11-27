class_name HealthComponent
extends Node
## Manages HP, Armor (with auto-regeneration & Shield Gating), Energy, i-frames, and Downed/Revive states.

signal stats_changed()
signal damaged(amount: int, hit_armor: bool, hit_hp: bool)
signal armor_broken()
signal armor_regenerated()
signal downed_state_changed(is_downed: bool)
signal died()

var max_hp: int = 6
var hp: int = 6
var max_armor: int = 5
var armor: int = 5
var max_energy: int = 200
var energy: int = 200

var armor_regen_delay: float = 4.0
var armor_regen_interval: float = 0.8
var shield_gating_enabled: bool = true
var extra_iframe_bonus: float = 0.0
var is_player: bool = false

var is_downed: bool = false
var is_dead: bool = false
var revive_progress: float = 0.0
var invuln_timer: float = 0.0
var _time_since_hit: float = 99.0
var _regen_accum: float = 0.0
var armor_regen_speed_mult: float = 1.0
var temp_shield_bonus: float = 0.0 # >0 when standing inside Sanctuary Dome

func configure(p_hp: int, p_armor: int, p_energy: int, p_is_player: bool = false, p_regen_delay: float = 4.0, p_regen_int: float = 0.8) -> void:
	max_hp = maxi(1, p_hp)
	hp = max_hp
	max_armor = maxi(0, p_armor)
	armor = max_armor
	max_energy = maxi(0, p_energy)
	energy = max_energy
	is_player = p_is_player
	armor_regen_delay = p_regen_delay
	armor_regen_interval = p_regen_int
	is_downed = false
	is_dead = false
	revive_progress = 0.0
	invuln_timer = 0.0
	_time_since_hit = 99.0
	stats_changed.emit()

func tick(delta: float) -> void:
	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - delta)
	if not is_player or is_downed or is_dead:
		return
	if armor < max_armor:
		var mult := armor_regen_speed_mult + temp_shield_bonus
		_time_since_hit += delta * mult
		var eff_delay := armor_regen_delay / maxf(0.5, mult)
		if _time_since_hit >= eff_delay:
			_regen_accum += delta * mult
			if _regen_accum >= armor_regen_interval:
				_regen_accum = 0.0
				armor = mini(max_armor, armor + 1)
				armor_regenerated.emit()
				stats_changed.emit()

func take_damage(amount: int, ignore_armor: bool = false, allow_downed: bool = false) -> Dictionary:
	var result := {"applied": 0, "hit_armor": false, "hit_hp": false, "armor_broke": false, "downed": false, "died": false}
	if amount <= 0 or is_dead or is_downed:
		return result
	if is_player and invuln_timer > 0.0:
		return result

	_time_since_hit = 0.0
	_regen_accum = 0.0

	var remaining := amount
	if not ignore_armor and armor > 0:
		result["hit_armor"] = true
		if remaining >= armor:
			var overflow := remaining - armor
			armor = 0
			result["armor_broke"] = true
			armor_broken.emit()
			if is_player:
				if shield_gating_enabled and GameManager.difficulty == "normal":
					remaining = 0
					invuln_timer = 0.5 + extra_iframe_bonus
				elif shield_gating_enabled and overflow <= max_armor:
					remaining = 0
					invuln_timer = 0.4 + extra_iframe_bonus
				else:
					remaining = int(ceil(float(overflow) * 0.5))
			else:
				remaining = overflow
		else:
			armor -= remaining
			remaining = 0
			if is_player:
				invuln_timer = 0.25

	if remaining > 0:
		hp = maxi(0, hp - remaining)
		result["hit_hp"] = true
		if is_player:
			invuln_timer = 0.6 + extra_iframe_bonus

	result["applied"] = amount
	damaged.emit(amount, result["hit_armor"], result["hit_hp"])

	if hp <= 0:
		if is_player and allow_downed:
			is_downed = true
			revive_progress = 0.0
			result["downed"] = true
			downed_state_changed.emit(true)
		else:
			is_dead = true
			result["died"] = true
			died.emit()

	stats_changed.emit()
	return result

func heal(amount: int) -> int:
	if amount <= 0 or is_dead or is_downed:
		return 0
	var before := hp
	hp = mini(max_hp, hp + amount)
	if hp != before:
		stats_changed.emit()
	return hp - before

func add_armor(amount: int) -> int:
	if amount <= 0 or is_dead:
		return 0
	var before := armor
	armor = mini(max_armor, armor + amount)
	if armor != before:
		stats_changed.emit()
	return armor - before

func spend_energy(cost: int) -> bool:
	if cost <= 0:
		return true
	if energy < cost:
		return false
	energy -= cost
	stats_changed.emit()
	return true

func restore_energy(amount: int) -> int:
	if amount <= 0:
		return 0
	var before := energy
	energy = mini(max_energy, energy + amount)
	if energy != before:
		stats_changed.emit()
	return energy - before

func advance_revive(delta: float, speed_mult: float = 1.0) -> bool:
	if not is_downed:
		return false
	revive_progress = minf(1.0, revive_progress + (delta / 3.0) * speed_mult)
	if revive_progress >= 1.0:
		revive(0.5, true)
		return true
	return false

func revive(hp_ratio: float = 0.5, full_armor: bool = true) -> void:
	is_downed = false
	is_dead = false
	revive_progress = 0.0
	hp = maxi(1, int(round(float(max_hp) * hp_ratio)))
	if full_armor:
		armor = max_armor
	invuln_timer = 1.6
	downed_state_changed.emit(false)
	stats_changed.emit()

func to_dict() -> Dictionary:
	return {
		"hp": hp, "max_hp": max_hp,
		"armor": armor, "max_armor": max_armor,
		"energy": energy, "max_energy": max_energy,
		"downed": is_downed, "dead": is_dead,
		"revive": revive_progress,
	}
