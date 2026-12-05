extends SceneTree
## Snap to cover: A at a counter ducks you behind it (below its top, so the AI
## has nothing to see), L2 brings you up over it and letting go ducks you back,
## the stick slides you along it and stops at its end, pulling away leaves; A at a
## wall near its edge stands you against it and L2 steps you out round the edge
## leaning, then back; a wall under a window is low cover up to the sill (glass
## doesn't count); a wall with no edge close by gives no peek; open space offers
## no cover; A again leaves.
## Run: godot --headless --fixed-fps 60 -s tools/tests/cover_test.gd

var fails := 0
var f := 0
var world: Node3D
var p
var step := 0
var t0 := 0
var mark := Vector3.ZERO

# The set (player faces -Z at each spot):
#   counter  1.0 m tall, 3 m wide (x -1.5..1.5), front face at z = 0
#   wall     2.6 m tall, x 6..9, front face at z = 0 (free edge at x = 6)
#   window   wall 0.9 m tall at x 12..15, glass above to 2.2 m, front face z = 0
#   long wall x 20..30, 2.6 m tall (no edge near its middle)


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _box(size: Vector3, pos: Vector3, material := "") -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	b.position = pos
	if material != "":
		b.set_meta("material", material)
	world.add_child(b)


func _initialize() -> void:
	world = Node3D.new()
	root.add_child(world)
	_box(Vector3(80, 1, 40), Vector3(10, -0.5, 0), "concrete")
	_box(Vector3(3, 1.0, 0.8), Vector3(0, 0.5, -0.4), "wood")
	_box(Vector3(3, 2.6, 0.3), Vector3(7.5, 1.3, -0.15), "drywall")
	_box(Vector3(3, 0.9, 0.3), Vector3(13.5, 0.45, -0.15), "drywall")
	_box(Vector3(3, 1.3, 0.05), Vector3(13.5, 1.55, -0.15), "glass")
	_box(Vector3(10, 2.6, 0.3), Vector3(25, 1.3, -0.15), "drywall")
	p = load("res://scripts/player.gd").new()
	p.position = Vector3(0, 0.05, 1.0)
	world.add_child(p)


func _press(action: String, on := true) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = on
	p._unhandled_input(e)


func _place(at: Vector3) -> void:
	if p.cover.active:
		p.cover.leave()
	p.global_position = at
	p.rotation.y = 0.0
	p.velocity = Vector3.ZERO


func _process(_dt: float) -> bool:
	f += 1
	if f < 5:
		return false
	match step:
		0:
			_place(Vector3(0, 0.05, 0.75))
			_next()
		1:
			if f - t0 == 12:
				var c: Dictionary = p.cover.probe()
				check(not c.is_empty() and c.low and absf(c.top - 1.0) < 0.08, "a 1 m counter in front is low cover (top %.2f m)" % c.get("top", -1.0))
				check(not p.cover_hint.is_empty(), "the HUD is told A would take cover")
				_press("interact")
				_next()
		2:
			if f - t0 == 70:
				check(p.cover.active and p.ducked, "A snaps you to it and ducks you behind it")
				var eye: float = p.head.position.y
				var body: float = p._height
				check(eye < 1.0 and body < 1.0, "ducked below its top (eyes %.2f m, body %.2f m)" % [eye, body])
				var sk: Skeleton3D = p.character.skeleton
				var head_y: float = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head")).origin).y
				check(head_y + 0.2 < 1.0, "the body's head (and its hitbox) is down below the top too (%.2f m)" % head_y)
				var hs: Array = p.target_heights()
				check(hs.all(func(h): return h < 1.0), "the AI looks for you only below the top (%s)" % str(hs))
				var dz: float = p.global_position.z
				check(absf(dz - (p.RADIUS + p.cover.GAP)) < 0.08, "tight against its face (%.2f m out)" % dz)
				Input.action_press("aim")
				p.aiming = true
				_next()
		3:
			if f - t0 == 40:
				check(not p.ducked and p.head.position.y > 1.25, "L2 brings you up over it (eyes %.2f m)" % p.head.position.y)
				Input.action_release("aim")
				_next()
		4:
			if f - t0 == 40:
				check(p.ducked and p.head.position.y < 1.0, "let go and you duck back down")
				Input.action_press("move_right")
				_next()
		5:
			if f - t0 == 150:
				Input.action_release("move_right")
				var x: float = p.global_position.x
				check(p.cover.active and x > 0.6 and x < 1.5 - p.cover.EDGE_STOP + 0.1, "the stick slides you along it and stops short of its end (x %.2f)" % x)
				Input.action_press("move_back")
				_next()
		6:
			if f - t0 == 20:
				Input.action_release("move_back")
				check(not p.cover.active and not p.ducked, "pulling away leaves cover")
				_place(Vector3(6.6, 0.05, 0.75))
				_next()
		7:
			if f - t0 == 12:
				var c: Dictionary = p.cover.probe()
				check(not c.is_empty() and not c.low, "a wall is high cover (top %.2f m)" % c.get("top", -1.0))
				_press("interact")
				_next()
		8:
			if f - t0 == 30:
				check(p.cover.active and not p.ducked, "A stands you against the wall")
				mark = p.global_position
				var e: float = minf(p.cover.edge(-1), p.cover.edge(1))
				check(e < p.cover.PEEK_REACH, "its edge is close enough to peek round (%.2f m)" % e)
				Input.action_press("aim")
				p.aiming = true
				_next()
		9:
			if f - t0 == 45:
				var x: float = p.global_position.x
				check(x < 6.0 - 0.1, "L2 steps you out past the edge (x %.2f)" % x)
				check(p.lean < -0.5, "and leans you round it (lean %.2f)" % p.lean)
				Input.action_release("aim")
				_next()
		10:
			if f - t0 == 45:
				check(p.global_position.distance_to(mark) < 0.12 and absf(p.lean) < 0.2, "let go and you step back in behind it")
				_press("interact")
				_next()
		11:
			if f - t0 == 5:
				check(not p.cover.active, "A again leaves cover")
				_place(Vector3(13.5, 0.05, 0.75))
				_next()
		12:
			if f - t0 == 12:
				var c: Dictionary = p.cover.probe()
				check(not c.is_empty() and c.low and absf(c.top - 0.9) < 0.08, "a wall under a window is low cover up to the sill (top %.2f m)" % c.get("top", -1.0))
				_place(Vector3(25, 0.05, 0.75))
				_next()
		13:
			if f - t0 == 12:
				_press("interact")
				Input.action_press("aim")
				p.aiming = true
				_next()
		14:
			if f - t0 == 40:
				check(p.cover.active and p.cover.side == 0 and absf(p.global_position.x - 25.0) < 0.1, "a wall with no edge close by gives no peek")
				Input.action_release("aim")
				p.aiming = false
				_place(Vector3(40, 0.05, 5))
				_next()
		15:
			if f - t0 == 12:
				check(p.cover.probe().is_empty() and p.cover_hint.is_empty(), "open space offers no cover")
				print("%d failure(s)" % fails)
				quit(1 if fails else 0)
	return false


func _next() -> void:
	step += 1
	t0 = f
