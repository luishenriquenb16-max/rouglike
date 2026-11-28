class_name CombatDebugOverlay
extends Node2D
## Toggleable non-intrusive Combat & Hitbox Visual Debugger ([F3] or Settings/Pause).
## Renders:
## 1. Enemy sprite visual bounds (cyan box) vs Foot navigation collider (amber circle)
## 2. Anatomical Combat Hurtbox (emerald circle/rect/capsule, flashing gold on hit) + Enemy ID
## 3. Player hurtbox & active attack areas (melee arcs, spear thrusts, AoE blasts, laser rays)
## 4. Projectile swept trajectories & exact collision impact markers + Last-Hit identification.

static var enabled: bool = false
static var last_hit_summary: String = "Nenhum impacto registrado ainda"
static var _attack_shapes: Array[Dictionary] = []
static var _impact_points: Array[Dictionary] = []

static func toggle() -> bool:
	enabled = not enabled
	if not enabled:
		_attack_shapes.clear()
		_impact_points.clear()
	return enabled

static func record_attack_arc(origin: Vector2, dir: Vector2, reach: float, arc_half_rad: float, label: String = "Melee") -> void:
	if not enabled:
		return
	if _attack_shapes.size() >= 32:
		_attack_shapes.pop_front()
	_attack_shapes.append({
		"kind": "arc",
		"origin": origin,
		"dir": dir.normalized(),
		"reach": reach,
		"arc_half": arc_half_rad,
		"label": label,
		"ttl": 0.35,
	})

static func record_aoe(center: Vector2, radius: float, label: String = "AoE") -> void:
	if not enabled:
		return
	if _attack_shapes.size() >= 32:
		_attack_shapes.pop_front()
	_attack_shapes.append({
		"kind": "aoe",
		"origin": center,
		"radius": radius,
		"label": label,
		"ttl": 0.40,
	})

static func record_impact(world_pos: Vector2, target_id_str: String, dmg: int) -> void:
	last_hit_summary = "%s (-%d HP) @ (%d,%d)" % [target_id_str, dmg, int(world_pos.x), int(world_pos.y)]
	if not enabled:
		return
	if _impact_points.size() >= 40:
		_impact_points.pop_front()
	_impact_points.append({
		"pos": world_pos,
		"label": "%s -%d" % [target_id_str, dmg],
		"ttl": 0.65,
	})

func _ready() -> void:
	z_index = 95
	top_level = true

func _process(delta: float) -> void:
	visible = enabled
	if not enabled:
		return
	for i in range(_attack_shapes.size() - 1, -1, -1):
		_attack_shapes[i]["ttl"] = float(_attack_shapes[i]["ttl"]) - delta
		if float(_attack_shapes[i]["ttl"]) <= 0.0:
			_attack_shapes.remove_at(i)
	for i in range(_impact_points.size() - 1, -1, -1):
		_impact_points[i]["ttl"] = float(_impact_points[i]["ttl"]) - delta
		if float(_impact_points[i]["ttl"]) <= 0.0:
			_impact_points.remove_at(i)
	queue_redraw()

func _draw() -> void:
	if not enabled:
		return
	var th := PixelTheme.get_theme()
	var font: Font = th.default_font if th != null else null

	# 1. Draw Enemy Sprite Bounds + Foot Collider + Anatomical Combat Hurtbox
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		var en := e as Node2D
		var pos := en.global_position
		# Sprite bounding box (shows decorative margin vs actual body)
		var cell_sz := 32.0
		var spr_off := Vector2(0, -10)
		var ed: EnemyData = e.get("data") as EnemyData
		if ed != null:
			cell_sz = float(ed.sprite_cell_size)
			if ed.is_boss:
				cell_sz = 96.0 if ed.id in ["archon_core", "abyssal_sovereign"] else 64.0
				spr_off = Vector2(0, -10)
			elif cell_sz >= 48.0:
				spr_off = Vector2(0, -16)
		var spr_rect := Rect2(pos + spr_off - Vector2(cell_sz * 0.5, cell_sz * 0.5), Vector2(cell_sz, cell_sz))
		draw_rect(spr_rect, Color(0.22, 0.74, 0.97, 0.32), false, 1.0)

		# Foot navigation collider
		var foot_r := ed.collision_radius if ed != null else 6.0
		draw_arc(pos, foot_r, 0.0, TAU, 16, Color(0.98, 0.75, 0.14, 0.65), 1.0)

		# Anatomical Combat Hurtbox
		var h_center := pos + (ed.hurtbox_offset if ed != null else Vector2(0, -8))
		var h_size := ed.hurtbox_size if ed != null else Vector2(16, 20)
		var h_shape := ed.hurtbox_shape if ed != null else EnemyData.HurtboxShape.CIRCLE
		var hit_flash := float(e.get("_hit_flash_t")) if e.get("_hit_flash_t") != null else 0.0
		var h_col := Color(1.0, 0.90, 0.18, 0.92) if hit_flash > 0.0 else Color(0.13, 0.90, 0.45, 0.85)
		var h_fill := Color(h_col.r, h_col.g, h_col.b, 0.18)

		if h_shape == EnemyData.HurtboxShape.CIRCLE:
			var r := h_size.x * 0.5
			draw_circle(h_center, r, h_fill)
			draw_arc(h_center, r, 0.0, TAU, 24, h_col, 1.2)
		elif h_shape == EnemyData.HurtboxShape.RECT:
			var hr := Rect2(h_center - h_size * 0.5, h_size)
			draw_rect(hr, h_fill, true)
			draw_rect(hr, h_col, false, 1.2)
		else: # CAPSULE
			var r := h_size.x * 0.5
			var hh := maxf(0.0, h_size.y * 0.5 - r)
			draw_rect(Rect2(h_center - Vector2(r, hh), Vector2(r * 2.0, hh * 2.0)), h_fill, true)
			draw_circle(h_center - Vector2(0, hh), r, h_fill)
			draw_circle(h_center + Vector2(0, hh), r, h_fill)
			draw_arc(h_center - Vector2(0, hh), r, PI, TAU, 14, h_col, 1.2)
			draw_arc(h_center + Vector2(0, hh), r, 0.0, PI, 14, h_col, 1.2)
			draw_line(h_center + Vector2(-r, -hh), h_center + Vector2(-r, hh), h_col, 1.2)
			draw_line(h_center + Vector2(r, -hh), h_center + Vector2(r, hh), h_col, 1.2)

		if font != null and ed != null:
			var tag := "%s #%d" % [ed.id, int(e.get("enemy_net_id"))]
			draw_string(font, h_center + Vector2(-24, -h_size.y * 0.5 - 3), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, h_col)

	# 2. Draw Player Hurtbox
	for pl in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(pl) and pl is Node2D:
			var ppos := (pl as Node2D).global_position
			draw_arc(ppos + Vector2(0, -5), 6.0, 0.0, TAU, 18, Color(0.22, 0.82, 1.0, 0.9), 1.2)

	# 3. Draw Active Projectiles & Trajectory Vectors
	for pr in get_tree().get_nodes_in_group("player_projectiles"):
		if is_instance_valid(pr) and pr is Projectile:
			var pj := pr as Projectile
			var col_p := Color(0.35, 0.95, 1.0, 0.85)
			draw_arc(pj.global_position, pj.hit_radius, 0.0, TAU, 12, col_p, 1.0)
			draw_line(pj.global_position - pj.direction * 14.0, pj.global_position + pj.direction * 16.0, col_p, 1.0)

	# 4. Draw Recent Melee / AoE Attack Shapes
	for sh in _attack_shapes:
		var a := clampf(float(sh["ttl"]) / 0.35, 0.0, 1.0)
		var c := Color(1.0, 0.62, 0.15, 0.80 * a)
		if String(sh["kind"]) == "arc":
			var orig: Vector2 = sh["origin"]
			var dir: Vector2 = sh["dir"]
			var reach := float(sh["reach"])
			var ah := float(sh["arc_half"])
			var a0 := dir.angle() - ah
			var a1 := dir.angle() + ah
			draw_arc(orig, reach, a0, a1, 20, c, 1.4)
			draw_line(orig, orig + Vector2.from_angle(a0) * reach, c, 1.0)
			draw_line(orig, orig + Vector2.from_angle(a1) * reach, c, 1.0)
		else:
			draw_arc(sh["origin"], float(sh["radius"]), 0.0, TAU, 24, c, 1.4)

	# 5. Draw Exact Collision Impact Points
	for imp in _impact_points:
		var a := clampf(float(imp["ttl"]) / 0.65, 0.0, 1.0)
		var ip: Vector2 = imp["pos"]
		var ic := Color(1.0, 0.22, 0.38, a)
		draw_line(ip + Vector2(-4, -4), ip + Vector2(4, 4), ic, 1.5)
		draw_line(ip + Vector2(-4, 4), ip + Vector2(4, -4), ic, 1.5)
		if font != null:
			draw_string(font, ip + Vector2(6, -4), String(imp["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color(1.0, 0.92, 0.4, a))
