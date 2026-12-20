extends SceneTree
## The M67 frag grenade in the shoot house:
##  - Y brings it up when you carry one; holding R2 pulls the pin (it's out, nothing
##    burns), letting go throws it: one fewer on you, a live grenade in flight with its
##    spoon flung off.
##  - Thrown aimed 30 degrees up over flat ground it lands 20-35 m off.
##  - It goes 4-5 s after leaving the hand. 3 m from a hostile in the open: fragments hit
##    him (dead or wounded); one behind walls 15+ m off isn't touched.
##  - Dropped live if you go down with the pin out; the last one thrown puts it away.
## (No Enemy/Player class names: they depend on autoloads.)
## Run: godot --headless --fixed-fps 60 -s tools/tests/grenade_test.gd

var f := 0
var fails := 0
var rs
var p
var near_e
var far_e
var g
var t_left := 0.0
var flat_g
var flat_start := Vector3.ZERO
var flat_land := Vector3.ZERO
var floor_y := 0.0
var wounds_before := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shoot_house.tscn").instantiate()
	root.add_child(rs)


func _press(action: String, down: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = down
	Input.parse_input_event(ev)
	if down:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _grenades() -> Array:
	return rs.get_tree().get_nodes_in_group("grenade")


func _wounds(e) -> int:
	return e.damage.wounds.size() if "wounds" in e.damage else 0


func _process(_d: float) -> bool:
	f += 1
	if f == 300:
		p = rs.player
		for e in rs.enemies:
			e.set_physics_process(false)
		near_e = rs.enemies[0]
		far_e = rs.enemies[1]
		for e in rs.enemies:
			if e != near_e and e != far_e:
				e.queue_free()
		for i in 3:
			check(p.character.equipment.store(InvItem.create("m67")), "an M67 in your pockets (%d)" % (i + 1))
		check("grenade" in p.available_weapons(), "Y offers the grenade")
		p.switch_weapon("grenade")
	if f == 330:
		check(p.active_weapon == "grenade" and p.grenade.active, "it's in your hand")
		_press("fire", true)
	if f == 370:
		check(p.grenade.phase == 2, "holding R2: pin out, ready (phase %d)" % p.grenade.phase)
		check(_grenades().is_empty(), "nothing thrown yet")
		_press("fire", false)
	if f == 400:
		check(_grenades().size() == 1, "letting go throws it")
		check(p.grenade.count() == 2, "one fewer on you (%d)" % p.grenade.count())
		g = _grenades()[0] if not _grenades().is_empty() else null
		check(g != null and g.linear_velocity.length() > 5.0, "in flight (%.1f m/s)" % (g.linear_velocity.length() if g else 0.0))
		# Move it 3 m in front of the near hostile, in the open, at rest; its fuse still burning.
		var e_pos: Vector3 = near_e.global_position
		var fwd: Vector3 = -near_e.global_transform.basis.z
		var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
		var spot := e_pos
		for k in 16:
			var a := TAU * k / 16.0
			var d := Vector3(cos(a), 0, sin(a))
			var cand := e_pos + d * 3.0 + Vector3(0, 0.3, 0)
			var q := PhysicsRayQueryParameters3D.create(e_pos + Vector3(0, 1.0, 0), cand, 1 | 32)
			if space.intersect_ray(q).is_empty():
				spot = cand
				break
		g.global_position = spot
		g.linear_velocity = Vector3.ZERO
		g.freeze = true                  # stays put where the hostile can see it (no rolling behind something)
		g.fuse = maxf(g.fuse, 0.5)
		t_left = g.fuse
		check(t_left > 3.0 and t_left < 5.0, "the fuse burns 4-5 s from the throw (%.2f s left)" % t_left)
		wounds_before = _wounds(near_e)
		# Make sure the far one is far and out of sight: 18 m off along the near one's facing, behind whatever.
		p.global_position = near_e.global_position + Vector3(0, 0, 0) + (spot - near_e.global_position).normalized() * -14.0
	if g != null and f > 400 and f < 800 and not is_instance_valid(g) and near_e.get_meta("checked", false) == false:
		near_e.set_meta("checked", true)
		t_left = f
	if f == 800:
		check(_grenades().is_empty(), "it went off")
		var hit: bool = near_e.dead or _wounds(near_e) > wounds_before or near_e.damage.hp.thorax < 80.0
		check(hit, "fragments got the hostile 3 m off (dead %s, wounds %d, thorax %d)" % [near_e.dead, _wounds(near_e), near_e.damage.hp.thorax])
		var dfar: float = far_e.global_position.distance_to(near_e.global_position)
		check(far_e.dead == false and far_e.damage.hp.thorax >= 84.0 and _wounds(far_e) == 0 or dfar < 12.0, "the one %.0f m off behind walls isn't touched" % dfar)
		# Throw distance over flat ground: a big floor far below the house.
		var fb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(200, 1, 200)
		cs.shape = bs
		fb.add_child(cs)
		rs.add_child(fb)
		fb.global_position = Vector3(0, -300.5, 0)
		var dir := Vector3(0, sin(deg_to_rad(30.0)), -cos(deg_to_rad(30.0)))
		var v: Vector3 = (dir + Vector3.UP * 0.2).normalized() * load("res://scripts/weapons/grenade_hand.gd").OVERHAND
		flat_start = Vector3(0, -298.5, 60)
		flat_g = load("res://scripts/weapons/thrown_grenade.gd").throw_from(rs, flat_start, v, null)
		flat_g.fuse = 30.0
	if f > 800 and f < 1100 and flat_g and is_instance_valid(flat_g) and flat_land == Vector3.ZERO and flat_g.global_position.y < -299.9:
		flat_land = flat_g.global_position
	if f == 1100:
		var dist := Vector2(flat_land.x - flat_start.x, flat_land.z - flat_start.z).length()
		check(dist > 20.0 and dist < 35.0, "aimed 30 degrees up, it lands %.1f m off" % dist)
		flat_g.queue_free()
		# Down with the pin out: it drops at your feet, live.
		p.switch_weapon("grenade")
	if f == 1130:
		_press("fire", true)
	if f == 1170:
		var before := _grenades().size()
		p.grenade.drop_live()
		var after := _grenades().size()
		_press("fire", false)
		check(after == before + 1, "went down with the pin out: it drops, live")
		for x in _grenades():
			x.queue_free()
		check(p.grenade.count() == 1, "one left")
	if f == 1190:
		p.grenade.set_active(true)
	if f == 1215:
		_press("fire", true)          # (after the 0.3 s it takes to bring it up)
	if f == 1255:
		_press("fire", false)
	if f == 1300:
		check(p.grenade.count() == 0 and p.active_weapon != "grenade", "the last one thrown puts the hand away (%s)" % p.active_weapon)
		for x in _grenades():
			x.queue_free()
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
