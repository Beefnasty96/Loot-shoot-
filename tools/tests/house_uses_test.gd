extends SceneTree
## House variety over many houses: rooms put to other uses (a spare bedroom that's a home
## gym, a nursery, a craft or music room, a library, a junk room; a teenager's room, kids
## sharing bunks; a family room that's a game room, a home theater or a playroom; an office
## that's a gaming den or a library; a garage workshop, gym, band space or hoard). Every use
## comes up, each gets its signature piece, and the new small things turn up.
## Run: godot --headless --fixed-fps 60 -s tools/tests/house_uses_test.gd

const SCENE := "res://scenes/suburban_house.tscn"
const N := 32
const SIGNATURE := {
	"bedroom:teen": ["gaming_desk"], "bedroom:shared": ["bunk_bed"], "bedroom:nursery": ["crib", "changing_table"],
	"bedroom:guest": ["luggage"], "bedroom:gym": ["treadmill", "weight_bench", "dumbbell_rack"], "bedroom:craft": ["sewing_table", "dress_form"],
	"bedroom:music": ["drum_kit", "guitar_amp"], "bedroom:library": ["bookshelf", "armchair"], "bedroom:junk": ["boxes"],
	"family:game_room": ["pool_table", "arcade_cabinet"], "family:home_theater": ["flat_tv"], "family:playroom": ["play_kitchen", "play_tent"],
	"office:gaming": ["gaming_desk"], "office:library": ["bookshelf", "armchair"],
	"garage:workshop": ["table_saw"], "garage:gym": ["squat_rack", "weight_bench"], "garage:band": ["drum_kit"], "garage:hoard": ["boxes"],
}
const SMALL := ["shoe_rack", "console_table", "ironing_board", "drying_rack", "hamper", "aquarium", "armchair", "dartboard", "foosball", "punching_bag", "rocking_chair", "play_tent"]

var fails := 0
var rs
var i := 0
var wait := 0
var uses := {}
var got := {}
var missing := {}
var pieces := {}


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_load()


func _load() -> void:
	if rs:
		rs.free()
		rs = null
	if i >= N:
		_report()
		return
	rs = load(SCENE).instantiate()
	rs.layout_seed = 300 + i
	rs.want_plan = "block"          # (the other plans: layouts_test)
	rs.spawn_enemies = false
	root.add_child(rs)
	wait = 0
	i += 1


func _process(_d: float) -> bool:
	if rs == null:
		return true
	wait += 1
	if wait < 3:
		return false
	var by_room := {}
	for e: Dictionary in rs.furniture_log:
		var r: Dictionary = e.room
		if not by_room.has(r.name):
			by_room[r.name] = {}
		by_room[r.name][e.fn] = true
		pieces[e.fn] = true
	for r: Dictionary in rs.plan:
		if not r.has("use"):
			continue
		var key := "%s:%s" % [r.kind, r.use]
		uses[key] = int(uses.get(key, 0)) + 1
		if SIGNATURE.has(key):
			var have: Dictionary = by_room.get(r.name, {})
			var ok := false
			for fn: String in SIGNATURE[key]:
				ok = ok or have.has(fn)
			if ok:
				got[key] = int(got.get(key, 0)) + 1
			else:
				missing[key] = int(missing.get(key, 0)) + 1
	_load()
	return false


func _report() -> void:
	print("      uses seen: ", uses)
	for key: String in SIGNATURE:
		check(uses.has(key), "%s comes up (%d)" % [key, int(uses.get(key, 0))])
	var all_ok := true
	for key: String in SIGNATURE:
		var n := int(got.get(key, 0)) + int(missing.get(key, 0))
		if n > 0 and float(got.get(key, 0)) / n < 0.7:
			all_ok = false
			print("      %s: its piece in only %d of %d" % [key, int(got.get(key, 0)), n])
	check(all_ok, "a room put to a use nearly always gets its signature piece %s" % str(missing))
	var small_seen := SMALL.filter(func(f): return pieces.has(f))
	check(small_seen.size() >= SMALL.size() - 1, "the new small things turn up (%s)" % str(SMALL.filter(func(f): return not pieces.has(f))))
	var plain := int(uses.get("bedroom:kid", 0)) + int(uses.get("bedroom:adult", 0))
	check(plain > 0, "plenty of houses still have ordinary bedrooms (%d)" % plain)
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
