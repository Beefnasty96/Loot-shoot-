extends SceneTree
## Generated malls: one and two levels, all three kinds of building, the third
## anchor and side entrances all come up; every mall has its anchors, its center
## court and main entrance, the food court with its counters, stores that each
## open onto the concourse (or a walkway upstairs), service corridors, and on two
## levels the escalators and stairs; every room can be walked to from the parking
## lot, 8-18 occupants, you start in the lot where nobody can see you, the same
## seed rebuilds the same mall, a different seed makes a different one, and you
## can ride an escalator up to the walkways.
## Run: godot --headless --fixed-fps 60 -s tools/tests/mall_gen_test.gd

const SCENE := "res://scenes/mall.tscn"
const SEEDS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]

var fails := 0
var rs
var idx := -1
var phase := "seeds"
var wait := 0
var first_plan := ""
var styles := {}
var levels := {}
var anchor3s := 0
var side_entries := 0
var esc_seed := 0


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


func _path(map: RID, a: Vector3, b: Vector3) -> PackedVector3Array:
	var q := NavigationPathQueryParameters3D.new()
	q.map = map
	q.start_position = a
	q.target_position = b
	q.path_search_max_polygons = 0
	var res := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, res)
	return res.path


func _check_layout() -> void:
	var s: int = SEEDS[idx]
	var tag := "#%d %s" % [s, rs.summary]
	styles[rs.style] = true
	levels[rs.floors] = true
	if rs.anchor3:
		anchor3s += 1
	if rs.floors == 2 and esc_seed == 0:
		esc_seed = s
	var kinds := {}
	for r in rs.plan:
		kinds[r.kind] = kinds.get(r.kind, 0) + 1
		if r.kind == "entrance" and r.get("side", false):
			side_entries += 1
	var len_x: float = rs._bounds.size.x
	check(len_x >= 100.0 and len_x <= 260.0, "%s: %.0f ft long" % [tag, len_x / 0.3048])
	for k in ["concourse", "court", "entrance", "store", "food_court", "service", "restroom"]:
		check(kinds.has(k), "%s: has a %s" % [tag, k])
	var ground_anchors: Array = rs.anchors.filter(func(a): return a.floor == 0)
	# (The anchor at the end of a T is one tall room, whatever the mall's levels.)
	var want_all: int = 2 * rs.floors + (1 if not rs.tee.is_empty() else (rs.floors if rs.anchor3 else 0))
	check(ground_anchors.size() == (3 if rs.anchor3 else 2) and rs.anchors.size() == want_all, "%s: %d anchors, %d floor(s) each" % [tag, ground_anchors.size(), rs.floors])
	var bad: Array = []
	for st in rs.stores:
		var side: String = rs._store_front(st)      # (a store down a T faces across it)
		if not st.openings.any(func(o): return o.side == side and o.kind in ["door", "open"]):
			bad.append(st.name)
	check(bad.is_empty() and rs.stores.size() >= 10, "%s: all %d stores open onto the concourse %s" % [tag, rs.stores.size(), str(bad)])
	var counters: int = _pieces("food_counter", "food_court").size()
	check(counters >= 3, "%s: %d counters in the food court" % [tag, counters])
	check(_pieces("cash_wrap").size() + _pieces("food_counter").size() >= rs.stores.size() / 2, "%s: stores are stocked (%d cash wraps)" % [tag, _pieces("cash_wrap").size()])
	if rs.floors == 2:
		check(rs.escalators.size() == 2 and kinds.get("stair", 0) >= 4 and kinds.get("walk", 0) >= 6 and kinds.get("void", 0) >= 3, "%s: escalators, stairs, walkways round the void" % tag)
	var n: int = rs.enemies.size()
	check(n >= 8 and n <= 18, "%s: %d occupants" % [tag, n])
	var clash := ""
	for i in rs.plan.size():
		for j in range(i + 1, rs.plan.size()):
			var a = rs.plan[i]
			var b = rs.plan[j]
			if a.floor + a.nb <= b.floor or b.floor + b.nb <= a.floor:
				continue
			if minf(a.x1, b.x1) - maxf(a.x0, b.x0) > 0.05 and minf(a.z1, b.z1) - maxf(a.z0, b.z0) > 0.05:
				clash = "%s / %s" % [a.name, b.name]
	check(clash == "", "%s: no two rooms overlap %s" % [tag, clash])
	var pp: Vector3 = rs.player.global_position
	var seers := 0
	for e in rs.enemies:
		if rs.seen_by(e, pp - Vector3(0, 0.05, 0)):
			seers += 1
	check(pp.z > rs.lot_z - 0.5 and seers == 0, "%s: you start in the parking lot where nobody can see you (seen by %d)" % [tag, seers])
	var map: RID = rs.get_world_3d().navigation_map
	var lot := Vector3(rs.entry.x, 0.0, rs.lot_z + 1.0)
	var unreached: Array = []
	for name in rs.rooms:
		var target: Vector3 = rs.rooms[name]
		var path: PackedVector3Array = _path(map, lot, target)
		var end: Vector3 = path[path.size() - 1] if path.size() > 0 else Vector3(INF, INF, INF)
		if Vector2(end.x - target.x, end.z - target.z).length() > 0.6 or absf(end.y - target.y) > 0.6:
			unreached.append(name)
	check(unreached.is_empty(), "%s: all %d rooms can be walked to from the lot %s" % [tag, rs.rooms.size(), "" if unreached.is_empty() else str(unreached)])
	var stuck := 0
	for e in rs.enemies:
		var cp: Vector3 = NavigationServer3D.map_get_closest_point(map, e.global_position)
		if Vector2(cp.x - e.global_position.x, cp.z - e.global_position.z).length() > 0.4 or absf(cp.y - e.global_position.y) > 0.5:
			stuck += 1
	check(stuck == 0, "%s: every occupant starts on walkable floor (%d off)" % [tag, stuck])
	for e in rs.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED


func _process(_d: float) -> bool:
	wait += 1
	match phase:
		"seeds":
			if not rs.is_loaded:
				wait = 0
			# Big navmeshes join the map a few frames after they're baked: wait for it.
			if wait >= 30 and wait < 400:
				var m: RID = rs.get_world_3d().navigation_map
				var p: Vector3 = rs.player.global_position
				if NavigationServer3D.map_get_closest_point(m, p).distance_to(p) > 1.0:
					return false
				wait = 400
			if wait == 401:
				_check_layout()
				_next_seed()
				if idx >= SEEDS.size():
					check(styles.size() == 3, "classic, modern and stucco malls all come up (%s)" % str(styles.keys()))
					check(levels.has(1) and levels.has(2), "one- and two-level malls both come up")
					check(anchor3s >= 1, "some malls have a third anchor behind the court (%d)" % anchor3s)
					check(side_entries >= 1, "some malls have side entrances off the lot (%d)" % side_entries)
					phase = "same"
					_load(SEEDS[0], false)
		"same":
			if wait == 3:
				first_plan = _plan_text(rs)
				_load(SEEDS[0], false)
				phase = "same_b"
		"same_b":
			if wait == 3:
				check(_plan_text(rs) == first_plan, "the same seed rebuilds the same mall")
				_load(SEEDS[1], false)
				phase = "same_c"
		"same_c":
			if wait == 3:
				check(_plan_text(rs) != first_plan, "a different seed makes a different mall")
				phase = "esc"
				_load(esc_seed, false)
		"esc":
			if wait == 3:
				var e: Dictionary = rs.escalators[0]
				var p = rs.player
				p.global_position = Vector3(e.x0 - 1.5, 0.1, e.z)
				p.rotation.y = -PI / 2.0
				p.velocity = Vector3.ZERO
				Input.action_press("move_forward")
			if wait == 3 + 300:
				Input.action_release("move_forward")
				var y: float = rs.player.global_position.y
				check(y > rs.SH - 0.3, "you can ride the escalator up to the walkways (y %.2f m)" % y)
				print("%d failure(s)" % fails)
				quit(1 if fails else 0)
	return false
