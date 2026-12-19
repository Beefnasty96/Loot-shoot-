extends SceneTree
## Bullet holes and blood are marks laid on the surface they're on (SurfaceMark), not
## Decals: a shot through a thin wall leaves an entry mark on the near face and an exit
## mark on the far face, each lying flat on its own face, and nothing is a Decal (the
## Thor drew decals near lights as black squares, and through thin walls).
## Run: godot --headless --fixed-fps 60 -s tools/tests/surface_mark_test.gd

var f := 0
var fails := 0
var rs
var wall: StaticBody3D
var bal


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shooting_range.tscn").instantiate()
	root.add_child(rs)


func _process(_d: float) -> bool:
	f += 1
	if f == 5:
		bal = root.get_node("/root/Ballistics")
		# A 2 in drywall partition 30 m up in the air (nothing else near it).
		wall = StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.0, 2.0, 0.05)
		cs.shape = bs
		wall.add_child(cs)
		wall.set_meta("material", "drywall")
		rs.add_child(wall)
		wall.global_position = Vector3(0, 30, 0)
	if f == 8:
		bal.fire(Vector3(0.1, 30.2, 3.0), Vector3(0, 0, -1), AmmoDB.get_ammo("9_1_fmj124"), RID())
	if f == 40:
		var marks: Array = bal.fx._decals.filter(func(d): return is_instance_valid(d) and absf(d.global_position.y - 30.2) < 0.05)
		print("marks: ", marks.size())
		check(marks.size() >= 2, "a 9 mm through drywall: an entry and an exit mark (%d)" % marks.size())
		var near := marks.filter(func(d): return d.global_position.z > 0.0)
		var far := marks.filter(func(d): return d.global_position.z < 0.0)
		check(near.size() >= 1 and absf(near[0].global_position.z - 0.025) < 0.003, "the entry lies on the near face")
		check(far.size() >= 1 and absf(far[0].global_position.z + 0.025) < 0.003, "the exit lies on the far face")
		var faces_out := true
		for m in marks:
			var up: Vector3 = (m as Node3D).global_transform.basis.y.normalized()
			faces_out = faces_out and absf(up.z) > 0.99 and signf(up.z) == signf((m as Node3D).global_position.z)
		check(faces_out, "each lies flat facing out of its own face")
		check(marks.all(func(m): return m is SurfaceMark), "they're SurfaceMarks")
		var decals := root.find_children("*", "Decal", true, false)
		var world := decals.filter(func(d): return not (d.get_parent() is Hitbox))
		check(world.is_empty(), "no Decals on walls or floors anywhere (%d)" % world.size())
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
