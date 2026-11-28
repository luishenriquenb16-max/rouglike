class_name DungeonGenerator
extends RefCounted
## Seed-deterministic procedural dungeon generator for the 5-World (15-Stage + Loop) campaign.
## Guarantees:
## - Exact TileMapLayer world alignment ((tile + 0.5) * 16.0) for room centers, inner bounds & N/S/E/W gates
## - 0 unreachable rooms, 0 overlaps, and rich room variety (START, COMBAT, TREASURE, SHOP, REST/NPC,
##   CHALLENGE, TRAP, SECRET, EVENT, PORTAL, BOSS).

const TILE_SIZE := 16
const CELL_PITCH_TILES := 28

class RoomNode:
	var id: int = 0
	var grid_pos: Vector2i = Vector2i.ZERO
	var type: String = "COMBAT"
	var tiles_w: int = 17 # Always odd so center tile sits at exact middle of 3-tile corridor!
	var tiles_h: int = 13 # Always odd so center tile sits at exact middle of 3-tile corridor!
	var neighbors: Array[int] = []
	var door_dirs: Array[Vector2i] = []
	var cleared: bool = false
	var visited: bool = false
	var secret_revealed: bool = false
	var waves_total: int = 1
	var obstacle_pattern: int = 0

	func center_tile() -> Vector2i:
		return Vector2i(grid_pos.x * CELL_PITCH_TILES, grid_pos.y * CELL_PITCH_TILES)

	func world_center() -> Vector2:
		var ct := center_tile()
		return Vector2((float(ct.x) + 0.5) * TILE_SIZE, (float(ct.y) + 0.5) * TILE_SIZE)

	func inner_rect() -> Rect2:
		var c := world_center()
		var sz := Vector2(float(tiles_w) * TILE_SIZE, float(tiles_h) * TILE_SIZE)
		return Rect2(c - sz * 0.5, sz)

	func gate_tile(ddir: Vector2i) -> Vector2i:
		var ct := center_tile()
		var hw := int(tiles_w / 2)
		var hh := int(tiles_h / 2)
		return ct + Vector2i(ddir.x * (hw + 1), ddir.y * (hh + 1))

	func gate_world_pos(ddir: Vector2i) -> Vector2:
		var gt := gate_tile(ddir)
		return Vector2((float(gt.x) + 0.5) * TILE_SIZE, (float(gt.y) + 0.5) * TILE_SIZE)

static func generate(seed_val: int, world_idx: int, floor_idx: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var is_boss := (floor_idx == 3)
	var combat_count := clampi(3 + int((world_idx + 1) / 2) - (1 if is_boss else 0), 3, 6)

	var grid_map: Dictionary = {}
	var rooms: Array[RoomNode] = []

	# 1. Start room at (0, 0)
	var start_room := _make_room(0, Vector2i.ZERO, "START", 15, 11)
	start_room.cleared = true
	start_room.visited = true
	grid_map[Vector2i.ZERO] = start_room
	rooms.append(start_room)

	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

	# 2. Build main spine: START -> COMBAT chain -> PORTAL / BOSS
	var cur := Vector2i.ZERO
	for _i in combat_count:
		var placed := false
		var shuffled := dirs.duplicate()
		_shuffle(shuffled, rng)
		for d in shuffled:
			var nxt: Vector2i = cur + d
			if not grid_map.has(nxt):
				var w_choices: Array[int] = [15, 17, 19, 21]
				var h_choices: Array[int] = [11, 13, 15]
				var w: int = w_choices[rng.randi_range(0, 3)]
				var h: int = h_choices[rng.randi_range(0, 2)]
				var r := _make_room(rooms.size(), nxt, "COMBAT", w, h)
				r.waves_total = clampi(1 + int((world_idx + floor_idx) / 2.0) + (1 if rng.randf() < 0.42 else 0), 2 if world_idx >= 2 else 1, 3)
				r.obstacle_pattern = rng.randi_range(0, 7)
				grid_map[nxt] = r
				rooms.append(r)
				_connect(grid_map[cur], r)
				cur = nxt
				placed = true
				break
		if not placed:
			for existing in rooms:
				for d in dirs:
					var nxt: Vector2i = existing.grid_pos + d
					if not grid_map.has(nxt):
						var r := _make_room(rooms.size(), nxt, "COMBAT", 17, 13)
						r.waves_total = clampi(2 + int(world_idx / 3), 2, 3)
						r.obstacle_pattern = rng.randi_range(0, 7)
						grid_map[nxt] = r
						rooms.append(r)
						_connect(existing, r)
						cur = nxt
						placed = true
						break
				if placed:
					break

	# 3. Place final room (BOSS on floor X-3, PORTAL on floors X-1 & X-2)
	var end_type := "BOSS" if is_boss else "PORTAL"
	var end_w := 23 if is_boss else 15
	var end_h := 17 if is_boss else 11
	var end_parent := _find_farthest_expandable(rooms, grid_map, dirs)
	var end_pos := _pick_free_neighbor(end_parent.grid_pos, grid_map, dirs, rng)
	var end_room := _make_room(rooms.size(), end_pos, end_type, end_w, end_h)
	end_room.cleared = not is_boss
	end_room.waves_total = 1
	grid_map[end_pos] = end_room
	rooms.append(end_room)
	_connect(end_parent, end_room)

	# 4. Place mandatory & tactical side rooms:
	# TREASURE + SHOP + (REST/NPC or EVENT) + (CHALLENGE or TRAP) + optional SECRET room!
	var npc_or_event: Array[String] = ["NPC", "REST", "EVENT"]
	var chal_or_trap: Array[String] = ["CHALLENGE", "TRAP"]
	var extra_types: Array[String] = [
		"TREASURE",
		"SHOP",
		npc_or_event[(world_idx + floor_idx + rng.randi_range(0, 2)) % npc_or_event.size()],
		chal_or_trap[(world_idx + floor_idx) % chal_or_trap.size()],
	]
	if rng.randf() < 0.65:
		extra_types.append("SECRET")

	for etype in extra_types:
		var candidates: Array[RoomNode] = []
		for r in rooms:
			if r.type in ["BOSS", "PORTAL", "SECRET"]:
				continue
			if _has_free_neighbor(r.grid_pos, grid_map, dirs):
				candidates.append(r)
		if candidates.is_empty():
			continue
		var host_room := candidates[rng.randi_range(0, candidates.size() - 1)]
		var npos := _pick_free_neighbor(host_room.grid_pos, grid_map, dirs, rng)
		var rw := 17 if etype in ["CHALLENGE", "TRAP", "SHOP"] else 15
		var rh := 13 if etype in ["CHALLENGE", "TRAP"] else 11
		var sr := _make_room(rooms.size(), npos, etype, rw, rh)
		sr.cleared = true # CHALLENGE locks dynamically only if player activates the Challenge Totem!
		sr.waves_total = 2 if etype == "CHALLENGE" else 1
		sr.obstacle_pattern = rng.randi_range(0, 7)
		grid_map[npos] = sr
		rooms.append(sr)
		_connect(host_room, sr)

	var layout := {
		"seed": seed_val,
		"world_idx": world_idx,
		"floor_idx": floor_idx,
		"rooms": rooms,
		"grid_map": grid_map,
		"start_room_id": 0,
		"end_room_id": end_room.id,
		"expected_count": rooms.size(),
	}
	var valid := validate_layout(layout)
	layout["valid"] = valid["ok"]
	layout["validation"] = valid
	return layout

static func validate_layout(layout: Dictionary) -> Dictionary:
	var rooms: Array = layout.get("rooms", [])
	if rooms.is_empty():
		return {"ok": false, "reason": "No rooms generated"}

	var seen_pos := {}
	var has_start := false
	var has_combat := false
	var has_treasure := false
	var has_shop := false
	var has_end := false
	for r_var in rooms:
		var r := r_var as RoomNode
		if seen_pos.has(r.grid_pos):
			return {"ok": false, "reason": "Overlapping grid position %s" % str(r.grid_pos)}
		if r.tiles_w % 2 == 0 or r.tiles_h % 2 == 0:
			return {"ok": false, "reason": "Even room tile dimensions would misalign corridor gates"}
		seen_pos[r.grid_pos] = true
		match r.type:
			"START": has_start = true
			"COMBAT": has_combat = true
			"TREASURE": has_treasure = true
			"SHOP": has_shop = true
			"PORTAL", "BOSS": has_end = true

	var visited := {0: true}
	var queue: Array[int] = [0]
	while not queue.is_empty():
		var cur_id: int = queue.pop_front()
		var r := rooms[cur_id] as RoomNode
		for nid in r.neighbors:
			if not visited.has(nid):
				visited[nid] = true
				queue.append(nid)

	if visited.size() != rooms.size():
		return {"ok": false, "reason": "Unreachable rooms: %d/%d" % [visited.size(), rooms.size()]}

	if not (has_start and has_combat and has_treasure and has_shop and has_end):
		return {"ok": false, "reason": "Missing mandatory room types"}

	return {"ok": true, "reachable": visited.size(), "total": rooms.size()}

static func _make_room(id: int, gpos: Vector2i, rtype: String, w: int, h: int) -> RoomNode:
	var r := RoomNode.new()
	r.id = id
	r.grid_pos = gpos
	r.type = rtype
	r.tiles_w = w if (w % 2 == 1) else (w + 1)
	r.tiles_h = h if (h % 2 == 1) else (h + 1)
	return r

static func _connect(a: RoomNode, b: RoomNode) -> void:
	if not (b.id in a.neighbors):
		a.neighbors.append(b.id)
		a.door_dirs.append(b.grid_pos - a.grid_pos)
	if not (a.id in b.neighbors):
		b.neighbors.append(a.id)
		b.door_dirs.append(a.grid_pos - b.grid_pos)

static func _has_free_neighbor(gpos: Vector2i, grid_map: Dictionary, dirs: Array) -> bool:
	for d in dirs:
		if not grid_map.has(gpos + d):
			return true
	return false

static func _pick_free_neighbor(gpos: Vector2i, grid_map: Dictionary, dirs: Array, rng: RandomNumberGenerator) -> Vector2i:
	var free: Array[Vector2i] = []
	for d in dirs:
		var nxt: Vector2i = gpos + d
		if not grid_map.has(nxt):
			free.append(nxt)
	return free[rng.randi_range(0, free.size() - 1)]

static func _find_farthest_expandable(rooms: Array[RoomNode], grid_map: Dictionary, dirs: Array) -> RoomNode:
	var best: RoomNode = rooms[0]
	var best_dist := -1
	for r in rooms:
		if _has_free_neighbor(r.grid_pos, grid_map, dirs):
			var d := absi(r.grid_pos.x) + absi(r.grid_pos.y)
			if d >= best_dist:
				best_dist = d
				best = r
	return best

static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
