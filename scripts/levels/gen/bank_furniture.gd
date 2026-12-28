class_name BankFurniture
extends SchoolFurniture
## Bank fittings, built like Furniture (each piece centred on its node, back
## against the wall at -Z, front toward +Z): the teller line (brass cages in an
## old bank, an open counter in a new one), check desks, stanchions, ATMs, the
## vault's safe-deposit walls, cash carts and gold, count-room machines, server
## racks, the drive-up's tube terminal and the lane pedestals, executive desks,
## board tables and cubicles.
## Sizes: teller counter 42 in on the customer side, 30 in work surface behind,
## ADA position 34 in; check desk 42 in; ATM 64 in tall.

var brass: Material
var stone_top: Material
var panel: Material
var cash: Material
var gold: Material
var glow: Material
var classic := false


func _init(kit: LevelKit, r: RandomNumberGenerator) -> void:
	super(kit, r)
	brass = k.flat("bank_brass", Color(0.86, 0.68, 0.32), 0.35, 0.45)
	stone_top = k.flat("bank_quartz", Color(0.86, 0.85, 0.82), 0.25)
	panel = wood
	if k.textures:
		stone_top = k.textures.pick("counters", [stone_top], rng)
		panel = k.textures.pick("walls/paneling", [wood], rng)
	cash = k.flat("cash_green", Color(0.55, 0.62, 0.48), 0.8)
	gold = k.flat("gold_bar", Color(1.0, 0.78, 0.28), 0.3, 0.5)
	glow = k.mat("screen_glow", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.25, 0.45, 0.6)
		m.emission_enabled = true
		m.emission = Color(0.3, 0.55, 0.75)
		m.emission_energy_multiplier = 0.8
		return m)


func _monitor(n: Node3D, at: Vector3, rot := 0.0) -> void:
	var m := Node3D.new()
	m.position = at
	m.rotation_degrees.y = rot
	n.add_child(m)
	_b(m, Vector3(0.2, 0.02, 0.16), Vector3(0, 0.01, 0), black, "appliance", false)
	_b(m, Vector3(0.04, 0.3, 0.04), Vector3(0, 0.15, -0.03), black, "appliance", false)
	_b(m, Vector3(0.55, 0.33, 0.03), Vector3(0, 0.38, 0), black, "crt", false)
	_b(m, Vector3(0.51, 0.29, 0.005), Vector3(0, 0.38, 0.017), glow, "glass", false)


# ------------------------------------------------------------------ the teller line

## A run of the teller counter, customers on +Z, tellers behind on -Z: a 42 in
## transaction ledge on the front, the 30 in work surface behind, a station every
## ~1.5 m (screen, cash drawer, receipt printer). An old bank's has bronze bars
## up to 7 ft with a wicket at each station; `ada` drops the end station to 34 in.
func teller_counter(n: Node3D, w: float, d: float, cages := false, ada := false) -> void:
	var front_d := 0.32
	var fz := d / 2.0 - front_d / 2.0
	var face: Material = panel if cages else wood
	_b(n, Vector3(w, 1.05, front_d), Vector3(0, 0.525, fz), face, "cabinet")
	_b(n, Vector3(w + 0.04, 0.04, front_d + 0.06), Vector3(0, 1.07, fz + 0.02), stone_top, "porcelain", false)
	# Kick plate and a base rail on the customer side.
	_b(n, Vector3(w, 0.1, 0.01), Vector3(0, 0.05, d / 2.0 + 0.005), black, "cabinet", false)
	var wd := d - front_d
	var wz := -d / 2.0 + wd / 2.0
	_b(n, Vector3(w, 0.04, wd), Vector3(0, 0.76, wz), laminate, "wood", false)
	_b(n, Vector3(w, 0.74, 0.04), Vector3(0, 0.37, -d / 2.0 + 0.04), wood, "cabinet", false)
	var stations := maxi(1, int(w / 1.5))
	for i in stations:
		var x := -w / 2.0 + w * (i + 0.5) / stations
		_monitor(n, Vector3(x, 0.78, wz - 0.05), 0.0)
		_b(n, Vector3(0.45, 0.02, 0.15), Vector3(x, 0.79, wz + 0.15), black, "appliance", false)
		_b(n, Vector3(0.42, 0.1, 0.4), Vector3(x + 0.05, 0.69, wz), metal, "steel", false)        # cash drawer
		_b(n, Vector3(0.14, 0.12, 0.18), Vector3(x + 0.45, 0.84, wz + 0.05), black, "appliance", false)
		if i > 0:
			var px := -w / 2.0 + w * i / stations
			_b(n, Vector3(0.03, 0.35, wd), Vector3(px, 0.95, wz), stone_top if not cages else panel, "wood", false)
		if cages:
			# The wicket: an arched opening in the grille over the ledge.
			_b(n, Vector3(0.55, 0.04, 0.03), Vector3(x, 1.5, fz), brass, "steel", false)
	if cages:
		var bars := int(w / 0.07)
		for i in bars:
			var x := -w / 2.0 + w * (i + 0.5) / bars
			var t := fposmod(x + w / 2.0, w / stations) - w / stations / 2.0
			var y0 := 1.52 if absf(t) < 0.28 else 1.09
			_b(n, Vector3(0.015, 2.3 - y0, 0.015), Vector3(x, (2.3 + y0) / 2.0, fz), brass, "steel", false)
		_b(n, Vector3(w, 0.06, 0.06), Vector3(0, 2.32, fz), brass, "steel", false)
		_b(n, Vector3(w, 0.03, 0.04), Vector3(0, 1.9, fz), brass, "steel", false)
		_b(n, Vector3(w + 0.04, 0.12, front_d + 0.02), Vector3(0, 2.41, fz), panel, "wood", false)
	if ada and w > 1.6:
		# One lowered position at the end (34 in).
		_b(n, Vector3(0.9, 0.03, 0.3), Vector3(w / 2.0 - 0.45, 0.87, d / 2.0 + 0.15), stone_top, "porcelain", false)


## The gate post at the end of a counter run, with its swing gate left open.
func counter_gate(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.05, d), Vector3(0, 0.525, 0), panel if classic else wood, "cabinet")
	_b(n, Vector3(w + 0.04, 0.04, d + 0.04), Vector3(0, 1.07, 0), stone_top, "porcelain", false)


## Retractable-belt stanchions in a row (brass posts and a velvet rope in an old bank).
func stanchions(n: Node3D, w: float, _d: float) -> void:
	var post_m: Material = brass if classic else metal
	var rope: Material = k.flat("velvet_rope", Color(0.5, 0.06, 0.08), 0.9) if classic else k.flat("belt_navy", Color(0.12, 0.16, 0.32), 0.6)
	var posts := maxi(2, int(w / 1.4) + 1)
	for i in posts:
		var x := -w / 2.0 + w * i / (posts - 1)
		_cyl(n, 0.16, 0.03, Vector3(x, 0.015, 0), post_m)
		_cyl(n, 0.03, 0.95, Vector3(x, 0.48, 0), post_m)
		_solid(n, Vector3(0.12, 0.95, 0.12), Vector3(x, 0.48, 0), "sheet_metal")
	_b(n, Vector3(w, 0.05 if not classic else 0.04, 0.01), Vector3(0, 0.88, 0), rope, "upholstery", false)


## Freestanding check-writing desk: a slab at 42 in on a pedestal, slip trays, chained pens.
func check_desk(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.05, d), Vector3(0, 1.07, 0), stone_top, "porcelain")
	_b(n, Vector3(w * 0.5, 1.04, d * 0.45), Vector3(0, 0.52, 0), panel if classic else wood, "cabinet")
	_b(n, Vector3(w * 0.7, 0.18, 0.12), Vector3(0, 1.18, 0), panel if classic else metal, "wood", false)
	for s in [-1.0, 1.0]:
		for i in 3:
			_b(n, Vector3(0.18, 0.12, 0.01), Vector3(-w * 0.25 + i * w * 0.25, 1.18, s * 0.065), k.flat("slips", Color(0.92, 0.9, 0.82)), "wood", false)
		_cyl(n, 0.006, 0.14, Vector3(w * 0.4, 1.1, s * d * 0.3), black)


func atm(n: Node3D, w: float, d: float) -> void:
	var body := k.flat("atm_body", Color(0.22, 0.24, 0.27), 0.4, 0.4)
	_b(n, Vector3(w, 1.62, d), Vector3(0, 0.81, 0), body, "appliance")
	_b(n, Vector3(w + 0.04, 0.5, 0.25), Vector3(0, 1.65, -d / 2.0 + 0.12), k.flat("atm_brand", Color(0.1, 0.3, 0.55), 0.4), "appliance", false)
	var face := Node3D.new()
	face.position = Vector3(0, 1.2, d / 2.0)
	face.rotation_degrees.x = -12.0
	n.add_child(face)
	_b(face, Vector3(0.32, 0.24, 0.01), Vector3(0, 0.08, 0.005), glow, "glass", false)
	_b(face, Vector3(0.2, 0.14, 0.03), Vector3(0, -0.2, 0.02), metal, "steel", false)        # keypad
	_b(n, Vector3(0.28, 0.03, 0.04), Vector3(0, 0.9, d / 2.0 + 0.02), black, "steel", false)   # cash slot
	_b(n, Vector3(0.08, 0.02, 0.03), Vector3(0.15, 1.08, d / 2.0 + 0.02), k.flat("card_slot", Color(0.2, 0.7, 0.3), 0.4), "steel", false)


func coin_machine(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.25, d), Vector3(0, 0.625, 0), k.flat("coin_green", Color(0.12, 0.42, 0.28), 0.4, 0.2), "appliance")
	_b(n, Vector3(w * 0.8, 0.12, 0.35), Vector3(0, 0.95, d / 2.0 + 0.1), metal, "steel", false)
	_b(n, Vector3(0.3, 0.22, 0.01), Vector3(0, 1.1, d / 2.0 + 0.005), glow, "glass", false)


func brochure_rack(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.5, d), Vector3(0, 0.75, 0), k.flat("rack_grey", Color(0.75, 0.76, 0.76), 0.4, 0.4), "sheet_metal")
	var cols := [Color(0.1, 0.3, 0.55), Color(0.85, 0.85, 0.82), Color(0.6, 0.15, 0.15), Color(0.15, 0.45, 0.3)]
	for row in 4:
		for c in 3:
			var col: Color = cols[(row + c) % cols.size()]
			_b(n, Vector3(w / 3.0 - 0.05, 0.22, 0.02), Vector3(-w / 3.0 + c * w / 3.0, 0.5 + row * 0.27, d / 2.0 + 0.01), k.flat("brochure_%s" % col.to_html(), col, 0.6), "wood", false)


## Coffee for customers: a little counter with the brewer and cups.
func coffee_bar(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), wood, "cabinet")
	_b(n, Vector3(w + 0.02, 0.04, d + 0.02), Vector3(0, 0.92, 0), stone_top, "porcelain", false)
	_b(n, Vector3(0.35, 0.45, 0.35), Vector3(-w / 4.0, 1.165, -0.05), black, "appliance", false)
	_b(n, Vector3(0.3, 0.12, 0.2), Vector3(w / 4.0, 1.0, 0), porcelain, "porcelain", false)


## Upholstered lobby seats: a row of club chairs on a plinth.
func lobby_seats(n: Node3D, w: float, d: float) -> void:
	var c: Color = [Color(0.15, 0.3, 0.55), Color(0.35, 0.38, 0.42), Color(0.5, 0.18, 0.2), Color(0.25, 0.4, 0.42)][rng.randi() % 4]
	var m := k.flat("lobby_seat_%s" % c.to_html(), c, 0.85)
	var seats := maxi(1, int(w / 0.75))
	for i in seats:
		var x := -w / 2.0 + w * (i + 0.5) / seats
		_b(n, Vector3(0.68, 0.42, d - 0.1), Vector3(x, 0.21, 0.05), m, "upholstery", false)
		_b(n, Vector3(0.68, 0.45, 0.14), Vector3(x, 0.62, -d / 2.0 + 0.07), m, "upholstery", false)
	_solid(n, Vector3(w, 0.8, d), Vector3(0, 0.4, 0), "upholstery")


# ------------------------------------------------------------------ offices

## An executive's desk: the chair against the back, the desk, two guest chairs facing it.
func executive_desk(n: Node3D, w: float, d: float) -> void:
	var dd := 0.85
	var dz := -d / 2.0 + 0.85 + dd / 2.0
	var top: Material = panel if classic else wood
	_b(n, Vector3(w, 0.05, dd), Vector3(0, 0.75, dz), top, "wood")
	_b(n, Vector3(w, 0.72, 0.04), Vector3(0, 0.36, dz + dd / 2.0 - 0.04), top, "wood")      # modesty panel
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.45, 0.72, dd - 0.08), Vector3(s * (w / 2.0 - 0.25), 0.36, dz), top, "cabinet", false)
	_monitor(n, Vector3(-w * 0.2, 0.775, dz - 0.15), 0.0)
	_b(n, Vector3(0.45, 0.02, 0.15), Vector3(-w * 0.2, 0.785, dz + 0.12), black, "appliance", false)
	_cyl(n, 0.07, 0.35, Vector3(w * 0.35, 0.95, dz - 0.2), brass)
	var leather := k.flat("leather_oxblood", Color(0.3, 0.1, 0.08), 0.5) if classic else black
	chair(n, leather, Vector3(0, 0, -d / 2.0 + 0.4), 0.0)
	var guest: Material = fabric() if classic else _plastic()
	for s in [-0.45, 0.45]:
		chair(n, guest, Vector3(s * minf(w, 1.6), 0, d / 2.0 - 0.3), 180.0)


func credenza(n: Node3D, w: float, d: float) -> void:
	var m: Material = panel if classic else wood
	_b(n, Vector3(w, 0.72, d), Vector3(0, 0.36, 0), m, "cabinet")
	_b(n, Vector3(w + 0.02, 0.04, d + 0.02), Vector3(0, 0.74, 0), m, "wood", false)
	for i in int(w / 0.5):
		_b(n, Vector3(0.006, 0.6, 0.004), Vector3(-w / 2.0 + 0.5 * (i + 1), 0.37, d / 2.0 + 0.002), black, "cabinet", false)


## A long table with chairs down both sides and one at each end.
func board_table(n: Node3D, w: float, d: float) -> void:
	var tw := w - 1.1
	var td := d - 1.1
	var top: Material = panel if classic else wood
	_b(n, Vector3(tw, 0.06, td), Vector3(0, 0.75, 0), top, "wood")
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.5, 0.72, td * 0.5), Vector3(s * tw * 0.3, 0.36, 0), top, "cabinet", false)
	var seat: Material = k.flat("leather_black", Color(0.08, 0.08, 0.09), 0.45)
	var per := maxi(1, int(tw / 0.75))
	for i in per:
		var x := -tw / 2.0 + tw * (i + 0.5) / per
		chair(n, seat, Vector3(x, 0, -td / 2.0 - 0.3), 0.0)
		chair(n, seat, Vector3(x, 0, td / 2.0 + 0.3), 180.0)
	chair(n, seat, Vector3(-tw / 2.0 - 0.3, 0, 0), 90.0)
	chair(n, seat, Vector3(tw / 2.0 + 0.3, 0, 0), 270.0)


## Open-office workstation: panels on two sides, an L desk, a chair.
func cubicle(n: Node3D, w: float, d: float) -> void:
	var fab := k.flat("cube_panel", Color(0.55, 0.57, 0.6), 0.95)
	_b(n, Vector3(w, 1.3, 0.06), Vector3(0, 0.65, -d / 2.0 + 0.03), fab, "drywall_partition")
	_b(n, Vector3(0.06, 1.3, d - 0.06), Vector3(-w / 2.0 + 0.03, 0.65, 0.03), fab, "drywall_partition")
	_b(n, Vector3(w - 0.08, 0.03, 0.7), Vector3(0.03, 0.74, -d / 2.0 + 0.41), laminate, "wood", false)
	_b(n, Vector3(0.6, 0.03, d - 0.8), Vector3(-w / 2.0 + 0.36, 0.74, 0.35), laminate, "wood", false)
	_b(n, Vector3(0.4, 0.68, 0.55), Vector3(w / 2.0 - 0.3, 0.34, -d / 2.0 + 0.35), metal, "cabinet", false)
	_monitor(n, Vector3(-0.1, 0.755, -d / 2.0 + 0.25), 0.0)
	chair(n, black, Vector3(0.1, 0, 0.15), 180.0)


# ------------------------------------------------------------------ vault and count room

## Safe-deposit boxes floor to 7 ft: a wall of little brass doors.
func sdb_wall(n: Node3D, w: float, d: float) -> void:
	var face := k.mat("sdb_face", func():
		# Four boxes across and eight down in each metre, drawn at the texture rule's size.
		var px := LevelKit.rule_px(1.0)
		var s := 0.05
		var lay := LevelKit._layout(px, Color(0.72, 0.56, 0.3), s)
		var bw := px / 4.0
		var bh := px / 8.0
		for by in 8:
			for bx in 4:
				var x0 := bx * bw
				var y0 := by * bh
				lay.fill_rect(Rect2i(roundi(x0), roundi(y0), roundi(bw), maxi(1, roundi(bh * 2.0 / 16.0))), LevelKit._ink(Color(0.35, 0.28, 0.18), s))
				lay.fill_rect(Rect2i(roundi(x0), roundi(y0), maxi(1, roundi(bw * 2.0 / 32.0)), roundi(bh)), LevelKit._ink(Color(0.35, 0.28, 0.18), s))
				lay.fill_rect(Rect2i(roundi(x0 + bw * 7.0 / 32.0), roundi(y0 + bh * 3.0 / 16.0), roundi(bw * 19.0 / 32.0), maxi(1, roundi(bh * 1.5 / 16.0))), LevelKit._ink(Color(0.9, 0.85, 0.7), s))      # number plate
				for kx in [13.0, 18.0]:
					lay.fill_rect(Rect2i(roundi(x0 + bw * kx / 32.0), roundi(y0 + bh * 7.0 / 16.0), maxi(1, roundi(bw * 2.0 / 32.0)), roundi(bh * 3.0 / 16.0)), LevelKit._ink(Color(0.15, 0.12, 0.1), s))      # two keyholes
		var img := LevelKit._over(LevelKit._canvas(px, 4, 0, 1), lay)
		img.generate_mipmaps()
		var m := StandardMaterial3D.new()
		m.resource_name = "sdb_face"
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / 1.0
		m.metallic = 0.7
		m.roughness = 0.35
		return m)
	_b(n, Vector3(w, 2.15, d), Vector3(0, 0.075 + 1.075, 0), face, "steel")
	_b(n, Vector3(w, 0.075, d), Vector3(0, 0.0375, 0), black, "steel", false)
	_b(n, Vector3(w + 0.02, 0.06, d + 0.02), Vector3(0, 2.25, 0), metal, "steel", false)


## A steel cash cart: three shelves of strapped bundles.
func cash_cart(n: Node3D, w: float, d: float) -> void:
	for y in [0.15, 0.55, 0.95]:
		_b(n, Vector3(w, 0.03, d), Vector3(0, y, 0), metal, "sheet_metal", false)
		var cols := maxi(1, int(w / 0.18))
		for i in cols:
			for j in 2:
				var h := rng.randf_range(0.08, 0.22)
				_b(n, Vector3(0.16, h, 0.07), Vector3(-w / 2.0 + w * (i + 0.5) / cols, y + 0.015 + h / 2.0, -d / 4.0 + j * d / 2.0), cash, "wood", false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_b(n, Vector3(0.03, 1.0, 0.03), Vector3(sx * (w / 2.0 - 0.02), 0.55, sz * (d / 2.0 - 0.02)), metal, "sheet_metal", false)
	_solid(n, Vector3(w, 1.05, d), Vector3(0, 0.53, 0), "sheet_metal")


## Gold bars stacked on a pallet.
func gold_pallet(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.14, d), Vector3(0, 0.07, 0), k.flat("pallet", Color(0.55, 0.42, 0.28), 0.9), "wood")
	var layers := rng.randi_range(2, 5)
	for l in layers:
		var cols := int((w - 0.1) / 0.27)
		var rows := int((d - 0.1) / 0.11)
		for i in cols:
			for j in rows:
				if l == layers - 1 and rng.randf() < 0.35:
					continue
				var p := Vector3(-w / 2.0 + 0.05 + (i + 0.5) * 0.27, 0.14 + l * 0.045 + 0.0225, -d / 2.0 + 0.05 + (j + 0.5) * 0.11)
				_b(n, Vector3(0.25, 0.045, 0.085), p, gold, "steel", false, 90.0 if l % 2 == 1 else 0.0)
	_solid(n, Vector3(w, 0.14 + layers * 0.045, d), Vector3(0, (0.14 + layers * 0.045) / 2.0, 0), "steel")


func money_bags(n: Node3D, w: float, d: float) -> void:
	var canvas := k.flat("money_bag", Color(0.72, 0.65, 0.5), 1.0)
	var count := rng.randi_range(3, 6)
	for i in count:
		var p := Vector3(rng.randf_range(-w / 2.0 + 0.2, w / 2.0 - 0.2), 0.0, rng.randf_range(-d / 2.0 + 0.2, d / 2.0 - 0.2))
		_ball(n, 0.2, 0.42, p + Vector3(0, 0.21, 0), canvas)
		_cyl(n, 0.035, 0.1, p + Vector3(0, 0.45, 0), canvas)
		_ball(n, 0.07, 0.08, p + Vector3(0, 0.52, 0), canvas)
	_solid(n, Vector3(w, 0.5, d), Vector3(0, 0.25, 0), "upholstery")


## Count-room table with bill counters.
func count_table(n: Node3D, w: float, d: float) -> void:
	steel_counter(n, w, d)
	var machines := maxi(1, int(w / 0.9))
	for i in machines:
		var x := -w / 2.0 + w * (i + 0.5) / machines
		_b(n, Vector3(0.3, 0.25, 0.3), Vector3(x, 1.055, -0.05), k.flat("counter_grey", Color(0.82, 0.82, 0.8), 0.4), "appliance", false)
		_b(n, Vector3(0.12, 0.06, 0.01), Vector3(x, 1.12, 0.105), glow, "glass", false)
		_b(n, Vector3(0.16, 0.05, 0.07), Vector3(x + 0.25, 0.955, 0.1), cash, "wood", false)


func coin_sorter(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.0, d), Vector3(0, 0.5, 0), k.flat("sorter_blue", Color(0.2, 0.3, 0.5), 0.4, 0.3), "appliance")
	_b(n, Vector3(w * 0.6, 0.15, d * 0.5), Vector3(0, 1.075, -0.05), metal, "steel", false)
	for i in 6:
		_cyl(n, 0.05, 0.12, Vector3(-w / 2.0 + w * (i + 0.5) / 6.0, 0.35, d / 2.0 + 0.04), metal)


func cash_recycler(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.15, d), Vector3(0, 0.575, 0), k.flat("recycler", Color(0.88, 0.88, 0.86), 0.4, 0.2), "steel")
	_b(n, Vector3(0.25, 0.18, 0.01), Vector3(0, 0.95, d / 2.0 + 0.005), glow, "glass", false)
	_b(n, Vector3(0.3, 0.04, 0.05), Vector3(0, 0.7, d / 2.0 + 0.02), black, "steel", false)


func server_rack(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 2.0, d), Vector3(0, 1.0, 0), k.flat("rack_black", Color(0.06, 0.06, 0.07), 0.4, 0.4), "steel")
	var led := k.mat("led_green", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.2, 0.9, 0.3)
		m.emission_enabled = true
		m.emission = Color(0.2, 1.0, 0.3)
		m.emission_energy_multiplier = 1.5
		return m)
	for i in 12:
		_b(n, Vector3(w - 0.08, 0.06, 0.005), Vector3(0, 0.3 + i * 0.13, d / 2.0 + 0.003), metal, "steel", false)
		_b(n, Vector3(0.02, 0.01, 0.006), Vector3(w / 2.0 - 0.1, 0.3 + i * 0.13, d / 2.0 + 0.004), led, "steel", false)


# ------------------------------------------------------------------ drive-up

## Pneumatic tube terminal (inside, at the drive window).
func tube_terminal(n: Node3D, w: float, d: float) -> void:
	var beige := k.flat("tube_beige", Color(0.82, 0.8, 0.74), 0.5)
	_b(n, Vector3(w, 1.1, d), Vector3(0, 0.55, 0), beige, "appliance")
	_b(n, Vector3(0.35, 0.35, 0.3), Vector3(0, 1.28, -0.05), k.flat("tube_door", Color(0.6, 0.75, 0.85), 0.1), "glass", false)
	_cyl(n, 0.07, 1.6, Vector3(0, 2.25, -d / 2.0 + 0.1), beige)


## The pedestal by the lane: the carrier door, a call button and speaker, the tube overhead.
func vat_pedestal(n: Node3D, w: float, d: float) -> void:
	var body := k.flat("vat_body", Color(0.75, 0.76, 0.76), 0.4, 0.3)
	_b(n, Vector3(w, 1.3, d), Vector3(0, 0.65, 0), body, "steel")
	_b(n, Vector3(0.3, 0.4, 0.04), Vector3(0, 1.05, d / 2.0 + 0.02), k.flat("tube_door", Color(0.6, 0.75, 0.85), 0.1), "glass", false)
	_b(n, Vector3(0.25, 0.18, 0.01), Vector3(0, 0.7, d / 2.0 + 0.005), glow, "glass", false)
	_cyl(n, 0.07, 2.5, Vector3(0, 2.55, -0.05), body)


# ------------------------------------------------------------------ dressing

## A low wood balustrade (the officers' platform in an old banking hall).
func officer_rail(n: Node3D, w: float, d: float) -> void:
	var m: Material = panel if classic else wood
	_b(n, Vector3(w, 0.07, d), Vector3(0, 0.9, 0), m, "wood")
	_b(n, Vector3(w, 0.1, d), Vector3(0, 0.05, 0), m, "wood", false)
	var posts := maxi(2, int(w / 0.15))
	for i in posts:
		_cyl(n, 0.025, 0.8, Vector3(-w / 2.0 + w * (i + 0.5) / posts, 0.5, 0), brass if classic else m)
	_solid(n, Vector3(w, 0.95, d), Vector3(0, 0.475, 0), "wood")


## Hung: a rate board (an LCD panel of rates).
func rate_board(n: Node3D, w: float) -> void:
	_b(n, Vector3(w, 0.6, 0.06), Vector3(0, 2.0, 0.03), black, "crt", false)
	_b(n, Vector3(w - 0.06, 0.54, 0.005), Vector3(0, 2.0, 0.062), glow, "glass", false)


## Hung: a framed picture (abstract in a new bank, a dark landscape in an old one).
func wall_art(n: Node3D, w: float) -> void:
	var h := w * 0.7
	var c: Color = [Color(0.25, 0.35, 0.5), Color(0.6, 0.45, 0.3), Color(0.3, 0.38, 0.28), Color(0.55, 0.25, 0.2)][rng.randi() % 4]
	_b(n, Vector3(w, h, 0.04), Vector3(0, 1.6, 0.02), brass if classic else black, "wood", false)
	_b(n, Vector3(w - 0.1, h - 0.1, 0.005), Vector3(0, 1.6, 0.043), k.flat("art_%s" % c.to_html(), c, 0.9), "wood", false)


## Hung: a security camera up by the ceiling.
func security_camera(n: Node3D, _w: float) -> void:
	_b(n, Vector3(0.08, 0.08, 0.2), Vector3(0, 2.55, 0.1), k.flat("cam_white", Color(0.9, 0.9, 0.88), 0.4), "appliance", false)
	_b(n, Vector3(0.12, 0.1, 0.24), Vector3(0, 2.42, 0.25), k.flat("cam_white", Color(0.9, 0.9, 0.88), 0.4), "appliance", false, 0.0)
	_b(n, Vector3(0.06, 0.06, 0.005), Vector3(0, 2.42, 0.372), black, "glass", false)


## A brass chandelier: a ring of globes on a chain (no collision; hung high).
func chandelier(n: Node3D, drop: float) -> void:
	_cyl(n, 0.012, drop, Vector3(0, -drop / 2.0, 0), brass)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.5
	tm.outer_radius = 0.56
	tm.rings = 24
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = brass
	ring.position = Vector3(0, -drop, 0)
	n.add_child(ring)
	var globe := k.mat("globe_glow", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.95, 0.85)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.9, 0.7)
		m.emission_energy_multiplier = 1.2
		return m)
	for i in 8:
		var a := TAU * i / 8.0
		_ball(n, 0.07, 0.14, Vector3(cos(a) * 0.53, -drop + 0.1, sin(a) * 0.53), globe)
	_ball(n, 0.16, 0.3, Vector3(0, -drop - 0.05, 0), globe)
