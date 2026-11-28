extends Node
## Automated Live GPU Visual Verification Tool (runs inside full SceneTree with all Autoloads).
## Captures 1280x720 screenshots of all 5 Worlds, Bosses, 56-Weapon Arsenal Codex,
## Pause Arsenal Inspector, Centered Gates, and [F3] Hitbox Debug Mode.

var _mode: String = "full"
var _out_dir: String = ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mode="):
			_mode = arg.get_slice("=", 1)
		elif arg.begins_with("--out="):
			_out_dir = arg.get_slice("=", 1)
	if _out_dir == "":
		_out_dir = ProjectSettings.globalize_path("res://assets/catalog")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	call_deferred("_run_captures")

func _snap(filename: String) -> void:
	for _i in 5:
		await get_tree().process_frame
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_out_dir + "/" + filename)
	print("[CAPTURED] " + filename)

func _run_captures() -> void:
	var tree := get_tree()
	await tree.process_frame
	await _capture_overhaul_showcase()
	tree.quit(0)

func _capture_overhaul_showcase() -> void:
	var tree := get_tree()

	# 1. Sanctuary Lobby + 56-Weapon Arsenal Codex Modal
	var prev_sb := bool(SaveManager.profile["lobby_upgrades"].get("unlock_all_sandbox", false))
	SaveManager.profile["lobby_upgrades"]["unlock_all_sandbox"] = true
	var lb := (load("res://src/world/lobby_scene.tscn") as PackedScene).instantiate()
	tree.root.add_child(lb)
	await _snap("screen_10_lobby_arsenal_bar.png")
	if lb.has_method("_open_arsenal_modal"):
		lb.call("_open_arsenal_modal")
		await _snap("screen_11_arsenal_codex_56.png")
		lb.call("_clear_modal")
	lb.queue_free()
	SaveManager.profile["lobby_upgrades"]["unlock_all_sandbox"] = prev_sb
	await tree.process_frame

	# 2. World 1 (Floresta Antiga) + Boss Ente Primordial + Mythic Weapon
	await _capture_biome_showcase(1, 3, "deadeye", "piercing_barrage", "seraph_judgement", "ancient_treant", "spore_shaman", "screen_12_world1_forest_treant.png", true, false, false)

	# 3. World 2 (Cavernas Sombrias) — Centered Gates + [F3] Hitbox Debug Mode + Weapon Comparison Prompt!
	await _capture_biome_showcase(2, 1, "vanguard", "seismic_rush", "tesla_arc_cannon", "skeleton_acolyte", "dread_juggernaut", "screen_13_hitbox_debug_and_gates.png", false, true, false)

	# 4. World 4 (Templo Arcano) — Pause Menu Arsenal & Relic Inspector
	await _capture_biome_showcase(4, 2, "arcanist", "stellar_orbs", "chaos_archmage_staff", "void_invoker", "mirror_warden", "screen_14_pause_arsenal_inspector.png", false, false, true)

	# 5. World 5 (O Abismo) + Final Boss Soberano do Abismo (96x96) + Summons!
	await _capture_biome_showcase(5, 3, "phantom", "shadow_veil", "soul_reaper_scythe", "abyssal_sovereign", "abyss_stalker", "screen_15_world5_abyss_sovereign.png", true, false, false)

func _capture_biome_showcase(w_idx: int, f_idx: int, cid: String, sid: String, extra_w: String, e1: String, e2: String, fname: String, is_boss: bool, show_debug: bool, show_pause: bool) -> void:
	var tree := get_tree()
	CombatDebugOverlay.enabled = show_debug
	GameManager.run_active = true
	GameManager.run_seed = 9150 + w_idx * 137
	GameManager.world_idx = w_idx
	GameManager.floor_idx = f_idx
	GameManager.loop_cycle = 0
	GameManager.difficulty = "veteran"
	GameManager.run_coins = 64 + w_idx * 28
	GameManager.player_roster = {
		1: {"peer_id": 1, "name": "Luis", "character_id": cid, "skill_id": sid, "level": 4, "ready": true, "is_host": true}
	}
	var dr := (load("res://src/world/dungeon_run.tscn") as PackedScene).instantiate() as DungeonRunController
	tree.root.add_child(dr)
	for _i in 4:
		await tree.process_frame
		await tree.physics_frame
	var pl: PlayerController = dr.players_by_peer[1]
	pl.pickup_weapon(extra_w)
	pl.upgrade_active_weapon()
	pl.apply_buff("eagle_eye")
	pl.apply_buff("elemental_mastery")
	dr.hud._banner_lbl.visible = false

	if is_boss:
		for r_var in dr.layout["rooms"]:
			var r := r_var as DungeonGenerator.RoomNode
			if r.type == "BOSS":
				pl.global_position = r.world_center() + Vector2(-72, 24)
				dr.camera.global_position = r.world_center() + Vector2(-10, 0)
				dr._start_room_combat(r)
				pl.aim_angle = -0.18
				pl._on_fire_pressed()
				break
	else:
		var r0: DungeonGenerator.RoomNode = dr.layout["rooms"][0]
		# Position near a room gate so centered gate + enemies + debug hurtboxes are all clearly visible!
		pl.global_position = r0.world_center() + Vector2(-36, 12)
		dr.camera.global_position = r0.world_center()
		for d_var in dr.room_doors.get(0, []):
			(d_var as WorldProps.DoorBarrier).set_locked(true)
		var en1 := dr._spawn_enemy_entity(e1, r0.world_center() + Vector2(36, -16), 0, r0.inner_rect(), true)
		var en2 := dr._spawn_enemy_entity(e2, r0.world_center() + Vector2(54, 24), 0, r0.inner_rect(), false)
		en1.set_physics_process(false)
		en2.set_physics_process(false)
		var wp := WeaponPickup.new()
		wp.setup("omega_sun_buster", pl.global_position + Vector2(8, 10))
		dr.pickups_container.add_child(wp)
		pl.aim_angle = -0.22
		pl._on_fire_pressed()

	if show_pause:
		dr.hud.toggle_pause()

	await _snap(fname)
	if show_pause and is_instance_valid(dr.hud._pause_overlay):
		dr.hud.toggle_pause()
	CombatDebugOverlay.enabled = false
	tree.paused = false
	dr.queue_free()
	await tree.process_frame
