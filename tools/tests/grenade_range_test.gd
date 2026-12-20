extends SceneTree
## A grenade next to the range's people (not hostiles) hurts them too: the blast and the
## fragments go for every character, not only the player and enemies. One of the loot-test
## row 1.5 m from an M67 is hit; one 20 m off isn't.
## Run: godot --headless --fixed-fps 60 -s tools/tests/grenade_range_test.gd

var f := 0
var fails := 0
var rs
var near
var far
var hp0 := 0.0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shooting_range.tscn").instantiate()
	root.add_child(rs)


func _hurt(n) -> bool:
	return n.dead or n.damage.wounds.size() > 0 or n.damage.hp.thorax < 85.0


func _process(_d: float) -> bool:
	f += 1
	if f == 10:
		var row: Array = []
		for n in rs.get_tree().get_nodes_in_group("npc"):
			if not n.is_in_group("enemy"):
				row.append(n)
		check(row.size() >= 5, "the range has people who aren't hostiles (%d)" % row.size())
		near = row[0]
		row.sort_custom(func(a, b): return a.global_position.distance_to(near.global_position) > b.global_position.distance_to(near.global_position))
		far = row[0]
		check(not _hurt(near) and not _hurt(far), "unhurt to start")
		var at: Vector3 = near.global_position + (-near.global_transform.basis.z) * 1.5 + Vector3(0, 0.05, 0)
		load("res://scripts/combat/explosion.gd").detonate(rs, at, Vector3.UP, 0.18, null, 2000, "frag_blast")
	if f == 70:
		check(near.dead or near.damage.wounds.size() >= 4, "1.5 m from it: riddled, not one lucky fragment (dead %s, wounds %d, thorax %.0f)" % [near.dead, near.damage.wounds.size(), near.damage.hp.thorax])
		var d: float = far.global_position.distance_to(near.global_position)
		check(d < 15.0 or not _hurt(far), "%.0f m off: untouched" % d)
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
