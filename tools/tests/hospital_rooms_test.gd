extends SceneTree
## Hospital variety over many hospitals: spare rooms become physical therapy, MRI, the
## morgue, medical records, an on-call room, dialysis or (on a maternity floor) the newborn
## nursery, each with its pieces; patient rooms are private, semi-private (two beds),
## children's or labor and delivery; one lab always stays. The building doesn't change.
## Run: godot --headless --fixed-fps 60 -s tools/tests/hospital_rooms_test.gd

const SCENE := "res://scenes/hospital.tscn"
const SEEDS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18]
const SIGNATURE := {
	physical_therapy = ["parallel_bars"], mri = ["mri_machine"], morgue = ["morgue_cooler"], records = ["chart_shelves"],
	on_call = ["on_call_bed"], dialysis = ["dialysis_chair"], newborn_nursery = ["bassinet"],
}
const VARIANT := {private = "hospital_bed", semi = "privacy_curtain", pediatric = "peds_crib", maternity = "infant_warmer"}

var fails := 0
var rs
var idx := -1
var wait := 0
var kinds := {}
var good := 0
var bad := 0
var variants := {}
var vgood := 0
var vbad := 0
var lab_ok := true
var semi_two := true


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
		by_room[nm][e.fn] = int(by_room[nm].get(e.fn, 0)) + 1
	var labs := 0
	for r: Dictionary in rs.plan:
		labs += int(r.kind == "lab")
		if SIGNATURE.has(r.kind):
			kinds[r.kind] = int(kinds.get(r.kind, 0)) + 1
			var have: Dictionary = by_room.get(r.name, {})
			var ok := true
			for fn: String in SIGNATURE[r.kind]:
				ok = ok and have.has(fn)
			if ok:
				good += 1
			else:
				bad += 1
				print("      %s (%s) lacks its pieces: has %s" % [r.name, r.kind, have.keys()])
		if r.kind == "patient_room":
			var v: String = r.get("variant", "")
			variants[v] = int(variants.get(v, 0)) + 1
			var have: Dictionary = by_room.get(r.name, {})
			if have.has(VARIANT.get(v, "?")):
				vgood += 1
			else:
				vbad += 1
			if v == "semi" and int(have.get("hospital_bed", 0)) < 2:
				semi_two = false
	if labs < 1:
		lab_ok = false
	_next()
	return false


func _report() -> void:
	print("      departments: ", kinds, "   patient rooms: ", variants)
	for k: String in SIGNATURE:
		check(kinds.has(k), "%s comes up (%d)" % [k, int(kinds.get(k, 0))])
	check(good + bad > 0 and float(good) / (good + bad) >= 0.85, "departments get their pieces (%d of %d)" % [good, good + bad])
	for v: String in VARIANT:
		check(variants.has(v), "%s patient rooms come up (%d)" % [v, int(variants.get(v, 0))])
	check(vgood + vbad > 0 and float(vgood) / (vgood + vbad) >= 0.85, "patient rooms get the right beds (%d of %d)" % [vgood, vgood + vbad])
	check(semi_two, "a semi-private room has two beds")
	check(lab_ok, "every hospital keeps its laboratory")
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
