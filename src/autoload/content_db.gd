extends Node
## Central registry loading all data-driven Custom Resources (.tres) for characters,
## skills, weapons, enemies, bosses, buffs, synergies, and biomes.

var characters: Dictionary = {}
var skills: Dictionary = {}
var weapons: Dictionary = {}
var enemies: Dictionary = {}
var buffs: Dictionary = {}
var biomes: Dictionary = {}

var character_order: Array[String] = ["vanguard", "deadeye", "arcanist", "phantom", "artificer", "aegis"]

const SYNERGIES := [
	{
		"id": "phantom_slash",
		"name": "Corte Fantasma",
		"tags": ["melee", "crit"],
		"description": "Golpes críticos corpo a corpo lançam onda cortante perfurante à distância.",
	},
	{
		"id": "elemental_prism",
		"name": "Prisma Elemental",
		"tags": ["ricochet", "elemental"],
		"description": "Cada ricochete em parede aumenta o dano do projétil em +25%.",
	},
	{
		"id": "bulwark_pulse",
		"name": "Baluarte",
		"tags": ["shield", "vitality"],
		"description": "Ao quebrar a armadura, libera pulso que apaga projéteis inimigos próximos.",
	},
	{
		"id": "perpetual_font",
		"name": "Fonte Perpétua",
		"tags": ["energy", "cooldown"],
		"description": "Usar sua habilidade ativa restaura 15% da Energia Máxima.",
	},
]

func _ready() -> void:
	reload_all()

func reload_all() -> void:
	characters.clear()
	skills.clear()
	weapons.clear()
	enemies.clear()
	buffs.clear()
	biomes.clear()

	_load_dir("res://data/characters", characters)
	_load_dir("res://data/skills", skills)
	_load_dir("res://data/weapons", weapons)
	_load_dir("res://data/enemies", enemies)
	_load_dir("res://data/buffs", buffs)
	_load_dir("res://data/biomes", biomes)

func _load_dir(dir_path: String, target: Dictionary) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir():
			var clean := fname
			if clean.ends_with(".remap"):
				clean = clean.trim_suffix(".remap")
			if clean.ends_with(".tres"):
				var res := ResourceLoader.load(dir_path + "/" + clean)
				if res != null and "id" in res and String(res.id) != "":
					target[String(res.id)] = res
		fname = dir.get_next()
	dir.list_dir_end()

func get_character(id: String) -> CharacterData:
	return characters.get(id, characters.get("vanguard")) as CharacterData

func get_skill(id: String) -> SkillData:
	return skills.get(id) as SkillData

func get_skills_for_character(char_id: String) -> Array[SkillData]:
	var result: Array[SkillData] = []
	var ch := get_character(char_id)
	if ch != null:
		for sid in ch.skill_ids:
			var sk := get_skill(sid)
			if sk != null:
				result.append(sk)
	return result

func get_weapon(id: String) -> WeaponData:
	return weapons.get(id, weapons.get("aether_pistol")) as WeaponData

func get_enemy(id: String) -> EnemyData:
	return enemies.get(id) as EnemyData

func get_buff(id: String) -> BuffData:
	return buffs.get(id) as BuffData

func get_biome(id: String) -> BiomeData:
	return biomes.get(id, biomes.get("crypt")) as BiomeData

func get_biome_by_world(world_idx: int) -> BiomeData:
	var w := ((world_idx - 1) % 3) + 1
	for b in biomes.values():
		var bd := b as BiomeData
		if bd != null and bd.world_index == w:
			return bd
	return get_biome("crypt")

func get_all_weapons() -> Array[WeaponData]:
	var out: Array[WeaponData] = []
	for w in weapons.values():
		out.append(w as WeaponData)
	out.sort_custom(func(a: WeaponData, b: WeaponData) -> bool: return a.id < b.id)
	return out

func pick_random_weapon(rng: RandomNumberGenerator, world_idx: int = 1, min_rarity: int = 0) -> WeaponData:
	var weights := {
		WeaponData.Rarity.COMMON: maxf(10.0, 48.0 - (world_idx - 1) * 12.0),
		WeaponData.Rarity.UNCOMMON: 30.0,
		WeaponData.Rarity.RARE: 16.0 + (world_idx - 1) * 5.0,
		WeaponData.Rarity.EPIC: 8.0 + (world_idx - 1) * 5.0,
		WeaponData.Rarity.LEGENDARY: 3.0 + (world_idx - 1) * 4.0,
	}
	var pool: Array[WeaponData] = []
	var total_w := 0.0
	for w_var in weapons.values():
		var w := w_var as WeaponData
		if w == null or int(w.rarity) < min_rarity:
			continue
		pool.append(w)
		total_w += float(weights.get(w.rarity, 10.0))
	if pool.is_empty():
		return get_weapon("aether_pistol")
	var roll := rng.randf() * total_w
	var acc := 0.0
	for w in pool:
		acc += float(weights.get(w.rarity, 10.0))
		if roll <= acc:
			return w
	return pool[pool.size() - 1]

func pick_buff_choices(rng: RandomNumberGenerator, owned_ids: Array, count: int = 3) -> Array[BuffData]:
	var pool: Array[BuffData] = []
	for b_var in buffs.values():
		var b := b_var as BuffData
		if b != null and not (b.id in owned_ids):
			pool.append(b)
	pool.sort_custom(func(a: BuffData, b: BuffData) -> bool: return a.id < b.id)
	# Deterministic shuffle using provided rng
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var out: Array[BuffData] = []
	for i in mini(count, pool.size()):
		out.append(pool[i])
	return out

func get_active_synergies(owned_buff_ids: Array) -> Array[Dictionary]:
	var tags: Dictionary = {}
	for bid in owned_buff_ids:
		var b := get_buff(String(bid))
		if b != null and b.synergy_tag != "":
			tags[b.synergy_tag] = true
	var active: Array[Dictionary] = []
	for syn in SYNERGIES:
		var ok := true
		for t in syn["tags"]:
			if not tags.has(t):
				ok = false
				break
		if ok:
			active.append(syn)
	return active
