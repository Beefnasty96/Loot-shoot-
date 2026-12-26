class_name HospitalExtras
extends HospitalFurniture
## More for a generated hospital: physical therapy, MRI, the morgue, medical records, the
## on-call room, dialysis, the newborn nursery, and the kids' and maternity rooms. Same
## rules as Furniture: origin on the floor at the middle of the footprint, back to -Z,
## front to +Z.


func _hx(name: String, c: Color, rough := 0.5, metal_v := 0.0) -> Material:
	return k.flat("hx_" + name, c, rough, metal_v)


func _shine() -> Material:
	return _hx("stainless", Color(0.75, 0.77, 0.78), 0.2, 0.8)


func _lamp(name: String, c: Color, e := 1.3) -> Material:
	return k.mat("hx_glow_" + name, func():
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = e
		return m)


func _rail(n: Node3D, r: float, length: float, pos: Vector3, m: Material, along_z := false) -> void:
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


# ------------------------------------------------------------------ physical therapy

func parallel_bars(n: Node3D, w: float, d: float) -> void:
	var base := _hx("pt_base", Color(0.35, 0.36, 0.38), 0.5, 0.3)
	_b(n, Vector3(w, 0.05, d), Vector3(0, 0.025, 0), _hx("pt_platform", Color(0.45, 0.55, 0.7), 0.6), "wood")
	for s in [-1.0, 1.0]:
		for e in [-1.0, 1.0]:
			_b(n, Vector3(0.05, 0.9, 0.05), Vector3(e * (w / 2.0 - 0.1), 0.5, s * (d / 2.0 - 0.08)), base, "steel", false)
		_rail(n, 0.02, w - 0.1, Vector3(0, 0.95, s * (d / 2.0 - 0.08)), _shine())
	_solid(n, Vector3(w, 1.0, 0.1), Vector3(0, 0.5, -(d / 2.0 - 0.08)), "steel")
	_solid(n, Vector3(w, 1.0, 0.1), Vector3(0, 0.5, d / 2.0 - 0.08), "steel")


func treatment_table(n: Node3D, w: float, d: float) -> void:
	var pad := _hx("pt_vinyl", Color(0.15, 0.3, 0.45), 0.5)
	_b(n, Vector3(w, 0.12, d), Vector3(0, 0.58, 0), pad, "upholstery")
	_b(n, Vector3(w - 0.3, 0.5, d - 0.25), Vector3(0, 0.27, 0), _hx("pt_base", Color(0.35, 0.36, 0.38), 0.5, 0.3), "sheet_metal")
	_b(n, Vector3(0.35, 0.08, d - 0.3), Vector3(-w / 2.0 + 0.2, 0.68, 0), _hx("pillow", Color(0.95, 0.95, 0.93)), "upholstery", false)


func exercise_bike(n: Node3D, _w: float, d: float) -> void:
	var frame := _hx("bike_frame", Color(0.2, 0.2, 0.22), 0.4, 0.4)
	_b(n, Vector3(0.45, 0.06, d), Vector3(0, 0.03, 0), frame, "steel", false)
	_b(n, Vector3(0.08, 0.7, 0.08), Vector3(0, 0.4, 0.25), frame, "steel")
	_b(n, Vector3(0.28, 0.08, 0.3), Vector3(0, 0.78, 0.3), _hx("bike_seat", Color(0.08, 0.08, 0.08), 0.6), "rubber", false)
	_b(n, Vector3(0.08, 1.0, 0.08), Vector3(0, 0.55, -0.3), frame, "steel")
	_b(n, Vector3(0.45, 0.04, 0.04), Vector3(0, 1.05, -0.3), frame, "steel", false)
	_b(n, Vector3(0.22, 0.16, 0.06), Vector3(0, 1.15, -0.34), _lamp("bike_lcd", Color(0.3, 0.8, 0.6), 0.8), "crt", false)
	_rail(n, 0.2, 0.06, Vector3(0, 0.35, -0.15), frame)


## Practice stairs: up three steps, a landing, down three, with rails.
func therapy_stairs(n: Node3D, w: float, d: float) -> void:
	var wood_s := _hx("pt_steps", Color(0.7, 0.55, 0.35), 0.6)
	var step := w / 7.0
	for i in 3:
		var h := (i + 1) * 0.15
		for s in [-1.0, 1.0]:
			_b(n, Vector3(step, h, d - 0.1), Vector3(s * (w / 2.0 - step * (i + 0.5)), h / 2.0, 0), wood_s, "wood")
	_b(n, Vector3(step, 0.45, d - 0.1), Vector3(0, 0.225, 0), wood_s, "wood")
	for s in [-1.0, 1.0]:
		_rail(n, 0.02, w, Vector3(0, 1.3, s * (d / 2.0 - 0.03)), _shine())


# ------------------------------------------------------------------ MRI

func mri_machine(n: Node3D, w: float, d: float) -> void:
	var shell := _hx("mri_shell", Color(0.94, 0.95, 0.96), 0.3)
	_b(n, Vector3(w * 0.5, 2.0, 1.6), Vector3(0, 1.0, -d / 2.0 + 0.8), shell, "steel")
	var bore := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.32
	cm.bottom_radius = 0.32
	cm.height = 1.62
	cm.radial_segments = 18
	bore.mesh = cm
	bore.material_override = _hx("mri_bore", Color(0.85, 0.87, 0.9), 0.3)
	bore.rotation_degrees.x = 90.0
	bore.position = Vector3(0, 0.95, -d / 2.0 + 0.8)
	n.add_child(bore)
	_b(n, Vector3(w * 0.5 + 0.02, 0.12, 0.02), Vector3(0, 1.6, -d / 2.0 + 1.61), _lamp("mri_strip", Color(0.3, 0.6, 1.0), 1.2), "glass", false)
	_b(n, Vector3(0.6, 0.65, d - 1.6), Vector3(0, 0.33, d / 2.0 - (d - 1.6) / 2.0), shell, "sheet_metal")
	_b(n, Vector3(0.5, 0.06, d - 1.4), Vector3(0, 0.69, d / 2.0 - (d - 1.4) / 2.0 - 0.1), _hx("mri_pad", Color(0.25, 0.35, 0.55), 0.6), "upholstery", false)


# ------------------------------------------------------------------ morgue

## A wall of body drawers: stainless doors with handles, a cooler unit on top.
func morgue_cooler(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.9, d), Vector3(0, 0.95, 0), _shine(), "appliance")
	var cols := maxi(1, int(w / 0.8))
	for c in cols:
		for row in 3:
			var x := -w / 2.0 + (c + 0.5) * w / cols
			var y := 0.35 + row * 0.6
			_b(n, Vector3(w / cols - 0.06, 0.52, 0.02), Vector3(x, y, d / 2.0 + 0.01), _hx("drawer_door", Color(0.68, 0.7, 0.72), 0.25, 0.7), "appliance", false)
			_b(n, Vector3(0.18, 0.04, 0.05), Vector3(x, y + 0.12, d / 2.0 + 0.035), _hx("drawer_handle", Color(0.3, 0.3, 0.32), 0.3, 0.8), "steel", false)
	_b(n, Vector3(w * 0.5, 0.3, d * 0.6), Vector3(0, 2.05, -d * 0.15), _hx("cooler_unit", Color(0.55, 0.57, 0.58), 0.4, 0.4), "sheet_metal", false)


func autopsy_table(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.06, d), Vector3(0, 0.88, 0), _shine(), "steel")
	for s in [-1.0, 1.0]:
		_b(n, Vector3(w, 0.06, 0.03), Vector3(0, 0.93, s * (d / 2.0 - 0.015)), _shine(), "steel", false)
	_b(n, Vector3(0.3, 0.85, 0.3), Vector3(0, 0.425, 0), _shine(), "steel")
	_b(n, Vector3(0.12, 0.3, 0.12), Vector3(w / 2.0 - 0.1, 1.1, 0), _shine(), "steel", false)


# ------------------------------------------------------------------ records, on-call

## Floor-to-ceiling shelves of colour-tabbed patient charts.
func chart_shelves(n: Node3D, w: float, d: float) -> void:
	var frame := _hx("chart_frame", Color(0.55, 0.57, 0.6), 0.4, 0.3)
	_b(n, Vector3(w, 2.1, 0.03), Vector3(0, 1.05, -d / 2.0 + 0.015), frame, "sheet_metal")
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.03, 2.1, d), Vector3(s * (w / 2.0 - 0.015), 1.05, 0), frame, "sheet_metal", false)
	for i in 6:
		var y := 0.1 + i * 0.34
		_b(n, Vector3(w, 0.02, d), Vector3(0, y, 0), frame, "sheet_metal", false)
		var x := -w / 2.0 + 0.04
		while x < w / 2.0 - 0.04:
			var cw := rng.randf_range(0.02, 0.05)
			_b(n, Vector3(cw, 0.26, d * 0.8), Vector3(x + cw / 2.0, y + 0.14, 0), _hx("chart_%d" % (rng.randi() % 5), [Color(0.85, 0.75, 0.45), Color(0.8, 0.3, 0.25), Color(0.3, 0.5, 0.8), Color(0.35, 0.65, 0.35), Color(0.9, 0.85, 0.3)][rng.randi() % 5], 0.8), "wood_crate", false)
			x += cw + 0.003
	_solid(n, Vector3(w, 2.1, d), Vector3(0, 1.05, 0), "wood_crate")


## A narrow bed with a blanket, for the doctor on call.
func on_call_bed(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.35, d), Vector3(0, 0.175, 0), _hx("bed_frame", Color(0.5, 0.52, 0.55), 0.4, 0.3), "sheet_metal")
	_b(n, Vector3(w - 0.04, 0.16, d - 0.04), Vector3(0, 0.43, 0), _hx("blanket", Color(0.35, 0.45, 0.6), 0.95), "upholstery")
	_b(n, Vector3(w - 0.2, 0.1, 0.35), Vector3(0, 0.55, -d / 2.0 + 0.25), _hx("pillow", Color(0.95, 0.95, 0.93)), "upholstery", false)


# ------------------------------------------------------------------ dialysis

## A treatment recliner with the dialysis machine beside it.
func dialysis_chair(n: Node3D, w: float, d: float) -> void:
	var vinyl := _hx("dialysis_vinyl", Color(0.3, 0.45, 0.6), 0.5)
	var cw := w - 0.55
	_b(n, Vector3(cw, 0.45, d - 0.2), Vector3(-0.27, 0.225, 0.05), vinyl, "upholstery")
	_b(n, Vector3(cw, 0.75, 0.2), Vector3(-0.27, 0.75, -d / 2.0 + 0.2), vinyl, "upholstery", true, 0.0)
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.1, 0.2, d - 0.4), Vector3(-0.27 + s * (cw / 2.0 - 0.05), 0.55, 0.05), vinyl, "upholstery", false)
	var mach := _hx("dialysis_machine", Color(0.92, 0.93, 0.94), 0.35)
	_b(n, Vector3(0.45, 1.3, 0.45), Vector3(w / 2.0 - 0.25, 0.65, -0.1), mach, "appliance")
	_b(n, Vector3(0.32, 0.24, 0.02), Vector3(w / 2.0 - 0.25, 1.2, 0.13), _lamp("dialysis_screen", Color(0.3, 0.6, 0.9), 0.8), "glass", false)
	_rail(n, 0.03, 0.4, Vector3(w / 2.0 - 0.25, 0.9, 0.14), _hx("blood_line", Color(0.6, 0.05, 0.05), 0.3))


# ------------------------------------------------------------------ babies and kids

func bassinet(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.03, d), Vector3(0, 0.6, 0), _shine(), "steel", false)
	for sx in [-1.0, 1.0]:
		_b(n, Vector3(0.03, 0.6, 0.03), Vector3(sx * (w / 2.0 - 0.04), 0.3, 0), _shine(), "steel", false)
	_b(n, Vector3(w - 0.04, 0.28, d - 0.04), Vector3(0, 0.76, 0), _hx("bassinet_tub", Color(0.85, 0.92, 0.97), 0.2), "glass")
	_b(n, Vector3(w - 0.12, 0.08, d * 0.5), Vector3(0, 0.68, 0.0), _hx("swaddle_" + ["pink", "blue"][rng.randi() % 2], [Color(0.95, 0.75, 0.8), Color(0.7, 0.82, 0.95)][rng.randi() % 2], 0.95), "upholstery", false)


func infant_warmer(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), _hx("warmer_base", Color(0.9, 0.9, 0.88), 0.4), "appliance")
	_b(n, Vector3(w - 0.06, 0.06, d - 0.06), Vector3(0, 0.93, 0), _hx("warmer_pad", Color(0.75, 0.85, 0.95), 0.6), "upholstery", false)
	_b(n, Vector3(0.08, 1.0, 0.08), Vector3(0, 1.4, -d / 2.0 + 0.05), _hx("warmer_base", Color(0.9, 0.9, 0.88), 0.4), "sheet_metal")
	_b(n, Vector3(w * 0.7, 0.1, d * 0.6), Vector3(0, 1.9, -d / 2.0 + d * 0.3), _hx("warmer_base", Color(0.9, 0.9, 0.88), 0.4), "sheet_metal", false)
	_b(n, Vector3(w * 0.6, 0.01, d * 0.5), Vector3(0, 1.845, -d / 2.0 + d * 0.3), _lamp("warmer_heat", Color(1.0, 0.45, 0.2), 1.6), "glass", false)


## A child-size bed with high rails, bright bedding.
func peds_crib(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.5, d), Vector3(0, 0.25, 0), _hx("peds_frame", Color(0.95, 0.95, 0.95), 0.3), "sheet_metal")
	_b(n, Vector3(w - 0.06, 0.12, d - 0.06), Vector3(0, 0.56, 0), _hx("peds_sheet", Color.from_hsv(rng.randf(), 0.45, 0.95), 0.9), "upholstery")
	for s in [-1.0, 1.0]:
		for i in 8:
			_b(n, Vector3(0.02, 0.5, 0.02), Vector3(s * (w / 2.0 - 0.02), 0.8, -d / 2.0 + 0.1 + i * (d - 0.2) / 7.0), _hx("peds_frame", Color(0.95, 0.95, 0.95), 0.3), "sheet_metal", false)
		_b(n, Vector3(0.03, 0.03, d), Vector3(s * (w / 2.0 - 0.02), 1.06, 0), _hx("peds_rail", Color(0.3, 0.6, 0.9), 0.4), "sheet_metal", false)
	_ball(n, 0.1, 0.22, Vector3(w * 0.15, 0.72, d * 0.2), _hx("teddy", Color(0.6, 0.42, 0.25), 0.95))


## A bright mural on the wall: hills, a sun, a few round clouds.
func mural(n: Node3D, w: float) -> void:
	var h := 1.4
	_b(n, Vector3(w, h, 0.005), Vector3(0, 1.3, 0.005), _hx("mural_sky", Color(0.55, 0.8, 0.95), 0.9), "drywall", false)
	_b(n, Vector3(w, h * 0.35, 0.006), Vector3(0, 1.3 - h * 0.325, 0.008), _hx("mural_hill", Color(0.45, 0.75, 0.35), 0.9), "drywall", false)
	var sun := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 0.16
	cm.height = 0.005
	sun.mesh = cm
	sun.material_override = _hx("mural_sun", Color(1.0, 0.85, 0.25), 0.8)
	sun.rotation_degrees.x = 90.0
	sun.position = Vector3(w * 0.3, 1.75, 0.012)
	n.add_child(sun)
	for i in 3:
		_ball(n, 0.12, 0.08, Vector3(-w * 0.3 + i * 0.32, 1.8 - (i % 2) * 0.08, 0.02), _hx("mural_cloud", Color(0.98, 0.98, 1.0), 0.9))


func toy_box(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.45, d), Vector3(0, 0.225, 0), _hx("toybox_" + ["red", "blue", "yellow"][rng.randi() % 3], [Color(0.85, 0.2, 0.15), Color(0.2, 0.45, 0.85), Color(0.95, 0.8, 0.2)][rng.randi() % 3], 0.4), "wood")
	for i in 3:
		_ball(n, 0.06, 0.12, Vector3(-w * 0.25 + i * w * 0.25, 0.5, 0), _hx("toy_ball_%d" % i, Color.from_hsv(i * 0.3, 0.7, 0.9), 0.3))
