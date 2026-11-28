extends SceneTree
## Generates all .tres Custom Resource data files into res://data/ natively via Godot 4:
## - 6 Characters & 12 Skills
## - 56 Distinct Weapons (24 preserved + 32 new across 7 families, 6 rarities, 8 elements & 15 mechanics)
## - 20 Biome Enemies + 5 Multi-Phase World Bosses (with exact anatomical hurtboxes & rebalanced economy)
## - 16 Buffs & 5 Complete Worlds (15 Stages: 1-1 through 5-3).

func _initialize() -> void:
	print("Generating Aether Crypt Master Overhaul .tres data resources...")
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
		# === A. PISTOLS & REVOLVERS (8) ===
		["aether_pistol", "Pistola Aether", WeaponData.Category.PISTOL, WeaponData.FireMode.SEMI, WeaponData.Rarity.COMMON, 6, 3.8, 12, 0, 0.9, 430.0, 340.0, 4.0, 0.10, 1, "bullet_gold", Color("#38BDF8"), "pistol", 28, {"sub": "Pistola Semiauto", "desc": "Pistola confiável sem custo de energia."}],
		["crimson_revolver", "Revólver Rubro", WeaponData.Category.PISTOL, WeaponData.FireMode.SEMI, WeaponData.Rarity.UNCOMMON, 13, 2.0, 6, 1, 1.2, 480.0, 380.0, 3.0, 0.22, 1, "bullet_heavy", Color("#F97316"), "revolver", 46, {"sub": "Revólver Pesado", "last_shot": 1.5, "desc": "Alto impacto; última bala do tambor causa 1.5x dano."}],
		["viper_burst_pistol", "Pistola Víbora", WeaponData.Category.PISTOL, WeaponData.FireMode.BURST, WeaponData.Rarity.UNCOMMON, 5, 2.5, 18, 1, 1.1, 460.0, 330.0, 4.5, 0.12, 1, "venom_dart", Color("#4ADE80"), "pistol", 50, {"sub": "Pistola de Rajada", "burst": 3, "elem": WeaponData.ElementType.POISON, "elem_ch": 0.45, "desc": "Rajadas rápidas de 3 dardos corrosivos que envenenam alvos."}],
		["twin_sync_pistols", "Gêmeas Síncronas", WeaponData.Category.PISTOL, WeaponData.FireMode.AUTO, WeaponData.Rarity.RARE, 5, 4.5, 16, 1, 1.1, 440.0, 320.0, 7.0, 0.12, 2, "bullet_gold", Color("#22D3EE"), "pistol", 68, {"sub": "Pistolas Duplas", "desc": "Dispara dois projéteis sincronizados por tiro."}],
		["ricochet_magnum", "Magnum Espelhada", WeaponData.Category.PISTOL, WeaponData.FireMode.SEMI, WeaponData.Rarity.RARE, 14, 1.9, 8, 2, 1.25, 520.0, 460.0, 1.5, 0.20, 1, "bullet_heavy", Color("#FBBF24"), "revolver", 74, {"sub": "Revólver Ricochete", "bounce": 3, "ebounce": 2, "desc": "Balas cromadas que rebatem nas paredes e saltam entre inimigos (+18% dano)."}],
		["marksman_handcannon", "Canhão de Mão Falcão", WeaponData.Category.PISTOL, WeaponData.FireMode.SEMI, WeaponData.Rarity.RARE, 16, 1.6, 7, 2, 1.3, 590.0, 480.0, 0.4, 0.38, 1, "sniper_beam", Color("#38BDF8"), "revolver", 76, {"sub": "Pistola de Precisão", "mark": true, "desc": "Precisão cirúrgica e crítico elevado; aplica Marca do Caçador (+25% dano)."}],
		["frostbite_duelist", "Duelista Glacial", WeaponData.Category.PISTOL, WeaponData.FireMode.SEMI, WeaponData.Rarity.EPIC, 7, 2.6, 12, 2, 1.1, 450.0, 340.0, 11.0, 0.18, 3, "pellet_ice", Color("#7DD3FC"), "pistol", 98, {"sub": "Pistola Tripla", "elem": WeaponData.ElementType.ICE, "elem_ch": 0.42, "desc": "Dispara trinca de agulhas polares que congelam rapidamente."}],
		["seraph_judgement", "Julgamento Seráfico", WeaponData.Category.PISTOL, WeaponData.FireMode.SEMI, WeaponData.Rarity.LEGENDARY, 22, 1.8, 6, 3, 1.3, 560.0, 440.0, 1.0, 0.32, 1, "holy_bolt", Color("#FEF08A"), "revolver", 142, {"sub": "Revólver Sagrado", "elem": WeaponData.ElementType.HOLY, "elem_ch": 0.65, "expl": 34.0, "desc": "Tiros radiantes detonam halo sagrado que apaga projéteis inimigos próximos."}],

		# === B. RIFLES & PRECISION (9) ===
		["assault_carbine", "Carabina de Assalto", WeaponData.Category.RIFLE, WeaponData.FireMode.AUTO, WeaponData.Rarity.COMMON, 7, 6.0, 24, 1, 1.3, 460.0, 400.0, 5.0, 0.08, 1, "bullet_gold", Color("#F59E0B"), "rifle", 34, {"sub": "Rifle de Assalto", "desc": "Rifle automático equilibrado de média distância."}],
		["needle_smg", "Submetralhadora Agulha", WeaponData.Category.RIFLE, WeaponData.FireMode.AUTO, WeaponData.Rarity.COMMON, 4, 9.5, 34, 1, 1.25, 510.0, 330.0, 8.0, 0.10, 1, "sniper_beam", Color("#94A3B8"), "minigun", 36, {"sub": "Submetralhadora", "pierce": 1, "desc": "Alta cadência de agulhas metálicas que atravessam o primeiro alvo."}],
		["arcane_pulse_carbine", "Carabina Rúnica", WeaponData.Category.RIFLE, WeaponData.FireMode.AUTO, WeaponData.Rarity.UNCOMMON, 7, 5.2, 22, 1, 1.2, 430.0, 390.0, 4.0, 0.12, 1, "star_orb", Color("#2DD4BF"), "rifle", 52, {"sub": "Rifle Arcano", "homing": 2.8, "elem": WeaponData.ElementType.ARCANE, "elem_ch": 0.40, "desc": "Pulsos guiados que acumulam Ressonância e detonam Ruptura Arcana."}],
		["triple_pulse_rifle", "Rifle Pulso Triplo", WeaponData.Category.RIFLE, WeaponData.FireMode.BURST, WeaponData.Rarity.RARE, 6, 2.2, 27, 2, 1.3, 500.0, 420.0, 3.0, 0.16, 1, "sniper_beam", Color("#38BDF8"), "rifle", 72, {"sub": "Rifle de Rajada", "burst": 3, "desc": "Dispara rajadas precisas de 3 tiros."}],
		["hellfire_rifle", "Rifle Piroclasto", WeaponData.Category.RIFLE, WeaponData.FireMode.AUTO, WeaponData.Rarity.RARE, 11, 3.8, 18, 2, 1.45, 440.0, 380.0, 4.5, 0.14, 1, "fireball", Color("#F97316"), "rifle", 78, {"sub": "Rifle Explosivo", "expl": 28.0, "elem": WeaponData.ElementType.FIRE, "elem_ch": 0.45, "desc": "Projéteis girojet explosivos que incendeiam grupos de inimigos."}],
		["aurora_sniper", "Sniper Aurora", WeaponData.Category.SNIPER, WeaponData.FireMode.SEMI, WeaponData.Rarity.RARE, 24, 0.95, 5, 3, 1.6, 720.0, 640.0, 0.5, 0.35, 1, "sniper_beam", Color("#38BDF8"), "sniper", 76, {"sub": "Rifle de Precisão", "pierce": 1, "desc": "Alta chance crítica e perfura 1 inimigo."}],
		["cobalt_railgun", "Railgun de Cobalto", WeaponData.Category.SNIPER, WeaponData.FireMode.CHARGE, WeaponData.Rarity.EPIC, 36, 0.85, 0, 6, 0.9, 820.0, 680.0, 0.0, 0.30, 1, "sniper_beam", Color("#22D3EE"), "railgun", 108, {"sub": "Rifle Carregado", "pierce": 5, "charge": 0.75, "elem": WeaponData.ElementType.LIGHTNING, "elem_ch": 0.55, "desc": "Carregável; perfura múltiplos inimigos com Choque."}],
		["gauss_lancer", "Lança-Gauss Magnético", WeaponData.Category.SNIPER, WeaponData.FireMode.CHARGE, WeaponData.Rarity.EPIC, 32, 1.0, 6, 4, 1.5, 860.0, 700.0, 0.0, 0.34, 1, "crystal_bolt", Color("#60A5FA"), "railgun", 104, {"sub": "Rifle Perfurante", "pierce": 6, "charge": 0.60, "kb": 165.0, "desc": "Acelera projétil hipersônico que atravessa fileiras inteiras."}],
		["void_sniper", "Rifle Sombrio Eclipse", WeaponData.Category.SNIPER, WeaponData.FireMode.SEMI, WeaponData.Rarity.LEGENDARY, 34, 1.05, 5, 4, 1.5, 780.0, 680.0, 0.2, 0.42, 1, "shadow_bolt", Color("#A855F7"), "sniper", 148, {"sub": "Sniper Abissal", "pierce": 2, "mark": true, "elem": WeaponData.ElementType.SHADOW, "elem_ch": 0.85, "desc": "Amaldiçoa alvos (+25% dano recebido) e drena Energia a cada abate."}],

		# === C. SHOTGUNS (6) ===
		["double_shotgun", "Escopeta Cano Duplo", WeaponData.Category.SHOTGUN, WeaponData.FireMode.SEMI, WeaponData.Rarity.COMMON, 5, 1.35, 6, 2, 1.4, 390.0, 210.0, 26.0, 0.08, 6, "bullet_heavy", Color("#F59E0B"), "shotgun", 38, {"sub": "Espingarda Clássica", "kb": 135.0, "desc": "Cone devastador de 6 projéteis com forte empurrão."}],
		["thunder_blunderbuss", "Bacamarte Trovão", WeaponData.Category.SHOTGUN, WeaponData.FireMode.SEMI, WeaponData.Rarity.UNCOMMON, 5, 1.2, 5, 3, 1.5, 380.0, 175.0, 34.0, 0.12, 8, "lightning_bolt", Color("#FDE047"), "shotgun", 54, {"sub": "Curto Alcance · Empurrão", "kb": 195.0, "elem": WeaponData.ElementType.LIGHTNING, "elem_ch": 0.35, "desc": "Onda brutal de 8 fagulhas a curta distância que arremessa inimigos longe."}],
		["cryo_shotgun", "Escopeta Criogênica", WeaponData.Category.SHOTGUN, WeaponData.FireMode.SEMI, WeaponData.Rarity.RARE, 6, 1.5, 8, 3, 1.4, 400.0, 230.0, 22.0, 0.15, 5, "pellet_ice", Color("#38BDF8"), "shotgun", 72, {"sub": "Espingarda Elemental", "elem": WeaponData.ElementType.ICE, "elem_ch": 0.38, "desc": "Dispara estilhaços de gelo que congelam alvos."}],
		["prism_shatter_shotgun", "Escopeta Estilhaço", WeaponData.Category.SHOTGUN, WeaponData.FireMode.SEMI, WeaponData.Rarity.RARE, 7, 1.35, 6, 3, 1.45, 370.0, 195.0, 18.0, 0.14, 3, "crystal_bolt", Color("#2DD4BF"), "shotgun", 78, {"sub": "Divisão de Projéteis", "split": 3, "elem": WeaponData.ElementType.ARCANE, "elem_ch": 0.30, "desc": "Dispara 3 cápsulas que se partem em 9 sub-estilhaços perfurantes!"}],
		["plague_spreader", "Espingarda Pestilenta", WeaponData.Category.SHOTGUN, WeaponData.FireMode.SEMI, WeaponData.Rarity.RARE, 5, 1.4, 7, 3, 1.4, 360.0, 215.0, 25.0, 0.10, 7, "venom_dart", Color("#4ADE80"), "shotgun", 75, {"sub": "Espingarda Tóxica", "elem": WeaponData.ElementType.POISON, "elem_ch": 0.45, "field": 1.8, "desc": "Lança 7 esporos ácidos que corroem armadura e deixam poças tóxicas."}],
		["magma_slug_shotgun", "Escopeta Fornalha", WeaponData.Category.SHOTGUN, WeaponData.FireMode.CHARGE, WeaponData.Rarity.EPIC, 7, 1.45, 6, 3, 1.5, 430.0, 250.0, 24.0, 0.18, 5, "fireball", Color("#F97316"), "shotgun", 106, {"sub": "Espingarda Carregada", "charge": 0.55, "slug_mode": true, "elem": WeaponData.ElementType.FIRE, "elem_ch": 0.50, "desc": "Toque dispara leque ardente; carregar condensa tudo num super-balote explosivo!"}],

		# === D. HEAVY & ENERGY WEAPONS (12) ===
		["tempest_smg", "Metralhadora Tempestade", WeaponData.Category.MACHINEGUN, WeaponData.FireMode.AUTO, WeaponData.Rarity.UNCOMMON, 4, 11.0, 40, 1, 1.5, 410.0, 300.0, 12.0, 0.06, 1, "bullet_gold", Color("#4ADE80"), "minigun", 48, {"sub": "Metralhadora Leve", "desc": "Cadência frenética para pressão constante."}],
		["siege_autocannon", "Canhão Automático Titã", WeaponData.Category.MACHINEGUN, WeaponData.FireMode.AUTO, WeaponData.Rarity.RARE, 15, 2.6, 14, 2, 2.1, 450.0, 390.0, 4.0, 0.14, 1, "bullet_heavy", Color("#F59E0B"), "revolver", 80, {"sub": "Canhão Pesado", "expl": 24.0, "stun": 0.22, "kb": 130.0, "recoil": 5.0, "desc": "Obuses pesados de recarga lenta que causam micro-explosão e atordoamento."}],
		["vulcan_minigun", "Minigun Vulcano", WeaponData.Category.MACHINEGUN, WeaponData.FireMode.AUTO, WeaponData.Rarity.EPIC, 5, 12.0, 60, 1, 2.0, 450.0, 340.0, 14.0, 0.10, 1, "bullet_heavy", Color("#F97316"), "minigun", 102, {"sub": "Metralhadora Giratória", "spinup": 0.45, "elem": WeaponData.ElementType.FIRE, "elem_ch": 0.25, "desc": "Acelera cadência ao segurar e incendeia inimigos."}],
		["plasma_blaster", "Blaster de Plasma", WeaponData.Category.ENERGY, WeaponData.FireMode.AUTO, WeaponData.Rarity.UNCOMMON, 9, 3.5, 0, 2, 0.0, 380.0, 360.0, 4.0, 0.12, 1, "plasma_orb", Color("#C084FC"), "laser", 52, {"sub": "Canhão de Plasma", "expl": 28.0, "desc": "Orbe energético que explode em micro-área."}],
		["prismatic_beam", "Feixe Prismático", WeaponData.Category.ENERGY, WeaponData.FireMode.LASER, WeaponData.Rarity.RARE, 11, 2.4, 0, 3, 0.0, 999.0, 520.0, 0.0, 0.15, 1, "sniper_beam", Color("#5EEAD4"), "laser", 76, {"sub": "Laser Refrator", "bounce": 2, "desc": "Feixe laser instantâneo que ricocheteia até 2x nas paredes."}],
		["tesla_arc_cannon", "Canhão de Arco Tesla", WeaponData.Category.ENERGY, WeaponData.FireMode.CONTINUOUS_LASER, WeaponData.Rarity.EPIC, 6, 6.2, 0, 2, 0.0, 999.0, 360.0, 0.0, 0.16, 1, "lightning_bolt", Color("#FDE047"), "laser", 110, {"sub": "Feixe Elétrico Contínuo", "chain": 3, "elem": WeaponData.ElementType.LIGHTNING, "elem_ch": 0.55, "desc": "Feixe contínuo de alta tensão que salta entre até 3 inimigos vizinhos!"}],
		["photon_cannon", "Canhão de Fótons", WeaponData.Category.ENERGY, WeaponData.FireMode.CONTINUOUS_LASER, WeaponData.Rarity.LEGENDARY, 5, 7.5, 0, 1, 0.0, 999.0, 460.0, 0.0, 0.18, 1, "sniper_beam", Color("#FEF08A"), "laser", 140, {"sub": "Laser Solar Contínuo", "bounce": 1, "elem": WeaponData.ElementType.FIRE, "elem_ch": 0.22, "desc": "Feixe contínuo de altíssima intensidade que atravessa inimigos."}],
		["omega_sun_buster", "Aniquilador Solar Ômega", WeaponData.Category.ENERGY, WeaponData.FireMode.CHARGE, WeaponData.Rarity.MYTHIC, 48, 0.75, 0, 8, 0.0, 310.0, 460.0, 0.0, 0.30, 1, "holy_bolt", Color("#FEF08A"), "railgun", 205, {"sub": "Canhão Mítico Solar", "charge": 0.85, "expl": 90.0, "trail": true, "field": 2.4, "elem": WeaponData.ElementType.HOLY, "elem_ch": 0.90, "desc": "Carrega um mini-sol sagrado que deixa rastro ardente, apaga balas e detona em supernova!"}],
		["demolisher_gl", "Lança-Granadas Demolidor", WeaponData.Category.EXPLOSIVE, WeaponData.FireMode.SEMI, WeaponData.Rarity.RARE, 22, 1.0, 4, 4, 1.7, 280.0, 320.0, 5.0, 0.10, 1, "grenade", Color("#4ADE80"), "explosive_launch", 78, {"sub": "Lança-Granadas", "bounce": 1, "expl": 64.0, "kb": 150.0, "desc": "Granada que quica 1x e detona em grande área."}],
		["sticky_cluster_launcher", "Lança-Bombas Adesivas", WeaponData.Category.EXPLOSIVE, WeaponData.FireMode.SEMI, WeaponData.Rarity.RARE, 20, 1.15, 5, 4, 1.6, 340.0, 340.0, 3.0, 0.12, 1, "grenade", Color("#FB923C"), "explosive_launch", 82, {"sub": "Explosão Retardada", "sticky": 0.75, "expl": 58.0, "split": 6, "elem": WeaponData.ElementType.FIRE, "elem_ch": 0.45, "desc": "Gruda no inimigo/chão, apita por 0.75s e explode lançando 6 fragmentos!"}],
		["core_rocket", "Lança-Foguetes Núcleo", WeaponData.Category.EXPLOSIVE, WeaponData.FireMode.SEMI, WeaponData.Rarity.EPIC, 34, 0.75, 3, 6, 2.0, 330.0, 480.0, 2.0, 0.12, 1, "rocket", Color("#EF4444"), "explosive_launch", 112, {"sub": "Lança-Foguetes", "expl": 84.0, "elem": WeaponData.ElementType.FIRE, "elem_ch": 0.5, "kb": 190.0, "desc": "Explosão massiva que destrói coberturas e queima inimigos."}],
		["gravity_mortar", "Canhão de Singularidade", WeaponData.Category.EXPLOSIVE, WeaponData.FireMode.SEMI, WeaponData.Rarity.LEGENDARY, 26, 0.80, 3, 6, 1.9, 260.0, 350.0, 0.0, 0.18, 1, "shadow_bolt", Color("#A855F7"), "explosive_launch", 155, {"sub": "Vórtice Gravitacional", "vortex": 105.0, "field": 1.6, "expl": 72.0, "elem": WeaponData.ElementType.SHADOW, "elem_ch": 0.75, "desc": "Cria buraco negro que suga inimigos próximos para o centro antes de implodir!"}],

		# === E. MAGIC WEAPONS (8) ===
		["venom_wand", "Varinha de Espinhos", WeaponData.Category.MAGIC, WeaponData.FireMode.AUTO, WeaponData.Rarity.COMMON, 6, 3.6, 0, 1, 0.0, 410.0, 330.0, 5.0, 0.10, 1, "venom_dart", Color("#4ADE80"), "magic", 32, {"sub": "Varinha Elemental", "elem": WeaponData.ElementType.POISON, "elem_ch": 0.40, "desc": "Canaliza espinhos venenosos contínuos de baixo custo."}],
		["starlight_staff", "Cajado das Estrelas", WeaponData.Category.MAGIC, WeaponData.FireMode.SEMI, WeaponData.Rarity.UNCOMMON, 7, 1.9, 0, 3, 0.0, 340.0, 380.0, 18.0, 0.12, 3, "star_orb", Color("#2DD4BF"), "magic", 50, {"sub": "Cajado Teleguiado", "homing": 4.2, "elem": WeaponData.ElementType.ARCANE, "elem_ch": 0.25, "desc": "Lança 3 orbes estelares teleguiados."}],
		["flame_grimoire", "Grimório de Chamas", WeaponData.Category.MAGIC, WeaponData.FireMode.AUTO, WeaponData.Rarity.RARE, 10, 2.4, 0, 3, 0.0, 310.0, 340.0, 6.0, 0.14, 1, "fireball", Color("#F97316"), "magic", 70, {"sub": "Livro Mágico", "expl": 32.0, "fire_pool": true, "elem": WeaponData.ElementType.FIRE, "elem_ch": 0.6, "desc": "Bola de fogo explosiva que incendeia o chão."}],
		["astral_tempest_orb", "Orbe do Vórtice Arcano", WeaponData.Category.MAGIC, WeaponData.FireMode.SEMI, WeaponData.Rarity.RARE, 11, 1.35, 0, 4, 0.0, 250.0, 240.0, 0.0, 0.15, 1, "plasma_orb", Color("#2DD4BF"), "magic", 78, {"sub": "Orbe · Campo de Energia", "field": 2.8, "vortex": 42.0, "elem": WeaponData.ElementType.ARCANE, "elem_ch": 0.65, "desc": "Cria campo estacionário de energia arcana que desacelera e pulsa dano contínuo!"}],
		["storm_scepter", "Cetro da Tempestade", WeaponData.Category.MAGIC, WeaponData.FireMode.SEMI, WeaponData.Rarity.EPIC, 12, 1.8, 0, 4, 0.0, 480.0, 400.0, 2.0, 0.18, 1, "lightning_bolt", Color("#FDE047"), "magic", 98, {"sub": "Bastão de Raios", "chain": 4, "elem": WeaponData.ElementType.LIGHTNING, "elem_ch": 0.65, "desc": "Dispara relâmpago em cadeia atingindo até 4 inimigos."}],
		["necromancer_skull_tome", "Tomo das Caveiras", WeaponData.Category.MAGIC, WeaponData.FireMode.SEMI, WeaponData.Rarity.EPIC, 10, 1.35, 0, 5, 0.0, 0.0, 260.0, 0.0, 0.15, 1, "skull_wisp", Color("#C084FC"), "magic", 108, {"sub": "Grimório de Invocação", "summon": "skull_wisp", "max_sum": 3, "elem": WeaponData.ElementType.SHADOW, "desc": "Invoca até 3 caveiras espectrais aliadas que caçam e amaldiçoam inimigos!"}],
		["sanctified_rod", "Báculo da Alvorada", WeaponData.Category.MAGIC, WeaponData.FireMode.SEMI, WeaponData.Rarity.EPIC, 16, 1.65, 0, 4, 0.0, 440.0, 380.0, 2.0, 0.26, 1, "holy_bolt", Color("#FEF08A"), "magic", 105, {"sub": "Báculo Sagrado", "expl": 40.0, "elem": WeaponData.ElementType.HOLY, "elem_ch": 0.70, "desc": "Explosão mágica sagrada que apaga projéteis e restaura armadura a cada 6 críticos."}],
		["chaos_archmage_staff", "Cajado Tríade Primordial", WeaponData.Category.MAGIC, WeaponData.FireMode.AUTO, WeaponData.Rarity.MYTHIC, 11, 2.3, 0, 5, 0.0, 390.0, 410.0, 16.0, 0.22, 3, "star_orb", Color("#FF3B6B"), "magic", 210, {"sub": "Cajado Mítico Tri-Elemental", "homing": 3.4, "multi_elem": [WeaponData.ElementType.FIRE, WeaponData.ElementType.ICE, WeaponData.ElementType.LIGHTNING], "elem_ch": 0.75, "desc": "Dispara Fogo, Gelo e Raio juntos, detonando Estilhaçar e Sobrecarga continuamente!"}],

		# === F. MELEE WEAPONS (8 — distinct reach, arc, speed, style & 3-hit combos!) ===
		["iron_saber", "Sabre de Ferro", WeaponData.Category.MELEE, WeaponData.FireMode.MELEE, WeaponData.Rarity.COMMON, 10, 2.6, 0, 0, 0.0, 0.0, 42.0, 0.0, 0.10, 1, "bullet_gold", Color("#E2E8F0"), "melee", 26, {"sub": "Espada", "arc": 115.0, "mstyle": "slash", "cut": true, "desc": "Custo 0; arco equilibrado que corta projéteis inimigos."}],
		["wind_katana", "Katana de Vento", WeaponData.Category.MELEE, WeaponData.FireMode.MELEE, WeaponData.Rarity.UNCOMMON, 12, 3.4, 0, 0, 0.0, 0.0, 48.0, 0.0, 0.22, 1, "sniper_beam", Color("#67E8F9"), "melee", 50, {"sub": "Katana Veloz", "arc": 125.0, "mstyle": "slash", "combo": "crescent_wave", "cut": true, "desc": "Cortes rápidos; o 3º golpe do combo dispara uma lâmina de vento perfurante!"}],
		["twin_fang_daggers", "Adagas Presas Gêmeas", WeaponData.Category.MELEE, WeaponData.FireMode.MELEE, WeaponData.Rarity.UNCOMMON, 8, 5.0, 0, 0, 0.0, 0.0, 34.0, 0.0, 0.26, 1, "venom_dart", Color("#4ADE80"), "melee", 52, {"sub": "Adagas Duplas", "arc": 76.0, "mstyle": "twin_daggers", "combo": "venom_fangs", "elem": WeaponData.ElementType.POISON, "elem_ch": 0.40, "cut": true, "desc": "Velocidade extrema a curta distância; o 3º golpe lança duas presas venenosas!"}],
		["seismic_hammer", "Martelo Sísmico", WeaponData.Category.MELEE, WeaponData.FireMode.MELEE, WeaponData.Rarity.RARE, 18, 1.35, 0, 0, 0.0, 0.0, 56.0, 0.0, 0.15, 1, "bullet_heavy", Color("#F59E0B"), "melee", 72, {"sub": "Martelo de Guerra", "arc": 155.0, "mstyle": "hammer_slam", "combo": "shockwave", "cut": true, "stun": 0.5, "kb": 180.0, "desc": "Impacto pesado em área que atordoa e limpa projéteis."}],
		["valkyrie_spear", "Lança da Valquíria", WeaponData.Category.MELEE, WeaponData.FireMode.MELEE, WeaponData.Rarity.RARE, 15, 2.5, 0, 0, 0.0, 0.0, 76.0, 0.0, 0.20, 1, "lightning_bolt", Color("#FDE047"), "melee", 76, {"sub": "Lança Perfurante", "arc": 44.0, "mstyle": "spear_thrust", "combo": "thunder_lance", "elem": WeaponData.ElementType.LIGHTNING, "elem_ch": 0.45, "cut": false, "desc": "Estocada longa que atinge inimigos distantes; 3º golpe dispara lança elétrica!"}],
		["executioner_greataxe", "Machado Carrasco", WeaponData.Category.MELEE, WeaponData.FireMode.MELEE, WeaponData.Rarity.RARE, 20, 1.65, 0, 0, 0.0, 0.0, 54.0, 0.0, 0.20, 1, "bullet_heavy", Color("#EF4444"), "melee", 78, {"sub": "Machado Pesado", "arc": 145.0, "mstyle": "greataxe_cleave", "combo": "spin_360", "kb": 150.0, "cut": true, "desc": "Golpes brutais; o 3º ataque executa um Giro 360° devastador ao redor do herói!"}],
		["chain_flame_whip", "Chicote Ígneo", WeaponData.Category.MELEE, WeaponData.FireMode.MELEE, WeaponData.Rarity.EPIC, 14, 2.2, 0, 1, 0.0, 0.0, 88.0, 0.0, 0.18, 1, "fireball", Color("#F97316"), "melee", 102, {"sub": "Chicote Flamejante", "arc": 52.0, "mstyle": "whip_crack", "elem": WeaponData.ElementType.FIRE, "elem_ch": 0.65, "cut": true, "desc": "Estalo linear de longo alcance (88px) que incendeia todos os alvos na linha!"}],
		["soul_reaper_scythe", "Foice Ceifadora", WeaponData.Category.MELEE, WeaponData.FireMode.MELEE, WeaponData.Rarity.LEGENDARY, 22, 1.75, 0, 1, 0.0, 0.0, 64.0, 0.0, 0.25, 1, "shadow_bolt", Color("#A855F7"), "melee", 148, {"sub": "Foice Giratória", "arc": 255.0, "mstyle": "scythe_reap", "combo": "spin_360", "vortex": 90.0, "mark": true, "elem": WeaponData.ElementType.SHADOW, "elem_ch": 0.70, "cut": true, "desc": "Varredura circular sombria que puxa inimigos para perto, corta balas e drena almas!"}],

		# === G. SPECIAL & EXPERIMENTAL (5) ===
		["shadow_kunai", "Kunais Sombrias", WeaponData.Category.SPECIAL, WeaponData.FireMode.AUTO, WeaponData.Rarity.RARE, 6, 2.8, 0, 2, 0.0, 460.0, 320.0, 16.0, 0.18, 3, "kunai", Color("#C084FC"), "melee", 72, {"sub": "Arremesso Retorno", "boomerang": true, "pierce": 1, "desc": "Arremessa 3 kunais em leque que retornam perfurando."}],
		["chakram_disc", "Chakram Serrilhado", WeaponData.Category.SPECIAL, WeaponData.FireMode.SEMI, WeaponData.Rarity.RARE, 13, 2.1, 0, 2, 0.0, 500.0, 520.0, 2.0, 0.22, 1, "chakram_disc_proj", Color("#38BDF8"), "melee", 78, {"sub": "Disco Ricochete", "bounce": 4, "ebounce": 2, "pierce": 2, "desc": "Disco giratório que rebate 4x nas paredes e salta entre alvos cortando tudo!"}],
		["arcanist_mine_layer", "Lançador de Armadilhas", WeaponData.Category.SPECIAL, WeaponData.FireMode.SEMI, WeaponData.Rarity.EPIC, 28, 1.8, 0, 3, 0.0, 0.0, 180.0, 0.0, 0.15, 1, "rune_mine", Color("#2DD4BF"), "reload", 98, {"sub": "Minas de Proximidade", "mine": true, "max_sum": 5, "expl": 60.0, "elem": WeaponData.ElementType.ARCANE, "desc": "Planta até 5 minas rúnicas no solo que detonam quando inimigos se aproximam!"}],
		["crystal_crossbow", "Besta de Cristal", WeaponData.Category.SPECIAL, WeaponData.FireMode.CHARGE, WeaponData.Rarity.LEGENDARY, 28, 1.4, 0, 2, 0.0, 620.0, 520.0, 1.0, 0.30, 1, "crystal_bolt", Color("#38BDF8"), "sniper", 138, {"sub": "Besta Carregável", "charge": 0.55, "pierce": 3, "elem": WeaponData.ElementType.ICE, "elem_ch": 0.50, "desc": "Besta carregável de alta penetração com estilhaço glacial."}],
		["supernova_ring_caster", "Emissor Anel Estelar", WeaponData.Category.SPECIAL, WeaponData.FireMode.CHARGE, WeaponData.Rarity.MYTHIC, 12, 1.6, 0, 4, 0.0, 360.0, 320.0, 0.0, 0.24, 8, "star_orb", Color("#FF3B6B"), "magic", 198, {"sub": "Anel 360° Adaptativo", "charge": 0.60, "ring_fire": true, "slug_mode": true, "trail": true, "pierce": 1, "elem": WeaponData.ElementType.ARCANE, "elem_ch": 0.50, "desc": "Toque dispara 8 estrelas em 360° deixando rastro de dano; carregar foca super-estrela!"}],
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
		w.icon_path = "res://assets/ui/icons_weapons/%s.png" % w.id
		match w.category:
			WeaponData.Category.PISTOL:
				w.grip_offset = Vector2(7.0, 0.0)
				w.muzzle_distance = 15.0
			WeaponData.Category.RIFLE:
				w.grip_offset = Vector2(9.0, 0.0)
				w.muzzle_distance = 20.0
			WeaponData.Category.SNIPER:
				w.grip_offset = Vector2(10.0, 0.0)
				w.muzzle_distance = 23.0
			WeaponData.Category.SHOTGUN:
				w.grip_offset = Vector2(9.0, 0.0)
				w.muzzle_distance = 19.0
			WeaponData.Category.MACHINEGUN:
				w.grip_offset = Vector2(9.0, 1.0)
				w.muzzle_distance = 21.0
			WeaponData.Category.ENERGY:
				w.grip_offset = Vector2(9.0, 0.0)
				w.muzzle_distance = 20.0
			WeaponData.Category.EXPLOSIVE:
				w.grip_offset = Vector2(9.0, 0.0)
				w.muzzle_distance = 21.0
			WeaponData.Category.MAGIC:
				w.grip_offset = Vector2(8.0, 0.0)
				w.muzzle_distance = 18.0
			WeaponData.Category.MELEE:
				w.grip_offset = Vector2(8.0, 0.0)
				w.muzzle_distance = 16.0
			_:
				w.grip_offset = Vector2(8.0, 0.0)
				w.muzzle_distance = 17.0

		var ex: Dictionary = d[19]
		w.subfamily = String(ex.get("sub", ""))
		w.description = String(ex.get("desc", ""))
		w.last_shot_bonus = float(ex.get("last_shot", 1.0))
		w.burst_count = int(ex.get("burst", 1))
		w.spinup_max_bonus = float(ex.get("spinup", 0.0))
		w.knockback = float(ex.get("kb", 75.0))
		w.recoil_px = float(ex.get("recoil", 3.5))
		w.pierce_count = int(ex.get("pierce", 0))
		w.bounce_count = int(ex.get("bounce", 0))
		w.enemy_bounce_count = int(ex.get("ebounce", 0))
		w.homing_strength = float(ex.get("homing", 0.0))
		w.explosion_radius = float(ex.get("expl", 0.0))
		w.leaves_fire_pool = bool(ex.get("fire_pool", false))
		w.chain_lightning_targets = int(ex.get("chain", 0))
		w.boomerang_return = bool(ex.get("boomerang", false))
		w.split_count = int(ex.get("split", 0))
		w.sticky_fuse_time = float(ex.get("sticky", 0.0))
		w.vortex_pull_force = float(ex.get("vortex", 0.0))
		w.field_duration = float(ex.get("field", 0.0))
		w.summon_kind = String(ex.get("summon", ""))
		w.max_summons = int(ex.get("max_sum", 3))
		w.is_mine = bool(ex.get("mine", false))
		w.radial_ring_fire = bool(ex.get("ring_fire", false))
		w.leaves_damage_trail = bool(ex.get("trail", false))
		w.applies_mark = bool(ex.get("mark", false))
		w.charge_slug_mode = bool(ex.get("slug_mode", false))
		w.melee_arc_degrees = float(ex.get("arc", 115.0))
		w.melee_style = String(ex.get("mstyle", "slash"))
		w.combo_finisher = String(ex.get("combo", ""))
		w.destroys_projectiles = bool(ex.get("cut", false))
		w.stun_duration = float(ex.get("stun", 0.0))
		w.charge_time = float(ex.get("charge", 0.65))
		w.element = int(ex.get("elem", WeaponData.ElementType.NONE)) as WeaponData.ElementType
		w.element_chance = float(ex.get("elem_ch", 0.0))
		if ex.has("multi_elem"):
			var me := PackedInt32Array()
			for ev in ex["multi_elem"]:
				me.append(int(ev))
			w.multi_elements = me
		_save(w, "res://data/weapons/%s.tres" % w.id)

func _gen_enemies_and_bosses() -> void:
	# [id, name, biome, ai, boss, cell_sz, hp, armor, dmg, spd, atk_rng, pref_dist, cd, tele, pspd, foot_r, h_shape, h_off, h_size, cmin, cmax, cchance, orbs, crys, weight]
	var C := EnemyData.HurtboxShape.CIRCLE
	var R := EnemyData.HurtboxShape.RECT
	var P := EnemyData.HurtboxShape.CAPSULE

	var defs := [
		# --- MUNDO 1: FLORESTA ANTIGA (forest) ---
		["thorn_imp", "Diabrete Espinhoso", "forest", EnemyData.AIType.FLANK_SWARMER, false, 32, 22, 0, 2, 74.0, 24.0, 14.0, 1.0, 0.28, 0.0, 5.5, C, Vector2(0, -8), Vector2(16, 16), 1, 2, 0.70, 1, 0, 1],
		["ruin_archer", "Arqueiro Silvestre", "forest", EnemyData.AIType.RANGED_STRAFER, false, 32, 20, 0, 2, 56.0, 195.0, 118.0, 1.55, 0.42, 175.0, 5.5, P, Vector2(0, -11), Vector2(15, 21), 1, 2, 0.80, 1, 0, 1],
		["spore_shaman", "Xamã de Esporos", "forest", EnemyData.AIType.HAZARD_CASTER, false, 32, 26, 0, 2, 48.0, 190.0, 125.0, 2.0, 0.48, 155.0, 5.5, P, Vector2(0, -11), Vector2(16, 22), 1, 3, 0.85, 2, 0, 2],
		["moss_golem", "Golem Musgoso", "forest", EnemyData.AIType.GUARDIAN_PROTECTOR, false, 32, 38, 6, 3, 44.0, 140.0, 68.0, 2.1, 0.52, 145.0, 6.5, R, Vector2(0, -11), Vector2(18, 20), 2, 3, 0.90, 2, 0, 2],

		# --- MUNDO 2: CAVERNAS & CRIPTAS SOMBRIAS (crypt) ---
		["skeleton_acolyte", "Acólito Esqueleto", "crypt", EnemyData.AIType.MELEE_CHASER, false, 32, 28, 0, 3, 68.0, 24.0, 14.0, 1.0, 0.28, 0.0, 5.5, P, Vector2(0, -11), Vector2(15, 21), 1, 2, 0.78, 1, 0, 1],
		["bone_archer", "Arqueiro Ósseo", "crypt", EnemyData.AIType.RANGED_STRAFER, false, 32, 25, 0, 3, 56.0, 200.0, 118.0, 1.5, 0.40, 180.0, 5.5, P, Vector2(0, -11), Vector2(15, 21), 1, 3, 0.82, 1, 0, 2],
		["aether_cultist", "Cultista Sombrio", "crypt", EnemyData.AIType.COVER_BURSTER, false, 32, 32, 0, 3, 50.0, 195.0, 120.0, 1.8, 0.45, 165.0, 5.5, P, Vector2(0, -11), Vector2(16, 22), 2, 3, 0.88, 2, 0, 2],
		["volatile_slime", "Slime Volátil", "crypt", EnemyData.AIType.EXPLODING_HOPPER, false, 32, 30, 0, 3, 72.0, 28.0, 12.0, 1.15, 0.30, 140.0, 6.0, C, Vector2(0, -6), Vector2(18, 18), 1, 3, 0.80, 1, 0, 2],

		# --- MUNDO 3: FORTALEZA MECÂNICA (bay) ---
		["mech_corsair", "Corsário Blindado", "bay", EnemyData.AIType.SHIELD_CORSAIR, false, 32, 42, 8, 3, 64.0, 120.0, 48.0, 1.35, 0.36, 185.0, 6.0, P, Vector2(0, -11), Vector2(16, 22), 2, 3, 0.85, 1, 0, 2],
		["deck_bomber", "Artilheiro Industrial", "bay", EnemyData.AIType.BOMB_LOBBER, false, 32, 36, 0, 4, 52.0, 210.0, 130.0, 2.0, 0.58, 165.0, 5.5, P, Vector2(0, -11), Vector2(15, 21), 2, 4, 0.88, 2, 0, 2],
		["watch_turret", "Torreta Automática", "bay", EnemyData.AIType.STATIC_TURRET, false, 32, 48, 10, 3, 0.0, 240.0, 180.0, 1.6, 0.40, 175.0, 6.5, R, Vector2(0, -9), Vector2(18, 17), 2, 4, 0.90, 2, 0, 3],
		["volt_siren", "Valquíria Voltaica", "bay", EnemyData.AIType.DODGING_ZAPPER, false, 32, 36, 0, 3, 78.0, 190.0, 108.0, 1.5, 0.38, 205.0, 5.5, P, Vector2(0, -13), Vector2(15, 21), 2, 4, 0.88, 2, 0, 3],

		# --- MUNDO 4: TEMPLO ARCANO (citadel) ---
		["laser_sentinel", "Sentinela Prisma", "citadel", EnemyData.AIType.LASER_SNIPER, false, 32, 48, 0, 4, 60.0, 255.0, 150.0, 1.95, 0.68, 0.0, 6.0, C, Vector2(0, -13), Vector2(19, 19), 2, 4, 0.88, 2, 0, 3],
		["core_summoner", "Invocador Astral", "citadel", EnemyData.AIType.DRONE_SUMMONER, false, 32, 54, 0, 4, 48.0, 220.0, 145.0, 2.3, 0.50, 175.0, 6.0, P, Vector2(0, -11), Vector2(16, 22), 3, 4, 0.92, 3, 0, 3],
		["arcane_weaver", "Tecelão Elemental", "citadel", EnemyData.AIType.ELEMENTAL_WEAVER, false, 32, 50, 6, 4, 62.0, 215.0, 125.0, 1.55, 0.40, 190.0, 5.5, P, Vector2(0, -12), Vector2(16, 22), 2, 5, 0.90, 2, 0, 3],
		["iron_colossus", "Colosso do Templo", "citadel", EnemyData.AIType.ARMORED_COLOSSUS, false, 48, 86, 18, 4, 46.0, 150.0, 58.0, 1.85, 0.52, 165.0, 9.5, P, Vector2(0, -16), Vector2(24, 32), 4, 6, 1.0, 3, 0, 4],

		# --- MUNDO 5: O ABISMO (abyss) ---
		["void_stalker", "Espreitador do Abismo", "abyss", EnemyData.AIType.BLINK_ASSASSIN, false, 32, 56, 0, 4, 84.0, 210.0, 80.0, 1.65, 0.42, 210.0, 5.5, P, Vector2(0, -11), Vector2(15, 21), 3, 5, 0.88, 2, 0, 3],
		["abyssal_pyromancer", "Arauto Abissal", "abyss", EnemyData.AIType.BERSERK_CASTER, false, 32, 62, 8, 4, 58.0, 230.0, 130.0, 1.55, 0.42, 195.0, 5.5, P, Vector2(0, -12), Vector2(16, 22), 3, 5, 0.90, 3, 0, 4],
		["null_eye", "Olho da Ruína", "abyss", EnemyData.AIType.VOID_SUPPRESSOR, false, 32, 58, 6, 5, 62.0, 240.0, 140.0, 1.70, 0.45, 200.0, 6.0, C, Vector2(0, -13), Vector2(20, 20), 3, 5, 0.90, 2, 0, 4],
		["dread_juggernaut", "Juggernaut Abissal", "abyss", EnemyData.AIType.ARMORED_COLOSSUS, false, 48, 108, 24, 5, 50.0, 175.0, 62.0, 1.70, 0.48, 180.0, 10.0, P, Vector2(0, -16), Vector2(25, 33), 4, 7, 1.0, 3, 0, 5],

		# --- 5 CHEFES EXCLUSIVOS (1 POR MUNDO) ---
		["ancient_treant", "Colosso Silvestre", "forest", EnemyData.AIType.BOSS_TREANT, true, 64, 340, 20, 3, 50.0, 270.0, 115.0, 1.85, 0.55, 150.0, 13.0, P, Vector2(0, -7), Vector2(36, 44), 22, 28, 1.0, 10, 25, 10],
		["crowned_specter", "Espectro Coroado", "crypt", EnemyData.AIType.BOSS_SPECTER, true, 64, 460, 0, 3, 60.0, 290.0, 120.0, 1.75, 0.52, 160.0, 13.0, P, Vector2(0, -7), Vector2(34, 42), 28, 36, 1.0, 12, 38, 10],
		["iron_corsair", "Capitão Encouraçado", "bay", EnemyData.AIType.BOSS_CORSAIR, true, 64, 620, 45, 4, 54.0, 290.0, 110.0, 1.70, 0.55, 170.0, 14.0, P, Vector2(0, -7), Vector2(36, 44), 36, 46, 1.0, 14, 55, 10],
		["archon_core", "Núcleo Arconte", "citadel", EnemyData.AIType.BOSS_ARCHON, true, 96, 820, 65, 4, 50.0, 320.0, 130.0, 1.62, 0.58, 180.0, 16.0, C, Vector2(0, -6), Vector2(46, 46), 44, 56, 1.0, 16, 75, 10],
		["abyssal_sovereign", "Soberano do Abismo", "abyss", EnemyData.AIType.BOSS_SOVEREIGN, true, 96, 1080, 80, 5, 56.0, 350.0, 125.0, 1.50, 0.54, 195.0, 16.0, P, Vector2(0, -7), Vector2(46, 52), 58, 72, 1.0, 20, 110, 12],
	]

	for d in defs:
		var e := EnemyData.new()
		e.id = d[0]
		e.display_name = d[1]
		e.biome_id = d[2]
		e.ai_type = d[3]
		e.is_boss = d[4]
		e.sprite_cell_size = d[5]
		e.max_hp = d[6]
		e.max_armor = d[7]
		e.damage = d[8]
		e.move_speed = d[9]
		e.attack_range = d[10]
		e.preferred_distance = d[11]
		e.attack_cooldown = d[12]
		e.telegraph_time = d[13]
		e.projectile_speed = d[14]
		e.collision_radius = d[15]
		e.hurtbox_shape = d[16]
		e.hurtbox_offset = d[17]
		e.hurtbox_size = d[18]
		e.coin_min = d[19]
		e.coin_max = d[20]
		e.coin_drop_chance = d[21]
		e.energy_orbs = d[22]
		e.crystal_reward = d[23]
		e.threat_weight = d[24]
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
		["forest", "Floresta Antiga", 1, "forest", Color(0.86, 0.94, 0.88), Color("#1F3327"), Color("#3D5C47"), Color("#4ADE80"), ["thorn_imp", "ruin_archer", "spore_shaman", "moss_golem"], "ancient_treant"],
		["crypt", "Cavernas Sombrias", 2, "crypt", Color(0.84, 0.80, 0.96), Color("#2A2238"), Color("#4A3B66"), Color("#8B5CF6"), ["skeleton_acolyte", "bone_archer", "aether_cultist", "volatile_slime"], "crowned_specter"],
		["bay", "Fortaleza Mecânica", 3, "bay", Color(0.82, 0.90, 0.98), Color("#223344"), Color("#4B6278"), Color("#38BDF8"), ["mech_corsair", "deck_bomber", "watch_turret", "volt_siren"], "iron_corsair"],
		["citadel", "Templo Arcano", 4, "citadel", Color(0.80, 0.92, 0.96), Color("#1F2633"), Color("#425066"), Color("#22D3EE"), ["laser_sentinel", "core_summoner", "arcane_weaver", "iron_colossus"], "archon_core"],
		["abyss", "O Abismo", 5, "abyss", Color(0.92, 0.78, 0.86), Color("#241320"), Color("#4F1D38"), Color("#FF3B6B"), ["void_stalker", "abyssal_pyromancer", "null_eye", "dread_juggernaut"], "abyssal_sovereign"],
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
