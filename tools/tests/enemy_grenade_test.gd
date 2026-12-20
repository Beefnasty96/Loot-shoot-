extends SceneTree
## Enemies and grenades, outside the shoot house:
##  - Run: a live grenade lands 2.5 m in front of a hostile: he runs, and by the time
##    it goes he's well away from it or behind something.
##  - Throw: a hostile with an M67 who's lost sight of you (3+ s) at 12 m lobs it onto
##    where he last saw you (lands within a few metres); one fewer on him.
##  - Not spam: with more grenades, neither he nor a second hostile throws again in the
##    next 14 s (his own 25 s cooldown, the squad's 15 s).
## (No Enemy/Player class names: they depend on autoloads.)
## Run: godot --headless --fixed-fps 60 -s tools/tests/enemy_grenade_test.gd

var f := 0
var fails := 0
var rs
var p
var runner
var thrower
var other
var g
var g_start := Vector3.ZERO
var spot := Vector3.ZERO
var floor_y := 0.0
var thrown_at := -1
var tg
var TG


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shoot_house.tscn").instantiate()
	root.add_child(rs)


func _count(e) -> int:
	var n := 0
	for gr in e.model.equipment.grids(true):
		for en in gr.entries:
			if en.item.def.id == "m67":
				n += 1
	return n


func _open_dir(from: Vector3, dist: float) -> Vector3:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	for k in 16:
		var a := TAU * k / 16.0
		var d := Vector3(cos(a), 0, sin(a))
		var end := from + d * dist
		var q := PhysicsRayQueryParameters3D.create(from + Vector3(0, 1.6, 0), end + Vector3(0, 1.6, 0), 1 | 32)
		var q2 := PhysicsRayQueryParameters3D.create(from + Vector3(0, 4.0, 0), end + Vector3(0, 4.0, 0), 1 | 32)
		var dn := PhysicsRayQueryParameters3D.create(end + Vector3(0, 1.0, 0), end + Vector3(0, -1.0, 0), 1)
		if space.intersect_ray(q).is_empty() and space.intersect_ray(q2).is_empty() and not space.intersect_ray(dn).is_empty():
			return d
	return Vector3.ZERO


func _process(_d: float) -> bool:
	f += 1
	if f == 300:
		p = rs.player
		TG = load("res://scripts/weapons/thrown_grenade.gd")
		floor_y = p.global_position.y
		runner = rs.enemies[0]
		thrower = rs.enemies[1]
		other = rs.enemies[2]
		for e in rs.enemies:
			if e != runner and e != thrower and e != other:
				e.queue_free()
		thrower.set_physics_process(false)
		other.set_physics_process(false)
		# The runner, out in the street where the player starts; the player well away and out of the way.
		var start: Vector3 = p.global_position
		runner.global_position = start
		var dir := _open_dir(start, 6.0)
		check(dir != Vector3.ZERO, "open ground to test on")
		runner.rotation.y = atan2(-dir.x, -dir.z)
		p.global_position = start + Vector3(0, -40, 0)
		p.set_physics_process(false)
		g_start = start + dir * 2.5 + Vector3(0, 0.1, 0)
		g = TG.throw_from(rs, g_start, Vector3.ZERO, p)
		g.fuse = 4.0
	if f == 330:
		check(runner.dodging == g, "he sees the grenade")
	if f == 520:
		var d: float = runner.global_position.distance_to(g_start)
		var hidden: bool = not runner._clear(runner.global_position + Vector3(0, 0.6, 0), g_start + Vector3(0, 0.1, 0))
		check(d > 5.0 or (hidden and d > 2.5), "and runs: %.1f m away%s by the time it goes" % [d, ", behind cover" if hidden else ""])
	if f == 560:
		check(not runner.dead, "he got clear")
		# The throw: the thrower stands where the runner started, has lost sight of you; last seen 12 m off.
		runner.set_physics_process(false)
		runner.global_position += Vector3(0, -30, 0)
		var start: Vector3 = Vector3(g_start.x, floor_y, g_start.z)
		var dir := _open_dir(start, 12.0)
		check(dir != Vector3.ZERO, "an open spot 12 m off")
		spot = start + dir * 12.0
		thrower.global_position = start
		thrower.rotation.y = atan2(-dir.x, -dir.z)
		thrower.model.equipment.store(InvItem.create("m67"))
		thrower.set_physics_process(true)
		thrower.awareness = 1.0
		thrower.last_known = spot
		thrower._set_state(4)              # COMBAT
		check(_count(thrower) >= 1, "he has a grenade (%d)" % _count(thrower))
		tg = _count(thrower)
	if f > 560 and f < 1700 and thrown_at < 0:
		thrower.awareness = 1.0
		thrower.last_known = spot
		if thrower.throws > 0:
			thrown_at = f
	if thrown_at > 0 and f == thrown_at + 1:
		var gs: Array = rs.get_tree().get_nodes_in_group("grenade")
		check(gs.size() == 1 and gs[0].thrower == thrower, "he throws it (after %.1f s unseen)" % ((thrown_at - 560) / 60.0))
		check(_count(thrower) == tg - 1, "one fewer on him")
		g = gs[0] if gs.size() > 0 else null
		if g:
			g.fuse = 30.0           # let it land and settle
		# More grenades for him, and some for another hostile right beside him.
		for i in 3:
			thrower.model.equipment.store(InvItem.create("m67"))
		other.model.equipment.store(InvItem.create("m67"))
		other.global_position = thrower.global_position + Vector3(1.0, 0, 0)
		other.set_physics_process(true)
	if thrown_at > 0 and f == thrown_at + 150:
		var land: Vector3 = g.global_position if g else Vector3.INF
		var miss := Vector2(land.x - spot.x, land.z - spot.z).length()
		check(miss < 4.0, "it lands %.1f m from where he last saw you" % miss)
		g.queue_free()
	if thrown_at > 0 and f > thrown_at + 1 and f < thrown_at + 840:
		for e in [thrower, other]:
			e.awareness = 1.0
			e.last_known = spot
			if e.state != 4 and e.state != 5:
				e._set_state(4)
	if thrown_at > 0 and f == thrown_at + 840:
		check(thrower.throws == 1 and other.throws == 0, "no more throws for 14 s (his %d, the other's %d)" % [thrower.throws, other.throws])
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	if f == 1800:
		check(false, "he never threw")
		print("FAILS: %d" % fails)
		quit(1)
	return false
