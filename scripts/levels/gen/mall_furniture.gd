class_name MallFurniture
extends TheaterFurniture
## Shopping mall fittings, built like Furniture (each piece centred on its node,
## back against the wall at -Z, front toward +Z): store fixtures (clothing racks
## and rails, display tables, mannequins, fitting rooms, the cash wrap, wall
## shelving stocked with product, shoe walls, jewelry cases, device tables,
## salon stations), food court counters and table sets, and the concourse:
## planters with palms and fig trees, benches, kiosk carts, the mall directory,
## a fountain and a Christmas tree.
## Sizes: clothing rail 54 in tall, round rack 36 in across, cash wrap 42 in,
## jewelry case 38 in tall, food court tables 30 in with four chairs, kiosk
## cart 4 x 8 ft, planter 4-6 ft, Christmas tree 30-40 ft.

var garment_cols := [Color(0.85, 0.85, 0.82), Color(0.1, 0.1, 0.12), Color(0.2, 0.3, 0.55), Color(0.6, 0.15, 0.18), Color(0.75, 0.65, 0.45), Color(0.3, 0.45, 0.35), Color(0.9, 0.6, 0.7), Color(0.45, 0.45, 0.5)]
var chrome: Material
var white_lam: Material


func _init(kit: LevelKit, r: RandomNumberGenerator) -> void:
	super(kit, r)
	chrome = k.flat("mall_chrome", Color(0.82, 0.83, 0.85), 0.2, 0.85)
	white_lam = k.flat("mall_white_laminate", Color(0.92, 0.92, 0.9), 0.4)


func _garment(i: int) -> Material:
	var c: Color = garment_cols[i % garment_cols.size()]
	return k.flat("garment_%d" % (i % garment_cols.size()), c, 0.95)


# ------------------------------------------------------------------ store fixtures

## A straight clothing rail with garments hanging along it.
func clothing_rail(n: Node3D, w: float, d: float) -> void:
	for s in [-1.0, 1.0]:
		_cyl(n, 0.02, 1.35, Vector3(s * (w / 2.0 - 0.05), 0.675, 0), chrome)
		_b(n, Vector3(0.05, 0.03, d), Vector3(s * (w / 2.0 - 0.05), 0.015, 0), chrome, "steel", false)
	_b(n, Vector3(w, 0.025, 0.025), Vector3(0, 1.35, 0), chrome, "steel", false)
	var count := int(w / 0.07)
	var base := rng.randi() % 8
	for i in count:
		var x := -w / 2.0 + 0.1 + (w - 0.2) * (i + 0.5) / count
		_b(n, Vector3(0.03, 0.75 + rng.randf() * 0.2, d * 0.85), Vector3(x, 0.92, 0), _garment(base + i / 4), "upholstery", false)
	_solid(n, Vector3(w, 1.4, d), Vector3(0, 0.7, 0), "upholstery")


## A round rack, 36 in across, garments all round it.
func round_rack(n: Node3D, w: float, _d: float) -> void:
	var r := w / 2.0
	_cyl(n, 0.03, 1.2, Vector3(0, 0.6, 0), chrome)
	_cyl(n, r * 0.6, 0.03, Vector3(0, 0.015, 0), chrome)
	var base := rng.randi() % 8
	for i in 16:
		var a := TAU * i / 16.0
		var g := _b(n, Vector3(0.05, 0.7, 0.4), Vector3(sin(a) * (r - 0.2), 0.82, cos(a) * (r - 0.2)), _garment(base + i / 5), "upholstery", false)
		g.rotation.y = a
	_solid(n, Vector3(w * 0.8, 1.25, w * 0.8), Vector3(0, 0.625, 0), "upholstery")


## A display table with folded stacks.
func display_table(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.05, d), Vector3(0, 0.8, 0), wood, "wood")
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.06, 0.78, d - 0.1), Vector3(s * (w / 2.0 - 0.08), 0.39, 0), wood, "wood", false)
	var cols := maxi(1, int(w / 0.38))
	var rows := maxi(1, int(d / 0.38))
	var base := rng.randi() % 8
	for i in cols:
		for j in rows:
			var h := rng.randf_range(0.06, 0.22)
			_b(n, Vector3(0.3, h, 0.3), Vector3(-w / 2.0 + w * (i + 0.5) / cols, 0.825 + h / 2.0, -d / 2.0 + d * (j + 0.5) / rows), _garment(base + i + j), "upholstery", false)


## A mannequin on a stand (a faceless form).
func mannequin(n: Node3D, _w: float, _d: float) -> void:
	var skin := k.flat("mannequin", [Color(0.92, 0.92, 0.9), Color(0.12, 0.12, 0.13), Color(0.75, 0.6, 0.45)][rng.randi() % 3], 0.35)
	var cloth := _garment(rng.randi())
	_cyl(n, 0.18, 0.03, Vector3(0, 0.015, 0), chrome)
	_cyl(n, 0.015, 0.75, Vector3(0, 0.4, 0), chrome)
	_b(n, Vector3(0.32, 0.8, 0.2), Vector3(0, 0.75, 0), cloth, "upholstery", false)
	_b(n, Vector3(0.36, 0.5, 0.22), Vector3(0, 1.38, 0), cloth, "upholstery", false)
	_cyl(n, 0.05, 0.12, Vector3(0, 1.68, 0), skin)
	_ball(n, 0.11, 0.26, Vector3(0, 1.84, 0), skin)
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.08, 0.6, 0.08), Vector3(s * 0.22, 1.3, 0), skin, "upholstery", false)
	_solid(n, Vector3(0.4, 1.95, 0.3), Vector3(0, 0.975, 0), "upholstery")


## Fitting rooms along the back wall: stalls with curtains.
func fitting_rooms(n: Node3D, w: float, d: float) -> void:
	var stalls := maxi(1, int(w / 1.1))
	var sw := w / stalls
	var curtain := k.flat("fitting_curtain", [Color(0.2, 0.2, 0.22), Color(0.55, 0.45, 0.35), Color(0.45, 0.1, 0.12)][rng.randi() % 3], 0.95)
	for i in stalls + 1:
		_b(n, Vector3(0.05, 2.1, d), Vector3(-w / 2.0 + i * sw, 1.05, 0), white_lam, "drywall")
	for i in stalls:
		_b(n, Vector3(sw - 0.1, 1.8, 0.02), Vector3(-w / 2.0 + (i + 0.5) * sw, 1.05, d / 2.0 - 0.02), curtain, "upholstery", false)
		_b(n, Vector3(sw - 0.1, 0.02, 0.02), Vector3(-w / 2.0 + (i + 0.5) * sw, 2.0, d / 2.0 - 0.02), chrome, "steel", false)
	_solid(n, Vector3(w, 2.1, d), Vector3(0, 1.05, 0), "drywall")


## The cash wrap: a 42 in counter with registers, a bag shelf behind.
func cash_wrap(n: Node3D, w: float, d: float) -> void:
	var face := k.flat("cash_wrap_%d" % (rng.randi() % 3), [Color(0.15, 0.15, 0.17), Color(0.85, 0.85, 0.82), Color(0.45, 0.3, 0.2)][rng.randi() % 3], 0.45)
	_b(n, Vector3(w, 1.05, d), Vector3(0, 0.525, 0), face, "cabinet")
	_b(n, Vector3(w + 0.04, 0.04, d + 0.04), Vector3(0, 1.07, 0), stone_top, "porcelain", false)
	var regs := maxi(1, int(w / 1.3))
	for i in regs:
		_monitor(n, Vector3(-w / 2.0 + w * (i + 0.5) / regs, 1.09, -d * 0.15), 180.0)
	_b(n, Vector3(w * 0.5, 0.3, 0.25), Vector3(w * 0.15, 1.24, d * 0.3), k.flat("shop_bags", Color(0.9, 0.88, 0.82), 0.8), "wood", false)


## Wall shelving full of boxed product (colours by store).
func wall_shelves(n: Node3D, w: float, d: float, palette := -1) -> void:
	_b(n, Vector3(w, 2.2, 0.05), Vector3(0, 1.1, -d / 2.0 + 0.025), white_lam, "cabinet")
	var base := palette if palette >= 0 else rng.randi() % 8
	for row in 5:
		var y := 0.25 + row * 0.42
		_b(n, Vector3(w, 0.03, d), Vector3(0, y, 0), white_lam, "wood", false)
		var items := int(w / 0.22)
		for i in items:
			if rng.randf() < 0.85:
				var h := rng.randf_range(0.15, 0.32)
				_b(n, Vector3(0.18, h, d * 0.75), Vector3(-w / 2.0 + w * (i + 0.5) / items, y + 0.015 + h / 2.0, 0.02), _garment(base + (i + row) % 3), "wood", false)
	_solid(n, Vector3(w, 2.2, d), Vector3(0, 1.1, 0), "cabinet")


## Shoe wall: angled shelves with single shoes on them.
func shoe_wall(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 2.2, 0.05), Vector3(0, 1.1, -d / 2.0 + 0.025), wood, "cabinet")
	for row in 6:
		var y := 0.3 + row * 0.33
		_b(n, Vector3(w, 0.02, d), Vector3(0, y, 0), chrome, "steel", false)
		var items := int(w / 0.3)
		for i in items:
			_b(n, Vector3(0.1, 0.09, 0.26), Vector3(-w / 2.0 + w * (i + 0.5) / items, y + 0.055, 0.02), _garment(i * 3 + row), "upholstery", false)
	_solid(n, Vector3(w, 2.2, d), Vector3(0, 1.1, 0), "cabinet")


## A try-on bench (shoe stores).
func try_bench(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.42, d), Vector3(0, 0.21, 0), k.flat("bench_leather", Color(0.18, 0.15, 0.13), 0.5), "upholstery")


## Jewelry case: a lit glass box on a cabinet, trays inside.
func jewelry_case(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.72, d), Vector3(0, 0.36, 0), k.flat("jewel_base", Color(0.1, 0.1, 0.12), 0.35), "cabinet")
	_b(n, Vector3(w, 0.25, d), Vector3(0, 0.85, 0), _glass(), "glass", false)
	_b(n, Vector3(w - 0.08, 0.02, d - 0.08), Vector3(0, 0.74, 0), k.flat("jewel_velvet", Color(0.08, 0.12, 0.25), 0.95), "wood", false)
	var gold := k.flat("jewel_gold", Color(1.0, 0.8, 0.35), 0.25, 0.8)
	for i in int(w / 0.15):
		_ball(n, 0.02, 0.04, Vector3(-w / 2.0 + 0.1 + i * 0.15, 0.77, rng.randf_range(-0.1, 0.1)), gold)
	_b(n, Vector3(w - 0.1, 0.02, 0.02), Vector3(0, 0.96, -d / 2.0 + 0.05), _glow("case_light", Color(1.0, 0.95, 0.85), 1.5), "glass", false)
	_solid(n, Vector3(w, 0.98, d), Vector3(0, 0.49, 0), "glass")


## A device table: phones and laptops on a pale wood slab.
func device_table(n: Node3D, w: float, d: float) -> void:
	var pale := k.flat("device_wood", Color(0.82, 0.72, 0.58), 0.5)
	_b(n, Vector3(w, 0.05, d), Vector3(0, 0.88, 0), pale, "wood")
	_b(n, Vector3(w * 0.8, 0.86, d * 0.6), Vector3(0, 0.43, 0), pale, "wood", false)
	for i in int(w / 0.5):
		var x := -w / 2.0 + 0.25 + i * 0.5
		if i % 3 == 0:
			_b(n, Vector3(0.32, 0.01, 0.22), Vector3(x, 0.91, 0.1), metal, "appliance", false)
			_b(n, Vector3(0.32, 0.22, 0.01), Vector3(x, 1.02, -0.01), glow, "glass", false)
		else:
			_b(n, Vector3(0.08, 0.01, 0.16), Vector3(x, 0.91, rng.randf_range(-0.2, 0.2)), glow, "glass", false)


## A salon station: chair, mirror, a shelf of product.
func salon_station(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w * 0.8, 1.0, 0.04), Vector3(0, 1.4, -d / 2.0 + 0.03), mirror, "glass", false)
	_b(n, Vector3(w * 0.8, 0.04, 0.3), Vector3(0, 0.85, -d / 2.0 + 0.17), white_lam, "wood", false)
	_cyl(n, 0.25, 0.05, Vector3(0, 0.03, 0.15), chrome)
	_cyl(n, 0.05, 0.4, Vector3(0, 0.25, 0.15), chrome)
	_b(n, Vector3(0.55, 0.12, 0.5), Vector3(0, 0.5, 0.15), black, "upholstery", false)
	_b(n, Vector3(0.55, 0.6, 0.1), Vector3(0, 0.85, -0.08), black, "upholstery", false)
	_solid(n, Vector3(0.6, 1.0, 0.6), Vector3(0, 0.5, 0.15), "upholstery")


# ------------------------------------------------------------------ food court

## A food court tenant's counter: a lit front with a menu board over it and
## the kitchen line behind (fryers, a grill, a drinks cooler).
func food_counter(n: Node3D, w: float, d: float, col := Color(0.8, 0.2, 0.1)) -> void:
	var face := k.flat("food_face_%s" % col.to_html(), col, 0.45)
	_b(n, Vector3(w, 1.05, 0.7), Vector3(0, 0.525, d / 2.0 - 0.35), face, "cabinet")
	_b(n, Vector3(w + 0.04, 0.04, 0.76), Vector3(0, 1.07, d / 2.0 - 0.35), stone_top, "porcelain", false)
	_b(n, Vector3(w * 0.6, 0.3, 0.45), Vector3(-w * 0.15, 1.24, d / 2.0 - 0.35), _glass(), "glass", false)
	_b(n, Vector3(w * 0.55, 0.06, 0.4), Vector3(-w * 0.15, 1.12, d / 2.0 - 0.35), _glow("heat_lamp", Color(1.0, 0.65, 0.3), 1.2), "wood", false)
	_monitor(n, Vector3(w * 0.35, 1.09, d / 2.0 - 0.45), 0.0)
	# Kitchen line along the back.
	_b(n, Vector3(w, 0.9, 0.7), Vector3(0, 0.45, -d / 2.0 + 0.35), metal, "steel")
	_b(n, Vector3(w * 0.3, 0.05, 0.6), Vector3(-w * 0.3, 0.93, -d / 2.0 + 0.35), black, "steel", false)
	_b(n, Vector3(0.7, 1.9, 0.7), Vector3(w / 2.0 - 0.4, 0.95, -d / 2.0 + 0.35), k.flat("cooler_glass", Color(0.4, 0.55, 0.65), 0.1, 0.3), "appliance")
	_b(n, Vector3(w, 0.5, 0.9), Vector3(0, 2.25, -d / 2.0 + 0.45), metal, "sheet_metal", false)      # hood
	# Menu board and the sign band on top.
	_b(n, Vector3(w - 0.3, 0.7, 0.05), Vector3(0, 2.15, -d / 2.0 + 0.95), black, "crt", false)
	_b(n, Vector3(w - 0.4, 0.62, 0.005), Vector3(0, 2.15, -d / 2.0 + 0.978), poster_mat(), "glass", false)
	_b(n, Vector3(w, 0.4, 0.15), Vector3(0, 2.75, d / 2.0 - 0.1), _glow("food_sign_%s" % col.to_html(), col.lightened(0.2), 1.4), "sheet_metal", false)
	_solid(n, Vector3(w, 1.1, 0.7), Vector3(0, 0.55, d / 2.0 - 0.35), "cabinet")


## A food court table with four chairs.
func food_table(n: Node3D, w: float, _d: float) -> void:
	_b(n, Vector3(0.75, 0.04, 0.75), Vector3(0, 0.74, 0), white_lam, "wood")
	_cyl(n, 0.04, 0.72, Vector3(0, 0.36, 0), chrome)
	_cyl(n, 0.25, 0.02, Vector3(0, 0.01, 0), chrome)
	var m := k.flat("fc_chair_%d" % (rng.randi() % 3), [Color(0.85, 0.3, 0.15), Color(0.15, 0.4, 0.55), Color(0.2, 0.2, 0.22)][rng.randi() % 3], 0.5)
	for i in 4:
		var a := TAU * i / 4.0
		chair(n, m, Vector3(sin(a) * w * 0.38, 0, cos(a) * w * 0.38), rad_to_deg(a) + 180.0)


# ------------------------------------------------------------------ concourse

## A planter with a palm or a fig tree (or just shrubs).
func planter(n: Node3D, w: float, d: float) -> void:
	var stone := k.flat("planter_stone", Color(0.78, 0.74, 0.66), 0.7)
	_b(n, Vector3(w, 0.5, d), Vector3(0, 0.25, 0), stone, "concrete")
	_b(n, Vector3(w - 0.15, 0.04, d - 0.15), Vector3(0, 0.5, 0), k.flat("soil", Color(0.22, 0.16, 0.1), 1.0), "concrete", false)
	var leaf := k.flat("palm_leaf", Color(0.2, 0.42, 0.18), 0.8)
	var kind := rng.randi() % 3
	if kind == 0:
		# Palm: a ringed trunk, fronds fanned out at the top.
		var h := rng.randf_range(3.5, 5.0)
		_cyl(n, 0.13, h, Vector3(0, 0.5 + h / 2.0, 0), k.flat("palm_trunk", Color(0.5, 0.4, 0.28), 0.95))
		for i in 9:
			var a := TAU * i / 9.0
			var f := _b(n, Vector3(0.35, 0.03, 1.8), Vector3(sin(a) * 0.8, 0.5 + h - 0.05, cos(a) * 0.8), leaf, "wood", false)
			f.rotation = Vector3(-0.45, a, 0)
	elif kind == 1:
		# Fig: a trunk and a round canopy.
		var h := rng.randf_range(2.2, 3.2)
		_cyl(n, 0.06, h, Vector3(0, 0.5 + h / 2.0, 0), k.flat("fig_trunk", Color(0.45, 0.38, 0.3), 0.9))
		_ball(n, 0.9, 1.5, Vector3(0, 0.5 + h, 0), leaf)
	else:
		for i in 4:
			_ball(n, 0.35, 0.5, Vector3(rng.randf_range(-w * 0.3, w * 0.3), 0.7, rng.randf_range(-d * 0.3, d * 0.3)), leaf)


## A mall bench (backless, with a centre arm).
func mall_bench(n: Node3D, w: float, d: float) -> void:
	var seat := k.flat("bench_wood", Color(0.55, 0.38, 0.22), 0.6)
	_b(n, Vector3(w, 0.06, d), Vector3(0, 0.45, 0), seat, "wood")
	for s in [-1.0, 0.0, 1.0]:
		_b(n, Vector3(0.06, 0.42, d - 0.05), Vector3(s * (w / 2.0 - 0.1), 0.21, 0), chrome, "steel", false)
	_b(n, Vector3(0.05, 0.18, d * 0.6), Vector3(0, 0.57, 0), chrome, "steel", false)
	_solid(n, Vector3(w, 0.5, d), Vector3(0, 0.25, 0), "wood")


## A kiosk cart in the concourse: a lit counter under a canopy, product on it.
func kiosk_cart(n: Node3D, w: float, d: float) -> void:
	var c: Color = neon_cols[rng.randi() % neon_cols.size()]
	var body := k.flat("kiosk_body_%s" % c.to_html(), c.darkened(0.45), 0.4)
	_b(n, Vector3(w, 0.95, d), Vector3(0, 0.475, 0), body, "cabinet")
	_b(n, Vector3(w + 0.05, 0.04, d + 0.05), Vector3(0, 0.97, 0), stone_top, "porcelain", false)
	_b(n, Vector3(w - 0.3, 0.35, d - 0.3), Vector3(0, 1.18, 0), _glass(), "glass", false)
	for i in int(w / 0.25):
		_b(n, Vector3(0.12, 0.2, 0.08), Vector3(-w / 2.0 + 0.3 + i * 0.25, 1.1, rng.randf_range(-0.2, 0.2)), _garment(i), "wood", false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_cyl(n, 0.025, 1.4, Vector3(sx * (w / 2.0 - 0.05), 1.67, sz * (d / 2.0 - 0.05)), chrome)
	_b(n, Vector3(w + 0.2, 0.2, d + 0.2), Vector3(0, 2.45, 0), body, "sheet_metal", false)
	_b(n, Vector3(w + 0.21, 0.08, d + 0.21), Vector3(0, 2.4, 0), _glow("kiosk_band", c, 1.6), "sheet_metal", false)
	_solid(n, Vector3(w, 1.4, d), Vector3(0, 0.7, 0), "cabinet")


## The mall directory: a lit two-sided map pylon.
func directory(n: Node3D, w: float, d: float) -> void:
	var frame := k.flat("directory_frame", Color(0.2, 0.2, 0.22), 0.4, 0.4)
	_b(n, Vector3(w, 2.1, d), Vector3(0, 1.05, 0), frame, "sheet_metal")
	for s in [-1.0, 1.0]:
		_b(n, Vector3(w - 0.12, 1.4, 0.005), Vector3(0, 1.15, s * (d / 2.0 + 0.003)), _glow("directory_map", Color(0.9, 0.92, 0.88), 0.9), "glass", false)
		for i in 8:
			_b(n, Vector3(rng.randf_range(0.1, 0.25), rng.randf_range(0.08, 0.2), 0.004), Vector3(rng.randf_range(-0.2, 0.2) * w, rng.randf_range(0.6, 1.7), s * (d / 2.0 + 0.007)), _glow("dir_store_%d" % (i % 4), neon_cols[i % neon_cols.size()].darkened(0.2), 0.9), "glass", false)
	_b(n, Vector3(w, 0.25, d + 0.02), Vector3(0, 1.95, 0), _glow("directory_head", Color(0.95, 0.95, 0.95), 1.2), "sheet_metal", false)


## A round fountain: a stone basin, water, a jet column.
func fountain(n: Node3D, w: float, _d: float) -> void:
	var r := w / 2.0
	var stone := k.flat("fountain_stone", Color(0.8, 0.78, 0.72), 0.5)
	var basin := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.5
	cm.radial_segments = 24
	basin.mesh = cm
	basin.material_override = stone
	basin.position = Vector3(0, 0.25, 0)
	n.add_child(basin)
	var water := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = r - 0.2
	wm.bottom_radius = r - 0.2
	wm.height = 0.02
	wm.radial_segments = 24
	water.mesh = wm
	water.material_override = k.mat("fountain_water", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.35, 0.6, 0.75, 0.6)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05
		m.metallic = 0.3
		return m)
	water.position = Vector3(0, 0.51, 0)
	n.add_child(water)
	_cyl(n, r * 0.25, 0.9, Vector3(0, 0.95, 0), stone)
	_cyl(n, r * 0.5, 0.08, Vector3(0, 1.4, 0), stone)
	_cyl(n, 0.05, 1.0, Vector3(0, 1.9, 0), k.mat("water_jet", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.8, 0.9, 1.0, 0.45)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.emission_enabled = true
		m.emission = Color(0.6, 0.8, 1.0)
		m.emission_energy_multiplier = 0.4
		return m))
	_solid(n, Vector3(w * 0.85, 0.5, w * 0.85), Vector3(0, 0.25, 0), "concrete")


## A Christmas tree for center court: tiers of green cones, lit ornaments, a star.
func christmas_tree(n: Node3D, w: float, h: float) -> void:
	var green := k.flat("xmas_green", Color(0.08, 0.28, 0.12), 0.9)
	var tiers := 6
	for i in tiers:
		var t := float(i) / tiers
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.bottom_radius = w / 2.0 * (1.0 - t * 0.8)
		cm.top_radius = 0.05
		cm.height = h / tiers * 1.6
		cm.radial_segments = 16
		cone.mesh = cm
		cone.material_override = green
		cone.position = Vector3(0, 0.6 + h * t + cm.height / 2.0 - 0.2, 0)
		n.add_child(cone)
	var cols := [Color(1, 0.15, 0.1), Color(1, 0.85, 0.2), Color(0.95, 0.95, 1.0), Color(0.2, 0.5, 1.0)]
	for i in 70:
		var t := rng.randf()
		var rad := w / 2.0 * (1.0 - t * 0.8) * rng.randf_range(0.75, 0.95)
		var a := rng.randf() * TAU
		_ball(n, 0.12, 0.24, Vector3(sin(a) * rad, 0.6 + h * t, cos(a) * rad), _glow("ornament", cols[i % 4], 1.5))
	var star := _glow("xmas_star", Color(1.0, 0.9, 0.5), 3.0)
	for i in 5:
		var b := _b(n, Vector3(1.1, 0.12, 0.12), Vector3(0, h + 0.9, 0), star, "sheet_metal", false)
		b.rotation.z = TAU * i / 5.0
	# Skirt: a ring planter of red flowers round the base, wrapped presents.
	_cyl(n, w / 2.0 + 0.6, 0.5, Vector3(0, 0.25, 0), k.flat("xmas_skirt", Color(0.6, 0.06, 0.08), 0.9))
	for i in 8:
		var a := TAU * i / 8.0 + 0.2
		_b(n, Vector3(0.45, 0.35, 0.45), Vector3(sin(a) * (w / 2.0 + 1.1), 0.175, cos(a) * (w / 2.0 + 1.1)), _garment(i), "wood", false)
	_solid(n, Vector3(w + 1.2, 2.0, w + 1.2), Vector3(0, 1.0, 0), "wood")
