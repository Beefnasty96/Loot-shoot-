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
	_b(n, Vector3(w - 0.4, 0.62, 0.005), Vector3(0, 2.15, -d / 2.0 + 0.978), _glow("menu", [Color(0.95, 0.85, 0.6), Color(0.9, 0.3, 0.2), Color(0.25, 0.3, 0.6)][rng.randi() % 3], 0.9), "glass", false)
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

## A planter, and one of a dozen plants in it: palm, fig, ficus, olive, bird of paradise,
## dracaena, bamboo, snake plant, ferns, boxwood with flowers, a clipped cone, or shrubs.
## All faceted (boxes and low-sided shapes), no smooth leaves.
const PLANTS := ["palm", "fig", "shrubs", "bird_of_paradise", "dracaena", "bamboo", "boxwood", "ferns", "cone", "ficus", "snake_plant", "olive"]


func planter(n: Node3D, w: float, d: float) -> void:
	var stone := k.flat("planter_stone", Color(0.78, 0.74, 0.66), 0.7)
	_b(n, Vector3(w, 0.5, d), Vector3(0, 0.25, 0), stone, "concrete")
	_b(n, Vector3(w - 0.15, 0.04, d - 0.15), Vector3(0, 0.5, 0), k.flat("soil", Color(0.22, 0.16, 0.1), 1.0), "concrete", false)
	# Its own generator, so the planters don't shift the rest of the mall's layout.
	var pr := RandomNumberGenerator.new()
	pr.seed = rng.randi()
	plant_in(n, PLANTS[pr.randi() % PLANTS.size()], w, d, pr)


## A stone planter with a clipped hedge in it (nothing hangs over the edge).
func hedge_planter(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.5, d), Vector3(0, 0.25, 0), k.flat("planter_stone", Color(0.78, 0.74, 0.66), 0.7), "concrete")
	_b(n, Vector3(w - 0.2, 0.55, d - 0.2), Vector3(0, 0.77, 0), k.flat("hedge", Color(0.16, 0.32, 0.14), 1.0), "upholstery")


## A street tree in a square stone planter you can sit on (or get down behind).
func street_tree(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.5, d), Vector3(0, 0.25, 0), k.flat("planter_stone", Color(0.78, 0.74, 0.66), 0.7), "concrete")
	_b(n, Vector3(w - 0.2, 0.04, d - 0.2), Vector3(0, 0.5, 0), k.flat("soil", Color(0.22, 0.16, 0.1), 1.0), "concrete", false)
	var pr := RandomNumberGenerator.new()
	pr.seed = rng.randi()
	var h := pr.randf_range(2.6, 3.3)
	k.cylinder(0.11, h, n.position + Vector3(0, 0.5 + h / 2.0 - k.floor_y, 0), k.flat("fig_trunk", Color(0.45, 0.38, 0.3), 0.9), "wood")
	var leaf := k.flat("street_leaf", [Color(0.2, 0.4, 0.17), Color(0.28, 0.45, 0.16), Color(0.42, 0.44, 0.15)][pr.randi() % 3], 1.0)
	for i in 3:
		var a := TAU * i / 3.0 + pr.randf()
		var rad := pr.randf_range(0.85, 1.15)
		_ball(n, rad, rad * 1.5, Vector3(cos(a) * 0.45, 0.5 + h + pr.randf_range(-0.1, 0.5), sin(a) * 0.45), leaf)


func plant_in(n: Node3D, kind: String, w: float, d: float, pr: RandomNumberGenerator) -> void:
	var leaf := k.flat("palm_leaf", Color(0.2, 0.42, 0.18), 0.8)
	var dark := k.flat("leaf_dark", Color(0.1, 0.28, 0.12), 0.8)
	var light := k.flat("leaf_light", Color(0.42, 0.58, 0.22), 0.8)
	var blue := k.flat("leaf_blue", Color(0.3, 0.5, 0.36), 0.8)
	var bark := k.flat("fig_trunk", Color(0.45, 0.38, 0.3), 0.9)
	var top := 0.52
	match kind:
		"palm":
			# A ringed trunk, two tiers of drooping fronds, a cluster of dates.
			var h := pr.randf_range(3.5, 5.0)
			var trunk := k.flat("palm_trunk", Color(0.5, 0.4, 0.28), 0.95)
			_prism(n, 0.15, 0.11, h, Vector3(0, top + h / 2.0, 0), trunk, 6)
			for i in int(h / 0.35):
				_prism(n, 0.15, 0.15, 0.06, Vector3(0, top + 0.2 + i * 0.35, 0), k.flat("palm_ring", Color(0.4, 0.31, 0.2), 0.95), 6)
			var nf := pr.randi_range(8, 11)
			for i in nf:
				var a := TAU * i / nf + pr.randf() * 0.2
				_frond(n, Vector3(0, top + h, 0), a, 2.0, 0.4, -0.25, 0.5, leaf, 3)
			for i in 5:
				var a := TAU * (i + 0.5) / 5.0
				_frond(n, Vector3(0, top + h + 0.05, 0), a, 1.2, 0.3, -1.0, 0.2, light, 2)
			for i in 4:
				var a := TAU * i / 4.0
				_chunk(n, Vector3(0.12, 0.12, 0.12), Vector3(sin(a) * 0.16, top + h - 0.2, cos(a) * 0.16), k.flat("dates", Color(0.55, 0.35, 0.12), 0.7), a)
		"fig":
			# A trunk and a faceted round canopy of three lumps.
			var h := pr.randf_range(2.2, 3.2)
			_prism(n, 0.07, 0.05, h, Vector3(0, top + h / 2.0, 0), bark, 6)
			_gem(n, 0.85, 1.3, Vector3(0, top + h, 0), leaf)
			for i in 3:
				var a := TAU * i / 3.0 + pr.randf()
				_gem(n, 0.5, 0.7, Vector3(sin(a) * 0.55, top + h + pr.randf_range(-0.3, 0.2), cos(a) * 0.55), dark if i % 2 == 0 else leaf)
		"shrubs":
			for i in 4:
				_gem(n, pr.randf_range(0.3, 0.4), pr.randf_range(0.45, 0.6), Vector3(pr.randf_range(-w * 0.3, w * 0.3), top + 0.2, pr.randf_range(-d * 0.3, d * 0.3)), leaf if i % 2 == 0 else dark)
		"bird_of_paradise":
			# Tall paddle leaves on stalks, orange and blue flowers.
			for i in 9:
				var a := TAU * i / 9.0 + pr.randf() * 0.4
				var r := pr.randf_range(0.05, 0.2)
				var hh := pr.randf_range(1.2, 2.0)
				var base := Vector3(sin(a) * r, top, cos(a) * r)
				_stalk(n, base, a, hh, 0.25, light)
				var tip := base + Vector3(sin(a) * sin(0.25) * hh, cos(0.25) * hh, cos(a) * sin(0.25) * hh)
				_frond(n, tip, a, 0.75, 0.22, 0.7, 0.6, leaf if i % 2 == 0 else light, 2)
			for i in 3:
				var a := TAU * i / 3.0 + 0.5
				var p := Vector3(sin(a) * 0.25, top + pr.randf_range(1.0, 1.4), cos(a) * 0.25)
				_frond(n, p, a, 0.35, 0.06, 0.1, 0.0, k.flat("bop_orange", Color(1.0, 0.5, 0.08), 0.6), 1)
				_frond(n, p + Vector3(0, 0.04, 0), a + 0.3, 0.2, 0.05, 0.4, 0.0, k.flat("bop_blue", Color(0.2, 0.25, 0.75), 0.6), 1)
		"dracaena":
			# Two or three bare canes, a spiky crown on each.
			for i in pr.randi_range(2, 3):
				var h := pr.randf_range(1.0, 2.2)
				var p := Vector3(pr.randf_range(-0.25, 0.25), top, pr.randf_range(-0.25, 0.25))
				_prism(n, 0.04, 0.035, h, p + Vector3(0, h / 2.0, 0), bark, 5)
				for j in 12:
					var a := TAU * j / 12.0
					_frond(n, p + Vector3(0, h, 0), a, 0.6, 0.06, pr.randf_range(-0.2, 0.9), 0.0, light if j % 3 == 0 else leaf, 1)
		"bamboo":
			# A clump of tall jointed canes with leaf tufts.
			var green := k.flat("bamboo", Color(0.55, 0.62, 0.25), 0.6)
			var node := k.flat("bamboo_node", Color(0.42, 0.48, 0.18), 0.6)
			for i in pr.randi_range(7, 11):
				var h := pr.randf_range(2.5, 4.2)
				var p := Vector3(pr.randf_range(-w * 0.3, w * 0.3), top, pr.randf_range(-d * 0.3, d * 0.3))
				_prism(n, 0.035, 0.035, h, p + Vector3(0, h / 2.0, 0), green, 6)
				var y := 0.4
				while y < h:
					_prism(n, 0.042, 0.042, 0.03, p + Vector3(0, y, 0), node, 6)
					if y > h * 0.5:
						var a := pr.randf() * TAU
						_frond(n, p + Vector3(0, y, 0), a, 0.45, 0.07, -0.3, 0.0, leaf, 1)
						_frond(n, p + Vector3(0, y, 0), a + 2.5, 0.4, 0.07, -0.4, 0.0, light, 1)
					y += pr.randf_range(0.35, 0.5)
		"boxwood":
			# A clipped box hedge round the edge, a bed of flowers in the middle.
			var t := 0.3
			var hedge := k.flat("boxwood", Color(0.14, 0.32, 0.12), 0.95)
			for s in [-1.0, 1.0]:
				_b(n, Vector3(w - 0.2, 0.45, t), Vector3(0, top + 0.22, s * (d / 2.0 - 0.1 - t / 2.0)), hedge, "wood", false)
				_b(n, Vector3(t, 0.45, d - 0.2 - 2.0 * t), Vector3(s * (w / 2.0 - 0.1 - t / 2.0), top + 0.22, 0), hedge, "wood", false)
			var cols := [Color(0.85, 0.12, 0.15), Color(0.95, 0.85, 0.2), Color(0.9, 0.45, 0.7), Color(0.95, 0.95, 0.92)]
			var fc: Color = cols[pr.randi() % cols.size()]
			var fm := k.flat("flower_%s" % fc.to_html(), fc, 0.7)
			var span := Vector2(w - 0.3 - 2.0 * t, d - 0.3 - 2.0 * t)
			for i in 22:
				var p := Vector3(pr.randf_range(-span.x, span.x) / 2.0, top + 0.12, pr.randf_range(-span.y, span.y) / 2.0)
				_chunk(n, Vector3(0.16, 0.16, 0.16), p, dark, pr.randf() * TAU)
				_chunk(n, Vector3(0.08, 0.06, 0.08), p + Vector3(0, 0.1, 0), fm, pr.randf() * TAU)
		"ferns":
			# Low arching fronds, three or four plants.
			for i in pr.randi_range(3, 4):
				var p := Vector3(pr.randf_range(-w * 0.25, w * 0.25), top, pr.randf_range(-d * 0.25, d * 0.25))
				for j in 10:
					var a := TAU * j / 10.0 + pr.randf() * 0.3
					_frond(n, p, a, 0.65, 0.16, 0.7, 1.0, light if j % 2 == 0 else leaf, 3)
		"cone":
			# A clipped evergreen cone (a stack of shrinking octagons), maybe two.
			var cones := 1 if w < 1.6 else 2
			for c in cones:
				var x := 0.0 if cones == 1 else (c - 0.5) * w * 0.45
				var h := pr.randf_range(1.4, 2.2)
				var tiers := 6
				for i in tiers:
					var t0 := float(i) / tiers
					var r := 0.5 * (1.0 - t0) + 0.04
					_prism(n, r, r * 0.8, h / tiers, Vector3(x, top + h * (t0 + 0.5 / tiers), 0), dark if i % 2 == 0 else k.flat("boxwood", Color(0.14, 0.32, 0.12), 0.95), 8)
		"ficus":
			# Three thin trunks leaning out, a lumpy canopy over them.
			var h := pr.randf_range(2.4, 3.4)
			for i in 3:
				var a := TAU * i / 3.0
				_stalk(n, Vector3(0, top, 0), a, h, 0.12, bark, 0.05)
				for j in 2:
					_gem(n, 0.55, 0.7, Vector3(sin(a) * (h * 0.12 + 0.3 * j), top + h - 0.1 + j * 0.35, cos(a) * (h * 0.12 + 0.3 * j)), dark if (i + j) % 2 == 0 else leaf)
			_gem(n, 0.6, 0.6, Vector3(0, top + h + 0.4, 0), leaf)
		"snake_plant":
			# Stiff upright blades, banded yellow at the edges, in clumps.
			var edge := k.flat("snake_edge", Color(0.75, 0.72, 0.25), 0.7)
			for i in pr.randi_range(3, 5):
				var p := Vector3(pr.randf_range(-w * 0.3, w * 0.3), top, pr.randf_range(-d * 0.3, d * 0.3))
				for j in 7:
					var a := TAU * j / 7.0 + pr.randf()
					var hh := pr.randf_range(0.6, 1.1)
					var piv := Node3D.new()
					piv.position = p + Vector3(sin(a) * 0.05, 0, cos(a) * 0.05)
					piv.rotation = Vector3(pr.randf_range(-0.12, 0.12), a, pr.randf_range(-0.12, 0.12))
					n.add_child(piv)
					_b(piv, Vector3(0.09, hh, 0.02), Vector3(0, hh / 2.0, 0), blue, "wood", false)
					_b(piv, Vector3(0.1, hh * 0.92, 0.012), Vector3(0, hh * 0.46, 0), edge, "wood", false)
		"olive":
			# A gnarled twin trunk, a wide silvery canopy.
			var h := pr.randf_range(1.8, 2.6)
			var silver := k.flat("olive_leaf", Color(0.45, 0.52, 0.4), 0.85)
			_stalk(n, Vector3(0, top, 0), 0.0, h, 0.2, bark, 0.08)
			_stalk(n, Vector3(0, top, 0), PI, h * 0.9, 0.25, bark, 0.07)
			for i in 5:
				var a := TAU * i / 5.0 + pr.randf() * 0.5
				_gem(n, 0.5, 0.55, Vector3(sin(a) * 0.55, top + h + pr.randf_range(-0.1, 0.3), cos(a) * 0.55), silver)
			_gem(n, 0.6, 0.6, Vector3(0, top + h + 0.3, 0), silver)
		_:
			_gem(n, 0.35, 0.9, Vector3(0, top + 0.3, 0), leaf)


## A faceted cylinder (`sides` flat faces), wider at the bottom if r0 > r1.
func _prism(n: Node3D, r0: float, r1: float, h: float, pos: Vector3, m: Material, sides := 6) -> void:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = r0
	mesh.top_radius = r1
	mesh.height = h
	mesh.radial_segments = sides
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	n.add_child(mi)


## A faceted lump of leaves (a low-poly sphere: 7 sides, 4 rings).
func _gem(n: Node3D, r: float, h: float, pos: Vector3, m: Material) -> void:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = h
	sm.radial_segments = 7
	sm.rings = 4
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = pos.x * 3.0 + pos.z * 5.0
	n.add_child(mi)


## A small box turned about its vertical axis (flowers, dates, leaf clumps).
func _chunk(n: Node3D, size: Vector3, pos: Vector3, m: Material, yaw: float) -> void:
	var mi := _b(n, size, pos, m, "wood", false)
	mi.rotation.y = yaw


## A thin stem from `base` leaning out toward heading `a` by `lean` (radians), `h` long.
func _stalk(n: Node3D, base: Vector3, a: float, h: float, lean: float, m: Material, r := 0.015) -> void:
	var piv := Node3D.new()
	piv.position = base
	piv.rotation = Vector3(0, a, 0)
	n.add_child(piv)
	var tilt := Node3D.new()
	tilt.rotation.x = lean
	piv.add_child(tilt)
	_prism(tilt, r, r * 0.7, h, Vector3(0, h / 2.0, 0), m, 5)


## A leaf or frond: `segs` flat boxes from `base` heading `a`, starting `pitch` up from
## level (radians) and bending down by `droop` along its length; it narrows to the tip.
func _frond(n: Node3D, base: Vector3, a: float, length: float, width: float, pitch: float, droop: float, m: Material, segs := 2) -> void:
	var piv := Node3D.new()
	piv.position = base
	piv.rotation = Vector3(0, a, 0)
	n.add_child(piv)
	var seg_l := length / segs
	var at := Vector3.ZERO
	var ang := pitch
	for i in segs:
		var wi := width * (1.0 - 0.35 * float(i) / segs)
		var dir := Vector3(0, sin(ang), cos(ang))
		var mi := _b(piv, Vector3(wi, 0.02, seg_l + 0.02), at + dir * seg_l / 2.0, m, "wood", false)
		mi.rotation.x = -ang
		at += dir * seg_l
		ang -= droop / segs


## A mall bench (backless, with a centre arm).
func mall_bench(n: Node3D, w: float, d: float) -> void:
	var seat := k.flat("bench_wood", Color(0.55, 0.38, 0.22), 0.6)
	_b(n, Vector3(w, 0.06, d), Vector3(0, 0.45, 0), seat, "wood")
	for s in [-1.0, 0.0, 1.0]:
		_b(n, Vector3(0.06, 0.42, d - 0.05), Vector3(s * (w / 2.0 - 0.1), 0.21, 0), chrome, "steel", false)
	_b(n, Vector3(0.05, 0.18, d * 0.6), Vector3(0, 0.57, 0), chrome, "steel", false)
	_solid(n, Vector3(w, 0.5, d), Vector3(0, 0.25, 0), "wood")


## A kiosk cart in the concourse: a lit counter under a canopy, product on it.
## What a kiosk sells (`goods`): 0 knick-knacks, 1 phone cases, 2 sunglasses,
## 3 jewelry and ear piercing, 4 pretzels and lemonade, 5 calendars and posters.
const KIOSK_GOODS := 6


func kiosk_cart(n: Node3D, w: float, d: float, goods := -1) -> void:
	var c: Color = neon_cols[rng.randi() % neon_cols.size()]
	if goods < 0:
		goods = rng.randi() % KIOSK_GOODS
	var body := k.flat("kiosk_body_%s" % c.to_html(), c.darkened(0.45), 0.4)
	_b(n, Vector3(w, 0.95, d), Vector3(0, 0.475, 0), body, "cabinet")
	_b(n, Vector3(w + 0.05, 0.04, d + 0.05), Vector3(0, 0.97, 0), stone_top, "porcelain", false)
	match goods:
		1:      # phone cases: two pegboard towers of bright little cases
			for s in [-1.0, 1.0]:
				_b(n, Vector3(0.05, 0.75, d - 0.3), Vector3(s * w * 0.22, 1.37, 0), white_lam, "wood", false)
				for row in 4:
					for j in int((d - 0.4) / 0.14):
						for f in [-1.0, 1.0]:
							_b(n, Vector3(0.01, 0.13, 0.07), Vector3(s * w * 0.22 + f * 0.035, 1.1 + row * 0.17, -d / 2.0 + 0.27 + j * 0.14), _garment(row * 3 + j + int(f > 0.0)), "wood", false)
		2:      # sunglasses on a mirrored rack across the top
			_b(n, Vector3(w - 0.3, 0.5, 0.05), Vector3(0, 1.25, 0), mirror, "glass", false)
			var lens := k.flat("shade_lens", Color(0.05, 0.05, 0.06), 0.1, 0.4)
			for row in 2:
				for i in int((w - 0.4) / 0.14):
					for f in [-1.0, 1.0]:
						_b(n, Vector3(0.1, 0.04, 0.01), Vector3(-w / 2.0 + 0.28 + i * 0.14, 1.12 + row * 0.22, f * 0.035), lens, "glass", false)
		3:      # jewelry under glass, a piercing stool at one end
			_b(n, Vector3(w - 0.3, 0.3, d - 0.3), Vector3(0, 1.12, 0), _glass(), "glass", false)
			var gold := k.flat("jewel_gold", Color(1.0, 0.8, 0.35), 0.25, 0.8)
			for i in int((w - 0.4) / 0.12):
				_ball(n, 0.015, 0.03, Vector3(-w / 2.0 + 0.25 + i * 0.12, 1.0, rng.randf_range(-0.25, 0.25)), gold)
			_cyl(n, 0.2, 0.05, Vector3(w / 2.0 + 0.4, 0.7, 0), black)
			_cyl(n, 0.03, 0.68, Vector3(w / 2.0 + 0.4, 0.34, 0), chrome)
		4:      # a pretzel warmer and a lemonade dispenser
			_b(n, Vector3(w * 0.45, 0.45, d - 0.4), Vector3(-w * 0.2, 1.2, 0), _glass(), "glass", false)
			var dough := k.flat("pretzel", Color(0.6, 0.35, 0.12), 0.6)
			for i in 6:
				_b(n, Vector3(0.14, 0.03, 0.12), Vector3(-w * 0.2 - 0.25 + (i % 3) * 0.25, 1.05 + (i / 3) * 0.18, -0.1 + (i % 2) * 0.2), dough, "wood", false)
			_b(n, Vector3(0.25, 0.4, 0.25), Vector3(w * 0.25, 1.19, 0), k.flat("lemonade", Color(1.0, 0.92, 0.35), 0.1), "glass", false)
		5:      # calendars and posters in flip racks
			for i in int((w - 0.3) / 0.45):
				var rack := _b(n, Vector3(0.4, 0.55, 0.3), Vector3(-w / 2.0 + 0.4 + i * 0.45, 1.22, 0), _garment(i * 5 + 2), "wood", false)
				rack.rotation.x = -0.25
		_:      # knick-knacks under glass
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


# ------------------------------------------------------------------ more kinds of store
# Pharmacy, record store, phone store, pet store, eyeglasses, beauty, home goods,
# hats and sunglasses, formalwear and a portrait studio; the concourse's kiosks.

## The pharmacy counter at the back: a counter with a register and a pickup bag
## rack, the drug shelves behind it (rows of white and amber bottles).
func pharmacy_counter(n: Node3D, w: float, d: float) -> void:
	var front := k.flat("pharm_front", Color(0.22, 0.42, 0.62), 0.5)
	_b(n, Vector3(w, 1.05, 0.6), Vector3(0, 0.525, d / 2.0 - 0.3), front, "cabinet")
	_b(n, Vector3(w + 0.04, 0.04, 0.66), Vector3(0, 1.07, d / 2.0 - 0.3), white_lam, "wood", false)
	_b(n, Vector3(0.35, 0.25, 0.3), Vector3(-w / 2.0 + 0.4, 1.22, d / 2.0 - 0.3), black, "appliance", false)
	var white := k.flat("pill_white", Color(0.95, 0.95, 0.93), 0.5)
	var amber := k.flat("pill_amber", Color(0.75, 0.42, 0.1), 0.3)
	_b(n, Vector3(w, 2.2, 0.05), Vector3(0, 1.1, -d / 2.0 + 0.025), white_lam, "cabinet")
	for row in 6:
		var y := 0.3 + row * 0.33
		_b(n, Vector3(w, 0.02, 0.32), Vector3(0, y, -d / 2.0 + 0.2), white_lam, "wood", false)
		var count := int(w / 0.09)
		for i in count:
			if rng.randf() < 0.8:
				var h := rng.randf_range(0.1, 0.18)
				_b(n, Vector3(0.06, h, 0.06), Vector3(-w / 2.0 + w * (i + 0.5) / count, y + 0.01 + h / 2.0, -d / 2.0 + 0.2),
					white if rng.randf() < 0.6 else amber, "porcelain", false)
	_solid(n, Vector3(w, 2.2, 0.35), Vector3(0, 1.1, -d / 2.0 + 0.18), "cabinet")


## A record bin: a waist-high wooden crate with LP sleeves standing in two rows.
func record_bin(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.75, d), Vector3(0, 0.375, 0), wood, "wood")
	var rows := 2
	for row in rows:
		var z := -d / 2.0 + d * (row + 0.5) / rows
		var count := int(w / 0.035)
		for i in count:
			var x := -w / 2.0 + 0.05 + (w - 0.1) * (i + 0.5) / count
			var s := _b(n, Vector3(0.01, 0.31, 0.31), Vector3(x, 0.9, z), _garment(i * 7 + row * 3), "wood", false)
			s.rotation.z = 0.2
	_b(n, Vector3(0.02, 0.36, d), Vector3(-w / 2.0 + 0.01, 0.93, 0), wood, "wood", false)
	_b(n, Vector3(0.02, 0.36, d), Vector3(w / 2.0 - 0.01, 0.93, 0), wood, "wood", false)
	_solid(n, Vector3(w, 1.05, d), Vector3(0, 0.525, 0), "wood")


## A phone wall: a white panel with the phones lit on little stands, boxes below.
func phone_wall(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 2.3, 0.08), Vector3(0, 1.15, -d / 2.0 + 0.04), white_lam, "cabinet")
	var scr := _glow("phone_screen", Color(0.55, 0.75, 1.0), 1.2)
	for row in 3:
		var y := 0.95 + row * 0.42
		_b(n, Vector3(w - 0.1, 0.03, d - 0.08), Vector3(0, y, 0.0), white_lam, "wood", false)
		for i in int((w - 0.2) / 0.3):
			var x := -w / 2.0 + 0.25 + i * 0.3
			_b(n, Vector3(0.08, 0.16, 0.01), Vector3(x, y + 0.1, -0.02), scr, "glass", false)
			_b(n, Vector3(0.09, 0.17, 0.008), Vector3(x, y + 0.1, -0.03), black, "appliance", false)
	for i in int(w / 0.3):
		_b(n, Vector3(0.22, 0.12, 0.16), Vector3(-w / 2.0 + 0.2 + i * 0.3, 0.4, 0.0), _garment(i), "wood", false)
	_b(n, Vector3(w, 0.03, d - 0.08), Vector3(0, 0.33, 0.0), white_lam, "wood", false)
	_solid(n, Vector3(w, 2.3, d), Vector3(0, 1.15, 0), "cabinet")


## Puppy and kitten pens: a row of low glass-fronted pens with bedding, a pup or
## two curled up in each.
func pet_pens(n: Node3D, w: float, d: float) -> void:
	var pens := maxi(1, int(w / 0.9))
	var pw := w / pens
	var bedding := k.flat("pen_bedding", Color(0.8, 0.7, 0.5), 0.95)
	var coats := [Color(0.55, 0.38, 0.22), Color(0.9, 0.85, 0.75), Color(0.15, 0.13, 0.12), Color(0.7, 0.5, 0.3), Color(0.5, 0.5, 0.52)]
	_b(n, Vector3(w, 0.6, d), Vector3(0, 0.3, 0), white_lam, "cabinet")
	for i in pens:
		var x := -w / 2.0 + (i + 0.5) * pw
		_b(n, Vector3(pw - 0.06, 0.04, d - 0.06), Vector3(x, 0.62, 0), bedding, "wood", false)
		_b(n, Vector3(0.03, 0.55, d), Vector3(-w / 2.0 + i * pw, 0.9, 0), white_lam, "wood", false)
		for j in rng.randi_range(1, 2):
			var c: Color = coats[rng.randi() % coats.size()]
			var coat := k.flat("pup_%s" % c.to_html(), c, 0.95)
			var px := x + rng.randf_range(-pw * 0.25, pw * 0.25)
			var pz := rng.randf_range(-d * 0.2, d * 0.2)
			_b(n, Vector3(0.22, 0.1, 0.12), Vector3(px, 0.69, pz), coat, "upholstery", false)
			_ball(n, 0.06, 0.11, Vector3(px + 0.12, 0.72, pz), coat)
	_b(n, Vector3(0.03, 0.55, d), Vector3(w / 2.0, 0.9, 0), white_lam, "wood", false)
	_b(n, Vector3(w, 0.55, 0.02), Vector3(0, 0.9, d / 2.0 - 0.01), _glass(), "glass", false)
	_solid(n, Vector3(w, 1.2, d), Vector3(0, 0.6, 0), "glass")


## Eyeglass frames on a lit wall: rows of glass shelves, a pair every few inches.
func frame_wall(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 2.2, 0.05), Vector3(0, 1.1, -d / 2.0 + 0.025), wood, "cabinet")
	_b(n, Vector3(w - 0.1, 1.5, 0.01), Vector3(0, 1.3, -d / 2.0 + 0.055), _glow("frame_light", Color(1.0, 0.97, 0.9), 0.6), "glass", false)
	var frame_cols := [Color(0.08, 0.08, 0.08), Color(0.45, 0.25, 0.12), Color(0.8, 0.7, 0.45), Color(0.35, 0.1, 0.12), Color(0.2, 0.25, 0.45)]
	for row in 6:
		var y := 0.65 + row * 0.24
		_b(n, Vector3(w - 0.1, 0.012, 0.16), Vector3(0, y, -d / 2.0 + 0.14), _glass(), "glass", false)
		for i in int((w - 0.2) / 0.2):
			var c: Color = frame_cols[(i + row) % frame_cols.size()]
			var fm := k.flat("eyeframe_%d" % ((i + row) % frame_cols.size()), c, 0.3)
			var x := -w / 2.0 + 0.2 + i * 0.2
			for s in [-1.0, 1.0]:
				_b(n, Vector3(0.05, 0.035, 0.008), Vector3(x + s * 0.03, y + 0.035, -d / 2.0 + 0.16), fm, "glass", false)
	_b(n, Vector3(w, 0.6, d), Vector3(0, 0.3, 0), wood, "cabinet")
	_solid(n, Vector3(w, 2.2, d), Vector3(0, 1.1, 0), "cabinet")


## A beauty wall: a white backlit panel, rows of lipsticks, bottles and compacts in
## every colour, a mirror strip at eye height.
func cosmetics_wall(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 2.3, 0.05), Vector3(0, 1.15, -d / 2.0 + 0.025), white_lam, "cabinet")
	_b(n, Vector3(w - 0.1, 0.35, 0.01), Vector3(0, 1.55, -d / 2.0 + 0.055), mirror, "glass", false)
	var tones := [Color(0.75, 0.1, 0.2), Color(0.9, 0.55, 0.6), Color(0.85, 0.65, 0.5), Color(0.3, 0.15, 0.25), Color(0.95, 0.9, 0.8), Color(0.55, 0.3, 0.2)]
	for row in 5:
		if row == 3:
			continue
		var y := 0.55 + row * 0.3
		_b(n, Vector3(w - 0.06, 0.02, d - 0.06), Vector3(0, y, 0), white_lam, "wood", false)
		for i in int(w / 0.09):
			var c: Color = tones[(i * 5 + row) % tones.size()]
			var h := rng.randf_range(0.06, 0.16)
			_b(n, Vector3(0.04, h, 0.04), Vector3(-w / 2.0 + 0.06 + i * 0.09, y + 0.01 + h / 2.0, rng.randf_range(-0.08, 0.08)),
				k.flat("cosmetic_%d" % ((i * 5 + row) % tones.size()), c, 0.25), "porcelain", false)
	_b(n, Vector3(w - 0.1, 0.03, 0.03), Vector3(0, 2.2, -d / 2.0 + 0.08), _glow("cosmetic_strip", Color(1.0, 0.95, 0.95), 1.6), "glass", false)
	_b(n, Vector3(w, 0.5, d), Vector3(0, 0.25, 0), white_lam, "cabinet")
	_solid(n, Vector3(w, 2.3, d), Vector3(0, 1.15, 0), "cabinet")


## A home goods table: a rug, a lamp, vases, candles in jars, folded throws.
func home_display(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.74, d), Vector3(0, 0.37, 0), wood, "wood")
	var jar := k.flat("candle_jar", Color(0.92, 0.88, 0.8), 0.4)
	var wax := [Color(0.85, 0.75, 0.55), Color(0.6, 0.75, 0.65), Color(0.75, 0.55, 0.6), Color(0.95, 0.95, 0.92)]
	for i in int(w / 0.2):
		var x := -w / 2.0 + 0.15 + i * 0.2
		if i % 4 == 0:
			_cyl(n, 0.05, 0.28, Vector3(x, 0.88, -d * 0.2), k.flat("vase_%d" % (i % 3), [Color(0.2, 0.35, 0.5), Color(0.75, 0.72, 0.68), Color(0.6, 0.35, 0.2)][i % 3], 0.3))
		else:
			_cyl(n, 0.045, 0.1, Vector3(x, 0.79, rng.randf_range(-d * 0.3, d * 0.3)), k.flat("wax_%d" % (i % 4), wax[i % 4], 0.6))
			_cyl(n, 0.05, 0.02, Vector3(x, 0.75, rng.randf_range(-d * 0.3, d * 0.3)), jar)
	# A lamp at one end.
	_cyl(n, 0.07, 0.04, Vector3(w / 2.0 - 0.2, 0.76, d * 0.2), metal)
	_cyl(n, 0.012, 0.35, Vector3(w / 2.0 - 0.2, 0.95, d * 0.2), metal)
	_cyl(n, 0.13, 0.18, Vector3(w / 2.0 - 0.2, 1.17, d * 0.2), _glow("lamp_shade", Color(1.0, 0.92, 0.75), 0.8))
	_b(n, Vector3(0.4, 0.08, 0.3), Vector3(-w / 2.0 + 0.3, 0.78, d * 0.25), _garment(rng.randi()), "upholstery", false)
	_solid(n, Vector3(w, 0.8, d), Vector3(0, 0.4, 0), "wood")


## A slatwall of caps: a grid of hooks, a cap on each (crown and brim).
func hat_wall(n: Node3D, w: float, d: float) -> void:
	var slat := k.flat("slatwall", Color(0.78, 0.76, 0.72), 0.6)
	_b(n, Vector3(w, 2.3, 0.05), Vector3(0, 1.15, -d / 2.0 + 0.025), slat, "cabinet")
	for row in 5:
		var y := 0.7 + row * 0.32
		for i in int((w - 0.2) / 0.28):
			var x := -w / 2.0 + 0.24 + i * 0.28
			var cm := _garment(i * 3 + row * 5)
			_ball(n, 0.1, 0.12, Vector3(x, y, -d / 2.0 + 0.14), cm)
			_b(n, Vector3(0.16, 0.012, 0.1), Vector3(x, y - 0.02, -d / 2.0 + 0.26), cm, "upholstery", false)
	_solid(n, Vector3(w, 2.3, d), Vector3(0, 1.15, 0), "upholstery")


## A sunglasses spinner: a four-sided tower that turns, pairs on every face, a
## mirror on top.
func sunglass_spinner(n: Node3D, w: float, _d: float) -> void:
	var post := w * 0.35
	_cyl(n, w / 2.0, 0.05, Vector3(0, 0.025, 0), chrome)
	_b(n, Vector3(post, 1.5, post), Vector3(0, 0.85, 0), white_lam, "cabinet", false)
	_b(n, Vector3(post * 0.9, 0.2, 0.01), Vector3(0, 1.75, post / 2.0 + 0.005), mirror, "glass", false)
	var lens := k.flat("shade_lens", Color(0.05, 0.05, 0.06), 0.1, 0.4)
	for face in 4:
		var a := face * PI / 2.0
		for row in 6:
			for s in [-1.0, 1.0]:
				var p := Vector3(s * 0.03, 0.3 + row * 0.22, post / 2.0 + 0.015).rotated(Vector3.UP, a)
				var g := _b(n, Vector3(0.05, 0.035, 0.01), p, lens, "glass", false)
				g.rotation.y = a
	_solid(n, Vector3(post + 0.06, 1.9, post + 0.06), Vector3(0, 0.95, 0), "cabinet")


## A white gown on a dress form, a wide skirt to the floor (bridal shops).
func gown_form(n: Node3D, w: float, _d: float) -> void:
	var gown := k.flat("gown_white", [Color(0.97, 0.96, 0.93), Color(0.95, 0.9, 0.82), Color(0.92, 0.92, 0.95)][rng.randi() % 3], 0.85)
	var form := k.flat("dress_form", Color(0.85, 0.8, 0.72), 0.7)
	for i in 4:
		var t := float(i) / 4.0
		_cyl(n, (w / 2.0) * (1.0 - t * 0.6), 0.26, Vector3(0, 0.13 + i * 0.24, 0), gown)
	_b(n, Vector3(0.3, 0.45, 0.2), Vector3(0, 1.25, 0), gown, "upholstery", false)
	_cyl(n, 0.04, 0.12, Vector3(0, 1.54, 0), form)
	_ball(n, 0.06, 0.1, Vector3(0, 1.63, 0), form)
	_solid(n, Vector3(w * 0.8, 1.65, w * 0.8), Vector3(0, 0.825, 0), "upholstery")


## A fitting platform: a round step with a three-way mirror behind it.
func mirror_platform(n: Node3D, w: float, d: float) -> void:
	var carpet := k.flat("platform_carpet", Color(0.55, 0.45, 0.5), 0.95)
	_cyl(n, minf(w, d) * 0.35, 0.18, Vector3(0, 0.09, d * 0.1), carpet)
	for i in 3:
		var a := (i - 1) * 0.6
		var m := _b(n, Vector3(0.7, 1.9, 0.04), Vector3(sin(a) * 0.62, 1.05, -d / 2.0 + 0.2 + (1.0 - cos(a)) * 0.6), mirror, "glass")
		m.rotation.y = -a
	_solid(n, Vector3(minf(w, d) * 0.7, 0.2, minf(w, d) * 0.7), Vector3(0, 0.1, d * 0.1), "wood")


## A portrait backdrop: a paper roll on two stands, swept down onto the floor, a
## stool in front.
func photo_backdrop(n: Node3D, w: float, d: float) -> void:
	var paper := k.flat("backdrop_paper", [Color(0.55, 0.62, 0.7), Color(0.85, 0.85, 0.85), Color(0.25, 0.25, 0.28)][rng.randi() % 3], 0.95)
	for s in [-1.0, 1.0]:
		_cyl(n, 0.02, 2.4, Vector3(s * (w / 2.0 - 0.05), 1.2, -d / 2.0 + 0.1), black)
	_cyl(n, 0.06, w - 0.1, Vector3(0, 2.35, -d / 2.0 + 0.1), paper)
	_b(n, Vector3(w - 0.2, 2.3, 0.01), Vector3(0, 1.2, -d / 2.0 + 0.15), paper, "upholstery", false)
	var sweep := _b(n, Vector3(w - 0.2, 0.01, d * 0.6), Vector3(0, 0.01, -d / 2.0 + 0.15 + d * 0.3), paper, "upholstery", false)
	sweep.position.y = 0.006
	_cyl(n, 0.18, 0.04, Vector3(0, 0.62, d * 0.05), black)
	_cyl(n, 0.02, 0.6, Vector3(0, 0.3, d * 0.05), chrome)
	_solid(n, Vector3(w, 2.4, 0.2), Vector3(0, 1.2, -d / 2.0 + 0.1), "upholstery")


## A softbox on a light stand: three legs, a pole, a glowing box head.
func softbox(n: Node3D, _w: float, _d: float) -> void:
	for i in 3:
		var a := TAU * i / 3.0
		var leg := _b(n, Vector3(0.02, 0.02, 0.45), Vector3(sin(a) * 0.2, 0.15, cos(a) * 0.2), black, "steel", false)
		leg.rotation.y = a
		leg.rotation.x = 0.6
	_cyl(n, 0.015, 1.7, Vector3(0, 1.0, 0), black)
	_b(n, Vector3(0.6, 0.6, 0.35), Vector3(0, 1.85, 0.05), black, "upholstery", false)
	_b(n, Vector3(0.56, 0.56, 0.01), Vector3(0, 1.85, 0.23), _glow("softbox_face", Color(1.0, 0.98, 0.94), 1.4), "glass", false)
	_solid(n, Vector3(0.6, 2.1, 0.6), Vector3(0, 1.05, 0), "steel")


## A massage chair: a padded recliner in a plastic shell (a kiosk in the concourse).
func massage_chair(n: Node3D, w: float, d: float) -> void:
	var shell := k.flat("massage_shell", [Color(0.15, 0.15, 0.17), Color(0.6, 0.45, 0.3), Color(0.85, 0.85, 0.83)][rng.randi() % 3], 0.4)
	var pad := k.flat("massage_pad", Color(0.12, 0.1, 0.1), 0.8)
	_b(n, Vector3(w, 0.45, d * 0.75), Vector3(0, 0.225, d * 0.1), shell, "upholstery")
	_b(n, Vector3(w * 0.7, 0.12, d * 0.6), Vector3(0, 0.5, d * 0.1), pad, "upholstery", false)
	var back := _b(n, Vector3(w * 0.8, 0.95, 0.25), Vector3(0, 0.9, -d / 2.0 + 0.2), shell, "upholstery", false)
	back.rotation.x = -0.25
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.14, 0.3, d * 0.6), Vector3(s * (w / 2.0 - 0.07), 0.6, d * 0.1), shell, "upholstery", false)
	var leg := _b(n, Vector3(w * 0.5, 0.35, 0.12), Vector3(0, 0.25, d / 2.0 - 0.05), pad, "upholstery", false)
	leg.rotation.x = 0.4
	_solid(n, Vector3(w, 1.3, d), Vector3(0, 0.65, 0), "upholstery")


## A store aisle shelf (gondola): double-sided, 54 in tall, stocked both faces,
## a sign panel along the top. `palette` picks the product colours.
func gondola(n: Node3D, w: float, d: float, palette := -1) -> void:
	var base := palette if palette >= 0 else rng.randi() % 8
	_b(n, Vector3(w, 1.4, 0.06), Vector3(0, 0.7, 0), white_lam, "cabinet")
	_b(n, Vector3(w, 0.12, d), Vector3(0, 0.06, 0), white_lam, "cabinet", false)
	for f in [-1.0, 1.0]:
		for row in 4:
			var y := 0.15 + row * 0.32
			_b(n, Vector3(w, 0.02, d / 2.0 - 0.04), Vector3(0, y, f * d / 4.0), white_lam, "wood", false)
			var items := int(w / 0.16)
			for i in items:
				if rng.randf() < 0.85:
					var h := rng.randf_range(0.12, 0.24)
					_b(n, Vector3(0.12, h, d / 2.0 - 0.12), Vector3(-w / 2.0 + w * (i + 0.5) / items, y + 0.01 + h / 2.0, f * d / 4.0),
						_garment(base + (i + row * 2 + int(f > 0.0)) % 4), "wood", false)
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.04, 1.45, d), Vector3(s * (w / 2.0 - 0.02), 0.725, 0), white_lam, "cabinet", false)
	_solid(n, Vector3(w, 1.4, d), Vector3(0, 0.7, 0), "cabinet")
