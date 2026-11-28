class_name BiomeData
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var subtitle: String = ""
@export var world_index: int = 1
@export var music_track: String = "crypt"
@export var tileset_dir: String = ""
@export var ambient_color: Color = Color(0.82, 0.80, 0.92)
@export var floor_tint: Color = Color(0.20, 0.17, 0.27)
@export var wall_tint: Color = Color(0.32, 0.27, 0.42)
@export var accent_glow: Color = Color(0.55, 0.35, 0.95)
@export var enemy_ids: PackedStringArray = PackedStringArray()
@export var boss_id: String = ""
@export var hazard_type: String = "spikes"
