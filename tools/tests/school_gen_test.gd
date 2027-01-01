extends SceneTree
## Generated schools: 1-3 storeys, 5-30 rooms, the special rooms all come up
## across seeds, every room can be walked to from the parking lot, 6-20
## occupants (more in bigger schools), you start in the lot where nobody can
## see you, the same seed rebuilds the same school, and the stairs climb.
## Run: godot --headless --fixed-fps 60 -s tools/tests/school_gen_test.gd

const SCENE := "res://scenes/school.tscn"
const SEEDS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]

var f := 0
var fails := 0
var rs
var idx := -1
var phase := "seeds"
var wait := 0
var first_plan := ""
var floors_seen := {}
var kinds_seen := {}
var counts: Array = []
var stair_seed := 0
var by_size: Array = []
var multi := 0
var fieldhouses := 0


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


func _check_layout() -> void:
	var s: int = SEEDS[idx]
	var tag := "#%d %s" % [s, rs.summary]
	floors_seen[rs.floors] = true
	if rs.has.get("fieldhouse", false):
		fieldhouses += 1
		var fh = rs.plan.filter(func(r): return r.kind == "fieldhouse")
		var gym = rs.plan.filter(func(r): return r.kind == "gym")
		check(fh.size() == 1 and gym.size() == 1, "%s: a fieldhouse past the gym" % tag)
		if fh.size() == 1:
			var hoops: Array = rs.furniture_log.filter(func(e): return e.fn == "portable_hoop" and e.room.kind == "fieldhouse")
			var bl: Array = rs.furniture_log.filter(func(e): return e.fn == "bleachers" and e.room.kind == "fieldhouse")
			check(fh[0].nb == 3 and fh[0].x1 - fh[0].x0 >= 36.0, "%s: the fieldhouse is three storeys tall and %.0f ft long" % [tag, (fh[0].x1 - fh[0].x0) / 0.3048])
			check(hoops.size() >= 2 and bl.size() >= 1, "%s: courts with portable hoops (%d) and bleachers (%d) inside the track" % [tag, hoops.size(), bl.size()])
	if rs.floors >= 2:
		multi += 1
	for r in rs.plan:
		kinds_seen[r.kind] = true
	counts.append(rs.room_total)
	by_size.append([rs.room_total, rs.enemies.size()])
	if rs.floors >= 2 and stair_seed == 0:
		stair_seed = s
	check(rs.floors >= 1 and rs.floors <= 3, "%s: %d storeys" % [tag, rs.floors])
	# Up to 30 in the block (and a fieldhouse); wings add their own rooms and the classrooms
	# that keep them apart along the back.
	var added: int = rs.plan.filter(func(r): return r.has("hall") or r.get("filler", false)).size()
	check(rs.room_total >= 5 and rs.room_total <= 30 + (1 if rs.has.get("fieldhouse", false) else 0) + added, "%s: %d rooms (%d with the wings)" % [tag, rs.room_total, added])
	var principal: Array = rs.plan.filter(func(r): return r.kind == "principal")
	check(principal.size() == 1, "%s: a principal's office" % tag)
	var bare: Array = []
	for r in rs.plan:
		var want := {classroom = 10, corridor = 1, science_lab = 3, cafeteria = 3, auditorium = 6, library = 3, restroom = 2, locker_room = 2}
		if r.kind == "classroom":            # a pod is four desks, a pair table two
			want.classroom = {rows = 10, pods = 5, pairs = 7}.get(r.get("layout", "rows"), 10)
		if want.has(r.kind) and r.items.size() < want[r.kind]:
			bare.append("%s (%d)" % [r.name, r.items.size()])
	check(bare.is_empty(), "%s: rooms are furnished (desks, lockers, benches, seats) %s" % [tag, "" if bare.is_empty() else str(bare)])
	var n: int = rs.enemies.size()
	check(n >= 6 and n <= 20, "%s: %d occupants" % [tag, n])
	# Rooms don't overlap each other.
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
	# You start in the lot, out of sight.
	var pp: Vector3 = rs.player.global_position
	var seers := 0
	for e in rs.enemies:
		if rs.seen_by(e, pp - Vector3(0, 0.05, 0)):
			seers += 1
	check(pp.z > rs.lot_z - 0.5 and seers == 0, "%s: you start in the parking lot where nobody can see you (%.1f, %.1f; seen by %d)" % [tag, pp.x, pp.z, seers])
	var map: RID = rs.get_world_3d().navigation_map
	var lot := Vector3(rs.entry.x, 0, rs.lot_z + 1.0)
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
	if rs.floors >= 2:
		var up := 0
		for name in rs.rooms:
			if rs.rooms[name].y > rs.SH - 0.5:
				up += 1
		var upstairs: int = rs.enemies.filter(func(e): return e.global_position.y > rs.SH - 0.5).size()
		check(up >= 3 and upstairs >= 1, "%s: %d rooms and %d occupants upstairs" % [tag, up, upstairs])
	for e in rs.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED


## A path with no cap on how many navmesh polygons it searches (the default gives up
## after 4096 and hands back a part-way path, too few for the biggest buildings).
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
	var lot := Vector3(rs.entry.x, 0, rs.lot_z + 1.0)
	return NavigationServer3D.map_get_closest_point(map, lot).distance_to(lot) < 1.0


func _process(_d: float) -> bool:
	f += 1
	wait += 1
	match phase:
		"seeds":
			# A navmesh this big takes the server a while to take in (the biggest, with
			# wings, a few seconds): wait till the lot is on it.
			if wait >= 30 and (_nav_ready() or wait >= 900):
				_check_layout()
				_next_seed()
				if idx >= SEEDS.size():
					counts.sort()
					check(fieldhouses >= 2 and fieldhouses < SEEDS.size(), "some schools have a fieldhouse (%d of %d)" % [fieldhouses, SEEDS.size()])
					check(floors_seen.has(1) and floors_seen.has(2) and floors_seen.has(3), "one, two and three storeys all come up (%s)" % str(floors_seen.keys()))
					check(multi >= SEEDS.size() * 0.7, "most schools have two or three storeys (%d of %d)" % [multi, SEEDS.size()])
					var want := ["gym", "auditorium", "cafeteria", "kitchen", "natatorium", "locker_room", "classroom", "principal", "main_office", "library", "science_lab", "restroom", "nurse"]
					var missing := want.filter(func(k): return not kinds_seen.has(k))
					check(missing.is_empty(), "every kind of room comes up somewhere %s" % ("" if missing.is_empty() else str(missing)))
					check(counts[0] <= 10 and counts[-1] >= 22, "small and big schools (%d to %d rooms)" % [counts[0], counts[-1]])
					by_size.sort_custom(func(a, b): return a[0] < b[0])
					var small: Array = by_size.slice(0, 4)
					var big: Array = by_size.slice(by_size.size() - 4)
					var sm := 0.0
					var bg := 0.0
					for p in small:
						sm += p[1]
					for p in big:
						bg += p[1]
					check(bg > sm + 12, "bigger schools have more occupants (%.1f vs %.1f)" % [bg / 4.0, sm / 4.0])
					phase = "same"
					_load(SEEDS[0], false)
		"same":
			if wait == 3:
				first_plan = _plan_text(rs)
				_load(SEEDS[0], false)
				phase = "same_b"
		"same_b":
			if wait == 3:
				check(_plan_text(rs) == first_plan, "the same seed rebuilds the same school")
				_load(SEEDS[1], false)
				phase = "same_c"
		"same_c":
			if wait == 3:
				check(_plan_text(rs) != first_plan, "a different seed makes a different school")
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
				p.rotation.y = 0.0      # facing -Z, up the first flight
				p.velocity = Vector3.ZERO
				Input.action_press("move_forward")
			if wait == 3 + 150:
				Input.action_release("move_forward")
				var y: float = rs.player.global_position.y
				check(y > rs.SH / 2.0 - 0.3, "you can walk up the stairs to the half landing (y %.2f m)" % y)
				print("%d failure(s)" % fails)
				quit(1 if fails else 0)
	return false
