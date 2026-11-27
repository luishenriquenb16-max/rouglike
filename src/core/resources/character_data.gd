class_name CharacterData
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var title: String = ""
@export var archetype: String = ""
@export_multiline var lore: String = ""
@export var accent_color: Color = Color.WHITE

@export_group("Base Attributes")
@export var max_hp: int = 6
@export var max_armor: int = 5
@export var max_energy: int = 200
@export var move_speed: float = 115.0
@export var base_crit_chance: float = 0.05
@export var armor_regen_delay: float = 4.0
@export var armor_regen_interval: float = 0.8
@export var dash_cooldown: float = 1.6
@export var dash_distance: float = 52.0
@export var has_dash: bool = true

@export_group("Loadout & Skills")
@export var starter_weapon_id: String = "aether_pistol"
@export var skill_ids: PackedStringArray = PackedStringArray()
@export var passive_id: String = ""
@export var passive_name: String = ""
@export_multiline var passive_description: String = ""

@export_group("Progression")
@export var unlocked_by_default: bool = false
@export var unlock_cost: int = 120
@export var sprite_dir: String = ""

func get_upgraded_max_hp(level: int) -> int:
	return max_hp + (1 if level >= 2 else 0) + (1 if level >= 5 else 0)

func get_upgraded_max_armor(level: int) -> int:
	return max_armor + (1 if level >= 3 else 0)

func get_upgraded_max_energy(level: int) -> int:
	return max_energy + (20 if level >= 2 else 0) + (20 if level >= 4 else 0)

func get_cooldown_multiplier(level: int) -> float:
	return 0.88 if level >= 4 else 1.0
