class_name SchoolExtras
extends SchoolFurniture
## More for a generated school: the rooms some classrooms become (wood shop, home ec,
## weight room, robotics lab, TV studio, kindergarten, detention) and other ways to set
## out a classroom (desks in pods of four, tables for two). Same rules as Furniture:
## origin on the floor at the middle of the footprint, back to -Z, front to +Z.


func _dark_steel() -> Material:
	return k.flat("weights_steel", Color(0.15, 0.15, 0.16), 0.45, 0.5)


func _chrome() -> Material:
	return k.flat("chrome", Color(0.78, 0.8, 0.82), 0.15, 0.9)


func _maple() -> Material:
	return k.textured("shop_maple", k.img_boards(Color(0.82, 0.68, 0.48), Color(0.72, 0.58, 0.38), 8), 0.6, 0.6)


func _lit(name: String, c: Color, e := 1.2) -> Material:
	return k.mat("sx_glow_" + name, func():
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = e
		return m)


func _bar(n: Node3D, r: float, length: float, pos: Vector3, m: Material, along_z := false) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = length
	mesh.radial_segments = 10
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	if along_z:
		mi.rotation_degrees.x = 90.0
	else:
		mi.rotation_degrees.z = 90.0
	n.add_child(mi)


func _stool(n: Node3D, at: Vector3, h := 0.6) -> void:
	_cyl(n, 0.17, 0.04, at + Vector3(0, h, 0), _maple())
	for a in 4:
		var off := Vector3(cos(a * PI / 2.0), 0, sin(a * PI / 2.0)) * 0.12
		_b(n, Vector3(0.025, h, 0.025), at + off + Vector3(0, h / 2.0, 0), steel, "sheet_metal", false)


# ------------------------------------------------------------------ classroom layouts

## Four desks pushed together, two facing two (w across, d deep, chairs included).
func desk_pod(n: Node3D, w: float, d: float) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var c := Node3D.new()
			c.position = Vector3(sx * w / 4.0, 0, sz * d / 4.0)
			c.rotation_degrees.y = 0.0 if sz < 0.0 else 180.0
			n.add_child(c)
			student_desk(c, w / 2.0, d / 2.0)


## A table for two with its chairs (chairs at +Z).
func pair_table(n: Node3D, w: float, d: float) -> void:
	var dd := d - 0.4
	var z0 := -d / 2.0 + dd / 2.0
	_b(n, Vector3(w, 0.03, dd), Vector3(0, 0.74, z0), laminate, "wood")
	for sx in [-1.0, 1.0]:
		_b(n, Vector3(0.04, 0.72, dd - 0.06), Vector3(sx * (w / 2.0 - 0.05), 0.36, z0), steel, "sheet_metal")
		chair(n, _plastic(), Vector3(sx * w / 4.0, 0, d / 2.0 - 0.22), 180.0)


# ------------------------------------------------------------------ wood shop

## A heavy maple bench with a vise at each end and stools round it.
func shop_bench(n: Node3D, w: float, d: float) -> void:
	var mp := _maple()
	var bw := w - 0.5
	var bd := d - 0.5
	_b(n, Vector3(bw, 0.08, bd), Vector3(0, 0.86, 0), mp, "wood")
	_b(n, Vector3(bw - 0.1, 0.7, bd - 0.2), Vector3(0, 0.42, 0), k.flat("shop_base", Color(0.32, 0.36, 0.3), 0.6), "cabinet")
	for sx in [-1.0, 1.0]:
		_b(n, Vector3(0.12, 0.14, 0.24), Vector3(sx * (bw / 2.0 + 0.03), 0.84, bd / 2.0 - 0.14), _dark_steel(), "steel", false)
		_bar(n, 0.012, 0.3, Vector3(sx * (bw / 2.0 + 0.03), 0.82, bd / 2.0 + 0.04), _chrome(), true)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_stool(n, Vector3(sx * bw * 0.25, 0, sz * (bd / 2.0 + 0.18)))


func table_saw(n: Node3D, w: float, d: float) -> void:
	var grey := k.flat("saw_grey", Color(0.55, 0.58, 0.55), 0.4, 0.3)
	_b(n, Vector3(w * 0.55, 0.8, d * 0.6), Vector3(0, 0.4, 0), grey, "sheet_metal")
	_b(n, Vector3(w, 0.04, d), Vector3(0, 0.84, 0), metal, "steel")
	_b(n, Vector3(0.12, 0.14, 0.32), Vector3(0, 0.93, 0), k.flat("saw_guard", Color(0.8, 0.85, 0.9), 0.2), "glass", false)
	_b(n, Vector3(0.06, 0.08, d), Vector3(w * 0.3, 0.9, 0), k.flat("fence_red", Color(0.7, 0.12, 0.08), 0.4), "steel", false)


func drill_press(n: Node3D, _w: float, _d: float) -> void:
	var grey := k.flat("press_green", Color(0.3, 0.42, 0.32), 0.45, 0.3)
	_b(n, Vector3(0.4, 0.05, 0.5), Vector3(0, 0.025, 0), grey, "steel")
	_cyl(n, 0.04, 1.6, Vector3(0, 0.8, -0.12), metal)
	_b(n, Vector3(0.3, 0.04, 0.3), Vector3(0, 0.85, 0.05), grey, "steel", false)
	_b(n, Vector3(0.24, 0.3, 0.45), Vector3(0, 1.55, 0.0), grey, "sheet_metal")
	_cyl(n, 0.012, 0.15, Vector3(0, 1.32, 0.1), _chrome())
	_solid(n, Vector3(0.4, 1.7, 0.5), Vector3(0, 0.85, 0), "steel")


func band_saw(n: Node3D, _w: float, _d: float) -> void:
	var grey := k.flat("press_green", Color(0.3, 0.42, 0.32), 0.45, 0.3)
	_b(n, Vector3(0.45, 0.9, 0.45), Vector3(0, 0.45, 0), grey, "sheet_metal")
	_b(n, Vector3(0.5, 0.03, 0.5), Vector3(0, 0.92, 0), metal, "steel", false)
	_b(n, Vector3(0.3, 0.9, 0.2), Vector3(-0.05, 1.4, -0.08), grey, "sheet_metal")
	_b(n, Vector3(0.005, 0.5, 0.02), Vector3(0.12, 1.15, 0.0), _chrome(), "steel", false)


func lumber_rack(n: Node3D, w: float, d: float) -> void:
	for x in [-w / 2.0 + 0.05, 0.0, w / 2.0 - 0.05]:
		_b(n, Vector3(0.06, 1.8, 0.06), Vector3(x, 0.9, -d / 2.0 + 0.03), _dark_steel(), "steel", false)
	var pine := k.textured("shop_pine", k.img_boards(Color(0.85, 0.72, 0.5), Color(0.75, 0.62, 0.4), 4), 0.6)
	for i in 4:
		var y := 0.35 + i * 0.4
		for j in rng.randi_range(2, 5):
			_b(n, Vector3(w * rng.randf_range(0.7, 1.0), 0.04, 0.09), Vector3(0, y + j * 0.045, -d / 2.0 + 0.1 + (j % 2) * 0.1), pine, "wood", false)
	_solid(n, Vector3(w, 1.8, d), Vector3(0, 0.9, 0), "wood")


func dust_collector(n: Node3D, _w: float, _d: float) -> void:
	_cyl(n, 0.25, 0.6, Vector3(0, 0.6, 0), k.flat("dust_bag", Color(0.85, 0.85, 0.82), 0.9))
	_cyl(n, 0.25, 0.6, Vector3(0, 1.3, 0), k.flat("dust_drum", Color(0.2, 0.3, 0.6), 0.4, 0.3))
	_b(n, Vector3(0.6, 0.06, 0.6), Vector3(0, 0.03, 0), _dark_steel(), "steel", false)
	_solid(n, Vector3(0.5, 1.6, 0.5), Vector3(0, 0.8, 0), "sheet_metal")


# ------------------------------------------------------------------ home ec

## A kitchen station: base cabinets with a range and a sink, uppers over them.
func kitchen_station(n: Node3D, w: float, d: float) -> void:
	var cab := k.flat("homeec_cab", Color(0.86, 0.82, 0.72), 0.5)
	_b(n, Vector3(w, 0.86, d), Vector3(0, 0.43, 0), cab, "cabinet")
	_b(n, Vector3(w + 0.02, 0.04, d + 0.02), Vector3(0, 0.88, 0), laminate, "wood", false)
	_b(n, Vector3(0.76, 0.02, d - 0.05), Vector3(-w / 2.0 + 0.45, 0.905, 0), k.flat("range_top", Color(0.1, 0.1, 0.1), 0.4), "appliance", false)
	for i in 4:
		_cyl(n, 0.09, 0.01, Vector3(-w / 2.0 + 0.3 + (i % 2) * 0.3, 0.92, -0.12 + (i / 2) * 0.26), _dark_steel())
	_b(n, Vector3(0.7, 0.6, 0.02), Vector3(-w / 2.0 + 0.45, 0.45, d / 2.0 + 0.005), k.flat("range_door", Color(0.9, 0.9, 0.88), 0.3), "appliance", false)
	_b(n, Vector3(0.55, 0.02, 0.4), Vector3(w / 2.0 - 0.45, 0.9, 0), steel, "sheet_metal", false)
	_b(n, Vector3(w, 0.7, 0.33), Vector3(0, 1.85, -d / 2.0 + 0.165), cab, "cabinet")


func sewing_table(n: Node3D, w: float, d: float) -> void:
	var dd := d - 0.38
	var z0 := -d / 2.0 + dd / 2.0
	_b(n, Vector3(w, 0.04, dd), Vector3(0, 0.74, z0), laminate, "wood")
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.04, 0.72, dd - 0.06), Vector3(s * (w / 2.0 - 0.05), 0.36, z0), steel, "sheet_metal")
	var mach := k.flat("sewing_machine", Color(0.9, 0.88, 0.82), 0.3)
	_b(n, Vector3(0.38, 0.1, 0.18), Vector3(0, 0.81, z0), mach, "appliance", false)
	_b(n, Vector3(0.08, 0.25, 0.14), Vector3(-0.15, 0.98, z0), mach, "appliance", false)
	_b(n, Vector3(0.36, 0.08, 0.14), Vector3(0, 1.08, z0), mach, "appliance", false)
	chair(n, _plastic(), Vector3(0, 0, d / 2.0 - 0.22), 180.0)


# ------------------------------------------------------------------ weight room

## (w x d is the whole thing: the platform and the bar stick out past the rack.)
func power_rack(n: Node3D, w: float, d: float) -> void:
	w -= 0.6
	d -= 0.4
	var st := _dark_steel()
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_b(n, Vector3(0.07, 2.2, 0.07), Vector3(sx * (w / 2.0 - 0.04), 1.1, sz * (d / 2.0 - 0.04)), st, "steel")
		_b(n, Vector3(0.07, 0.07, d), Vector3(sx * (w / 2.0 - 0.04), 2.17, 0), st, "steel", false)
	for sz in [-1.0, 1.0]:
		_b(n, Vector3(w, 0.07, 0.07), Vector3(0, 2.17, sz * (d / 2.0 - 0.04)), st, "steel", false)
	_b(n, Vector3(w + 0.6, 0.02, d + 0.4), Vector3(0, 0.01, 0), k.flat("lift_platform", Color(0.12, 0.12, 0.12), 0.95), "rubber", false)
	_bar(n, 0.014, w + 0.6, Vector3(0, 1.35, d / 2.0 - 0.1), _chrome())
	for sx in [-1.0, 1.0]:
		_bar(n, 0.225, 0.06, Vector3(sx * (w / 2.0 + 0.16), 1.35, d / 2.0 - 0.1), k.flat("bumper_black", Color(0.08, 0.08, 0.08), 0.6))


func weight_bench(n: Node3D, w: float, d: float) -> void:
	w -= 0.4                      # the bar sticks out past the bench
	var st := _dark_steel()
	var pad := k.flat("bench_vinyl", Color(0.45, 0.06, 0.06), 0.55)
	_b(n, Vector3(0.3, 0.08, d - 0.35), Vector3(0, 0.45, 0.15), pad, "rubber")
	_b(n, Vector3(0.08, 0.4, d - 0.5), Vector3(0, 0.2, 0.15), st, "steel")
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.05, 1.15, 0.05), Vector3(s * 0.45, 0.58, -d / 2.0 + 0.12), st, "steel")
	_bar(n, 0.014, w + 0.4, Vector3(0, 1.12, -d / 2.0 + 0.12), _chrome())


func dumbbell_rack(n: Node3D, w: float, d: float) -> void:
	var st := _dark_steel()
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.05, 0.75, d), Vector3(s * (w / 2.0 - 0.03), 0.375, 0), st, "steel", false)
	for tier in 2:
		var y := 0.42 + tier * 0.3
		var z := 0.06 - tier * 0.12
		_b(n, Vector3(w, 0.03, 0.18), Vector3(0, y, z), st, "steel", false)
		var x := -w / 2.0 + 0.12
		while x < w / 2.0 - 0.1:
			for e in [-1.0, 1.0]:
				_bar(n, 0.05 + tier * 0.012, 0.05, Vector3(x + e * 0.06, y + 0.06, z), st)
			x += 0.2
	_solid(n, Vector3(w, 0.75, d), Vector3(0, 0.375, 0), "steel")


## A cable machine: a weight stack in a frame, a pulley, a seat.
func cable_machine(n: Node3D, w: float, d: float) -> void:
	var st := _dark_steel()
	_b(n, Vector3(w, 0.06, d), Vector3(0, 0.03, 0), st, "steel", false)
	for sx in [-1.0, 1.0]:
		_b(n, Vector3(0.07, 2.1, 0.07), Vector3(sx * (w / 2.0 - 0.05), 1.05, -d / 2.0 + 0.1), st, "steel")
	_b(n, Vector3(w, 0.07, 0.07), Vector3(0, 2.1, -d / 2.0 + 0.1), st, "steel", false)
	_b(n, Vector3(0.3, 0.9, 0.12), Vector3(0, 0.55, -d / 2.0 + 0.1), k.flat("weight_stack", Color(0.25, 0.25, 0.27), 0.4, 0.6), "steel")
	_b(n, Vector3(0.45, 0.08, 0.4), Vector3(0, 0.48, d / 2.0 - 0.3), k.flat("bench_vinyl", Color(0.45, 0.06, 0.06), 0.55), "rubber")
	_b(n, Vector3(0.06, 0.45, 0.06), Vector3(0, 0.22, d / 2.0 - 0.3), st, "steel", false)
	_solid(n, Vector3(w, 2.1, d), Vector3(0, 1.05, 0), "steel")


# ------------------------------------------------------------------ robotics

## The competition field: a low fence round a grey mat, a robot or two on it.
func robot_arena(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.015, d), Vector3(0, 0.008, 0), k.flat("field_mat", Color(0.45, 0.47, 0.5), 0.95), "rubber", false)
	var rail := k.flat("arena_rail", Color(0.85, 0.85, 0.88), 0.3, 0.4)
	for s in [-1.0, 1.0]:
		_b(n, Vector3(w, 0.3, 0.03), Vector3(0, 0.15, s * (d / 2.0 - 0.015)), rail, "sheet_metal")
		_b(n, Vector3(0.03, 0.3, d), Vector3(s * (w / 2.0 - 0.015), 0.15, 0), rail, "sheet_metal")
	for i in rng.randi_range(1, 2):
		_robot(n, Vector3(rng.randf_range(-w / 4.0, w / 4.0), 0.015, rng.randf_range(-d / 4.0, d / 4.0)), rng.randf_range(0, 360))
	for i in 4:
		_b(n, Vector3(0.12, 0.12, 0.12), Vector3(rng.randf_range(-w / 2.5, w / 2.5), 0.07, rng.randf_range(-d / 2.5, d / 2.5)), k.flat("game_cube", Color(0.95, 0.75, 0.1), 0.6), "wood", false)


func _robot(n: Node3D, at: Vector3, yaw: float) -> void:
	var r := Node3D.new()
	r.position = at
	r.rotation_degrees.y = yaw
	n.add_child(r)
	var frame := k.flat("robot_frame", Color(0.7, 0.72, 0.75), 0.35, 0.7)
	_b(r, Vector3(0.45, 0.1, 0.45), Vector3(0, 0.1, 0), frame, "sheet_metal", false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var wh := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.05
			cm.bottom_radius = 0.05
			cm.height = 0.04
			wh.mesh = cm
			wh.material_override = black
			wh.rotation_degrees.z = 90.0
			wh.position = Vector3(sx * 0.25, 0.05, sz * 0.15)
			r.add_child(wh)
	_b(r, Vector3(0.06, 0.35, 0.06), Vector3(0, 0.3, -0.12), frame, "sheet_metal", false)
	_b(r, Vector3(0.3, 0.04, 0.04), Vector3(0, 0.46, 0.0), k.flat("robot_arm", Color(0.1, 0.35, 0.75), 0.4), "sheet_metal", false, 0.0)
	_b(r, Vector3(0.12, 0.06, 0.08), Vector3(0, 0.18, 0.1), k.flat("robot_brain", Color(0.15, 0.15, 0.15), 0.4), "sheet_metal", false)


func robotics_table(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.04, d - 0.35), Vector3(0, 0.88, -0.17), black_top, "wood")
	for sx in [-1.0, 1.0]:
		_b(n, Vector3(0.05, 0.86, d - 0.45), Vector3(sx * (w / 2.0 - 0.05), 0.43, -0.17), steel, "sheet_metal")
	_robot(n, Vector3(-w * 0.2, 0.9, -0.17), rng.randf_range(0, 360))
	for i in 4:
		_b(n, Vector3(0.18, 0.06, 0.12), Vector3(w * 0.1 + i * 0.12, 0.93, -0.25), k.flat("parts_bin_%d" % i, Color.from_hsv(i * 0.22, 0.6, 0.8), 0.5), "wood", false)
	_b(n, Vector3(0.35, 0.22, 0.03), Vector3(w * 0.3, 1.02, -0.3), black, "crt", false, -10.0)
	_stool(n, Vector3(-w * 0.2, 0, d / 2.0 - 0.18), 0.65)
	_stool(n, Vector3(w * 0.2, 0, d / 2.0 - 0.18), 0.65)


# ------------------------------------------------------------------ TV studio

func news_desk(n: Node3D, w: float, d: float) -> void:
	var blue := k.flat("news_blue", Color(0.1, 0.18, 0.45), 0.35)
	_b(n, Vector3(w, 0.76, 0.5), Vector3(0, 0.38, -d / 2.0 + 0.25), blue, "cabinet")
	_b(n, Vector3(w + 0.05, 0.04, 0.6), Vector3(0, 0.78, -d / 2.0 + 0.3), k.flat("news_top", Color(0.85, 0.86, 0.88), 0.2), "wood", false)
	_b(n, Vector3(w * 0.6, 0.12, 0.01), Vector3(0, 0.45, -d / 2.0 + 0.505), _lit("news_strip", Color(0.95, 0.3, 0.1), 1.6), "glass", false)
	for sx in [-1.0, 1.0]:
		chair(n, black, Vector3(sx * w * 0.22, 0, -d / 2.0 - 0.3), 0.0)


func studio_camera(n: Node3D, _w: float, _d: float) -> void:
	for a in 3:
		var leg := Vector3(cos(a * TAU / 3.0), 0, sin(a * TAU / 3.0)) * 0.22
		_b(n, Vector3(0.025, 1.3, 0.025), leg * 0.5 + Vector3(0, 0.62, 0), black, "sheet_metal", false, 0.0)
	_b(n, Vector3(0.22, 0.2, 0.4), Vector3(0, 1.35, 0.05), k.flat("camera_body", Color(0.22, 0.22, 0.24), 0.4), "crt")
	_cyl(n, 0.06, 0.1, Vector3(0, 1.35, 0.3), black)
	_b(n, Vector3(0.05, 0.05, 0.005), Vector3(0.08, 1.48, 0.25), _lit("tally", Color(1, 0.1, 0.05), 2.0), "glass", false)
	_solid(n, Vector3(0.45, 1.5, 0.45), Vector3(0, 0.75, 0), "sheet_metal")


func studio_light(n: Node3D, _w: float, _d: float) -> void:
	_cyl(n, 0.015, 1.9, Vector3(0, 0.95, 0), black)
	_b(n, Vector3(0.32, 0.03, 0.32), Vector3(0, 0.015, 0), black, "sheet_metal", false, 45.0)      # (0.45 across: inside its spot)
	_b(n, Vector3(0.55, 0.45, 0.25), Vector3(0, 1.95, 0.08), black, "sheet_metal", false)
	_b(n, Vector3(0.5, 0.4, 0.01), Vector3(0, 1.95, 0.205), _lit("softbox", Color(1.0, 0.97, 0.9), 1.5), "glass", false)
	_solid(n, Vector3(0.4, 2.1, 0.4), Vector3(0, 1.05, 0), "sheet_metal")


## A green screen on the wall, floor to near the ceiling.
func green_screen(n: Node3D, w: float) -> void:
	_b(n, Vector3(w, 2.6, 0.02), Vector3(0, 1.3, 0.01), k.flat("chroma_green", Color(0.1, 0.75, 0.25), 0.9), "drywall", false)


# ------------------------------------------------------------------ kindergarten

## A low round table with four little chairs.
func kid_table(n: Node3D, w: float, _d: float) -> void:
	var top := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = w * 0.32
	cm.bottom_radius = w * 0.32
	cm.height = 0.03
	cm.radial_segments = 16
	top.mesh = cm
	top.material_override = k.flat("kid_table_" + ["blue", "green", "yellow", "red"][rng.randi() % 4], [Color(0.25, 0.5, 0.85), Color(0.3, 0.7, 0.35), Color(0.95, 0.8, 0.2), Color(0.85, 0.25, 0.2)][rng.randi() % 4], 0.4)
	top.position = Vector3(0, 0.55, 0)
	n.add_child(top)
	_cyl(n, 0.04, 0.54, Vector3(0, 0.27, 0), steel)
	_solid(n, Vector3(w * 0.64, 0.57, w * 0.64), Vector3(0, 0.28, 0), "wood")
	for a in 4:
		var c := Node3D.new()
		var dir := Vector3(cos(a * PI / 2.0 + PI / 4.0), 0, sin(a * PI / 2.0 + PI / 4.0))
		c.position = dir * (w * 0.4)
		c.rotation.y = atan2(dir.x, dir.z) + PI
		c.scale = Vector3(0.7, 0.7, 0.7)
		n.add_child(c)
		chair(c, _plastic())


## A low shelf of coloured bins.
func toy_shelf(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.75, d), Vector3(0, 0.375, 0), laminate, "cabinet")
	var cols := int(w / 0.3)
	for i in cols:
		for j in 2:
			_b(n, Vector3(0.26, 0.26, 0.02), Vector3(-w / 2.0 + 0.15 + i * (w / cols), 0.19 + j * 0.34, d / 2.0 + 0.005), k.flat("toy_bin_%d" % ((i + j) % 4), [Color(0.9, 0.25, 0.2), Color(0.2, 0.5, 0.9), Color(0.95, 0.8, 0.2), Color(0.3, 0.75, 0.35)][(i + j) % 4], 0.4), "wood", false)
