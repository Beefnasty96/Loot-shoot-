class_name SchoolFurniture
extends Furniture
## School fittings, built like Furniture (each piece centred on its node, back
## against the wall at -Z, front toward +Z): lockers, student and teacher
## desks, chalkboards, lab benches, lunch tables, the serving line, bleachers,
## hoops, auditorium seats, library stacks, toilet stalls, sinks, showers.

var locker_paint: Material
var steel: Material
var laminate: Material
var black_top: Material
var plastic: Array = []
var green_board: Material
var white_board: Material
var cork: Material
var aud_fabric: Material


func _init(kit: LevelKit, r: RandomNumberGenerator) -> void:
	super(kit, r)
	var lc: Array = [Color(0.2, 0.36, 0.62), Color(0.22, 0.48, 0.32), Color(0.2, 0.5, 0.52), Color(0.62, 0.16, 0.14), Color(0.55, 0.57, 0.6), Color(0.85, 0.6, 0.18)]
	var c: Color = lc[rng.randi() % lc.size()]
	locker_paint = k.flat("locker_%s" % c.to_html(), c, 0.45, 0.35)
	steel = k.flat("school_steel", Color(0.6, 0.62, 0.64), 0.35, 0.6)
	laminate = k.flat("laminate_desk", Color(0.82, 0.74, 0.58), 0.5)
	if k.textures:
		laminate = k.textures.pick_named("furniture/wood", ["laminate", "formica"], [laminate], rng)
		aud_fabric = k.textures.pick_named("furniture/fabric", ["velour"], [k.flat("aud_seat", Color(0.45, 0.08, 0.1), 0.9)], rng)
	black_top = k.flat("epoxy_black", Color(0.08, 0.08, 0.09), 0.25)
	for pc: Color in [Color(0.15, 0.3, 0.55), Color(0.55, 0.15, 0.12), Color(0.2, 0.42, 0.25), Color(0.75, 0.55, 0.15), Color(0.25, 0.25, 0.27)]:
		plastic.append(k.flat("chair_%s" % pc.to_html(), pc, 0.5))
	green_board = k.flat("chalkboard", Color(0.12, 0.25, 0.18), 0.85)
	white_board = k.flat("whiteboard", Color(0.95, 0.96, 0.96), 0.15)
	cork = k.flat("cork", Color(0.7, 0.55, 0.35), 1.0)


func _plastic() -> Material:
	return plastic[rng.randi() % plastic.size()]


## A potted plant that keeps inside its spot (the plain one's leaves reached through the
## wall into the next room's doorway).
func plant(n: Node3D, w: float, _d: float) -> void:
	k.box(Vector3(0.35, 0.4, 0.35), Vector3(0, 0.2, 0), k.flat("terracotta", Color(0.65, 0.35, 0.22), 0.9), "porcelain", 0.0, true, n)
	_ball(n, minf(0.35, w / 2.0 + 0.04), 0.9, Vector3(0, 0.8, 0), k.flat("leaves_in", Color(0.18, 0.4, 0.18), 1.0))


# ------------------------------------------------------------------ halls

## A run of 12 in lockers, 6 ft tall on a 4 in base (one collider for the run).
func lockers(n: Node3D, w: float, d: float) -> void:
	var h := 1.83
	var count := maxi(1, int(w / 0.305))
	var lw := w / count
	_solid(n, Vector3(w, h + 0.1, d), Vector3(0, (h + 0.1) / 2.0, 0), "locker")
	_b(n, Vector3(w, 0.1, d - 0.03), Vector3(0, 0.05, -0.015), black, "locker", false)
	var dark := k.flat("locker_slot", Color(0.05, 0.05, 0.06))
	for i in count:
		var x := -w / 2.0 + lw * (i + 0.5)
		_b(n, Vector3(lw - 0.012, h, d), Vector3(x, 0.1 + h / 2.0, 0), locker_paint, "locker", false)
		for v in 3:
			_b(n, Vector3(lw * 0.55, 0.012, 0.004), Vector3(x, 0.1 + h - 0.12 - v * 0.03, d / 2.0 + 0.002), dark, "locker", false)
		_b(n, Vector3(0.025, 0.12, 0.02), Vector3(x + lw * 0.32, 0.1 + h * 0.55, d / 2.0 + 0.01), steel, "locker", false)


func drinking_fountain(n: Node3D, _w: float, _d: float) -> void:
	_b(n, Vector3(0.45, 0.25, 0.45), Vector3(0, 0.85, 0), steel, "sheet_metal")
	_b(n, Vector3(0.3, 0.6, 0.12), Vector3(0, 0.45, -0.17), steel, "sheet_metal", false)


func trophy_case(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), wood, "cabinet")
	_b(n, Vector3(w, 1.0, 0.05), Vector3(0, 1.4, -d / 2.0 + 0.025), wood, "cabinet")
	var gold := k.flat("trophy", Color(0.85, 0.68, 0.25), 0.3, 0.9)
	for i in int(w / 0.3):
		var x := -w / 2.0 + 0.2 + i * 0.3
		_b(n, Vector3(0.08, rng.randf_range(0.2, 0.45), 0.08), Vector3(x, 1.05, 0), gold, "sheet_metal", false)
	var glass: Material = k.mat("glass", func(): return k.flat("glass_flat", Color(0.7, 0.8, 0.9)))
	_b(n, Vector3(w, 1.0, 0.01), Vector3(0, 1.4, d / 2.0), glass, "glass", false)
	_solid(n, Vector3(w, 1.0, d), Vector3(0, 1.4, 0), "glass")


## Wall-hung: green chalkboard or a whiteboard with its tray, plus a cork strip.
func chalkboard(n: Node3D, w: float, white := false) -> void:
	var board: Material = white_board if white else green_board
	var trim := k.flat("board_trim", Color(0.7, 0.72, 0.74), 0.4, 0.5)
	_b(n, Vector3(w + 0.06, 1.26, 0.025), Vector3(0, 0.82 + 0.63, 0.0125), trim, "wood", false)
	_b(n, Vector3(w, 1.2, 0.03), Vector3(0, 0.82 + 0.63, 0.02), board, "wood", false)
	_b(n, Vector3(w, 0.04, 0.08), Vector3(0, 0.84, 0.05), trim, "wood", false)
	_b(n, Vector3(w, 0.3, 0.02), Vector3(0, 2.25, 0.01), cork, "wood", false)


func clock(n: Node3D, _w: float) -> void:
	var face := k.flat("clock_face", Color(0.95, 0.95, 0.92), 0.3)
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.17
	cm.bottom_radius = 0.17
	cm.height = 0.05
	cm.radial_segments = 16
	m.mesh = cm
	m.material_override = face
	m.rotation_degrees.x = 90.0
	m.position = Vector3(0, 2.45, 0.03)
	n.add_child(m)
	_b(n, Vector3(0.012, 0.13, 0.01), Vector3(0, 2.49, 0.06), black, "wood", false)
	_b(n, Vector3(0.09, 0.012, 0.01), Vector3(0.04, 2.45, 0.06), black, "wood", false)


# ------------------------------------------------------------------ classrooms

## Desk-and-chair combo, student facing -Z (the board): desk at -Z, seat at +Z.
func student_desk(n: Node3D, w: float, d: float) -> void:
	var seat: Material = _plastic()
	var top_z := -d / 2.0 + 0.25
	_b(n, Vector3(w - 0.05, 0.03, 0.45), Vector3(0, 0.72, top_z), laminate, "wood")
	_b(n, Vector3(w - 0.1, 0.12, 0.4), Vector3(0, 0.62, top_z), steel, "sheet_metal", false)      # book box
	for lx in [-w / 2.0 + 0.06, w / 2.0 - 0.06]:
		_b(n, Vector3(0.03, 0.7, 0.03), Vector3(lx, 0.35, top_z), steel, "sheet_metal", false)
	var sz := d / 2.0 - 0.22
	_b(n, Vector3(0.42, 0.04, 0.4), Vector3(0, 0.44, sz), seat, "wood")
	_b(n, Vector3(0.42, 0.35, 0.03), Vector3(0, 0.66, sz + 0.2), seat, "wood", false)
	for lx in [-0.18, 0.18]:
		_b(n, Vector3(0.025, 0.44, 0.025), Vector3(lx, 0.22, sz), steel, "sheet_metal", false)


## Steel teacher's desk, chair at +Z.
func teacher_desk(n: Node3D, w: float, d: float) -> void:
	var dd := d - 0.45
	var z0 := -d / 2.0 + dd / 2.0
	var grey := k.flat("desk_grey", Color(0.55, 0.56, 0.55), 0.5, 0.4)
	_b(n, Vector3(w, 0.04, dd), Vector3(0, 0.75, z0), laminate, "sheet_metal")
	_b(n, Vector3(0.4, 0.72, dd - 0.04), Vector3(w / 2.0 - 0.22, 0.36, z0), grey, "sheet_metal")
	_b(n, Vector3(0.4, 0.72, dd - 0.04), Vector3(-w / 2.0 + 0.22, 0.36, z0), grey, "sheet_metal")
	_b(n, Vector3(w - 0.9, 0.5, 0.02), Vector3(0, 0.45, z0 - dd / 2.0 + 0.03), grey, "sheet_metal", false)
	_b(n, Vector3(0.3, 0.05, 0.22), Vector3(-w * 0.25, 0.8, z0), k.flat("papers", Color(0.95, 0.94, 0.9)), "wood", false)
	_cyl(n, 0.05, 0.1, Vector3(w * 0.3, 0.82, z0), k.flat("apple_red", Color(0.7, 0.05, 0.05), 0.4))
	chair(n, black, Vector3(0, 0, d / 2.0 - 0.25), 180.0)


## Black-top lab bench with a sink and two stools at +Z.
func lab_bench(n: Node3D, w: float, d: float) -> void:
	var bd := d - 0.45
	var z0 := -d / 2.0 + bd / 2.0
	_b(n, Vector3(w, 0.86, bd), Vector3(0, 0.43, z0), k.flat("lab_cab", Color(0.55, 0.42, 0.28), 0.6), "cabinet")
	_b(n, Vector3(w + 0.04, 0.035, bd + 0.04), Vector3(0, 0.88, z0), black_top, "porcelain", false)
	_b(n, Vector3(0.3, 0.02, 0.25), Vector3(w * 0.3, 0.9, z0), k.flat("lab_sink", Color(0.2, 0.2, 0.22), 0.3), "porcelain", false)
	_cyl(n, 0.015, 0.3, Vector3(w * 0.3, 1.05, z0 - 0.15), steel)
	_cyl(n, 0.008, 0.2, Vector3(-w * 0.25, 1.0, z0 - 0.1), k.flat("gas_tap", Color(0.8, 0.7, 0.2), 0.3, 0.8))
	for sx in [-w * 0.25, w * 0.25]:
		_cyl(n, 0.17, 0.04, Vector3(sx, 0.62, d / 2.0 - 0.2), black)
		_cyl(n, 0.02, 0.6, Vector3(sx, 0.3, d / 2.0 - 0.2), steel)
		_solid(n, Vector3(0.34, 0.64, 0.34), Vector3(sx, 0.32, d / 2.0 - 0.2), "sheet_metal")


## Big work table (art room, library, lounge) with chairs round it.
func work_table(n: Node3D, w: float, d: float) -> void:
	var tw := w - 0.9
	var td := d - 0.9
	_b(n, Vector3(tw, 0.04, td), Vector3(0, 0.74, 0), laminate, "wood")
	for lx in [-tw / 2.0 + 0.06, tw / 2.0 - 0.06]:
		for lz in [-td / 2.0 + 0.06, td / 2.0 - 0.06]:
			_b(n, Vector3(0.04, 0.72, 0.04), Vector3(lx, 0.36, lz), steel, "sheet_metal", false)
	var per := maxi(1, int(tw / 0.7))
	var seat: Material = _plastic()
	for i in per:
		var x := -tw / 2.0 + tw * (i + 0.5) / per
		chair(n, seat, Vector3(x, 0, -td / 2.0 - 0.22), 0.0)
		chair(n, seat, Vector3(x, 0, td / 2.0 + 0.22), 180.0)


## Computer desk along the wall: a beige PC and CRT, chair at +Z.
func computer_desk(n: Node3D, w: float, d: float) -> void:
	var dd := d - 0.4
	var z0 := -d / 2.0 + dd / 2.0
	_b(n, Vector3(w, 0.04, dd), Vector3(0, 0.74, z0), laminate, "wood")
	_b(n, Vector3(0.04, 0.72, dd), Vector3(-w / 2.0 + 0.03, 0.36, z0), steel, "sheet_metal", false)
	_b(n, Vector3(0.04, 0.72, dd), Vector3(w / 2.0 - 0.03, 0.36, z0), steel, "sheet_metal", false)
	var beige := k.flat("beige_plastic", Color(0.86, 0.83, 0.74), 0.5)
	_b(n, Vector3(0.4, 0.36, 0.4), Vector3(0, 0.94, z0 - 0.05), beige, "crt")
	_b(n, Vector3(0.44, 0.02, 0.15), Vector3(0, 0.77, z0 + dd / 2.0 - 0.1), beige, "appliance", false)
	chair(n, _plastic(), Vector3(0, 0, d / 2.0 - 0.22), 180.0)


## A music stand chair: a chair with a stand in front (facing -Z).
func band_chair(n: Node3D, _w: float, _d: float) -> void:
	chair(n, _plastic(), Vector3(0, 0, 0.15), 0.0)
	_cyl(n, 0.012, 1.1, Vector3(0, 0.55, -0.3), black)
	_b(n, Vector3(0.45, 0.3, 0.02), Vector3(0, 1.15, -0.3), black, "sheet_metal", false)


# ------------------------------------------------------------------ cafeteria, kitchen

## Folding lunch table with its benches attached (footprint w x d, the table along w).
func lunch_table(n: Node3D, w: float, d: float) -> void:
	var td := 0.76
	_b(n, Vector3(w, 0.04, td), Vector3(0, 0.74, 0), laminate, "wood")
	var blue: Material = _plastic()
	for side in [-1.0, 1.0]:
		_b(n, Vector3(w, 0.04, 0.3), Vector3(0, 0.45, side * (d / 2.0 - 0.15)), blue, "wood")
	for lx in [-w / 2.0 + 0.3, w / 2.0 - 0.3]:
		_b(n, Vector3(0.05, 0.7, d - 0.1), Vector3(lx, 0.35, 0), steel, "sheet_metal", false)


## Stainless serving counter with a sneeze guard and trays.
func serving_line(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), steel, "appliance")
	var glass: Material = k.mat("glass", func(): return k.flat("glass_flat", Color(0.7, 0.8, 0.9)))
	_b(n, Vector3(w, 0.02, 0.4), Vector3(0, 1.3, 0.05), glass, "glass", false)
	for i in int(w / 0.5):
		_b(n, Vector3(0.3, 0.06, 0.25), Vector3(-w / 2.0 + 0.3 + i * 0.5, 0.93, 0), k.flat("food_pan", Color(0.75, 0.75, 0.73), 0.3, 0.7), "sheet_metal", false)
	_b(n, Vector3(w, 0.03, 0.3), Vector3(0, 0.85, d / 2.0 + 0.15), steel, "sheet_metal", false)     # tray slide


func steel_counter(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), steel, "appliance")
	_b(n, Vector3(w, 0.03, d), Vector3(0, 0.915, 0), k.flat("stainless_top", Color(0.78, 0.8, 0.81), 0.25, 0.8), "sheet_metal", false)


func commercial_range(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), steel, "appliance")
	for i in 3:
		for j in 2:
			_cyl(n, 0.1, 0.02, Vector3(-w / 2.0 + w * (i + 0.5) / 3.0, 0.91, -d / 4.0 + j * d / 2.0), black)
	_b(n, Vector3(w, 0.5, 0.6), Vector3(0, 2.0, -d / 2.0 + 0.3), steel, "sheet_metal", false)      # hood


func walk_in(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 2.3, d), Vector3(0, 1.15, 0), steel, "appliance")
	_b(n, Vector3(0.9, 2.0, 0.03), Vector3(0, 1.0, d / 2.0 + 0.015), k.flat("cooler_door", Color(0.7, 0.72, 0.74), 0.4, 0.5), "appliance", false)


# ------------------------------------------------------------------ gym, auditorium

## Telescoping bleachers against the wall: rows stepping up toward -Z.
func bleachers(n: Node3D, w: float, d: float) -> void:
	var rows := maxi(2, int(d / 0.6))
	var rd := d / rows
	var plank := k.flat("bleacher_plank", Color(0.72, 0.56, 0.36), 0.6)
	for i in rows:
		var h := 0.4 * (i + 1)
		var z := d / 2.0 - rd * (i + 0.5)
		_b(n, Vector3(w, 0.05, rd * 0.5), Vector3(0, h, z + rd * 0.2), plank, "wood")
		_b(n, Vector3(w, h - 0.05, rd), Vector3(0, (h - 0.05) / 2.0, z), steel, "sheet_metal")


## Wall-mounted hoop: backboard and rim at 10 ft (hung).
func hoop(n: Node3D, _w: float) -> void:
	_b(n, Vector3(0.08, 0.08, 1.2), Vector3(0, 3.5, 0.6), steel, "steel", false)
	var glass: Material = k.mat("glass", func(): return k.flat("glass_flat", Color(0.7, 0.8, 0.9)))
	_b(n, Vector3(1.83, 1.07, 0.03), Vector3(0, 3.5, 1.2), glass, "glass")
	_b(n, Vector3(0.6, 0.45, 0.035), Vector3(0, 3.3, 1.2), k.flat("hoop_box", Color(0.95, 0.95, 0.95), 0.3), "glass", false)
	var rim := k.flat("rim", Color(0.85, 0.3, 0.05), 0.4, 0.6)
	for i in 8:
		var a := TAU * i / 8.0
		_b(n, Vector3(0.12, 0.02, 0.02), Vector3(sin(a) * 0.23, 3.05, 1.45 + cos(a) * 0.23), rim, "steel", false, rad_to_deg(a) + 90.0)


## A portable hoop on its weighted base, the board out over the court at +Z, rim at 10 ft.
func portable_hoop(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(1.0, 0.35, 1.2), Vector3(0, 0.175, -d / 2.0 + 0.6), k.flat("hoop_base", Color(0.12, 0.12, 0.13), 0.6), "sheet_metal")
	_b(n, Vector3(0.14, 3.2, 0.14), Vector3(0, 1.95, -d / 2.0 + 0.5), steel, "steel")
	_b(n, Vector3(0.1, 0.1, d - 0.4), Vector3(0, 3.5, 0.0), steel, "steel", false)
	var glass: Material = k.mat("glass", func(): return k.flat("glass_flat", Color(0.7, 0.8, 0.9)))
	_b(n, Vector3(1.83, 1.07, 0.03), Vector3(0, 3.5, d / 2.0 - 0.2), glass, "glass", false)
	var rim := k.flat("rim", Color(0.85, 0.3, 0.05), 0.4, 0.6)
	for i in 8:
		var a := TAU * i / 8.0
		_b(n, Vector3(0.12, 0.02, 0.02), Vector3(sin(a) * 0.23, 3.05, d / 2.0 + 0.05 + cos(a) * 0.23), rim, "steel", false, rad_to_deg(a) + 90.0)


func hurdle(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.08, 0.02), Vector3(0, 0.84, 0), k.flat("hurdle_bar", Color(0.95, 0.95, 0.92), 0.5), "wood")
	for sx in [-1.0, 1.0]:
		_b(n, Vector3(0.03, 0.84, 0.03), Vector3(sx * (w / 2.0 - 0.03), 0.42, 0), steel, "steel", false)
		_b(n, Vector3(0.03, 0.03, d), Vector3(sx * (w / 2.0 - 0.03), 0.02, 0), steel, "steel", false)


## A batting cage: a net tunnel on a frame (you can see and shoot through the net).
func batting_cage(n: Node3D, w: float, d: float) -> void:
	var h := 3.0
	var net := k.mat("cage_net", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.1, 0.1, 0.1, 0.35)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)
	for sx in [-1.0, 1.0]:
		_b(n, Vector3(0.01, h, d), Vector3(sx * w / 2.0, h / 2.0, 0), net, "upholstery", false)
	_b(n, Vector3(w, 0.01, d), Vector3(0, h, 0), net, "upholstery", false)
	_b(n, Vector3(w, h, 0.01), Vector3(0, h / 2.0, -d / 2.0), net, "upholstery", false)
	for z in [-d / 2.0, -d / 6.0, d / 6.0, d / 2.0]:
		for sx in [-1.0, 1.0]:
			_b(n, Vector3(0.05, h, 0.05), Vector3(sx * w / 2.0, h / 2.0, z), steel, "steel")
		_b(n, Vector3(w, 0.05, 0.05), Vector3(0, h, z), steel, "steel", false)
	_b(n, Vector3(0.6, 0.9, 0.6), Vector3(0, 0.45, -d / 2.0 + 1.0), k.flat("pitching_machine", Color(0.2, 0.3, 0.55), 0.5), "appliance")


## A row of folding auditorium seats facing -Z.
func seat_row(n: Node3D, w: float, d: float) -> void:
	var count := maxi(1, int(w / 0.55))
	var sw := w / count
	var red: Material = aud_fabric if aud_fabric else k.flat("aud_seat", Color(0.45, 0.08, 0.1), 0.9)
	_solid(n, Vector3(w, 0.9, d * 0.6), Vector3(0, 0.45, d * 0.15), "upholstery")
	for i in count:
		var x := -w / 2.0 + sw * (i + 0.5)
		_b(n, Vector3(sw - 0.06, 0.08, 0.42), Vector3(x, 0.45, 0.0), red, "upholstery", false)
		_b(n, Vector3(sw - 0.06, 0.55, 0.06), Vector3(x, 0.72, 0.25), red, "upholstery", false)
	for i in count + 1:
		_b(n, Vector3(0.05, 0.65, 0.5), Vector3(-w / 2.0 + sw * i, 0.33, 0.05), black, "sheet_metal", false)


# ------------------------------------------------------------------ library

## Free-standing double-sided book stack.
func stack(n: Node3D, w: float, d: float) -> void:
	var h := 1.5
	_b(n, Vector3(w, h, d), Vector3(0, h / 2.0, 0), steel, "cabinet")
	var cols := [Color(0.5, 0.1, 0.1), Color(0.1, 0.2, 0.45), Color(0.15, 0.35, 0.15), Color(0.7, 0.6, 0.3), Color(0.2, 0.2, 0.2), Color(0.6, 0.3, 0.1)]
	for side in [-1.0, 1.0]:
		var y := 0.12
		while y + 0.25 < h:
			var c: Color = cols[rng.randi() % cols.size()]
			_b(n, Vector3(w - 0.08, 0.24, 0.02), Vector3(0, y + 0.12, side * (d / 2.0 + 0.006)), k.flat("books_%s" % c.to_html(), c, 0.7), "wood", false)
			y += 0.34


func circulation_desk(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.05, 0.1), Vector3(0, 0.525, d / 2.0 - 0.05), wood, "cabinet")
	_b(n, Vector3(w, 0.04, d), Vector3(0, 1.07, 0), laminate, "wood", false)
	_b(n, Vector3(w, 0.72, d - 0.15), Vector3(0, 0.36, -0.075), wood, "cabinet")


# ------------------------------------------------------------------ restrooms, locker rooms

## Toilet stall: partitions either side, a door panel at +Z, toilet at the back.
func stall(n: Node3D, w: float, d: float) -> void:
	var panel := k.flat("partition", Color(0.55, 0.6, 0.62), 0.4, 0.3)
	for sx in [-w / 2.0 + 0.015, w / 2.0 - 0.015]:
		_b(n, Vector3(0.03, 1.5, d), Vector3(sx, 0.3 + 0.75, 0), panel, "sheet_metal")
	_b(n, Vector3(w * 0.7, 1.5, 0.03), Vector3(-w * 0.15, 1.05, d / 2.0 - 0.015), panel, "sheet_metal")
	_b(n, Vector3(0.4, 0.4, 0.5), Vector3(0, 0.2, -d / 2.0 + 0.4), porcelain, "porcelain")
	_b(n, Vector3(0.45, 0.4, 0.2), Vector3(0, 0.55, -d / 2.0 + 0.12), porcelain, "porcelain")


func urinal(n: Node3D, _w: float, _d: float) -> void:
	_b(n, Vector3(0.4, 0.65, 0.3), Vector3(0, 0.85, 0), porcelain, "porcelain")


## Counter of sinks with a mirror over it.
func sink_counter(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.06, d), Vector3(0, 0.84, 0), k.flat("solid_surface", Color(0.88, 0.86, 0.82), 0.3), "porcelain")
	_b(n, Vector3(w, 0.25, 0.04), Vector3(0, 0.7, d / 2.0 - 0.02), k.flat("solid_surface", Color(0.88, 0.86, 0.82), 0.3), "porcelain", false)
	_solid(n, Vector3(w, 0.84, d), Vector3(0, 0.42, 0), "porcelain")
	var count := maxi(1, int(w / 0.75))
	for i in count:
		var x := -w / 2.0 + w * (i + 0.5) / count
		_b(n, Vector3(0.42, 0.01, 0.32), Vector3(x, 0.875, 0.02), porcelain, "porcelain", false)
		_cyl(n, 0.015, 0.15, Vector3(x, 0.94, -d / 2.0 + 0.08), steel)
	_b(n, Vector3(w - 0.1, 0.8, 0.02), Vector3(0, 1.5, -d / 2.0 + 0.01), mirror, "glass", false)


## Gang shower: tiled wet wall with shower heads.
func shower_wall(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.02, d), Vector3(0, 0.01, 0), k.flat("shower_floor", Color(0.7, 0.72, 0.72), 0.4), "porcelain", false)
	var count := maxi(1, int(w / 0.9))
	for i in count:
		var x := -w / 2.0 + w * (i + 0.5) / count
		_cyl(n, 0.02, 0.25, Vector3(x, 2.0, -d / 2.0 + 0.12), steel)
		_b(n, Vector3(0.12, 0.12, 0.05), Vector3(x, 1.2, -d / 2.0 + 0.03), steel, "sheet_metal", false)


func locker_bench(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.05, d), Vector3(0, 0.45, 0), wood, "wood")
	for lx in [-w / 2.0 + 0.15, w / 2.0 - 0.15]:
		_b(n, Vector3(0.05, 0.43, 0.05), Vector3(lx, 0.215, 0), steel, "sheet_metal", false)


# ------------------------------------------------------------------ offices, misc

func reception_counter(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.1, 0.15), Vector3(0, 0.55, d / 2.0 - 0.075), wood, "cabinet")
	_b(n, Vector3(w + 0.05, 0.04, 0.35), Vector3(0, 1.12, d / 2.0 - 0.1), laminate, "wood", false)
	_b(n, Vector3(w, 0.04, d - 0.15), Vector3(0, 0.74, -0.075), laminate, "wood")
	_b(n, Vector3(0.05, 0.72, d - 0.15), Vector3(-w / 2.0 + 0.03, 0.36, -0.075), wood, "wood", false)


func cot(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.1, d), Vector3(0, 0.6, 0), k.flat("vinyl_cot", Color(0.2, 0.35, 0.4), 0.6), "mattress")
	_b(n, Vector3(w - 0.1, 0.55, d - 0.1), Vector3(0, 0.275, 0), steel, "sheet_metal")
	_b(n, Vector3(w - 0.05, 0.005, d - 0.3), Vector3(0, 0.655, 0.1), k.flat("paper_roll", Color(0.95, 0.95, 0.93)), "wood", false)


func mop_bucket(n: Node3D, _w: float, _d: float) -> void:
	_b(n, Vector3(0.4, 0.35, 0.35), Vector3(0, 0.2, 0), k.flat("mop_yellow", Color(0.9, 0.75, 0.1), 0.4), "sheet_metal")
	_cyl(n, 0.015, 1.3, Vector3(0.1, 0.65, 0.05), wood)


func lifeguard_chair(n: Node3D, _w: float, _d: float) -> void:
	var white := k.flat("lifeguard_white", Color(0.95, 0.95, 0.93), 0.4)
	for sx in [-0.3, 0.3]:
		_b(n, Vector3(0.06, 1.6, 0.06), Vector3(sx, 0.8, 0), white, "wood", false)
	_b(n, Vector3(0.7, 0.06, 0.5), Vector3(0, 1.6, 0), white, "wood")
	_b(n, Vector3(0.7, 0.5, 0.05), Vector3(0, 1.9, -0.25), white, "wood", false)
	_solid(n, Vector3(0.7, 1.6, 0.5), Vector3(0, 0.8, 0), "wood")


func starting_block(n: Node3D, _w: float, _d: float) -> void:
	_b(n, Vector3(0.5, 0.75, 0.5), Vector3(0, 0.375, 0), k.flat("block_white", Color(0.9, 0.9, 0.88), 0.4), "sheet_metal")


func piano_upright(n: Node3D, w: float, d: float) -> void:
	piano(n, w, d)


# ================================================================== more fittings
# Wall-hung pieces take (n, w, ...) and sit on the wall at floor level; floor
# pieces take (n, w, d) like everything else.

var flag_mat: Material          ## Set by the school (its flag material).


func _poster_mat() -> Material:
	var cols := [Color(0.85, 0.25, 0.2), Color(0.2, 0.45, 0.75), Color(0.95, 0.8, 0.2), Color(0.3, 0.65, 0.35), Color(0.6, 0.3, 0.6), Color(0.95, 0.55, 0.2)]
	var c: Color = cols[rng.randi() % cols.size()]
	return k.flat("poster_%s" % c.to_html(), c, 0.8)


## Classroom flag on a short pole angled out from the wall, up by the ceiling.
func wall_flag(n: Node3D, _w: float) -> void:
	var pole := k.flat("flag_pole_gold", Color(0.8, 0.65, 0.3), 0.3, 0.8)
	var holder := Node3D.new()
	holder.position = Vector3(0, 2.3, 0.02)
	holder.rotation_degrees.x = 35.0
	n.add_child(holder)
	_b(holder, Vector3(0.02, 0.02, 0.9), Vector3(0, 0, 0.45), pole, "wood", false)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.006, 0.42, 0.65)
	m.mesh = bm
	m.material_override = flag_mat if flag_mat else _poster_mat()
	m.position = Vector3(0, -0.22, 0.55)
	m.rotation_degrees.x = -35.0
	holder.add_child(m)


## Cork bulletin board with pinned papers.
func bulletin_board(n: Node3D, w: float) -> void:
	var trim := k.flat("board_trim", Color(0.7, 0.72, 0.74), 0.4, 0.5)
	_b(n, Vector3(w + 0.05, 0.95, 0.02), Vector3(0, 1.55, 0.01), trim, "wood", false)
	_b(n, Vector3(w, 0.9, 0.025), Vector3(0, 1.55, 0.015), cork, "wood", false)
	var paper := k.flat("papers", Color(0.95, 0.94, 0.9))
	for i in clampi(int(w / 0.3), 2, 10):
		var px := rng.randf_range(-w / 2.0 + 0.15, w / 2.0 - 0.15)
		var py := rng.randf_range(1.25, 1.85)
		_b(n, Vector3(0.21, 0.28, 0.003), Vector3(px, py, 0.03), paper if rng.randf() < 0.6 else _poster_mat(), "wood", false)


## A poster: a coloured sheet with a picture block and lines of "text".
func school_poster(n: Node3D, w: float) -> void:
	var h := w * 1.3
	var y := rng.randf_range(1.3, 1.6)
	_b(n, Vector3(w, h, 0.004), Vector3(0, y, 0.004), _poster_mat(), "wood", false)
	_b(n, Vector3(w * 0.8, h * 0.4, 0.002), Vector3(0, y + h * 0.15, 0.008), _poster_mat(), "wood", false)
	var line := k.flat("poster_text", Color(0.1, 0.1, 0.1))
	for i in 3:
		_b(n, Vector3(w * 0.7, 0.02, 0.002), Vector3(0, y - h * 0.15 - i * 0.06, 0.008), line, "wood", false)


func periodic_table(n: Node3D, w: float) -> void:
	_b(n, Vector3(w, w * 0.55, 0.004), Vector3(0, 1.7, 0.004), k.flat("papers", Color(0.95, 0.94, 0.9)), "wood", false)
	var cols := [Color(0.9, 0.5, 0.5), Color(0.5, 0.7, 0.9), Color(0.6, 0.85, 0.6), Color(0.95, 0.85, 0.5)]
	for gx in 18:
		for gy in 7:
			if gy == 0 and gx > 0 and gx < 17:
				continue
			if gy < 3 and gx > 1 and gx < 12:
				continue
			var c: Color = cols[(gx / 5) % cols.size()]
			_b(n, Vector3(w / 19.0, w * 0.06, 0.002), Vector3(-w / 2.0 + w * (gx + 1) / 19.0, 1.7 + w * 0.22 - gy * w * 0.072, 0.008), k.flat("pt_%s" % c.to_html(), c), "wood", false)


## Pull-down projector screen rolled down over the board wall.
func projector_screen(n: Node3D, w: float) -> void:
	_cyl_h(n, 0.05, w + 0.1, Vector3(0, 2.75, 0.08), k.flat("screen_case", Color(0.2, 0.2, 0.22), 0.5))
	_b(n, Vector3(w, 1.5, 0.005), Vector3(0, 1.98, 0.08), k.flat("screen", Color(0.96, 0.96, 0.95), 0.6), "wood", false)


## CRT on a wall bracket up in the corner (every 90s classroom had one).
func wall_tv(n: Node3D, _w: float) -> void:
	_b(n, Vector3(0.5, 0.04, 0.5), Vector3(0, 2.05, 0.3), steel, "sheet_metal", false)
	_b(n, Vector3(0.06, 0.4, 0.3), Vector3(0, 1.9, 0.15), steel, "sheet_metal", false)
	_b(n, Vector3(0.6, 0.48, 0.48), Vector3(0, 2.32, 0.3), black, "crt", false)
	_b(n, Vector3(0.48, 0.36, 0.01), Vector3(0, 2.33, 0.545), k.flat("crt_glass", Color(0.12, 0.14, 0.15), 0.1), "glass", false)


func exit_sign(n: Node3D, _w: float) -> void:
	var red := k.mat("exit_red", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.9, 0.1, 0.08)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.15, 0.1)
		m.emission_energy_multiplier = 1.4
		return m)
	_b(n, Vector3(0.36, 0.2, 0.06), Vector3(0, 2.4, 0.04), k.flat("exit_case", Color(0.92, 0.92, 0.9), 0.4), "sheet_metal", false)
	_b(n, Vector3(0.28, 0.08, 0.005), Vector3(0, 2.4, 0.073), red, "sheet_metal", false)


func fire_extinguisher(n: Node3D, _w: float) -> void:
	_b(n, Vector3(0.3, 0.6, 0.15), Vector3(0, 1.2, 0.075), k.flat("fe_cabinet", Color(0.85, 0.85, 0.83), 0.4), "sheet_metal", false)
	_cyl(n, 0.07, 0.45, Vector3(0, 1.2, 0.08), k.flat("fe_red", Color(0.75, 0.05, 0.05), 0.4))
	_b(n, Vector3(0.22, 0.45, 0.005), Vector3(0, 1.2, 0.152), k.mat("glass", func(): return k.flat("glass_flat", Color(0.7, 0.8, 0.9))), "glass", false)


func coat_hooks(n: Node3D, w: float) -> void:
	_b(n, Vector3(w, 0.1, 0.02), Vector3(0, 1.5, 0.01), wood, "wood", false)
	var cols := [Color(0.2, 0.25, 0.5), Color(0.6, 0.15, 0.12), Color(0.15, 0.4, 0.2), Color(0.85, 0.75, 0.2)]
	for i in int(w / 0.3):
		var x := -w / 2.0 + 0.15 + i * 0.3
		_b(n, Vector3(0.02, 0.02, 0.08), Vector3(x, 1.5, 0.05), steel, "sheet_metal", false)
		if rng.randf() < 0.45:
			var c: Color = cols[rng.randi() % cols.size()]
			_b(n, Vector3(0.28, 0.6, 0.1), Vector3(x, 1.2, 0.08), k.flat("coat_%s" % c.to_html(), c, 0.9), "upholstery", false)


func pa_speaker(n: Node3D, _w: float) -> void:
	_b(n, Vector3(0.3, 0.3, 0.06), Vector3(0, 2.55, 0.03), k.flat("speaker_grille", Color(0.75, 0.73, 0.68), 0.7), "wood", false)


func scoreboard(n: Node3D, w: float) -> void:
	var digit := k.mat("score_digit", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.6, 0.1)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.55, 0.1)
		m.emission_energy_multiplier = 1.5
		return m)
	_b(n, Vector3(w, 1.0, 0.15), Vector3(0, 5.2, 0.075), k.flat("scoreboard", Color(0.08, 0.08, 0.1), 0.5), "sheet_metal", false)
	for x in [-w * 0.3, w * 0.3]:
		_b(n, Vector3(0.5, 0.35, 0.01), Vector3(x, 5.25, 0.155), digit, "sheet_metal", false)
	_b(n, Vector3(0.6, 0.25, 0.01), Vector3(0, 5.45, 0.155), digit, "sheet_metal", false)
	_b(n, Vector3(w, 0.15, 0.01), Vector3(0, 4.83, 0.155), k.flat("score_band", Color(0.6, 0.1, 0.12), 0.5), "sheet_metal", false)


## Blue padding along the gym's end wall under the hoop.
func wall_pads(n: Node3D, w: float) -> void:
	_b(n, Vector3(w, 1.83, 0.05), Vector3(0, 0.1 + 0.915, 0.025), k.flat("gym_pad", Color(0.15, 0.25, 0.55), 0.8), "upholstery", false)


func hand_dryer(n: Node3D, _w: float) -> void:
	_b(n, Vector3(0.28, 0.25, 0.18), Vector3(0, 1.15, 0.09), k.flat("dryer_white", Color(0.92, 0.92, 0.9), 0.3), "appliance", false)


func paper_towels(n: Node3D, _w: float) -> void:
	_b(n, Vector3(0.3, 0.38, 0.12), Vector3(0, 1.35, 0.06), steel, "sheet_metal", false)


func pencil_sharpener(n: Node3D, _w: float) -> void:
	_b(n, Vector3(0.1, 0.08, 0.12), Vector3(0, 1.05, 0.06), steel, "sheet_metal", false)


func _cyl_h(n: Node3D, r: float, length: float, pos: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = length
	cm.radial_segments = 10
	mi.mesh = cm
	mi.material_override = m
	mi.rotation_degrees.z = 90.0
	mi.position = pos
	n.add_child(mi)


# ------------------------------------------------------------------ floor pieces

func wastebasket(n: Node3D, _w: float, _d: float) -> void:
	_cyl(n, 0.16, 0.38, Vector3(0, 0.19, 0), k.flat("bin_grey", Color(0.4, 0.42, 0.43), 0.6))


func recycling_bin(n: Node3D, _w: float, _d: float) -> void:
	_b(n, Vector3(0.38, 0.5, 0.3), Vector3(0, 0.25, 0), k.flat("recycle_blue", Color(0.1, 0.3, 0.7), 0.5), "sheet_metal")


## Big grey Brute trash can on a dolly.
func trash_can(n: Node3D, _w: float, _d: float) -> void:
	_cyl(n, 0.3, 0.8, Vector3(0, 0.45, 0), k.flat("brute_grey", Color(0.45, 0.46, 0.45), 0.6))
	_cyl(n, 0.32, 0.08, Vector3(0, 0.05, 0), black)
	_solid(n, Vector3(0.6, 0.85, 0.6), Vector3(0, 0.425, 0), "sheet_metal")


func globe(n: Node3D, _w: float, _d: float) -> void:
	_cyl(n, 0.12, 0.03, Vector3(0, 0.015, 0), wood)
	_cyl(n, 0.015, 0.8, Vector3(0, 0.4, 0), wood)
	_ball(n, 0.2, 0.4, Vector3(0, 1.0, 0), k.flat("globe_blue", Color(0.25, 0.45, 0.75), 0.4))
	_solid(n, Vector3(0.4, 1.2, 0.4), Vector3(0, 0.6, 0), "wood")


## Open cubbies for backpacks.
func cubbies(n: Node3D, w: float, d: float) -> void:
	var h := 1.2
	_b(n, Vector3(w, h, d), Vector3(0, h / 2.0, 0), wood, "cabinet")
	var dark := k.flat("cubby_dark", Color(0.15, 0.12, 0.1))
	var cols := int(w / 0.35)
	for i in cols:
		for j in 3:
			_b(n, Vector3(w / cols - 0.04, h / 3.0 - 0.05, 0.01), Vector3(-w / 2.0 + w * (i + 0.5) / cols, 0.03 + h * (j + 0.5) / 3.0, d / 2.0 + 0.002), dark, "wood", false)
			if rng.randf() < 0.3:
				_b(n, Vector3(0.25, 0.25, 0.15), Vector3(-w / 2.0 + w * (i + 0.5) / cols, 0.03 + h * (j + 0.4) / 3.0, d / 2.0 - 0.05), _poster_mat(), "upholstery", false)


## AV cart: a CRT and a VCR on a tall rolling cart.
func tv_cart(n: Node3D, w: float, d: float) -> void:
	var cart := k.flat("av_cart", Color(0.15, 0.15, 0.17), 0.5)
	for y in [0.15, 0.7, 1.25]:
		_b(n, Vector3(w, 0.03, d), Vector3(0, y, 0), cart, "sheet_metal", y == 1.25)
	for x in [-w / 2.0 + 0.02, w / 2.0 - 0.02]:
		for z in [-d / 2.0 + 0.02, d / 2.0 - 0.02]:
			_b(n, Vector3(0.03, 1.25, 0.03), Vector3(x, 0.63, z), cart, "sheet_metal", false)
	_b(n, Vector3(0.42, 0.08, 0.3), Vector3(0, 0.75, 0), black, "appliance", false)
	_b(n, Vector3(0.6, 0.5, 0.48), Vector3(0, 1.52, -0.02), black, "crt")
	_b(n, Vector3(0.48, 0.38, 0.01), Vector3(0, 1.53, 0.225), k.flat("crt_glass", Color(0.12, 0.14, 0.15), 0.1), "glass", false)


func overhead_projector(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.7, d), Vector3(0, 0.35, 0), steel, "sheet_metal")
	_b(n, Vector3(0.38, 0.12, 0.38), Vector3(0, 0.76, 0), k.flat("ohp_grey", Color(0.55, 0.55, 0.52), 0.5), "appliance", false)
	_cyl(n, 0.012, 0.35, Vector3(0, 1.0, -0.12), steel)
	_b(n, Vector3(0.12, 0.08, 0.12), Vector3(0, 1.2, -0.12), black, "appliance", false)


## Wooden bench between locker rows.
func hall_bench(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.05, d), Vector3(0, 0.44, 0), wood, "wood")
	for x in [-w / 2.0 + 0.2, w / 2.0 - 0.2]:
		_b(n, Vector3(0.06, 0.42, d - 0.06), Vector3(x, 0.21, 0), steel, "sheet_metal", false)


func vending_machine(n: Node3D, w: float, d: float) -> void:
	var cols := [Color(0.75, 0.08, 0.1), Color(0.1, 0.25, 0.6), Color(0.15, 0.15, 0.15)]
	var c: Color = cols[rng.randi() % cols.size()]
	_b(n, Vector3(w, 1.83, d), Vector3(0, 0.915, 0), k.flat("vend_%s" % c.to_html(), c, 0.4, 0.2), "appliance")
	var lit := k.mat("vend_glass", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.8, 0.85, 0.85)
		m.emission_enabled = true
		m.emission = Color(0.7, 0.75, 0.7)
		m.emission_energy_multiplier = 0.6
		return m)
	_b(n, Vector3(w * 0.62, 1.3, 0.01), Vector3(-w * 0.13, 1.1, d / 2.0 + 0.005), lit, "glass", false)
	_b(n, Vector3(w * 0.2, 0.5, 0.01), Vector3(w * 0.33, 1.2, d / 2.0 + 0.005), black, "appliance", false)


func milk_cooler(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.85, d), Vector3(0, 0.425, 0), k.flat("cooler_white", Color(0.92, 0.92, 0.9), 0.35), "appliance")
	_b(n, Vector3(w - 0.1, 0.02, d - 0.1), Vector3(0, 0.86, 0), k.mat("glass", func(): return k.flat("glass_flat", Color(0.7, 0.8, 0.9))), "glass", false)


func folding_table(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.04, d), Vector3(0, 0.74, 0), k.flat("folding_top", Color(0.9, 0.88, 0.84), 0.5), "wood")
	for x in [-w / 2.0 + 0.1, w / 2.0 - 0.1]:
		_b(n, Vector3(0.03, 0.72, d - 0.1), Vector3(x, 0.36, 0), steel, "sheet_metal", false)


func ball_cart(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.05, d), Vector3(0, 0.15, 0), steel, "sheet_metal")
	for x in [-w / 2.0, w / 2.0]:
		_b(n, Vector3(0.02, 0.8, d), Vector3(x, 0.55, 0), steel, "sheet_metal", false)
	var orange := k.flat("basketball", Color(0.85, 0.4, 0.1), 0.7)
	for i in 6:
		_ball(n, 0.12, 0.24, Vector3(-w / 2.0 + 0.15 + (i % 3) * (w - 0.3) / 2.0, 0.3 + (i / 3) * 0.24, (0.1 if i % 2 == 0 else -0.1)), orange)
	_solid(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), "sheet_metal")


## Folded tumbling mats stacked against the wall.
func gym_mats(n: Node3D, w: float, d: float) -> void:
	var blue := k.flat("mat_blue", Color(0.2, 0.3, 0.65), 0.8)
	for i in 4:
		_b(n, Vector3(w, 0.2, d), Vector3(0, 0.1 + i * 0.2, 0), blue if i % 2 == 0 else k.flat("mat_red", Color(0.65, 0.15, 0.15), 0.8), "mattress")


func podium(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.1, d), Vector3(0, 0.55, 0), wood, "cabinet")
	_b(n, Vector3(w + 0.05, 0.04, d + 0.1), Vector3(0, 1.12, 0.03), wood, "wood", false, 0.0)
	_cyl(n, 0.01, 0.35, Vector3(0, 1.3, 0.1), black)


func drum_kit(n: Node3D, _w: float, _d: float) -> void:
	var shell := k.flat("drum_shell", Color(0.55, 0.08, 0.1), 0.3, 0.3)
	_cyl(n, 0.28, 0.4, Vector3(0, 0.28, 0.1), shell)        # bass drum on its side-ish
	_cyl(n, 0.18, 0.15, Vector3(-0.35, 0.65, 0.2), shell)
	_cyl(n, 0.16, 0.2, Vector3(0.3, 0.75, 0.0), shell)
	_cyl(n, 0.22, 0.4, Vector3(0.45, 0.3, 0.3), shell)
	var brass := k.flat("cymbal", Color(0.8, 0.65, 0.25), 0.3, 0.9)
	for p in [Vector3(-0.5, 1.1, -0.1), Vector3(0.55, 1.2, -0.2)]:
		_cyl(n, 0.012, p.y, Vector3(p.x, p.y / 2.0, p.z), steel)
		_cyl(n, 0.22, 0.01, p, brass)
	_solid(n, Vector3(1.3, 1.0, 0.9), Vector3(0, 0.5, 0.05), "sheet_metal")


func easel(n: Node3D, _w: float, _d: float) -> void:
	for x in [-0.25, 0.25]:
		_b(n, Vector3(0.04, 1.6, 0.04), Vector3(x, 0.8, 0.05), wood, "wood", false, 0.0)
	_b(n, Vector3(0.04, 1.5, 0.04), Vector3(0, 0.75, -0.25), wood, "wood", false)
	_b(n, Vector3(0.6, 0.5, 0.02), Vector3(0, 1.25, 0.08), k.flat("canvas", Color(0.95, 0.93, 0.88), 0.8), "wood", false)
	_b(n, Vector3(0.4, 0.25, 0.005), Vector3(0, 1.28, 0.093), _poster_mat(), "wood", false)
	_solid(n, Vector3(0.6, 1.6, 0.4), Vector3(0, 0.8, 0), "wood")


func kiln(n: Node3D, _w: float, _d: float) -> void:
	_cyl(n, 0.38, 0.75, Vector3(0, 0.55, 0), steel)
	_b(n, Vector3(0.5, 0.18, 0.5), Vector3(0, 0.09, 0), black, "sheet_metal", false)
	_solid(n, Vector3(0.76, 0.95, 0.76), Vector3(0, 0.47, 0), "appliance")


func drying_rack(n: Node3D, w: float, d: float) -> void:
	var h := 1.2
	_b(n, Vector3(w, h, d), Vector3(0, h / 2.0, 0), k.flat("rack_wire", Color(0.3, 0.3, 0.32), 0.5, 0.6), "sheet_metal")
	for i in 6:
		_b(n, Vector3(w - 0.05, 0.004, d - 0.05), Vector3(0, 0.2 + i * 0.17, 0.004), _poster_mat(), "wood", false)


## Fume hood: a cabinet with a glass sash and a lit chamber.
func fume_hood(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), k.flat("lab_cab", Color(0.55, 0.42, 0.28), 0.6), "cabinet")
	_b(n, Vector3(w, 0.03, d), Vector3(0, 0.915, 0), black_top, "porcelain", false)
	var white := k.flat("hood_white", Color(0.88, 0.88, 0.86), 0.4)
	for x in [-w / 2.0 + 0.04, w / 2.0 - 0.04]:
		_b(n, Vector3(0.08, 1.2, d), Vector3(x, 1.53, 0), white, "sheet_metal")
	_b(n, Vector3(w, 0.3, d), Vector3(0, 2.28, 0), white, "sheet_metal")
	_b(n, Vector3(w, 1.2, 0.05), Vector3(0, 1.53, -d / 2.0 + 0.025), white, "sheet_metal", false)
	_b(n, Vector3(w - 0.16, 0.6, 0.01), Vector3(0, 1.7, d / 2.0 - 0.02), k.mat("glass", func(): return k.flat("glass_flat", Color(0.7, 0.8, 0.9))), "glass", false)


## Anatomy skeleton on its stand.
func skeleton(n: Node3D, _w: float, _d: float) -> void:
	var bone := k.flat("bone", Color(0.9, 0.87, 0.78), 0.6)
	_cyl(n, 0.2, 0.04, Vector3(0, 0.02, 0), black)
	_cyl(n, 0.012, 1.0, Vector3(0, 0.5, 0), steel)
	_ball(n, 0.1, 0.24, Vector3(0, 1.62, 0), bone)
	_b(n, Vector3(0.04, 0.6, 0.04), Vector3(0, 1.2, 0), bone, "wood", false)
	_b(n, Vector3(0.3, 0.3, 0.16), Vector3(0, 1.28, 0), bone, "wood", false)
	_b(n, Vector3(0.28, 0.12, 0.14), Vector3(0, 0.9, 0), bone, "wood", false)
	for x in [-0.09, 0.09]:
		_b(n, Vector3(0.03, 0.85, 0.03), Vector3(x, 0.45, 0), bone, "wood", false)
	for x in [-0.2, 0.2]:
		_b(n, Vector3(0.03, 0.65, 0.03), Vector3(x, 1.1, 0), bone, "wood", false)
	_solid(n, Vector3(0.45, 1.75, 0.3), Vector3(0, 0.88, 0), "wood")


func copier(n: Node3D, w: float, d: float) -> void:
	var beige := k.flat("beige_plastic", Color(0.86, 0.83, 0.74), 0.5)
	_b(n, Vector3(w, 0.95, d), Vector3(0, 0.475, 0), beige, "appliance")
	_b(n, Vector3(w * 0.9, 0.12, d * 0.8), Vector3(0, 1.01, -0.03), k.flat("copier_lid", Color(0.5, 0.5, 0.48), 0.5), "appliance", false)
	_b(n, Vector3(0.3, 0.02, 0.35), Vector3(w / 2.0 + 0.1, 0.8, 0), beige, "appliance", false)


## Teachers' mail cubbies on a counter.
func mailboxes(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), wood, "cabinet")
	_b(n, Vector3(w, 0.9, d * 0.8), Vector3(0, 1.35, -d * 0.1), wood, "cabinet")
	var dark := k.flat("cubby_dark", Color(0.15, 0.12, 0.1))
	var cols := int(w / 0.3)
	for i in cols:
		for j in 6:
			_b(n, Vector3(w / cols - 0.03, 0.11, 0.005), Vector3(-w / 2.0 + w * (i + 0.5) / cols, 0.97 + j * 0.14, d * 0.3 + 0.003), dark, "wood", false)


## A row of waiting-room chairs joined on a beam.
func waiting_chairs(n: Node3D, w: float, d: float) -> void:
	var seats := maxi(1, int(w / 0.58))
	var m: Material = _plastic()
	_b(n, Vector3(w, 0.05, 0.05), Vector3(0, 0.38, 0), steel, "sheet_metal", false)
	for i in seats:
		chair(n, m, Vector3(-w / 2.0 + w * (i + 0.5) / seats, 0, 0.0), 0.0)
	_solid(n, Vector3(w, 0.5, d), Vector3(0, 0.25, 0), "sheet_metal")


func scale_upright(n: Node3D, _w: float, _d: float) -> void:
	_b(n, Vector3(0.35, 0.08, 0.45), Vector3(0, 0.04, 0.05), steel, "sheet_metal")
	_b(n, Vector3(0.05, 1.5, 0.05), Vector3(0, 0.8, -0.15), steel, "sheet_metal", false)
	_b(n, Vector3(0.3, 0.06, 0.04), Vector3(0, 1.4, -0.1), steel, "sheet_metal", false)
	_solid(n, Vector3(0.35, 1.5, 0.45), Vector3(0, 0.75, 0), "sheet_metal")


func kickboard_rack(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), k.flat("rack_white", Color(0.9, 0.9, 0.88), 0.4), "sheet_metal")
	var cols := [Color(0.95, 0.75, 0.1), Color(0.15, 0.45, 0.85), Color(0.9, 0.3, 0.2)]
	for i in int(w / 0.1):
		var c: Color = cols[i % cols.size()]
		_b(n, Vector3(0.04, 0.45, 0.3), Vector3(-w / 2.0 + 0.06 + i * 0.1, 1.1, 0), k.flat("kick_%s" % c.to_html(), c, 0.6), "upholstery", false)


func reading_chair(n: Node3D, _w: float, _d: float) -> void:
	recliner(n, 0.0, 0.0)


func card_catalog(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.2, d), Vector3(0, 0.6, 0), wood, "cabinet")
	var brass := k.flat("brass_pull", Color(0.8, 0.65, 0.3), 0.3, 0.8)
	for i in int(w / 0.15):
		for j in 7:
			_b(n, Vector3(0.04, 0.02, 0.02), Vector3(-w / 2.0 + 0.075 + i * 0.15, 0.2 + j * 0.14, d / 2.0 + 0.01), brass, "wood", false)


func magazine_rack(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.1, d), Vector3(0, 0.55, 0), wood, "cabinet")
	for j in 4:
		for i in int(w / 0.3):
			_b(n, Vector3(0.22, 0.28, 0.01), Vector3(-w / 2.0 + 0.15 + i * 0.3, 0.2 + j * 0.25, d / 2.0 + 0.01), _poster_mat(), "wood", false)


func janitor_cart(n: Node3D, w: float, d: float) -> void:
	var yellow := k.flat("cart_yellow", Color(0.9, 0.75, 0.1), 0.4)
	_b(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), k.flat("cart_grey", Color(0.3, 0.3, 0.32), 0.5), "sheet_metal")
	_b(n, Vector3(0.35, 0.7, d - 0.1), Vector3(w / 2.0 - 0.2, 0.55, 0), yellow, "sheet_metal", false)
	_cyl(n, 0.015, 1.3, Vector3(-w / 2.0 + 0.1, 0.9, 0.1), wood)


func floor_buffer(n: Node3D, _w: float, _d: float) -> void:
	_cyl(n, 0.28, 0.25, Vector3(0, 0.13, 0), k.flat("buffer_red", Color(0.7, 0.12, 0.1), 0.4))
	_b(n, Vector3(0.05, 1.0, 0.05), Vector3(0, 0.75, -0.25), steel, "sheet_metal", false, 0.0)
	_b(n, Vector3(0.5, 0.04, 0.04), Vector3(0, 1.2, -0.4), black, "sheet_metal", false)
	_solid(n, Vector3(0.56, 0.3, 0.56), Vector3(0, 0.15, 0), "appliance")


func water_cooler(n: Node3D, _w: float, _d: float) -> void:
	_b(n, Vector3(0.32, 0.95, 0.32), Vector3(0, 0.475, 0), k.flat("cooler_white", Color(0.92, 0.92, 0.9), 0.35), "appliance")
	_cyl(n, 0.14, 0.45, Vector3(0, 1.2, 0), k.flat("water_jug", Color(0.55, 0.75, 0.9), 0.1))


func microwave(n: Node3D, _w: float, _d: float) -> void:
	_b(n, Vector3(0.5, 0.3, 0.38), Vector3(0, 1.07, 0), black, "appliance")


func display_case(n: Node3D, w: float, d: float) -> void:
	trophy_case(n, w, d)


func aquarium(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.75, d), Vector3(0, 0.375, 0), black, "cabinet")
	var tank := k.mat("aquarium", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.3, 0.6, 0.6, 0.5)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.emission_enabled = true
		m.emission = Color(0.2, 0.4, 0.45)
		m.emission_energy_multiplier = 0.5
		return m)
	_b(n, Vector3(w, 0.5, d), Vector3(0, 1.0, 0), tank, "glass")


## School banner hung high in a two-storey lobby: school colour, a crest, lettering.
func banner(n: Node3D, w: float) -> void:
	var cols := [Color(0.5, 0.1, 0.12), Color(0.12, 0.2, 0.45), Color(0.15, 0.35, 0.2)]
	var c: Color = cols[rng.randi() % cols.size()]
	var gold := k.flat("banner_gold", Color(0.85, 0.68, 0.25), 0.6)
	_b(n, Vector3(w, 1.4, 0.01), Vector3(0, 4.6, 0.02), k.flat("banner_%s" % c.to_html(), c, 0.9), "upholstery", false)
	_b(n, Vector3(w, 0.06, 0.012), Vector3(0, 5.27, 0.025), gold, "upholstery", false)
	_b(n, Vector3(w, 0.06, 0.012), Vector3(0, 3.93, 0.025), gold, "upholstery", false)
	_b(n, Vector3(0.5, 0.55, 0.008), Vector3(0, 4.75, 0.03), gold, "upholstery", false)
	for i in 6:
		_b(n, Vector3(w * 0.1, 0.16, 0.004), Vector3(-w * 0.3 + i * w * 0.12, 4.2, 0.03), gold, "upholstery", false)


# ------------------------------------------------------------------ third set (more fittings)

## Tall two-door steel storage cabinet (36 x 18 x 72 in).
func storage_cabinet(n: Node3D, w: float, d: float) -> void:
	var tan := k.flat("cabinet_putty", Color(0.78, 0.76, 0.7), 0.45, 0.3)
	_b(n, Vector3(w, 1.83, d), Vector3(0, 0.915, 0), tan, "locker")
	_b(n, Vector3(0.006, 1.75, 0.004), Vector3(0, 0.92, d / 2.0 + 0.002), black, "locker", false)
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(0.02, 0.15, 0.025), Vector3(s * 0.05, 1.0, d / 2.0 + 0.012), steel, "locker", false)


## Library book cart: three sloped shelves of books.
func book_cart(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.03, d), Vector3(0, 0.15, 0), steel, "sheet_metal", false)
	_b(n, Vector3(w, 0.03, d), Vector3(0, 0.55, 0), steel, "sheet_metal", false)
	_b(n, Vector3(w, 0.03, d), Vector3(0, 0.95, 0), steel, "sheet_metal", false)
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(0.03, 1.0, d), Vector3(s * w / 2.0, 0.55, 0), steel, "sheet_metal", false)
	for y in [0.17, 0.57]:
		_books(n, w - 0.08, Vector3(0, y, 0), d * 0.7)
	_solid(n, Vector3(w, 1.0, d), Vector3(0, 0.5, 0), "wood")


func _books(n: Node3D, w: float, at: Vector3, depth: float) -> void:
	var cols := [Color(0.55, 0.12, 0.1), Color(0.12, 0.25, 0.5), Color(0.15, 0.4, 0.2), Color(0.8, 0.65, 0.2), Color(0.3, 0.25, 0.22), Color(0.85, 0.85, 0.8)]
	var x := -w / 2.0
	while x < w / 2.0 - 0.03:
		var bw := rng.randf_range(0.025, 0.05)
		var bh := rng.randf_range(0.2, 0.3)
		var c: Color = cols[rng.randi() % cols.size()]
		_b(n, Vector3(bw - 0.003, bh, depth), at + Vector3(x + bw / 2.0, bh / 2.0, 0), k.flat("book_%s" % c.to_html(), c, 0.7), "wood", false)
		x += bw


## Kidney-shaped small-group table (as a rounded slab) with a few chairs round the curve.
func kidney_table(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.04, d * 0.7), Vector3(0, 0.66, -d * 0.1), laminate, "wood")
	for s: float in [-1.0, 1.0]:
		_cyl(n, d * 0.35, 0.04, Vector3(s * (w / 2.0 - d * 0.3), 0.66, -d * 0.1), laminate)
		_b(n, Vector3(0.04, 0.64, 0.04), Vector3(s * (w / 2.0 - 0.2), 0.32, -d * 0.1), steel, "sheet_metal", false)
	var m := _plastic()
	for i in 4:
		chair(n, m, Vector3(-w * 0.36 + i * w * 0.24, 0, -d * 0.45), 0.0)
	chair(n, m, Vector3(0, 0, d * 0.4), 180.0)


## Pull-down maps in a case over the board.
func map_rack(n: Node3D, w: float) -> void:
	_b(n, Vector3(w, 0.12, 0.12), Vector3(0, 2.25, 0.06), k.flat("map_case", Color(0.35, 0.28, 0.2), 0.6), "wood", false)
	var map := k.flat("map_paper", Color(0.75, 0.82, 0.68), 0.8)
	var land := k.flat("map_land", Color(0.85, 0.72, 0.45), 0.8)
	_b(n, Vector3(w * 0.9, 0.9, 0.005), Vector3(0, 1.75, 0.03), map, "wood", false)
	for i in 4:
		_b(n, Vector3(rng.randf_range(0.15, 0.4), rng.randf_range(0.12, 0.3), 0.004), Vector3(rng.randf_range(-w * 0.35, w * 0.35), rng.randf_range(1.45, 2.05), 0.035), land, "wood", false)


## Plumbed eyewash on the lab wall.
func eyewash_station(n: Node3D, _w: float) -> void:
	var green := k.flat("safety_green", Color(0.1, 0.6, 0.25), 0.4)
	_b(n, Vector3(0.3, 0.06, 0.25), Vector3(0, 1.0, 0.15), green, "sheet_metal", false)
	_b(n, Vector3(0.04, 0.4, 0.04), Vector3(0, 0.78, 0.04), steel, "sheet_metal", false)
	_b(n, Vector3(0.25, 0.25, 0.005), Vector3(0, 1.55, 0.003), k.flat("sign_green", Color(0.1, 0.55, 0.25), 0.4), "sheet_metal", false)


## Emergency drench shower on a stand.
func safety_shower(n: Node3D, _w: float, _d: float) -> void:
	var green := k.flat("safety_green", Color(0.1, 0.6, 0.25), 0.4)
	_cyl(n, 0.025, 2.3, Vector3(0, 1.15, -0.2), green)
	_b(n, Vector3(0.04, 0.04, 0.4), Vector3(0, 2.25, 0), green, "sheet_metal", false)
	_cyl(n, 0.13, 0.08, Vector3(0, 2.2, 0.2), green)
	_b(n, Vector3(0.3, 0.02, 0.3), Vector3(0, 0.01, -0.2), green, "sheet_metal", false)
	_solid(n, Vector3(0.1, 2.3, 0.1), Vector3(0, 1.15, -0.2), "steel")


## Yellow flammables cabinet.
func flammables_cabinet(n: Node3D, w: float, d: float) -> void:
	var yel := k.flat("flammable_yellow", Color(0.9, 0.75, 0.1), 0.4, 0.3)
	_b(n, Vector3(w, 1.1, d), Vector3(0, 0.55, 0), yel, "locker")
	_b(n, Vector3(w * 0.5, 0.12, 0.004), Vector3(0, 0.85, d / 2.0 + 0.002), k.flat("flammable_red", Color(0.75, 0.1, 0.08), 0.5), "locker", false)


## Steel lab cart with glassware.
func lab_cart(n: Node3D, w: float, d: float) -> void:
	for y in [0.2, 0.85]:
		_b(n, Vector3(w, 0.03, d), Vector3(0, y, 0), steel, "sheet_metal", false)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_b(n, Vector3(0.025, 0.85, 0.025), Vector3(sx * (w / 2.0 - 0.02), 0.43, sz * (d / 2.0 - 0.02)), steel, "sheet_metal", false)
	var glass := k.mat("beaker_glass", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.75, 0.9, 0.95, 0.4)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		return m)
	for i in 4:
		_cyl(n, rng.randf_range(0.03, 0.05), rng.randf_range(0.1, 0.22), Vector3(-w / 2.0 + 0.1 + i * (w - 0.2) / 3.0, 0.95, 0), glass)
	_solid(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), "sheet_metal")


## Library study carrel: a desk with high side panels and a chair.
func study_carrel(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.04, d * 0.6), Vector3(0, 0.74, -d * 0.2), laminate, "wood")
	var panel := k.flat("carrel_panel", Color(0.45, 0.42, 0.38), 0.8)
	_b(n, Vector3(w, 0.6, 0.03), Vector3(0, 1.05, -d / 2.0 + 0.015), panel, "wood")
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(0.03, 1.2, d * 0.6), Vector3(s * (w / 2.0 - 0.015), 0.6, -d * 0.2), panel, "wood")
	chair(n, _plastic(), Vector3(0, 0, d * 0.25), 180.0)


func book_return(n: Node3D, w: float, d: float) -> void:
	var blue := k.flat("return_blue", Color(0.15, 0.25, 0.5), 0.5, 0.3)
	_b(n, Vector3(w, 1.0, d), Vector3(0, 0.5, 0), blue, "sheet_metal")
	_b(n, Vector3(w * 0.7, 0.05, 0.01), Vector3(0, 0.85, d / 2.0 + 0.005), black, "sheet_metal", false)


## Condiment and napkin cart.
func condiment_cart(n: Node3D, w: float, d: float) -> void:
	steel_counter(n, w, d)
	var cols := [Color(0.8, 0.1, 0.08), Color(0.9, 0.75, 0.1), Color(0.95, 0.95, 0.92)]
	for i in 3:
		var c: Color = cols[i]
		_cyl(n, 0.04, 0.2, Vector3(-w / 2.0 + 0.2 + i * 0.2, 1.0, 0), k.flat("bottle_%s" % c.to_html(), c, 0.4))
	_b(n, Vector3(0.2, 0.15, 0.15), Vector3(w / 2.0 - 0.2, 0.97, 0), k.flat("napkins", Color(0.95, 0.95, 0.92), 0.8), "wood", false)


func ice_machine(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), steel, "appliance")
	_b(n, Vector3(w, 0.6, d), Vector3(0, 1.2, 0), steel, "appliance")
	_b(n, Vector3(w * 0.6, 0.3, 0.01), Vector3(0, 0.6, d / 2.0 + 0.005), black, "appliance", false)


## Door-type dish machine on its tables.
func dish_machine(n: Node3D, w: float, d: float) -> void:
	steel_counter(n, w, d)
	_b(n, Vector3(0.75, 0.8, d * 0.95), Vector3(0, 1.3, 0), steel, "appliance")
	_b(n, Vector3(0.6, 0.15, 0.6), Vector3(0, 1.8, 0), steel, "appliance", false)


func stand_mixer(n: Node3D, _w: float, _d: float) -> void:
	var grey := k.flat("mixer_grey", Color(0.55, 0.58, 0.6), 0.4, 0.3)
	_b(n, Vector3(0.55, 0.15, 0.6), Vector3(0, 0.075, 0), grey, "appliance")
	_b(n, Vector3(0.25, 1.2, 0.25), Vector3(0, 0.75, -0.18), grey, "appliance")
	_b(n, Vector3(0.35, 0.3, 0.55), Vector3(0, 1.3, 0), grey, "appliance", false)
	_cyl(n, 0.2, 0.35, Vector3(0, 0.6, 0.08), steel)
	_solid(n, Vector3(0.55, 1.45, 0.6), Vector3(0, 0.72, 0), "appliance")


## Three-compartment prep sink.
func prep_sink(n: Node3D, w: float, d: float) -> void:
	steel_counter(n, w, d)
	var dark := k.flat("sink_dark", Color(0.35, 0.37, 0.4), 0.3, 0.5)
	for i in 3:
		_b(n, Vector3(w / 3.0 - 0.1, 0.01, d - 0.15), Vector3(-w / 3.0 + i * w / 3.0, 0.92, 0), dark, "sheet_metal", false)
	_b(n, Vector3(w, 0.3, 0.05), Vector3(0, 1.07, -d / 2.0 + 0.025), steel, "sheet_metal", false)


## A climbing rope hung from the gym ceiling (high deck), knotted at the bottom.
func climbing_rope(n: Node3D, _w: float, _d: float) -> void:
	var rope := k.flat("rope", Color(0.75, 0.62, 0.4), 0.9)
	_cyl(n, 0.02, 6.6, Vector3(0, 3.6, 0), rope)
	_ball(n, 0.06, 0.12, Vector3(0, 0.35, 0), rope)


## Stall bars (wall ladder) on the gym wall.
func stall_bars(n: Node3D, w: float) -> void:
	var wood_l := k.flat("stall_bar_wood", Color(0.75, 0.6, 0.38), 0.6)
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(0.06, 2.4, 0.12), Vector3(s * (w / 2.0 - 0.03), 1.2, 0.08), wood_l, "wood")
	var y := 0.15
	while y < 2.35:
		_cyl_h(n, 0.017, w - 0.1, Vector3(0, y, 0.1), wood_l)
		y += 0.15


## Fold-down baby changing station.
func changing_station(n: Node3D, _w: float) -> void:
	var grey := k.flat("changing_grey", Color(0.6, 0.62, 0.64), 0.5)
	_b(n, Vector3(0.9, 0.55, 0.1), Vector3(0, 1.15, 0.05), grey, "sheet_metal", false)


func shredder(n: Node3D, _w: float, _d: float) -> void:
	_b(n, Vector3(0.4, 0.7, 0.3), Vector3(0, 0.35, 0), black, "appliance")
	_b(n, Vector3(0.4, 0.08, 0.3), Vector3(0, 0.74, 0), k.flat("shredder_top", Color(0.4, 0.4, 0.42), 0.4), "appliance", false)


func office_safe(n: Node3D, w: float, d: float) -> void:
	var grey := k.flat("safe_grey", Color(0.3, 0.32, 0.33), 0.4, 0.5)
	_b(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), grey, "steel")
	_cyl(n, 0.06, 0.03, Vector3(0, 0.6, d / 2.0 + 0.015), k.flat("brass_pull", Color(0.8, 0.65, 0.3), 0.3, 0.8))


## Round table with four chairs.
func round_table(n: Node3D, w: float, _d: float) -> void:
	_cyl(n, w * 0.3, 0.04, Vector3(0, 0.74, 0), laminate)
	_cyl(n, 0.04, 0.72, Vector3(0, 0.36, 0), steel)
	_solid(n, Vector3(w * 0.6, 0.76, w * 0.6), Vector3(0, 0.38, 0), "wood")
	var m := _plastic()
	for i in 4:
		var a := TAU * i / 4.0
		chair(n, m, Vector3(sin(a) * w * 0.38, 0, cos(a) * w * 0.38), rad_to_deg(a) + 180.0)


## Instrument storage: tall cubbies with cases.
func instrument_cabinet(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 2.0, d), Vector3(0, 1.0, 0), wood, "cabinet")
	var case_m := k.flat("instrument_case", Color(0.12, 0.12, 0.13), 0.6)
	var cols := int(w / 0.45)
	for i in cols:
		for j in 3:
			if rng.randf() < 0.7:
				_b(n, Vector3(0.36, 0.5, 0.05), Vector3(-w / 2.0 + w * (i + 0.5) / cols, 0.35 + j * 0.62, d / 2.0 + 0.025), case_m, "wood", false)


## Three-step choir risers.
func choir_risers(n: Node3D, w: float, d: float) -> void:
	var carpet := k.flat("riser_carpet", Color(0.2, 0.2, 0.25), 0.95)
	for i in 3:
		var depth := d / 3.0
		_b(n, Vector3(w, 0.2 * (i + 1), depth), Vector3(0, 0.1 * (i + 1), d / 2.0 - depth * (i + 0.5)), carpet, "wood")


func pottery_wheel(n: Node3D, _w: float, _d: float) -> void:
	var grey := k.flat("wheel_grey", Color(0.55, 0.55, 0.52), 0.5)
	_b(n, Vector3(0.6, 0.45, 0.7), Vector3(0, 0.225, 0), grey, "appliance")
	_cyl(n, 0.17, 0.03, Vector3(0, 0.47, 0.05), grey)
	_ball(n, 0.1, 0.12, Vector3(0, 0.53, 0.05), k.flat("clay", Color(0.6, 0.42, 0.3), 0.9))
	_cyl(n, 0.16, 0.45, Vector3(0, 0.225, -0.45), _plastic())


## Three-panel folding privacy screen.
func privacy_screen(n: Node3D, w: float, _d: float) -> void:
	var cloth := k.flat("screen_cloth", Color(0.75, 0.82, 0.85), 0.9)
	var pw := w / 3.0
	for i in 3:
		var ang := 20.0 if i != 1 else 0.0
		var x := -pw + i * pw
		_b(n, Vector3(pw - 0.03, 1.6, 0.02), Vector3(x, 0.95, (0.08 if i != 1 else 0.0)), cloth, "upholstery", true, ang * (1.0 if i == 0 else -1.0))


func wheelchair(n: Node3D, _w: float, _d: float) -> void:
	var seat := k.flat("wheelchair_seat", Color(0.1, 0.1, 0.12), 0.7)
	_b(n, Vector3(0.45, 0.05, 0.45), Vector3(0, 0.5, 0), seat, "upholstery", false)
	_b(n, Vector3(0.45, 0.45, 0.04), Vector3(0, 0.75, -0.22), seat, "upholstery", false)
	for s: float in [-1.0, 1.0]:
		var wheel := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.3
		cm.bottom_radius = 0.3
		cm.height = 0.03
		cm.radial_segments = 14
		wheel.mesh = cm
		wheel.material_override = steel
		wheel.position = Vector3(s * 0.27, 0.3, -0.05)
		wheel.rotation_degrees.z = 90.0
		n.add_child(wheel)
	_solid(n, Vector3(0.6, 0.95, 0.6), Vector3(0, 0.48, 0), "sheet_metal")


## Wall-hung first-aid cabinet.
func first_aid_cabinet(n: Node3D, _w: float) -> void:
	_b(n, Vector3(0.45, 0.55, 0.15), Vector3(0, 1.4, 0.075), k.flat("aid_white", Color(0.93, 0.93, 0.9), 0.4), "sheet_metal", false)
	var red := k.flat("aid_red", Color(0.8, 0.08, 0.08), 0.4)
	_b(n, Vector3(0.18, 0.05, 0.005), Vector3(0, 1.42, 0.152), red, "sheet_metal", false)
	_b(n, Vector3(0.05, 0.18, 0.005), Vector3(0, 1.42, 0.152), red, "sheet_metal", false)


## Folding "wet floor" sign.
func wet_floor_sign(n: Node3D, _w: float, _d: float) -> void:
	var yel := k.flat("sign_yellow", Color(0.95, 0.8, 0.1), 0.5)
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(0.3, 0.62, 0.015), Vector3(0, 0.31, s * 0.08), yel, "upholstery", false, 0.0)


## Drinking fountain with a bottle filler above.
func bottle_filler(n: Node3D, _w: float) -> void:
	_b(n, Vector3(0.45, 0.25, 0.45), Vector3(0, 0.85, 0.225), steel, "sheet_metal", false)
	_b(n, Vector3(0.4, 0.6, 0.15), Vector3(0, 1.45, 0.075), k.flat("filler_white", Color(0.92, 0.93, 0.93), 0.3), "sheet_metal", false)
	_b(n, Vector3(0.2, 0.06, 0.005), Vector3(0, 1.65, 0.152), k.flat("filler_screen", Color(0.2, 0.6, 0.9), 0.2), "sheet_metal", false)


func fire_alarm(n: Node3D, _w: float) -> void:
	_b(n, Vector3(0.1, 0.14, 0.05), Vector3(0, 1.22, 0.025), k.flat("alarm_red", Color(0.8, 0.08, 0.07), 0.4), "sheet_metal", false)
	_b(n, Vector3(0.12, 0.08, 0.06), Vector3(0, 2.3, 0.03), k.flat("strobe_red", Color(0.85, 0.1, 0.08), 0.4), "sheet_metal", false)


## Sound and lights desk at the back of the auditorium.
func sound_desk(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.75, d), Vector3(0, 0.375, 0), black, "cabinet")
	_b(n, Vector3(w * 0.8, 0.1, d * 0.7), Vector3(0, 0.82, 0), k.flat("mixer_board", Color(0.25, 0.25, 0.28), 0.4), "appliance", false)
	chair(n, _plastic(), Vector3(0, 0, d * 0.75), 180.0)


func life_ring(n: Node3D, _w: float) -> void:
	var torus := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.2
	tm.outer_radius = 0.32
	tm.rings = 16
	tm.ring_segments = 8
	torus.mesh = tm
	torus.material_override = k.flat("ring_orange", Color(0.95, 0.4, 0.08), 0.5)
	torus.position = Vector3(0, 1.5, 0.08)
	torus.rotation_degrees.x = 90.0
	n.add_child(torus)


## Spine board for pool rescues, on the wall.
func rescue_board(n: Node3D, _w: float) -> void:
	_b(n, Vector3(0.4, 1.8, 0.05), Vector3(0, 1.2, 0.04), k.flat("board_yellow", Color(0.95, 0.75, 0.1), 0.4), "wood", false)
