extends Node
## Manages pooled SFX playback, looping BGM tracks, and individual bus volume controls.

const SFX_POOL_SIZE := 16

var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
var _music_player: AudioStreamPlayer
var _current_track: String = ""
var _stream_cache: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = &"Music"
	_music_player.finished.connect(_on_music_finished)
	add_child(_music_player)

	for i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_sfx_players.append(p)

	apply_saved_volumes()

func apply_saved_volumes() -> void:
	var audio_cfg: Dictionary = SaveManager.profile.get("audio", {})
	set_bus_volume("Master", float(audio_cfg.get("master", 0.9)))
	set_bus_volume("Music", float(audio_cfg.get("music", 0.65)))
	set_bus_volume("SFX", float(audio_cfg.get("sfx", 0.85)))
	set_bus_volume("UI", float(audio_cfg.get("ui", 0.8)))

func set_bus_volume(bus_name: String, linear_value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var clamped := clampf(linear_value, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, clamped <= 0.001)
	if clamped > 0.001:
		AudioServer.set_bus_volume_db(idx, linear_to_db(clamped))
	var key := bus_name.to_lower()
	if SaveManager.profile.has("audio"):
		SaveManager.profile["audio"][key] = clamped

func _load_stream(res_path: String) -> AudioStream:
	if _stream_cache.has(res_path):
		return _stream_cache[res_path]
	if ResourceLoader.exists(res_path):
		var st := ResourceLoader.load(res_path) as AudioStream
		if st != null:
			_stream_cache[res_path] = st
			return st
	return null

func play_sfx(sfx_name: String, pitch_jitter: float = 0.06, volume_db: float = 0.0, bus: StringName = &"SFX") -> void:
	if DisplayServer.get_name() == "headless":
		return
	var path := "res://assets/audio/sfx/%s.wav" % sfx_name
	var stream := _load_stream(path)
	if stream == null:
		return
	var p := _sfx_players[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % SFX_POOL_SIZE
	p.bus = bus
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	p.play()

func play_ui(sfx_name: String = "ui_click") -> void:
	play_sfx(sfx_name, 0.03, -2.0, &"UI")

func play_music(track_name: String) -> void:
	if track_name == _current_track and _music_player.playing:
		return
	_current_track = track_name
	if DisplayServer.get_name() == "headless":
		return
	var path := "res://assets/audio/music/%s.wav" % track_name
	var stream := _load_stream(path)
	if stream == null:
		return
	_music_player.stream = stream
	_music_player.play()

func stop_music() -> void:
	_current_track = ""
	_music_player.stop()

func _on_music_finished() -> void:
	if _current_track != "" and _music_player.stream != null:
		_music_player.play()
