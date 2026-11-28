class_name DungeonRunController
extends Node2D
## Master gameplay world orchestrating 5-World (15-Stage + Endless) TileMapLayer generation,
## Mathematically Centered N/S/E/W Gates, Tactical Squad Waves + Elites, 9 Room Types
## (Combat, Treasure, Shop, Rest/NPC, Challenge, Trap, Secret, Event, Portal, Boss),
## Balanced Economy, Hitbox Debug Overlay [F3], and Host-Authoritative LAN Multiplayer.

const TILE := DungeonGenerator.TILE_SIZE

var biome: BiomeData
var layout: Dictionary = {}
var rooms_by_id: Dictionary = {}
var room_doors: Dictionary = {}
var room_triggers: Dictionary = {}
var room_waves_left: Dictionary = {}
var room_alive_enemies: Dictionary = {}
var active_combat_room_id: int = -1
var current_player_room_id: int = 0
var boss_portal: WorldProps.PortalEntity = null

var players_by_peer: Dictionary = {}
var _next_enemy_net_id: int = 1
var _pending_buff_peers: Dictionary = {}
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
var debug_overlay: CombatDebugOverlay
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

	debug_overlay = CombatDebugOverlay.new()
	debug_overlay.name = "CombatDebugOverlay"
	add_child(debug_overlay)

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
	var f_ts := TileSet.new()
	f_ts.tile_size = Vector2i(TILE, TILE)
	var f_src := TileSetAtlasSource.new()
	f_src.texture = SpriteFramesBuilder.load_texture("res://assets/tilesets/%s/floor_tiles.png" % biome_id)
	f_src.texture_region_size = Vector2i(TILE, TILE)
	for i in 6:
		f_src.create_tile(Vector2i(i, 0))
	f_ts.add_source(f_src, 0)
	floor_layer.tile_set = f_ts

	var w_ts := TileSet.new()
	w_ts.tile_size = Vector2i(TILE, TILE)
	w_ts.add_physics_layer(0)
	w_ts.set_physics_layer_collision_layer(0, 1 << 0)
	w_ts.set_physics_layer_collision_mask(0, 0)

	var top_src := TileSetAtlasSource.new()
	var auto_tex := SpriteFramesBuilder.load_texture("res://assets/tilesets/%s/wall_top_autotile.png" % biome_id)
	if auto_tex == null:
		auto_tex = SpriteFramesBuilder.load_texture("res://assets/tilesets/%s/wall_top.png" % biome_id)
	top_src.texture = auto_tex
	top_src.texture_region_size = Vector2i(TILE, TILE)
	w_ts.add_source(top_src, 0)
	var top_count := maxi(1, int(auto_tex.get_width() / TILE)) if auto_tex != null else 1
	for ti in top_count:
		top_src.create_tile(Vector2i(ti, 0))
		var td_top := top_src.get_tile_data(Vector2i(ti, 0), 0)
		td_top.add_collision_polygon(0)
		td_top.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)]))

	var front_src := TileSetAtlasSource.new()
	var fr_tex := SpriteFramesBuilder.load_texture("res://assets/tilesets/%s/wall_front_variants.png" % biome_id)
	if fr_tex == null:
		fr_tex = SpriteFramesBuilder.load_texture("res://assets/tilesets/%s/wall_front.png" % biome_id)
	front_src.texture = fr_tex
	front_src.texture_region_size = Vector2i(TILE, 24)
	w_ts.add_source(front_src, 1)
	var fr_count := maxi(1, int(fr_tex.get_width() / TILE)) if fr_tex != null else 1
	for fi in fr_count:
		front_src.create_tile(Vector2i(fi, 0))
		var td_fr := front_src.get_tile_data(Vector2i(fi, 0), 0)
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
		var c_tile := r.center_tile()
		var hw := int(r.tiles_w / 2)
		var hh := int(r.tiles_h / 2)
		for tx in range(c_tile.x - hw, c_tile.x + hw + 1):
			for ty in range(c_tile.y - hh, c_tile.y + hh + 1):
				floor_cells[Vector2i(tx, ty)] = true

		# Carve 3-tile wide corridors centered on c_tile!
		for nid in r.neighbors:
			if nid > r.id:
				var nb := rooms[nid] as DungeonGenerator.RoomNode
				var n_tile := nb.center_tile()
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

	for cell in floor_cells.keys():
		var variant := absi((cell.x * 73856093) ^ (cell.y * 19349663)) % 6
		floor_layer.set_cell(cell, 0, Vector2i(variant, 0))

	var wall_cells: Dictionary = {}
	for cell in floor_cells.keys():
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var nb: Vector2i = cell + Vector2i(dx, dy)
				if not floor_cells.has(nb):
					wall_cells[nb] = true

	var top_atlas := wall_layer.tile_set.get_source(0) as TileSetAtlasSource
	var fr_atlas := wall_layer.tile_set.get_source(1) as TileSetAtlasSource
	var max_top := top_atlas.get_tiles_count() if top_atlas != null else 1
	var max_fr := fr_atlas.get_tiles_count() if fr_atlas != null else 1

	for wc in wall_cells.keys():
		var is_front := floor_cells.has(wc + Vector2i(0, 1))
		if is_front:
			var fvar := absi((wc.x * 31) ^ (wc.y * 17)) % maxi(1, max_fr)
			wall_layer.set_cell(wc, 1, Vector2i(fvar, 0))
		else:
			var mask := 0
			if floor_cells.has(wc + Vector2i(0, -1)): mask |= 1
			if floor_cells.has(wc + Vector2i(1, 0)):  mask |= 2
			if floor_cells.has(wc + Vector2i(0, 1)):  mask |= 4
			if floor_cells.has(wc + Vector2i(-1, 0)): mask |= 8
			wall_layer.set_cell(wc, 0, Vector2i(mask % maxi(1, max_top), 0))

	var decor := _RoomDecorLayer.new()
	decor.rooms = rooms
	decor.floor_cells = floor_cells
	decor.accent_col = biome.accent_glow
	decor.z_index = 2
	props_container.add_child(decor)

func _populate_all_rooms() -> void:
	for r_var in layout["rooms"]:
		var r := r_var as DungeonGenerator.RoomNode
		var center := r.world_center()
		var inner := r.inner_rect()

		# Wall torches at room corners
		for corner in [
			Vector2(inner.position.x + 22, inner.position.y + 10),
			Vector2(inner.end.x - 22, inner.position.y + 10),
			Vector2(inner.position.x + 22, inner.end.y - 14),
			Vector2(inner.end.x - 22, inner.end.y - 14),
		]:
			var torch := WorldProps.TorchLight.new()
			torch.setup(corner, biome.id, biome.accent_glow)
			props_container.add_child(torch)

		# Mathematically Centered Door Barriers on COMBAT, BOSS & CHALLENGE rooms!
		room_doors[r.id] = []
		if r.type in ["COMBAT", "BOSS", "CHALLENGE"]:
			for ddir in r.door_dirs:
				var door := WorldProps.DoorBarrier.new()
				var dpos := r.gate_world_pos(ddir)
				door.setup(dpos, ddir.y != 0, biome.id, ddir)
				props_container.add_child(door)
				room_doors[r.id].append(door)

		# Room entry Area2D trigger (inset 18px inside inner floor so player is fully clear of gate!)
		var trig := Area2D.new()
		trig.position = center
		trig.collision_layer = 0
		trig.collision_mask = (1 << 2)
		var sh := RectangleShape2D.new()
		sh.size = inner.size - Vector2(36, 36)
		var col := CollisionShape2D.new()
		col.shape = sh
		trig.add_child(col)
		trig.body_entered.connect(_on_room_body_entered.bind(r.id))
		props_container.add_child(trig)
		room_triggers[r.id] = trig

		match r.type:
			"COMBAT":
				_populate_combat_obstacles(r)
				room_waves_left[r.id] = r.waves_total
			"TREASURE":
				var chest := WorldItems.ChestEntity.new()
				chest.setup(center, "gold" if _floor_rng.randf() < 0.38 else "blue", _floor_rng.randi())
				pickups_container.add_child(chest)
			"SHOP":
				_populate_shop_room(center)
			"REST":
				var fnt := WorldItems.SpecialNpcProp.new()
				fnt.setup(center, "fountain")
				pickups_container.add_child(fnt)
			"NPC", "SPECIAL", "EVENT":
				var kinds := ["statue", "forge", "fountain"]
				var k: String = kinds[(r.id + GameManager.world_idx + GameManager.floor_idx) % kinds.size()]
				var sp := WorldItems.SpecialNpcProp.new()
				sp.setup(center, k)
				pickups_container.add_child(sp)
			"CHALLENGE":
				var totem := WorldProps.ChallengeTotemProp.new()
				totem.setup(center, r.id)
				totem.challenge_started.connect(_on_challenge_totem_activated)
				pickups_container.add_child(totem)
				for off in [Vector2(-64, -32), Vector2(64, -32), Vector2(-64, 32), Vector2(64, 32)]:
					var br := WorldProps.DestructibleProp.new()
					br.setup(center + off, biome.id, true)
					props_container.add_child(br)
			"TRAP":
				_populate_trap_room(center)
			"SECRET":
				var schest := WorldItems.ChestEntity.new()
				schest.setup(center, "gold", _floor_rng.randi())
				pickups_container.add_child(schest)
				var cry := WorldItems.MagneticPickup.new()
				cry.setup("crystal", 12 + GameManager.world_idx * 4, center + Vector2(0, -20))
				pickups_container.add_child(cry)
			"PORTAL":
				var portal := WorldProps.PortalEntity.new()
				portal.setup(center, true)
				portal.activated.connect(_on_portal_entered)
				pickups_container.add_child(portal)
			"BOSS":
				boss_portal = WorldProps.PortalEntity.new()
				boss_portal.setup(center + Vector2(0, -52), false)
				boss_portal.activated.connect(_on_portal_entered)
				pickups_container.add_child(boss_portal)
				for off in [Vector2(-96, -56), Vector2(96, -56), Vector2(-96, 56), Vector2(96, 56)]:
					var b := WorldProps.DestructibleProp.new()
					b.setup(center + off, biome.id, true)
					props_container.add_child(b)

func _populate_trap_room(center: Vector2) -> void:
	# Synchronized spike rings guarding a central Rare/Gold reward chest!
	var chest := WorldItems.ChestEntity.new()
	chest.setup(center, "gold" if _floor_rng.randf() < 0.5 else "blue", _floor_rng.randi())
	pickups_container.add_child(chest)
	for dx in [-32, -16, 0, 16, 32]:
		for dy in [-32, 32]:
			var sp := WorldProps.FloorSpikesTrap.new()
			sp.setup(center + Vector2(dx, dy), biome.id, float(absi(dx)) * 0.03)
			props_container.add_child(sp)
	for dy in [-16, 0, 16]:
		for dx in [-32, 32]:
			var sp2 := WorldProps.FloorSpikesTrap.new()
			sp2.setup(center + Vector2(dx, dy), biome.id, 1.1)
			props_container.add_child(sp2)

func _populate_combat_obstacles(r: DungeonGenerator.RoomNode) -> void:
	var c := r.world_center()
	match r.obstacle_pattern % 8:
		0:
			for s in [Vector2(-56, -32), Vector2(56, -32), Vector2(-56, 32), Vector2(56, 32)]:
				var cr := WorldProps.DestructibleProp.new()
				cr.setup(c + s, biome.id, false)
				props_container.add_child(cr)
			for s in [Vector2(0, -32), Vector2(0, 32)]:
				var br := WorldProps.DestructibleProp.new()
				br.setup(c + s, biome.id, true)
				props_container.add_child(br)
		1:
			for s in [Vector2(-16, 0), Vector2(16, 0), Vector2(0, -16), Vector2(0, 16)]:
				var sp := WorldProps.FloorSpikesTrap.new()
				sp.setup(c + s, biome.id, 0.4)
				props_container.add_child(sp)
			for s in [Vector2(-64, -24), Vector2(64, 24), Vector2(-64, 24), Vector2(64, -24)]:
				var br := WorldProps.DestructibleProp.new()
				br.setup(c + s, biome.id, true)
				props_container.add_child(br)
		2:
			for sx in [-48, -32, 32, 48]:
				var cr := WorldProps.DestructibleProp.new()
				cr.setup(c + Vector2(sx, -24), biome.id, sx == -32 or sx == 32)
				props_container.add_child(cr)
				var cr2 := WorldProps.DestructibleProp.new()
				cr2.setup(c + Vector2(sx, 24), biome.id, false)
				props_container.add_child(cr2)
		3:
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
		4:
			for s in [Vector2(-48, -28), Vector2(48, -28), Vector2(-48, 28), Vector2(48, 28)]:
				_add_pillar(c + s)
		5:
			# Twin center pillars + side explosive barrels
			_add_pillar(c + Vector2(-40, 0))
			_add_pillar(c + Vector2(40, 0))
			for s in [Vector2(0, -36), Vector2(0, 36)]:
				var br := WorldProps.DestructibleProp.new()
				br.setup(c + s, biome.id, true)
				props_container.add_child(br)
		6:
			# Cross bunker crates + corner spikes
			for s in [Vector2(-24, -24), Vector2(24, -24), Vector2(-24, 24), Vector2(24, 24)]:
				var cr := WorldProps.DestructibleProp.new()
				cr.setup(c + s, biome.id, false)
				props_container.add_child(cr)
			for s in [Vector2(-56, 0), Vector2(56, 0)]:
				var sp := WorldProps.FloorSpikesTrap.new()
				sp.setup(c + s, biome.id, 0.8)
				props_container.add_child(sp)
		_:
			# Fortress corridor cover
			_add_pillar(c + Vector2(-56, -24))
			_add_pillar(c + Vector2(56, 24))
			for s in [Vector2(56, -24), Vector2(-56, 24)]:
				var br := WorldProps.DestructibleProp.new()
				br.setup(c + s, biome.id, true)
				props_container.add_child(br)

func _add_pillar(pos: Vector2) -> void:
	var pil := StaticBody2D.new()
	pil.global_position = pos
	pil.collision_layer = (1 << 1)
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(14, 14)
	col.shape = sh
	pil.add_child(col)
	var spr := Sprite2D.new()
	spr.texture = SpriteFramesBuilder.load_texture("res://assets/tilesets/%s/pillar.png" % biome.id)
	spr.offset = Vector2(0, -6)
	pil.add_child(spr)
	props_container.add_child(pil)

func _populate_shop_room(center: Vector2) -> void:
	var npc := AnimatedSprite2D.new()
	npc.sprite_frames = SpriteFramesBuilder.build_npc_frames("npc_merchant")
	npc.global_position = center + Vector2(0, -36)
	npc.z_index = 26
	props_container.add_child(npc)
	npc.play(&"idle")

	var nlight := PointLight2D.new()
	nlight.texture = VfxSpawner.get_radial_light_texture()
	nlight.color = Color("#FBBF24")
	nlight.energy = 0.65
	nlight.texture_scale = 1.5
	npc.add_child(nlight)

	var title := Label.new()
	title.text = "ZAFIR · MERCADO DE AETHER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = center + Vector2(-72, -62)
	title.size = Vector2(144, 14)
	title.add_theme_font_size_override("font_size", 7)
	title.add_theme_color_override("font_color", Color("#FBBF24"))
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08, 1))
	title.add_theme_constant_override("outline_size", 2)
	props_container.add_child(title)

	# 4 Strategic Shop Pedestals (2 distinct Weapons + Sustain Potion + Permanent Relic Buff)
	var pmult := GameManager.get_shop_price_mult()
	var w1 := ContentDB.pick_random_weapon(_floor_rng, GameManager.world_idx, 1, [], 4)
	var p1 := WorldItems.ShopPedestal.new()
	p1.setup(center + Vector2(-66, 6), "weapon", w1.id, int(round(float(w1.shop_price) * pmult)))
	pickups_container.add_child(p1)

	var w2 := ContentDB.pick_random_weapon(_floor_rng, GameManager.world_idx + 1, 2, [w1.id], 5)
	var p2 := WorldItems.ShopPedestal.new()
	p2.setup(center + Vector2(-22, 6), "weapon", w2.id, int(round(float(w2.shop_price) * pmult)))
	pickups_container.add_child(p2)

	var is_hp := _floor_rng.randf() < 0.65
	var pot_price := int(round((22.0 if is_hp else 18.0) * pmult))
	var p3 := WorldItems.ShopPedestal.new()
	p3.setup(center + Vector2(22, 6), "potion_hp" if is_hp else "potion_energy", "", pot_price)
	pickups_container.add_child(p3)

	var buffs := ContentDB.pick_buff_choices(_floor_rng, [], 1)
	if buffs.size() > 0:
		var p4 := WorldItems.ShopPedestal.new()
		p4.setup(center + Vector2(66, 6), "buff", buffs[0].id, int(round(62.0 * pmult)))
		pickups_container.add_child(p4)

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

# --- Room Entry, Challenge Totem, Tactical Waves & Bosses ---
func _on_room_body_entered(body: Node, room_id: int) -> void:
	if not body.is_in_group("players"):
		return
	var r: DungeonGenerator.RoomNode = rooms_by_id.get(room_id)
	if r == null:
		return

	if body.has_method("is_local_controlled") and body.call("is_local_controlled"):
		current_player_room_id = room_id
		var was_secret := (r.type == "SECRET" and not r.visited)
		r.visited = true
		r.secret_revealed = true
		if was_secret:
			hud.show_banner("SALA SECRETA DESCOBERTA!", Color("#C084FC"))
			AudioManager.play_sfx("room_clear", 0.04)
		_emit_minimap()
		EventBus.room_entered.emit(room_id, r.type)

	if not NetworkManager.is_host():
		return
	if r.cleared or active_combat_room_id == room_id:
		return
	if r.type in ["COMBAT", "BOSS"]:
		call_deferred("_start_room_combat", r, false)

func _on_challenge_totem_activated(room_id: int) -> void:
	var r: DungeonGenerator.RoomNode = rooms_by_id.get(room_id)
	if r == null or active_combat_room_id != -1:
		return
	r.cleared = false
	room_waves_left[r.id] = 2
	hud.show_banner("DESAFIO ATIVADO!", Color("#FF3B6B"))
	_start_room_combat(r, true)

func _start_room_combat(r: DungeonGenerator.RoomNode, is_challenge: bool) -> void:
	active_combat_room_id = r.id
	r.visited = true

	var inner := r.inner_rect().grow(-24.0)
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
		_spawn_next_wave(r, is_challenge)

func _set_room_doors_locked(room_id: int, locked: bool) -> void:
	for door in room_doors.get(room_id, []):
		if is_instance_valid(door):
			door.set_locked(locked)

func _spawn_next_wave(r: DungeonGenerator.RoomNode, force_elite_bonus: bool = false) -> void:
	var waves_rem := int(room_waves_left.get(r.id, 1))
	room_waves_left[r.id] = maxi(0, waves_rem - 1)
	room_alive_enemies[r.id] = []

	var base_count := 3 + GameManager.world_idx + int(GameManager.floor_idx / 2) + GameManager.loop_cycle
	if force_elite_bonus:
		base_count += 2
	var extra_coop := int(ceil(float(NetworkManager.player_count() - 1) * 1.4))
	var count := clampi(base_count + extra_coop, 4, 12)
	var inner := r.inner_rect().grow(-28.0)
	var pool := biome.enemy_ids
	if pool.is_empty():
		return

	# Tactical Combined-Arms Squad Composition: ensure mixed roles (frontline/protector + ranged + flanker/disruptor)!
	var elite_chance := GameManager.get_elite_chance() + (0.25 if force_elite_bonus else 0.0)
	var elites_spawned := 0
	var max_elites := 2 if (GameManager.world_idx >= 3 or force_elite_bonus) else 1

	for idx in count:
		# Deterministic role diversity on first 3 slots of the wave, weighted random thereafter
		var eid: String = pool[(idx + r.id + waves_rem) % pool.size()] if idx < mini(3, pool.size()) else pool[_floor_rng.randi_range(0, pool.size() - 1)]
		var spos := Vector2(
			_floor_rng.randf_range(inner.position.x, inner.end.x),
			_floor_rng.randf_range(inner.position.y, inner.end.y)
		)
		for pl in players_by_peer.values():
			if is_instance_valid(pl) and spos.distance_to(pl.global_position) < 48.0:
				spos = r.world_center() + (spos - pl.global_position).normalized() * 58.0
				spos.x = clampf(spos.x, inner.position.x, inner.end.x)
				spos.y = clampf(spos.y, inner.position.y, inner.end.y)

		var make_elite := (elites_spawned < max_elites and _floor_rng.randf() < elite_chance)
		if make_elite:
			elites_spawned += 1
		VfxSpawner.spawn_anim(effects_container, "spawn_alert", spos + Vector2(0, -24), 0.0, Color("#FBBF24") if make_elite else Color.WHITE, 1.05 if make_elite else 0.9)
		_spawn_enemy_entity(eid, spos, r.id, r.inner_rect(), make_elite, false)

func _spawn_boss_in_room(r: DungeonGenerator.RoomNode) -> void:
	room_alive_enemies[r.id] = []
	var pos := r.world_center() + Vector2(0, -16)
	VfxSpawner.spawn_anim(effects_container, "spawn_alert", pos + Vector2(0, -24), 0.0, Color("#FF2A4B"), 1.5)
	_spawn_enemy_entity(biome.boss_id, pos, r.id, r.inner_rect(), false, false)

func _spawn_enemy_entity(eid: String, pos: Vector2, room_id: int, bounds: Rect2, is_elite: bool = false, is_summoned: bool = false) -> EnemyController:
	var nid := _next_enemy_net_id
	_next_enemy_net_id += 1
	var enemy := EnemyController.new()
	enemy.setup(nid, eid, pos, bounds, projectiles_container, self, is_elite, is_summoned)
	enemy.enemy_died.connect(_on_enemy_died.bind(room_id))
	enemies_container.add_child(enemy)
	if not room_alive_enemies.has(room_id):
		room_alive_enemies[room_id] = []
	room_alive_enemies[room_id].append(enemy)
	if NetworkManager.is_multiplayer_active() and NetworkManager.is_host():
		_rpc_spawn_enemy_client.rpc(nid, eid, pos, is_elite)
	return enemy

func spawn_minion_near(eid: String, pos: Vector2, bounds: Rect2) -> void:
	if not NetworkManager.is_host() or active_combat_room_id == -1:
		return
	VfxSpawner.spawn_anim(effects_container, "spawn_alert", pos + Vector2(0, -24), 0.0, Color.WHITE, 0.8)
	_spawn_enemy_entity(eid, pos, active_combat_room_id, bounds, false, true)

func _on_enemy_died(enemy: EnemyController, room_id: int) -> void:
	if not NetworkManager.is_host():
		return
	var ed := enemy.data
	if ed != null and not enemy.is_summoned_minion:
		var coins := 0
		if ed.is_boss or enemy.is_elite or randf() <= ed.coin_drop_chance:
			coins = randi_range(ed.coin_min, ed.coin_max)
			if enemy.is_elite:
				coins += 3
		if coins > 0:
			var drops := mini(coins, 6)
			var bval := maxi(1, int(coins / maxi(1, drops)))
			var rem := coins - bval * drops
			for ci in drops:
				var p := WorldItems.MagneticPickup.new()
				p.setup("coin", bval + (1 if ci < rem else 0), enemy.global_position)
				pickups_container.add_child(p)

		var orbs := ed.energy_orbs + (1 if enemy.is_elite else 0)
		for _o in orbs:
			var orb := WorldItems.MagneticPickup.new()
			orb.setup("energy", 1, enemy.global_position)
			pickups_container.add_child(orb)

		if ed.crystal_reward > 0:
			var cr := WorldItems.MagneticPickup.new()
			cr.setup("crystal", ed.crystal_reward, enemy.global_position)
			pickups_container.add_child(cr)

		# Elite enemies have a 14% chance to drop a weapon directly on the battlefield!
		if enemy.is_elite and _floor_rng.randf() < 0.14:
			var wdrop := ContentDB.pick_random_weapon(_floor_rng, GameManager.world_idx, 1, [], 4)
			var wp := WeaponPickup.new()
			wp.setup(randi(), wdrop.id, enemy.global_position)
			pickups_container.add_child(wp)

	var alive: Array = room_alive_enemies.get(room_id, [])
	alive.erase(enemy)
	var remaining := 0
	for a in alive:
		if is_instance_valid(a) and not a.health.is_dead:
			remaining += 1

	if remaining == 0:
		var r: DungeonGenerator.RoomNode = rooms_by_id.get(room_id)
		if r == null:
			return
		var waves_rem := int(room_waves_left.get(room_id, 0))
		if r.type in ["COMBAT", "CHALLENGE"] and waves_rem > 0:
			var is_chal := (r.type == "CHALLENGE")
			get_tree().create_timer(0.65).timeout.connect(func() -> void:
				if is_instance_valid(self) and active_combat_room_id == room_id:
					_spawn_next_wave(r, is_chal)
			)
		else:
			_clear_room(r)

func _clear_room(r: DungeonGenerator.RoomNode) -> void:
	r.cleared = true
	active_combat_room_id = -1
	_set_room_doors_locked(r.id, false)
	AudioManager.play_sfx("room_clear", 0.03, 0.0)
	EventBus.room_cleared.emit(r.id)

	# Reveal any connected SECRET room on minimap when adjacent room is cleared!
	for nid in r.neighbors:
		var nb: DungeonGenerator.RoomNode = rooms_by_id.get(nid)
		if nb != null and nb.type == "SECRET":
			nb.secret_revealed = true
	_emit_minimap()

	if NetworkManager.is_multiplayer_active():
		_rpc_room_state.rpc(r.id, "CLEARED")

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
	elif r.type == "CHALLENGE":
		var gchest := WorldItems.ChestEntity.new()
		gchest.setup(r.world_center() + Vector2(0, 22), "gold", _floor_rng.randi())
		pickups_container.add_child(gchest)
	elif _floor_rng.randf() < 0.42:
		var chest := WorldItems.ChestEntity.new()
		chest.setup(r.world_center(), "wood" if _floor_rng.randf() < 0.72 else "blue", _floor_rng.randi())
		pickups_container.add_child(chest)

# --- Portal, Buff Selection, Campaign Victory & Post-Boss Endless Loop ---
func _on_portal_entered() -> void:
	if _transitioning or not NetworkManager.is_host():
		return
	_transitioning = true

	if GameManager.is_final_campaign_stage():
		_trigger_run_end(true)
		return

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

func continue_endless_from_summary() -> void:
	if not NetworkManager.is_host():
		return
	var states: Dictionary = {}
	for pid in players_by_peer.keys():
		var pl: PlayerController = players_by_peer[pid]
		if is_instance_valid(pl):
			states[pid] = pl.export_run_state()
	GameManager.saved_player_states = states
	GameManager.continue_into_endless_loop()
	if NetworkManager.is_multiplayer_active():
		_rpc_load_next_floor.rpc(GameManager.world_idx, GameManager.floor_idx, GameManager.loop_cycle, GameManager.run_coins, states)
	else:
		_load_current_floor()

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
		_rpc_load_next_floor.rpc(GameManager.world_idx, GameManager.floor_idx, GameManager.loop_cycle, GameManager.run_coins, states)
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
		if r.type == "SECRET":
			show_room = r.visited or r.secret_revealed
		elif not show_room:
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
func _rpc_spawn_enemy_client(nid: int, eid: String, pos: Vector2, is_elite: bool) -> void:
	if NetworkManager.is_host():
		return
	VfxSpawner.spawn_anim(effects_container, "spawn_alert", pos + Vector2(0, -24), 0.0, Color("#FBBF24") if is_elite else Color.WHITE, 0.95)
	var enemy := EnemyController.new()
	enemy.setup(nid, eid, pos, Rect2(), projectiles_container, self, is_elite, false)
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
func _rpc_load_next_floor(w: int, f: int, cycle: int, coins: int, states: Dictionary) -> void:
	GameManager.world_idx = w
	GameManager.floor_idx = f
	GameManager.loop_cycle = cycle
	GameManager.run_active = true
	GameManager.run_coins = coins
	GameManager.saved_player_states = states
	get_tree().paused = false
	_load_current_floor()

@rpc("authority", "call_local", "reliable")
func _rpc_finish_run(victory: bool) -> void:
	GameManager.finish_run(victory)

class _RoomDecorLayer extends Node2D:
	var rooms: Array = []
	var floor_cells: Dictionary = {}
	var accent_col: Color = Color("#8B5CF6")

	func _draw() -> void:
		var ts := float(DungeonGenerator.TILE_SIZE)
		var shadow_n := Color(0.04, 0.03, 0.08, 0.36)
		var shadow_w := Color(0.04, 0.03, 0.08, 0.22)

		for cell_var in floor_cells.keys():
			var cell := cell_var as Vector2i
			var px := Vector2(cell.x * ts, cell.y * ts)
			if not floor_cells.has(cell + Vector2i(0, -1)):
				draw_rect(Rect2(px, Vector2(ts, 5.0)), shadow_n, true)
			if not floor_cells.has(cell + Vector2i(-1, 0)):
				draw_rect(Rect2(px, Vector2(4.0, ts)), shadow_w, true)

		for r_var in rooms:
			var r := r_var as DungeonGenerator.RoomNode
			var c := r.world_center()
			match r.type:
				"START":
					draw_arc(c, 22.0, 0.0, TAU, 24, Color(accent_col.r, accent_col.g, accent_col.b, 0.28), 1.5)
					draw_arc(c, 14.0, 0.0, TAU, 20, Color(accent_col.r, accent_col.g, accent_col.b, 0.20), 1.0)
				"SHOP":
					var rug := Rect2(c - Vector2(78, 14), Vector2(156, 36))
					draw_rect(rug, Color(0.45, 0.11, 0.16, 0.65), true)
					draw_rect(rug.grow(-2.0), Color(0.95, 0.72, 0.18, 0.55), false, 1.0)
				"TREASURE", "SECRET":
					var tr := Rect2(c - Vector2(22, 16), Vector2(44, 32))
					draw_rect(tr, Color(0.14, 0.22, 0.45, 0.55), true)
					draw_rect(tr.grow(-2.0), Color(0.98, 0.78, 0.22, 0.60), false, 1.0)
				"CHALLENGE":
					draw_arc(c, 32.0, 0.0, TAU, 24, Color(0.95, 0.18, 0.30, 0.35), 1.8)
				"BOSS":
					draw_arc(c, 46.0, 0.0, TAU, 32, Color(0.90, 0.18, 0.28, 0.28), 2.0)
					draw_arc(c, 30.0, 0.0, TAU, 24, Color(0.90, 0.18, 0.28, 0.18), 1.0)
