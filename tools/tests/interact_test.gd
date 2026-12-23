extends SceneTree
## A (interact) goes by the crosshair: with a body lying in front of a door, looking at
## the door gives you the door; looking right at the body gives "search body"; looking
## away from both gives you neither the body nor anything behind you.
## (No Enemy/Player class names here: they depend on autoloads.)
## Run: godot --headless --fixed-fps 60 -s tools/tests/interact_test.gd

var f := 0
var fails := 0
var rs
var p
var door: Node3D
var body
var side := Vector3.ZERO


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


func _process(_d: float) -> bool:
	f += 1
	if f == 300:
		check(rs.is_loaded, "the shoot house is loaded")
		p = rs.player
		var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
		# A door with open floor 1.4 m in front of it.
		for d in rs.get_tree().get_nodes_in_group("interactable").filter(func(n): return n is Door):
			var dp: Vector3 = d.interact_point()
			for s in [d.global_transform.basis.z, -d.global_transform.basis.z, d.global_transform.basis.x, -d.global_transform.basis.x]:
				var sv := Vector3(s.x, 0, s.z).normalized()
				var stand := dp + sv * 1.4
				var q := PhysicsRayQueryParameters3D.create(stand, dp, 1 | Door.LAYER)
				var h := space.intersect_ray(q)
				var cn: Node = h.get("collider")
				var clear: bool = not h.is_empty() and (cn == d or d.is_ancestor_of(cn))
				var q2 := PhysicsRayQueryParameters3D.create(stand + Vector3(0, 0.5, 0), stand + Vector3(0, -1.5, 0), 1)
				if clear and not space.intersect_ray(q2).is_empty():
					door = d
					side = sv
					break
			if door:
				break
		check(door != null, "found a door with room in front of it")
		var floor_y: float = door.interact_point().y - 1.0
		for e in rs.enemies:
			if e != rs.enemies[0]:
				e.queue_free()
		body = rs.enemies[0]
		body.global_position = Vector3(door.interact_point().x, floor_y, door.interact_point().z) + side * 0.6
		body.die()
		p.global_position = Vector3(door.interact_point().x, floor_y, door.interact_point().z) + side * 1.4
		p.velocity = Vector3.ZERO
	if f == 360:
		_face(door.interact_point())
		check(p.interact_target() == door, "looking at the door over the body: A is the door (%s)" % [p.interact_target()])
		_face(body.interact_point())
		check(p.interact_target() == body, "looking right at the body: A searches it (%s)" % [p.interact_target()])
		_face(p.fp_camera.global_position + side * 3.0 + Vector3(0, -0.5, 0))
		var t = p.interact_target()
		check(t != body and t != door, "turned away from both: neither (%s)" % [t])
		# The wall beside the door (your photo): close enough, but you're not looking at it.
		var along: Vector3 = side.cross(Vector3.UP).normalized()
		var wall_ok := 0
		for k in [-1.0, 1.0]:
			var at: Vector3 = door.interact_point() + along * k * (door.width / 2.0 + 0.35)
			_face(at)
			if p.interact_target() != door:
				wall_ok += 1
		check(wall_ok == 2, "looking at the wall beside the door: no A for the door (%d of 2 sides)" % wall_ok)
		# Nothing through a wall: a door seen past the edge of the reach doesn't count either.
		p.global_position += side * 1.5
		_face(door.interact_point())
		check(p.interact_target() != door, "too far (%.1f m): not the door" % p.fp_camera.global_position.distance_to(door.interact_point()))
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
