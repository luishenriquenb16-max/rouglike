class_name StatModifierComponent
extends Node
## Aggregates CharacterData passives, collected BuffData resources, and active Synergies.

var owned_buff_ids: Array[String] = []
var active_synergies: Array[Dictionary] = []

var bonus_max_hp: int = 0
var bonus_max_armor: int = 0
var bonus_max_energy: int = 0
var move_speed_mult: float = 1.0
var damage_mult: float = 1.0
var fire_rate_mult: float = 1.0
var crit_chance_add: float = 0.0
var spread_mult: float = 1.0
var cooldown_mult: float = 1.0
var armor_regen_speed_mult: float = 1.0
var orb_energy_mult: float = 1.0
var melee_range_mult: float = 1.0
var projectile_speed_mult: float = 1.0
var elemental_damage_mult: float = 1.0
var extra_bounces: int = 0
var max_weapon_slots: int = 2
var revive_speed_mult: float = 1.0

var melee_reflects_bullets: bool = false
var trap_and_contact_immune: bool = false
var fire_and_blast_shield: bool = false
var siphon_on_kills: bool = false
var crit_chain_lightning: bool = false

# Synergy flags
var syn_phantom_slash: bool = false
var syn_elemental_prism: bool = false
var syn_bulwark_pulse: bool = false
var syn_perpetual_font: bool = false

var _passive_id: String = ""
var _char_level: int = 1
var _temp_speed_bonus: float = 0.0
var _temp_damage_bonus: float = 0.0

func setup(passive_id: String, char_level: int) -> void:
	_passive_id = passive_id
	_char_level = char_level
	recalculate()

func add_buff(buff_id: String, peer_id: int = 1) -> Array[Dictionary]:
	if buff_id in owned_buff_ids:
		return []
	var prev_syn_ids: Array[String] = []
	for s in active_synergies:
		prev_syn_ids.append(String(s["id"]))
	owned_buff_ids.append(buff_id)
	recalculate()
	var newly_unlocked: Array[Dictionary] = []
	for s in active_synergies:
		if not (String(s["id"]) in prev_syn_ids):
			newly_unlocked.append(s)
			EventBus.synergy_activated.emit(peer_id, String(s["name"]), String(s["description"]))
	return newly_unlocked

func set_temp_bonuses(speed_pct: float, damage_pct: float) -> void:
	_temp_speed_bonus = speed_pct
	_temp_damage_bonus = damage_pct
	recalculate()

func recalculate() -> void:
	bonus_max_hp = 0
	bonus_max_armor = 0
	bonus_max_energy = int(SaveManager.profile["lobby_upgrades"].get("energy_well", 0)) * 10
	move_speed_mult = 1.0 + _temp_speed_bonus
	damage_mult = 1.0 + _temp_damage_bonus
	fire_rate_mult = 1.0
	crit_chance_add = 0.0
	spread_mult = 1.0
	cooldown_mult = 0.88 if _char_level >= 4 else 1.0
	armor_regen_speed_mult = 1.0
	orb_energy_mult = 1.0
	melee_range_mult = 1.0
	projectile_speed_mult = 1.0
	elemental_damage_mult = 1.0
	extra_bounces = 0
	max_weapon_slots = 2
	revive_speed_mult = 1.0

	melee_reflects_bullets = false
	trap_and_contact_immune = false
	fire_and_blast_shield = false
	siphon_on_kills = false
	crit_chain_lightning = false

	# Character passives
	match _passive_id:
		"cold_aim":
			crit_chance_add += 0.15
			projectile_speed_mult += 0.20
			spread_mult *= 0.80
		"elemental_conduit":
			elemental_damage_mult += 0.25
			orb_energy_mult += 0.40
		"fireproof_suit":
			fire_and_blast_shield = true
			trap_and_contact_immune = true
		"solar_oath":
			revive_speed_mult = 1.50

	var cd_red := 0.0
	for bid in owned_buff_ids:
		var b := ContentDB.get_buff(bid)
		if b == null:
			continue
		bonus_max_hp += b.bonus_max_hp
		bonus_max_armor += b.bonus_max_armor
		bonus_max_energy += b.bonus_max_energy
		move_speed_mult += b.move_speed_pct
		damage_mult += b.damage_pct
		fire_rate_mult += b.fire_rate_pct
		crit_chance_add += b.crit_chance_add
		spread_mult *= b.spread_mult
		cd_red += b.cooldown_reduction_pct
		armor_regen_speed_mult += b.armor_regen_speed_pct
		orb_energy_mult += b.orb_energy_pct
		melee_range_mult += b.melee_range_pct
		extra_bounces += b.extra_bounces
		max_weapon_slots += b.extra_weapon_slots
		elemental_damage_mult += b.elemental_damage_pct
		melee_reflects_bullets = melee_reflects_bullets or b.melee_reflects_bullets
		trap_and_contact_immune = trap_and_contact_immune or b.trap_and_contact_immune
		fire_and_blast_shield = fire_and_blast_shield or b.fire_and_blast_shield
		siphon_on_kills = siphon_on_kills or b.siphon_on_kills
		crit_chain_lightning = crit_chain_lightning or b.crit_chain_lightning

	cooldown_mult *= clampf(1.0 - cd_red, 0.35, 1.0)

	# Resolve synergies
	active_synergies = ContentDB.get_active_synergies(owned_buff_ids)
	syn_phantom_slash = false
	syn_elemental_prism = false
	syn_bulwark_pulse = false
	syn_perpetual_font = false
	for syn in active_synergies:
		match String(syn["id"]):
			"phantom_slash": syn_phantom_slash = true
			"elemental_prism": syn_elemental_prism = true
			"bulwark_pulse": syn_bulwark_pulse = true
			"perpetual_font": syn_perpetual_font = true
