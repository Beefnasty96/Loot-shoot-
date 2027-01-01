extends SceneTree
## Generated hotels: 2-5 storeys; select-service, full-service (brick) and resort ones
## all come up, as straight blocks, Ls (a wing out the back) and Us (two wings round a
## court, sometimes the pool's); every wing has its hall, its rooms, a stair tower on the
## end with a door out at the bottom; every hotel has its lobby with the front desk, the breakfast room and
## its buffet, the laundry, elevators lined up on every floor; every guest room is a
## bedroom, an entry and a bathroom that fill its bay, with beds, a dresser, the closet,
## the vanity, toilet and tub, a window with the air conditioner under it and its number
## by the door; about six rooms in ten have the lamps on (one light, three lamps); every
## room can be walked to from the parking lot (and the pool deck when there is one),
## 6-20 occupants, you start in the lot where nobody can see you, the same seed rebuilds
## the same hotel.
## Run: godot --headless --fixed-fps 60 -s tools/tests/hotel_gen_test.gd

const SCENE := "res://scenes/hotel.tscn"
const SEEDS := [1, 2, 5, 6, 8, 9, 13, 16, 27, 28]

var f := 0
var fails := 0
var rs
var idx := -1
var phase := "seeds"
var wait := 0
var first_plan := ""
var floors_seen := {}
var styles := {}
var indoor := 0
var decks := 0
var suites := 0
var shapes := {}
var courts := 0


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
	styles[rs.style] = true
	indoor += int(rs.indoor_pool)
	decks += int(rs.outdoor_pool)
	suites += rs.suites
	shapes[rs.shape] = true
	courts += int(rs.deck_court)
	check(rs.floors >= 2 and rs.floors <= 5, "%s: %d storeys" % [tag, rs.floors])
	var pools: Array = []
	var kinds := {}
	for r in rs.plan:
		kinds[r.kind] = kinds.get(r.kind, 0) + 1
	for k in ["lobby", "breakfast", "pantry", "office", "laundry", "mechanical", "restroom", "corridor", "guest_room", "vending", "housekeeping"]:
		check(kinds.has(k), "%s: has a %s" % [tag, k])
	var nw: int = rs.hwings.size()
	check(nw == {none = 0, L = 1, U = 2}[rs.shape], "%s: %d wing(s)" % [tag, nw])
	check(kinds.get("lobby", 0) == 1 and kinds.get("corridor", 0) == rs.floors * (1 + nw) and kinds.get("stair", 0) == (2 + nw) * rs.floors,
		"%s: one lobby; a corridor and two stairs a floor, and another of each for every wing" % tag)
	# Wings: rooms off each one's hall on every floor, the stair tower's door out, and (a U) the court between.
	var wing_bad := ""
	for w in rs.hwings:
		for fl in rs.floors:
			var own := 0
			for r in rs.plan:
				if r.kind == "guest_room" and r.floor == fl and r.get("wing", -1) == w.i:
					own += 1
			if own < w.n - 1:
				wing_bad = "wing %d floor %d has %d rooms" % [w.i, fl + 1, own]
		var out_door := false
		for r in rs.plan:
			if r.kind == "stair" and r.floor == 0 and r.get("wing", -1) == w.i:
				out_door = r.openings.any(func(o): return o.kind == "door" and o.has("sill"))
		if not out_door:
			wing_bad = "wing %d's stair has no door out" % w.i
	check(wing_bad == "", "%s: every wing has its rooms on every floor and a door out of its stair %s" % [tag, wing_bad])
	if rs.shape == "U":
		check(rs.court.size.x > 12.0 and rs.court.size.y > 10.0, "%s: a court %.0f x %.0f ft between the wings" % [tag, rs.court.size.x / 0.3048, rs.court.size.y / 0.3048])
		if rs.outdoor_pool:
			check(rs.deck_court and rs.court.grow(0.01).encloses(rs.deck_rect), "%s: the pool deck is the court" % tag)
	var g: int = kinds.get("guest_room", 0)
	check(g == rs.guest_total and g >= 20 and g <= 75, "%s: %d guest rooms" % [tag, g])
	check(kinds.get("guest_entry", 0) == g and kinds.get("guest_bath", 0) == g, "%s: each with its entry and bathroom" % tag)
	# The three rooms fill the bay; the bathroom's a real bathroom's size.
	var bad_bay := ""
	var windowless := 0
	var bad_light := 0
	for nm in rs._bays:
		var b = rs._bays[nm]
		var area := 0.0
		for q in [b.room, b.entry, b.bath]:
			area += (q.x1 - q.x0) * (q.z1 - q.z0)
		if absf(area - (b.rect as Rect2).get_area()) > 0.01:
			bad_bay = nm
		var bw: float = minf(b.bath.x1 - b.bath.x0, b.bath.z1 - b.bath.z0)
		if bw < 1.6 or bw > 2.6:
			bad_bay = nm
		if not b.room.openings.any(func(o): return o.kind == "window"):
			windowless += 1
		if b.lit != (b.light != null) or (b.lit and int(b.light.get_meta("fixtures", 0)) != 3):
			bad_light += 1
	check(bad_bay == "", "%s: bedroom, entry and bathroom fill every bay %s" % [tag, bad_bay])
	check(windowless == 0, "%s: every guest room has a window (%d without)" % [tag, windowless])
	check(bad_light == 0, "%s: a lit room has one light fed by three lamps; a dark one has none" % tag)
	check(rs.lit_total >= g * 0.35 and rs.lit_total <= g * 0.85, "%s: some rooms lit, some dark (%d of %d lit)" % [tag, rs.lit_total, g])
	for pc in [["hotel_bed", "guest_room"], ["hotel_dresser", "guest_room"], ["ptac", "guest_room"], ["hotel_closet", "guest_entry"], ["hotel_vanity", "guest_bath"],
			["hotel_toilet", "guest_bath"], ["hotel_tub", "guest_bath"], ["room_number", "corridor"]]:
		var n := _pieces(pc[0], pc[1]).size()
		check(n >= g, "%s: %s in every %s (%d of %d)" % [tag, pc[0], pc[1], n, g])
	check(_pieces("front_desk", "lobby").size() == 1, "%s: the front desk" % tag)
	check(_pieces("breakfast_buffet", "breakfast").size() == 1 and _pieces("cafe_table", "breakfast").size() >= 3, "%s: the breakfast buffet and tables" % tag)
	check(_pieces("big_washer", "laundry").size() >= 1 and _pieces("big_dryer", "laundry").size() >= 1, "%s: washers and dryers in the laundry" % tag)
	check(_pieces("elevator_doors", "corridor").size() == 2 * rs.floors, "%s: two elevator doors on every floor" % tag)
	# The shafts stand over each other.
	var ex := []
	for r in rs.plan:
		if r.kind == "elevator":
			ex.append(r.x0)
	check(ex.size() == rs.floors and absf(ex.max() - ex.min()) < 0.01, "%s: the elevator shafts line up" % tag)
	if rs.indoor_pool:
		check(kinds.get("natatorium", 0) == 1 and rs.pool_rect.get_area() > 30.0, "%s: the indoor pool" % tag)
		pools.append(rs.pool_rect)
	if rs.outdoor_pool:
		pools.append(rs.out_pool)
	# (Behind an L's two-sided wing the laundry has no outside wall.)
	check(rs.entry != Vector3.ZERO and (rs.service_door != Vector3.ZERO or rs.shape == "L"), "%s: the front doors and the laundry's back door" % tag)
	var n_en: int = rs.enemies.size()
	check(n_en >= 6 and n_en <= 20, "%s: %d occupants" % [tag, n_en])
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
		if not _reaches(map, lot, target):
			bad.append(name)
	check(bad.is_empty(), "%s: all %d rooms can be walked to from the lot %s" % [tag, rs.rooms.size(), "" if bad.is_empty() else str(bad)])
	# Bathrooms too (they aren't in `rooms`): a spot on each one's floor.
	var bad_bath := 0
	for r in rs.plan:
		if r.kind == "guest_bath" and not r.spots.is_empty() and not _reaches(map, lot, r.spots[0]):
			bad_bath += 1
	check(bad_bath == 0, "%s: every bathroom can be walked into (%d can't)" % [tag, bad_bath])
	if rs.outdoor_pool:
		var d: Rect2 = rs.deck_rect
		var p: Rect2 = rs.out_pool
		var spot := Vector3(p.get_center().x, 0.04, (p.end.y + d.end.y) / 2.0) if rs.deck_court else Vector3(p.get_center().x, 0.04, (p.position.y + d.position.y) / 2.0 - 0.3)
		check(d.encloses(p) and _reaches(map, lot, spot), "%s: the pool deck can be walked to" % tag)
	for p: Rect2 in pools:
		check(_reaches(map, lot, Vector3(p.get_center().x, -rs.POOL_DEPTH, p.get_center().y)), "%s: you can wade into the pool down its steps" % tag)
	var stuck := 0
	for e in rs.enemies:
		var cp: Vector3 = NavigationServer3D.map_get_closest_point(map, e.global_position)
		if Vector2(cp.x - e.global_position.x, cp.z - e.global_position.z).length() > 0.4 or absf(cp.y - e.global_position.y) > 0.5:
			stuck += 1
	check(stuck == 0, "%s: every occupant starts on walkable floor (%d off)" % [tag, stuck])
	for e in rs.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED


func _reaches(map: RID, a: Vector3, b: Vector3) -> bool:
	var path := _path(map, a, b)
	var end: Vector3 = path[path.size() - 1] if path.size() > 0 else Vector3(INF, INF, INF)
	return Vector2(end.x - b.x, end.z - b.z).length() <= 0.6 and absf(end.y - b.y) <= 0.6


## A path with no cap on how many navmesh polygons it searches.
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
			if rs.is_loaded and wait >= 30 and (_nav_ready() or wait >= 900):
				_check_layout()
				_next_seed()
				if idx >= SEEDS.size():
					check(floors_seen.size() >= 3, "two to five storeys (%s)" % str(floors_seen.keys()))
					check(styles.has("select") and styles.has("classic") and styles.has("resort"), "select-service, full-service and resort hotels all come up")
					check(indoor >= 1 and decks >= 1 and suites >= 1, "some have an indoor pool (%d), some a pool deck (%d), some suites (%d)" % [indoor, decks, suites])
					check(shapes.has("none") and shapes.has("L") and shapes.has("U") and courts >= 1, "straight, L-shaped and U-shaped hotels all come up, and a pool court (%d)" % courts)
					phase = "same"
					_load(SEEDS[0], false)
		"same":
			if rs.is_loaded and wait >= 3:
				first_plan = _plan_text(rs)
				_load(SEEDS[0], false)
				phase = "same_b"
		"same_b":
			if rs.is_loaded and wait >= 3:
				check(_plan_text(rs) == first_plan, "the same seed rebuilds the same hotel")
				_load(SEEDS[1], false)
				phase = "same_c"
		"same_c":
			if rs.is_loaded and wait >= 3:
				check(_plan_text(rs) != first_plan, "a different seed makes a different hotel")
				print("%d failure(s)" % fails)
				quit(1 if fails else 0)
	return false
