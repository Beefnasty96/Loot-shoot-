class_name HospitalFurniture
extends BankFurniture
## Hospital fittings, built like Furniture (each piece centred on its node, back
## against the wall at -Z, front toward +Z): hospital beds, IV poles, vitals
## monitors on stands, overbed tables, privacy curtains on ceiling tracks, the
## nurses' station counter, crash carts, wheelchairs, gurneys, operating tables
## under their lights, anesthesia machines, a CT scanner, X-ray, exam tables,
## lab benches with analyzers, the headwall over each bed, hand sanitizer,
## sharps boxes, a pew for the chapel.
## Sizes: hospital bed 36 x 88 in, gurney 30 x 80 in, operating table 20 x 76 in,
## CT gantry about 6 ft across, curtain track at 9 ft.

var bed_frame: Material
var linen: Material
var blanket: Material
var curtain: Material
var scrub: Material
var crash_red: Material
var vinyl: Material
var chrome: Material


func _init(kit: LevelKit, r: RandomNumberGenerator) -> void:
	super(kit, r)
	bed_frame = k.flat("bed_frame", Color(0.86, 0.85, 0.8), 0.45)
	linen = k.flat("hospital_linen", Color(0.94, 0.95, 0.96), 0.9)
	var bl: Array = [Color(0.55, 0.68, 0.8), Color(0.75, 0.78, 0.7), Color(0.85, 0.8, 0.66), Color(0.62, 0.74, 0.72)]
	var bc: Color = bl[rng.randi() % bl.size()]
	blanket = k.flat("hospital_blanket_%s" % bc.to_html(), bc, 0.95)
	var cl: Array = [Color(0.66, 0.8, 0.84), Color(0.76, 0.8, 0.9), Color(0.88, 0.85, 0.72), Color(0.74, 0.84, 0.72)]
	var cc: Color = cl[rng.randi() % cl.size()]
	curtain = k.mat("curtain_%s" % cc.to_html(), func():
		var m := StandardMaterial3D.new()
		m.albedo_color = cc
		m.roughness = 0.95
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)
	scrub = k.flat("scrub_green", Color(0.3, 0.52, 0.48), 0.9)
	crash_red = k.flat("crash_cart", Color(0.72, 0.12, 0.1), 0.45, 0.2)
	vinyl = k.flat("exam_vinyl", Color(0.22, 0.32, 0.4), 0.55)
	chrome = k.flat("chrome", Color(0.8, 0.81, 0.82), 0.2, 0.9)


# ------------------------------------------------------------------ patient rooms

## A hospital bed, head against the wall: the frame on casters, the mattress,
## pillow and blanket, head and foot boards, side rails up at the head.
func hospital_bed(n: Node3D, w: float, d: float) -> void:
	_solid(n, Vector3(w, 0.7, d), Vector3(0, 0.35, 0), "mattress")
	_b(n, Vector3(w - 0.14, 0.22, d - 0.3), Vector3(0, 0.3, 0.02), steel, "sheet_metal", false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_b(n, Vector3(0.07, 0.18, 0.07), Vector3(sx * (w / 2.0 - 0.12), 0.09, sz * (d / 2.0 - 0.18)), black, "steel", false)
	_b(n, Vector3(w - 0.1, 0.16, d - 0.2), Vector3(0, 0.5, 0.02), linen, "mattress", false)
	_b(n, Vector3(w, 0.62, 0.06), Vector3(0, 0.6, -d / 2.0 + 0.04), bed_frame, "wood", false)
	_b(n, Vector3(w, 0.42, 0.06), Vector3(0, 0.5, d / 2.0 - 0.04), bed_frame, "wood", false)
	for sx in [-1.0, 1.0]:
		_b(n, Vector3(0.035, 0.2, d * 0.42), Vector3(sx * (w / 2.0 - 0.02), 0.7, -d * 0.2), bed_frame, "wood", false)
	_b(n, Vector3(w * 0.62, 0.11, 0.42), Vector3(0, 0.63, -d / 2.0 + 0.34), linen, "mattress", false)
	_b(n, Vector3(w - 0.08, 0.04, d * 0.56), Vector3(0, 0.6, d * 0.16), blanket, "mattress", false)


## The headwall over a bed: the panel with the oxygen and suction outlets, the reading light.
func headwall(n: Node3D, w: float) -> void:
	_b(n, Vector3(w, 0.32, 0.08), Vector3(0, 1.45, 0.04), bed_frame, "sheet_metal", false)
	for i in 3:
		_b(n, Vector3(0.06, 0.06, 0.04), Vector3(-w * 0.3 + i * 0.12, 1.45, 0.1), [k.flat("o2_green", Color(0.15, 0.55, 0.25)), white_board, k.flat("vac_black", Color(0.08, 0.08, 0.08))][i], "steel", false)
	_b(n, Vector3(w * 0.5, 0.06, 0.12), Vector3(w * 0.15, 1.85, 0.06), glow_light(), "light_fixture", false)


func glow_light() -> Material:
	return k.mat("bed_light", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.97, 0.9)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.95, 0.85)
		m.emission_energy_multiplier = 0.6
		return m)


func iv_pole(n: Node3D, _w: float, _d: float) -> void:
	_solid(n, Vector3(0.3, 1.9, 0.3), Vector3(0, 0.95, 0), "steel")
	for a in [0.0, 72.0, 144.0, 216.0, 288.0]:
		_b(n, Vector3(0.03, 0.03, 0.28), Vector3(sin(deg_to_rad(a)) * 0.13, 0.08, cos(deg_to_rad(a)) * 0.13), chrome, "steel", false, a)
	_cyl(n, 0.013, 1.85, Vector3(0, 1.0, 0), chrome)
	_b(n, Vector3(0.3, 0.015, 0.015), Vector3(0, 1.9, 0), chrome, "steel", false)
	var bag := k.mat("iv_bag", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.85, 0.92, 0.95, 0.55)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.2
		return m)
	_b(n, Vector3(0.12, 0.2, 0.04), Vector3(0.11, 1.74, 0), bag, "gel", false)
	_b(n, Vector3(0.1, 0.14, 0.1), Vector3(0.0, 1.1, 0.04), steel, "sheet_metal", false)      # the pump


## A vitals monitor on a rolling stand, its screen lit.
func vitals_monitor(n: Node3D, _w: float, _d: float) -> void:
	_solid(n, Vector3(0.45, 1.5, 0.45), Vector3(0, 0.75, 0), "sheet_metal")
	_b(n, Vector3(0.45, 0.04, 0.45), Vector3(0, 0.1, 0), black, "steel", false)
	_cyl(n, 0.02, 1.2, Vector3(0, 0.7, 0), chrome)
	_b(n, Vector3(0.36, 0.3, 0.12), Vector3(0, 1.4, 0), black, "crt", false)
	_b(n, Vector3(0.3, 0.22, 0.005), Vector3(0, 1.41, 0.062), glow, "crt", false)
	var line := k.flat("ecg_line", Color(0.2, 0.95, 0.35))
	_b(n, Vector3(0.24, 0.006, 0.004), Vector3(0, 1.45, 0.066), line, "crt", false)


func overbed_table(n: Node3D, w: float, d: float) -> void:
	_solid(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), "wood")
	_b(n, Vector3(w * 0.3, 0.04, d), Vector3(-w * 0.35, 0.06, 0), steel, "steel", false)
	_b(n, Vector3(0.05, 0.8, 0.05), Vector3(-w * 0.42, 0.46, 0), chrome, "steel", false)
	_b(n, Vector3(w, 0.03, d), Vector3(0, 0.88, 0), laminate, "wood", false)
	_b(n, Vector3(0.08, 0.1, 0.08), Vector3(w * 0.2, 0.95, 0.05), k.flat("water_jug", Color(0.85, 0.78, 0.55), 0.5), "wood", false)


## A privacy curtain hanging from a ceiling track (not solid: you can walk and shoot through it).
func privacy_curtain(n: Node3D, w: float, _d: float) -> void:
	_b(n, Vector3(w, 0.025, 0.04), Vector3(0, 2.78, 0), chrome, "steel", false)
	_b(n, Vector3(w * 0.92, 2.1, 0.012), Vector3(0, 0.45 + 1.05, 0), curtain, "upholstery", false)
	for i in int(w / 0.25):
		_b(n, Vector3(0.006, 0.3, 0.006), Vector3(-w * 0.46 + i * 0.25, 2.62, 0), chrome, "steel", false)


func visitor_chair(n: Node3D, _w: float, _d: float) -> void:
	_solid(n, Vector3(0.65, 0.9, 0.7), Vector3(0, 0.45, 0), "upholstery")
	_b(n, Vector3(0.62, 0.14, 0.6), Vector3(0, 0.45, 0.03), vinyl, "upholstery", false)
	_b(n, Vector3(0.62, 0.55, 0.12), Vector3(0, 0.8, -0.28), vinyl, "upholstery", false)
	for sx in [-1.0, 1.0]:
		_b(n, Vector3(0.08, 0.25, 0.6), Vector3(sx * 0.3, 0.6, 0.02), wood, "wood", false)
		_b(n, Vector3(0.05, 0.38, 0.05), Vector3(sx * 0.27, 0.19, 0.0), wood, "wood", false)


func wardrobe(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.95, d), Vector3(0, 0.975, 0), laminate, "cabinet")
	_b(n, Vector3(0.006, 1.8, 0.01), Vector3(0, 1.0, d / 2.0 + 0.004), black, "cabinet", false)


func hand_sanitizer(n: Node3D, _w: float) -> void:
	_b(n, Vector3(0.13, 0.24, 0.1), Vector3(0, 1.25, 0.05), white_board, "sheet_metal", false)
	_b(n, Vector3(0.06, 0.03, 0.06), Vector3(0, 1.1, 0.07), k.flat("pump_grey", Color(0.4, 0.42, 0.45)), "sheet_metal", false)


func sharps_box(n: Node3D, _w: float) -> void:
	_b(n, Vector3(0.28, 0.3, 0.16), Vector3(0, 1.35, 0.08), crash_red, "sheet_metal", false)


func whiteboard_small(n: Node3D, w: float) -> void:
	_b(n, Vector3(w, 0.6, 0.02), Vector3(0, 1.5, 0.01), white_board, "wood", false)


# ------------------------------------------------------------------ nursing

## The nurses' station: a high counter round the front, a work desk behind with computers.
func nurse_station(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.1, 0.35), Vector3(0, 0.55, d / 2.0 - 0.175), laminate, "cabinet")
	_b(n, Vector3(w + 0.1, 0.04, 0.42), Vector3(0, 1.12, d / 2.0 - 0.2), stone_top, "wood", false)
	for sx in [-1.0, 1.0]:
		_b(n, Vector3(0.35, 1.1, d - 0.35), Vector3(sx * (w / 2.0 - 0.175), 0.55, -0.175), laminate, "cabinet")
	_b(n, Vector3(w - 0.7, 0.04, 0.7), Vector3(0, 0.76, d / 2.0 - 0.75), stone_top, "wood", false)
	var m := maxi(1, int((w - 0.8) / 1.0))
	for i in m:
		_monitor(n, Vector3(-w / 2.0 + 0.4 + (w - 0.8) * (i + 0.5) / m, 0.78, d / 2.0 - 0.95), 180.0)


func med_cart(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.95, d), Vector3(0, 0.55, 0), k.flat("med_cart_blue", Color(0.25, 0.42, 0.62), 0.5), "sheet_metal")
	for i in 5:
		_b(n, Vector3(w - 0.06, 0.006, 0.01), Vector3(0, 0.22 + i * 0.16, d / 2.0 + 0.005), black, "sheet_metal", false)
	_b(n, Vector3(0.3, 0.25, 0.22), Vector3(-w * 0.2, 1.15, 0), black, "crt", false)


## The red crash cart: drawers, the defibrillator on top, the oxygen bottle on its side.
func crash_cart(n: Node3D, w: float, d: float) -> void:
	w -= 0.12                     # the oxygen bottle's on its side, inside the spot
	var x := -0.06
	_b(n, Vector3(w, 1.0, d), Vector3(x, 0.58, 0), crash_red, "sheet_metal")
	for i in 5:
		_b(n, Vector3(w - 0.06, 0.006, 0.01), Vector3(x, 0.25 + i * 0.17, d / 2.0 + 0.005), black, "sheet_metal", false)
	_b(n, Vector3(0.36, 0.2, 0.28), Vector3(x, 1.18, 0), k.flat("defib_yellow", Color(0.85, 0.72, 0.15), 0.5), "sheet_metal", false)
	_cyl(n, 0.06, 0.7, Vector3(w / 2.0, 0.6, 0), k.flat("o2_bottle", Color(0.2, 0.55, 0.3), 0.4, 0.4))


func wheelchair(n: Node3D, _w: float, _d: float) -> void:
	_solid(n, Vector3(0.65, 0.9, 0.75), Vector3(0, 0.45, 0), "sheet_metal")
	_b(n, Vector3(0.45, 0.06, 0.45), Vector3(0, 0.5, 0.05), black, "upholstery", false)
	_b(n, Vector3(0.45, 0.4, 0.04), Vector3(0, 0.75, -0.18), black, "upholstery", false)
	for sx in [-1.0, 1.0]:
		var wheel := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.3
		cm.bottom_radius = 0.3
		cm.height = 0.03
		cm.radial_segments = 16
		wheel.mesh = cm
		wheel.material_override = chrome
		wheel.rotation_degrees.z = 90.0
		wheel.position = Vector3(sx * 0.3, 0.3, -0.05)
		n.add_child(wheel)
		_b(n, Vector3(0.03, 0.03, 0.3), Vector3(sx * 0.2, 0.06, 0.28), chrome, "steel", false)


## A gurney (stretcher): the thin pad on a rolling frame, rails down.
func gurney(n: Node3D, w: float, d: float) -> void:
	_solid(n, Vector3(w, 0.85, d), Vector3(0, 0.42, 0), "mattress")
	_b(n, Vector3(w - 0.1, 0.06, d - 0.1), Vector3(0, 0.4, 0), steel, "sheet_metal", false)
	_b(n, Vector3(w - 0.05, 0.1, d), Vector3(0, 0.82, 0), linen, "mattress", false)
	_b(n, Vector3(w * 0.55, 0.08, 0.35), Vector3(0, 0.9, -d / 2.0 + 0.25), linen, "mattress", false)
	for sx in [-1.0, 1.0]:
		_b(n, Vector3(0.04, 0.7, 0.04), Vector3(sx * (w / 2.0 - 0.08), 0.45, -d / 2.0 + 0.2), chrome, "steel", false)
		_b(n, Vector3(0.04, 0.7, 0.04), Vector3(sx * (w / 2.0 - 0.08), 0.45, d / 2.0 - 0.2), chrome, "steel", false)
		_b(n, Vector3(0.03, 0.05, d * 0.7), Vector3(sx * (w / 2.0), 0.7, 0), chrome, "steel", false)


# ------------------------------------------------------------------ surgery, imaging, lab

func operating_table(n: Node3D, w: float, d: float) -> void:
	_solid(n, Vector3(w, 0.95, d), Vector3(0, 0.48, 0), "steel")
	_b(n, Vector3(0.6, 0.1, 0.9), Vector3(0, 0.05, 0), steel, "steel", false)
	_b(n, Vector3(0.25, 0.75, 0.35), Vector3(0, 0.45, 0), steel, "steel", false)
	_b(n, Vector3(w, 0.1, d), Vector3(0, 0.88, 0), black, "mattress", false)
	_b(n, Vector3(w + 0.02, 0.012, d * 0.7), Vector3(0, 0.94, d * 0.1), scrub, "upholstery", false)


## The surgical lights: two big round heads on arms, hung from the ceiling (h: the ceiling's height).
func surgical_light(n: Node3D, _w: float, h := 2.9) -> void:
	_cyl(n, 0.05, 0.5, Vector3(0, h - 0.25, 0), chrome)
	var face := k.mat("surgical_lamp", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1, 1, 1)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.98, 0.94)
		m.emission_energy_multiplier = 1.6
		return m)
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.6, 0.04, 0.04), Vector3(s * 0.3, h - 0.5, 0), chrome, "steel", false)
		_cyl(n, 0.32, 0.12, Vector3(s * 0.6, h - 0.9, 0), white_board)
		_cyl(n, 0.26, 0.02, Vector3(s * 0.6, h - 0.97, 0), face)
		_b(n, Vector3(0.04, 0.4, 0.04), Vector3(s * 0.6, h - 0.68, 0), chrome, "steel", false)


func anesthesia_machine(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.3, d), Vector3(0, 0.65, 0), k.flat("anes_grey", Color(0.75, 0.77, 0.78), 0.5), "appliance")
	_b(n, Vector3(w * 0.8, 0.35, 0.06), Vector3(0, 1.5, -d * 0.2), black, "crt", false)
	_b(n, Vector3(w * 0.7, 0.28, 0.005), Vector3(0, 1.5, -d * 0.2 + 0.035), glow, "crt", false)
	for i in 3:
		_cyl(n, 0.05, 0.6, Vector3(-w * 0.3 + i * w * 0.3, 0.45, d / 2.0 + 0.05), [k.flat("o2_green", Color(0.15, 0.55, 0.25)), k.flat("n2o_blue", Color(0.15, 0.3, 0.65)), k.flat("air_yellow", Color(0.85, 0.72, 0.15))][i])


func instrument_table(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.03, d), Vector3(0, 0.95, 0), chrome, "steel")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_b(n, Vector3(0.03, 0.93, 0.03), Vector3(sx * (w / 2.0 - 0.04), 0.47, sz * (d / 2.0 - 0.04)), chrome, "steel", false)
	_b(n, Vector3(w - 0.05, 0.005, d - 0.05), Vector3(0, 0.97, 0), scrub, "upholstery", false)


## The CT scanner: the ring (the gantry) with the table running into it.
func ct_scanner(n: Node3D, w: float, d: float) -> void:
	_solid(n, Vector3(w, 1.95, 0.9), Vector3(0, 0.98, -d / 2.0 + 0.45), "appliance")
	var shell := k.flat("ct_shell", Color(0.93, 0.93, 0.92), 0.35)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.38
	tm.outer_radius = 0.95
	tm.rings = 24
	tm.ring_segments = 10
	ring.mesh = tm
	ring.material_override = shell
	ring.rotation_degrees.x = 90.0
	ring.scale = Vector3(1.0, 0.75, 1.0)
	ring.position = Vector3(0, 1.0, -d / 2.0 + 0.45)
	n.add_child(ring)
	_b(n, Vector3(w * 0.95, 0.4, 0.8), Vector3(0, 0.2, -d / 2.0 + 0.45), shell, "appliance", false)
	_b(n, Vector3(0.55, 0.75, d - 1.0), Vector3(0, 0.38, 0.4), shell, "appliance")
	_b(n, Vector3(0.45, 0.08, d - 0.6), Vector3(0, 0.8, 0.2), k.flat("ct_pad", Color(0.15, 0.15, 0.17), 0.6), "mattress", false)


func xray_machine(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.75, d), Vector3(0, 0.375, 0), steel, "appliance")
	_b(n, Vector3(w - 0.1, 0.06, d - 0.1), Vector3(0, 0.78, 0), black, "mattress", false)
	_b(n, Vector3(0.12, 2.6, 0.12), Vector3(-w / 2.0 - 0.2, 1.3, 0), steel, "steel")
	_b(n, Vector3(0.9, 0.1, 0.1), Vector3(-w / 2.0 + 0.25, 2.2, 0), steel, "steel", false)
	_b(n, Vector3(0.35, 0.3, 0.35), Vector3(0.2 - w / 2.0 + 0.6, 1.95, 0), k.flat("xray_head", Color(0.88, 0.88, 0.86), 0.4), "appliance", false)


func exam_table(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.65, d - 0.3), Vector3(0, 0.33, 0.0), laminate, "cabinet")
	_b(n, Vector3(w, 0.1, d), Vector3(0, 0.7, 0), vinyl, "upholstery", false)
	_b(n, Vector3(w, 0.35, 0.3), Vector3(0, 0.88, -d / 2.0 + 0.15), vinyl, "upholstery", false)
	_b(n, Vector3(w - 0.08, 0.004, d - 0.1), Vector3(0, 0.753, 0.02), linen, "wood", false)


func lab_analyzer(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), laminate, "cabinet")
	_b(n, Vector3(w, 0.03, d), Vector3(0, 0.915, 0), black_top, "wood", false)
	_b(n, Vector3(w * 0.45, 0.5, d * 0.8), Vector3(-w * 0.2, 1.18, 0), k.flat("analyzer", Color(0.88, 0.89, 0.9), 0.4), "appliance", false)
	_b(n, Vector3(w * 0.25, 0.3, d * 0.6), Vector3(w * 0.28, 1.08, 0), k.flat("centrifuge", Color(0.75, 0.77, 0.8), 0.4), "appliance", false)
	_monitor(n, Vector3(w * 0.05, 0.93, d * 0.25), 180.0)


func lab_fridge(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.9, d), Vector3(0, 0.95, 0), white_board, "appliance")
	_b(n, Vector3(w - 0.08, 1.6, 0.01), Vector3(0, 1.0, d / 2.0 + 0.005), k.mat("glass", func(): return k.flat("glass_flat", Color(0.7, 0.8, 0.9))), "glass", false)


func sterilizer(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.7, d), Vector3(0, 0.85, 0), chrome, "appliance")
	_b(n, Vector3(w * 0.7, 0.7, 0.02), Vector3(0, 1.0, d / 2.0 + 0.01), steel, "appliance", false)


func pew(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.06, d * 0.6), Vector3(0, 0.45, 0.05), wood, "wood")
	_b(n, Vector3(w, 0.5, 0.05), Vector3(0, 0.72, -d / 2.0 + 0.05), wood, "wood")
	for sx in [-1.0, 1.0]:
		_b(n, Vector3(0.06, 0.9, d), Vector3(sx * w / 2.0, 0.45, 0), wood, "wood", false)


func altar(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.95, d), Vector3(0, 0.475, 0), wood, "wood")
	_b(n, Vector3(w + 0.05, 0.02, d + 0.05), Vector3(0, 0.96, 0), linen, "wood", false)


func elevator_doors(n: Node3D, w: float) -> void:
	_b(n, Vector3(w + 0.3, 2.35, 0.05), Vector3(0, 1.175, 0.025), chrome, "steel_door", false)
	_b(n, Vector3(0.008, 2.1, 0.06), Vector3(0, 1.05, 0.03), black, "steel_door", false)
	_b(n, Vector3(0.1, 0.18, 0.03), Vector3(w / 2.0 + 0.35, 1.1, 0.02), black, "steel", false)


func gift_rack(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.5, d), Vector3(0, 0.75, 0), laminate, "cabinet")
	var cols: Array = [Color(0.85, 0.3, 0.4), Color(0.95, 0.8, 0.3), Color(0.4, 0.6, 0.85), Color(0.5, 0.75, 0.45)]
	for i in 3:
		for j in 4:
			_b(n, Vector3(w / 5.0, 0.18, 0.1), Vector3(-w * 0.38 + j * w / 4.0, 0.4 + i * 0.4, d / 2.0 - 0.06), k.flat("gift_%d" % ((i + j) % 4), cols[(i + j) % 4], 0.7), "wood", false)


func balloons(n: Node3D, _w: float, _d: float) -> void:
	var cols: Array = [Color(0.9, 0.2, 0.3), Color(0.95, 0.8, 0.2), Color(0.3, 0.5, 0.9)]
	for i in 3:
		_ball(n, 0.16, 0.38, Vector3(-0.15 + i * 0.15, 1.6 + (i % 2) * 0.2, 0), k.flat("balloon_%d" % i, cols[i], 0.3))
		_b(n, Vector3(0.004, 1.2, 0.004), Vector3(-0.15 + i * 0.15, 0.9, 0), linen, "wood", false)
	_b(n, Vector3(0.12, 0.1, 0.12), Vector3(0, 0.05, 0), black, "wood", false)
