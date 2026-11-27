extends Node
## Global signal hub decoupling gameplay, UI, audio, and multiplayer systems.

# Player & Combat signals
signal player_spawned(peer_id: int, player_node: Node)
signal player_stats_changed(peer_id: int, stats: Dictionary)
signal player_weapon_changed(peer_id: int, active_index: int, weapons: Array, ammo: Array)
signal player_skill_cooldown(peer_id: int, remaining: float, total: float)
signal player_downed_changed(peer_id: int, is_downed: bool, revive_progress: float)
signal damage_dealt(world_pos: Vector2, amount: int, is_crit: bool, color: Color)
signal floating_text(world_pos: Vector2, text: String, color: Color)
signal camera_shake_requested(intensity: float, duration: float)

# Room, Dungeon & Boss signals
signal room_entered(room_id: int, room_type: String)
signal room_locked(room_id: int)
signal room_cleared(room_id: int)
signal boss_started(boss_name: String, max_hp: int)
signal boss_hp_changed(current_hp: int, max_hp: int, phase: int)
signal boss_defeated(boss_name: String)
signal floor_changed(world_idx: int, floor_idx: int, biome_name: String)
signal minimap_updated(map_data: Dictionary)
signal portal_activated()

# Economy, Buffs & Interaction signals
signal coins_changed(total_coins: int)
signal crystals_changed(total_crystals: int)
signal interact_prompt_changed(visible: bool, text: String, detail: String, accent: Color)
signal buff_selection_requested(options: Array)
signal buff_applied(peer_id: int, buff_id: String)
signal synergy_activated(peer_id: int, synergy_name: String, desc: String)
signal run_ended(victory: bool, summary: Dictionary)

# Multiplayer LAN signals
signal lan_rooms_updated(rooms: Array)
signal lobby_roster_updated(peers: Dictionary)
signal network_status_message(message: String, is_error: bool)
signal host_disconnected(reason: String)
signal peer_left_midgame(peer_id: int, player_name: String)
