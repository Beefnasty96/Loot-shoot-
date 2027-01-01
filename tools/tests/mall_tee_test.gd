extends SceneTree
## Mall shapes over many malls: the dumbbell, or a T (a third concourse back from the
## court, stores down both sides facing across it, the third anchor at its end). Both
## come up; no rooms overlap; every room can be walked to from the main entrance; every
## store down the T has its front onto the T's concourse (on the side facing it), a
## steel door to a service corridor, and gets stocked; the T's anchor opens onto it.
## Run: godot --headless --fixed-fps 60 -s tools/tests/mall_tee_test.gd

const SCENE := "res://scenes/mall.tscn"
const N := 16

var fails := 0
var rs
var idx := 0
var wait := 0
var shapes := {}
var bad := {}
var tee_stores := 0
var tee_ok := 0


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
	rs.layout_seed = 5000 + idx * 53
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
				flag("overlap", "mall %d: %s / %s" % [sd, a.name, b.name])
	var nbrs := {}
	for r: Dictionary in plan:
		nbrs[r] = []
	for cn: Dictionary in rs._conns:
		if cn.has("c") and cn.kind != "window":
			nbrs[cn.a].append(cn.b)
			nbrs[cn.b].append(cn.a)
	# Open areas (entrance, court, concourses, walkways) join wherever they touch.
	for a: Dictionary in plan:
		if a.kind not in rs.OPEN or a.kind == "void":
			continue
		for b: Dictionary in plan:
			if b != a and b.kind in rs.OPEN and b.kind != "void" and not rs._shared(a, b).is_empty():
				nbrs[a].append(b)
	# Upper level: walks, voids and stairs join through openings / the stair pairs.
	for a: Dictionary in plan:
		if a.kind == "stair":
			for b: Dictionary in plan:
				if b.kind == "stair" and b != a and absf(b.x0 - a.x0) < 0.01 and absf(b.z0 - a.z0) < 0.01:
					nbrs[a].append(b)
	var start: Dictionary = {}
	for r: Dictionary in plan:
		if r.kind == "entrance" and not r.get("side", false):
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
		if r.floor == 0 and r.kind not in ["void"] and not seen.has(r):
			flag("unreachable", "mall %d (%s): %s" % [sd, rs.shape, r.name])
	if rs.tee.is_empty():
		print("      mall %d: %s" % [sd, rs.summary])
		return
	var stocked := {}
	for e: Dictionary in rs.furniture_log:
		stocked[e.room.name] = int(stocked.get(e.room.name, 0)) + 1
	var cc: Dictionary = {}
	for r: Dictionary in plan:
		if r.get("tee", false) and r.kind == "concourse":
			cc = r
	for r: Dictionary in plan:
		if r.kind != "store" or not r.has("front_side"):
			continue
		tee_stores += 1
		var fs: String = r.front_side
		var front_ok: bool = r.openings.any(func(o): return o.side == fs and o.kind in ["door", "open"])
		var svc_ok: bool = r.openings.any(func(o): return o.side != fs and o.kind == "door")
		var faces: bool = (fs == "xmax" and absf(r.x1 - cc.x0) < 0.01) or (fs == "xmin" and absf(r.x0 - cc.x1) < 0.01)
		var full: bool = int(stocked.get(r.name, 0)) >= 2 or r.shop == "vacant"
		if front_ok and svc_ok and faces and full:
			tee_ok += 1
		else:
			flag("tee store", "mall %d: %s (%s) front %s svc %s faces %s pieces %d" % [sd, r.name, r.shop, front_ok, svc_ok, faces, int(stocked.get(r.name, 0))])
	var anc: Array = plan.filter(func(r): return r.kind == "anchor" and r.get("tee", false))
	if anc.size() != 1 or not seen.has(anc[0]):
		flag("tee anchor", "mall %d: %d anchors at the end of the T" % [sd, anc.size()])
	print("      mall %d: %s" % [sd, rs.summary])


func _report() -> void:
	print("      shapes: ", shapes)
	for s in ["none", "T"]:
		check(shapes.has(s), "%s comes up (%d)" % [s, int(shapes.get(s, 0))])
	for what in ["overlap", "unreachable", "tee store", "tee anchor"]:
		check(not bad.has(what), "%s: none (%d)" % [what, int(bad.get(what, 0))])
	check(tee_stores > 0 and tee_ok >= tee_stores * 0.95, "stores down the T open onto it, have a service door and are stocked (%d of %d)" % [tee_ok, tee_stores])
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
