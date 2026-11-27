extends SceneTree
## Generates all .tres Custom Resource data files into res://data/ natively via Godot 4.

func _initialize() -> void:
	print("Generating Aether Crypt .tres data resources...")
	_ensure_dirs()
	_gen_characters()
	_gen_skills()
	_gen_weapons()
	_gen_enemies_and_bosses()
	_gen_buffs()
	_gen_biomes()
	print("All .tres resources generated successfully!")
	quit(0)

func _ensure_dirs() -> void:
	for d in ["data/characters", "data/skills", "data/weapons", "data/enemies", "data/buffs", "data/biomes"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + d))

func _save(res: Resource, path: String) -> void:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("Failed saving %s (err=%d)" % [path, err])

func _gen_characters() -> void:
	var defs := [
		{
			"id": "vanguard", "name": "Kael", "title": "Vanguard", "arch": "Guerreiro",
			"lore": "Veterano da Guarda de Ferro que empunha aço contra hordas arcanas na linha de frente.",
			"color": Color("#3B82F6"), "hp": 8, "armor": 6, "energy": 160, "speed": 112.0, "crit": 0.05,
			"weapon": "iron_saber", "skills": ["seismic_rush", "volcanic_rupture"],
			"passive_id": "iron_skin", "passive_name": "Pele de Aço",
			"passive_desc": "+0.4s de invulnerabilidade ao quebrar armadura e resistência a empurrão.",
			"unlocked": true, "cost": 0,
		},
		{
			"id": "deadeye", "name": "Lyra", "title": "Deadeye", "arch": "Atirador",
			"lore": "Caçadora de relíquias com precisão letal e reflexos calibrados por lentes de Aether.",
			"color": Color("#22C55E"), "hp": 6, "armor": 5, "energy": 200, "speed": 118.0, "crit": 0.15,
			"weapon": "aether_pistol", "skills": ["piercing_barrage", "orbital_snipe"],
			"passive_id": "cold_aim", "passive_name": "Mira Fria",
			"passive_desc": "+15% chance de crítico e projéteis 20% mais velozes e precisos.",
			"unlocked": true, "cost": 0,
		},
		{
			"id": "arcanist", "name": "Orin", "title": "Arcanist", "arch": "Mago",
			"lore": "Estudioso das estrelas quebradas capaz de canalizar gelo e orbes celestes em sincronia com armas.",
			"color": Color("#6366F1"), "hp": 5, "armor": 5, "energy": 260, "speed": 112.0, "crit": 0.08,
			"weapon": "starlight_staff", "skills": ["frost_nova", "stellar_orbs"],
			"passive_id": "elemental_conduit", "passive_name": "Conduíte Elemental",
			"passive_desc": "+25% dano elemental e orbes azuis restauram +40% de energia extra.",
			"unlocked": false, "cost": 100,
		},
		{
			"id": "phantom", "name": "Vex", "title": "Phantom", "arch": "Assassino",
			"lore": "Sombra ágil das criptas que desaparece no ar e encadeia golpes críticos fulminantes.",
			"color": Color("#A855F7"), "hp": 5, "armor": 4, "energy": 180, "speed": 132.0, "crit": 0.12,
			"weapon": "wind_katana", "skills": ["shadow_veil", "dimensional_blink"],
			"passive_id": "shadow_agility", "passive_name": "Agilidade Sombria",
			"passive_desc": "Velocidade superior; cada abate reduz o cooldown da habilidade e esquiva em 1.0s.",
			"unlocked": false, "cost": 120,
		},
		{
			"id": "artificer", "name": "Bram", "title": "Artificer", "arch": "Engenheiro",
			"lore": "Inventor pragmático que constrói torres autônomas e drones de suporte sob fogo pesado.",
			"color": Color("#F97316"), "hp": 6, "armor": 6, "energy": 200, "speed": 110.0, "crit": 0.06,
			"weapon": "assault_carbine", "skills": ["auto_turret", "sentinel_drone"],
			"passive_id": "fireproof_suit", "passive_name": "Traje Ignífugo",
			"passive_desc": "Imunidade a fogo, armadilhas de chão e dano próprio de explosões.",
			"unlocked": false, "cost": 140,
		},
		{
			"id": "aegis", "name": "Sera", "title": "Aegis", "arch": "Guardião",
			"lore": "Paladina solar dedicada a erguer barreiras impenetráveis e restaurar aliados na batalha.",
			"color": Color("#FBBF24"), "hp": 7, "armor": 8, "energy": 180, "speed": 108.0, "crit": 0.05,
			"weapon": "seismic_hammer", "skills": ["sanctuary_dome", "vital_sanctuary"],
			"passive_id": "solar_oath", "passive_name": "Juramento Solar",
			"passive_desc": "Ressuscita aliados 50% mais rápido e concede escudo temporário ao aliado revivido.",
			"unlocked": false, "cost": 150,
		},
	]
	for d in defs:
		var c := CharacterData.new()
		c.id = d["id"]
		c.display_name = d["name"]
		c.title = d["title"]
		c.archetype = d["arch"]
		c.lore = d["lore"]
		c.accent_color = d["color"]
		c.max_hp = d["hp"]
		c.max_armor = d["armor"]
		c.max_energy = d["energy"]
		c.move_speed = d["speed"]
		c.base_crit_chance = d["crit"]
		c.starter_weapon_id = d["weapon"]
		c.skill_ids = PackedStringArray(d["skills"])
		c.passive_id = d["passive_id"]
		c.passive_name = d["passive_name"]
		c.passive_description = d["passive_desc"]
		c.unlocked_by_default = d["unlocked"]
		c.unlock_cost = d["cost"]
		c.sprite_dir = "res://assets/characters/" + c.id
		_save(c, "res://data/characters/%s.tres" % c.id)

func _gen_skills() -> void:
	var defs := [
		["seismic_rush", "Investida Sísmica", "vanguard", SkillData.SkillBehavior.SEISMIC_RUSH, 5.0, 0.45, 0, 56.0, 22, 0, true, 0, Color("#EF4444"), "skill_cast", "Avança rapidamente na direção da mira causando dano, empurrão e apagando projéteis frontais."],
		["volcanic_rupture", "Ruptura Vulcânica", "vanguard", SkillData.SkillBehavior.VOLCANIC_RUPTURE, 7.0, 0.25, 0, 96.0, 30, 0, false, 80, Color("#F97316"), "explosion", "Golpeia o solo gerando explosão flamejante em área que queima e empurra inimigos."],
		["piercing_barrage", "Rajada Perfurante", "deadeye", SkillData.SkillBehavior.PIERCING_BARRAGE, 6.0, 0.5, 0, 240.0, 12, 0, true, 0, Color("#22D3EE"), "rifle", "Dispara leque de 5 projéteis rápidos perfurantes que ricocheteiam e marcam alvos."],
		["orbital_snipe", "Tiro Orbital", "deadeye", SkillData.SkillBehavior.ORBITAL_SNIPE, 8.0, 0.3, 0, 420.0, 45, 0, false, 80, Color("#38BDF8"), "railgun", "Dispara feixe de precisão de crítico garantido atravessando todos os inimigos em linha."],
		["frost_nova", "Nova Glacial", "arcanist", SkillData.SkillBehavior.FROST_NOVA, 6.5, 3.0, 0, 110.0, 16, 0, true, 0, Color("#7DD3FC"), "freeze", "Expande anel de gelo que congela inimigos próximos e desacelera sobreviventes."],
		["stellar_orbs", "Orbes Estelares", "arcanist", SkillData.SkillBehavior.STELLAR_ORBS, 8.0, 7.0, 0, 44.0, 10, 0, false, 90, Color("#2DD4BF"), "magic", "Invoca 3 estrelas orbitais que atacam em sincronia com seus disparos e ampliam sua arma."],
		["shadow_veil", "Véu Sombrio", "phantom", SkillData.SkillBehavior.SHADOW_VEIL, 7.5, 3.5, 0, 48.0, 18, 0, true, 0, Color("#C084FC"), "skill_cast", "Fica invisível ganhando velocidade; o próximo ataque causa crítico garantido (2.5x)."],
		["dimensional_blink", "Salto Dimensional", "phantom", SkillData.SkillBehavior.DIMENSIONAL_BLINK, 5.5, 0.2, 0, 130.0, 24, 0, false, 90, Color("#A855F7"), "portal", "Teletransporta instantaneamente na direção da mira cortando inimigos na chegada."],
		["auto_turret", "Torre Autônoma", "artificer", SkillData.SkillBehavior.AUTO_TURRET, 9.0, 12.0, 0, 190.0, 7, 0, true, 0, Color("#F59E0B"), "reload", "Constrói torre automática que rastreia inimigos próximos e explode ao expirar."],
		["sentinel_drone", "Drone Sentinela", "artificer", SkillData.SkillBehavior.SENTINEL_DRONE, 10.0, 14.0, 0, 160.0, 8, 0, false, 90, Color("#38BDF8"), "skill_cast", "Invoca drone móvel aliado que protege a equipe disparando pulsos elétricos."],
		["sanctuary_dome", "Domo Protetor", "aegis", SkillData.SkillBehavior.SANCTUARY_DOME, 10.0, 5.0, 0, 72.0, 0, 0, true, 0, Color("#60A5FA"), "shield", "Ergue cúpula que bloqueia projéteis inimigos e acelera a armadura dos aliados dentro."],
		["vital_sanctuary", "Santuário Vital", "aegis", SkillData.SkillBehavior.VITAL_SANCTUARY, 12.0, 4.0, 0, 84.0, 0, 3, false, 90, Color("#4ADE80"), "heal", "Cria círculo sagrado que cura HP e restaura energia sua e de todos os aliados na área."],
	]
	for d in defs:
		var s := SkillData.new()
		s.id = d[0]
		s.display_name = d[1]
		s.character_id = d[2]
		s.behavior = d[3]
		s.cooldown = d[4]
		s.duration = d[5]
		s.energy_cost = d[6]
		s.radius = d[7]
		s.damage = d[8]
		s.heal_amount = d[9]
		s.unlocked_by_default = d[10]
		s.unlock_cost = d[11]
		s.accent_color = d[12]
		s.sfx_name = d[13] if d[13] != "shield" else "skill_cast"
		s.description = d[14]
		s.icon_path = "res://assets/ui/icons_skills/%s.png" % s.id
		_save(s, "res://data/skills/%s.tres" % s.id)

func _gen_weapons() -> void:
	# [id, name, cat, mode, rarity, dmg, rate, mag, energy, reload, spd, range, spread, crit, pellets, proj_sprite, col, sfx, price, extra_dict]
	var defs := [
		["aether_pistol", "Pistola Aether", WeaponData.Category.PISTOL, WeaponData.FireMode.SEMI, WeaponData.Rarity.COMMON, 6, 3.8, 12, 0, 0.9, 420.0, 340.0, 4.0, 0.10, 1, "bullet_gold", Color("#38BDF8"), "pistol", 25, {"desc": "Pistola confiável sem custo de energia."}],
		["crimson_revolver", "Revólver Rubro", WeaponData.Category.PISTOL, WeaponData.FireMode.SEMI, WeaponData.Rarity.UNCOMMON, 13, 2.0, 6, 1, 1.2, 480.0, 380.0, 3.0, 0.22, 1, "bullet_heavy", Color("#F97316"), "revolver", 42, {"last_shot": 1.5, "desc": "Alto impacto; última bala do tambor causa 1.5x dano."}],
		["twin_sync_pistols", "Gêmeas Síncronas", WeaponData.Category.PISTOL, WeaponData.FireMode.AUTO, WeaponData.Rarity.RARE, 5, 4.5, 16, 1, 1.1, 440.0, 320.0, 7.0, 0.12, 2, "bullet_gold", Color("#22D3EE"), "pistol", 58, {"desc": "Dispara dois projéteis sincronizados por tiro."}],
		["assault_carbine", "Carabina de Assalto", WeaponData.Category.RIFLE, WeaponData.FireMode.AUTO, WeaponData.Rarity.COMMON, 7, 6.0, 24, 1, 1.3, 460.0, 400.0, 5.0, 0.08, 1, "bullet_gold", Color("#F59E0B"), "rifle", 35, {"desc": "Rifle automático equilibrado de média distância."}],
		["triple_pulse_rifle", "Rifle Pulso Triplo", WeaponData.Category.RIFLE, WeaponData.FireMode.BURST, WeaponData.Rarity.RARE, 6, 2.2, 27, 2, 1.3, 500.0, 420.0, 3.0, 0.16, 1, "sniper_beam", Color("#38BDF8"), "rifle", 65, {"burst": 3, "desc": "Dispara rajadas precisas de 3 tiros."}],
		["tempest_smg", "SMG Tempestade", WeaponData.Category.MACHINEGUN, WeaponData.FireMode.AUTO, WeaponData.Rarity.UNCOMMON, 4, 11.0, 40, 1, 1.5, 410.0, 300.0, 12.0, 0.06, 1, "bullet_gold", Color("#4ADE80"), "minigun", 45, {"desc": "Cadência frenética para pressão constante."}],
		["vulcan_minigun", "Minigun Vulcano", WeaponData.Category.MACHINEGUN, WeaponData.FireMode.AUTO, WeaponData.Rarity.EPIC, 5, 12.0, 60, 1, 2.0, 450.0, 340.0, 14.0, 0.10, 1, "bullet_heavy", Color("#F97316"), "minigun", 90, {"spinup": 0.45, "elem": WeaponData.ElementType.FIRE, "elem_ch": 0.25, "desc": "Acelera cadência ao segurar e incendeia em críticos."}],
		["double_shotgun", "Escopeta Cano Duplo", WeaponData.Category.SHOTGUN, WeaponData.FireMode.SEMI, WeaponData.Rarity.COMMON, 5, 1.3, 6, 2, 1.4, 390.0, 210.0, 26.0, 0.08, 6, "bullet_heavy", Color("#F59E0B"), "shotgun", 38, {"kb": 135.0, "desc": "Cone devastador de 6 projéteis com forte empurrão."}],
		["cryo_shotgun", "Escopeta Criogênica", WeaponData.Category.SHOTGUN, WeaponData.FireMode.SEMI, WeaponData.Rarity.RARE, 6, 1.5, 8, 3, 1.4, 400.0, 230.0, 22.0, 0.15, 5, "pellet_ice", Color("#38BDF8"), "shotgun", 68, {"elem": WeaponData.ElementType.ICE, "elem_ch": 0.35, "desc": "Dispara estilhaços de gelo que congelam alvos."}],
		["aurora_sniper", "Sniper Aurora", WeaponData.Category.SNIPER, WeaponData.FireMode.SEMI, WeaponData.Rarity.RARE, 24, 0.9, 5, 3, 1.6, 720.0, 640.0, 0.5, 0.35, 1, "sniper_beam", Color("#38BDF8"), "sniper", 72, {"pierce": 1, "desc": "Alta chance crítica e perfura 1 inimigo."}],
		["cobalt_railgun", "Railgun de Cobalto", WeaponData.Category.SNIPER, WeaponData.FireMode.CHARGE, WeaponData.Rarity.EPIC, 36, 0.8, 0, 6, 0.9, 820.0, 680.0, 0.0, 0.30, 1, "sniper_beam", Color("#22D3EE"), "railgun", 98, {"pierce": 5, "charge": 0.75, "elem": WeaponData.ElementType.LIGHTNING, "elem_ch": 0.5, "desc": "Carregável; perfura múltiplos inimigos com Choque."}],
		["plasma_blaster", "Blaster de Plasma", WeaponData.Category.ENERGY, WeaponData.FireMode.AUTO, WeaponData.Rarity.UNCOMMON, 9, 3.5, 0, 2, 0.0, 380.0, 360.0, 4.0, 0.12, 1, "plasma_orb", Color("#C084FC"), "laser", 50, {"expl": 28.0, "desc": "Orbe energético que explode em micro-área."}],
		["prismatic_beam", "Feixe Prismático", WeaponData.Category.ENERGY, WeaponData.FireMode.LASER, WeaponData.Rarity.RARE, 11, 2.4, 0, 3, 0.0, 999.0, 520.0, 0.0, 0.15, 1, "sniper_beam", Color("#5EEAD4"), "laser", 74, {"bounce": 2, "desc": "Feixe laser instantâneo que ricocheteia até 2x nas paredes."}],
		["photon_cannon", "Canhão de Fótons", WeaponData.Category.ENERGY, WeaponData.FireMode.CONTINUOUS_LASER, WeaponData.Rarity.LEGENDARY, 5, 7.5, 0, 1, 0.0, 999.0, 460.0, 0.0, 0.18, 1, "sniper_beam", Color("#FEF08A"), "laser", 125, {"bounce": 1, "elem": WeaponData.ElementType.FIRE, "elem_ch": 0.2, "desc": "Feixe contínuo de altíssima intensidade que atravessa inimigos."}],
		["starlight_staff", "Cajado das Estrelas", WeaponData.Category.MAGIC, WeaponData.FireMode.SEMI, WeaponData.Rarity.UNCOMMON, 7, 1.9, 0, 3, 0.0, 340.0, 380.0, 18.0, 0.12, 3, "star_orb", Color("#2DD4BF"), "magic", 48, {"homing": 4.2, "desc": "Lança 3 orbes estelares teleguiados."}],
		["flame_grimoire", "Grimório de Chamas", WeaponData.Category.MAGIC, WeaponData.FireMode.AUTO, WeaponData.Rarity.RARE, 10, 2.4, 0, 3, 0.0, 310.0, 340.0, 6.0, 0.14, 1, "fireball", Color("#F97316"), "magic", 64, {"expl": 32.0, "fire_pool": true, "elem": WeaponData.ElementType.FIRE, "elem_ch": 0.6, "desc": "Bola de fogo explosiva que incendeia o chão."}],
		["storm_scepter", "Cetro da Tempestade", WeaponData.Category.MAGIC, WeaponData.FireMode.SEMI, WeaponData.Rarity.EPIC, 12, 1.8, 0, 4, 0.0, 480.0, 400.0, 2.0, 0.18, 1, "lightning_bolt", Color("#FDE047"), "magic", 92, {"chain": 4, "elem": WeaponData.ElementType.LIGHTNING, "elem_ch": 0.65, "desc": "Dispara relâmpago em cadeia atingindo até 4 inimigos."}],
		["demolisher_gl", "Lança-Granadas Demolidor", WeaponData.Category.EXPLOSIVE, WeaponData.FireMode.SEMI, WeaponData.Rarity.RARE, 22, 1.0, 4, 4, 1.7, 280.0, 320.0, 5.0, 0.10, 1, "grenade", Color("#4ADE80"), "explosive_launch", 75, {"bounce": 1, "expl": 64.0, "kb": 150.0, "desc": "Granada que quica 1x e detona em grande área."}],
		["core_rocket", "Lança-Foguetes Núcleo", WeaponData.Category.EXPLOSIVE, WeaponData.FireMode.SEMI, WeaponData.Rarity.EPIC, 34, 0.75, 3, 6, 2.0, 330.0, 480.0, 2.0, 0.12, 1, "rocket", Color("#EF4444"), "explosive_launch", 105, {"expl": 84.0, "elem": WeaponData.ElementType.FIRE, "elem_ch": 0.5, "kb": 190.0, "desc": "Explosão massiva que destrói coberturas e queima inimigos."}],
		["iron_saber", "Sabre de Ferro", WeaponData.Category.MELEE, WeaponData.FireMode.MELEE, WeaponData.Rarity.COMMON, 10, 2.6, 0, 0, 0.0, 0.0, 42.0, 0.0, 0.10, 1, "bullet_gold", Color("#E2E8F0"), "melee", 25, {"arc": 115.0, "cut": true, "desc": "Custo 0; arco amplo que corta projéteis inimigos."}],
		["wind_katana", "Katana de Vento", WeaponData.Category.MELEE, WeaponData.FireMode.MELEE, WeaponData.Rarity.UNCOMMON, 12, 3.4, 0, 0, 0.0, 0.0, 48.0, 0.0, 0.22, 1, "bullet_gold", Color("#67E8F9"), "melee", 48, {"arc": 125.0, "cut": true, "desc": "Ataques ultrarrápidos com alto crítico e corte de balas."}],
		["seismic_hammer", "Martelo Sísmico", WeaponData.Category.MELEE, WeaponData.FireMode.MELEE, WeaponData.Rarity.RARE, 18, 1.35, 0, 0, 0.0, 0.0, 56.0, 0.0, 0.15, 1, "bullet_heavy", Color("#F59E0B"), "melee", 66, {"arc": 150.0, "cut": true, "stun": 0.5, "kb": 180.0, "desc": "Impacto pesado que atordoa e limpa projéteis ao redor."}],
		["shadow_kunai", "Kunais Sombrias", WeaponData.Category.SPECIAL, WeaponData.FireMode.AUTO, WeaponData.Rarity.RARE, 6, 2.8, 0, 2, 0.0, 460.0, 320.0, 16.0, 0.18, 3, "kunai", Color("#C084FC"), "melee", 70, {"boomerang": true, "pierce": 1, "desc": "Arremessa 3 kunais em leque que retornam perfurando."}],
		["crystal_crossbow", "Besta de Cristal", WeaponData.Category.SPECIAL, WeaponData.FireMode.CHARGE, WeaponData.Rarity.LEGENDARY, 26, 1.4, 0, 2, 0.0, 600.0, 520.0, 1.0, 0.30, 1, "crystal_bolt", Color("#38BDF8"), "sniper", 120, {"charge": 0.55, "pierce": 3, "elem": WeaponData.ElementType.ICE, "elem_ch": 0.45, "desc": "Besta carregável de alta penetração com estilhaço glacial."}],
	]
	var cat_folders := {
		WeaponData.Category.PISTOL: "pistols",
		WeaponData.Category.RIFLE: "rifles",
		WeaponData.Category.MACHINEGUN: "machineguns",
		WeaponData.Category.SHOTGUN: "shotguns",
		WeaponData.Category.SNIPER: "snipers",
		WeaponData.Category.ENERGY: "energy",
		WeaponData.Category.MAGIC: "magic",
		WeaponData.Category.EXPLOSIVE: "explosives",
		WeaponData.Category.MELEE: "melee",
		WeaponData.Category.SPECIAL: "special",
	}
	for d in defs:
		var w := WeaponData.new()
		w.id = d[0]
		w.display_name = d[1]
		w.category = d[2]
		w.fire_mode = d[3]
		w.rarity = d[4]
		w.damage = d[5]
		w.fire_rate = d[6]
		w.magazine_size = d[7]
		w.energy_cost = d[8]
		w.reload_time = d[9]
		w.projectile_speed = d[10]
		w.attack_range = d[11]
		w.spread_degrees = d[12]
		w.crit_chance = d[13]
		w.pellets = d[14]
		w.projectile_sprite_path = "res://assets/projectiles/%s.png" % d[15]
		w.projectile_color = d[16]
		w.sfx_fire = d[17]
		w.shop_price = d[18]
		w.sprite_path = "res://assets/weapons/%s/%s.png" % [cat_folders[w.category], w.id]
		var ex: Dictionary = d[19]
		w.description = String(ex.get("desc", ""))
		w.last_shot_bonus = float(ex.get("last_shot", 1.0))
		w.burst_count = int(ex.get("burst", 1))
		w.spinup_max_bonus = float(ex.get("spinup", 0.0))
		w.knockback = float(ex.get("kb", 75.0))
		w.pierce_count = int(ex.get("pierce", 0))
		w.bounce_count = int(ex.get("bounce", 0))
		w.homing_strength = float(ex.get("homing", 0.0))
		w.explosion_radius = float(ex.get("expl", 0.0))
		w.leaves_fire_pool = bool(ex.get("fire_pool", false))
		w.chain_lightning_targets = int(ex.get("chain", 0))
		w.boomerang_return = bool(ex.get("boomerang", false))
		w.melee_arc_degrees = float(ex.get("arc", 115.0))
		w.destroys_projectiles = bool(ex.get("cut", false))
		w.stun_duration = float(ex.get("stun", 0.0))
		w.charge_time = float(ex.get("charge", 0.65))
		w.element = int(ex.get("elem", WeaponData.ElementType.NONE)) as WeaponData.ElementType
		w.element_chance = float(ex.get("elem_ch", 0.0))
		_save(w, "res://data/weapons/%s.tres" % w.id)

func _gen_enemies_and_bosses() -> void:
	# [id, name, biome, ai, boss, hp, armor, dmg, spd, atk_rng, pref_dist, cd, tele, pspd, rad, cmin, cmax, orbs, crys, weight]
	var defs := [
		["skeleton_acolyte", "Acólito Esqueleto", "crypt", EnemyData.AIType.MELEE_CHASER, false, 20, 0, 2, 62.0, 22.0, 14.0, 1.1, 0.30, 0.0, 6.0, 2, 4, 1, 0, 1],
		["bone_archer", "Arqueiro Ósseo", "crypt", EnemyData.AIType.RANGED_STRAFER, false, 18, 0, 2, 52.0, 190.0, 115.0, 1.7, 0.45, 165.0, 6.0, 2, 5, 1, 0, 1],
		["aether_cultist", "Cultista de Aether", "crypt", EnemyData.AIType.COVER_BURSTER, false, 24, 0, 2, 46.0, 185.0, 120.0, 2.0, 0.50, 145.0, 6.0, 3, 5, 2, 0, 2],
		["volatile_slime", "Slime Volátil", "crypt", EnemyData.AIType.EXPLODING_HOPPER, false, 22, 0, 3, 66.0, 28.0, 12.0, 1.3, 0.35, 130.0, 7.0, 3, 5, 1, 0, 2],
		["mech_corsair", "Corsário Mecânico", "bay", EnemyData.AIType.SHIELD_CORSAIR, false, 34, 6, 3, 60.0, 110.0, 48.0, 1.5, 0.40, 175.0, 7.0, 4, 6, 1, 0, 2],
		["deck_bomber", "Artilheiro de Convés", "bay", EnemyData.AIType.BOMB_LOBBER, false, 28, 0, 4, 48.0, 200.0, 130.0, 2.3, 0.65, 150.0, 6.0, 4, 7, 2, 0, 2],
		["watch_turret", "Torreta de Vigia", "bay", EnemyData.AIType.STATIC_TURRET, false, 40, 8, 2, 0.0, 230.0, 180.0, 1.8, 0.45, 160.0, 7.0, 5, 8, 2, 0, 2],
		["volt_siren", "Sereia Elétrica", "bay", EnemyData.AIType.DODGING_ZAPPER, false, 28, 0, 3, 72.0, 175.0, 105.0, 1.7, 0.45, 195.0, 6.0, 5, 8, 2, 0, 2],
		["laser_sentinel", "Sentinela Laser", "citadel", EnemyData.AIType.LASER_SNIPER, false, 40, 0, 4, 56.0, 240.0, 150.0, 2.2, 0.75, 0.0, 7.0, 6, 9, 2, 0, 3],
		["core_summoner", "Invocador de Núcleo", "citadel", EnemyData.AIType.DRONE_SUMMONER, false, 46, 0, 3, 44.0, 210.0, 145.0, 2.6, 0.55, 155.0, 7.0, 6, 10, 3, 0, 3],
		["iron_colossus", "Colosso Blindado", "citadel", EnemyData.AIType.ARMORED_COLOSSUS, false, 72, 16, 4, 42.0, 130.0, 55.0, 2.0, 0.60, 145.0, 11.0, 8, 12, 3, 0, 4],
		# Bosses
		["crowned_specter", "Espectro Coroado", "crypt", EnemyData.AIType.BOSS_SPECTER, true, 360, 0, 3, 58.0, 280.0, 120.0, 1.9, 0.55, 145.0, 16.0, 35, 50, 10, 35, 10],
		["iron_corsair", "Capitão Encouraçado", "bay", EnemyData.AIType.BOSS_CORSAIR, true, 520, 40, 4, 52.0, 280.0, 110.0, 1.8, 0.60, 155.0, 18.0, 50, 70, 12, 55, 10],
		["archon_core", "Núcleo Arconte", "citadel", EnemyData.AIType.BOSS_ARCHON, true, 720, 60, 4, 48.0, 310.0, 130.0, 1.7, 0.65, 165.0, 22.0, 75, 95, 16, 85, 10],
	]
	for d in defs:
		var e := EnemyData.new()
		e.id = d[0]
		e.display_name = d[1]
		e.biome_id = d[2]
		e.ai_type = d[3]
		e.is_boss = d[4]
		e.max_hp = d[5]
		e.max_armor = d[6]
		e.damage = d[7]
		e.move_speed = d[8]
		e.attack_range = d[9]
		e.preferred_distance = d[10]
		e.attack_cooldown = d[11]
		e.telegraph_time = d[12]
		e.projectile_speed = d[13]
		e.collision_radius = d[14]
		e.coin_min = d[15]
		e.coin_max = d[16]
		e.energy_orbs = d[17]
		e.crystal_reward = d[18]
		e.threat_weight = d[19]
		e.sprite_dir = ("res://assets/bosses/" + e.id) if e.is_boss else ("res://assets/enemies/%s/%s" % [e.biome_id, e.id])
		_save(e, "res://data/enemies/%s.tres" % e.id)

func _gen_buffs() -> void:
	var defs := [
		{"id": "iron_vitality", "name": "Vitalidade Férrea", "cat": "Sobrevivência", "rar": WeaponData.Rarity.COMMON, "tag": "vitality", "desc": "+4 Vida Máxima e cura +4 HP.", "hp": 4},
		{"id": "reinforced_plates", "name": "Placas Reforçadas", "cat": "Sobrevivência", "rar": WeaponData.Rarity.COMMON, "tag": "shield", "desc": "+2 Armadura Máxima e regeneração 25% mais rápida.", "armor": 2, "aregen": 0.25},
		{"id": "lightning_step", "name": "Passo Relâmpago", "cat": "Mobilidade", "rar": WeaponData.Rarity.COMMON, "tag": "mobility", "desc": "+15% Velocidade de Movimento.", "spd": 0.15},
		{"id": "high_impact", "name": "Alto Impacto", "cat": "Ataque", "rar": WeaponData.Rarity.COMMON, "tag": "damage", "desc": "+16% Dano de todas as armas.", "dmg": 0.16},
		{"id": "quick_trigger", "name": "Gatilho Veloz", "cat": "Ataque", "rar": WeaponData.Rarity.UNCOMMON, "tag": "firerate", "desc": "+18% Velocidade de Disparo.", "rate": 0.18},
		{"id": "eagle_eye", "name": "Olho de Águia", "cat": "Ataque", "rar": WeaponData.Rarity.UNCOMMON, "tag": "crit", "desc": "+12% Crítico e -35% dispersão.", "crit": 0.12, "spread": 0.65},
		{"id": "arcane_flow", "name": "Fluxo Arcano", "cat": "Energia", "rar": WeaponData.Rarity.COMMON, "tag": "energy", "desc": "+60 Energia Máxima e +50% energia de orbes.", "energy": 60, "orb": 0.50},
		{"id": "focused_mind", "name": "Mente Concentrada", "cat": "Habilidade", "rar": WeaponData.Rarity.UNCOMMON, "tag": "cooldown", "desc": "-20% Tempo de Recarga das habilidades.", "cd": 0.20},
		{"id": "deflecting_blade", "name": "Lâmina Defletora", "cat": "Corpo a Corpo", "rar": WeaponData.Rarity.RARE, "tag": "melee", "desc": "Armas melee refletem projéteis inimigos e ganham +25% alcance.", "mrange": 0.25, "reflect": true},
		{"id": "ricochet_rounds", "name": "Projéteis Ricochete", "cat": "Arma", "rar": WeaponData.Rarity.RARE, "tag": "ricochet", "desc": "Projéteis e lasers rebatem +1x adicional nas paredes.", "bounce": 1},
		{"id": "elemental_mastery", "name": "Maestria Elemental", "cat": "Elemental", "rar": WeaponData.Rarity.RARE, "tag": "elemental", "desc": "+45% Dano Elemental e maior duração de status.", "elem": 0.45},
		{"id": "trap_immunity", "name": "Passos Blindados", "cat": "Sobrevivência", "rar": WeaponData.Rarity.UNCOMMON, "tag": "shield", "desc": "Imunidade a espinhos e dano de contato.", "trap": true},
		{"id": "blast_shield", "name": "Escudo Térmico", "cat": "Resistência", "rar": WeaponData.Rarity.RARE, "tag": "elemental", "desc": "Imune a fogo e -50% dano de explosões.", "blast": true},
		{"id": "third_holster", "name": "Terceiro Coldre", "cat": "Inventário", "rar": WeaponData.Rarity.EPIC, "tag": "weapon", "desc": "Permite carregar 3 armas simultaneamente.", "slots": 1},
		{"id": "aether_siphon", "name": "Sifão de Aether", "cat": "Cura", "rar": WeaponData.Rarity.EPIC, "tag": "vitality", "desc": "A cada 10 abates, recupera +1 HP e +15 Energia.", "siphon": true},
		{"id": "critical_overload", "name": "Sobrecarga Crítica", "cat": "Ataque", "rar": WeaponData.Rarity.LEGENDARY, "tag": "crit", "desc": "Críticos disparam relâmpago em cadeia para inimigos próximos.", "crit_chain": true},
	]
	for d in defs:
		var b := BuffData.new()
		b.id = d["id"]
		b.display_name = d["name"]
		b.category = d["cat"]
		b.rarity = d["rar"]
		b.synergy_tag = d["tag"]
		b.description = d["desc"]
		b.icon_path = "res://assets/ui/icons_buffs/%s.png" % b.id
		b.bonus_max_hp = int(d.get("hp", 0))
		b.bonus_max_armor = int(d.get("armor", 0))
		b.bonus_max_energy = int(d.get("energy", 0))
		b.move_speed_pct = float(d.get("spd", 0.0))
		b.damage_pct = float(d.get("dmg", 0.0))
		b.fire_rate_pct = float(d.get("rate", 0.0))
		b.crit_chance_add = float(d.get("crit", 0.0))
		b.spread_mult = float(d.get("spread", 1.0))
		b.cooldown_reduction_pct = float(d.get("cd", 0.0))
		b.armor_regen_speed_pct = float(d.get("aregen", 0.0))
		b.orb_energy_pct = float(d.get("orb", 0.0))
		b.melee_range_pct = float(d.get("mrange", 0.0))
		b.extra_bounces = int(d.get("bounce", 0))
		b.extra_weapon_slots = int(d.get("slots", 0))
		b.elemental_damage_pct = float(d.get("elem", 0.0))
		b.melee_reflects_bullets = bool(d.get("reflect", false))
		b.trap_and_contact_immune = bool(d.get("trap", false))
		b.fire_and_blast_shield = bool(d.get("blast", false))
		b.siphon_on_kills = bool(d.get("siphon", false))
		b.crit_chain_lightning = bool(d.get("crit_chain", false))
		_save(b, "res://data/buffs/%s.tres" % b.id)

func _gen_biomes() -> void:
	var defs := [
		["crypt", "Cripta de Obsidiana", 1, "crypt", Color(0.84, 0.80, 0.96), Color("#2A2238"), Color("#4A3B66"), Color("#8B5CF6"), ["skeleton_acolyte", "bone_archer", "aether_cultist", "volatile_slime"], "crowned_specter"],
		["bay", "Baía dos Autômatos", 2, "bay", Color(0.82, 0.90, 0.98), Color("#223344"), Color("#4B6278"), Color("#38BDF8"), ["mech_corsair", "deck_bomber", "watch_turret", "volt_siren"], "iron_corsair"],
		["citadel", "Cidadela de Aether", 3, "citadel", Color(0.80, 0.92, 0.96), Color("#1F2633"), Color("#425066"), Color("#22D3EE"), ["laser_sentinel", "core_summoner", "iron_colossus"], "archon_core"],
	]
	for d in defs:
		var b := BiomeData.new()
		b.id = d[0]
		b.display_name = d[1]
		b.world_index = d[2]
		b.music_track = d[3]
		b.tileset_dir = "res://assets/tilesets/" + b.id
		b.ambient_color = d[4]
		b.floor_tint = d[5]
		b.wall_tint = d[6]
		b.accent_glow = d[7]
		b.enemy_ids = PackedStringArray(d[8])
		b.boss_id = d[9]
		_save(b, "res://data/biomes/%s.tres" % b.id)
