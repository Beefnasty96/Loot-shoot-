extends SceneTree
## The C4 breaching charge, end to end in the shoot house:
##  - Holding A at a door with C4 on you sticks a charge on (a tap still opens it), the
##    clacker comes out, the prompt offers to take it back; holding A again takes it back.
##  - Placed again and fired with the clacker from 3.5 m off to the side: the door comes
##    apart, the hostile standing 0.8 m behind it is dead or badly hurt, one far away
##    behind walls isn't hurt but heard it, you're fine but your ears ring, and the
##    clacker goes away (back to the pistol).
##  - A charge set to a 5 s timer doesn't need the clacker: it goes by itself.
##  - Y on a charge in the inventory cycles its setting; the setting saves.
## (No Enemy/Player class names here: they depend on autoloads.)
## Run: godot --headless --fixed-fps 60 -s tools/tests/c4_test.gd

var f := 0
var fails := 0
var rs
var p
var doors: Array = []          # [{door, side}] doors with floor on both sides
var near_e
var far_e
var d1
var s1 := Vector3.ZERO
var d2
var s2 := Vector3.ZERO
var floor_y := 0.0
var c4_before := 0
var hp_before := 0.0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shoot_house.tscn").instantiate()
	root.add_child(rs)


func _face(at: Vector3) -> void:
	var eye: Vector3 = p.fp_camera.global_position
	var d := at - eye
	p.rotation.y = atan2(-d.x, -d.z)
	p.pitch = rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length()))
	p._process(0.0)


func _press(action: String, down: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = down
	Input.parse_input_event(ev)
	if down:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _count_c4() -> int:
	var n := 0
	for g in p.character.equipment.grids(true):
		for e in g.entries:
			if e.item.def.id == "c4_charge":
				n += 1
	return n


func _stand(door, side: Vector3, dist: float) -> Vector3:
	var dp: Vector3 = door.interact_point()
	return Vector3(dp.x, floor_y, dp.z) + side * dist


func _process(_d: float) -> bool:
	f += 1
	if f == 300:
		check(rs.is_loaded, "the shoot house is loaded")
		p = rs.player
		var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
		for d in rs.get_tree().get_nodes_in_group("door"):
			if d.ballistic == "steel_door":
				continue
			var dp: Vector3 = d.interact_point()
			var n: Vector3 = d.global_transform.basis.z
			n = Vector3(n.x, 0, n.z).normalized()
			var ok := true
			for sv in [n, -n]:
				var stand: Vector3 = dp + sv * 1.6
				var q := PhysicsRayQueryParameters3D.create(stand, dp, 1)
				var q2 := PhysicsRayQueryParameters3D.create(stand + Vector3(0, 0.5, 0), stand + Vector3(0, -1.5, 0), 1)
				if not space.intersect_ray(q).is_empty() or space.intersect_ray(q2).is_empty():
					ok = false
			if ok and not d.is_open:
				doors.append({door = d, side = n})
		check(doors.size() >= 2, "found two closed doors with floor both sides (%d)" % doors.size())
		d1 = doors[0].door
		s1 = doors[0].side
		d2 = doors[1].door
		s2 = doors[1].side
		floor_y = d1.interact_point().y - 1.0
		for e in rs.enemies:
			e.set_physics_process(false)        # stand still for the test
		near_e = rs.enemies[0]
		far_e = rs.enemies[1]
		for e in rs.enemies:
			if e != near_e and e != far_e:
				e.queue_free()
		near_e.global_position = _stand(d1, -s1, 0.8)
		far_e.global_position = _stand(d1, s1, 14.0) if true else Vector3.ZERO
		far_e.global_position = Vector3(far_e.global_position.x, floor_y, far_e.global_position.z)
		# Two charges on the clacker and one on a timer in your pockets.
		# (A charge is 1x2, like a rifle magazine: it needs a pack or a rig.)
		p.character.equipment.equip(GearInstance.create("backpack", 0))
		check(p.character.equipment.store(InvItem.create("c4_charge")) and p.character.equipment.store(InvItem.create("c4_charge")), "two clacker charges in the pack")
		var timed := InvItem.create("c4_charge")
		timed.set_meta("timer", 5)
		check(p.character.equipment.store(timed), "and a 5 s one")
		c4_before = _count_c4()
		p.global_position = _stand(d1, s1, 1.2)
		p.velocity = Vector3.ZERO
	if f == 330:
		_face(d1.interact_point())
		check(p.interact_target() == d1, "looking at the door")
		check(d1.prompt().contains("hold A: place C4 (clacker)"), "the prompt offers the charge: \"%s\"" % d1.prompt())
		# A tap still opens it.
		_press("interact", true)
	if f == 333:
		_press("interact", false)
	if f == 360:
		check(d1.is_open, "a tap of A still opens the door")
		d1.close()
	if f == 420:
		_face(d1.interact_point())
		_press("interact", true)            # hold...
	if f == 480:
		_press("interact", false)
		var c = p.own_charge_on(d1)
		check(c != null, "holding A sticks a charge on the door")
		check(c != null and c.fuse == 0.0, "set to the clacker")
		check(_count_c4() == c4_before - 1, "one C4 fewer on you")
		check(p.active_weapon == "detonator", "the clacker's in your hands (%s)" % p.active_weapon)
		check(c != null and c.face().dot(s1) > 0.9, "it's on your side of the door, facing you")
		check(d1.prompt().contains("take C4 back"), "the prompt offers to take it back")
	if f == 500:
		_face(d1.interact_point())
		_press("interact", true)
	if f == 560:
		_press("interact", false)
		check(p.own_charge_on(d1) == null and _count_c4() == c4_before, "holding A again takes it back")
		check(p.active_weapon != "detonator", "and puts the clacker away (%s)" % p.active_weapon)
	if f == 580:
		_face(d1.interact_point())
		_press("interact", true)
	if f == 640:
		_press("interact", false)
		check(p.own_charge_on(d1) != null and p.active_weapon == "detonator", "set again")
		# Step back 3.5 m and off to the side, in view of the door.
		var wall_dir: Vector3 = d1.global_transform.basis.x.normalized()
		var spot: Vector3 = _stand(d1, s1, 3.5) + wall_dir * 0.8
		p.global_position = spot
		p.velocity = Vector3.ZERO
		hp_before = p.vitals.damage.hp.thorax
	if f == 660:
		var n: int = p.detonator.squeeze()
		check(n == 1, "the clacker fires the charge (%d)" % n)
	if f == 680:
		check(d1.broken, "the door comes apart")
		var near_bad: bool = near_e.dead or near_e.damage.hp.thorax < 60.0 or near_e.damage.lungs_hit.size() > 0
		check(near_bad, "the hostile 0.8 m behind it is dead or badly hurt (dead %s, thorax %d, lungs %d)" % [near_e.dead, near_e.damage.hp.thorax, near_e.damage.lungs_hit.size()])
		check(not far_e.dead and far_e.damage.hp.thorax >= 84.0, "the one far off behind walls isn't hurt (%d)" % far_e.damage.hp.thorax)
		check(far_e.awareness > 0.3, "but heard it (awareness %.2f)" % far_e.awareness)
		check(not p.vitals.dead and p.vitals.damage.hp.thorax >= hp_before - 15.0, "you're fine at 3.5 m (thorax %d -> %d)" % [hp_before, p.vitals.damage.hp.thorax])
		check(p.ears_ringing > 0.5, "your ears ring (%.1f s)" % p.ears_ringing)
	if f == 760:
		check(p.active_weapon != "detonator", "the clacker's put away after (%s)" % p.active_weapon)
		# The timer charge on the second door.
		p.global_position = _stand(d2, s2, 1.2)
		p.velocity = Vector3.ZERO
	if f == 780:
		_face(d2.interact_point())
		check(d2.prompt().contains("place C4"), "at the next door: %s" % d2.prompt())
		# Use the timed one: put the other clacker charge away first.
		var found = p._find_c4()
		while not found.is_empty() and int(found.item.get_meta("timer", 0)) == 0:
			found.grid.remove(found.item)
			found = p._find_c4()
		check(not found.is_empty() and int(found.item.get_meta("timer", 0)) == 5, "the timed charge is next")
		_press("interact", true)
	if f == 840:
		_press("interact", false)
		var c = p.own_charge_on(d2)
		check(c != null and c.fuse == 5.0, "a 5 s charge on the door")
		check(p.active_weapon != "detonator", "no clacker for a timer charge")
		p.global_position = _stand(d2, s2, 6.0)
		p.velocity = Vector3.ZERO
	if f == 1080:
		check(not d2.broken, "still counting at 4 s")
	if f == 1160:
		check(d2.broken, "it goes by itself after 5 s")
		# Y on a C4 in the inventory cycles the setting; the setting saves.
		var it := InvItem.create("c4_charge")
		var ts: Array = load("res://scripts/weapons/breach_charge.gd").TIMERS
		check(ts == [0, 5, 10, 20], "settings: clacker, 5, 10, 20 s")
		it.set_meta("timer", 10)
		var back := SaveCodec.item_from(SaveCodec.item_to(it))
		check(int(back.get_meta("timer", 0)) == 10, "a 10 s setting survives a save")
		check(it.label() == "10s" and InvItem.create("c4_charge").label() == "clk", "the tile shows the setting")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
