class_name WeaponData
extends Resource
## Data-driven Weapon definition supporting 7 major families (10 technical categories),
## 6 rarity tiers (Common -> Mythic), 8 damage elements with cross-reactions, and 15+ distinct mechanics.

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
	MYTHIC,
}

enum ElementType {
	NONE,       # Physical (Impact / Knockback / Rend)
	FIRE,       # Burn DoT + Thermal Combustion
	ICE,        # Chill slow -> Freeze + Shatter reaction
	LIGHTNING,  # Micro-stun + Chain arcs + Overload reaction
	POISON,     # Stacking Venom DoT + Armor Corrosion (-18% defense)
	ARCANE,     # Arcane Resonance (3 stacks detonate Arcane Rupture AoE)
	SHADOW,     # Shadow Curse (+25% dmg taken + Energy/HP leech on kill)
	HOLY,       # Radiant Smite pulse + Purges nearby enemy projectiles
}

@export var id: String = ""
@export var display_name: String = ""
@export var category: Category = Category.PISTOL
@export var subfamily: String = ""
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
@export var enemy_bounce_count: int = 0
@export var homing_strength: float = 0.0
@export var explosion_radius: float = 0.0
@export var leaves_fire_pool: bool = false
@export var chain_lightning_targets: int = 0
@export var boomerang_return: bool = false
@export var split_count: int = 0
@export var split_damage_ratio: float = 0.45
@export var sticky_fuse_time: float = 0.0
@export var vortex_pull_force: float = 0.0
@export var field_duration: float = 0.0
@export var summon_kind: String = ""
@export var max_summons: int = 3
@export var is_mine: bool = false
@export var radial_ring_fire: bool = false
@export var leaves_damage_trail: bool = false
@export var applies_mark: bool = false
@export var charge_slug_mode: bool = false
@export var multi_elements: PackedInt32Array = PackedInt32Array()

@export var melee_arc_degrees: float = 115.0
@export var melee_style: String = "slash" # slash, twin_daggers, spear_thrust, greataxe_cleave, scythe_reap, whip_crack, hammer_slam
@export var combo_finisher: String = ""   # venom_fangs, spin_360, shockwave, crescent_wave, thunder_lance
@export var destroys_projectiles: bool = false
@export var stun_duration: float = 0.0
@export var element: ElementType = ElementType.NONE
@export var element_chance: float = 0.0
@export var last_shot_bonus: float = 1.0
@export var spinup_max_bonus: float = 0.0

@export_group("Visuals & Audio")
@export var sprite_path: String = ""
@export var icon_path: String = ""
@export var projectile_sprite_path: String = ""
@export var projectile_color: Color = Color(0.4, 0.9, 1.0)
@export var sfx_fire: String = "pistol"
@export var sfx_reload: String = "reload"
@export var recoil_px: float = 3.5
@export var grip_offset: Vector2 = Vector2(8.0, 0.0)
@export var muzzle_distance: float = 14.0
@export var shop_price: int = 40

static func rarity_name(r: Rarity) -> String:
	match r:
		Rarity.COMMON: return "Comum"
		Rarity.UNCOMMON: return "Incomum"
		Rarity.RARE: return "Rara"
		Rarity.EPIC: return "Épica"
		Rarity.LEGENDARY: return "Lendária"
		Rarity.MYTHIC: return "Mítica"
	return "Comum"

static func rarity_color(r: Rarity) -> Color:
	match r:
		Rarity.COMMON: return Color("#E2E8F0")
		Rarity.UNCOMMON: return Color("#4ADE80")
		Rarity.RARE: return Color("#38BDF8")
		Rarity.EPIC: return Color("#C084FC")
		Rarity.LEGENDARY: return Color("#FBBF24")
		Rarity.MYTHIC: return Color("#FF3B6B")
	return Color.WHITE

static func category_name(c: Category) -> String:
	match c:
		Category.PISTOL: return "Pistola"
		Category.RIFLE: return "Rifle"
		Category.MACHINEGUN: return "Pesada · Auto"
		Category.SHOTGUN: return "Espingarda"
		Category.SNIPER: return "Precisão"
		Category.ENERGY: return "Energia"
		Category.MAGIC: return "Mágica"
		Category.EXPLOSIVE: return "Pesada · Explosiva"
		Category.MELEE: return "Arma Branca"
		Category.SPECIAL: return "Especial"
	return "Arma"

static func family_name(c: Category) -> String:
	match c:
		Category.PISTOL: return "Pistolas & Revólveres"
		Category.RIFLE, Category.SNIPER: return "Rifles & Precisão"
		Category.SHOTGUN: return "Espingardas"
		Category.MACHINEGUN, Category.EXPLOSIVE, Category.ENERGY: return "Armas Pesadas & Energia"
		Category.MAGIC: return "Armas Mágicas"
		Category.MELEE: return "Armas Brancas"
		Category.SPECIAL: return "Especiais & Experimentais"
	return "Arsenal"

static func element_name(e: ElementType) -> String:
	match e:
		ElementType.FIRE: return "Fogo"
		ElementType.ICE: return "Gelo"
		ElementType.LIGHTNING: return "Raio"
		ElementType.POISON: return "Veneno"
		ElementType.ARCANE: return "Arcano"
		ElementType.SHADOW: return "Sombrio"
		ElementType.HOLY: return "Sagrado"
	return "Físico"

static func element_color(e: ElementType) -> Color:
	match e:
		ElementType.FIRE: return Color("#F97316")
		ElementType.ICE: return Color("#38BDF8")
		ElementType.LIGHTNING: return Color("#FDE047")
		ElementType.POISON: return Color("#4ADE80")
		ElementType.ARCANE: return Color("#2DD4BF")
		ElementType.SHADOW: return Color("#A855F7")
		ElementType.HOLY: return Color("#FEF08A")
	return Color("#CBD5E1")

func estimate_dps() -> float:
	var per_trigger := float(damage * maxi(1, pellets) * maxi(1, burst_count))
	if split_count > 0:
		per_trigger += float(damage) * float(split_count) * split_damage_ratio * float(maxi(1, pellets))
	var crit_f := 1.0 + clampf(crit_chance, 0.0, 1.0) * (crit_multiplier - 1.0)
	var cycle_s := 1.0 / maxf(0.2, fire_rate)
	if fire_mode == FireMode.CHARGE:
		cycle_s = maxf(cycle_s, charge_time + 0.18)
	if magazine_size > 0 and reload_time > 0.0:
		var mag_triggers := maxf(1.0, float(magazine_size) / float(maxi(1, burst_count)))
		var total_time := mag_triggers * cycle_s + reload_time
		return (per_trigger * mag_triggers * crit_f) / maxf(0.1, total_time)
	return (per_trigger * crit_f) / maxf(0.1, cycle_s)

func mechanic_tags() -> PackedStringArray:
	var tags := PackedStringArray()
	if subfamily != "":
		tags.append(subfamily)
	if element != ElementType.NONE:
		tags.append(element_name(element))
	if multi_elements.size() > 1:
		tags.append("Tríade Elemental")
	if fire_mode == FireMode.CHARGE:
		tags.append("Carregável")
	elif fire_mode == FireMode.BURST:
		tags.append("Rajada %dx" % burst_count)
	elif fire_mode == FireMode.CONTINUOUS_LASER:
		tags.append("Feixe Contínuo")
	if pierce_count > 0:
		tags.append("Perfura %d" % pierce_count)
	if bounce_count > 0:
		tags.append("Ricochete %dx" % bounce_count)
	if enemy_bounce_count > 0:
		tags.append("Salta %d Alvos" % enemy_bounce_count)
	if split_count > 0:
		tags.append("Divide em %d" % split_count)
	if homing_strength > 0.0:
		tags.append("Teleguiado")
	if sticky_fuse_time > 0.0:
		tags.append("Detonação %.1fs" % sticky_fuse_time)
	elif explosion_radius > 0.0:
		tags.append("Área %dpx" % int(explosion_radius))
	if vortex_pull_force > 0.0:
		tags.append("Sucção Vórtice")
	if field_duration > 0.0:
		tags.append("Campo %.1fs" % field_duration)
	if summon_kind != "":
		tags.append("Invocação")
	if is_mine:
		tags.append("Armadilha")
	if radial_ring_fire:
		tags.append("Anel 360°")
	if boomerang_return:
		tags.append("Retorno")
	if chain_lightning_targets > 0:
		tags.append("Cadeia %dx" % chain_lightning_targets)
	if applies_mark:
		tags.append("Marcação")
	if combo_finisher != "":
		tags.append("Combo 3x")
	if destroys_projectiles:
		tags.append("Corta Balas")
	return tags
