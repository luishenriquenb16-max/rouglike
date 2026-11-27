extends Node
## Orchestrates run lifecycle, floor progression (1-1 to 3-3 + Endless), difficulty scaling,
## and scene transitions between Main Menu, Lobby, and Dungeon Run.

const SCENE_MAIN_MENU := "res://src/ui/main_menu.tscn"
const SCENE_LOBBY := "res://src/world/lobby_scene.tscn"
const SCENE_DUNGEON := "res://src/world/dungeon_run.tscn"

var run_active: bool = false
var run_seed: int = 0
var world_idx: int = 1
var floor_idx: int = 1
var difficulty: String = "normal"
var shared_coins_coop: bool = true
var player_roster: Dictionary = {}

# Persistent run state across floor transitions
var run_coins: int = 0
var run_crystals_earned: int = 0
var run_kills: int = 0
var run_bosses_killed: int = 0
var run_start_time_ms: int = 0
var saved_player_states: Dictionary = {} # peer_id -> {hp, armor, energy, weapons, ammo, active_slot, buffs}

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
	difficulty = p_diff
	shared_coins_coop = p_shared
	player_roster = roster.duplicate(true)
	saved_player_states.clear()

	var start_bonus := int(SaveManager.profile["lobby_upgrades"].get("starting_coins", 0)) * 15
	run_coins = 20 + start_bonus
	run_crystals_earned = 0
	run_kills = 0
	run_bosses_killed = 0
	run_start_time_ms = Time.get_ticks_msec()

	get_tree().paused = false
	get_tree().change_scene_to_file(SCENE_DUNGEON)

func stage_label() -> String:
	return "%d-%d" % [world_idx, floor_idx]

func is_boss_floor() -> bool:
	return floor_idx == 3

func get_floor_seed() -> int:
	return run_seed + world_idx * 1009 + floor_idx * 97

func get_difficulty_hp_mult() -> float:
	var base := 1.0
	match difficulty:
		"veteran": base = 1.35
		"chaos": base = 1.75
	var n := maxi(1, NetworkManager.player_count())
	return base * (1.0 + 0.55 * float(n - 1))

func get_boss_hp_mult() -> float:
	var base := 1.0
	match difficulty:
		"veteran": base = 1.35
		"chaos": base = 1.75
	var n := maxi(1, NetworkManager.player_count())
	return base * (1.0 + 0.70 * float(n - 1))

func get_difficulty_speed_mult() -> float:
	match difficulty:
		"veteran": return 1.12
		"chaos": return 1.24
	return 1.0

func get_crystal_mult() -> float:
	match difficulty:
		"veteran": return 1.4
		"chaos": return 2.0
	return 1.0

func advance_to_next_floor() -> bool:
	# Returns false when campaign 3-3 is completed (victory!)
	if world_idx == 3 and floor_idx == 3:
		return false
	floor_idx += 1
	if floor_idx > 3:
		floor_idx = 1
		world_idx += 1
	return true

func finish_run(victory: bool) -> void:
	if not run_active:
		return
	run_active = false
	var elapsed_s := int((Time.get_ticks_msec() - run_start_time_ms) / 1000.0)
	var bonus_crystals := int(round((15 * world_idx + 10 * floor_idx + (120 if victory else 0) + run_kills) * get_crystal_mult()))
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
	}
	EventBus.run_ended.emit(victory, summary)

func _on_host_disconnected(_reason: String) -> void:
	if run_active:
		run_active = false
		if run_crystals_earned > 0:
			SaveManager.add_crystals(run_crystals_earned)
	get_tree().paused = false
	get_tree().change_scene_to_file(SCENE_MAIN_MENU)
