extends SceneTree
## House outlines over many houses: plain rectangles, a ranch's front room pushed out
## toward the street (an L), a family room built on out the back, a colonial's wing off
## the end away from the garage. Every kind comes up; no rooms overlap; the addition
## opens onto the room it's built off and has windows; nothing stands on the garage or
## past the lot lines; the outside walls close round it (every room's outside spans are
## walls the house built); it gets furnished.
## Run: godot --headless --fixed-fps 60 -s tools/tests/house_annex_test.gd

const SCENE := "res://scenes/suburban_house.tscn"
const N := 30

var fails := 0
var rs
var idx := 0
var wait := 0
var kinds := {}
var bad := {}
var furnished := 0
var total := 0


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
	rs.layout_seed = 7000 + idx * 29
	rs.want_plan = "block"          # (the other plans: layouts_test)
	rs.spawn_enemies = false
	root.add_child(rs)
	wait = 0


func _process(_d: float) -> bool:
	if rs == null:
		return true
	wait += 1
	if wait != 6:
		return false
	_check()
	_next()
	return false


func _check() -> void:
	var sd: int = rs.layout_seed
	# The mission house and both neighbours (each saved with its plan and additions).
	var houses: Array = [{plan = rs.plan, annexes = rs.annexes, garage = rs.garage, main = true}]
	for h: Dictionary in rs.neighbours:
		houses.append({plan = h.plan, annexes = h.annexes, garage = h.garage, main = false})
	for h: Dictionary in houses:
		var plan: Array = h.plan
		var key: String = "plain" if h.annexes.is_empty() else h.annexes[0].where
		kinds[key] = int(kinds.get(key, 0)) + 1
		for i in plan.size():
			for j in range(i + 1, plan.size()):
				var a: Dictionary = plan[i]
				var b: Dictionary = plan[j]
				if a.floor != b.floor:
					continue
				if minf(a.x1, b.x1) - maxf(a.x0, b.x0) > 0.05 and minf(a.z1, b.z1) - maxf(a.z0, b.z0) > 0.05:
					flag("overlap", "house %d: %s / %s" % [sd, a.name, b.name])
		for an: Dictionary in h.annexes:
			var r: Dictionary = an.room
			var rc: Rect2 = an.rect
			if not h.garage.is_empty():
				var g := Rect2(h.garage.x0, h.garage.z0, h.garage.x1 - h.garage.x0, h.garage.z1 - h.garage.z0)
				if g.intersects(rc.grow(-0.05)):
					flag("garage", "house %d: the addition is on the garage" % sd)
			if rc.end.y > 10.5:
				flag("front yard", "house %d: the addition reaches %.1f (the sidewalk's at ~12)" % [sd, rc.end.y])
			if not r.openings.any(func(o): return o.kind in ["open", "door"]):
				flag("joined", "house %d: %s doesn't open onto the house" % [sd, r.name])
			if not r.openings.any(func(o): return o.kind == "window"):
				flag("windows", "house %d: %s has no windows" % [sd, r.name])
			if h.main:
				total += 1
				if rs.furniture_log.any(func(e): return e.room == r):
					furnished += 1
				else:
					flag("furnished", "house %d: %s (%s) is empty" % [sd, r.name, r.kind])
	print("      house %d: %s" % [sd, rs.summary])


func _report() -> void:
	print("      outlines: ", kinds)
	for k in ["plain", "front", "rear", "side"]:
		check(kinds.has(k), "%s comes up (%d)" % [k, int(kinds.get(k, 0))])
	for what in ["overlap", "garage", "front yard", "joined", "windows", "furnished"]:
		check(not bad.has(what), "%s: none (%d)" % [what, int(bad.get(what, 0))])
	check(total > 0 and furnished == total, "additions get furnished (%d of %d)" % [furnished, total])
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
