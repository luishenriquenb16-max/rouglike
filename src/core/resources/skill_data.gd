class_name SkillData
extends Resource

enum SkillBehavior {
	SEISMIC_RUSH,
	VOLCANIC_RUPTURE,
	PIERCING_BARRAGE,
	ORBITAL_SNIPE,
	FROST_NOVA,
	STELLAR_ORBS,
	SHADOW_VEIL,
	DIMENSIONAL_BLINK,
	AUTO_TURRET,
	SENTINEL_DRONE,
	SANCTUARY_DOME,
	VITAL_SANCTUARY,
}

@export var id: String = ""
@export var display_name: String = ""
@export var character_id: String = ""
@export var behavior: SkillBehavior = SkillBehavior.SEISMIC_RUSH
@export_multiline var description: String = ""
@export var cooldown: float = 6.0
@export var duration: float = 1.0
@export var energy_cost: int = 0
@export var radius: float = 80.0
@export var damage: int = 20
@export var heal_amount: int = 0
@export var unlocked_by_default: bool = true
@export var unlock_cost: int = 100
@export var icon_path: String = ""
@export var accent_color: Color = Color(0.3, 0.85, 1.0)
@export var sfx_name: String = "skill_cast"
