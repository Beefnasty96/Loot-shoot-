extends SceneTree
## Generated banks: 1-3 storeys, old (portico, plinth, two-storey hall) and
## modern (vestibule tower, drive-up) both come up, every bank has its teller
## line, its vault (round door, safe-deposit walls) and offices, every room can
## be walked to from the parking lot, 5-14 occupants, you start in the lot
## where nobody can see you, the same seed rebuilds the same bank, the portico
## steps and the stairs climb.
## Run: godot --headless --fixed-fps 60 -s tools/tests/bank_gen_test.gd

const SCENE := "res://scenes/bank.tscn"
const SEEDS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]

var f := 0
var fails := 0
var rs
var idx := -1
var phase := "seeds"
var wait := 0
var first_plan := ""
var floors_seen := {}
var styles := {}
var drives := 0
var atriums := 0
var classic_seed := 0
var stair_seed := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _plan_text(level) -> String:
	var out := ""
	for r in level.plan:
		out += "%s %.3f %.3f %.3f %.3f|" % [r.name, r.x0, r.z0, r.x1, r.z1]
	return out


func _load(seed_v: int, enemies := true) -> void:
	if rs:
		rs.free()
	rs = load(SCENE).instantiate()
	rs.layout_seed = seed_v
	rs.want_plan = "block"          # (the other plans: layouts_test)
	rs.spawn_enemies = enemies
	root.add_child(rs)
	wait = 0


func _initialize() -> void:
	_next_seed()


func _next_seed() -> void:
	idx += 1
	if idx < SEEDS.size():
		_load(SEEDS[idx])


func _pieces(fn: String, kind := "") -> Array:
	return rs.furniture_log.filter(func(e): return e.fn == fn and (kind == "" or e.room.kind == kind))


func _check_layout() -> void:
	var s: int = SEEDS[idx]
	var tag := "#%d %s" % [s, rs.summary]
	floors_seen[rs.floors] = true
	styles["classic" if rs.classic else "modern"] = true
	if rs.drive_lanes > 0:
		drives += 1
	if rs.atrium:
		atriums += 1
	if rs.classic and classic_seed == 0:
		classic_seed = s
	if rs.floors >= 2 and stair_seed == 0:
		stair_seed = s
	check(rs.floors >= 1 and rs.floors <= 3, "%s: %d storeys" % [tag, rs.floors])
	var len_x: float = rs.X1 - rs.X0
	check(len_x >= 18.0 and len_x <= 42.0, "%s: %.0f ft long (%.1f m)" % [tag, len_x / 0.3048, len_x])
	var kinds := {}
	for r in rs.plan:
		kinds[r.kind] = kinds.get(r.kind, 0) + 1
	for k in ["lobby", "vault", "teller_work", "manager", "restroom", "corridor"]:
		check(kinds.has(k), "%s: has a %s" % [tag, k])
	check(kinds.get("lobby", 0) == 1 and kinds.get("vault", 0) == 1, "%s: one banking hall, one vault" % tag)
	check(_pieces("teller_counter", "lobby").size() >= 1, "%s: a teller line across the hall" % tag)
	check(_pieces("sdb_wall", "vault").size() >= 2, "%s: safe-deposit boxes round the vault (%d walls)" % [tag, _pieces("sdb_wall", "vault").size()])
	var vault_r = rs.plan.filter(func(r): return r.kind == "vault")[0]
	var open_ok: bool = vault_r.openings.any(func(o): return o.kind == "open")
	check(open_ok, "%s: the vault's round door stands open" % tag)
	if rs.classic:
		check(rs.ground_y < -0.5 and rs.entry.y == 0.0, "%s: the old bank stands on its plinth (grade %.2f m)" % [tag, rs.ground_y])
		check(rs.floors < 2 or rs.atrium, "%s: its banking hall is two storeys tall" % tag)
	else:
		check(kinds.has("vestibule"), "%s: a glass vestibule at the doors" % tag)
	if rs.drive_lanes > 0:
		check(kinds.has("drive_teller") and not rs.drive_window.is_empty(), "%s: the drive-up teller's window on the %d-lane canopy" % [tag, rs.drive_lanes])
	var n: int = rs.enemies.size()
	check(n >= 5 and n <= 14, "%s: %d occupants" % [tag, n])
	var clash := ""
	for i in rs.plan.size():
		for j in range(i + 1, rs.plan.size()):
			var a = rs.plan[i]
			var b = rs.plan[j]
			var fa: int = a.floor
			var fb: int = b.floor
			if fa + a.nb <= fb or fb + b.nb <= fa:
				continue
			if minf(a.x1, b.x1) - maxf(a.x0, b.x0) > 0.05 and minf(a.z1, b.z1) - maxf(a.z0, b.z0) > 0.05:
				clash = "%s / %s" % [a.name, b.name]
	check(clash == "", "%s: no two rooms overlap %s" % [tag, clash])
	var pp: Vector3 = rs.player.global_position
	var seers := 0
	for e in rs.enemies:
		if rs.seen_by(e, pp - Vector3(0, 0.05, 0)):
			seers += 1
	check(pp.z > rs.lot_z - 0.5 and seers == 0, "%s: you start in the parking lot where nobody can see you (%.1f, %.1f; seen by %d)" % [tag, pp.x, pp.z, seers])
	var map: RID = rs.get_world_3d().navigation_map
	var lot := Vector3(rs.entry.x, rs.ground_y, rs.lot_z + 1.0)
	var bad: Array = []
	for name in rs.rooms:
		var target: Vector3 = rs.rooms[name]
		var path: PackedVector3Array = _path(map, lot, target)
		var end: Vector3 = path[path.size() - 1] if path.size() > 0 else Vector3(INF, INF, INF)
		if Vector2(end.x - target.x, end.z - target.z).length() > 0.6 or absf(end.y - target.y) > 0.6:
			bad.append(name)
	check(bad.is_empty(), "%s: all %d rooms can be walked to from the lot %s" % [tag, rs.rooms.size(), "" if bad.is_empty() else str(bad)])
	var stuck := 0
	for e in rs.enemies:
		var cp: Vector3 = NavigationServer3D.map_get_closest_point(map, e.global_position)
		if Vector2(cp.x - e.global_position.x, cp.z - e.global_position.z).length() > 0.4 or absf(cp.y - e.global_position.y) > 0.5:
			stuck += 1
	check(stuck == 0, "%s: every occupant starts on walkable floor (%d off)" % [tag, stuck])
	for e in rs.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED


func _path(map: RID, a: Vector3, b: Vector3) -> PackedVector3Array:
	var q := NavigationPathQueryParameters3D.new()
	q.map = map
	q.start_position = a
	q.target_position = b
	q.path_search_max_polygons = 0
	var res := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, res)
	return res.path


func _nav_ready() -> bool:
	var map: RID = rs.get_world_3d().navigation_map
	var lot := Vector3(rs.entry.x, rs.ground_y, rs.lot_z + 1.0)
	return NavigationServer3D.map_get_closest_point(map, lot).distance_to(lot) < 1.0


func _process(_d: float) -> bool:
	f += 1
	wait += 1
	match phase:
		"seeds":
			# A big navmesh takes the server a while to take in: wait till the lot is on it.
			if wait >= 30 and (_nav_ready() or wait >= 900):
				_check_layout()
				_next_seed()
				if idx >= SEEDS.size():
					check(floors_seen.has(1) and floors_seen.has(2) and floors_seen.has(3), "one, two and three storeys all come up (%s)" % str(floors_seen.keys()))
					check(styles.has("classic") and styles.has("modern"), "old and modern banks both come up")
					check(drives >= 3, "most modern banks have a drive-up (%d of %d banks)" % [drives, SEEDS.size()])
					check(atriums >= 1, "some banking halls are two storeys with a gallery (%d)" % atriums)
					phase = "same"
					_load(SEEDS[0], false)
		"same":
			if wait == 3:
				first_plan = _plan_text(rs)
				_load(SEEDS[0], false)
				phase = "same_b"
		"same_b":
			if wait == 3:
				check(_plan_text(rs) == first_plan, "the same seed rebuilds the same bank")
				_load(SEEDS[1], false)
				phase = "same_c"
		"same_c":
			if wait == 3:
				check(_plan_text(rs) != first_plan, "a different seed makes a different bank")
				phase = "portico"
				_load(classic_seed, false)
		"portico":
			if wait == 3:
				var p = rs.player
				p.global_position = Vector3(rs.entry.x + 1.2, rs.ground_y + 0.1, rs.Z1 + rs.PORTICO_D + 1.9)
				p.rotation.y = 0.0
				p.velocity = Vector3.ZERO
				Input.action_press("move_forward")
			if wait == 3 + 240:
				Input.action_release("move_forward")
				var y: float = rs.player.global_position.y
				check(y > -0.1, "you can walk up the portico steps onto the plinth (y %.2f m)" % y)
				phase = "stairs"
				_load(stair_seed, false)
		"stairs":
			if wait == 3:
				var st = null
				for r in rs.plan:
					if r.kind == "stair" and r.floor == 0:
						st = r
						break
				var g: Dictionary = rs._stair_geo(st)
				var west: bool = (st.end < 0.0) != rs._mirror
				var a0: float = g.xa0 if west else g.xb1 - rs.LANE
				var p = rs.player
				p.global_position = Vector3(a0 + rs.LANE / 2.0, 0.1, g.zf + 0.8)
				p.rotation.y = 0.0
				p.velocity = Vector3.ZERO
				Input.action_press("move_forward")
			if wait == 3 + 150:
				Input.action_release("move_forward")
				var y: float = rs.player.global_position.y
				check(y > rs.SH / 2.0 - 0.3, "you can walk up the stairs to the half landing (y %.2f m)" % y)
				print("%d failure(s)" % fails)
				quit(1 if fails else 0)
	return false
