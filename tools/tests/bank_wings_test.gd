extends SceneTree
## Bank shapes over many banks: one block, or wings out the back (L at the end away
## from the drive-up, T, U on bigger banks). Every shape comes up; no two rooms overlap;
## every room can be walked to from the banking hall; each wing's corridor opens off the
## block's on every storey it has, its rooms all have a door onto it, the ground floor's
## goes outside at the far end; wing rooms get furnished; a drive-end wing keeps clear of
## the lanes.
## Run: godot --headless --fixed-fps 60 -s tools/tests/school_wings_test.gd

const SCENE := "res://scenes/bank.tscn"
const N := 30

var fails := 0
var rs
var idx := 0
var wait := 0
var shapes := {}
var bad := {}
var wing_rooms := 0
var wing_furnished := 0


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
	rs.layout_seed = 1000 + idx * 37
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
	_check_school()
	_next()
	return false


func _check_school() -> void:
	var sd: int = rs.layout_seed
	shapes[rs.shape] = int(shapes.get(rs.shape, 0)) + 1
	var plan: Array = rs.plan
	# No overlaps, storey by storey (tall rooms count on every band they fill).
	for i in plan.size():
		for j in range(i + 1, plan.size()):
			var a: Dictionary = plan[i]
			var b: Dictionary = plan[j]
			var a0: int = a.floor
			var a1: int = a.floor + int(a.get("nb", 1))
			var b0: int = b.floor
			var b1: int = b.floor + int(b.get("nb", 1))
			if a1 <= b0 or b1 <= a0:
				continue
			var ov := maxf(0.0, minf(a.x1, b.x1) - maxf(a.x0, b.x0)) * maxf(0.0, minf(a.z1, b.z1) - maxf(a.z0, b.z0))
			if ov > 0.05:
				flag("overlap", "school %d: %s and %s" % [sd, a.name, b.name])
	# Walk it: through resolved doors / openings, up and down the stairs.
	var nbrs := {}
	for r: Dictionary in plan:
		nbrs[r] = []
	for cn: Dictionary in rs._conns:
		if cn.has("c"):
			nbrs[cn.a].append(cn.b)
			nbrs[cn.b].append(cn.a)
	for a: Dictionary in plan:
		if a.kind != "stair":
			continue
		for b: Dictionary in plan:
			if b.kind == "stair" and b.end == a.end and absi(int(b.floor) - int(a.floor)) == 1:
				nbrs[a].append(b)
	var start: Dictionary = {}
	for r: Dictionary in plan:
		if r.kind == "lobby":
			start = r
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
			flag("unreachable", "school %d (%s): %s" % [sd, rs.shape, r.name])
	# Wings.
	var by_room := {}
	for e: Dictionary in rs.furniture_log:
		by_room[e.room.name] = true
	for w: Dictionary in rs.wings:
		if w.halls.size() != w.floors:
			flag("wing halls", "school %d: wing %d has %d halls for %d storeys" % [sd, w.i, w.halls.size(), w.floors])
		for h: Dictionary in w.halls:
			var joined := false
			for cn: Dictionary in rs._conns:
				if cn.has("c") and (cn.a == h or cn.b == h) and (cn.a.kind == "corridor" and cn.b.kind == "corridor"):
					joined = true
			if not joined:
				flag("wing joined", "school %d: %s" % [sd, h.name])
		if rs.wing_court.is_empty() and not w.halls.is_empty():
			var h0: Dictionary = w.halls[0]
			var far: String = "zmax" if w.front else "zmin"
			if h0.openings.filter(func(o): return o.side == far and o.kind == "door").is_empty():
				flag("wing exit", "school %d: %s has no door out at the end" % [sd, h0.name])
	if not rs.wing_court.is_empty():
		var h0: Dictionary = rs.wing_court.halls[0]
		for side in ["xmin", "xmax", "zmax"]:
			if h0.openings.filter(func(o): return o.side == side and o.kind == "door").is_empty():
				flag("court exits", "school %d: back hall has no door on %s" % [sd, side])
	for r: Dictionary in plan:
		if not r.has("hall"):
			continue
		if r.openings.filter(func(o): return o.kind == "door").is_empty():
			flag("wing room door", "school %d: %s" % [sd, r.name])
		if r.kind not in ["storage"]:
			wing_rooms += 1
			if by_room.has(r.name):
				wing_furnished += 1
	if rs.drive_lanes > 0 and rs.drive_rect.size != Vector2.ZERO:
		for r: Dictionary in plan:
			if r.has("hall") and Rect2(r.x0, r.z0, r.x1 - r.x0, r.z1 - r.z0).intersects(rs.drive_rect.grow(-0.05)):
				flag("drive clash", "bank %d: %s" % [sd, r.name])
	print("      school %d: %s (%s), %s" % [sd, rs.shape, ",".join(rs.wings.map(func(w): return ("front" if w.front else "back") + ("1" if (w.dw == 0.0 or w.de == 0.0) else "2"))), rs.summary])
	if not rs.wings.is_empty():
		var fz: float = rs.Z1
		for r: Dictionary in plan:
			fz = maxf(fz, r.z1)
		if rs.lot_z < fz + 3.9:
			flag("lot clear", "school %d: the lot starts at %.1f, the building reaches %.1f" % [sd, rs.lot_z, fz])


func _has_bed(nm: String) -> bool:
	for e: Dictionary in rs.furniture_log:
		if e.room.name == nm and e.fn in ["hospital_bed", "peds_crib"]:
			return true
	return false


func _report() -> void:
	print("      shapes: ", shapes)
	for s in ["none", "L", "T", "U"]:
		check(shapes.has(s), "%s comes up (%d)" % [s, int(shapes.get(s, 0))])
	for what in ["overlap", "unreachable", "wing halls", "wing joined", "wing exit", "court exits", "wing room door"]:
		check(not bad.has(what), "%s: none (%d)" % [what, int(bad.get(what, 0))])
	check(wing_rooms > 0 and wing_furnished >= wing_rooms * 0.95, "wing rooms get furnished (%d of %d)" % [wing_furnished, wing_rooms])
	check(not bad.has("drive clash"), "wings keep clear of the drive-up (%d)" % int(bad.get("drive clash", 0)))
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
