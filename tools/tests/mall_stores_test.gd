extends SceneTree
## Mall stores are varied: across a handful of generated malls every kind of store
## comes up, each new kind is fitted out with its own fixtures (a pharmacy has its
## pharmacy counter, a record store its record bins...), no two stores in a mall
## share a name, and the concourse kiosks sell different things.
## Run: godot --headless --fixed-fps 60 -s tools/tests/mall_stores_test.gd

const SCENE := "res://scenes/mall.tscn"
const SEEDS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
## The fixture that shows what a store is.
const SIGNATURE := {
	pharmacy = ["pharmacy_counter"], music = ["record_bin"], phones = ["phone_wall"], pets = ["pet_pens", "aquarium"],
	optical = ["frame_wall"], beauty = ["cosmetics_wall"], home = ["home_display"], kids = ["clothing_rail", "round_rack"],
	hats = ["hat_wall", "sunglass_spinner"], candy = ["pick_n_mix"], formal = ["mirror_platform", "gown_form", "fitting_rooms"],
	photo = ["photo_backdrop"],
}

var fails := 0
var rs
var idx := -1
var wait := 0
var kinds := {}
var missing: Array = []
var dup_names: Array = []
var stores_seen := 0
var kiosks := 0
var massage := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _load(seed_v: int) -> void:
	if rs:
		rs.free()
	rs = load(SCENE).instantiate()
	rs.layout_seed = seed_v
	rs.want_plan = "block"          # (the other plans: layouts_test)
	rs.spawn_enemies = false
	root.add_child(rs)
	wait = 0


func _initialize() -> void:
	_next()


func _next() -> void:
	idx += 1
	if idx < SEEDS.size():
		_load(SEEDS[idx])


func _tally() -> void:
	var names := {}
	for r: Dictionary in rs.stores:
		stores_seen += 1
		kinds[r.shop] = kinds.get(r.shop, 0) + 1
		if r.shop != "vacant":
			if names.has(r.sign):
				dup_names.append("seed %d: %s" % [SEEDS[idx], r.sign])
			names[r.sign] = true
		if SIGNATURE.has(r.shop):
			var fns: Array = SIGNATURE[r.shop]
			if not rs.furniture_log.any(func(e): return e.room == r and e.fn in fns):
				missing.append("seed %d %s %s (%.1f x %.1f m)" % [SEEDS[idx], r.shop, r.sign, r.x1 - r.x0, r.z1 - r.z0])
	for e: Dictionary in rs.furniture_log:
		if e.fn == "kiosk_cart":
			kiosks += 1
		elif e.fn == "massage_chair":
			massage += 1


func _process(_d: float) -> bool:
	wait += 1
	if idx < SEEDS.size():
		if wait == 3:
			_tally()
			_next()
		return false
	var all_kinds: Array = rs.SHOPS.keys()
	var absent := all_kinds.filter(func(k): return not kinds.has(k))
	print("      %d stores in %d malls: %s" % [stores_seen, SEEDS.size(), str(kinds)])
	check(absent.is_empty(), "every kind of store comes up (%d kinds; missing %s)" % [all_kinds.size(), str(absent)])
	check(missing.is_empty(), "every new kind of store has its own fixtures %s" % ("" if missing.is_empty() else str(missing)))
	check(dup_names.is_empty(), "no two stores in a mall share a name %s" % ("" if dup_names.is_empty() else str(dup_names)))
	var apparel_share := float(kinds.get("apparel", 0)) / maxf(1.0, stores_seen)
	check(apparel_share < 0.3, "clothing stores are no longer most of the mall (%d%%)" % roundi(apparel_share * 100.0))
	check(kiosks >= 10 and massage >= 1, "kiosks down the concourse (%d), massage chairs now and then (%d)" % [kiosks, massage])
	print("%d failure(s)" % fails)
	quit(1 if fails else 0)
	return true
