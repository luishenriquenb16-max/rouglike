class_name WeaponData
extends Resource

enum Category {
	PISTOL,
	RIFLE,
	MACHINEGUN,
	SHOTGUN,
	SNIPER,
	ENERGY,
	MAGIC,
	EXPLOSIVE,
	MELEE,
	SPECIAL,
}

enum FireMode {
	SEMI,
	AUTO,
	BURST,
	CHARGE,
	MELEE,
	LASER,
	CONTINUOUS_LASER,
}

enum Rarity {
	COMMON,
	UNCOMMON,
	RARE,
	EPIC,
	LEGENDARY,
}

enum ElementType {
	NONE,
	FIRE,
	ICE,
	LIGHTNING,
	POISON,
}

@export var id: String = ""
@export var display_name: String = ""
@export var category: Category = Category.PISTOL
@export var fire_mode: FireMode = FireMode.SEMI
@export var rarity: Rarity = Rarity.COMMON
@export_multiline var description: String = ""

@export_group("Combat Stats")
@export var damage: int = 6
@export var fire_rate: float = 3.5 # shots per second
@export var magazine_size: int = 0 # 0 = infinite magazine (uses energy directly or melee)
@export var energy_cost: int = 0
@export var reload_time: float = 1.0
@export var projectile_speed: float = 420.0
@export var attack_range: float = 340.0
@export var spread_degrees: float = 4.0
@export var crit_chance: float = 0.08
@export var crit_multiplier: float = 2.0
@export var knockback: float = 75.0
@export var pellets: int = 1
@export var burst_count: int = 1
@export var burst_interval: float = 0.07
@export var charge_time: float = 0.7

@export_group("Special Mechanics")
@export var pierce_count: int = 0
@export var bounce_count: int = 0
@export var homing_strength: float = 0.0
@export var explosion_radius: float = 0.0
@export var leaves_fire_pool: bool = false
@export var chain_lightning_targets: int = 0
@export var boomerang_return: bool = false
@export var melee_arc_degrees: float = 115.0
@export var destroys_projectiles: bool = false
@export var stun_duration: float = 0.0
@export var element: ElementType = ElementType.NONE
@export var element_chance: float = 0.0
@export var last_shot_bonus: float = 1.0
@export var spinup_max_bonus: float = 0.0

@export_group("Visuals & Audio")
@export var sprite_path: String = ""
@export var projectile_sprite_path: String = ""
@export var projectile_color: Color = Color(0.4, 0.9, 1.0)
@export var sfx_fire: String = "pistol"
@export var sfx_reload: String = "reload"
@export var recoil_px: float = 3.5
@export var shop_price: int = 40

static func rarity_name(r: Rarity) -> String:
	match r:
		Rarity.COMMON: return "Comum"
		Rarity.UNCOMMON: return "Incomum"
		Rarity.RARE: return "Raro"
		Rarity.EPIC: return "Épico"
		Rarity.LEGENDARY: return "Lendário"
	return "Comum"

static func rarity_color(r: Rarity) -> Color:
	match r:
		Rarity.COMMON: return Color("#ECEFF4")
		Rarity.UNCOMMON: return Color("#4ADE80")
		Rarity.RARE: return Color("#38BDF8")
		Rarity.EPIC: return Color("#C084FC")
		Rarity.LEGENDARY: return Color("#FBBF24")
	return Color.WHITE

static func category_name(c: Category) -> String:
	match c:
		Category.PISTOL: return "Pistola"
		Category.RIFLE: return "Rifle"
		Category.MACHINEGUN: return "Metralhadora"
		Category.SHOTGUN: return "Escopeta"
		Category.SNIPER: return "Sniper"
		Category.ENERGY: return "Energia"
		Category.MAGIC: return "Mágica"
		Category.EXPLOSIVE: return "Explosiva"
		Category.MELEE: return "Corpo a Corpo"
		Category.SPECIAL: return "Especial"
	return "Arma"
