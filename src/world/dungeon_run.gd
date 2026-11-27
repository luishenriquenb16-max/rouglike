class_name DungeonRunController
extends Node2D
## Master gameplay world orchestrating TileMapLayer generation, RoomCombat waves, Doors, Bosses,
## Loot, Buff selection, Floor transitions, and Host-Authoritative Multiplayer LAN synchronization.

const TILE := DungeonGenerator.TILE_SIZE

var biome: BiomeData
var layout: Dictionary = {}
var rooms_by_id: Dictionary = {} # room_id -> DungeonGenerator.RoomNode
var room_doors: Dictionary = {}  # room_id -> Array[WorldProps.DoorBarrier]
var room_triggers: Dictionary = {} # room_id -> Area2D
var room_waves_left: Dictionary = {}
var room_alive_enemies: Dictionary = {} # room_id -> Array[EnemyController]
var active_combat_room_id: int = -1
var current_player_room_id: int = 0
var boss_portal: WorldProps.PortalEntity = null

var players_by_peer: Dictionary = {} # peer_id -> PlayerController
var _next_enemy_net_id: int = 1
var _pending_buff_peers: Dictionary = {} # peer_id -> bool
var _transitioning: bool = false
var _floor_rng: RandomNumberGenerator

# World containers
var floor_layer: TileMapLayer
var wall_layer: TileMapLayer
var props_container: Node2D
var players_container: Node2D
var enemies_container: Node2D
var projectiles_container: Node2D
var pickups_container: Node2D
var effects_container: Node2D
var summons_container: Node2D
var camera: CameraController
var hud: GameplayHUD
var canvas_modulate: CanvasModulate

func _ready() -> void:
	_build_containers()
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.floating_text.connect(_on_floating_text)
	EventBus.peer_left_midgame.connect(_on_peer_left_midgame)
	EventBus.player_downed_changed.connect(_on_player_downed_changed)

	if not GameManager.run_active:
		# Fallback if launched directly from editor for debugging
		GameManager.begin_run_synced(randi(), "normal", true, NetworkManager.peers.duplicate(true))
		return

	_load_current_floor()

func _build_containers() -> void:
	canvas_modulate = CanvasModulate.new()
	add_child(canvas_modulate)

	floor_layer = TileMapLayer.new()
	floor_layer.name = "FloorLayer"
	floor_layer.z_index = 0
	add_child(floor_layer)

	wall_layer = TileMapLayer.new()
	wall_layer.name = "WallLayer"
	wall_layer.z_index = 5
	add_child(wall_layer)

	props_container = Node2D.new()
	props_container.name = "Props"
	add_child(props_container)

	pickups_container = Node2D.new()
	pickups_container.name = "Pickups"
	add_child(pickups_container)

	enemies_container = Node2D.new()
	enemies_container.name = "Enemies"
	add_child(enemies_container)

	players_container = Node2D.new()
	players_container.name = "Players"
	add_child(players_container)

	summons_container = Node2D.new()
	summons_container.name = "Summons"
	add_child(summons_container)

	projectiles_container = Node2D.new()
	projectiles_container.name = "Projectiles"
	add_child(projectiles_container)

	effects_container = Node2D.new()
	effects_container.name = "Effects"
	add_child(effects_container)

	camera = CameraController.new()
	add_child(camera)
	camera.make_current()

	hud = GameplayHUD.new()
	hud.name = "GameplayHUD"
	hud.dungeon_ref = self
	add_child(hud)

func _clear_floor_nodes() -> void:
	floor_layer.clear()
	wall_layer.clear()
	for cont in [props_container, pickups_container, enemies_container, players_container, summons_container, projectiles_container, effects_container]:
		for ch in cont.get_children():
			ch.queue_free()
	rooms_by_id.clear()
	room_doors.clear()
	room_triggers.clear()
	room_waves_left.clear()
	room_alive_enemies.clear()
	players_by_peer.clear()
	active_combat_room_id = -1
	current_player_room_id = 0
	boss_portal = null
	_next_enemy_net_id = 1
	_pending_buff_peers.clear()
	_transitioning = false

func _load_current_floor() -> void:
	_clear_floor_nodes()
	biome = ContentDB.get_biome_by_world(GameManager.world_idx)
	canvas_modulate.color = biome.ambient_color

	var fseed := GameManager.get_floor_seed()
	_floor_rng = RandomNumberGenerator.new()
	_floor_rng.seed = fseed

	layout = DungeonGenerator.generate(fseed, GameManager.world_idx, GameManager.floor_idx)
	_build_tilesets_for_biome(biome.id)
	_rasterize_dungeon_to_tilemaps()
	_populate_all_rooms()
	_spawn_players()

	AudioManager.play_music(biome.music_track)
	EventBus.floor_changed.emit(GameManager.world_idx, GameManager.floor_idx, biome.display_name)
	EventBus.coins_changed.emit(GameManager.run_coins)
	_emit_minimap()

func _build_tilesets_for_biome(biome_id: String) -> void:
	# Floor TileSet (6 variants from horizontal floor_tiles.png)
	var f_ts := TileSet.new()
	f_ts.tile_size = Vector2i(TILE, TILE)
	var f_src := TileSetAtlasSource.new()
	f_src.texture = SpriteFramesBuilder.load_texture("res://assets/tilesets/%s/floor_tiles.png" % biome_id)
	f_src.texture_region_size = Vector2i(TILE, TILE)
	for i in 6:
		f_src.create_tile(Vector2i(i, 0))
	f_ts.add_source(f_src, 0)
	floor_layer.tile_set = f_ts

	# Wall TileSet (wall_top + 2.5D wall_front with solid collision on Layer 1)
	var w_ts := TileSet.new()
	w_ts.tile_size = Vector2i(TILE, TILE)
	w_ts.add_physics_layer(0)
	w_ts.set_physics_layer_collision_layer(0, 1 << 0)
	w_ts.set_physics_layer_collision_mask(0, 0)

	var top_src := TileSetAtlasSource.new()
	top_src.texture = SpriteFramesBuilder.load_texture("res://assets/tilesets/%s/wall_top.png" % biome_id)
	top_src.texture_region_size = Vector2i(TILE, TILE)
	w_ts.add_source(top_src, 0)
	top_src.create_tile(Vector2i(0, 0))
	var td_top := top_src.get_tile_data(Vector2i(0, 0), 0)
	td_top.add_collision_polygon(0)
	td_top.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)]))

	var front_src := TileSetAtlasSource.new()
	front_src.texture = SpriteFramesBuilder.load_texture("res://assets/tilesets/%s/wall_front.png" % biome_id)
	front_src.texture_region_size = Vector2i(TILE, 24)
	w_ts.add_source(front_src, 1)
	front_src.create_tile(Vector2i(0, 0))
	var td_fr := front_src.get_tile_data(Vector2i(0, 0), 0)
	td_fr.texture_origin = Vector2i(0, 4)
	td_fr.add_collision_polygon(0)
	td_fr.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)]))

	wall_layer.tile_set = w_ts

func _rasterize_dungeon_to_tilemaps() -> void:
	var floor_cells: Dictionary = {}
	var rooms: Array = layout["rooms"]
	for r_var in rooms:
		var r := r_var as DungeonGenerator.RoomNode
		rooms_by_id[r.id] = r
		var c_tile := Vector2i(r.grid_pos.x * DungeonGenerator.CELL_PITCH_TILES, r.grid_pos.y * DungeonGenerator.CELL_PITCH_TILES)
		var hw := int(r.tiles_w / 2)
		var hh := int(r.tiles_h / 2)
		for tx in range(c_tile.x - hw, c_tile.x + hw + 1):
			for ty in range(c_tile.y - hh, c_tile.y + hh + 1):
				floor_cells[Vector2i(tx, ty)] = true

		# Carve 3-tile wide corridors to neighbors with greater ID
		for nid in r.neighbors:
			if nid > r.id:
				var nb := rooms[nid] as DungeonGenerator.RoomNode
				var n_tile := Vector2i(nb.grid_pos.x * DungeonGenerator.CELL_PITCH_TILES, nb.grid_pos.y * DungeonGenerator.CELL_PITCH_TILES)
				var x0 := mini(c_tile.x, n_tile.x)
				var x1 := maxi(c_tile.x, n_tile.x)
				var y0 := mini(c_tile.y, n_tile.y)
				var y1 := maxi(c_tile.y, n_tile.y)
				if c_tile.y == n_tile.y:
					for tx in range(x0, x1 + 1):
						for dy in range(-1, 2):
							floor_cells[Vector2i(tx, c_tile.y + dy)] = true
				else:
					for ty in range(y0, y1 + 1):
						for dx in range(-1, 2):
							floor_cells[Vector2i(c_tile.x + dx, ty)] = true

	# Place floor tiles
	for cell in floor_cells.keys():
		var variant := absi((cell.x * 73856093) ^ (cell.y * 19349663)) % 6
		floor_layer.set_cell(cell, 0, Vector2i(variant, 0))

	# Place surrounding walls (front 2.5D wall when floor is directly below!)
	var wall_cells: Dictionary = {}
	for cell in floor_cells.keys():
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var nb: Vector2i = cell + Vector2i(dx, dy)
				if not floor_cells.has(nb):
					wall_cells[nb] = true

	for wc in wall_cells.keys():
		var is_front := floor_cells.has(wc + Vector2i(0, 1))
		wall_layer.set_cell(wc, 1 if is_front else 0, Vector2i(0, 0))

func _populate_all_rooms() -> void:
	for r_var in layout["rooms"]:
		var r := r_var as DungeonGenerator.RoomNode
		var center := r.world_center()
		var inner := r.inner_rect()

		# Wall torches at room corners
		for corner in [
			Vector2(inner.position.x + 20, inner.position.y + 8),
			Vector2(inner.end.x - 20, inner.position.y + 8),
			Vector2(inner.position.x + 20, inner.end.y - 14),
			Vector2(inner.end.x - 20, inner.end.y - 14),
		]:
			var torch := WorldProps.TorchLight.new()
			torch.setup(corner, biome.id, biome.accent_glow)
			props_container.add_child(torch)

		# Door barriers on every corridor entrance of COMBAT and BOSS rooms
		room_doors[r.id] = []
		if r.type in ["COMBAT", "BOSS"]:
			var hw_px := float(int(r.tiles_w / 2)) * TILE + 8.0
			var hh_px := float(int(r.tiles_h / 2)) * TILE + 8.0
			for ddir in r.door_dirs:
				var door := WorldProps.DoorBarrier.new()
				var dpos := center + Vector2(ddir.x * hw_px, ddir.y * hh_px)
				door.setup(dpos, ddir.y != 0, biome.id)
				props_container.add_child(door)
				room_doors[r.id].append(door)

		# Room entry Area2D trigger
		var trig := Area2D.new()
		trig.position = center
		trig.collision_layer = 0
		trig.collision_mask = (1 << 2)
		var sh := RectangleShape2D.new()
		sh.size = inner.size - Vector2(28, 28)
		var col := CollisionShape2D.new()
		col.shape = sh
		trig.add_child(col)
		trig.body_entered.connect(_on_room_body_entered.bind(r.id))
		props_container.add_child(trig)
		room_triggers[r.id] = trig

		# Room-specific props & entities
		match r.type:
			"COMBAT":
				_populate_combat_obstacles(r)
				room_waves_left[r.id] = r.waves_total
			"TREASURE":
				var chest := WorldItems.ChestEntity.new()
				chest.setup(center, "gold" if _floor_rng.randf() < 0.45 else "blue", _floor_rng.randi())
				pickups_container.add_child(chest)
			"SHOP":
				_populate_shop_room(center)
			"NPC", "SPECIAL", "EVENT":
				var kinds := ["fountain", "statue", "forge"]
				var k: String = kinds[(r.id + GameManager.world_idx + GameManager.floor_idx) % kinds.size()]
				var sp := WorldItems.SpecialNpcProp.new()
				sp.setup(center, k)
				pickups_container.add_child(sp)
			"PORTAL":
				var portal := WorldProps.PortalEntity.new()
				portal.setup(center, true)
				portal.activated.connect(_on_portal_entered)
				pickups_container.add_child(portal)
			"BOSS":
				boss_portal = WorldProps.PortalEntity.new()
				boss_portal.setup(center + Vector2(0, -48), false)
				boss_portal.activated.connect(_on_portal_entered)
				pickups_container.add_child(boss_portal)
				# Add corner explosive barrels for tactical boss arena play
				for off in [Vector2(-96, -56), Vector2(96, -56), Vector2(-96, 56), Vector2(96, 56)]:
					var b := WorldProps.DestructibleProp.new()
					b.setup(center + off, biome.id, true)
					props_container.add_child(b)

func _populate_combat_obstacles(r: DungeonGenerator.RoomNode) -> void:
	var c := r.world_center()
	match r.obstacle_pattern % 5:
		0: # 4 symmetrical cover clusters + explosive barrels
			for s in [Vector2(-56, -32), Vector2(56, -32), Vector2(-56, 32), Vector2(56, 32)]:
				var cr := WorldProps.DestructibleProp.new()
				cr.setup(c + s, biome.id, false)
				props_container.add_child(cr)
			for s in [Vector2(0, -32), Vector2(0, 32)]:
				var br := WorldProps.DestructibleProp.new()
				br.setup(c + s, biome.id, true)
				props_container.add_child(br)
		1: # Central spikes ring + crates
			for s in [Vector2(-16, 0), Vector2(16, 0), Vector2(0, -16), Vector2(0, 16)]:
				var sp := WorldProps.FloorSpikesTrap.new()
				sp.setup(c + s, biome.id, 0.4)
				props_container.add_child(sp)
			for s in [Vector2(-64, -24), Vector2(64, 24), Vector2(-64, 24), Vector2(64, -24)]:
				var br := WorldProps.DestructibleProp.new()
				br.setup(c + s, biome.id, true)
				props_container.add_child(br)
		2: # Horizontal tactical barricades
			for sx in [-48, -32, 32, 48]:
				var cr := WorldProps.DestructibleProp.new()
				cr.setup(c + Vector2(sx, -24), biome.id, sx == -32 or sx == 32)
				props_container.add_child(cr)
				var cr2 := WorldProps.DestructibleProp.new()
				cr2.setup(c + Vector2(sx, 24), biome.id, false)
				props_container.add_child(cr2)
		3: # Diagonal barrels & floor spikes
			for i in range(-2, 3):
				if i == 0:
					continue
				var sp := WorldProps.FloorSpikesTrap.new()
				sp.setup(c + Vector2(i * 24, i * 16), biome.id, float(absi(i)) * 0.5)
				props_container.add_child(sp)
			for s in [Vector2(-52, 30), Vector2(52, -30)]:
				var br := WorldProps.DestructibleProp.new()
				br.setup(c + s, biome.id, true)
				props_container.add_child(br)
		_: # Pillars & crates
			for s in [Vector2(-48, -28), Vector2(48, -28), Vector2(-48, 28), Vector2(48, 28)]:
				var pil := StaticBody2D.new()
				pil.global_position = c + s
				pil.collision_layer = (1 << 1)
				var col := CollisionShape2D.new()
				var sh := RectangleShape2D.new()
				sh.size = Vector2(14, 16)
				col.shape = sh
				pil.add_child(col)
				var spr := Sprite2D.new()
				spr.texture = SpriteFramesBuilder.load_texture("res://assets/tilesets/%s/pillar.png" % biome.id)
				spr.offset = Vector2(0, -6)
				pil.add_child(spr)
				props_container.add_child(pil)

func _populate_shop_room(center: Vector2) -> void:
	# Shopkeeper NPC + title label
	var npc := AnimatedSprite2D.new()
	npc.sprite_frames = SpriteFramesBuilder.build_single_anim("res://assets/tilesets/common/npc_merchant.png", "idle", 32, 32, 6.0, true)
	npc.global_position = center + Vector2(0, -34)
	npc.z_index = 26
	props_container.add_child(npc)
	npc.play(&"idle")

	var title := Label.new()
	title.text = "MERCADO DE AETHER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = center + Vector2(-60, -64)
	title.size = Vector2(120, 14)
	title.add_theme_font_size_override("font_size", 8)
	title.add_theme_color_override("font_color", Color("#FBBF24"))
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08, 1))
	title.add_theme_constant_override("outline_size", 2)
	props_container.add_child(title)

	# 3 Shop Pedestals: Weapon, Potion, Buff
	var wd := ContentDB.pick_random_weapon(_floor_rng, GameManager.world_idx, 1)
	var p1 := WorldItems.ShopPedestal.new()
	p1.setup(center + Vector2(-48, 4), "weapon", wd.id, wd.shop_price)
	pickups_container.add_child(p1)

	var p2 := WorldItems.ShopPedestal.new()
	p2.setup(center + Vector2(0, 4), "potion_hp" if _floor_rng.randf() < 0.6 else "potion_energy", "", 18)
	pickups_container.add_child(p2)

	var buffs := ContentDB.pick_buff_choices(_floor_rng, [], 1)
	if buffs.size() > 0:
		var p3 := WorldItems.ShopPedestal.new()
		p3.setup(center + Vector2(48, 4), "buff", buffs[0].id, 45)
		pickups_container.add_child(p3)

func _spawn_players() -> void:
	var start_room: DungeonGenerator.RoomNode = rooms_by_id[0]
	var origin := start_room.world_center()
	var peer_ids := GameManager.player_roster.keys()
	peer_ids.sort()
	var offsets := [Vector2(-16, 0), Vector2(16, 0), Vector2(-16, 18), Vector2(16, 18)]

	for idx in peer_ids.size():
		var pid: int = int(peer_ids[idx])
		var info: Dictionary = GameManager.player_roster[pid]
		var pl := PlayerController.new()
		var saved: Dictionary = GameManager.saved_player_states.get(pid, {})
		pl.setup(
			pid,
			String(info.get("name", "Explorador")),
			String(info.get("character_id", "vanguard")),
			String(info.get("skill_id", "")),
			int(info.get("level", 1)),
			saved
		)
		pl._world_effects_parent = projectiles_container
		pl.global_position = origin + offsets[idx % offsets.size()]
		players_container.add_child(pl)
		players_by_peer[pid] = pl
		pl.spawn_pet_in(summons_container)
		if pl.is_local_controlled():
			camera.target = pl
			camera.global_position = pl.global_position

# --- Room Entry, Combat Waves & Bosses ---
func _on_room_body_entered(body: Node, room_id: int) -> void:
	if not body.is_in_group("players"):
		return
	var r: DungeonGenerator.RoomNode = rooms_by_id.get(room_id)
	if r == null:
		return

	if body.has_method("is_local_controlled") and body.call("is_local_controlled"):
		current_player_room_id = room_id
		r.visited = true
		_emit_minimap()
		EventBus.room_entered.emit(room_id, r.type)

	if not NetworkManager.is_host():
		return
	if r.cleared or active_combat_room_id == room_id:
		return
	if r.type in ["COMBAT", "BOSS"]:
		_start_room_combat(r)

func _start_room_combat(r: DungeonGenerator.RoomNode) -> void:
	active_combat_room_id = r.id
	r.visited = true

	# Pull lagging co-op allies gently inside the room before locking doors!
	var inner := r.inner_rect().grow(-22.0)
	for pl in players_by_peer.values():
		if is_instance_valid(pl) and not inner.has_point(pl.global_position):
			pl.global_position = r.world_center() + Vector2(randf_range(-20, 20), randf_range(-16, 16))

	_set_room_doors_locked(r.id, true)
	AudioManager.play_sfx("door_lock", 0.05, 0.0)
	EventBus.room_locked.emit(r.id)
	if NetworkManager.is_multiplayer_active():
		_rpc_room_state.rpc(r.id, "LOCKED")

	if r.type == "BOSS":
		AudioManager.play_music("boss")
		_spawn_boss_in_room(r)
	else:
		_spawn_next_wave(r)

func _set_room_doors_locked(room_id: int, locked: bool) -> void:
	for door in room_doors.get(room_id, []):
		if is_instance_valid(door):
			door.set_locked(locked)

func _spawn_next_wave(r: DungeonGenerator.RoomNode) -> void:
	var waves_rem := int(room_waves_left.get(r.id, 1))
	room_waves_left[r.id] = maxi(0, waves_rem - 1)
	room_alive_enemies[r.id] = []

	var base_count := 3 + GameManager.world_idx + int(GameManager.floor_idx / 2)
	var extra_coop := int(floor(float(NetworkManager.player_count() - 1) * 1.25))
	var count := clampi(base_count + extra_coop, 3, 9)
	var inner := r.inner_rect().grow(-26.0)
	var pool := biome.enemy_ids

	for _i in count:
		var eid := pool[_floor_rng.randi_range(0, pool.size() - 1)]
		var spos := Vector2(
			_floor_rng.randf_range(inner.position.x, inner.end.x),
			_floor_rng.randf_range(inner.position.y, inner.end.y)
		)
		# Keep fair spawn distance from players
		for pl in players_by_peer.values():
			if is_instance_valid(pl) and spos.distance_to(pl.global_position) < 42.0:
				spos = r.world_center() + (spos - pl.global_position).normalized() * 52.0
				spos.x = clampf(spos.x, inner.position.x, inner.end.x)
				spos.y = clampf(spos.y, inner.position.y, inner.end.y)
		VfxSpawner.spawn_anim(effects_container, "spawn_alert", spos + Vector2(0, -24), 0.0, Color.WHITE, 0.9)
		_spawn_enemy_entity(eid, spos, r.id, r.inner_rect())

func _spawn_boss_in_room(r: DungeonGenerator.RoomNode) -> void:
	room_alive_enemies[r.id] = []
	var pos := r.world_center() + Vector2(0, -16)
	VfxSpawner.spawn_anim(effects_container, "spawn_alert", pos + Vector2(0, -24), 0.0, Color("#FF2A4B"), 1.5)
	_spawn_enemy_entity(biome.boss_id, pos, r.id, r.inner_rect())

func _spawn_enemy_entity(eid: String, pos: Vector2, room_id: int, bounds: Rect2) -> EnemyController:
	var nid := _next_enemy_net_id
	_next_enemy_net_id += 1
	var enemy := EnemyController.new()
	enemy.setup(nid, eid, pos, bounds, projectiles_container, self)
	enemy.enemy_died.connect(_on_enemy_died.bind(room_id))
	enemies_container.add_child(enemy)
	if not room_alive_enemies.has(room_id):
		room_alive_enemies[room_id] = []
	room_alive_enemies[room_id].append(enemy)
	if NetworkManager.is_multiplayer_active() and NetworkManager.is_host():
		_rpc_spawn_enemy_client.rpc(nid, eid, pos)
	return enemy

func spawn_minion_near(eid: String, pos: Vector2, bounds: Rect2) -> void:
	if not NetworkManager.is_host() or active_combat_room_id == -1:
		return
	VfxSpawner.spawn_anim(effects_container, "spawn_alert", pos + Vector2(0, -24), 0.0, Color.WHITE, 0.8)
	_spawn_enemy_entity(eid, pos, active_combat_room_id, bounds)

func _on_enemy_died(enemy: EnemyController, room_id: int) -> void:
	if not NetworkManager.is_host():
		return
	# Drop loot (coins, energy orbs, boss crystals)
	var ed := enemy.data
	if ed != null:
		var coins := randi_range(ed.coin_min, ed.coin_max)
		for _c in mini(coins, 6):
			var p := WorldItems.MagneticPickup.new()
			p.setup("coin", maxi(1, int(round(float(coins) / 6.0))) if coins > 6 else 1, enemy.global_position)
			pickups_container.add_child(p)
		for _o in ed.energy_orbs:
			var orb := WorldItems.MagneticPickup.new()
			orb.setup("energy", 1, enemy.global_position)
			pickups_container.add_child(orb)
		if ed.crystal_reward > 0:
			var cr := WorldItems.MagneticPickup.new()
			cr.setup("crystal", ed.crystal_reward, enemy.global_position)
			pickups_container.add_child(cr)

	var alive: Array = room_alive_enemies.get(room_id, [])
	alive.erase(enemy)
	# Remove any freed refs
	var remaining := 0
	for a in alive:
		if is_instance_valid(a) and not a.health.is_dead:
			remaining += 1

	if remaining == 0:
		var r: DungeonGenerator.RoomNode = rooms_by_id.get(room_id)
		if r == null:
			return
		var waves_rem := int(room_waves_left.get(room_id, 0))
		if r.type == "COMBAT" and waves_rem > 0:
			get_tree().create_timer(0.65).timeout.connect(func() -> void:
				if is_instance_valid(self) and active_combat_room_id == room_id:
					_spawn_next_wave(r)
			)
		else:
			_clear_room(r)

func _clear_room(r: DungeonGenerator.RoomNode) -> void:
	r.cleared = true
	active_combat_room_id = -1
	_set_room_doors_locked(r.id, false)
	AudioManager.play_sfx("room_clear", 0.03, 0.0)
	EventBus.room_cleared.emit(r.id)
	_emit_minimap()
	if NetworkManager.is_multiplayer_active():
		_rpc_room_state.rpc(r.id, "CLEARED")

	# Revive any downed allies with 25% HP once room is safe
	for pl in players_by_peer.values():
		if is_instance_valid(pl) and pl.health.is_downed:
			pl.health.revive(0.25, true)

	if r.type == "BOSS":
		AudioManager.play_music(biome.music_track)
		var chest := WorldItems.ChestEntity.new()
		chest.setup(r.world_center() + Vector2(0, 16), "boss", _floor_rng.randi())
		pickups_container.add_child(chest)
		if is_instance_valid(boss_portal):
			boss_portal.unlock()
	elif _floor_rng.randf() < 0.55:
		var chest := WorldItems.ChestEntity.new()
		chest.setup(r.world_center(), "wood" if _floor_rng.randf() < 0.7 else "blue", _floor_rng.randi())
		pickups_container.add_child(chest)

# --- Portal, Buff Selection & Floor Transition ---
func _on_portal_entered() -> void:
	if _transitioning or not NetworkManager.is_host():
		return
	_transitioning = true

	# Check campaign victory (3-3 completed!)
	if GameManager.world_idx == 3 and GameManager.floor_idx == 3:
		_trigger_run_end(true)
		return

	# Request 1-of-3 Buff selection for every player before loading next floor!
	_pending_buff_peers.clear()
	for pid in players_by_peer.keys():
		var pl: PlayerController = players_by_peer[pid]
		if not is_instance_valid(pl):
			continue
		_pending_buff_peers[pid] = true
		var picks := ContentDB.pick_buff_choices(_floor_rng, pl.stats.owned_buff_ids, 3)
		var ids: Array[String] = []
		for b in picks:
			ids.append(b.id)
		if pid == 1:
			EventBus.buff_selection_requested.emit(ids)
		else:
			_rpc_offer_buffs.rpc_id(pid, ids)

func submit_local_buff_choice(buff_id: String) -> void:
	if NetworkManager.is_host():
		_host_accept_buff_choice(1, buff_id)
	else:
		_rpc_submit_buff_choice.rpc_id(1, buff_id)

func _host_accept_buff_choice(pid: int, buff_id: String) -> void:
	if players_by_peer.has(pid) and is_instance_valid(players_by_peer[pid]) and buff_id != "":
		(players_by_peer[pid] as PlayerController).apply_buff(buff_id)
	_pending_buff_peers.erase(pid)
	if _pending_buff_peers.is_empty():
		_advance_floor_all_peers()

func _advance_floor_all_peers() -> void:
	# Snapshot all players' HP, energy, weapons & buffs for next floor
	var states: Dictionary = {}
	for pid in players_by_peer.keys():
		var pl: PlayerController = players_by_peer[pid]
		if is_instance_valid(pl):
			states[pid] = pl.export_run_state()
	GameManager.saved_player_states = states

	if not GameManager.advance_to_next_floor():
		_trigger_run_end(true)
		return

	if NetworkManager.is_multiplayer_active():
		_rpc_load_next_floor.rpc(GameManager.world_idx, GameManager.floor_idx, GameManager.run_coins, states)
	else:
		_load_current_floor()

func _on_player_downed_changed(_peer_id: int, _is_downed: bool, _rev: float) -> void:
	if not NetworkManager.is_host() or not GameManager.run_active:
		return
	var any_standing := false
	for pl in players_by_peer.values():
		if is_instance_valid(pl) and not pl.health.is_downed and not pl.health.is_dead:
			any_standing = true
			break
	if not any_standing:
		_trigger_run_end(false)

func _on_peer_left_midgame(peer_id: int, _pname: String) -> void:
	if players_by_peer.has(peer_id):
		var pl: PlayerController = players_by_peer[peer_id]
		if is_instance_valid(pl):
			if is_instance_valid(pl.pet_node):
				pl.pet_node.queue_free()
			pl.queue_free()
		players_by_peer.erase(peer_id)
	_pending_buff_peers.erase(peer_id)
	if NetworkManager.is_host() and _transitioning and _pending_buff_peers.is_empty():
		_advance_floor_all_peers()
	elif NetworkManager.is_host() and GameManager.run_active:
		_on_player_downed_changed(peer_id, true, 0.0)

func _trigger_run_end(victory: bool) -> void:
	if NetworkManager.is_multiplayer_active() and NetworkManager.is_host():
		_rpc_finish_run.rpc(victory)
	else:
		GameManager.finish_run(victory)

func _emit_minimap() -> void:
	var nodes := []
	for r_var in layout.get("rooms", []):
		var r := r_var as DungeonGenerator.RoomNode
		var show_room := r.visited
		if not show_room:
			for nid in r.neighbors:
				var nb: DungeonGenerator.RoomNode = rooms_by_id.get(nid)
				if nb != null and nb.visited:
					show_room = true
					break
		nodes.append({
			"id": r.id,
			"grid": r.grid_pos,
			"type": r.type,
			"visited": r.visited,
			"visible": show_room,
			"cleared": r.cleared,
			"neighbors": r.neighbors,
		})
	EventBus.minimap_updated.emit({"current_id": current_player_room_id, "rooms": nodes})

func _on_damage_dealt(pos: Vector2, amount: int, is_crit: bool, color: Color) -> void:
	VfxSpawner.spawn_damage_number(effects_container, pos, amount, is_crit, color)

func _on_floating_text(pos: Vector2, text: String, color: Color) -> void:
	VfxSpawner.spawn_floating_text(effects_container, pos, text, color)

# --- Multiplayer World RPCs ---
@rpc("authority", "reliable")
func _rpc_room_state(room_id: int, state: String) -> void:
	if NetworkManager.is_host():
		return
	var r: DungeonGenerator.RoomNode = rooms_by_id.get(room_id)
	if state == "LOCKED":
		_set_room_doors_locked(room_id, true)
		AudioManager.play_sfx("door_lock", 0.05)
		EventBus.room_locked.emit(room_id)
	elif state == "CLEARED":
		if r != null:
			r.cleared = true
		_set_room_doors_locked(room_id, false)
		AudioManager.play_sfx("room_clear", 0.03)
		EventBus.room_cleared.emit(room_id)
		_emit_minimap()

@rpc("authority", "reliable")
func _rpc_spawn_enemy_client(nid: int, eid: String, pos: Vector2) -> void:
	if NetworkManager.is_host():
		return
	VfxSpawner.spawn_anim(effects_container, "spawn_alert", pos + Vector2(0, -24), 0.0, Color.WHITE, 0.9)
	var enemy := EnemyController.new()
	enemy.setup(nid, eid, pos, Rect2(), projectiles_container, self)
	enemies_container.add_child(enemy)

@rpc("authority", "reliable")
func _rpc_offer_buffs(buff_ids: Array) -> void:
	EventBus.buff_selection_requested.emit(buff_ids)

@rpc("any_peer", "reliable")
func _rpc_submit_buff_choice(buff_id: String) -> void:
	if not NetworkManager.is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	_host_accept_buff_choice(sender, buff_id)

@rpc("authority", "call_local", "reliable")
func _rpc_load_next_floor(w: int, f: int, coins: int, states: Dictionary) -> void:
	GameManager.world_idx = w
	GameManager.floor_idx = f
	GameManager.run_coins = coins
	GameManager.saved_player_states = states
	_load_current_floor()

@rpc("authority", "call_local", "reliable")
func _rpc_finish_run(victory: bool) -> void:
	GameManager.finish_run(victory)
