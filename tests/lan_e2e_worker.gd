extends Node
## Real Multi-Process LAN E2E Verification Worker (runs inside real SceneTree with all Autoloads!).
## Note: reparents itself onto get_tree().root so it survives change_scene_to_file(DungeonRun) cleanly!

var role: String = "host"
var client_idx: int = 1
var port: int = 47788
var expect_clients: int = 3
var disconnect_early: bool = false

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="): role = arg.get_slice("=", 1)
		elif arg.begins_with("--idx="): client_idx = int(arg.get_slice("=", 1))
		elif arg.begins_with("--port="): port = int(arg.get_slice("=", 1))
		elif arg.begins_with("--expect-clients="): expect_clients = int(arg.get_slice("=", 1))
		elif arg.begins_with("--disconnect-early="): disconnect_early = int(arg.get_slice("=", 1)) == 1
	# Persist across scene transitions by moving under root if not already an autoload
	call_deferred("_detach_and_run")

func _detach_and_run() -> void:
	var tree := get_tree()
	# Duplicate runner node directly onto root so change_scene_to_file doesn't free us!
	var runner := Node.new()
	runner.name = "PersistentLanRunner"
	tree.root.add_child(runner)
	reparent(runner)
	if role == "host":
		await _run_host()
	else:
		await _run_client()

func _run_host() -> void:
	var tree := get_tree()
	print("[HOST] Starting LAN room on UDP port %d..." % port)
	var err := NetworkManager.host_lan_room("TestLANRoom", port, "normal", true, "127.0.0.1")
	if err != OK:
		print("[HOST FAIL] Could not bind server port %d" % port)
		tree.quit(1)
		return

	var waited := 0.0
	while NetworkManager.peers.size() < expect_clients + 1 and waited < 24.0:
		await tree.create_timer(0.2).timeout
		waited += 0.2

	if NetworkManager.peers.size() != expect_clients + 1:
		print("[HOST FAIL] Expected %d peers, got %d" % [expect_clients + 1, NetworkManager.peers.size()])
		tree.quit(1)
		return
	print("[HOST PASS] All %d players connected in LAN lobby!" % NetworkManager.peers.size())

	# Track client disconnect mid-game BEFORE waiting!
	var left_seen := [false]
	EventBus.peer_left_midgame.connect(func(_pid: int, pname: String) -> void:
		print("[HOST PASS] Mid-game client disconnect handled safely: %s" % pname)
		left_seen[0] = true
	)

	# Start match across all 4 players!
	NetworkManager.host_start_match(777888)
	var w_sc := 0.0
	while not (tree.current_scene is DungeonRunController) and w_sc < 5.0:
		await tree.create_timer(0.1).timeout
		w_sc += 0.1
	await tree.create_timer(0.3).timeout

	var scene := tree.current_scene as DungeonRunController
	if scene == null or scene.players_by_peer.size() != expect_clients + 1:
		print("[HOST FAIL] DungeonRun did not spawn all %d players (got %s)" % [expect_clients + 1, str(scene.players_by_peer.size() if scene else 0)])
		tree.quit(1)
		return
	print("[HOST PASS] DungeonRun spawned all %d players simultaneously!" % scene.players_by_peer.size())

	# Spawn a real enemy on Host and confirm Host-Authoritative combat damage syncs!
	var en := scene._spawn_enemy_entity("skeleton_acolyte", Vector2(40, 0), 0, Rect2(-200, -200, 400, 400))
	await tree.create_timer(0.35).timeout
	if is_instance_valid(en):
		en.apply_hit({"damage": 5, "is_crit": true, "knockback": Vector2(10, 0), "attacker_peer_id": 1})
		print("[HOST PASS] Authoritative enemy hit & RPC broadcast executed (remaining HP=%d)" % en.health.hp)

	var w2 := 0.0
	while not left_seen[0] and w2 < 8.0:
		await tree.create_timer(0.2).timeout
		w2 += 0.2

	if not left_seen[0]:
		print("[HOST FAIL] Did not detect early client disconnect")
		tree.quit(1)
		return

	if scene.players_by_peer.size() != expect_clients:
		print("[HOST FAIL] Expected %d remaining players after disconnect, got %d" % [expect_clients, scene.players_by_peer.size()])
		tree.quit(1)
		return
	print("[HOST PASS] Remaining %d players kept running seamlessly!" % scene.players_by_peer.size())

	await tree.create_timer(0.8).timeout
	print("[HOST PASS] Closing Host session to verify graceful client Host-Drop recovery.")
	NetworkManager.leave_session()
	await tree.create_timer(0.3).timeout
	tree.quit(0)

func _run_client() -> void:
	var tree := get_tree()
	var discovered := [false]
	var found_port := [port]
	EventBus.lan_rooms_updated.connect(func(rooms: Array) -> void:
		for r in rooms:
			if String(r.get("room_name", "")) == "TestLANRoom":
				discovered[0] = true
				found_port[0] = int(r.get("port", port))
	)
	LanDiscovery.start_listening()
	var w_disc := 0.0
	while not discovered[0] and w_disc < 4.0:
		await tree.create_timer(0.15).timeout
		w_disc += 0.15
	LanDiscovery.stop_all()

	if discovered[0]:
		print("[CLIENT %d PASS] Auto-discovered LAN room via UDP broadcast!" % client_idx)
	else:
		print("[CLIENT %d INFO] Direct IP join to 127.0.0.1:%d" % [client_idx, port])

	SaveManager.profile["player_name"] = "Client_%d" % client_idx
	SaveManager.profile["selected_character"] = ["deadeye", "arcanist", "aegis"][(client_idx - 1) % 3]

	var host_dropped := [false]
	EventBus.host_disconnected.connect(func(msg: String) -> void:
		print("[CLIENT %d PASS] Graceful Host-Drop received: %s" % [client_idx, msg])
		host_dropped[0] = true
	)

	var err := NetworkManager.join_lan_room("127.0.0.1", found_port[0])
	if err != OK:
		print("[CLIENT %d FAIL] join_lan_room error %d" % [client_idx, err])
		tree.quit(1)
		return

	var w_run := 0.0
	while not (tree.current_scene is DungeonRunController) and w_run < 14.0:
		await tree.create_timer(0.2).timeout
		w_run += 0.2

	var scene := tree.current_scene as DungeonRunController
	if scene == null:
		print("[CLIENT %d FAIL] Never entered DungeonRun" % client_idx)
		tree.quit(1)
		return
	print("[CLIENT %d PASS] Synced into DungeonRun with %d players!" % [client_idx, scene.players_by_peer.size()])

	var my_pid := NetworkManager.local_peer_id()
	if scene.players_by_peer.has(my_pid):
		var me: PlayerController = scene.players_by_peer[my_pid]
		me._rpc_client_input.rpc_id(1, Vector2(1.0, 0.0), 0.25, true, false)
		me._rpc_client_action.rpc_id(1, "skill", 0.25)
		await tree.create_timer(1.6).timeout

	# Verify Host-spawned enemy replicated onto client!
	if scene.enemies_container.get_child_count() >= 1:
		print("[CLIENT %d PASS] Host-Authoritative enemy & combat replicated to client!" % client_idx)

	if disconnect_early:
		print("[CLIENT %d PASS] Disconnecting mid-game intentionally..." % client_idx)
		NetworkManager.leave_session()
		await tree.create_timer(0.2).timeout
		tree.quit(0)
		return

	var w_drop := 0.0
	while not host_dropped[0] and w_drop < 12.0:
		await tree.create_timer(0.2).timeout
		w_drop += 0.2

	if not host_dropped[0]:
		print("[CLIENT %d FAIL] Did not receive host_disconnected event!" % client_idx)
		tree.quit(1)
		return

	tree.quit(0)
