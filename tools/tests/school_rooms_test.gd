extends SceneTree
## School variety over many schools: some classrooms are a wood shop, home ec, a robotics
## lab, a TV studio, detention, a kindergarten or (with a gym) a weight room, each with its
## signature pieces; at least two classrooms always stay; ordinary classrooms are set out
## in rows, pods of four or tables for two. The building itself doesn't change.
## Run: godot --headless --fixed-fps 60 -s tools/tests/school_rooms_test.gd

const SCENE := "res://scenes/school.tscn"
const SEEDS := [3, 5, 8, 11, 14, 17, 21, 26, 29, 33, 38, 41, 47, 52, 57, 63, 68, 74]
const SIGNATURE := {
	wood_shop = ["shop_bench", "table_saw"], home_ec = ["kitchen_station"], robotics_lab = ["robot_arena", "robotics_table"],
	tv_studio = ["news_desk", "studio_camera"], detention = ["student_desk"], kindergarten = ["kid_table"], weight_room = ["power_rack", "weight_bench"],
}
const LAYOUT_PIECE := {rows = "student_desk", pods = "desk_pod", pairs = "pair_table"}

var fails := 0
var rs
var idx := -1
var wait := 0
var kinds := {}
var signed := {}
var unsigned := {}
var layouts := {}
var layout_ok := 0
var layout_bad := 0
var classrooms_ok := true
var weight_without_gym := false


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_next()


func _next() -> void:
	idx += 1
	if rs:
		rs.free()
		rs = null
	if idx >= SEEDS.size():
		_report()
		return
	rs = load(SCENE).instantiate()
	rs.layout_seed = SEEDS[idx]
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
	var by_room := {}
	for e: Dictionary in rs.furniture_log:
		var nm: String = e.room.name
		if not by_room.has(nm):
			by_room[nm] = {}
		by_room[nm][e.fn] = true
	var n_class := 0
	var n_class_like := 0
	for r: Dictionary in rs.plan:
		if r.kind in rs.CLASS_LIKE:
			n_class_like += 1
		if r.kind == "classroom":
			n_class += 1
			var lay: String = r.get("layout", "")
			layouts[lay] = int(layouts.get(lay, 0)) + 1
			if by_room.get(r.name, {}).has(LAYOUT_PIECE.get(lay, "?")):
				layout_ok += 1
			else:
				layout_bad += 1
		if SIGNATURE.has(r.kind):
			kinds[r.kind] = int(kinds.get(r.kind, 0)) + 1
			var have: Dictionary = by_room.get(r.name, {})
			var ok := true
			for fn: String in SIGNATURE[r.kind]:
				ok = ok and have.has(fn)
			if ok:
				signed[r.kind] = int(signed.get(r.kind, 0)) + 1
			else:
				unsigned[r.kind] = int(unsigned.get(r.kind, 0)) + 1
				print("      %s (%s) lacks its pieces: has %s" % [r.name, r.kind, have.keys()])
			if r.kind == "weight_room" and not rs.has.get("gym", false):
				weight_without_gym = true
	if n_class_like >= 2 and n_class < 2:
		classrooms_ok = false
		print("      school %d: only %d classrooms left of %d" % [rs.layout_seed, n_class, n_class_like])
	_next()
	return false


func _report() -> void:
	print("      specials seen: ", kinds, "   layouts: ", layouts)
	for k: String in SIGNATURE:
		check(kinds.has(k), "%s comes up (%d)" % [k, int(kinds.get(k, 0))])
	var good := 0
	var total := 0
	for k: String in SIGNATURE:
		good += int(signed.get(k, 0))
		total += int(signed.get(k, 0)) + int(unsigned.get(k, 0))
	check(total > 0 and float(good) / total >= 0.85, "special rooms get their signature pieces (%d of %d) %s" % [good, total, str(unsigned)])
	check(classrooms_ok, "at least two classrooms always stay classrooms")
	check(not weight_without_gym, "a weight room only where there's a gym")
	for lay: String in LAYOUT_PIECE:
		check(layouts.has(lay), "classrooms set out in %s (%d)" % [lay, int(layouts.get(lay, 0))])
	check(layout_ok > 0 and float(layout_ok) / (layout_ok + layout_bad) >= 0.85, "and they get those desks (%d of %d)" % [layout_ok, layout_ok + layout_bad])
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
