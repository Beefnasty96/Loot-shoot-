extends SceneTree
## Supply caches and the Jackpot weapons crate can be opened: standing next to one and
## looking at it, it's what you'd use (A: search ...), on every map type. Caches sit beside
## a guard post, not on it, and a body lying across one doesn't hide it.
## Run: godot --headless --fixed-fps 60 -s tools/tests/cache_open_test.gd

const SCENES := ["res://scenes/suburban_house.tscn", "res://scenes/school.tscn", "res://scenes/bank.tscn", "res://scenes/hospital.tscn"]

var fails := 0
var rs
var idx := -1
var wait := 0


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
	if idx >= SCENES.size():
		print("FAILS: %d" % fails)
		quit(1 if fails else 0)
		return
	rs = load(SCENES[idx]).instantiate()
	rs.layout_seed = 3
	root.add_child(rs)
	wait = 0


## Stand 1 m off the container, look at its middle, and see what the crosshair finds.
func _can_open(c: Node3D) -> bool:
	var p = rs.player
	var mid: Vector3 = c.global_position + Vector3(0, 0.15, 0)
	var best := false
	for a in 8:
		var dir := Vector3(sin(TAU * a / 8.0), 0, cos(TAU * a / 8.0))
		p.global_position = c.global_position + dir * 1.0
		p.velocity = Vector3.ZERO
		p.look_toward(mid)
		if p.look_target() == c:
			best = true
			break
	return best


func _pt(at: Vector3) -> PhysicsPointQueryParameters3D:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = at
	q.collision_mask = 1
	return q


func _process(_d: float) -> bool:
	if rs == null:
		return true
	wait += 1
	if wait == 4:
		var tag: String = SCENES[idx].get_file().get_basename()
		for e in rs.enemies:
			e.process_mode = Node.PROCESS_MODE_DISABLED
		check(not rs.caches.is_empty(), "%s: has supply caches (%d)" % [tag, rs.caches.size()])
		var opened := 0
		for c in rs.caches:
			opened += int(_can_open(c))
		check(opened == rs.caches.size(), "%s: every supply cache can be looked at and opened (%d of %d)" % [tag, opened, rs.caches.size()])
		var on_post := 0
		for c in rs.caches:
			for e in rs.enemies:
				if Vector2(e.post.x - c.global_position.x, e.post.z - c.global_position.z).length() < 0.7 and absf(e.post.y - c.global_position.y) < 1.0:
					on_post += 1
		check(on_post == 0, "%s: no cache sits on a guard's post (%d do)" % [tag, on_post])
		rs._place_jackpot(RandomNumberGenerator.new())
		# A guard shot dead over the first cache.
		var e = rs.enemies[0]
		e.process_mode = Node.PROCESS_MODE_INHERIT
		e.global_position = rs.caches[0].global_position + Vector3(0, 0.3, 0)
		e.die()
	if wait == 8:            # (a new collider joins the physics world on the next step)
		var tag: String = SCENES[idx].get_file().get_basename()
		check(rs.jackpot != null and _can_open(rs.jackpot), "%s: the Jackpot weapons crate can be opened" % tag)
	if wait == 120:          # he's settled on it
		var tag: String = SCENES[idx].get_file().get_basename()
		var c: Node3D = rs.caches[0]
		var through := 0
		var right := 0
		var p = rs.player
		var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
		for a in 16:
			for dx in [-0.35, 0.0, 0.35]:
				var dir := Vector3(sin(TAU * a / 16.0), 0, cos(TAU * a / 16.0))
				p.global_position = c.global_position + dir * 1.2
				var aim: Vector3 = c.global_position + c.global_basis * Vector3(dx, 0.16, 0)
				p.look_toward(aim)
				var eye: Vector3 = p.fp_camera.global_position
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + (aim - eye) * 1.2, Hitbox.LAYER))
				if hit.is_empty() or eye.distance_to(hit.position) > eye.distance_to(aim):
					continue           # the body isn't between you and the case from here
				through += 1
				var w := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + (aim - eye) * 1.2, 1 | 32, [p.get_rid()]))
				if w.get("collider") != c or not space.intersect_point(_pt(eye)).is_empty():
					through -= 1
					continue           # a wall in the way, or no room to stand there
				var lt = p.look_target()
				# His gun on the case is picked up first, then the case: fine.
				right += int(lt == c or (lt != null and lt.get_script().resource_path.ends_with("world_item.gd")))
		print("      aimed at the case through his body %d times" % through)
		check(through > 0 and right == through, "%s: a body lying across a cache doesn't hide it (%d of %d)" % [tag, right, through])
		_next()
	return false
