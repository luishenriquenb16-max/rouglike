class_name EnemyData
extends Resource
## Enemy & Boss data resource separating navigation foot-collider from anatomical combat hurtbox.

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
	FLANK_SWARMER,
	GUARDIAN_PROTECTOR,
	HAZARD_CASTER,
	ELEMENTAL_WEAVER,
	BLINK_ASSASSIN,
	BERSERK_CASTER,
	VOID_SUPPRESSOR,
	BOSS_TREANT,
	BOSS_SPECTER,
	BOSS_CORSAIR,
	BOSS_ARCHON,
	BOSS_SOVEREIGN,
}

enum HurtboxShape {
	CIRCLE,
	RECT,
	CAPSULE,
}

@export var id: String = ""
@export var display_name: String = ""
@export var biome_id: String = "crypt"
@export var ai_type: AIType = AIType.MELEE_CHASER
@export var is_boss: bool = false
@export var sprite_cell_size: int = 32

@export_group("Stats")
@export var max_hp: int = 20
@export var max_armor: int = 0
@export var damage: int = 2
@export var move_speed: float = 58.0
@export var detection_range: float = 280.0
@export var attack_range: float = 140.0
@export var preferred_distance: float = 90.0
@export var attack_cooldown: float = 1.6
@export var telegraph_time: float = 0.45
@export var projectile_speed: float = 165.0
@export var collision_radius: float = 5.5 # Navigation / wall foot collider at (0, 0)

@export_group("Anatomical Combat Hurtbox")
@export var hurtbox_shape: HurtboxShape = HurtboxShape.CAPSULE
@export var hurtbox_offset: Vector2 = Vector2(0, -10)
@export var hurtbox_size: Vector2 = Vector2(15, 21) # Circle uses x as diameter (or radius=x*0.5); Rect/Capsule use width=x, height=y

@export_group("Rewards & Visuals")
@export var coin_min: int = 1
@export var coin_max: int = 3
@export var coin_drop_chance: float = 0.85
@export var energy_orbs: int = 1
@export var crystal_reward: int = 0
@export var sprite_dir: String = ""
@export var accent_color: Color = Color(0.9, 0.25, 0.35)
@export var threat_weight: int = 1
@export var role_tag: String = "frontline" # frontline, ranged, flanker, support, elite_heavy
