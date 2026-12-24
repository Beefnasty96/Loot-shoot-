extends SceneTree
## Parked cars (Vehicles): every kind has both its models, its collision matches what you see,
## each is drawn once, garages hold them, and every dining room has a table.
## Run: godot --headless --fixed-fps 60 -s tools/tests/vehicles_test.gd

var fails := 0
var f := 0
var lv: Node3D
var V: GDScript
var shapes: Dictionary


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _tris(m: Mesh) -> int:
	return m.surface_get_array_index_len(0) / 3


func _process(_d: float) -> bool:
	f += 1
	if f == 2:
		V = load("res://scripts/levels/vehicles.gd")
		shapes = load("res://scripts/levels/vehicle_shapes.gd").CARS
		V.load_meshes()
		_models()
		_picks()
		lv = load("res://scripts/levels/level_kit.gd").new()
		root.add_child(lv)
		var x := 0.0
		for k: String in shapes:
			var n := Node3D.new()
			n.name = k
			n.position = Vector3(x, 0, 0)
			lv.add_child(n)
			V.park(n, k, V.PAINTS[0])
			x += 8.0
		check(V.draw(lv) == shapes.size() and V.draw(lv) == 0, "each parked car is drawn once")
	elif f == 6:
		_collision()
		_nav()
		lv.free()
		_houses()
		print("%d failure(s)" % fails)
		quit(1 if fails else 0)
		return true
	return false


func _models() -> void:
	for k: String in V.ODDS:
		var near: ArrayMesh = V._meshes.get(k)
		var far: ArrayMesh = V._meshes.get(k + "_far")
		if near == null or far == null or not shapes.has(k):
			check(false, k + ": both models and its shape")
			continue
		check(near.get_surface_count() == 1 and _tris(near) < 2600 and _tris(far) < 750, "%s: one surface, %d triangles, %d far off" % [k, _tris(near), _tris(far)])
		var s: Vector3 = shapes[k].size
		check(s.x <= 1.9 and s.z <= 4.8, "%s fits the 1.9 x 4.8 m a garage gives it" % k)


func _picks() -> void:
	var kinds := {}
	var paints := {}
	var same := 0
	var n := 3000
	var last: Array = []
	for i in n:
		var p: Array = V.pick(Vector3(i * 2.75 + 0.037 * (i % 5), 0, 12.0))
		kinds[p[0]] = kinds.get(p[0], 0) + 1
		paints[p[1]] = paints.get(p[1], 0) + 1
		if not last.is_empty() and last[1] == p[1]:
			same += 1
		last = p
	var total := 0
	for k: String in V.ODDS:
		total += V.ODDS[k]
	var off := 0.0
	for k: String in V.ODDS:
		off = maxf(off, absf(kinds.get(k, 0) / float(n) - V.ODDS[k] / float(total)))
	check(off < 0.03, "kinds turn up as often as they should (worst %.1f%% off) %s" % [off * 100.0, kinds])
	var fair := n / float(V.PAINTS.size())
	check(paints.size() == V.PAINTS.size() and paints.values().all(func(c: int) -> bool: return absf(c - fair) < fair * 0.35), "every colour turns up about as often")
	check(same < n * 0.14, "neighbours rarely match (%.1f%% share a colour)" % (100.0 * same / n))


## Rays at each car from all round: where they stop should be on the model.
func _collision() -> void:
	var space := lv.get_world_3d().direct_space_state
	for k: String in shapes:
		var at := (lv.get_node(k) as Node3D).position
		var tm: TriangleMesh = (V._meshes[k] as ArrayMesh).generate_triangle_mesh()
		var s: Vector3 = shapes[k].size
		var worst := 0.0
		var where := ""
		var n := 0
		var gone := 0
		for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3.UP]:
			for i in 9:
				for j in 5:
					var u := (i + 0.5) / 9.0 - 0.5
					var y := lerpf(0.62, s.y - 0.10, j / 4.0)
					var from: Vector3
					if side == Vector3.UP:
						from = Vector3((j / 4.0 - 0.5) * s.x * 0.62, 4.0, u * s.z * 0.94)
					elif side.x != 0.0:
						from = Vector3(side.x * 4.0, y, u * s.z * 0.90)
					else:
						from = Vector3(u * s.x * 0.66, y, side.z * 5.0)
					if side.x != 0.0 and y < 0.8 and absf(from.z) > 0.7:
						continue               # into the gap over a wheel
					var dir := -side
					var seen := tm.intersect_ray(from, dir)
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + from, at + from + dir * 9.0, 1))
					if seen.is_empty() and hit.is_empty():
						continue
					n += 1
					if seen.is_empty() or hit.is_empty():
						gone += 1           # past the edge of one and not the other
						continue
					var d: float = (hit.position - at).distance_to(seen.position)
					if d > worst:
						worst = d
						where = "%s from %s" % [seen.position, side]
		check(worst < 0.16 and gone <= n * 0.05, "%s: bullets stop where it's drawn (%d rays, at most %.0f cm off%s, %d past an edge)" % [k, n, worst * 100.0, "" if worst < 0.1 else " at " + where, gone])


## For the walking map each car is one box, and gets its real shape back after.
func _nav() -> void:
	var on := func() -> Array:
		var out: Array = []
		for k: String in shapes:
			out.append(lv.get_node(k).get_children().filter(func(b: Node) -> bool: return b is StaticBody3D and b.collision_layer == 1).size())
		return out
	var before: Array = on.call()
	V.plain_for_nav(lv, true)
	var during: Array = on.call()
	V.plain_for_nav(lv, false)
	check(during.all(func(c: int) -> bool: return c == 1) and on.call() == before and before.min() >= 2, "one plain box each while the walking map is baked %s" % [before])


func _houses() -> void:
	var rooms := 0
	var tables := 0
	var garages := 0
	var cars := 0
	for s in range(1, 25):
		var h: Node3D = load("res://scenes/suburban_house.tscn").instantiate()
		h.layout_seed = s
		h.spawn_enemies = false
		root.add_child(h)
		for r: Dictionary in h._all_rooms():
			if r.kind == "dining":
				rooms += 1
				if h.furniture_log.any(func(e: Dictionary) -> bool: return e.room == r and e.fn == "dining_set"):
					tables += 1
			elif r.kind == "garage":
				garages += 1
		cars += h.furniture_log.filter(func(e: Dictionary) -> bool: return e.fn == "car").size()
		h.free()
	check(rooms > 30 and tables == rooms, "every dining room has its table (%d of %d)" % [tables, rooms])
	check(cars > garages * 0.6, "cars are parked in the garages (%d in %d)" % [cars, garages])
