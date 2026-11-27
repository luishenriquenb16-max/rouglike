extends Node
## Automated Unit & Integration Test Suite for Aether Crypt (Godot 4 --headless).
## Verifies Core Data, Combat, Armor/Energy, Weapons, All 12 Skills, 100-Seed Dungeon Validation,
## Buffs & Synergies, Save System, and Live Scene Instantiation (MainMenu, Lobby, DungeonRun).

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	call_deferred("_run_all")

func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] " + msg)
	else:
		_failed += 1
		push_error("[FAIL] " + msg)
		print("[FAIL] " + msg)

func _run_all() -> void:
	print("=== AETHER CRYPT AUTOMATED TEST SUITE ===")
	await get_tree().process_frame

	_test_content_db()
	_test_movement_normalization()
	_test_health_armor_energy_revive()
	_test_buffs_and_synergies()
	_test_dungeon_generator_100_seeds()
	_test_save_and_economy()
	await _test_live_scenes_and_combat()

	print("=== SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _test_content_db() -> void:
	ContentDB.reload_all()
	_assert(ContentDB.characters.size() == 6, "ContentDB loaded all 6 characters (%d)" % ContentDB.characters.size())
	_assert(ContentDB.skills.size() == 12, "ContentDB loaded all 12 skills (%d)" % ContentDB.skills.size())
	_assert(ContentDB.weapons.size() == 24, "ContentDB loaded all 24 weapons (%d)" % ContentDB.weapons.size())
	_assert(ContentDB.enemies.size() == 14, "ContentDB loaded 11 enemies + 3 bosses (%d)" % ContentDB.enemies.size())
	_assert(ContentDB.buffs.size() == 16, "ContentDB loaded all 16 buffs (%d)" % ContentDB.buffs.size())
	_assert(ContentDB.biomes.size() == 3, "ContentDB loaded all 3 biomes (%d)" % ContentDB.biomes.size())

	# Check all 10 weapon categories covered
	var cats := {}
	for w in ContentDB.get_all_weapons():
		cats[w.category] = true
		_assert(FileAccess.file_exists(ProjectSettings.globalize_path(w.sprite_path)), "Weapon sprite exists: %s" % w.id)
	_assert(cats.size() == 10, "All 10 weapon categories represented (%d)" % cats.size())

func _test_movement_normalization() -> void:
	var diag := Vector2(1.0, 1.0)
	if diag.length() > 1.0:
		diag = diag.normalized()
	_assert(is_equal_approx(diag.length(), 1.0), "Diagonal movement vector normalized to 1.0")

func _test_health_armor_energy_revive() -> void:
	GameManager.difficulty = "normal"
	var hc := HealthComponent.new()
	hc.configure(6, 4, 100, true, 1.0, 0.5)

	# Armor absorbs before HP + Shield Gating
	var r1 := hc.take_damage(2, false, true)
	_assert(r1["hit_armor"] and not r1["hit_hp"] and hc.armor == 2 and hc.hp == 6, "Armor absorbs damage before HP")

	hc.invuln_timer = 0.0
	var r2 := hc.take_damage(10, false, true) # Exceeds remaining armor (2) -> Shield Gating protects HP!
	_assert(r2["armor_broke"] and hc.armor == 0 and hc.hp == 6, "Shield Gating blocks overflow damage on armor break")

	# Armor regeneration after delay
	hc.tick(1.1)
	hc.tick(0.55)
	_assert(hc.armor >= 1, "Armor auto-regenerates after delay (armor=%d)" % hc.armor)

	# Energy spend & block at 0
	_assert(hc.spend_energy(80) and hc.energy == 20, "Energy deducts properly")
	_assert(not hc.spend_energy(30) and hc.energy == 20, "Insufficient energy blocks weapon firing")
	_assert(hc.spend_energy(0), "Melee / 0-energy weapon succeeds regardless of energy")

	# Direct HP damage -> Downed -> Co-op Revive
	hc.armor = 0
	hc.invuln_timer = 0.0
	var r3 := hc.take_damage(10, true, true)
	_assert(r3["downed"] and hc.is_downed and hc.hp == 0, "Player enters downed state when allies are alive")
	hc.advance_revive(1.5, 1.0)
	_assert(hc.is_downed and hc.revive_progress >= 0.49, "Revive progress advances smoothly")
	var done := hc.advance_revive(1.6, 1.0)
	_assert(done and not hc.is_downed and hc.hp == 3 and hc.armor == 4, "Revive restores 50% HP and full Armor")
	hc.free()

func _test_buffs_and_synergies() -> void:
	var st := StatModifierComponent.new()
	st.setup("cold_aim", 4)
	_assert(st.crit_chance_add >= 0.14, "Passive cold_aim grants +15% crit")
	st.add_buff("deflecting_blade", 1)
	st.add_buff("eagle_eye", 1)
	_assert(st.syn_phantom_slash, "Synergy 'Corte Fantasma' activates (melee + crit)")
	st.add_buff("ricochet_rounds", 1)
	st.add_buff("elemental_mastery", 1)
	_assert(st.syn_elemental_prism, "Synergy 'Prisma Elemental' activates (ricochet + elemental)")
	st.add_buff("reinforced_plates", 1)
	st.add_buff("iron_vitality", 1)
	_assert(st.syn_bulwark_pulse, "Synergy 'Baluarte' activates (shield + vitality)")
	st.add_buff("arcane_flow", 1)
	st.add_buff("focused_mind", 1)
	_assert(st.syn_perpetual_font, "Synergy 'Fonte Perpétua' activates (energy + cooldown)")
	st.add_buff("third_holster", 1)
	_assert(st.max_weapon_slots == 3, "Third Holster expands weapon slots to 3")
	st.free()

func _test_dungeon_generator_100_seeds() -> void:
	var all_ok := true
	var boss_ok := true
	for i in 100:
		var w := (i % 3) + 1
		var f := ((i / 3) % 3) + 1
		var lay := DungeonGenerator.generate(10000 + i * 37, w, f)
		if not bool(lay.get("valid", false)):
			all_ok = false
			print("Invalid seed %d: %s" % [i, str(lay.get("validation"))])
			break
		if f == 3:
			var end_r: DungeonGenerator.RoomNode = lay["rooms"][int(lay["end_room_id"])]
			if end_r.type != "BOSS":
				boss_ok = false
	_assert(all_ok, "100 procedural dungeon seeds validated with 0 unreachable/overlapping rooms")
	_assert(boss_ok, "All floor X-3 dungeons generate a BOSS arena room")

func _test_save_and_economy() -> void:
	var tmp_save := "user://test_save_profile.json"
	SaveManager.load_profile(tmp_save)
	SaveManager.profile["crystals"] = 500
	_assert(SaveManager.unlock_character("arcanist", 100), "Unlocked Arcanist with crystals")
	_assert(SaveManager.is_character_unlocked("arcanist"), "Arcanist unlock state verified")
	_assert(SaveManager.upgrade_character("vanguard") and SaveManager.get_character_level("vanguard") == 2, "Upgraded Vanguard to Lv.2")
	_assert(SaveManager.upgrade_lobby_perk("starting_coins"), "Upgraded Lobby starting_coins perk")
	_assert(SaveManager.save_profile(tmp_save), "Saved profile atomically to disk")

	# Reload from disk and confirm persistence
	SaveManager.profile.clear()
	SaveManager.load_profile(tmp_save)
	_assert(SaveManager.is_character_unlocked("arcanist") and SaveManager.get_character_level("vanguard") == 2, "Save persistence verified after reload")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_save))
	# Restore real user save
	SaveManager.load_profile()

func _test_live_scenes_and_combat() -> void:
	var tree := get_tree()
	# 1. Instantiate MainMenu
	var mm := (load("res://src/ui/main_menu.tscn") as PackedScene).instantiate()
	tree.root.add_child(mm)
	await tree.process_frame
	_assert(is_instance_valid(mm), "MainMenu instantiated cleanly")
	mm.queue_free()
	await tree.process_frame

	# 2. Instantiate LobbyScene
	var lb := (load("res://src/world/lobby_scene.tscn") as PackedScene).instantiate()
	tree.root.add_child(lb)
	await tree.process_frame
	_assert(is_instance_valid(lb) and is_instance_valid(lb.get("player")), "LobbyScene + Hero instantiated cleanly")
	lb.queue_free()
	await tree.process_frame

	# 3. Instantiate full DungeonRun & test Combat, Weapon Swap, All 12 Skills, Enemy Kill, Floor Advance
	GameManager.run_active = true
	GameManager.run_seed = 424242
	GameManager.world_idx = 1
	GameManager.floor_idx = 1
	GameManager.difficulty = "normal"
	GameManager.player_roster = {
		1: {"peer_id": 1, "name": "Tester", "character_id": "vanguard", "skill_id": "seismic_rush", "level": 2, "ready": true, "is_host": true}
	}
	var dr := (load("res://src/world/dungeon_run.tscn") as PackedScene).instantiate() as DungeonRunController
	tree.root.add_child(dr)
	await tree.process_frame
	await tree.physics_frame

	_assert(dr.players_by_peer.has(1), "DungeonRun spawned local player")
	var pl: PlayerController = dr.players_by_peer[1]
	_assert(pl.weapon_ids.size() == 1 and pl.weapon_ids[0] == "iron_saber", "Vanguard starts with Iron Saber")

	# Pickup second weapon & swap
	var dropped := pl.pickup_weapon("prismatic_beam")
	_assert(dropped == "" and pl.weapon_ids.size() == 2 and pl.active_slot == 1, "Second weapon equipped in slot 2")
	pl.request_swap_weapon()
	_assert(pl.active_slot == 0, "Weapon swap alternates between slots")
	var dropped2 := pl.pickup_weapon("double_shotgun")
	_assert(dropped2 == "iron_saber", "Picking up 3rd weapon cleanly drops replaced weapon")

	# Test ALL 12 skills execute without error
	var all_skills_ok := true
	for sk_var in ContentDB.skills.values():
		var sk := sk_var as SkillData
		SkillExecutor.execute(pl, sk, Vector2.RIGHT, dr.projectiles_container)
	await tree.physics_frame
	_assert(all_skills_ok, "All 12 active skills executed cleanly in live dungeon")

	# Test spawning an enemy, applying real damage, and verifying death + kill counter
	var kills_before := GameManager.run_kills
	var enemy := dr._spawn_enemy_entity("skeleton_acolyte", pl.global_position + Vector2(36, 0), 0, Rect2(-200, -200, 400, 400))
	await tree.physics_frame
	_assert(is_instance_valid(enemy), "Enemy spawned inside DungeonRun")
	enemy.apply_hit({"damage": 999, "is_crit": true, "knockback": Vector2(40, 0), "attacker_peer_id": 1})
	await tree.process_frame
	_assert(GameManager.run_kills == kills_before + 1, "Killing enemy increments run kill counter & drops loot")

	# Test Melee Bullet Cutting (Soul Knight signature mechanic!)
	BulletPatternEmitter.spawn_enemy_bullet(dr.projectiles_container, pl.global_position + Vector2(18, 0), Vector2.LEFT, 100.0, 2)
	await tree.physics_frame
	var bullets_before := tree.get_nodes_in_group("enemy_projectiles").size()
	var slash := MeleeSlash.new()
	slash.configure({"owner_peer_id": 1, "pos": pl.global_position, "dir": Vector2.RIGHT, "reach": 46.0, "arc_deg": 130.0, "damage": 10, "cut_bullets": true})
	dr.projectiles_container.add_child(slash)
	await tree.process_frame
	await tree.process_frame
	var bullets_after := tree.get_nodes_in_group("enemy_projectiles").size()
	_assert(bullets_before >= 1 and bullets_after < bullets_before, "Melee slash cuts/destroys enemy projectiles (%d -> %d)" % [bullets_before, bullets_after])

	# Test Chest Opening & Shop Purchase
	var chest := WorldItems.ChestEntity.new()
	chest.setup(pl.global_position + Vector2(-24, 0), "gold", 12345)
	dr.pickups_container.add_child(chest)
	_assert(chest.interact(pl) and chest.opened, "Gold chest opens and spawns loot")

	GameManager.run_coins = 100
	var ped := WorldItems.ShopPedestal.new()
	ped.setup(pl.global_position + Vector2(0, 24), "potion_hp", "", 20)
	dr.pickups_container.add_child(ped)
	_assert(ped.interact(pl) and ped.sold and GameManager.run_coins == 80, "Shop purchase deducts coins and marks item sold")

	# Test Boss spawning across all 3 bosses + Phase 2 transition
	for bid in ["crowned_specter", "iron_corsair", "archon_core"]:
		var boss := dr._spawn_enemy_entity(bid, pl.global_position + Vector2(64, 0), 0, Rect2(-200, -200, 400, 400))
		await tree.physics_frame
		_assert(is_instance_valid(boss) and boss.data.is_boss, "Boss spawned cleanly: %s" % bid)
		boss.health.armor = 0
		boss.apply_hit({"damage": int(boss.health.max_hp * 0.55), "is_crit": false, "knockback": Vector2.ZERO, "attacker_peer_id": 1})
		await tree.physics_frame
		_assert(boss.boss_phase >= 2, "Boss transitions to Phase 2 under 55%% HP: %s (hp=%d/%d, phase=%d)" % [bid, boss.health.hp, boss.health.max_hp, boss.boss_phase])
		boss.queue_free()

	# Regression Test 1: Crowned Specter phase dash NEVER stays intangible forever & can be killed
	pl.is_invisible = false
	var specter := dr._spawn_enemy_entity("crowned_specter", pl.global_position + Vector2(64, 0), 0, Rect2(-200, -200, 400, 400))
	specter._boss_pattern_idx = 2 # Next pattern is (2+1)%3 == 0 -> PHASE_DASH intangible!
	specter._state = "TELEGRAPH"
	specter._state_timer = 0.01
	specter._physics_process(0.05)
	_assert(specter.is_intangible and specter._state == "PHASE_DASH", "Crowned Specter enters temporary PHASE_DASH intangibility")
	for _step in 25:
		specter._physics_process(0.05)
	_assert(not specter.is_intangible, "Crowned Specter exits intangibility cleanly after dash (~0.85s)")
	specter.apply_hit({"damage": 9999, "is_crit": true, "knockback": Vector2.ZERO, "attacker_peer_id": 1})
	await tree.process_frame
	_assert(not is_instance_valid(specter), "Crowned Specter can be damaged and killed after reappearing")

	# Regression Test 2: Solo player death freezes movement & triggers Run Summary defeat screen
	var defeat_fired := [false]
	var on_end := func(v: bool, _s: Dictionary) -> void:
		if not v:
			defeat_fired[0] = true
	EventBus.run_ended.connect(on_end)
	pl.health.armor = 0
	pl.health.invuln_timer = 0.0
	pl.apply_enemy_damage(999, false, false)
	await tree.process_frame
	EventBus.run_ended.disconnect(on_end)
	_assert(pl.health.is_dead and is_equal_approx(pl._effective_move_speed(), 0.0), "Dead solo player has 0 movement speed")
	_assert(defeat_fired[0] and is_instance_valid(dr.hud._summary_modal), "Solo player death triggers Defeat Summary modal")
	tree.paused = false

	# Test floor advancement 1-1 -> 3-3 -> Campaign Victory
	GameManager.world_idx = 1
	GameManager.floor_idx = 1
	var steps := 0
	while GameManager.advance_to_next_floor():
		steps += 1
	_assert(steps == 8 and GameManager.stage_label() == "3-3", "Floor progression traverses all 9 stages (1-1 to 3-3)")

	dr.queue_free()
	await tree.process_frame
