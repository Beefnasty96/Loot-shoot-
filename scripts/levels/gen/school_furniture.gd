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


func _init(kit: LevelKit, r: RandomNumberGenerator) -> void:
	super(kit, r)
	var lc: Array = [Color(0.2, 0.36, 0.62), Color(0.22, 0.48, 0.32), Color(0.2, 0.5, 0.52), Color(0.62, 0.16, 0.14), Color(0.55, 0.57, 0.6), Color(0.85, 0.6, 0.18)]
	var c: Color = lc[rng.randi() % lc.size()]
	locker_paint = k.flat("locker_%s" % c.to_html(), c, 0.45, 0.35)
	steel = k.flat("school_steel", Color(0.6, 0.62, 0.64), 0.35, 0.6)
	laminate = k.flat("laminate_desk", Color(0.82, 0.74, 0.58), 0.5)
	black_top = k.flat("epoxy_black", Color(0.08, 0.08, 0.09), 0.25)
	for pc: Color in [Color(0.15, 0.3, 0.55), Color(0.55, 0.15, 0.12), Color(0.2, 0.42, 0.25), Color(0.75, 0.55, 0.15), Color(0.25, 0.25, 0.27)]:
		plastic.append(k.flat("chair_%s" % pc.to_html(), pc, 0.5))
	green_board = k.flat("chalkboard", Color(0.12, 0.25, 0.18), 0.85)
	white_board = k.flat("whiteboard", Color(0.95, 0.96, 0.96), 0.15)
	cork = k.flat("cork", Color(0.7, 0.55, 0.35), 1.0)


func _plastic() -> Material:
	return plastic[rng.randi() % plastic.size()]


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


## A row of folding auditorium seats facing -Z.
func seat_row(n: Node3D, w: float, d: float) -> void:
	var count := maxi(1, int(w / 0.55))
	var sw := w / count
	var red := k.flat("aud_seat", Color(0.45, 0.08, 0.1), 0.9)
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
