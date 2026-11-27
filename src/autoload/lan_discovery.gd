extends Node
## Automatic LAN room discovery using UDP Broadcast + active probe fallback.
## Works seamlessly across multiple Windows PCs on LAN AND multiple local instances.

const BROADCAST_PORT := 47777
const PROBE_PORT := 47779
const PROTOCOL_MAGIC := "AETHER_CRYPT_LAN_V1"
const ROOM_TTL_SEC := 4.0

var _broadcaster: PacketPeerUDP = null
var _probe_responder: PacketPeerUDP = null
var _listener: PacketPeerUDP = null

var is_broadcasting: bool = false
var is_listening: bool = false
var _broadcast_timer: float = 0.0
var _probe_timer: float = 0.0
var _host_payload: Dictionary = {}
var discovered_rooms: Dictionary = {} # key = "ip:port" -> room dict

func _ready() -> void:
	set_process(false)

func start_broadcasting(room_info: Dictionary) -> void:
	stop_all()
	_host_payload = room_info.duplicate(true)
	_host_payload["magic"] = PROTOCOL_MAGIC
	_host_payload["type"] = "beacon"

	_broadcaster = PacketPeerUDP.new()
	_broadcaster.set_broadcast_enabled(true)

	# Responder socket so clients unable to bind 47777 (e.g., 2nd instance on same PC) can probe directly
	_probe_responder = PacketPeerUDP.new()
	var err := _probe_responder.bind(PROBE_PORT)
	if err != OK:
		_probe_responder = null

	is_broadcasting = true
	_broadcast_timer = 0.0
	set_process(true)
	_send_beacon()

func update_broadcast_info(room_info: Dictionary) -> void:
	if not is_broadcasting:
		return
	_host_payload = room_info.duplicate(true)
	_host_payload["magic"] = PROTOCOL_MAGIC
	_host_payload["type"] = "beacon"

func start_listening() -> void:
	stop_all()
	discovered_rooms.clear()
	_listener = PacketPeerUDP.new()
	_listener.set_broadcast_enabled(true)
	var err := _listener.bind(BROADCAST_PORT)
	if err != OK:
		# Fallback to ephemeral port + active probe (supports multi-instance on same PC)
		_listener.bind(0)
	is_listening = true
	_probe_timer = 0.0
	set_process(true)
	_send_probe()

func stop_all() -> void:
	is_broadcasting = false
	is_listening = false
	if _broadcaster != null:
		_broadcaster.close()
		_broadcaster = null
	if _probe_responder != null:
		_probe_responder.close()
		_probe_responder = null
	if _listener != null:
		_listener.close()
		_listener = null
	set_process(false)

func _process(delta: float) -> void:
	if is_broadcasting:
		_broadcast_timer += delta
		if _broadcast_timer >= 1.0:
			_broadcast_timer = 0.0
			_send_beacon()
		if _probe_responder != null:
			while _probe_responder.get_available_packet_count() > 0:
				var raw := _probe_responder.get_packet().get_string_from_utf8()
				var ip := _probe_responder.get_packet_ip()
				var port := _probe_responder.get_packet_port()
				var parsed: Variant = JSON.parse_string(raw)
				if typeof(parsed) == TYPE_DICTIONARY and parsed.get("magic") == PROTOCOL_MAGIC and parsed.get("type") == "probe":
					_probe_responder.set_dest_address(ip, port)
					_probe_responder.put_packet(JSON.stringify(_host_payload).to_utf8_buffer())

	if is_listening and _listener != null:
		_probe_timer += delta
		if _probe_timer >= 1.2:
			_probe_timer = 0.0
			_send_probe()

		var changed := false
		var now := Time.get_ticks_msec() / 1000.0
		while _listener.get_available_packet_count() > 0:
			var raw := _listener.get_packet().get_string_from_utf8()
			var sender_ip := _listener.get_packet_ip()
			var parsed: Variant = JSON.parse_string(raw)
			if typeof(parsed) == TYPE_DICTIONARY and parsed.get("magic") == PROTOCOL_MAGIC and parsed.get("type") == "beacon":
				var gport := int(parsed.get("game_port", 47778))
				var key := "%s:%d" % [sender_ip, gport]
				var entry := {
					"ip": sender_ip,
					"port": gport,
					"room_name": String(parsed.get("room_name", "Sala LAN")),
					"host_name": String(parsed.get("host_name", "Anfitrião")),
					"players": int(parsed.get("players", 1)),
					"max_players": int(parsed.get("max_players", 4)),
					"difficulty": String(parsed.get("difficulty", "normal")),
					"in_game": bool(parsed.get("in_game", false)),
					"last_seen": now,
				}
				discovered_rooms[key] = entry
				changed = true

		# Expire stale rooms
		var to_remove: Array[String] = []
		for key in discovered_rooms.keys():
			if now - float(discovered_rooms[key]["last_seen"]) > ROOM_TTL_SEC:
				to_remove.append(key)
		for key in to_remove:
			discovered_rooms.erase(key)
			changed = true

		if changed:
			EventBus.lan_rooms_updated.emit(get_rooms_array())

func _send_beacon() -> void:
	if _broadcaster == null:
		return
	var bytes := JSON.stringify(_host_payload).to_utf8_buffer()
	_broadcaster.set_dest_address("255.255.255.255", BROADCAST_PORT)
	_broadcaster.put_packet(bytes)
	_broadcaster.set_dest_address("127.0.0.1", BROADCAST_PORT)
	_broadcaster.put_packet(bytes)

func _send_probe() -> void:
	if _listener == null:
		return
	var req := JSON.stringify({"magic": PROTOCOL_MAGIC, "type": "probe"}).to_utf8_buffer()
	_listener.set_dest_address("255.255.255.255", PROBE_PORT)
	_listener.put_packet(req)
	_listener.set_dest_address("127.0.0.1", PROBE_PORT)
	_listener.put_packet(req)

func get_rooms_array() -> Array:
	var arr: Array = []
	for r in discovered_rooms.values():
		arr.append(r)
	arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["room_name"]) < String(b["room_name"]))
	return arr
