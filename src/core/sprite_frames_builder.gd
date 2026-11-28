class_name SpriteFramesBuilder
extends RefCounted
## Builds and caches Godot SpriteFrames resources from horizontal pixel-art spritesheets.

static var _cache: Dictionary = {}
static var _tex_cache: Dictionary = {}

static func load_texture(res_path: String) -> Texture2D:
	if _tex_cache.has(res_path):
		return _tex_cache[res_path]
	var tex: Texture2D = null
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null:
			tex = ImageTexture.create_from_image(img)
	if tex == null and ResourceLoader.exists(res_path):
		tex = ResourceLoader.load(res_path) as Texture2D
	if tex != null:
		_tex_cache[res_path] = tex
	return tex

static func get_frame_texture(res_path: String, frame_index: int, cell_w: int, cell_h: int) -> Texture2D:
	var key := "%s#%d_%dx%d" % [res_path, frame_index, cell_w, cell_h]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var sheet := load_texture(res_path)
	if sheet == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = Rect2(frame_index * cell_w, 0, cell_w, cell_h)
	_tex_cache[key] = atlas
	return atlas

static func get_weapon_frame_texture(wd: WeaponData, frame_index: int = 0) -> Texture2D:
	if wd == null:
		return null
	var is_tall := wd.category in [WeaponData.Category.MELEE, WeaponData.Category.MAGIC]
	return get_frame_texture(wd.sprite_path, frame_index, 64, 64 if is_tall else 32)

static func get_weapon_icon_texture(wd: WeaponData) -> Texture2D:
	if wd == null:
		return null
	if wd.icon_path != "" and FileAccess.file_exists(ProjectSettings.globalize_path(wd.icon_path)):
		var tex := load_texture(wd.icon_path)
		if tex != null:
			return tex
	return get_weapon_frame_texture(wd, 0)

static func build_single_anim(res_path: String, anim_name: String, cell_w: int, cell_h: int, fps: float = 12.0, loop: bool = true) -> SpriteFrames:
	var key := "single:%s:%s:%dx%d:%.1f:%s" % [res_path, anim_name, cell_w, cell_h, fps, str(loop)]
	if _cache.has(key):
		return _cache[key]
	var sf := SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	add_sheet_animation(sf, res_path, anim_name, cell_w, cell_h, fps, loop)
	_cache[key] = sf
	return sf

static func add_sheet_animation(sf: SpriteFrames, res_path: String, anim_name: String, cell_w: int, cell_h: int, fps: float, loop: bool) -> void:
	var sheet := load_texture(res_path)
	if sheet == null:
		return
	var count := maxi(1, int(sheet.get_width() / max(1, cell_w)))
	var aname := StringName(anim_name)
	if not sf.has_animation(aname):
		sf.add_animation(aname)
	sf.set_animation_speed(aname, fps)
	sf.set_animation_loop(aname, loop)
	for i in count:
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(i * cell_w, 0, cell_w, cell_h)
		sf.add_frame(aname, atlas)

static func build_character_frames(char_id: String) -> SpriteFrames:
	var key := "char:" + char_id
	if _cache.has(key):
		return _cache[key]
	var sf := SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	var defs := [
		["idle", 6.0, true],
		["walk", 10.0, true],
		["run", 13.0, true],
		["attack", 14.0, false],
		["shoot", 16.0, false],
		["reload", 8.0, true],
		["skill", 12.0, false],
		["hurt", 10.0, false],
		["death", 8.0, false],
		["victory", 8.0, true],
	]
	for d in defs:
		var path := "res://assets/characters/%s/%s_%s.png" % [char_id, char_id, d[0]]
		add_sheet_animation(sf, path, d[0], 32, 32, d[1], d[2])
	_cache[key] = sf
	return sf

static func build_npc_frames(npc_id: String) -> SpriteFrames:
	var key := "npc:" + npc_id
	if _cache.has(key):
		return _cache[key]
	var sf := SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	add_sheet_animation(sf, "res://assets/npcs/%s/%s_idle.png" % [npc_id, npc_id], "idle", 32, 32, 6.0, true)
	add_sheet_animation(sf, "res://assets/npcs/%s/%s_interact.png" % [npc_id, npc_id], "interact", 32, 32, 8.0, false)
	if not sf.has_animation(&"idle"):
		add_sheet_animation(sf, "res://assets/tilesets/common/npc_merchant.png", "idle", 32, 32, 6.0, true)
	_cache[key] = sf
	return sf

static func build_enemy_frames(biome_id: String, enemy_id: String, cell_size: int = 32) -> SpriteFrames:
	var key := "enemy:%s:%s:%d" % [biome_id, enemy_id, cell_size]
	if _cache.has(key):
		return _cache[key]
	var sf := SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	var defs := [
		["idle", 6.0, true],
		["walk", 9.0, true],
		["attack", 12.0, false],
		["hurt", 10.0, false],
		["death", 10.0, false],
		["special", 10.0, false],
	]
	for d in defs:
		var path := "res://assets/enemies/%s/%s/%s_%s.png" % [biome_id, enemy_id, enemy_id, d[0]]
		add_sheet_animation(sf, path, d[0], cell_size, cell_size, d[1], d[2])
	_cache[key] = sf
	return sf

static func build_boss_frames(boss_id: String) -> SpriteFrames:
	var key := "boss:" + boss_id
	if _cache.has(key):
		return _cache[key]
	var sz := 96 if boss_id in ["archon_core", "abyssal_sovereign"] else 64
	var sf := SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	var defs := [
		["idle", 6.0, true],
		["move", 8.0, true],
		["telegraph", 10.0, true],
		["attack", 12.0, false],
		["recover", 6.0, true],
		["phase_shift", 10.0, false],
		["death", 8.0, false],
	]
	for d in defs:
		var path := "res://assets/bosses/%s/%s_%s.png" % [boss_id, boss_id, d[0]]
		add_sheet_animation(sf, path, d[0], sz, sz, d[1], d[2])
	_cache[key] = sf
	return sf
