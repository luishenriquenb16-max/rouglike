class_name SkillExecutor
extends RefCounted
## Executes all 12 active character skills authoritatively on the Host and spawns synchronized effects.

static func execute(player: Node2D, skill: SkillData, aim_dir: Vector2, world_parent: Node) -> void:
	if player == null or skill == null or world_parent == null:
		return
	var peer_id: int = int(player.get("peer_id"))
	var stats: StatModifierComponent = player.get("stats")
	var dmg_mult := stats.damage_mult if stats != null else 1.0
	var elem_mult := stats.elemental_damage_mult if stats != null else 1.0
	var base_dmg := int(round(float(skill.damage) * dmg_mult))

	AudioManager.play_sfx(skill.sfx_name, 0.06, -1.0)
	VfxSpawner.spawn_anim(world_parent, "magic_cast", player.global_position, 0.0, skill.accent_color, 1.1)

	# Perpetual Font synergy: casting skill restores 15% max energy
	if stats != null and stats.syn_perpetual_font:
		var hc: HealthComponent = player.get("health")
		if hc != null:
			var gain := maxi(10, int(round(float(hc.max_energy) * 0.15)))
			hc.restore_energy(gain)
			EventBus.floating_text.emit(player.global_position, "+%d EN" % gain, Color("#38BDF8"))

	match skill.behavior:
		SkillData.SkillBehavior.SEISMIC_RUSH:
			player.call("start_seismic_rush", aim_dir, base_dmg, skill.duration)

		SkillData.SkillBehavior.VOLCANIC_RUPTURE:
			VfxSpawner.spawn_anim(world_parent, "explosion", player.global_position, 0.0, Color("#F97316"), 2.1, true)
			EventBus.camera_shake_requested.emit(5.5, 0.25)
			for e in player.get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e is Node2D and (e as Node2D).global_position.distance_to(player.global_position) <= skill.radius:
					if e.has_method("apply_hit"):
						e.call("apply_hit", {
							"damage": base_dmg,
							"is_crit": false,
							"knockback": ((e as Node2D).global_position - player.global_position).normalized() * 210.0,
							"element": WeaponData.ElementType.FIRE,
							"elemental_mult": elem_mult,
							"attacker_peer_id": peer_id,
						})
			for prop in player.get_tree().get_nodes_in_group("destructibles"):
				if is_instance_valid(prop) and prop is Node2D and (prop as Node2D).global_position.distance_to(player.global_position) <= skill.radius:
					if prop.has_method("take_prop_damage"):
						prop.call("take_prop_damage", base_dmg * 2, player.global_position)

		SkillData.SkillBehavior.PIERCING_BARRAGE:
			for i in 5:
				var off := deg_to_rad(-16.0 + float(i) * 8.0)
				var d := aim_dir.rotated(off)
				var p := Projectile.new()
				p.configure({
					"player_owned": true,
					"owner_peer_id": peer_id,
					"pos": player.global_position + d * 10.0,
					"dir": d,
					"speed": 520.0,
					"damage": base_dmg,
					"is_crit": false,
					"range": 380.0,
					"pierce": 2,
					"bounces": 1 + (stats.extra_bounces if stats != null else 0),
					"applies_mark": true,
					"sprite": "res://assets/projectiles/sniper_beam.png",
					"color": Color("#22D3EE"),
				})
				world_parent.add_child(p)

		SkillData.SkillBehavior.ORBITAL_SNIPE:
			var end_pt := player.global_position + aim_dir * skill.radius
			VfxSpawner.spawn_laser_beam(world_parent, PackedVector2Array([player.global_position + aim_dir * 8.0, end_pt]), Color("#38BDF8"), 6.0, 0.28)
			EventBus.camera_shake_requested.emit(4.5, 0.18)
			for e in player.get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e is Node2D:
					var closest := Geometry2D.get_closest_point_to_segment((e as Node2D).global_position, player.global_position, end_pt)
					if closest.distance_to((e as Node2D).global_position) <= 18.0 and e.has_method("apply_hit"):
						e.call("apply_hit", {
							"damage": int(round(float(base_dmg) * 1.5)),
							"is_crit": true,
							"knockback": aim_dir * 160.0,
							"applies_mark": true,
							"attacker_peer_id": peer_id,
						})

		SkillData.SkillBehavior.FROST_NOVA:
			VfxSpawner.spawn_anim(world_parent, "ice_nova", player.global_position, 0.0, Color("#7DD3FC"), 3.2, true)
			EventBus.camera_shake_requested.emit(3.5, 0.18)
			for e in player.get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e is Node2D and (e as Node2D).global_position.distance_to(player.global_position) <= skill.radius:
					if e.has_method("apply_hit"):
						e.call("apply_hit", {
							"damage": int(round(float(base_dmg) * elem_mult)),
							"is_crit": false,
							"knockback": ((e as Node2D).global_position - player.global_position).normalized() * 90.0,
							"element": WeaponData.ElementType.ICE,
							"elemental_mult": elem_mult,
							"attacker_peer_id": peer_id,
						})

		SkillData.SkillBehavior.STELLAR_ORBS:
			var old_orbs: Node = player.get("active_stellar_orbs")
			if is_instance_valid(old_orbs):
				old_orbs.queue_free()
			var ctrl := SummonEntities.StellarOrbController.new()
			ctrl.follow_player = player
			ctrl.owner_peer_id = peer_id
			ctrl.lifetime = skill.duration
			ctrl.orb_count = 3
			world_parent.add_child(ctrl)
			player.set("active_stellar_orbs", ctrl)

		SkillData.SkillBehavior.SHADOW_VEIL:
			player.call("activate_shadow_veil", skill.duration)
			VfxSpawner.spawn_anim(world_parent, "teleport_fx", player.global_position, 0.0, Color("#C084FC"), 1.2)

		SkillData.SkillBehavior.DIMENSIONAL_BLINK:
			var origin := player.global_position
			VfxSpawner.spawn_anim(world_parent, "teleport_fx", origin, 0.0, Color("#A855F7"), 1.2)
			var space := player.get_world_2d().direct_space_state
			var dest := origin + aim_dir * skill.radius
			var q := PhysicsRayQueryParameters2D.create(origin, dest, (1 << 0) | (1 << 1))
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				dest = Vector2(hit["position"]) - aim_dir * 10.0
			player.global_position = dest
			VfxSpawner.spawn_anim(world_parent, "teleport_fx", dest, 0.0, Color("#E9D5FF"), 1.3, true)
			# Arrival slash
			var sl := MeleeSlash.new()
			sl.configure({
				"owner_peer_id": peer_id,
				"pos": dest,
				"dir": aim_dir,
				"reach": 52.0,
				"arc_deg": 360.0,
				"damage": base_dmg,
				"is_crit": true,
				"knockback": 120.0,
				"cut_bullets": true,
				"color": Color("#C084FC"),
			})
			world_parent.add_child(sl)

		SkillData.SkillBehavior.AUTO_TURRET:
			# Cap at 2 turrets per owner
			var existing: Array[Node] = []
			for s in player.get_tree().get_nodes_in_group("player_summons"):
				if s is SummonEntities.TurretSummon and s.owner_peer_id == peer_id:
					existing.append(s)
			if existing.size() >= 2:
				existing[0].queue_free()
			var turret := SummonEntities.TurretSummon.new()
			turret.owner_peer_id = peer_id
			turret.global_position = player.global_position + aim_dir * 18.0
			turret.lifetime = skill.duration
			turret.damage = maxi(5, int(round(float(skill.damage) * dmg_mult)))
			world_parent.add_child(turret)

		SkillData.SkillBehavior.SENTINEL_DRONE:
			var drone := SummonEntities.DroneSummon.new()
			drone.owner_peer_id = peer_id
			drone.global_position = player.global_position + Vector2(14, -10)
			drone.lifetime = skill.duration
			drone.damage = maxi(6, int(round(float(skill.damage) * dmg_mult)))
			world_parent.add_child(drone)

		SkillData.SkillBehavior.SANCTUARY_DOME:
			var dome := SummonEntities.SanctuaryDome.new()
			dome.follow_target = player
			dome.radius = skill.radius
			dome.lifetime = skill.duration
			world_parent.add_child(dome)

		SkillData.SkillBehavior.VITAL_SANCTUARY:
			var zone := SummonEntities.VitalSanctuaryZone.new()
			zone.global_position = player.global_position
			zone.radius = skill.radius
			zone.lifetime = skill.duration
			world_parent.add_child(zone)
			VfxSpawner.spawn_anim(world_parent, "heal_pulse", player.global_position, 0.0, Color("#4ADE80"), 2.4, true)
