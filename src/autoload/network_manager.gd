extends Node
## Host-Authoritative LAN Multiplayer manager built on Godot 4 ENetMultiplayerPeer.
## Supports 1 player (Solo offline) or 2-4 players on LAN (no external servers).

const DEFAULT_PORT := 47778
const MAX_PLAYERS := 4

enum SessionMode {
	SOLO,
	HOST,
	CLIENT,
}

var mode: SessionMode = SessionMode.SOLO
var room_name: String = "Cripta LAN"
var active_port: int = DEFAULT_PORT
var difficulty: String = "normal"
var shared_coins: bool = true
var in_game: bool = false

# peer_id -> {peer_id, name, character_id, skill_id, level, ready, ping_ms, is_host}
var peers: Dictionary = {}
var _ping_timer: float = 0.0
var _ping_sent_ms: Dictionary = {}

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	_setup_solo_roster()

func _process(delta: float) -> void:
	if mode == SessionMode.SOLO:
		return
	_ping_timer += delta
	if _ping_timer >= 1.5:
		_ping_timer = 0.0
		if is_host():
			for pid in peers.keys():
				if pid != 1:
					_ping_sent_ms[pid] = Time.get_ticks_msec()
					_rpc_ping.rpc_id(pid, _ping_sent_ms[pid])

func is_multiplayer_active() -> bool:
	return mode != SessionMode.SOLO

func is_host() -> bool:
	return mode == SessionMode.SOLO or multiplayer.is_server()

func local_peer_id() -> int:
	if mode == SessionMode.SOLO:
		return 1
	return multiplayer.get_unique_id()

func player_count() -> int:
	return maxi(1, peers.size())

func get_local_lan_ips() -> Array[String]:
	var ips: Array[String] = []
	for addr in IP.get_local_addresses():
		if addr.contains(":") or addr.begins_with("127.") or addr.begins_with("169.254."):
			continue
		ips.append(addr)
	if ips.is_empty():
		ips.append("127.0.0.1")
	return ips

func _make_local_info(pid: int, host_flag: bool) -> Dictionary:
	var char_id := String(SaveManager.profile.get("selected_character", "vanguard"))
	var sel_skills: Dictionary = SaveManager.profile.get("selected_skills", {})
	var ch := ContentDB.get_character(char_id)
	var default_skill := ch.skill_ids[0] if (ch != null and ch.skill_ids.size() > 0) else "seismic_rush"
	return {
		"peer_id": pid,
		"name": String(SaveManager.profile.get("player_name", "Explorador")),
		"character_id": char_id,
		"skill_id": String(sel_skills.get(char_id, default_skill)),
		"level": SaveManager.get_character_level(char_id),
		"ready": host_flag,
		"ping_ms": 0,
		"is_host": host_flag,
	}

func _setup_solo_roster() -> void:
	mode = SessionMode.SOLO
	in_game = false
	peers.clear()
	peers[1] = _make_local_info(1, true)
	EventBus.lobby_roster_updated.emit(peers.duplicate(true))

func host_lan_room(p_room_name: String, port: int = DEFAULT_PORT, p_difficulty: String = "normal", p_shared_coins: bool = true, bind_ip: String = "*") -> Error:
	leave_session()
	var enet := ENetMultiplayerPeer.new()
	if bind_ip != "" and bind_ip != "*":
		enet.set_bind_ip(bind_ip)
	var err := enet.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		EventBus.network_status_message.emit("Não foi possível criar sala na porta %d (erro %d)." % [port, err], true)
		_setup_solo_roster()
		return err

	multiplayer.multiplayer_peer = enet
	mode = SessionMode.HOST
	room_name = p_room_name if p_room_name.strip_edges() != "" else "Cripta LAN"
	active_port = port
	difficulty = p_difficulty
	shared_coins = p_shared_coins
	in_game = false

	peers.clear()
	peers[1] = _make_local_info(1, true)
	_refresh_lan_broadcast()
	EventBus.lobby_roster_updated.emit(peers.duplicate(true))
	EventBus.network_status_message.emit("Sala criada! IP LAN: %s:%d" % [get_local_lan_ips()[0], port], false)
	return OK

func join_lan_room(ip: String, port: int = DEFAULT_PORT) -> Error:
	leave_session()
	var clean_ip := ip.strip_edges()
	if clean_ip == "":
		EventBus.network_status_message.emit("Informe um endereço IP válido.", true)
		return ERR_INVALID_PARAMETER
	var enet := ENetMultiplayerPeer.new()
	var err := enet.create_client(clean_ip, port)
	if err != OK:
		EventBus.network_status_message.emit("Falha ao conectar em %s:%d (erro %d)." % [clean_ip, port, err], true)
		_setup_solo_roster()
		return err

	multiplayer.multiplayer_peer = enet
	mode = SessionMode.CLIENT
	active_port = port
	in_game = false
	peers.clear()
	EventBus.network_status_message.emit("Conectando a %s:%d..." % [clean_ip, port], false)
	return OK

func leave_session() -> void:
	LanDiscovery.stop_all()
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	_setup_solo_roster()

func update_local_loadout(player_name: String, char_id: String, skill_id: String, ready_flag: bool) -> void:
	var pid := local_peer_id()
	var info := {
		"peer_id": pid,
		"name": player_name.strip_edges().substr(0, 18),
		"character_id": char_id,
		"skill_id": skill_id,
		"level": SaveManager.get_character_level(char_id),
		"ready": ready_flag,
		"ping_ms": int(peers.get(pid, {}).get("ping_ms", 0)),
		"is_host": is_host(),
	}
	if mode == SessionMode.SOLO:
		peers[1] = info
		EventBus.lobby_roster_updated.emit(peers.duplicate(true))
	elif is_host():
		peers[1] = info
		_broadcast_roster()
	else:
		_rpc_submit_player_info.rpc_id(1, info)

func set_host_settings(p_difficulty: String, p_shared_coins: bool) -> void:
	difficulty = p_difficulty
	shared_coins = p_shared_coins
	if mode == SessionMode.HOST:
		_refresh_lan_broadcast()
		_broadcast_roster()

func _refresh_lan_broadcast() -> void:
	if mode != SessionMode.HOST:
		return
	var host_name := String(peers.get(1, {}).get("name", "Anfitrião"))
	var info := {
		"room_name": room_name,
		"host_name": host_name,
		"players": peers.size(),
		"max_players": MAX_PLAYERS,
		"difficulty": difficulty,
		"in_game": in_game,
		"game_port": active_port,
	}
	if LanDiscovery.is_broadcasting:
		LanDiscovery.update_broadcast_info(info)
	else:
		LanDiscovery.start_broadcasting(info)

func _broadcast_roster() -> void:
	if not is_host() or mode == SessionMode.SOLO:
		return
	_refresh_lan_broadcast()
	_rpc_sync_roster.rpc(peers, difficulty, shared_coins, room_name)

# --- Connection callbacks ---
func _on_peer_connected(id: int) -> void:
	if not is_host():
		return
	if in_game or peers.size() >= MAX_PLAYERS:
		_rpc_kick_reason.rpc_id(id, "Sala cheia ou partida já iniciada.")
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	EventBus.network_status_message.emit("Jogador #%d conectou na sala." % id, false)

func _on_peer_disconnected(id: int) -> void:
	if not is_host():
		return
	var left_name := String(peers.get(id, {}).get("name", "Jogador #%d" % id))
	peers.erase(id)
	_broadcast_roster()
	if in_game:
		_rpc_notify_peer_left.rpc(id, left_name)
	else:
		EventBus.network_status_message.emit("%s saiu da sala." % left_name, false)

func _on_connected_to_server() -> void:
	var pid := multiplayer.get_unique_id()
	var info := _make_local_info(pid, false)
	_rpc_submit_player_info.rpc_id(1, info)
	EventBus.network_status_message.emit("Conectado à sala LAN!", false)

func _on_connection_failed() -> void:
	leave_session()
	EventBus.network_status_message.emit("Não foi possível conectar ao anfitrião. Verifique o IP e o firewall.", true)

func _on_server_disconnected() -> void:
	var was_in_game := in_game
	leave_session()
	var msg := "Conexão encerrada: o anfitrião saiu da partida." if was_in_game else "O anfitrião fechou a sala."
	EventBus.network_status_message.emit(msg, true)
	EventBus.host_disconnected.emit(msg)

# --- RPCs ---
@rpc("any_peer", "reliable")
func _rpc_submit_player_info(info: Dictionary) -> void:
	if not is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 0:
		sender = 1
	info["peer_id"] = sender
	info["is_host"] = (sender == 1)
	if not peers.has(sender):
		info["ping_ms"] = 0
	else:
		info["ping_ms"] = int(peers[sender].get("ping_ms", 0))
	peers[sender] = info
	_broadcast_roster()

@rpc("authority", "call_local", "reliable")
func _rpc_sync_roster(roster: Dictionary, p_diff: String, p_shared: bool, p_room: String) -> void:
	peers = roster.duplicate(true)
	difficulty = p_diff
	shared_coins = p_shared
	room_name = p_room
	EventBus.lobby_roster_updated.emit(peers.duplicate(true))

@rpc("authority", "reliable")
func _rpc_kick_reason(reason: String) -> void:
	EventBus.network_status_message.emit(reason, true)

@rpc("authority", "call_local", "reliable")
func _rpc_notify_peer_left(peer_id: int, player_name: String) -> void:
	EventBus.peer_left_midgame.emit(peer_id, player_name)
	EventBus.network_status_message.emit("%s desconectou da partida." % player_name, true)

@rpc("authority", "unreliable")
func _rpc_ping(stamp_ms: int) -> void:
	_rpc_pong.rpc_id(1, stamp_ms)

@rpc("any_peer", "unreliable")
func _rpc_pong(stamp_ms: int) -> void:
	if not is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	if peers.has(sender):
		var rtt := maxi(1, Time.get_ticks_msec() - stamp_ms)
		peers[sender]["ping_ms"] = rtt
		_rpc_sync_roster.rpc(peers, difficulty, shared_coins, room_name)

# Host starts match across all peers
func host_start_match(seed_val: int) -> void:
	if not is_host():
		return
	in_game = true
	_refresh_lan_broadcast()
	if mode == SessionMode.SOLO:
		GameManager.begin_run_synced(seed_val, difficulty, shared_coins, peers.duplicate(true))
	else:
		_rpc_start_match.rpc(seed_val, difficulty, shared_coins, peers)

@rpc("authority", "call_local", "reliable")
func _rpc_start_match(seed_val: int, p_diff: String, p_shared: bool, roster: Dictionary) -> void:
	in_game = true
	peers = roster.duplicate(true)
	difficulty = p_diff
	shared_coins = p_shared
	GameManager.begin_run_synced(seed_val, p_diff, p_shared, peers)
