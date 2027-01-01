extends SceneTree
## Generated movie theaters: all four kinds of building come up (multiplex,
## rotunda, downtown marquee, strip mall), stadium, recliner and old sloped
## houses all come up, every auditorium has its seats, screen, projector port
## (and a projector behind it in the booth), a door off the corridor and an
## exit door at the screen end, the lobby has its concession stand and box
## office, every room can be walked to from the parking lot, 6-16 occupants,
## you start in the lot where nobody can see you, the same seed rebuilds the
## same theater, and you can climb an aisle to the back row.
## Run: godot --headless --fixed-fps 60 -s tools/tests/theater_gen_test.gd

const SCENE := "res://scenes/theater.tscn"
const SEEDS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14]

var fails := 0
var rs
var idx := -1
var phase := "seeds"
var wait := 0
var first_plan := ""
var styles := {}
var seatings := {}
var aisle_seed := 0
var aisle_room := ""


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
	var lim := {multiplex = [8, 16], rotunda = [8, 14], marquee = [2, 6], strip = [4, 9]}
	var extra: int = rs.back_block.get("widths", []).size()      # a back block's screens
	check(rs.screens - extra >= lim[rs.style][0] and rs.screens - extra <= lim[rs.style][1] and rs.cinemas.size() == rs.screens, "%s: %d screens" % [tag, rs.cinemas.size()])
	var len_x: float = rs.X1 - rs.X0
	check(len_x >= 25.0 and len_x <= 150.0, "%s: %.0f ft long" % [tag, len_x / 0.3048])
	var kinds := {}
	for r in rs.plan:
		kinds[r.kind] = kinds.get(r.kind, 0) + 1
	for k in ["foyer", "restroom", "stair", "stock", "break_room", "corridor"]:
		check(kinds.has(k), "%s: has a %s" % [tag, k])
	var booth = rs.plan.filter(func(r): return r.get("booth", false) and not r.has("wing"))
	check(booth.size() == 1 and booth[0].floor == 1, "%s: the projection booth upstairs over the corridor" % tag)
	var bad_aud: Array = []
	var projectors := _pieces("projector").size()
	for c in rs.cinemas:
		seatings[c.seating] = true
		if c.seating == "stadium" and aisle_seed == 0 and rs.style != "marquee":
			aisle_seed = s
			aisle_room = c.name
		var ok: bool = c.seats >= 20 and c.has("screen") and c.has("port") and c.rows >= 3
		var corr_door: bool = c.openings.any(func(o): return o.kind == "door" and o.side == ("zmin" if c.z0 > 0.0 else "zmax"))
		var exit_door: bool = c.openings.any(func(o): return o.kind == "door" and o.side == ("zmax" if c.z0 > 0.0 else "zmin"))
		if not (ok and corr_door and exit_door):
			bad_aud.append(c.name)
	check(bad_aud.is_empty(), "%s: every auditorium has seats, a screen, a port, a door off the corridor and an exit by the screen %s" % [tag, str(bad_aud)])
	check(projectors >= rs.screens - 1, "%s: a projector at the ports in the booth (%d for %d)" % [tag, projectors, rs.screens])
	check(_pieces("concession_back", "foyer").size() == 1 and _pieces("concession_front", "foyer").size() == 1, "%s: the concession stand in the lobby" % tag)
	check(_pieces("teller_counter", "foyer").size() + _pieces("ticket_kiosk", "foyer").size() >= 1, "%s: a box office or ticket kiosks" % tag)
	var n: int = rs.enemies.size()
	check(n >= 6 and n <= 16, "%s: %d occupants" % [tag, n])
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
					check(styles.size() == 4, "multiplex, rotunda, marquee and strip-mall theaters all come up (%s)" % str(styles.keys()))
					check(seatings.size() == 3, "stadium, recliner and sloped houses all come up (%s)" % str(seatings.keys()))
					phase = "same"
					_load(SEEDS[0], false)
		"same":
			if wait == 3:
				first_plan = _plan_text(rs)
				_load(SEEDS[0], false)
				phase = "same_b"
		"same_b":
			if wait == 3:
				check(_plan_text(rs) == first_plan, "the same seed rebuilds the same theater")
				_load(SEEDS[1], false)
				phase = "same_c"
		"same_c":
			if wait == 3:
				check(_plan_text(rs) != first_plan, "a different seed makes a different theater")
				phase = "aisle"
				_load(aisle_seed, false)
		"aisle":
			if wait == 3:
				var c = rs.plan.filter(func(r): return r.name == aisle_room)[0]
				var ai: Vector2 = c.aisles[0]
				var p = rs.player
				# Find the foot of the aisle (where the floor first rises), start a metre short of it facing up.
				var u := 2.0
				while u < (c.z1 - c.z0):
					var space = rs.get_world_3d().direct_space_state
					var q := PhysicsRayQueryParameters3D.create(Vector3((ai.x + ai.y) / 2.0, 6.5, c.zs - c.s * u), Vector3((ai.x + ai.y) / 2.0, -0.5, c.zs - c.s * u))
					var h: Dictionary = space.intersect_ray(q)
					if not h.is_empty() and h.position.y > 0.15:
						break
					u += 0.25
				p.global_position = Vector3((ai.x + ai.y) / 2.0, 0.1, c.zs - c.s * (u - 1.0))
				p.rotation.y = 0.0 if c.s > 0.0 else PI
				p.velocity = Vector3.ZERO
				Input.action_press("move_forward")
			if wait == 3 + 420:
				Input.action_release("move_forward")
				var c = rs.plan.filter(func(r): return r.name == aisle_room)[0]
				var y: float = rs.player.global_position.y
				check(y > c.top_h - 0.6, "you can climb the aisle stairs to the back row (y %.2f of %.2f m)" % [y, c.top_h])
				print("%d failure(s)" % fails)
				quit(1 if fails else 0)
	return false
