extends SceneTree
## Generated department stores: two to four floors; downtown, 1960s and modern ones; the
## escalators alone or beside a light court. Every store has its front doors onto the main
## aisle, cosmetics by them, stacked escalators and two stairs joining every floor, elevator
## doors on each, a receiving dock with a stockroom door to the floor, security, restrooms,
## fitting rooms where there are clothes; no two rooms overlap; every department is stocked;
## every room can be walked to from the lot; the escalators can be walked both ways by
## navigation; 9-20 occupants stand on walkable floor; you start where nobody can see you;
## the same seed rebuilds the same store. Registered as a mission map.
## Run: godot --headless --fixed-fps 60 -s tools/tests/dept_store_test.gd

const SCENE := "res://scenes/department_store.tscn"
const SEEDS := [1, 2, 3, 4, 5, 6, 8, 9, 11, 14]      # (the first has three floors or more)

var fails := 0
var rs
var idx := -1
var wait := 0
var phase := "seeds"
var first_plan := ""
var floors_seen := {}
var styles := {}
var layouts := {}
var trades := {}
var shops := 0
var leg := 0
var leg_f := 0

const LEGS := [[0, 1], [1, 2], [2, 1], [1, 0]]


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _plan_text(level) -> String:
	var out := ""
	for r in level.plan:
		out += "%s %.3f %.3f %.3f %.3f|" % [r.name, r.x0, r.z0, r.x1, r.z1]
	return out + str(level.furniture_log.size())


func _load(seed_v: int) -> void:
	if rs:
		rs.free()
	rs = load(SCENE).instantiate()
	rs.layout_seed = seed_v
	root.add_child(rs)
	wait = 0


func _initialize() -> void:
	var types = load("res://scripts/levels/map_types.gd")
	var prof = load("res://scripts/save/profiles.gd")
	var t: Dictionary = types.get_type("department_store")
	check(t.get("ready", false) and ResourceLoader.exists(t.scene), "the department store is a mission map")
	check(prof.REWARD.has("department_store") and prof.TIER.has("department_store") and prof.HOSTILES["department_store"] == [9, 20], "with its pay, tier and hostiles")
	idx = 0
	_load(SEEDS[0])


func _process(_d: float) -> bool:
	wait += 1
	if rs == null or not rs.is_loaded or wait < 6:
		return false
	# The navmesh has to have joined the map.
	var map: RID = rs.get_world_3d().navigation_map
	var near: Vector3 = NavigationServer3D.map_get_closest_point(map, rs.player.global_position)
	if near.distance_to(rs.player.global_position) > 2.0 and wait < 400:
		return false
	if phase == "seeds":
		_check()
		if idx == 0:
			first_plan = _plan_text(rs)
		idx += 1
		if idx < SEEDS.size():
			_load(SEEDS[idx])
			return false
		check(floors_seen.size() == 3, "two, three and four floors all come up (%s)" % str(floors_seen.keys()))
		check(styles.size() == 3, "downtown, 1960s and modern stores all come up (%s)" % str(styles.keys()))
		check(layouts.size() == 2, "with and without a light court")
		check(trades.size() >= 30, "%d kinds of department" % trades.size())
		check(shops >= 4, "some departments are walled-off shops (%d)" % shops)
		phase = "again"
		_load(SEEDS[0])
		return false
	if phase == "again":
		check(_plan_text(rs) == first_plan, "the same seed rebuilds the same store")
		# (Nobody about: they used to shoot you on the way.)
		for e in rs.enemies:
			e.process_mode = Node.PROCESS_MODE_DISABLED
		phase = "ride"
		leg = 0
		_start_leg()
		return false
	# You walk up to the second floor, up to the third, and back down both, straight along.
	if phase == "ride":
		leg_f += 1
		if leg_f < 330:
			return false
		Input.action_release("move_forward")
		var l: Array = LEGS[leg]
		var at: Vector3 = rs.player.global_position
		check(absf(at.y - l[1] * 3.6) < 0.2, "you can walk %s the escalator from floor %d to floor %d (y %.2f m)" % ["up" if l[1] > l[0] else "down", l[0] + 1, l[1] + 1, at.y])
		leg += 1
		if leg < LEGS.size():
			_start_leg()
			return false
	print("%d failure(s)" % fails)
	quit(1 if fails else 0)
	return true


func _start_leg() -> void:
	leg_f = 0
	var l: Array = LEGS[leg]
	var up: bool = l[1] > l[0]
	var e: Dictionary = rs.escalators.filter(func(q): return q.floor == mini(l[0], l[1]))[leg % 2]
	rs.player.global_position = Vector3(e.x0 - 1.5 if up else e.x1 + 1.3, l[0] * 3.6 + 0.1, e.z)
	rs.player.rotation.y = -PI / 2.0 if up else PI / 2.0
	rs.player.velocity = Vector3.ZERO
	Input.action_press("move_forward")


func _check() -> void:
	var tag := "#%d %s" % [SEEDS[idx], rs.summary]
	floors_seen[rs.floors] = true
	styles[rs.style] = true
	layouts[rs.layout] = true
	var kinds := {}
	for r in rs.plan:
		kinds[r.kind] = kinds.get(r.kind, 0) + 1
	var clash := ""
	for i in rs.plan.size():
		for j in range(i + 1, rs.plan.size()):
			var a = rs.plan[i]
			var b = rs.plan[j]
			if a.floor == b.floor and minf(a.x1, b.x1) - maxf(a.x0, b.x0) > 0.05 and minf(a.z1, b.z1) - maxf(a.z0, b.z0) > 0.05:
				clash = "%s / %s" % [a.name, b.name]
	check(clash == "", "%s: no two rooms overlap %s" % [tag, clash])
	# Each floor's rooms fill the building's whole footprint.
	var gap := ""
	for f in rs.floors:
		var area := 0.0
		for r in rs.plan:
			if r.floor == f:
				area += (r.x1 - r.x0) * (r.z1 - r.z0)
		if absf(area - (rs.X1 - rs.X0) * (rs.Z1 - rs.Z0)) > 0.5:
			gap = "floor %d: %.1f of %.1f" % [f + 1, area, (rs.X1 - rs.X0) * (rs.Z1 - rs.Z0)]
	check(gap == "", "%s: every floor is filled wall to wall %s" % [tag, gap])
	check(kinds.get("stair", 0) == 2 * rs.floors and rs.escalators.size() == 2 * (rs.floors - 1) and rs.lift_doors == 2 * rs.floors, "%s: two stairs and two elevator doors a floor, a pair of escalators between each" % tag)
	check(kinds.get("receiving", 0) == 1 and rs.dock != Vector3.ZERO and kinds.get("security", 0) == 1 and kinds.get("restroom", 0) >= 1 and kinds.get("fitting", 0) >= 1 and kinds.get("stock", 0) >= rs.floors,
		"%s: receiving and its dock, security, restrooms, fitting rooms, a stockroom a floor (%s)" % [tag, str(kinds)])
	var main: Array = rs.plan.filter(func(r): return r.get("main", false))
	check(main.size() == 1 and main[0].openings.filter(func(o): return o.kind == "door").size() == 2, "%s: two pairs of front doors" % tag)
	var g: Array = rs.depts.filter(func(r): return r.floor == 0 and r.dept == "cosmetics")
	check(g.size() == 1 and absf((g[0].x0 + g[0].x1) / 2.0 - rs.entry.x) < 12.0, "%s: cosmetics by the doors" % tag)
	var bare: Array = []
	var goods := {}
	var windows := 0
	for e in rs.furniture_log:
		goods[e.room.name] = goods.get(e.room.name, 0) + 1
		windows += int(e.fn == "window_display")
	for r in rs.depts:
		trades[r.dept] = true
		shops += int(r.get("shop", false))
		var per: float = (r.x1 - r.x0) * (r.z1 - r.z0) / maxf(1.0, goods.get(r.name, 0))
		if goods.get(r.name, 0) < 4 or per > 26.0:
			bare.append("%s %d in %.0f m2" % [r.dept, goods.get(r.name, 0), (r.x1 - r.x0) * (r.z1 - r.z0)])
	check(bare.is_empty(), "%s: every department is stocked %s" % [tag, str(bare)])
	check(windows >= 4, "%s: %d show windows dressed" % [tag, windows])
	var n: int = rs.enemies.size()
	check(n >= 9 and n <= 20, "%s: %d occupants" % [tag, n])
	var seers := 0
	var pp: Vector3 = rs.player.global_position
	for e in rs.enemies:
		seers += int(rs.seen_by(e, pp - Vector3(0, 0.05, 0)))
	check(pp.z > rs.lot_z - 0.5 and seers == 0, "%s: you start in the lot where nobody can see you (%d)" % [tag, seers])
	var map: RID = rs.get_world_3d().navigation_map
	var lot := Vector3(rs.entry.x, 0.0, rs.lot_z + 1.0)
	var bad: Array = []
	for nm in rs.rooms:
		if not _reaches(map, lot, rs.rooms[nm]):
			bad.append(nm)
	check(bad.is_empty(), "%s: all %d rooms can be walked to from the lot %s" % [tag, rs.rooms.size(), str(bad)])
	var esc_bad := 0
	for e in rs.escalators:
		var lo := Vector3(e.x0 - 1.4, e.floor * 3.6, e.z)
		var hi := Vector3(e.x1 + 1.0, (e.floor + 1) * 3.6, e.z)
		for q in [[lo, hi], [hi, lo]]:
			var path := NavigationServer3D.map_get_path(map, q[0], q[1], true)
			var long := 0.0
			for i in range(1, path.size()):
				long += path[i].distance_to(path[i - 1])
			if path.is_empty() or path[-1].distance_to(q[1]) > 0.7 or long > 14.0:
				esc_bad += 1
	check(esc_bad == 0, "%s: occupants can use every escalator, up and down (%d can't)" % [tag, esc_bad])
	var stuck := 0
	for e in rs.enemies:
		var cp: Vector3 = NavigationServer3D.map_get_closest_point(map, e.global_position)
		if Vector2(cp.x - e.global_position.x, cp.z - e.global_position.z).length() > 0.4 or absf(cp.y - e.global_position.y) > 0.5:
			stuck += 1
	check(stuck == 0, "%s: every occupant starts on walkable floor (%d off)" % [tag, stuck])
	for e in rs.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED


func _reaches(map: RID, a: Vector3, b: Vector3) -> bool:
	# (With the search limit the occupants use: the default gives up before the fourth floor.)
	var q := NavigationPathQueryParameters3D.new()
	q.map = map
	q.start_position = a
	q.target_position = b
	q.path_search_max_polygons = 16384
	var res := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, res)
	var path := res.path
	if path.is_empty():
		return false
	var end: Vector3 = path[-1]
	return Vector2(end.x - b.x, end.z - b.z).length() <= 0.6 and absf(end.y - b.y) <= 0.6
