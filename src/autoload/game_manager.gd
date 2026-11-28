extends Node
## Orchestrates run lifecycle, 5-World 15-Stage campaign progression (1-1 to 5-3 + Post-Boss Endless Loop),
## tactical difficulty scaling (Normal, Veterano, Caos, Extremo), balanced economy, and LAN transitions.

const SCENE_MAIN_MENU := "res://src/ui/main_menu.tscn"
const SCENE_LOBBY := "res://src/world/lobby_scene.tscn"
const SCENE_DUNGEON := "res://src/world/dungeon_run.tscn"
const MAX_CAMPAIGN_WORLDS := 5
const FLOORS_PER_WORLD := 3

var run_active: bool = false
var run_seed: int = 0
var world_idx: int = 1
var floor_idx: int = 1
var loop_cycle: int = 0 # 0 = standard 15-stage campaign; >=1 = Post-Final-Boss Endless Rift Cycle!
var difficulty: String = "normal"
var shared_coins_coop: bool = true
var player_roster: Dictionary = {}

# Persistent run state across floor transitions
var run_coins: int = 0
var run_crystals_earned: int = 0
var run_kills: int = 0
var run_bosses_killed: int = 0
var run_start_time_ms: int = 0
var saved_player_states: Dictionary = {}

func _ready() -> void:
	EventBus.host_disconnected.connect(_on_host_disconnected)
	var fs := bool(SaveManager.profile.get("video", {}).get("fullscreen", false))
	if fs and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func go_to_main_menu() -> void:
	run_active = false
	NetworkManager.in_game = false
	get_tree().paused = false
	AudioManager.play_music("lobby")
	get_tree().change_scene_to_file(SCENE_MAIN_MENU)

func go_to_lobby() -> void:
	run_active = false
	NetworkManager.in_game = false
	get_tree().paused = false
	AudioManager.play_music("lobby")
	get_tree().change_scene_to_file(SCENE_LOBBY)

func start_solo_run() -> void:
	NetworkManager.leave_session()
	NetworkManager.difficulty = String(SaveManager.profile.get("difficulty", "normal"))
	NetworkManager.shared_coins = bool(SaveManager.profile.get("shared_coins_coop", true))
	var seed_val := int(Time.get_unix_time_from_system()) ^ randi()
	NetworkManager.host_start_match(seed_val)

func begin_run_synced(seed_val: int, p_diff: String, p_shared: bool, roster: Dictionary) -> void:
	run_active = true
	run_seed = seed_val
	world_idx = 1
	floor_idx = 1
	loop_cycle = 0
	difficulty = p_diff
	shared_coins_coop = p_shared
	player_roster = roster.duplicate(true)
	saved_player_states.clear()

	# Balanced starting coin reserve (makes early Shop & Statue strategic!)
	var start_bonus := int(SaveManager.profile["lobby_upgrades"].get("starting_coins", 0)) * 10
	run_coins = 12 + start_bonus
	run_crystals_earned = 0
	run_kills = 0
	run_bosses_killed = 0
	run_start_time_ms = Time.get_ticks_msec()

	get_tree().paused = false
	get_tree().change_scene_to_file(SCENE_DUNGEON)

func stage_label() -> String:
	if loop_cycle > 0:
		return "C%d·%d-%d" % [loop_cycle, world_idx, floor_idx]
	return "%d-%d" % [world_idx, floor_idx]

func is_boss_floor() -> bool:
	return floor_idx == FLOORS_PER_WORLD

func is_final_campaign_stage() -> bool:
	return loop_cycle == 0 and world_idx == MAX_CAMPAIGN_WORLDS and floor_idx == FLOORS_PER_WORLD

func get_floor_seed() -> int:
	return run_seed + loop_cycle * 13337 + world_idx * 1009 + floor_idx * 97

func get_difficulty_hp_mult() -> float:
	var base := 1.0
	match difficulty:
		"veteran": base = 1.32
		"chaos": base = 1.68
		"nightmare": base = 2.05
	var world_prog := 1.0 + 0.08 * float(maxi(0, world_idx - 1)) + 0.45 * float(loop_cycle)
	var n := maxi(1, NetworkManager.player_count())
	return base * world_prog * (1.0 + 0.55 * float(n - 1))

func get_boss_hp_mult() -> float:
	var base := 1.0
	match difficulty:
		"veteran": base = 1.35
		"chaos": base = 1.72
		"nightmare": base = 2.15
	var loop_scale := 1.0 + 0.55 * float(loop_cycle)
	var n := maxi(1, NetworkManager.player_count())
	return base * loop_scale * (1.0 + 0.70 * float(n - 1))

func get_difficulty_speed_mult() -> float:
	var base := 1.04 + 0.03 * float(maxi(0, world_idx - 1)) + 0.08 * float(loop_cycle)
	match difficulty:
		"veteran": base *= 1.12
		"chaos": base *= 1.22
		"nightmare": base *= 1.32
	return base

func get_elite_chance() -> float:
	var ch := 0.06 + 0.055 * float(world_idx - 1) + 0.02 * float(floor_idx - 1) + 0.14 * float(loop_cycle)
	match difficulty:
		"veteran": ch += 0.06
		"chaos": ch += 0.12
		"nightmare": ch += 0.20
	return clampf(ch, 0.0, 0.60)

func get_shop_price_mult() -> float:
	return 1.0 + 0.16 * float(maxi(0, world_idx - 1)) + 0.35 * float(loop_cycle)

func get_crystal_mult() -> float:
	match difficulty:
		"veteran": return 1.4
		"chaos": return 1.9
		"nightmare": return 2.5
	return 1.0

func advance_to_next_floor() -> bool:
	# Returns false when the 5-World Campaign (5-3) is beaten on loop_cycle 0!
	if loop_cycle == 0 and world_idx == MAX_CAMPAIGN_WORLDS and floor_idx == FLOORS_PER_WORLD:
		return false
	floor_idx += 1
	if floor_idx > FLOORS_PER_WORLD:
		floor_idx = 1
		world_idx += 1
		if world_idx > MAX_CAMPAIGN_WORLDS:
			world_idx = 1
			loop_cycle += 1
	return true

func continue_into_endless_loop() -> void:
	run_active = true
	loop_cycle += 1
	world_idx = 1
	floor_idx = 1
	get_tree().paused = false

func finish_run(victory: bool) -> void:
	if not run_active:
		return
	run_active = false
	var elapsed_s := int((Time.get_ticks_msec() - run_start_time_ms) / 1000.0)
	var bonus_crystals := int(round((14 * world_idx + 8 * floor_idx + (150 if victory else 0) + run_kills) * get_crystal_mult()))
	run_crystals_earned += bonus_crystals
	SaveManager.add_crystals(run_crystals_earned)
	SaveManager.record_run_stats(victory, stage_label(), run_kills, run_bosses_killed)
	var summary := {
		"victory": victory,
		"stage": stage_label(),
		"kills": run_kills,
		"bosses": run_bosses_killed,
		"coins": run_coins,
		"crystals": run_crystals_earned,
		"duration_s": elapsed_s,
		"difficulty": difficulty,
		"loop_cycle": loop_cycle,
	}
	EventBus.run_ended.emit(victory, summary)

func _on_host_disconnected(_reason: String) -> void:
	if run_active:
		run_active = false
		if run_crystals_earned > 0:
			SaveManager.add_crystals(run_crystals_earned)
	get_tree().paused = false
	get_tree().change_scene_to_file(SCENE_MAIN_MENU)
