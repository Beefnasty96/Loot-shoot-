extends SceneTree
## Generated hospitals: 1-4 storeys, modern (white panels) and brick both come up,
## every hospital has its main lobby, the ER wing (its curtained bays, the ambulance
## doors), imaging, surgery, patient rooms with beds upstairs and the nurses' station;
## every room can be walked to from the parking lot, 6-20 occupants, you start in the
## lot where nobody can see you, the same seed rebuilds the same hospital.
## Run: godot --headless --fixed-fps 60 -s tools/tests/hospital_gen_test.gd

const SCENE := "res://scenes/hospital.tscn"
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
var cafes := 0
var icus := 0
var pads := 0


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
	styles["modern" if rs.modern else "brick"] = true
	if rs.has.cafeteria:
		cafes += 1
	if rs.icu_floor >= 0:
		icus += 1
	if rs.helipad:
		pads += 1
	check(rs.floors >= 1 and rs.floors <= 4, "%s: %d storeys" % [tag, rs.floors])
	var kinds := {}
	for r in rs.plan:
		kinds[r.kind] = kinds.get(r.kind, 0) + 1
	for k in ["lobby", "emergency", "er_waiting", "imaging", "operating_room", "lab", "restroom", "corridor"]:
		check(kinds.has(k), "%s: has a %s" % [tag, k])
	check(kinds.get("emergency", 0) == 1 and kinds.get("lobby", 0) == 1, "%s: one ER, one main lobby" % tag)
	if rs.floors >= 2:
		check(kinds.get("patient_room", 0) >= 3 * (rs.floors - 1), "%s: patient rooms upstairs (%d)" % [tag, kinds.get("patient_room", 0)])
		check(kinds.get("nurse_station", 0) == rs.floors - 1, "%s: a nurses' station on every floor upstairs" % tag)
		var beds := _pieces("hospital_bed", "patient_room").size() + _pieces("peds_crib", "patient_room").size()      # (a children's room has a crib)
		check(beds >= kinds.get("patient_room", 0) - 1, "%s: a bed in the patient rooms (%d beds, %d rooms)" % [tag, beds, kinds.get("patient_room", 0)])
		check(_pieces("nurse_station", "nurse_station").size() == rs.floors - 1, "%s: each station has its counter" % tag)
	check(_pieces("hospital_bed", "emergency").size() >= 3, "%s: ER bays with beds (%d)" % [tag, _pieces("hospital_bed", "emergency").size()])
	check(_pieces("operating_table", "operating_room").size() == kinds.get("operating_room", 0), "%s: an operating table in each OR" % tag)
	check(_pieces("ct_scanner", "imaging").size() == 1, "%s: the CT scanner" % tag)
	check(rs.er_entry != Vector3.ZERO and rs.entry != Vector3.ZERO, "%s: the main doors and the ambulance doors" % tag)
	var n: int = rs.enemies.size()
	check(n >= 6 and n <= 20, "%s: %d occupants" % [tag, n])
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
	check(pp.z > rs.lot_z - 0.5 and seers == 0, "%s: you start in the parking lot where nobody can see you (seen by %d)" % [tag, seers])
	var map: RID = rs.get_world_3d().navigation_map
	var lot := Vector3(rs.entry.x, 0.0, rs.lot_z + 1.0)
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
	var lot := Vector3(rs.entry.x, 0.0, rs.lot_z + 1.0)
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
					check(floors_seen.size() >= 3, "one to four storeys (%s)" % str(floors_seen.keys()))
					check(styles.has("modern") and styles.has("brick"), "modern and brick hospitals both come up")
					check(cafes >= 1 and icus >= 1, "some have a cafeteria (%d) and an ICU floor (%d)" % [cafes, icus])
					phase = "same"
					_load(SEEDS[0], false)
		"same":
			if wait == 3:
				first_plan = _plan_text(rs)
				_load(SEEDS[0], false)
				phase = "same_b"
		"same_b":
			if wait == 3:
				check(_plan_text(rs) == first_plan, "the same seed rebuilds the same hospital")
				_load(SEEDS[1], false)
				phase = "same_c"
		"same_c":
			if wait == 3:
				check(_plan_text(rs) != first_plan, "a different seed makes a different hospital")
				print("helipads: %d" % pads)
				print("%d failure(s)" % fails)
				quit(1 if fails else 0)
	return false
