extends Node
## Handles atomic local persistence of player meta-progression, unlocks, stats, and settings.

const SAVE_PATH := "user://save_profile.json"
const SAVE_TMP_PATH := "user://save_profile.json.tmp"

var profile: Dictionary = {}

func _ready() -> void:
	load_profile()

func _default_profile() -> Dictionary:
	return {
		"version": 1,
		"player_name": "Explorador",
		"crystals": 160,
		"unlocked_characters": ["vanguard", "deadeye"],
		"unlocked_skills": [
			"seismic_rush", "piercing_barrage", "frost_nova",
			"shadow_veil", "auto_turret", "sanctuary_dome"
		],
		"character_levels": {
			"vanguard": 1,
			"deadeye": 1,
			"arcanist": 1,
			"phantom": 1,
			"artificer": 1,
			"aegis": 1,
		},
		"lobby_upgrades": {
			"starting_coins": 0,   # +15 coins per level (max 5)
			"energy_well": 0,      # +10 max energy per level (max 5)
			"pet_training": 0,     # +2 pet damage per level (max 5)
			"unlock_all_sandbox": false,
		},
		"selected_character": "vanguard",
		"selected_skills": {
			"vanguard": "seismic_rush",
			"deadeye": "piercing_barrage",
			"arcanist": "frost_nova",
			"phantom": "shadow_veil",
			"artificer": "auto_turret",
			"aegis": "sanctuary_dome",
		},
		"difficulty": "normal",
		"shared_coins_coop": true,
		"stats": {
			"runs_played": 0,
			"runs_won": 0,
			"enemies_killed": 0,
			"bosses_killed": 0,
			"best_stage": "1-1",
			"weapons_discovered": ["aether_pistol", "iron_saber"],
		},
		"audio": {
			"master": 0.9,
			"music": 0.65,
			"sfx": 0.85,
			"ui": 0.8,
		},
		"video": {
			"fullscreen": false,
			"screen_shake": true,
		},
		"keybinds": {},
	}

func load_profile(custom_path: String = SAVE_PATH) -> void:
	profile = _default_profile()
	if not FileAccess.file_exists(custom_path):
		save_profile(custom_path)
		return
	var file := FileAccess.open(custom_path, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		_deep_merge(profile, parsed)

func save_profile(custom_path: String = SAVE_PATH) -> bool:
	var tmp := custom_path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(profile, "\t"))
	file.close()
	var dir := DirAccess.open(custom_path.get_base_dir())
	if dir != null:
		if FileAccess.file_exists(custom_path):
			dir.remove(custom_path.get_file())
		dir.rename(tmp.get_file(), custom_path.get_file())
	else:
		var direct := FileAccess.open(custom_path, FileAccess.WRITE)
		if direct == null:
			return false
		direct.store_string(JSON.stringify(profile, "\t"))
		direct.close()
	return true

func _deep_merge(target: Dictionary, source: Dictionary) -> void:
	for key in source.keys():
		if target.has(key) and typeof(target[key]) == TYPE_DICTIONARY and typeof(source[key]) == TYPE_DICTIONARY:
			_deep_merge(target[key], source[key])
		else:
			target[key] = source[key]

func add_crystals(amount: int) -> void:
	profile["crystals"] = max(0, int(profile.get("crystals", 0)) + amount)
	EventBus.crystals_changed.emit(int(profile["crystals"]))
	save_profile()

func spend_crystals(amount: int) -> bool:
	var cur := int(profile.get("crystals", 0))
	if cur < amount:
		return false
	profile["crystals"] = cur - amount
	EventBus.crystals_changed.emit(int(profile["crystals"]))
	save_profile()
	return true

func is_character_unlocked(char_id: String) -> bool:
	if bool(profile["lobby_upgrades"].get("unlock_all_sandbox", false)):
		return true
	var arr: Array = profile.get("unlocked_characters", [])
	return char_id in arr

func unlock_character(char_id: String, cost: int) -> bool:
	if is_character_unlocked(char_id):
		return true
	if not spend_crystals(cost):
		return false
	var arr: Array = profile.get("unlocked_characters", [])
	if not (char_id in arr):
		arr.append(char_id)
	save_profile()
	return true

func is_skill_unlocked(skill_id: String) -> bool:
	if bool(profile["lobby_upgrades"].get("unlock_all_sandbox", false)):
		return true
	var arr: Array = profile.get("unlocked_skills", [])
	return skill_id in arr

func unlock_skill(skill_id: String, cost: int) -> bool:
	if is_skill_unlocked(skill_id):
		return true
	if not spend_crystals(cost):
		return false
	var arr: Array = profile.get("unlocked_skills", [])
	if not (skill_id in arr):
		arr.append(skill_id)
	save_profile()
	return true

func get_character_level(char_id: String) -> int:
	var lvls: Dictionary = profile.get("character_levels", {})
	return clampi(int(lvls.get(char_id, 1)), 1, 5)

func upgrade_character(char_id: String) -> bool:
	var lvl := get_character_level(char_id)
	if lvl >= 5:
		return false
	var cost := 60 * lvl
	if not spend_crystals(cost):
		return false
	profile["character_levels"][char_id] = lvl + 1
	save_profile()
	return true

func upgrade_lobby_perk(perk_id: String) -> bool:
	var cur := int(profile["lobby_upgrades"].get(perk_id, 0))
	if cur >= 5:
		return false
	var cost := 50 * (cur + 1)
	if not spend_crystals(cost):
		return false
	profile["lobby_upgrades"][perk_id] = cur + 1
	save_profile()
	return true

func record_weapon_discovered(weapon_id: String) -> void:
	var arr: Array = profile["stats"].get("weapons_discovered", [])
	if not (weapon_id in arr):
		arr.append(weapon_id)
		save_profile()

func record_run_stats(victory: bool, stage_str: String, kills: int, bosses: int) -> void:
	var st: Dictionary = profile["stats"]
	st["runs_played"] = int(st.get("runs_played", 0)) + 1
	if victory:
		st["runs_won"] = int(st.get("runs_won", 0)) + 1
	st["enemies_killed"] = int(st.get("enemies_killed", 0)) + kills
	st["bosses_killed"] = int(st.get("bosses_killed", 0)) + bosses
	if stage_str > String(st.get("best_stage", "1-1")):
		st["best_stage"] = stage_str
	save_profile()
