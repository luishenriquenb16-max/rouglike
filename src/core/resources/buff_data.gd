class_name BuffData
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var category: String = "Ataque"
@export var rarity: WeaponData.Rarity = WeaponData.Rarity.COMMON
@export_multiline var description: String = ""
@export var icon_path: String = ""
@export var synergy_tag: String = ""

@export_group("Numeric Modifiers")
@export var bonus_max_hp: int = 0
@export var bonus_max_armor: int = 0
@export var bonus_max_energy: int = 0
@export var move_speed_pct: float = 0.0
@export var damage_pct: float = 0.0
@export var fire_rate_pct: float = 0.0
@export var crit_chance_add: float = 0.0
@export var spread_mult: float = 1.0
@export var cooldown_reduction_pct: float = 0.0
@export var armor_regen_speed_pct: float = 0.0
@export var orb_energy_pct: float = 0.0
@export var melee_range_pct: float = 0.0
@export var extra_bounces: int = 0
@export var extra_weapon_slots: int = 0
@export var elemental_damage_pct: float = 0.0

@export_group("Boolean Flags")
@export var melee_reflects_bullets: bool = false
@export var trap_and_contact_immune: bool = false
@export var fire_and_blast_shield: bool = false
@export var siphon_on_kills: bool = false
@export var crit_chain_lightning: bool = false
