extends SceneTree
## The plans each map type can have besides its original one: a school's loop, commons and
## campus; a hospital's racetrack and atrium; a bank's vault core and light court; a
## theater's loop and movie palace; a mall's racetrack and open-air street; a house's
## bungalow, split-bedroom and farmhouse. For every one, over a few seeds:
##   no two rooms overlap; every room can be walked to from where you start, by the AI's own
##   map; a body-sized box goes through every doorway and no furniture stands in one; every
##   occupant starts on walkable floor and can't see you; the same seed rebuilds the same
##   layout; and the plan has what makes it that plan (the loop closes, the commons is
##   overlooked, the campus rooms open outside...). Then each map's own roll gives them all.
## Run: godot --headless --fixed-fps 60 -s tools/tests/layouts_test.gd
##   MAP=school (one map), PLAN=ring (one plan), N=6 (seeds a plan, 3 by default), FIRST=1

const PLANS := {
	school = ["ring", "commons", "campus"],
	hospital = ["ring", "atrium"],
	bank = ["ring", "court"],
	theater = ["loop", "palace"],
	mall = ["racetrack", "village"],
	suburban_house = ["bungalow", "split", "farmhouse"],
}

var fails := 0
var todo: Array = []             ## [map, plan, seed]
var cur: Array = []
var rs
var wait := 0
var first_text := ""
var rolled := {}
var roll_todo: Array = []


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	var n := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 3
	var first := int(OS.get_environment("FIRST")) if OS.get_environment("FIRST") != "" else 1
	for m: String in PLANS:
		if OS.get_environment("MAP") not in ["", m]:
			continue
		for p: String in PLANS[m]:
			if OS.get_environment("PLAN") not in ["", p]:
				continue
			for i in n:
				todo.append([m, p, first + i])
		if OS.get_environment("PLAN") == "":
			roll_todo.append(m)


func _plan_text(level) -> String:
	var out := ""
	for r in level.plan:
		out += "%s %.3f %.3f %.3f %.3f|" % [r.name, r.x0, r.z0, r.x1, r.z1]
	return out


func _load(m: String, p: String, sd: int, people: bool) -> void:
	rs = load("res://scenes/%s.tscn" % m).instantiate()
	rs.layout_seed = sd
	rs.want_plan = p
	rs.spawn_enemies = people
	root.add_child(rs)
	wait = 0


func _process(_d: float) -> bool:
	wait += 1
	if rs == null:
		if todo.is_empty():
			_rolls()
			print("%d failure(s)" % fails)
			quit(1 if fails else 0)
			return true
		cur = todo.pop_front()
		_load(cur[0], cur[1], cur[2], true)
		return false
	# (A big navmesh takes the server a few seconds to take in.)
	if wait >= 20 and (_nav_ready() or wait >= 900):
		_check()
		for e in rs.enemies:
			e.process_mode = Node.PROCESS_MODE_DISABLED
		rs.queue_free()
		rs = null
	return false


func _nav_ready() -> bool:
	var map: RID = rs.get_world_3d().navigation_map
	return NavigationServer3D.map_get_closest_point(map, rs.player_start).distance_to(rs.player_start) < 1.2


func _path(map: RID, a: Vector3, b: Vector3) -> PackedVector3Array:
	var q := NavigationPathQueryParameters3D.new()
	q.map = map
	q.start_position = a
	q.target_position = b
	q.path_search_max_polygons = 0
	var res := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, res)
	return res.path


func _check() -> void:
	var tag := "%s %s #%d" % [cur[0], cur[1], cur[2]]
	print("      %s: %s" % [tag, rs.summary])
	check(rs.plan_type == cur[1], "%s: it's that plan (%s)" % [tag, rs.plan_type])
	var plan: Array = rs.plan
	var clash := ""
	for i in plan.size():
		for j in range(i + 1, plan.size()):
			var a: Dictionary = plan[i]
			var b: Dictionary = plan[j]
			if a.floor + int(a.get("nb", 1)) <= b.floor or b.floor + int(b.get("nb", 1)) <= a.floor:
				continue
			if minf(a.x1, b.x1) - maxf(a.x0, b.x0) > 0.05 and minf(a.z1, b.z1) - maxf(a.z0, b.z0) > 0.05:
				clash += " %s / %s," % [a.name, b.name]
	check(clash == "", "%s: no two rooms overlap%s" % [tag, clash])
	var thin := ""
	for r: Dictionary in plan:
		if minf(r.x1 - r.x0, r.z1 - r.z0) < 1.15:
			thin += " %s (%.2f x %.2f)," % [r.name, r.x1 - r.x0, r.z1 - r.z0]
	check(thin == "", "%s: no slivers%s" % [tag, thin])
	# Walk it.
	var map: RID = rs.get_world_3d().navigation_map
	var bad: Array = []
	for nm: String in rs.rooms:
		var target: Vector3 = rs.rooms[nm]
		var path := _path(map, rs.player_start, target)
		var end: Vector3 = path[path.size() - 1] if path.size() > 0 else Vector3(INF, INF, INF)
		if Vector2(end.x - target.x, end.z - target.z).length() > 0.6 or absf(end.y - target.y) > 0.6:
			bad.append(nm)
	check(bad.is_empty(), "%s: all %d rooms can be walked to from where you start %s" % [tag, rs.rooms.size(), "" if bad.is_empty() else str(bad)])
	var bare: Array = plan.filter(func(r): return r.items.size() == 0 and r.kind not in ["corridor", "stair", "passage", "hall", "void", "walk", "concourse", "service", "vestibule", "entrance"])
	check(bare.size() <= 1, "%s: the rooms are furnished %s" % [tag, str(bare.map(func(r): return r.name)) if not bare.is_empty() else ""])
	_doorways(tag)
	# The people.
	check(rs.enemies.size() >= 3, "%s: %d occupants" % [tag, rs.enemies.size()])
	var off := 0
	for e in rs.enemies:
		var cp: Vector3 = NavigationServer3D.map_get_closest_point(map, e.global_position)
		if Vector2(cp.x - e.global_position.x, cp.z - e.global_position.z).length() > 0.5 or absf(cp.y - e.global_position.y) > 0.6:
			off += 1
	check(off == 0, "%s: everyone starts on walkable floor (%d off)" % [tag, off])
	check(rs.start_seen_by == 0, "%s: nobody can see where you start (%d can)" % [tag, rs.start_seen_by])
	call("_is_" + String(cur[1]), tag)
	# The same seed again.
	if cur[2] == int(OS.get_environment("FIRST")) or (OS.get_environment("FIRST") == "" and cur[2] == 1):
		var text := _plan_text(rs)
		var again = load("res://scenes/%s.tscn" % cur[0]).instantiate()
		again.layout_seed = cur[2]
		again.want_plan = cur[1]
		again.spawn_enemies = false
		root.add_child(again)
		check(_plan_text(again) == text, "%s: the same seed rebuilds it" % tag)
		again.queue_free()


func _doorways(tag: String) -> void:
	var clashes: Array = []
	for r: Dictionary in rs.plan:
		for z: AABB in rs.doorway_zones(r):
			for e: Dictionary in rs.furniture_log:
				if (e.aabb as AABB).intersects(z):
					clashes.append("%s in %s" % [e.fn, e.room.name])
	check(clashes.is_empty(), "%s: no furniture in a doorway %s" % [tag, str(clashes.slice(0, 4)) if not clashes.is_empty() else ""])
	var space: PhysicsDirectSpaceState3D = rs.get_world_3d().direct_space_state
	var blocked: Array = []
	var swept := 0
	for r: Dictionary in rs.plan:
		for o: Dictionary in r.openings:
			if o.kind in ["window", "rail", "ladder", "shut", "group"] or o.w < 0.7:
				continue
			var nrm: Vector3 = {xmin = Vector3.RIGHT, xmax = Vector3.LEFT, zmin = Vector3.BACK, zmax = Vector3.FORWARD}[o.side]
			var line: float = {xmin = r.x0, xmax = r.x1, zmin = r.z0, zmax = r.z1}[o.side]
			var at := Vector3(o.c, 0.0, line) if o.side in ["zmin", "zmax"] else Vector3(line, 0.0, o.c)
			var wide := minf(o.w - 0.25, 0.5)
			var shape := BoxShape3D.new()
			shape.size = Vector3(wide, 1.5, 0.2) if o.side in ["zmin", "zmax"] else Vector3(0.2, 1.5, wide)
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = shape
			q.transform = Transform3D(Basis(), at + nrm * 0.6 + Vector3(0, r.floor * rs.storey_h + 1.0, 0))
			q.motion = -nrm * 0.6
			q.collision_mask = 1
			swept += 1
			if space.cast_motion(q)[0] < 0.999:
				blocked.append("%s %s" % [r.name, o.side])
	check(blocked.is_empty(), "%s: a body fits through all %d doorways %s" % [tag, swept, str(blocked.slice(0, 5)) if not blocked.is_empty() else ""])


func _kind(k: String) -> Array:
	return rs.plan.filter(func(r): return r.kind == k)


## Rooms next to each other through a door or an opening.
func _next_to() -> Dictionary:
	var nb := {}
	for r: Dictionary in rs.plan:
		nb[r.name] = []
	for cn: Dictionary in rs._conns:
		if cn.has("c"):
			nb[cn.a.name].append(cn.b)
			nb[cn.b.name].append(cn.a)
	return nb


## Shut any one room off and the rest of its storey's halls still join up: a real loop.
func _loops(halls: Array) -> bool:
	var nb := _next_to()
	for cut: Dictionary in halls:
		var left: Array = halls.filter(func(h): return h != cut)
		var seen: Array = [left[0]]
		var q: Array = [left[0]]
		while not q.is_empty():
			var r: Dictionary = q.pop_back()
			for o: Dictionary in nb[r.name]:
				if o in left and o not in seen:
					seen.append(o)
					q.append(o)
		if seen.size() != left.size():
			return false
	return true


func _ring_halls_of(f: int) -> Array:
	return rs.plan.filter(func(r): return r.kind == "corridor" and r.floor == f and not r.has("link") and not r.get("booth", false))


func _is_ring(tag: String) -> void:
	for f in rs.floors:
		var hs := _ring_halls_of(f)
		check(hs.size() >= 4 and _loops(hs), "%s: floor %d's halls make a loop (%d of them)" % [tag, f + 1, hs.size()])


func _overlooked(tag: String) -> void:
	var c: Array = _kind("commons")
	check(c.size() == 1 and c[0].nb >= 2, "%s: one tall open hall in the middle" % tag)
	if c.size() != 1:
		return
	for f in range(1, mini(rs.floors, c[0].nb)):
		var rails := 0
		for h: Dictionary in _ring_halls_of(f):
			rails += h.openings.filter(func(o): return o.kind == "rail").size()
		check(rails >= 2, "%s: floor %d looks down into it from both sides (%d rails)" % [tag, f + 1, rails])
	# Somebody on a gallery can see the floor below.
	if rs.floors >= 2:
		var space: PhysicsDirectSpaceState3D = rs.get_world_3d().direct_space_state
		var mid := Vector3((c[0].x0 + c[0].x1) / 2.0, 1.4, (c[0].z0 + c[0].z1) / 2.0)
		var from := Vector3(mid.x, rs.storey_h + 1.6, c[0].z1 + 0.5)
		check(space.intersect_ray(PhysicsRayQueryParameters3D.create(from, mid, 1)).is_empty(), "%s: you can see (and shoot) down from the gallery" % tag)


func _is_commons(tag: String) -> void:
	_is_ring(tag)
	_overlooked(tag)


func _is_atrium(tag: String) -> void:
	_is_ring(tag)
	_overlooked(tag)


func _is_court(tag: String) -> void:
	_is_ring(tag)
	_overlooked(tag)


func _is_campus(tag: String) -> void:
	var out: Array = rs.plan.filter(func(r): return r.has("outdoor"))
	check(out.size() >= 4, "%s: %d rooms in buildings of their own" % [tag, out.size()])
	var shut: Array = out.filter(func(r): return r.openings.filter(func(o): return o.kind == "door" and o.side == r.outdoor).is_empty())
	check(shut.is_empty(), "%s: each opens straight outside %s" % [tag, str(shut.map(func(r): return r.name)) if not shut.is_empty() else ""])


## What each map rolls by itself over many seeds (the roll alone, no building).
func _rolls() -> void:
	for m: String in roll_todo:
		var got := {}
		var lv = load("res://scenes/%s.tscn" % m).instantiate()
		for sd in range(1, 301):
			lv.layout_seed = sd
			var p: String = lv.roll_plan()
			got[p] = int(got.get(p, 0)) + 1
		lv.free()
		var short: Array = PLANS[m].filter(func(p): return int(got.get(p, 0)) < 20)
		check(short.is_empty() and got.size() > PLANS[m].size(), "%s: every plan comes up by itself, the original too (of 300: %s)" % [m, str(got)])


func _is_loop(tag: String) -> void:
	for f in 2:
		var hs: Array = rs.plan.filter(func(r): return r.kind == "corridor" and r.floor == f)
		check(hs.size() == 4 and _loops(hs), "%s: the corridors %s make a loop (%d of them)" % [tag, "upstairs" if f else "downstairs", hs.size()])
	var bad: Array = rs.cinemas.filter(func(c): return not c.has("screen") or not c.has("port") or int(c.get("seats", 0)) < 20)
	check(bad.is_empty() and rs.cinemas.size() == rs.screens, "%s: all %d auditoriums have a screen, a projector port and seats" % [tag, rs.screens])


func _is_palace(tag: String) -> void:
	var g: Dictionary = rs.grand.house
	check(g.nb == 3 and g.seats >= 250, "%s: one grand house, three storeys tall (%d seats)" % [tag, g.seats])
	check(_kind("balcony").size() == 1, "%s: a balcony" % tag)
	# From the balcony's front you can see the stage and the floor.
	var space: PhysicsDirectSpaceState3D = rs.get_world_3d().direct_space_state
	var cx: float = (g.x0 + g.x1) / 2.0 + 0.7
	var from := Vector3(cx, rs.SH + 1.6, rs.grand.zb + 0.4)
	for to: Vector3 in [Vector3(cx, 2.0, g.z0 + 3.0), Vector3(cx, 1.3, g.z0 + 7.0)]:
		check(space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty(), "%s: a clear view down from the balcony (%.0f ft)" % [tag, from.distance_to(to) / 0.3048])
	# And you can walk out onto the stage.
	var map: RID = rs.get_world_3d().navigation_map
	var stage := Vector3((g.x0 + g.x1) / 2.0, 1.0, g.z0 + 2.6)
	var path := _path(map, rs.player_start, stage)
	check(path.size() > 0 and path[path.size() - 1].distance_to(stage) < 0.9, "%s: you can get up on the stage" % tag)


func _is_racetrack(tag: String) -> void:
	var walks: Array = rs.plan.filter(func(r): return r.kind in ["concourse", "court"])
	check(walks.size() == 5, "%s: two long concourses, two cross ones and the court" % tag)
	# Any one of the cross ways shut, you can still get round: each touches both long ones.
	var long: Array = walks.filter(func(r): return r.x1 - r.x0 > 50.0)
	var across: Array = walks.filter(func(r): return r.x1 - r.x0 <= 50.0)
	check(long.size() == 2 and across.size() == 3 and across.all(func(c): return long.all(func(l): return not rs._shared(c, l).is_empty())), "%s: three ways between the two" % tag)
	var isles: Array = rs.plan.filter(func(r): return r.kind == "service" and r.get("inside", false))
	check(isles.size() == 2 and isles.all(func(r): return r.openings.filter(func(o): return o.side in ["xmin", "xmax"]).size() == 2), "%s: a service corridor through each island" % tag)
	_shops(tag)


func _is_village(tag: String) -> void:
	var streets: Array = rs.plan.filter(func(r): return r.get("open_air", false))
	check(streets.size() >= 6, "%s: %d streets and passages in the open air" % [tag, streets.size()])
	var space: PhysicsDirectSpaceState3D = rs.get_world_3d().direct_space_state
	var roofed: Array = []
	for r: Dictionary in streets:
		var c := Vector3((r.x0 + r.x1) / 2.0 + 1.9, 6.5, (r.z0 + r.z1) / 2.0 + 0.9)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(c, c + Vector3(0, 40, 0), 1)).is_empty():
			roofed.append(r.name)
	check(roofed.is_empty(), "%s: sky over all of them %s" % [tag, str(roofed) if not roofed.is_empty() else ""])
	check(not rs.is_indoor_point(Vector3((rs.court.position.x + rs.court.end.x) / 2.0, 1.0, rs.court.get_center().y)), "%s: the square counts as outdoors (sun, moonlight)" % tag)
	_shops(tag)


func _shops(tag: String) -> void:
	var bad: Array = rs.stores.filter(func(st): return not st.openings.any(func(o): return o.side == rs._store_front(st) and o.kind in ["door", "open"]))
	check(bad.is_empty() and rs.stores.size() >= 10, "%s: all %d stores open onto it %s" % [tag, rs.stores.size(), str(bad.map(func(b): return b.name)) if not bad.is_empty() else ""])


func _rooms_are(tag: String, want: Dictionary) -> void:
	var short := ""
	for k: String in want:
		if _kind(k).size() < int(want[k]):
			short += " %s (%d)" % [k, _kind(k).size()]
	check(short == "", "%s: has the rooms it should%s" % [tag, short])


func _is_bungalow(tag: String) -> void:
	_rooms_are(tag, {living = 1, dining = 1, kitchen = 1, bath = 1, bedroom = 2, master = 1})
	check(rs.stories == 1 and rs.porch_d > 1.5 and rs.fz1 - rs.fz0 > (rs.fx1 - rs.fx0) * 1.1, "%s: one storey, narrow and deep, with a porch" % tag)
	check(_kind("foyer").is_empty() and _kind("living")[0].openings.any(func(o): return o.side == "zmax" and o.kind == "door"), "%s: the front door opens into the living room" % tag)


func _is_split(tag: String) -> void:
	_rooms_are(tag, {living = 1, dining = 1, kitchen = 1, bath = 1, bedroom = 2, master = 1, master_bath = 1, office = 1, foyer = 1})
	var m: Dictionary = _kind("master")[0]
	var l: Dictionary = _kind("living")[0]
	check(_kind("bedroom").all(func(b): return signf(b.x0 + b.x1 - l.x0 - l.x1) != signf(m.x0 + m.x1 - l.x0 - l.x1)), "%s: the living room's between the master suite and the other bedrooms" % tag)


func _is_farmhouse(tag: String) -> void:
	_rooms_are(tag, {"living": 1, "dining": 1, "kitchen": 1, "powder": 1, "bath": 1, "bedroom": 2, "master": 1, "foyer": 1, "void": 1})
	check(rs.stories == 2 and rs.porch_d > 1.5 and _kind("bedroom").all(func(b): return b.floor == 1), "%s: two storeys, the bedrooms up, with a porch" % tag)
