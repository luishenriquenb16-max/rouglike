class_name EnemyData
extends Resource

enum AIType {
	MELEE_CHASER,
	RANGED_STRAFER,
	COVER_BURSTER,
	EXPLODING_HOPPER,
	SHIELD_CORSAIR,
	BOMB_LOBBER,
	STATIC_TURRET,
	DODGING_ZAPPER,
	LASER_SNIPER,
	DRONE_SUMMONER,
	ARMORED_COLOSSUS,
	BOSS_SPECTER,
	BOSS_CORSAIR,
	BOSS_ARCHON,
}

@export var id: String = ""
@export var display_name: String = ""
@export var biome_id: String = "crypt"
@export var ai_type: AIType = AIType.MELEE_CHASER
@export var is_boss: bool = false

@export_group("Stats")
@export var max_hp: int = 20
@export var max_armor: int = 0
@export var damage: int = 2
@export var move_speed: float = 58.0
@export var detection_range: float = 260.0
@export var attack_range: float = 140.0
@export var preferred_distance: float = 90.0
@export var attack_cooldown: float = 1.6
@export var telegraph_time: float = 0.45
@export var projectile_speed: float = 165.0
@export var collision_radius: float = 6.0

@export_group("Rewards & Visuals")
@export var coin_min: int = 2
@export var coin_max: int = 4
@export var energy_orbs: int = 1
@export var crystal_reward: int = 0
@export var sprite_dir: String = ""
@export var accent_color: Color = Color(0.9, 0.25, 0.35)
@export var threat_weight: int = 1
