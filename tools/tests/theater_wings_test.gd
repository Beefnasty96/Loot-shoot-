extends SceneTree
## Theater shapes over many theaters: multiplexes sometimes have a back block of more
## screens behind the back row (a T in the middle, an L running off one end), reached
## by a corridor between two auditoriums, the booth carrying on over it. Both shapes and
## none come up; no rooms overlap; every room can be walked to from the lobby; every
## back-block auditorium has seats, a screen, a port with a projector in the back booth,
## a door off the back corridor and an exit by the screen; the back row's auditoriums
## behind the back corridor open onto it; the back booth is reached from the main one.
## Run: godot --headless --fixed-fps 60 -s tools/tests/theater_wings_test.gd

const SCENE := "res://scenes/theater.tscn"
const N := 28

var fails := 0
var rs
var idx := 0
var wait := 0
var shapes := {}
var bad := {}
var back_aud := 0
var back_ok := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func flag(what: String, detail: String) -> void:
	bad[what] = int(bad.get(what, 0)) + 1
	if int(bad[what]) <= 3:
		print("      %s: %s" % [what, detail])


func _initialize() -> void:
	_next()


func _next() -> void:
	idx += 1
	if rs:
		rs.free()
		rs = null
	if idx > N:
		_report()
		return
	rs = load(SCENE).instantiate()
	rs.layout_seed = 3000 + idx * 41
	rs.want_plan = "block"          # (the other plans: layouts_test)
	rs.spawn_enemies = false
	root.add_child(rs)
	wait = 0


func _process(_d: float) -> bool:
	if rs == null:
		return true
	wait += 1
	if wait != 30:
		return false
	_check()
	_next()
	return false


func _check() -> void:
	var sd: int = rs.layout_seed
	shapes[rs.shape] = int(shapes.get(rs.shape, 0)) + 1
	var plan: Array = rs.plan
	for i in plan.size():
		for j in range(i + 1, plan.size()):
			var a: Dictionary = plan[i]
			var b: Dictionary = plan[j]
			if a.floor + int(a.get("nb", 1)) <= b.floor or b.floor + int(b.get("nb", 1)) <= a.floor:
				continue
			if minf(a.x1, b.x1) - maxf(a.x0, b.x0) > 0.05 and minf(a.z1, b.z1) - maxf(a.z0, b.z0) > 0.05:
				flag("overlap", "theater %d: %s / %s" % [sd, a.name, b.name])
	var nbrs := {}
	for r: Dictionary in plan:
		nbrs[r] = []
	for cn: Dictionary in rs._conns:
		if cn.has("c"):
			nbrs[cn.a].append(cn.b)
			nbrs[cn.b].append(cn.a)
	var start: Dictionary = {}
	for r: Dictionary in plan:
		if r.kind == "foyer":
			start = r
	# The booth stairs join the two levels.
	for a: Dictionary in plan:
		if a.kind == "stair":
			for b: Dictionary in plan:
				if b.kind == "stair" and b != a and absf(b.x0 - a.x0) < 0.01 and absf(b.z0 - a.z0) < 0.01:
					nbrs[a].append(b)
	var seen := {start: true}
	var todo: Array = [start]
	while not todo.is_empty():
		var r: Dictionary = todo.pop_back()
		for q: Dictionary in nbrs[r]:
			if not seen.has(q):
				seen[q] = true
				todo.append(q)
	for r: Dictionary in plan:
		if not seen.has(r):
			flag("unreachable", "theater %d (%s): %s" % [sd, rs.shape, r.name])
	if rs.back_block.is_empty():
		print("      theater %d: %s" % [sd, rs.summary])
		return
	var projectors := {}
	for e: Dictionary in rs.furniture_log:
		if e.fn == "projector":
			projectors[e.room.name] = int(projectors.get(e.room.name, 0)) + 1
	var bc: Dictionary = {}
	var bb: Dictionary = {}
	for r: Dictionary in plan:
		if r.name == "Back corridor":
			bc = r
		if r.name == "Projection booth (back)":
			bb = r
	for c: Dictionary in rs.cinemas:
		if c.get("hall", {}) == bc:
			back_aud += 1
			var ok: bool = c.seats >= 20 and c.has("screen") and c.has("port") and c.rows >= 3
			var door: bool = c.openings.any(func(o): return o.kind == "door" and o.side == "zmax")
			var exit: bool = c.openings.any(func(o): return o.kind == "door" and o.side == "zmin")
			if ok and door and exit:
				back_ok += 1
			else:
				flag("back auditorium", "theater %d: %s (seats %d, door %s, exit %s)" % [sd, c.name, c.seats, door, exit])
		elif c.z1 <= 0.01 and minf(c.x1, bc.x1) - maxf(c.x0, bc.x0) > 1.6:
			if not c.openings.any(func(o): return o.kind == "door" and o.side == "zmin"):
				flag("back row exit", "theater %d: %s has no door onto the back corridor" % [sd, c.name])
	var want: int = rs.back_block.widths.size()
	if int(projectors.get(bb.name, 0)) < want - 1:
		flag("back projectors", "theater %d: %d projectors in the back booth for %d screens" % [sd, int(projectors.get(bb.name, 0)), want])
	print("      theater %d: %s" % [sd, rs.summary])


func _report() -> void:
	print("      shapes: ", shapes)
	for s in ["none", "T", "L"]:
		check(shapes.has(s), "%s comes up (%d)" % [s, int(shapes.get(s, 0))])
	for what in ["overlap", "unreachable", "back auditorium", "back row exit", "back projectors"]:
		check(not bad.has(what), "%s: none (%d)" % [what, int(bad.get(what, 0))])
	check(back_aud > 0 and back_ok == back_aud, "back-block auditoriums complete (%d of %d)" % [back_ok, back_aud])
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
