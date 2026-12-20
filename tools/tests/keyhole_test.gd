extends SceneTree
## Peeking through a keyhole, in the shoot house:
##  - Standing at a closed door, L2 just aims; the prompt offers no peek.
##  - Crouched, the prompt offers it and L2 puts your eye to the keyhole: a camera just
##    under the knob on the far side, looking away from you, current; the keyhole mask up.
##  - A hostile standing in the room beyond is in view through it.
##  - The stick turns your eye only so far (35° / 20°) and your body not at all; you
##    can't move or shoot.
##  - Letting go of L2 ends it (your own camera back); so does standing up, and so does
##    the door being opened.
## (No Enemy/Player class names: they depend on autoloads.)
## Run: godot --headless --fixed-fps 60 -s tools/tests/keyhole_test.gd

var f := 0
var fails := 0
var rs
var p
var d
var side := Vector3.ZERO
var e
var yaw0 := 0.0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shoot_house.tscn").instantiate()
	root.add_child(rs)


func _face(at: Vector3) -> void:
	var eye: Vector3 = p.fp_camera.global_position
	var v := at - eye
	p.rotation.y = atan2(-v.x, -v.z)
	p.pitch = rad_to_deg(atan2(v.y, Vector2(v.x, v.z).length()))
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


func _process(_d: float) -> bool:
	f += 1
	if f == 300:
		p = rs.player
		var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
		for door in rs.get_tree().get_nodes_in_group("door"):
			if door.is_open:
				continue
			var dp: Vector3 = door.interact_point()
			var n: Vector3 = door.global_transform.basis.z
			n = Vector3(n.x, 0, n.z).normalized()
			var ok := true
			for sv in [n, -n]:
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(dp + sv * 3.0, dp, 1)).is_empty():
					ok = false
			if ok:
				d = door
				side = n
				break
		check(d != null, "a closed door with room both sides")
		for x in rs.enemies:
			x.set_physics_process(false)
		e = rs.enemies[0]
		for x in rs.enemies:
			if x != e:
				x.queue_free()
		var dp: Vector3 = d.interact_point()
		var floor_y: float = dp.y - 1.0
		e.global_position = Vector3(dp.x, floor_y, dp.z) - side * 2.5
		p.global_position = Vector3(dp.x, floor_y, dp.z) + side * 0.8
		p.velocity = Vector3.ZERO
	if f == 330:
		_face(d.interact_point())
		check(p.interact_target() == d, "looking at the door")
		check(not d.prompt().contains("keyhole"), "standing: no peek offered")
		_press("aim", true)
	if f == 340:
		check(not p.keyhole.active and p.aiming, "standing, L2 just aims")
		_press("aim", false)
		p._set_crouch(true)
	if f == 380:
		_face(d.interact_point() + Vector3(0, -0.2, 0))
		check(d.prompt().contains("L2: peek through the keyhole"), "crouched: \"%s\"" % d.prompt())
		_press("aim", true)
	if f == 390:
		var k = p.keyhole
		check(k.active and k.cam != null and k.cam.current, "L2 puts your eye to the keyhole")
		check(not p.aiming, "not aiming")
		var cp: Vector3 = k.cam.global_position
		var dp: Vector3 = d.interact_point()
		check((cp - dp).dot(side) < 0.0, "the view's from the far side")
		check(absf(cp.y - (dp.y - 1.0) - 0.84) < 0.05, "just under the knob (%.2f m up)" % (cp.y - (dp.y - 1.0)))
		var fwd: Vector3 = -k.cam.global_basis.z
		check(fwd.dot(-side) > 0.9, "looking away from you, into the room")
		var target: Vector3 = e.global_position + Vector3(0, 1.0, 0)
		var to := (target - cp).normalized()
		check(rad_to_deg(fwd.angle_to(to)) < 30.0 and k.cam.is_position_in_frustum(target), "the hostile beyond is in view")
		check(k._layer.visible, "framed by the keyhole")
		check(rs.get_tree().get_first_node_in_group("hud").visible == false, "the HUD's out of the way")
		yaw0 = p.rotation.y
		p._turn(90.0, 60.0)
		check(absf(k._yaw - 35.0) < 0.01 and absf(k._pitch - 20.0) < 0.01, "the stick turns your eye only so far (%.0f / %.0f)" % [k._yaw, k._pitch])
		check(is_equal_approx(p.rotation.y, yaw0), "and not your body")
		check(not p.can_act() and p._move_input() == Vector2.ZERO, "no moving or shooting while you peek")
	if f == 400:
		_press("aim", false)
	if f == 410:
		check(not p.keyhole.active and p.fp_camera.current, "letting go of L2 ends it, your own view back")
		check(rs.get_tree().get_first_node_in_group("hud").visible, "and the HUD")
		_press("aim", true)
	if f == 420:
		check(p.keyhole.active, "again")
		p._set_crouch(false)
	if f == 430:
		check(not p.keyhole.active, "standing up ends it")
		p._set_crouch(true)
		_press("aim", false)
	if f == 460:
		_press("aim", true)
	if f == 470:
		check(p.keyhole.active, "and again")
		d.toggle(p.global_position)
	if f == 480:
		check(not p.keyhole.active, "the door opening ends it")
		_press("aim", false)
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
