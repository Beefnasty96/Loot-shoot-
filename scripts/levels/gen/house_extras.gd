class_name HouseExtras
extends Furniture
## More things for a generated house, for rooms put to other uses: a spare bedroom
## that's a home gym, a craft room, a music room or a nursery; a family room that's a
## game room or a home theater; a garage workshop. Same rules as Furniture: origin on
## the floor at the middle of the footprint, back to -Z, front to +Z; real sizes; the
## ballistic material says what's inside.


func _steel() -> Material:
	return k.flat("gym_steel", Color(0.16, 0.16, 0.17), 0.45, 0.5)


func _chrome() -> Material:
	return k.flat("chrome", Color(0.78, 0.8, 0.82), 0.15, 0.9)


func _glow(name: String, c: Color, e := 1.4) -> Material:
	return k.mat("hx_glow_" + name, func():
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = e
		return m)


# ------------------------------------------------------------------ home gym

func treadmill(n: Node3D, w: float, d: float) -> void:
	var st := _steel()
	_b(n, Vector3(w, 0.18, d), Vector3(0, 0.09, 0.05), st, "sheet_metal")
	_b(n, Vector3(w - 0.16, 0.02, d - 0.3), Vector3(0, 0.19, 0.1), black, "rubber", false)
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.05, 1.15, 0.06), Vector3(s * (w / 2.0 - 0.06), 0.68, -d / 2.0 + 0.15), st, "steel")
		_b(n, Vector3(0.04, 0.04, 0.45), Vector3(s * (w / 2.0 - 0.06), 1.0, -d / 2.0 + 0.38), st, "steel", false)
	_b(n, Vector3(w - 0.1, 0.3, 0.14), Vector3(0, 1.3, -d / 2.0 + 0.18), black, "crt", true, 0.0)
	_b(n, Vector3(0.3, 0.12, 0.005), Vector3(0, 1.32, -d / 2.0 + 0.253), _glow("tread_lcd", Color(0.3, 0.9, 0.6), 1.0), "glass", false)


## (w x d is the whole thing, bar and plates too: they're wider than the bench.)
func weight_bench(n: Node3D, w: float, d: float) -> void:
	var st := _steel()
	var pad := k.flat("gym_vinyl", Color(0.1, 0.1, 0.11), 0.55)
	_b(n, Vector3(0.3, 0.08, d - 0.35), Vector3(0, 0.45, 0.15), pad, "rubber")
	_b(n, Vector3(0.08, 0.4, d - 0.5), Vector3(0, 0.2, 0.15), st, "steel")
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.05, 1.15, 0.05), Vector3(s * 0.45, 0.58, -d / 2.0 + 0.22), st, "steel")
	_cyl_x(n, 0.014, w, Vector3(0, 1.12, -d / 2.0 + 0.25), _chrome())
	for s in [-1.0, 1.0]:
		for i in 2:
			_cyl_x(n, 0.22 - i * 0.05, 0.04, Vector3(s * (w / 2.0 - 0.1 + i * 0.045), 1.12, -d / 2.0 + 0.25), black)


func dumbbell_rack(n: Node3D, w: float, d: float) -> void:
	var st := _steel()
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.05, 0.75, d), Vector3(s * (w / 2.0 - 0.03), 0.375, 0), st, "steel")
	for tier in 2:
		var y := 0.42 + tier * 0.3
		var z := 0.06 - tier * 0.12
		_b(n, Vector3(w, 0.03, 0.18), Vector3(0, y, z), st, "steel", false, 0.0)
		var x := -w / 2.0 + 0.12
		var sz := 0.05 + tier * 0.0
		while x < w / 2.0 - 0.1:
			for e in [-1.0, 1.0]:
				_cyl_x(n, sz + randf_rng(0.0, 0.02), 0.05, Vector3(x + e * 0.06, y + 0.06, z), black)
			_cyl_x(n, 0.015, 0.1, Vector3(x, y + 0.06, z), _chrome())
			x += 0.2
	_solid(n, Vector3(w, 0.75, d), Vector3(0, 0.375, 0), "steel")


func squat_rack(n: Node3D, w: float, d: float) -> void:
	w -= 0.55                     # the bar sticks out past the rack
	var st := _steel()
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_b(n, Vector3(0.07, 2.2, 0.07), Vector3(sx * (w / 2.0 - 0.04), 1.1, sz * (d / 2.0 - 0.04)), st, "steel")
		_b(n, Vector3(0.07, 0.07, d), Vector3(sx * (w / 2.0 - 0.04), 2.17, 0), st, "steel", false)
	for sz in [-1.0, 1.0]:
		_b(n, Vector3(w, 0.07, 0.07), Vector3(0, 2.17, sz * (d / 2.0 - 0.04)), st, "steel", false)
	_b(n, Vector3(w, 0.02, d), Vector3(0, 0.01, 0), k.flat("gym_mat", Color(0.12, 0.12, 0.12), 0.95), "rubber", false)
	_cyl_x(n, 0.014, w + 0.5, Vector3(0, 1.35, d / 2.0 - 0.24), _chrome())
	for s in [-1.0, 1.0]:
		_cyl_x(n, 0.225, 0.05, Vector3(s * (w / 2.0 + 0.12), 1.35, d / 2.0 - 0.24), k.flat("bumper_red", Color(0.6, 0.08, 0.06), 0.6))


func punching_bag(n: Node3D, _w: float, _d: float) -> void:
	var st := _steel()
	_b(n, Vector3(0.05, 2.1, 0.05), Vector3(0, 1.05, -0.2), st, "steel")
	_b(n, Vector3(0.05, 0.05, 0.5), Vector3(0, 2.08, 0.05), st, "steel", false)
	_cyl(n, 0.17, 0.95, Vector3(0, 1.3, 0.2), k.flat("bag_leather", Color(0.55, 0.08, 0.06), 0.5))
	_solid(n, Vector3(0.36, 0.95, 0.36), Vector3(0, 1.3, 0.2), "rubber")
	_b(n, Vector3(0.5, 0.04, 0.6), Vector3(0, 0.02, 0.0), st, "steel", false)


# ------------------------------------------------------------------ game room

func pool_table(n: Node3D, w: float, d: float) -> void:
	var felt := k.flat("felt_green", Color(0.08, 0.38, 0.18), 0.95)
	_b(n, Vector3(w, 0.12, d), Vector3(0, 0.74, 0), wood, "wood")
	_b(n, Vector3(w - 0.2, 0.02, d - 0.2), Vector3(0, 0.81, 0), felt, "wood", false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_b(n, Vector3(0.14, 0.68, 0.14), Vector3(sx * (w / 2.0 - 0.15), 0.34, sz * (d / 2.0 - 0.15)), wood, "wood")
	for sx in [-1.0, 0.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_cyl(n, 0.045, 0.02, Vector3(sx * (w / 2.0 - 0.1), 0.815, sz * (d / 2.0 - 0.1)), black)
	var cols := [Color(0.95, 0.85, 0.1), Color(0.1, 0.2, 0.7), Color(0.8, 0.1, 0.1), Color(0.4, 0.1, 0.5), Color(0.95, 0.5, 0.1), Color(0.05, 0.05, 0.05), Color(0.97, 0.97, 0.95)]
	for i in cols.size():
		_ball(n, 0.028, 0.056, Vector3(-w * 0.2 + (i % 3) * 0.05, 0.85, -0.06 + (i / 3) * 0.05), k.flat("pool_ball_%d" % i, cols[i], 0.2))
	_b(n, Vector3(1.45, 0.025, 0.025), Vector3(w * 0.1, 0.85, d / 2.0 - 0.3), wood2, "wood", false, 8.0)


func foosball(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w - 0.3, 0.25, d), Vector3(0, 0.8, 0), wood, "wood")
	_b(n, Vector3(w - 0.36, 0.02, d - 0.06), Vector3(0, 0.75, 0), k.flat("felt_green", Color(0.08, 0.38, 0.18), 0.95), "wood", false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_b(n, Vector3(0.08, 0.68, 0.08), Vector3(sx * (w / 2.0 - 0.25), 0.34, sz * (d / 2.0 - 0.06)), wood, "wood", false)
	for i in 8:
		var x := -w / 2.0 + 0.3 + i * (w - 0.6) / 7.0
		_cyl_x(n, 0.008, d + 0.3, Vector3(0, 0.88, 0), _chrome(), x, true)
	_solid(n, Vector3(w - 0.3, 0.95, d), Vector3(0, 0.475, 0), "wood")


func dartboard(n: Node3D, _w: float) -> void:
	_b(n, Vector3(0.6, 0.6, 0.04), Vector3(0, 1.73, 0.02), wood2, "wood", false)
	var board := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.225
	cm.bottom_radius = 0.225
	cm.height = 0.04
	cm.radial_segments = 20
	board.mesh = cm
	board.material_override = k.flat("dart_board", Color(0.08, 0.08, 0.07), 0.9)
	board.rotation_degrees.x = 90.0
	board.position = Vector3(0, 1.73, 0.06)
	n.add_child(board)
	for rr in [0.16, 0.1, 0.03]:
		var ring := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = rr
		rm.bottom_radius = rr
		rm.height = 0.005
		rm.radial_segments = 20
		ring.mesh = rm
		ring.material_override = k.flat("dart_ring_%d" % int(rr * 100), Color(0.7, 0.1, 0.08) if rr != 0.1 else Color(0.08, 0.45, 0.15), 0.8)
		ring.rotation_degrees.x = 90.0
		ring.position = Vector3(0, 1.73, 0.083)
		n.add_child(ring)


func arcade_cabinet(n: Node3D, w: float, d: float) -> void:
	var body := k.flat("arcade_" + ["black", "blue", "red"][rng.randi() % 3], [Color(0.06, 0.06, 0.07), Color(0.08, 0.12, 0.4), Color(0.5, 0.05, 0.05)][rng.randi() % 3], 0.4)
	_b(n, Vector3(w, 1.8, d * 0.75), Vector3(0, 0.9, -d * 0.12), body, "cabinet")
	_b(n, Vector3(w, 0.1, 0.3), Vector3(0, 0.98, d / 2.0 - 0.15), body, "cabinet", false)
	_b(n, Vector3(w - 0.12, 0.45, 0.02), Vector3(0, 1.32, d * 0.26 - 0.01), _glow("arcade_screen_%d" % (rng.randi() % 3), Color.from_hsv(rng.randf(), 0.6, 0.7), 1.1), "glass", false, 0.0)
	_b(n, Vector3(w - 0.06, 0.16, 0.02), Vector3(0, 1.68, d * 0.26), _glow("arcade_marquee", Color(1.0, 0.8, 0.3), 1.3), "glass", false)
	for i in 4:
		_ball(n, 0.018, 0.036, Vector3(-0.1 + i * 0.07, 1.05, d / 2.0 - 0.1), k.flat("arcade_btn_%d" % i, Color.from_hsv(i * 0.25, 0.8, 0.9), 0.3))


func flat_tv(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.5, d), Vector3(0, 0.25, 0), wood2, "cabinet")
	_b(n, Vector3(minf(w - 0.1, 1.45), 0.84, 0.05), Vector3(0, 1.0, -d / 2.0 + 0.12), black, "crt")
	_b(n, Vector3(minf(w - 0.1, 1.45) - 0.04, 0.8, 0.005), Vector3(0, 1.0, -d / 2.0 + 0.148), _glow("big_tv", Color(0.25, 0.35, 0.55), 0.6), "glass", false)
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.22, 1.0, 0.25), Vector3(s * (w / 2.0 + 0.0) * 0.0 + s * (w / 2.0 - 0.13), 1.0, -d / 2.0 + 0.14), black, "cabinet")


# ------------------------------------------------------------------ music room / band

func drum_kit(n: Node3D, w: float, d: float) -> void:
	var shell := k.flat("drum_" + ["red", "black", "blue"][rng.randi() % 3], [Color(0.6, 0.06, 0.08), Color(0.06, 0.06, 0.07), Color(0.08, 0.2, 0.55)][rng.randi() % 3], 0.25, 0.2)
	var head := k.flat("drum_head", Color(0.92, 0.9, 0.85), 0.6)
	var brass := k.flat("cymbal", Color(0.8, 0.62, 0.25), 0.3, 0.9)
	_cyl_x(n, 0.28, 0.4, Vector3(0, 0.28, -0.15), shell, 0.0, false, true)
	_solid(n, Vector3(0.56, 0.56, 0.4), Vector3(0, 0.28, -0.15), "wood")
	for t: Array in [[-0.2, 0.75, -0.2, 0.15], [0.2, 0.75, -0.2, 0.16], [-0.45, 0.5, 0.15, 0.2], [0.35, 0.62, 0.25, 0.18]]:
		_cyl(n, t[3], 0.2, Vector3(t[0], t[1], t[2]), shell)
		_cyl(n, t[3], 0.005, Vector3(t[0], t[1] + 0.1, t[2]), head)
	for c: Array in [[-0.6, 1.25, -0.3], [0.6, 1.3, -0.2], [-0.5, 0.95, 0.35]]:
		_cyl(n, 0.012, c[1], Vector3(c[0], c[1] / 2.0, c[2]), _chrome())
		_cyl(n, 0.22, 0.01, Vector3(c[0], c[1] + 0.01, c[2]), brass)
	_cyl(n, 0.17, 0.5, Vector3(0, 0.25, 0.45), black)
	_solid(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), "wood")


## (w is the amp and the guitar together.)
func guitar_amp(n: Node3D, w: float, d: float) -> void:
	w -= 0.4
	var spot := n
	n = Node3D.new()
	n.position.x = -0.2
	spot.add_child(n)
	_b(n, Vector3(w, 0.5, d), Vector3(0, 0.25, 0), black, "cabinet")
	_b(n, Vector3(w - 0.08, 0.32, 0.01), Vector3(0, 0.22, d / 2.0 + 0.002), k.flat("amp_grille", Color(0.2, 0.18, 0.15), 0.9), "cabinet", false)
	_b(n, Vector3(w - 0.08, 0.07, 0.01), Vector3(0, 0.44, d / 2.0 + 0.002), k.flat("amp_panel", Color(0.75, 0.7, 0.55), 0.4, 0.4), "cabinet", false)
	# The guitar beside it on a stand.
	var g := Node3D.new()
	g.position = Vector3(w / 2.0 + 0.22, 0, 0.05)
	g.rotation_degrees.x = -12.0
	n.add_child(g)
	var finish := k.flat("guitar_" + ["sunburst", "red", "black"][rng.randi() % 3], [Color(0.75, 0.4, 0.1), Color(0.65, 0.05, 0.05), Color(0.05, 0.05, 0.06)][rng.randi() % 3], 0.15, 0.1)
	_b(g, Vector3(0.34, 0.42, 0.06), Vector3(0, 0.45, 0), finish, "wood")
	_b(g, Vector3(0.05, 0.55, 0.03), Vector3(0, 0.93, 0), wood2, "wood", false)
	_b(g, Vector3(0.08, 0.12, 0.02), Vector3(0, 1.25, 0), black, "wood", false)


## A gamer's desk: black top, two glowing screens, a lit keyboard, a tower with a
## coloured light strip, a racing-style chair pulled out in front. (d includes the chair.)
func gaming_desk(n: Node3D, w: float, d: float) -> void:
	var dd := d - 0.38
	var z0 := -d / 2.0 + dd / 2.0
	_b(n, Vector3(w, 0.04, dd), Vector3(0, 0.74, z0), black, "wood")
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.05, 0.72, dd - 0.06), Vector3(s * (w / 2.0 - 0.04), 0.36, z0), black, "steel")
	var hue := rng.randf()
	var rgb := _glow("rgb_%d" % int(hue * 8.0), Color.from_hsv(floorf(hue * 8.0) / 8.0, 0.8, 1.0), 2.0)
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.55, 0.33, 0.03), Vector3(s * 0.29, 1.03, z0 - dd / 2.0 + 0.12), black, "crt", true, -s * 12.0)
		_b(n, Vector3(0.52, 0.3, 0.005), Vector3(s * 0.29, 1.03, z0 - dd / 2.0 + 0.137), _glow("game_screen", Color(0.35, 0.55, 0.8), 0.9), "glass", false, -s * 12.0)
	_b(n, Vector3(0.45, 0.02, 0.15), Vector3(0, 0.77, z0 + dd / 2.0 - 0.14), rgb, "appliance", false)
	_b(n, Vector3(0.22, 0.48, 0.45), Vector3(w / 2.0 - 0.18, 0.24, z0), black, "appliance")
	_b(n, Vector3(0.005, 0.4, 0.38), Vector3(w / 2.0 - 0.07 - 0.1, 0.24, z0), rgb, "glass", false)
	# The chair.
	var c := Node3D.new()
	c.position = Vector3(0, 0, d / 2.0 - 0.22)
	c.rotation_degrees.y = 180.0
	n.add_child(c)
	var seat := k.flat("gamer_chair", Color(0.08, 0.08, 0.09), 0.5)
	_b(c, Vector3(0.52, 0.1, 0.5), Vector3(0, 0.5, 0), seat, "upholstery")
	_b(c, Vector3(0.5, 0.85, 0.1), Vector3(0, 0.98, -0.24), seat, "upholstery")
	_b(c, Vector3(0.12, 0.8, 0.012), Vector3(0, 0.98, -0.18), k.flat("gamer_stripe", Color.from_hsv(floorf(hue * 8.0) / 8.0, 0.85, 0.75), 0.5), "upholstery", false)
	_cyl(c, 0.03, 0.42, Vector3(0, 0.24, 0), _chrome())
	_b(c, Vector3(0.6, 0.04, 0.6), Vector3(0, 0.05, 0), black, "steel", false, 45.0)


# ------------------------------------------------------------------ nursery and kids

func changing_table(n: Node3D, w: float, d: float) -> void:
	var white := k.flat("nursery_white", Color(0.93, 0.92, 0.88), 0.5)
	_b(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), white, "cabinet")
	_b(n, Vector3(w - 0.06, 0.08, d - 0.06), Vector3(0, 0.94, 0), k.flat("changing_pad", Color(0.75, 0.85, 0.95), 0.8), "rubber", false)
	for i in 3:
		_b(n, Vector3(w - 0.1, 0.22, 0.01), Vector3(0, 0.16 + i * 0.27, d / 2.0 + 0.003), white, "cabinet", false)


func rocking_chair(n: Node3D, _w: float, d: float) -> void:
	_b(n, Vector3(0.5, 0.06, 0.5), Vector3(0, 0.45, 0.05), wood, "wood")
	_b(n, Vector3(0.5, 0.65, 0.05), Vector3(0, 0.8, -0.2), wood, "wood", true, 0.0)
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.04, 0.05, d), Vector3(s * 0.22, 0.04, 0), wood, "wood", false)
		for z in [-0.18, 0.22]:
			_b(n, Vector3(0.04, 0.42, 0.04), Vector3(s * 0.22, 0.25, z), wood, "wood", false)
		_b(n, Vector3(0.05, 0.04, 0.45), Vector3(s * 0.26, 0.68, 0.02), wood, "wood", false)
	_b(n, Vector3(0.46, 0.08, 0.46), Vector3(0, 0.51, 0.05), fabric(), "upholstery", false)


func bunk_bed(n: Node3D, w: float, d: float) -> void:
	var sheet: Material = sheets[rng.randi() % sheets.size()]
	var sheet2: Material = sheets[rng.randi() % sheets.size()]
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_b(n, Vector3(0.07, 1.7, 0.07), Vector3(sx * (w / 2.0 - 0.035), 0.85, sz * (d / 2.0 - 0.035)), wood, "wood")
	for y: float in [0.3, 1.28]:
		_b(n, Vector3(w - 0.06, 0.06, d - 0.06), Vector3(0, y, 0), wood, "wood")
		_b(n, Vector3(w - 0.1, 0.16, d - 0.1), Vector3(0, y + 0.11, 0), sheet if y < 1.0 else sheet2, "upholstery")
		_b(n, Vector3(w - 0.3, 0.1, 0.3), Vector3(0, y + 0.24, -d / 2.0 + 0.22), k.flat("pillow", Color(0.95, 0.95, 0.92)), "upholstery", false)
	_b(n, Vector3(w - 0.06, 0.18, 0.04), Vector3(0, 1.62, d / 2.0 - 0.035), wood, "wood", false)
	for i in 4:
		_b(n, Vector3(0.36, 0.04, 0.04), Vector3(w / 2.0 - 0.22, 0.5 + i * 0.28, d / 2.0 - 0.03), wood, "wood", false)


func play_kitchen(n: Node3D, w: float, d: float) -> void:
	var c1 := k.flat("toy_pink", Color(0.95, 0.6, 0.75), 0.4)
	var c2 := k.flat("toy_white", Color(0.97, 0.97, 0.95), 0.4)
	_b(n, Vector3(w, 0.55, d), Vector3(0, 0.275, 0), c2, "wood")
	_b(n, Vector3(w, 0.5, 0.06), Vector3(0, 0.8, -d / 2.0 + 0.03), c1, "wood", false)
	for i in 2:
		_cyl(n, 0.07, 0.01, Vector3(-w * 0.25 + i * 0.18, 0.56, 0.0), black)
	_b(n, Vector3(0.3, 0.3, 0.01), Vector3(w * 0.25, 0.3, d / 2.0 + 0.003), c1, "wood", false)


func play_tent(n: Node3D, w: float, _d: float) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.03
	cm.bottom_radius = w / 2.0
	cm.height = 1.5
	cm.radial_segments = 6
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = k.textured("tent_stripes", k.img_checker(Color(0.95, 0.9, 0.8), Color(0.4, 0.6, 0.85), 32, 4), 0.25, 0.9)
	mi.position = Vector3(0, 0.75, 0)
	n.add_child(mi)
	_solid(n, Vector3(w * 0.7, 1.4, w * 0.7), Vector3(0, 0.7, 0), "upholstery")


# ------------------------------------------------------------------ craft and reading

func sewing_table(n: Node3D, w: float, d: float) -> void:
	var dd := d - 0.35
	var z0 := -d / 2.0 + dd / 2.0
	_b(n, Vector3(w, 0.04, dd), Vector3(0, 0.74, z0), wood, "wood")
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.04, 0.72, dd - 0.04), Vector3(s * (w / 2.0 - 0.03), 0.36, z0), wood, "wood")
	var machine := k.flat("sewing_machine", Color(0.9, 0.88, 0.82), 0.3)
	_b(n, Vector3(0.38, 0.1, 0.18), Vector3(-0.1, 0.81, z0), machine, "appliance", false)
	_b(n, Vector3(0.08, 0.25, 0.14), Vector3(-0.25, 0.98, z0), machine, "appliance", false)
	_b(n, Vector3(0.36, 0.08, 0.14), Vector3(-0.1, 1.08, z0), machine, "appliance", false)
	for i in 3:
		_b(n, Vector3(0.3, 0.04, 0.22), Vector3(w * 0.28, 0.78 + i * 0.04, z0), k.flat("fabric_bolt_%d" % i, Color.from_hsv(rng.randf(), 0.5, 0.8), 0.9), "upholstery", false, rng.randf_range(-15, 15))
	chair(n, wood2, Vector3(-0.1, 0, d / 2.0 - 0.23), 180.0)


func dress_form(n: Node3D, _w: float, _d: float) -> void:
	_cyl(n, 0.018, 1.0, Vector3(0, 0.5, 0), wood)
	_b(n, Vector3(0.4, 0.03, 0.4), Vector3(0, 0.015, 0), wood, "wood", false, 45.0)
	_ball(n, 0.19, 0.62, Vector3(0, 1.25, 0), k.flat("dress_form", Color(0.82, 0.76, 0.66), 0.8))
	_ball(n, 0.1, 0.12, Vector3(0, 1.58, 0), wood)
	_solid(n, Vector3(0.38, 1.6, 0.3), Vector3(0, 0.8, 0), "upholstery")


func armchair(n: Node3D, w: float, d: float) -> void:
	var f := fabric()
	_b(n, Vector3(w, 0.42, d), Vector3(0, 0.21, 0), f, "upholstery")
	_b(n, Vector3(w, 0.75, 0.2), Vector3(0, 0.75, -d / 2.0 + 0.1), f, "upholstery")
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.16, 0.25, d - 0.1), Vector3(s * (w / 2.0 - 0.08), 0.54, 0.05), f, "upholstery", false)
		_b(n, Vector3(0.12, 0.3, 0.12), Vector3(s * (w / 2.0 - 0.08), 1.0, -d / 2.0 + 0.12), f, "upholstery", false)


func aquarium(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.7, d), Vector3(0, 0.35, 0), wood2, "cabinet")
	_b(n, Vector3(w - 0.04, 0.5, d - 0.04), Vector3(0, 0.95, 0), _glow("fish_water", Color(0.2, 0.55, 0.75), 0.5), "glass")
	_b(n, Vector3(w, 0.05, d), Vector3(0, 1.225, 0), black, "cabinet", false)
	_b(n, Vector3(w - 0.06, 0.06, d - 0.06), Vector3(0, 0.73, 0), k.flat("gravel", Color(0.55, 0.5, 0.42), 0.95), "glass", false)
	for i in 5:
		_b(n, Vector3(0.05, 0.025, 0.01), Vector3(rng.randf_range(-w / 2.5, w / 2.5), rng.randf_range(0.85, 1.1), d / 2.0 - 0.03), k.flat("fish_%d" % i, Color.from_hsv(rng.randf(), 0.8, 1.0), 0.3), "glass", false)


# ------------------------------------------------------------------ workshop, laundry, hall

func table_saw(n: Node3D, w: float, d: float) -> void:
	var yellow := k.flat("saw_yellow", Color(0.92, 0.7, 0.08), 0.4)
	_b(n, Vector3(w * 0.6, 0.8, d * 0.6), Vector3(0, 0.4, 0), yellow, "sheet_metal")
	_b(n, Vector3(w, 0.04, d), Vector3(0, 0.84, 0), metal, "steel")
	_b(n, Vector3(0.12, 0.12, 0.3), Vector3(0, 0.92, 0), k.flat("saw_guard", Color(0.8, 0.85, 0.9), 0.2), "glass", false)
	_b(n, Vector3(0.05, 0.08, d), Vector3(w * 0.3, 0.9, 0), metal, "steel", false)


func ironing_board(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.03, d), Vector3(0, 0.88, 0), k.flat("iron_cover", Color(0.85, 0.85, 0.9), 0.9), "upholstery")
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.025, 0.95, 0.025), Vector3(s * w * 0.15, 0.44, 0), metal, "steel", false, 0.0)
	_b(n, Vector3(0.25, 0.12, 0.12), Vector3(w * 0.3, 0.96, 0), k.flat("iron_blue", Color(0.2, 0.45, 0.85), 0.3), "appliance", false)


func drying_rack(n: Node3D, w: float, d: float) -> void:
	for s in [-1.0, 1.0]:
		_b(n, Vector3(w, 0.02, 0.02), Vector3(0, 0.9, s * d * 0.3), metal, "steel", false)
		_b(n, Vector3(0.02, 0.9, 0.02), Vector3(s * w / 2.0, 0.45, 0), metal, "steel", false)
	for i in 3:
		_b(n, Vector3(0.35, 0.45, 0.01), Vector3(-w * 0.3 + i * w * 0.3, 0.65, 0), k.flat("towel_%d" % i, Color.from_hsv(rng.randf(), 0.4, 0.85), 0.95), "upholstery", false)
	_solid(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), "upholstery")


func hamper(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.65, d), Vector3(0, 0.325, 0), k.flat("wicker", Color(0.7, 0.58, 0.4), 0.95), "wood_crate")


func shoe_rack(n: Node3D, w: float, d: float) -> void:
	for i in 2:
		_b(n, Vector3(w, 0.03, d), Vector3(0, 0.12 + i * 0.22, 0), wood, "wood", i == 0)
		var x := -w / 2.0 + 0.1
		while x < w / 2.0 - 0.1:
			_b(n, Vector3(0.1, 0.1, 0.26), Vector3(x, 0.19 + i * 0.22, 0), k.flat("shoe_%d" % (int(x * 10) % 4), [Color(0.1, 0.08, 0.07), Color(0.45, 0.28, 0.15), Color(0.9, 0.9, 0.9), Color(0.2, 0.3, 0.6)][absi(int(x * 10)) % 4], 0.6), "upholstery", false)
			x += 0.14
	_solid(n, Vector3(w, 0.45, d), Vector3(0, 0.225, 0), "wood")


func console_table(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.04, d), Vector3(0, 0.78, 0), wood, "wood")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_b(n, Vector3(0.04, 0.76, 0.04), Vector3(sx * (w / 2.0 - 0.04), 0.38, sz * (d / 2.0 - 0.04)), wood, "wood", false)
	_solid(n, Vector3(w, 0.8, d), Vector3(0, 0.4, 0), "wood")
	_b(n, Vector3(w * 0.7, 0.8, 0.03), Vector3(0, 1.55, -d / 2.0 + 0.015), mirror, "glass", false)
	_ball(n, 0.08, 0.2, Vector3(w * 0.3, 0.9, 0), k.flat("vase", Color(0.3, 0.45, 0.6), 0.2))


func luggage(n: Node3D, w: float, d: float) -> void:
	var y := 0.0
	for i in rng.randi_range(1, 2):
		var h := rng.randf_range(0.55, 0.7) if i == 0 else rng.randf_range(0.35, 0.45)
		_b(n, Vector3(w * (1.0 - i * 0.15), h, d * (1.0 - i * 0.1)), Vector3(0, y + h / 2.0, 0), k.flat("suitcase_%d" % i, [Color(0.12, 0.12, 0.14), Color(0.3, 0.12, 0.1), Color(0.15, 0.25, 0.4)][rng.randi() % 3], 0.4), "upholstery")
		y += h


# ------------------------------------------------------------------ helpers

## A cylinder lying along local X (or, with `along_z`, along Z): bars, plates, rods.
func _cyl_x(n: Node3D, r: float, length: float, pos: Vector3, m: Material, x_off := 0.0, along_z := false, along_z_body := false) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = length
	mesh.radial_segments = 10
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos + Vector3(x_off, 0, 0)
	if along_z or along_z_body:
		mi.rotation_degrees.x = 90.0
	else:
		mi.rotation_degrees.z = 90.0
	n.add_child(mi)


func randf_rng(a: float, b: float) -> float:
	return rng.randf_range(a, b)
