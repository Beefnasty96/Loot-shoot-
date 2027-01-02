extends SceneTree
## The laptop's job board: every mission map type comes up, no place twice on a board,
## never the test house, the range, the strip mall or the cabin.
## Run: godot --headless --fixed-fps 60 -s tools/tests/map_offers_test.gd

var fails := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	var P = root.get_node("Profiles")
	var seen := {}
	var twice := 0
	var bad := 0
	for i in 200:
		var p := Profile.new()
		P.roll_offers(p)
		var here := {}
		for o: Dictionary in p.offers:
			var id := String(o.type)
			seen[id] = int(seen.get(id, 0)) + 1
			if here.has(id):
				twice += 1
			here[id] = true
			if MapTypes.get_type(id).is_empty() or not MapTypes.get_type(id).ready:
				bad += 1
	print("  boards: ", seen)
	# (About 80 each with nine maps to share them; 45 is five deviations down.)
	for t: Dictionary in MapTypes.available():
		check(int(seen.get(t.id, 0)) > 45, "%s comes up (%d jobs in 200 boards)" % [t.name, int(seen.get(t.id, 0))])
	check(twice == 0, "no place twice on one board")
	check(bad == 0 and not seen.has("shoot_house") and not seen.has("shooting_range") and not seen.has("strip_mall") and not seen.has("stash_house"),
		"only mission maps: no test house, range, strip mall or cabin")
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)
