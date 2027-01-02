class_name DeptFurniture
extends MallFurniture
## Department store fixtures, built like the mall's (each piece centred on its node, back
## against the wall at -Z, front toward +Z): cosmetics counters and islands, fragrance
## tables, lit handbag cubbies, two-tier wall rails, four-way racks, shirt cubbies, tie
## tables, shoe tables, mannequin platforms, show windows, furniture room sets, made-up
## beds, lamp, china and cookware tables, rug piles, luggage, a wall of televisions, rows
## of appliances, toy bins; and behind the scenes: pallet racking, rolling racks, cartons
## on pallets, the dock door, the security desk and its monitors, fitting-room stalls.
## Sizes: counters 38-42 in, wall rails at 84 and 42 in, four-way racks 48-72 in, fitting
## stalls 4 x 4 ft 6 in, pallets 40 x 48 in, a dock door 8 x 9 ft.


var cream: Material
var stock_steel: Material
var carton: Material


func _init(kit: LevelKit, r: RandomNumberGenerator) -> void:
	super(kit, r)
	brass = k.flat("dept_brass", Color(0.78, 0.62, 0.32), 0.3, 0.8)
	cream = k.flat("dept_cream", Color(0.93, 0.9, 0.83), 0.45)
	stock_steel = k.flat("dept_rack", Color(0.25, 0.33, 0.5), 0.5, 0.4)
	carton = k.flat("dept_carton", Color(0.66, 0.51, 0.34), 0.95)


## Another piece built on this one's node, moved and turned.
func _part(n: Node3D, fn: String, at: Vector3, yaw: float, args: Array) -> void:
	var c := Node3D.new()
	c.position = at
	c.rotation_degrees.y = yaw
	n.add_child(c)
	var a: Array = [c]
	a.append_array(args)
	callv(fn, a)


func _tint(name: String, cols: Array, rough := 0.6) -> Material:
	var i := rng.randi() % cols.size()
	return k.flat("dept_%s_%d" % [name, i], cols[i], rough)


# ------------------------------------------------------------------ the ground floor

## A cosmetics counter: a glass-topped case lit from inside, testers and a mirror on it.
func cosmetics_counter(n: Node3D, w: float, d: float) -> void:
	var face := _tint("counter", [Color(0.95, 0.95, 0.94), Color(0.08, 0.08, 0.09), Color(0.9, 0.82, 0.78)], 0.25)
	_b(n, Vector3(w, 0.62, d), Vector3(0, 0.31, 0), face, "cabinet", false)
	_b(n, Vector3(w - 0.06, 0.3, d - 0.06), Vector3(0, 0.77, 0), _glass(), "glass", false)
	_b(n, Vector3(w - 0.1, 0.02, d - 0.12), Vector3(0, 0.63, 0), _glow("case_light", Color(1.0, 0.95, 0.85), 1.5), "glass", false)
	_b(n, Vector3(w + 0.02, 0.03, d + 0.02), Vector3(0, 0.94, 0), _glass(), "glass", false)
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.04, 0.32, d), Vector3(s * (w / 2.0 - 0.02), 0.78, 0), brass, "steel", false)
	var pinks := [Color(0.8, 0.25, 0.35), Color(0.85, 0.65, 0.5), Color(0.15, 0.12, 0.15), Color(0.9, 0.75, 0.8)]
	for i in int(w / 0.16):
		var x := -w / 2.0 + 0.12 + i * 0.16
		if absf(x - w * 0.2) < 0.2:
			continue
		_b(n, Vector3(0.05, rng.randf_range(0.07, 0.16), 0.05), Vector3(x, 1.01, rng.randf_range(-0.12, 0.16)), k.flat("dept_tester_%d" % (i % 4), pinks[i % 4], 0.3), "glass", false)
	_b(n, Vector3(0.3, 0.38, 0.02), Vector3(w * 0.2, 1.16, -0.05), mirror, "glass", false)
	_b(n, Vector3(0.34, 0.42, 0.015), Vector3(w * 0.2, 1.16, -0.07), brass, "steel", false)
	_solid(n, Vector3(w, 0.96, d), Vector3(0, 0.48, 0), "cabinet")


## A brand's island: counters round all four sides of a lit column.
func cosmetics_island(n: Node3D, w: float, d: float) -> void:
	_part(n, "cosmetics_counter", Vector3(0, 0, d / 2.0 - 0.28), 0.0, [w, 0.56])
	_part(n, "cosmetics_counter", Vector3(0, 0, -d / 2.0 + 0.28), 180.0, [w, 0.56])
	for s in [-1.0, 1.0]:
		_part(n, "cosmetics_counter", Vector3(s * (w / 2.0 - 0.28), 0, 0), s * 90.0, [d - 1.14, 0.56])
	_b(n, Vector3(0.7, 2.3, 0.7), Vector3(0, 1.15, 0), cream, "cabinet")
	var ad := _glow("dept_ad_%d" % (rng.randi() % 3), [Color(0.95, 0.75, 0.75), Color(0.85, 0.85, 0.95), Color(0.95, 0.88, 0.7)][rng.randi() % 3], 0.9)
	for i in 4:
		var a := i * PI / 2.0
		var p := _b(n, Vector3(0.56, 1.0, 0.02), Vector3(sin(a) * 0.36, 1.65, cos(a) * 0.36), ad, "glass", false)
		p.rotation.y = a
	_b(n, Vector3(0.84, 0.08, 0.84), Vector3(0, 2.32, 0), brass, "steel", false)


## Fragrance: a round tiered table of bottles.
func perfume_table(n: Node3D, w: float, _d: float) -> void:
	var r := w / 2.0
	_cyl(n, r, 0.05, Vector3(0, 0.86, 0), cream)
	_cyl(n, r * 0.55, 0.84, Vector3(0, 0.42, 0), cream)
	_cyl(n, r * 0.55, 0.16, Vector3(0, 0.96, 0), brass)
	var cols := [Color(0.95, 0.8, 0.5, 1), Color(0.9, 0.6, 0.65), Color(0.6, 0.75, 0.9), Color(0.7, 0.85, 0.7)]
	for ring in [[r * 0.8, 12, 0.89], [r * 0.38, 7, 1.04]]:
		for i in ring[1]:
			var a: float = TAU * i / float(ring[1])
			var h := rng.randf_range(0.09, 0.17)
			_b(n, Vector3(0.06, h, 0.04), Vector3(sin(a) * ring[0], ring[2] + h / 2.0, cos(a) * ring[0]), k.flat("dept_scent_%d" % (i % 4), cols[i % 4], 0.1, 0.2), "glass", false)
	_solid(n, Vector3(w * 0.85, 0.95, w * 0.85), Vector3(0, 0.475, 0), "cabinet")


## Lit cubbies with a handbag in each.
func handbag_wall(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 2.3, 0.04), Vector3(0, 1.15, -d / 2.0 + 0.02), cream, "cabinet", false)
	var cols := maxi(2, int(w / 0.5))
	for i in cols + 1:
		_b(n, Vector3(0.03, 2.3, d), Vector3(-w / 2.0 + w * i / cols, 1.15, 0), wood, "wood", false)
	var skins := [Color(0.45, 0.25, 0.14), Color(0.1, 0.1, 0.11), Color(0.7, 0.15, 0.18), Color(0.82, 0.7, 0.52), Color(0.2, 0.28, 0.42)]
	for row in 5:
		var y := 0.1 + row * 0.44
		_b(n, Vector3(w, 0.03, d), Vector3(0, y, 0), wood, "wood", false)
		if row > 1:
			_b(n, Vector3(w - 0.06, 0.012, 0.03), Vector3(0, y - 0.02, d / 2.0 - 0.05), _glow("case_light", Color(1.0, 0.95, 0.85), 1.5), "glass", false)
		for c in cols:
			var x := -w / 2.0 + w * (c + 0.5) / cols
			var m := k.flat("dept_bag_%d" % ((c + row * 2) % 5), skins[(c + row * 2) % 5], 0.5)
			_b(n, Vector3(0.28, 0.2, 0.12), Vector3(x, y + 0.115, 0.02), m, "upholstery", false)
			_b(n, Vector3(0.16, 0.02, 0.02), Vector3(x, y + 0.3, 0.02), m, "upholstery", false)
			for s in [-1.0, 1.0]:
				_b(n, Vector3(0.015, 0.1, 0.02), Vector3(x + s * 0.08, y + 0.26, 0.02), m, "upholstery", false)
	_b(n, Vector3(w + 0.04, 0.1, d + 0.02), Vector3(0, 2.34, 0), cream, "cabinet", false)
	_solid(n, Vector3(w, 2.3, d), Vector3(0, 1.15, 0), "cabinet")


## Scarves, ties or gloves laid out in rows on a low table.
func tie_table(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.72, d), Vector3(0, 0.36, 0), wood, "cabinet")
	_b(n, Vector3(w + 0.04, 0.04, d + 0.04), Vector3(0, 0.74, 0), wood2, "wood", false)
	var base := rng.randi() % 8
	for i in int(w / 0.12):
		for j in 2:
			_b(n, Vector3(0.08, 0.03, d * 0.38), Vector3(-w / 2.0 + 0.1 + i * 0.12, 0.775, (j - 0.5) * d * 0.46), _garment(base + i * 3 + j), "upholstery", false)


## Folded shirts in wooden cubbies, a rail under them.
func shirt_wall(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 2.3, 0.04), Vector3(0, 1.15, -d / 2.0 + 0.02), wood, "cabinet", false)
	var cols := maxi(2, int(w / 0.4))
	for i in cols + 1:
		_b(n, Vector3(0.025, 1.15, d), Vector3(-w / 2.0 + w * i / cols, 1.72, 0), wood, "wood", false)
	var base := rng.randi() % 8
	for row in 4:
		var y := 1.16 + row * 0.28
		_b(n, Vector3(w, 0.025, d), Vector3(0, y, 0), wood, "wood", false)
		for c in cols:
			if rng.randf() < 0.9:
				var h := rng.randf_range(0.1, 0.2)
				_b(n, Vector3(w / cols - 0.1, h, d * 0.8), Vector3(-w / 2.0 + w * (c + 0.5) / cols, y + 0.015 + h / 2.0, 0), _garment(base + c + row), "upholstery", false)
	_b(n, Vector3(w, 0.025, d), Vector3(0, 2.3, 0), wood, "wood", false)
	_hang_row(n, w, 1.05, 0.7, d, base)
	_solid(n, Vector3(w, 2.3, d), Vector3(0, 1.15, 0), "cabinet")


## Clothes on hangers along a rail at height y, `drop` long.
func _hang_row(n: Node3D, w: float, y: float, drop: float, d: float, base: int) -> void:
	_b(n, Vector3(w, 0.025, 0.025), Vector3(0, y, 0), chrome, "steel", false)
	var count := int(w / 0.09)
	for i in count:
		_b(n, Vector3(0.045, drop - rng.randf() * 0.12, d * 0.8), Vector3(-w / 2.0 + w * (i + 0.5) / count, y - 0.05 - drop / 2.0, 0), _garment(base + i / 5), "upholstery", false)


## Two rails on the wall, one over the other, under a lit valance.
func wall_rail(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 2.45, 0.04), Vector3(0, 1.225, -d / 2.0 + 0.02), cream, "drywall", false)
	var base := rng.randi() % 8
	_hang_row(n, w - 0.1, 2.1, 0.9, d, base)
	_hang_row(n, w - 0.1, 1.05, 0.9, d, base + 3)
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.04, 2.45, d), Vector3(s * (w / 2.0 - 0.02), 1.225, 0), cream, "wood", false)
	_b(n, Vector3(w, 0.18, 0.05), Vector3(0, 2.4, d / 2.0 - 0.03), cream, "wood", false)
	_b(n, Vector3(w - 0.1, 0.02, 0.06), Vector3(0, 2.3, d / 2.0 - 0.1), _glow("case_light", Color(1.0, 0.95, 0.85), 1.5), "glass", false)
	_solid(n, Vector3(w, 2.2, d), Vector3(0, 1.1, 0), "upholstery")


## A four-way rack: an arm of clothes out each side, each at its own height.
func four_way(n: Node3D, w: float, _d: float) -> void:
	_b(n, Vector3(0.06, 1.5, 0.06), Vector3(0, 0.75, 0), chrome, "steel", false)
	var base := rng.randi() % 8
	for i in 4:
		var a := i * PI / 2.0
		var y := 1.25 + 0.14 * (i % 2)
		var dir := Vector3(sin(a), 0, cos(a))
		var foot := _b(n, Vector3(0.05, 0.03, w / 2.0), dir * w / 4.0 + Vector3(0, 0.015, 0), chrome, "steel", false)
		foot.rotation.y = a
		var arm := _b(n, Vector3(0.03, 0.03, w / 2.0 - 0.05), dir * w / 4.0 + Vector3(0, y, 0), chrome, "steel", false)
		arm.rotation.y = a
		for j in 5:
			var g := _b(n, Vector3(0.42, 0.72, 0.045), dir * (0.14 + j * (w / 2.0 - 0.2) / 5.0) + Vector3(0, y - 0.4, 0), _garment(base + i), "upholstery", false)
			g.rotation.y = a
	_solid(n, Vector3(w * 0.75, 1.35, w * 0.75), Vector3(0, 0.675, 0), "upholstery")


## Shoes on a two-tier table, one of each.
func shoe_table(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.05, d), Vector3(0, 0.55, 0), wood, "wood", false)
	_b(n, Vector3(w * 0.7, 0.05, d * 0.5), Vector3(0, 0.85, 0), wood, "wood", false)
	_b(n, Vector3(w * 0.6, 0.85, d * 0.35), Vector3(0, 0.42, 0), cream, "cabinet", false)
	var base := rng.randi() % 8
	for i in int(w / 0.22):
		for s in [-1.0, 1.0]:
			_shoe(n, Vector3(-w / 2.0 + 0.14 + i * 0.22, 0.575, s * d * 0.37), _garment(base + i + int(s)))
	for i in int(w * 0.7 / 0.22):
		_shoe(n, Vector3(-w * 0.35 + 0.12 + i * 0.22, 0.875, 0), _garment(base + i * 3))
	_solid(n, Vector3(w, 0.95, d), Vector3(0, 0.475, 0), "cabinet")


func _shoe(n: Node3D, at: Vector3, m: Material) -> void:
	_b(n, Vector3(0.09, 0.05, 0.25), at + Vector3(0, 0.025, 0), m, "upholstery", false)
	_b(n, Vector3(0.085, 0.07, 0.11), at + Vector3(0, 0.08, -0.06), m, "upholstery", false)


## Somewhere to sit and try them on: a row of low chairs.
func shoe_seats(n: Node3D, w: float, d: float) -> void:
	var cloth := _tint("seat", [Color(0.35, 0.2, 0.25), Color(0.3, 0.32, 0.36), Color(0.62, 0.55, 0.45)], 0.95)
	var c := maxi(1, int(w / 0.62))
	for i in c:
		var x := -w / 2.0 + w * (i + 0.5) / c
		_b(n, Vector3(0.54, 0.16, d * 0.8), Vector3(x, 0.38, 0.03), cloth, "upholstery", false)
		_b(n, Vector3(0.54, 0.45, 0.12), Vector3(x, 0.66, -d / 2.0 + 0.07), cloth, "upholstery", false)
		for s in [-1.0, 1.0]:
			_b(n, Vector3(0.04, 0.3, d * 0.7), Vector3(x + s * 0.24, 0.15, 0.03), chrome, "steel", false)
	_solid(n, Vector3(w, 0.8, d), Vector3(0, 0.4, 0), "upholstery")


## Three mannequins on a low platform by the aisle.
func mannequin_group(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.18, d), Vector3(0, 0.09, 0), cream, "cabinet")
	for i in 3:
		_part(n, "mannequin", Vector3((i - 1) * w * 0.32, 0.18, (0.12 if i == 1 else -0.1) * d), rng.randf_range(-25, 25), [0.5, 0.5])


## A show window: dressed mannequins on a raised floor facing the glass (-Z), a panel
## behind them that closes the window off from the store.
func window_display(n: Node3D, w: float, d: float, festive := false) -> void:
	_b(n, Vector3(w, 0.35, d), Vector3(0, 0.175, 0), wood, "cabinet")
	var back := k.flat("dept_window_%d" % (rng.randi() % 5), [Color(0.75, 0.2, 0.22), Color(0.2, 0.35, 0.45), Color(0.88, 0.84, 0.74), Color(0.3, 0.45, 0.35), Color(0.85, 0.65, 0.3)][rng.randi() % 5], 0.9)
	_b(n, Vector3(w, 2.35, 0.06), Vector3(0, 1.5, d / 2.0 - 0.03), back, "drywall")
	var two := w > 1.9
	for i in (2 if two else 1):
		_part(n, "mannequin", Vector3((i - 0.5) * w * 0.45 if two else -w * 0.15, 0.35, 0.0), 180.0 + rng.randf_range(-30, 30), [0.5, 0.5])
	if festive:
		for i in 4:
			var s := rng.randf_range(0.2, 0.36)
			_b(n, Vector3(s, s, s), Vector3(-w * 0.4 + w * 0.8 * i / 3.0, 0.35 + s / 2.0, -d * 0.22), _garment([3, 5, 0, 4][i]), "wood", false)
	else:
		_b(n, Vector3(0.4, 0.5, 0.4), Vector3(0, 0.6, 0.15), cream, "wood", false)
		_b(n, Vector3(0.25, 0.2, 0.14), Vector3(0, 0.95, 0.1), _garment(rng.randi()), "upholstery", false)
	_b(n, Vector3(w - 0.2, 0.04, 0.08), Vector3(0, 2.62, -d / 2.0 + 0.2), _glow("case_light", Color(1.0, 0.95, 0.85), 1.5), "glass", false)


## The service desk: a long counter, gift wrap on rolls behind it.
func service_desk(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.05, 0.6), Vector3(0, 0.525, d / 2.0 - 0.3), wood, "cabinet")
	_b(n, Vector3(w + 0.04, 0.04, 0.66), Vector3(0, 1.07, d / 2.0 - 0.3), stone_top, "porcelain", false)
	for s in [-0.3, 0.3]:
		_monitor(n, Vector3(w * s, 1.09, d / 2.0 - 0.35), 180.0)
	_b(n, Vector3(w, 0.9, 0.45), Vector3(0, 0.45, -d / 2.0 + 0.23), white_lam, "cabinet")
	for i in int(w / 0.3):
		var p := _b(n, Vector3(0.22, 0.1, 0.1), Vector3(-w / 2.0 + 0.2 + i * 0.3, 1.0 + 0.12 * (i % 2), -d / 2.0 + 0.2), _garment(i * 3 + 1), "wood", false)
		p.rotation.y = 0.0


# ------------------------------------------------------------------ home floors

## A living room set out on a rug: sofa, armchair, coffee table, lamp.
func living_set(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w - 0.2, 0.012, d - 0.2), Vector3(0, 0.03, 0), _tint("rug", [Color(0.5, 0.2, 0.2), Color(0.3, 0.35, 0.45), Color(0.7, 0.64, 0.5), Color(0.28, 0.36, 0.3)], 0.98), "upholstery", false)
	_part(n, "sofa", Vector3(-0.2, 0, -d / 2.0 + 0.48), 0.0, [minf(2.1, w - 1.1), 0.9])
	_part(n, "recliner", Vector3(w / 2.0 - 0.5, 0, 0.35), 270.0, [0.85, 0.9])
	_part(n, "coffee_table", Vector3(-0.2, 0, 0.35), 0.0, [1.1, 0.55])
	_part(n, "floor_lamp", Vector3(w / 2.0 - 0.3, 0, -d / 2.0 + 0.3), 0.0, [0.4, 0.4])


## A made-up bed with a nightstand and a lamp.
func bed_set(n: Node3D, w: float, d: float) -> void:
	_part(n, "bed", Vector3(-0.28, 0, 0), 0.0, [w - 0.56, d])
	_part(n, "nightstand", Vector3(w / 2.0 - 0.27, 0, -d / 2.0 + 0.24), 0.0, [0.5, 0.44])


## Table lamps, most of them lit.
func lamp_table(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.5, d), Vector3(0, 0.25, 0), white_lam, "cabinet")
	_b(n, Vector3(w * 0.7, 0.3, d * 0.5), Vector3(0, 0.65, 0), white_lam, "cabinet", false)
	var bases := [Color(0.3, 0.4, 0.5), Color(0.75, 0.6, 0.3), Color(0.85, 0.85, 0.82), Color(0.4, 0.2, 0.18)]
	for i in int(w / 0.42):
		var x := -w / 2.0 + 0.22 + i * 0.42
		for s in [-1.0, 1.0]:
			var y := 0.5
			var z: float = s * d * 0.36
			_cyl(n, 0.06, 0.26, Vector3(x, y + 0.13, z), k.flat("dept_lamp_%d" % (i % 4), bases[i % 4], 0.3))
			_cyl(n, 0.13, 0.2, Vector3(x, y + 0.36, z), _glow("dept_shade", Color(1.0, 0.86, 0.62), 1.1) if rng.randf() < 0.75 else cream)


## Place settings: plates in stacks, glasses, a serving bowl.
func china_table(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.05, d), Vector3(0, 0.76, 0), wood2, "wood", false)
	_b(n, Vector3(w - 0.3, 0.74, d - 0.3), Vector3(0, 0.37, 0), _tint("cloth", [Color(0.92, 0.9, 0.86), Color(0.35, 0.15, 0.2), Color(0.2, 0.28, 0.4)], 0.95), "upholstery", false)
	for i in int(w / 0.36):
		for s in [-1.0, 1.0]:
			var x := -w / 2.0 + 0.2 + i * 0.36
			_cyl(n, 0.13, 0.03 + 0.03 * (i % 3), Vector3(x, 0.8, s * d * 0.26), porcelain)
			_cyl(n, 0.03, 0.14, Vector3(x + 0.16, 0.855, s * d * 0.1), _glass())
	_solid(n, Vector3(w, 0.8, d), Vector3(0, 0.4, 0), "wood")


## Pots and pans, small appliances in their boxes under the table.
func cookware_table(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.05, d), Vector3(0, 0.86, 0), wood2, "wood", false)
	_b(n, Vector3(w, 0.04, d), Vector3(0, 0.3, 0), wood2, "wood", false)
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.06, 0.86, d), Vector3(s * (w / 2.0 - 0.03), 0.43, 0), wood2, "wood", false)
	for i in int(w / 0.34):
		var x := -w / 2.0 + 0.2 + i * 0.34
		var m: Material = [metal, black, k.flat("dept_enamel", Color(0.75, 0.16, 0.12), 0.25)][i % 3]
		_cyl(n, 0.13, 0.1 + 0.05 * (i % 2), Vector3(x, 0.95, d * 0.2), m)
		_b(n, Vector3(0.03, 0.02, 0.2), Vector3(x, 0.97, d * 0.2 + 0.2), black, "steel", false)
		_cyl(n, 0.11, 0.12, Vector3(x, 0.95, -d * 0.24), m)
		_b(n, Vector3(0.28, 0.3, d * 0.7), Vector3(x, 0.47, 0), _garment(i * 2 + 1), "wood", false)
	_solid(n, Vector3(w, 0.95, d), Vector3(0, 0.475, 0), "wood")


## Area rugs in a pile.
func rug_pile(n: Node3D, w: float, d: float) -> void:
	var cols := [Color(0.5, 0.15, 0.15), Color(0.2, 0.25, 0.4), Color(0.75, 0.68, 0.52), Color(0.3, 0.4, 0.32), Color(0.25, 0.22, 0.2)]
	var layers := rng.randi_range(10, 18)
	for i in layers:
		var q := (i * 3 + rng.randi() % 2) % 5
		_b(n, Vector3(w - rng.randf() * 0.08, 0.025, d - rng.randf() * 0.08), Vector3(rng.randf_range(-0.03, 0.03), 0.02 + i * 0.028, 0), k.flat("dept_rug_%d" % q, cols[q], 0.98), "upholstery", false)
	_solid(n, Vector3(w, layers * 0.028 + 0.02, d), Vector3(0, layers * 0.014 + 0.01, 0), "upholstery")


## Rolled rugs standing in a rack against the wall.
func rug_rolls(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.2, d), Vector3(0, 0.1, 0), wood, "cabinet", false)
	_b(n, Vector3(w, 0.06, 0.06), Vector3(0, 1.3, d / 2.0 - 0.05), wood, "wood", false)
	var cols := [Color(0.5, 0.15, 0.15), Color(0.2, 0.25, 0.4), Color(0.75, 0.68, 0.52), Color(0.3, 0.4, 0.32), Color(0.25, 0.22, 0.2)]
	for i in int(w / 0.24):
		var h := rng.randf_range(1.7, 2.4)
		_cyl(n, 0.1, h, Vector3(-w / 2.0 + 0.14 + i * 0.24, 0.2 + h / 2.0, -0.03), k.flat("dept_rug_%d" % (i % 5), cols[i % 5], 0.98))
	_solid(n, Vector3(w, 2.2, d), Vector3(0, 1.1, 0), "upholstery")


## Suitcases, big to small.
func luggage_row(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.15, d), Vector3(0, 0.075, 0), cream, "cabinet", false)
	var x := -w / 2.0 + 0.06
	var i := rng.randi() % 3
	while x < w / 2.0 - 0.3:
		var s: float = [0.48, 0.42, 0.36][i % 3]
		var h: float = [0.74, 0.62, 0.5][i % 3]
		if x + s > w / 2.0:
			break
		var m := _garment(i * 5 + 1)
		_b(n, Vector3(s, h, 0.26), Vector3(x + s / 2.0, 0.19 + h / 2.0, 0), m, "upholstery", false)
		for q in [-1.0, 1.0]:
			_b(n, Vector3(0.02, 0.22, 0.02), Vector3(x + s / 2.0 + q * 0.09, 0.19 + h + 0.11, -0.08), chrome, "steel", false)
		_b(n, Vector3(0.2, 0.025, 0.03), Vector3(x + s / 2.0, 0.19 + h + 0.22, -0.08), black, "steel", false)
		x += s + 0.06
		i += 1
	_solid(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), "upholstery")


## A wall of televisions, all on.
func tv_wall(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 2.5, 0.06), Vector3(0, 1.25, -d / 2.0 + 0.03), black, "cabinet", false)
	_b(n, Vector3(w, 0.5, d), Vector3(0, 0.25, 0), black, "cabinet", false)
	var cols := maxi(1, int(w / 1.15))
	var pics := [Color(0.25, 0.45, 0.85), Color(0.3, 0.65, 0.35), Color(0.85, 0.5, 0.25), Color(0.6, 0.3, 0.6)]
	for c in cols:
		for row in 2:
			var at := Vector3(-w / 2.0 + w * (c + 0.5) / cols, 1.02 + row * 0.85, -d / 2.0 + 0.1)
			_b(n, Vector3(1.05, 0.64, 0.06), at, black, "crt", false)
			var q := (c + row) % 4
			_b(n, Vector3(0.99, 0.57, 0.008), at + Vector3(0, 0, 0.034), _glow("dept_tv_%d" % q, pics[q], 1.0), "glass", false)
	_solid(n, Vector3(w, 2.4, d), Vector3(0, 1.2, 0), "cabinet")


## Refrigerators, ranges or washers in a row, price cards on them.
func appliance_row(n: Node3D, w: float, d: float, what := 0) -> void:
	var c := maxi(1, int(w / 0.8))
	for i in c:
		_part(n, ["fridge", "stove", "washer"][what % 3], Vector3(-w / 2.0 + w * (i + 0.5) / c, 0, 0), 0.0, [0.72, d])
		_b(n, Vector3(0.16, 0.2, 0.01), Vector3(-w / 2.0 + w * (i + 0.5) / c, 0.8, d / 2.0 + 0.045), _glow("dept_card", Color(0.98, 0.9, 0.3), 0.25), "wood", false)


## A bin of stuffed animals and balls.
func toy_bin(n: Node3D, w: float, d: float) -> void:
	var m := _tint("bin", [Color(0.85, 0.2, 0.2), Color(0.2, 0.45, 0.85), Color(0.95, 0.75, 0.2)], 0.5)
	_b(n, Vector3(w, 0.55, d), Vector3(0, 0.275, 0), m, "cabinet")
	var cols := [Color(0.6, 0.42, 0.26), Color(0.95, 0.6, 0.7), Color(0.95, 0.92, 0.85), Color(0.35, 0.6, 0.85)]
	for i in 9:
		var at := Vector3(rng.randf_range(-0.4, 0.4) * w, 0.58 + rng.randf() * 0.08, rng.randf_range(-0.38, 0.38) * d)
		var fur := k.flat("dept_fur_%d" % (i % 4), cols[i % 4], 0.98)
		_ball(n, 0.11, 0.22, at, fur)
		_ball(n, 0.075, 0.15, at + Vector3(0, 0.14, 0), fur)


## Santa's chair on its platform, candy canes at the corners.
func santa_land(n: Node3D, w: float, d: float) -> void:
	var red := k.flat("santa_red", Color(0.72, 0.08, 0.1), 0.85)
	var white := k.flat("santa_white", Color(0.97, 0.97, 0.97), 0.95)
	_b(n, Vector3(w, 0.2, d), Vector3(0, 0.1, 0), white, "wood")
	_b(n, Vector3(w * 0.34, 0.01, d * 0.7), Vector3(0, 0.206, d * 0.12), red, "upholstery", false)
	_b(n, Vector3(0.9, 0.4, 0.75), Vector3(0, 0.4, -d * 0.2), red, "upholstery")
	_b(n, Vector3(1.0, 1.5, 0.16), Vector3(0, 0.95, -d * 0.2 - 0.42), red, "upholstery")
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.14, 0.7, 0.8), Vector3(s * 0.52, 0.55, -d * 0.2), brass, "wood", false)
		for i in 7:
			_cyl(n, 0.05, 0.2, Vector3(s * (w / 2.0 - 0.15), 0.3 + i * 0.2, d / 2.0 - 0.15), red if i % 2 == 0 else white)
		_part(n, "boxes", Vector3(s * w * 0.34, 0.2, -d * 0.25), 15.0 * s, [0.5, 0.45])
	_ball(n, 0.1, 0.2, Vector3(0, 1.78, -d * 0.2 - 0.42), brass)


# ------------------------------------------------------------------ behind the scenes

## Pallet racking loaded with cartons: 8 ft tall.
func stock_rack(n: Node3D, w: float, d: float) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_b(n, Vector3(0.06, 2.5, 0.06), Vector3(sx * (w / 2.0 - 0.03), 1.25, sz * (d / 2.0 - 0.03)), stock_steel, "steel", false)
	var beam := k.flat("dept_beam", Color(0.85, 0.42, 0.12), 0.5, 0.3)
	for row in 4:
		var y := 0.12 + row * 0.72
		_b(n, Vector3(w, 0.03, d - 0.08), Vector3(0, y, 0), stock_steel, "steel", false)
		for s in [-1.0, 1.0]:
			_b(n, Vector3(w - 0.1, 0.08, 0.04), Vector3(0, y - 0.03, s * (d / 2.0 - 0.03)), beam, "steel", false)
		var x := -w / 2.0 + 0.1
		while x < w / 2.0 - 0.3:
			var bw := rng.randf_range(0.3, 0.55)
			if x + bw > w / 2.0 - 0.06:
				break
			if rng.randf() < 0.85:
				var h := rng.randf_range(0.28, 0.58)
				_b(n, Vector3(bw, h, d * 0.8), Vector3(x + bw / 2.0, y + 0.015 + h / 2.0, 0), carton if rng.randf() < 0.8 else white_lam, "wood", false)
			x += bw + 0.03
	_solid(n, Vector3(w, 2.5, d), Vector3(0, 1.25, 0), "wood")


## A rolling rack of stock in plastic.
func rolling_rack(n: Node3D, w: float, d: float) -> void:
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.03, 1.75, 0.03), Vector3(s * (w / 2.0 - 0.03), 0.92, 0), chrome, "steel", false)
		_b(n, Vector3(0.04, 0.04, d), Vector3(s * (w / 2.0 - 0.03), 0.09, 0), chrome, "steel", false)
	_b(n, Vector3(w, 0.03, 0.05), Vector3(0, 0.12, 0), chrome, "steel", false)
	_hang_row(n, w - 0.1, 1.75, 1.15, d, rng.randi() % 8)
	_solid(n, Vector3(w, 1.75, d * 0.8), Vector3(0, 0.875, 0), "upholstery")


## Cartons stacked on a pallet.
func pallet_stack(n: Node3D, w: float, d: float) -> void:
	for i in 3:
		_b(n, Vector3(w, 0.09, 0.1), Vector3(0, 0.045, (i - 1) * (d / 2.0 - 0.06)), wood2, "wood", false)
	_b(n, Vector3(w, 0.03, d), Vector3(0, 0.105, 0), wood2, "wood", false)
	var high := rng.randi_range(1, 3)
	for row in high:
		for i in 2:
			for j in 2:
				if row == high - 1 and rng.randf() < 0.3:
					continue
				_b(n, Vector3(w / 2.0 - 0.03, 0.42, d / 2.0 - 0.03), Vector3((i - 0.5) * w / 2.0, 0.335 + row * 0.43, (j - 0.5) * d / 2.0), carton, "wood", false)
	_solid(n, Vector3(w, 0.12 + high * 0.43, d), Vector3(0, 0.06 + high * 0.215, 0), "wood")


## The dock door, shut: a ribbed steel overhead door in its frame (on either face of the wall).
func dock_door(n: Node3D, w: float) -> void:
	_b(n, Vector3(w + 0.3, 2.95, 0.04), Vector3(0, 1.475, 0.02), k.flat("dept_dock_frame", Color(0.82, 0.68, 0.15), 0.6), "steel", false)
	var slat := k.flat("dept_dock_slat", Color(0.72, 0.74, 0.76), 0.45, 0.4)
	for i in 9:
		_b(n, Vector3(w, 0.3, 0.03), Vector3(0, 0.16 + i * 0.31, 0.05), slat, "steel", false)
	_b(n, Vector3(0.3, 0.04, 0.05), Vector3(0, 0.5, 0.09), black, "steel", false)


## The security desk: two rows of camera pictures over it.
func cctv_desk(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.05, d), Vector3(0, 0.74, 0), black, "wood")
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.05, 0.74, d - 0.05), Vector3(s * (w / 2.0 - 0.03), 0.37, 0), black, "wood", false)
	_b(n, Vector3(w, 1.25, 0.05), Vector3(0, 1.5, -d / 2.0 + 0.03), black, "cabinet", false)
	var c := maxi(2, int(w / 0.55))
	for i in c:
		for row in 2:
			_b(n, Vector3(0.46, 0.36, 0.03), Vector3(-w / 2.0 + w * (i + 0.5) / c, 1.2 + row * 0.42, -d / 2.0 + 0.07), _glow("dept_cctv_%d" % ((i + row) % 2), [Color(0.45, 0.55, 0.55), Color(0.32, 0.4, 0.42)][(i + row) % 2], 0.8), "crt", false)
	_b(n, Vector3(0.42, 0.02, 0.15), Vector3(0, 0.775, 0.05), metal, "wood", false)
	_cyl(n, 0.03, 0.42, Vector3(0, 0.22, d / 2.0 + 0.1), metal)
	_cyl(n, 0.24, 0.04, Vector3(0, 0.03, d / 2.0 + 0.1), black)
	_b(n, Vector3(0.48, 0.1, 0.46), Vector3(0, 0.47, d / 2.0 + 0.1), black, "upholstery", false)
	_b(n, Vector3(0.46, 0.5, 0.08), Vector3(0, 0.8, d / 2.0 + 0.32), black, "upholstery", false)


## A fitting-room stall you can step into: a wall each side, a mirror, a bench and a hook,
## the curtain pulled to one side.
func fit_stall(n: Node3D, w: float, d: float) -> void:
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.05, 2.1, d), Vector3(s * (w / 2.0 - 0.025), 1.05, 0), white_lam, "drywall")
	_b(n, Vector3(w * 0.5, 1.5, 0.02), Vector3(0, 1.05, -d / 2.0 + 0.02), mirror, "glass", false)
	_b(n, Vector3(0.34, 0.06, d * 0.45), Vector3(w / 2.0 - 0.22, 0.45, -d * 0.2), wood, "wood")
	_b(n, Vector3(w, 0.03, 0.03), Vector3(0, 2.05, d / 2.0 - 0.03), chrome, "steel", false)
	var cloth := k.flat("dept_curtain", Color(0.35, 0.3, 0.38), 0.95)
	for i in 4:
		_b(n, Vector3(0.05, 1.8, 0.07), Vector3(-w / 2.0 + 0.08 + i * 0.06, 1.12, d / 2.0 - 0.04 - 0.02 * (i % 2)), cloth, "upholstery", false)


func elevator_doors(n: Node3D, w: float) -> void:
	_b(n, Vector3(w + 0.3, 2.35, 0.05), Vector3(0, 1.175, 0.025), brass, "steel_door", false)
	_b(n, Vector3(w, 2.15, 0.055), Vector3(0, 1.08, 0.03), chrome, "steel_door", false)
	_b(n, Vector3(0.008, 2.1, 0.06), Vector3(0, 1.05, 0.03), black, "steel_door", false)
	_b(n, Vector3(0.1, 0.18, 0.03), Vector3(w / 2.0 + 0.32, 1.1, 0.02), black, "steel", false)
	_b(n, Vector3(0.5, 0.16, 0.03), Vector3(0, 2.5, 0.02), _glow("case_light", Color(1.0, 0.95, 0.85), 1.5), "glass", false)
