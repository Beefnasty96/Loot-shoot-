class_name TheaterFurniture
extends BankFurniture
## Movie theater fittings, built like Furniture (each piece centred on its node,
## back against the wall at -Z, front toward +Z): the concession stand (the back
## counter with popcorn machines, soda towers and the hot dog roller, the front
## counter with the lit candy case and registers, menu boards over it), the
## Pic'n'Mix wall, box office kiosks, the ticket taker's podium, arcade
## cabinets and a claw machine, lit poster cases and cardboard standees, neon
## wall art, the booth's projectors and film platters, and the auditorium
## seats (one mesh each, drawn as a MultiMesh per auditorium).
## Sizes: counters 36-42 in, candy case 14 in tall on top, popcorn machine
## 30 x 20 x 36 in, soda tower 18 in wide x 34 in tall, arcade cabinet
## 26 x 33 x 70 in, rocker seats 21 in on centres (31 in tall seat backs),
## recliners 35 in.

var neon_cols := [Color(1.0, 0.25, 0.55), Color(0.2, 0.85, 1.0), Color(1.0, 0.8, 0.2), Color(0.65, 0.35, 1.0), Color(0.3, 1.0, 0.45), Color(1.0, 0.35, 0.2)]
var _posters: Array = []


func _init(kit: LevelKit, r: RandomNumberGenerator) -> void:
	super(kit, r)


func _glow(name: String, c: Color, energy := 1.6) -> Material:
	return k.mat("glow_" + name + c.to_html(), func():
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = energy
		return m)


func _glass() -> Material:
	return k.mat("case_glass", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.75, 0.85, 0.9, 0.22)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05
		m.metallic = 0.2
		return m)


## A movie poster (all made up: tools/textures/make_posters.py, 48 one-sheets in
## assets/textures/theater/posters). The theater sets `lineup` (what's playing, then a
## few coming soon) and they're handed out in turn; without one, all of them shuffled.
## Lit a little, like a poster in a light box. (If the folder is missing: a plain one.)
var lineup: Array = []
var _poster_files: Array = []
var _poster_next := 0
var _poster_mats := {}


func poster_mat() -> Material:
	if _poster_files.is_empty() and not lineup.is_empty():
		_poster_files = lineup.duplicate()
	if _poster_files.is_empty() and k.get("textures") != null:
		for f: String in k.textures.files("posters"):
			_poster_files.append(f)
		for i in range(_poster_files.size() - 1, 0, -1):      # shuffle (this theater's own order)
			var j := rng.randi() % (i + 1)
			var t = _poster_files[i]
			_poster_files[i] = _poster_files[j]
			_poster_files[j] = t
	if _poster_files.is_empty():
		return _plain_poster()
	var f: String = _poster_files[_poster_next % _poster_files.size()]
	_poster_next += 1
	if not _poster_mats.has(f):
		var tex: Texture2D = load(f)
		var m := StandardMaterial3D.new()
		m.resource_name = "poster_" + f.get_file().get_basename()
		m.albedo_texture = tex
		m.emission_enabled = true
		m.emission_texture = tex
		m.emission_energy_multiplier = 0.55
		m.roughness = 0.35
		_poster_mats[f] = m
	return _poster_mats[f]


func _plain_poster() -> Material:
	return k.flat("poster_plain", Color(0.15, 0.12, 0.25), 0.6)


## The printed face of a poster: a quad (its UVs show the whole sheet; a box's wouldn't),
## facing +Z at `pos`.
func _poster_face(n: Node3D, w: float, h: float, pos: Vector3, m: Material, yaw := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	mi.mesh = q
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = yaw
	n.add_child(mi)


# ------------------------------------------------------------------ concession

## The back counter of the concession stand: base cabinets, popcorn machines,
## soda towers, a hot dog roller and cup stacks, a stainless backsplash.
func concession_back(n: Node3D, w: float, d: float) -> void:
	var red := k.flat("popcorn_red", Color(0.75, 0.08, 0.08), 0.4, 0.2)
	_b(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), wood, "cabinet")
	_b(n, Vector3(w + 0.02, 0.04, d + 0.02), Vector3(0, 0.92, 0), stone_top, "porcelain", false)
	_b(n, Vector3(w, 0.6, 0.02), Vector3(0, 1.24, -d / 2.0 + 0.01), metal, "sheet_metal", false)
	var x := -w / 2.0 + 0.5
	var corn := _glow("popcorn", Color(1.0, 0.85, 0.35), 0.9)
	var i := 0
	while x < w / 2.0 - 0.5:
		match i % 4:
			0, 2:
				# Popcorn machine: a lit glass box on the counter, a red cap.
				_b(n, Vector3(0.75, 0.25, 0.5), Vector3(x + 0.35, 1.07, 0.0), red, "appliance", false)
				_b(n, Vector3(0.75, 0.6, 0.5), Vector3(x + 0.35, 1.5, 0.0), _glass(), "glass", false)
				_b(n, Vector3(0.7, 0.3, 0.45), Vector3(x + 0.35, 1.12, 0.0), corn, "wood", false)
				_b(n, Vector3(0.75, 0.12, 0.5), Vector3(x + 0.35, 1.86, 0.0), red, "appliance", false)
				_solid(n, Vector3(0.75, 1.0, 0.5), Vector3(x + 0.35, 1.4, 0.0), "appliance")
				x += 0.85
			1:
				# Soda tower: nozzles, lit flavour badges, an ice bin under.
				_b(n, Vector3(0.48, 0.85, 0.55), Vector3(x + 0.24, 1.36, -0.02), black, "appliance")
				for j in 6:
					var col: Color = neon_cols[(j + i) % neon_cols.size()]
					_b(n, Vector3(0.06, 0.08, 0.005), Vector3(x + 0.03 + j * 0.075, 1.6, 0.26), _glow("badge", col, 0.8), "appliance", false)
					_cyl(n, 0.012, 0.06, Vector3(x + 0.03 + j * 0.075, 1.32, 0.22), metal)
				x += 0.6
			3:
				# Hot dog roller and a stack of cups.
				_b(n, Vector3(0.6, 0.18, 0.4), Vector3(x + 0.3, 1.03, 0.02), metal, "appliance", false)
				for j in 6:
					_cyl(n, 0.025, 0.5, Vector3(x + 0.3, 1.13, -0.12 + j * 0.05), k.flat("hotdog", Color(0.7, 0.3, 0.15), 0.6))
				for j in 3:
					_cyl(n, 0.05, 0.45, Vector3(x + 0.7 + j * 0.12, 1.16, -0.1), k.flat("cup_white", Color(0.95, 0.94, 0.9), 0.5))
				x += 1.1
		i += 1


## The front counter: a lit candy case on a 36 in counter, registers on top,
## a kick plate on the customer side.
func concession_front(n: Node3D, w: float, d: float) -> void:
	var face := k.flat("concession_face", [Color(0.12, 0.12, 0.14), Color(0.55, 0.08, 0.1), Color(0.1, 0.15, 0.3)][rng.randi() % 3], 0.35, 0.1)
	_b(n, Vector3(w, 0.92, d), Vector3(0, 0.46, 0), face, "cabinet")
	_b(n, Vector3(w + 0.04, 0.04, d + 0.04), Vector3(0, 0.94, 0), stone_top, "porcelain", false)
	_b(n, Vector3(w, 0.08, 0.01), Vector3(0, 0.04, d / 2.0 + 0.005), metal, "cabinet", false)
	# A neon strip along the counter front.
	_b(n, Vector3(w - 0.1, 0.03, 0.01), Vector3(0, 0.7, d / 2.0 + 0.006), _glow("counter_strip", neon_cols[rng.randi() % neon_cols.size()], 2.0), "cabinet", false)
	var cases := maxi(1, int(w / 2.2))
	for i in cases:
		var cx := -w / 2.0 + w * (i + 0.5) / cases
		var cw := w / cases - 0.6
		if i % 2 == 0:
			# Candy case: glass box with rows of boxes, lit inside.
			_b(n, Vector3(cw, 0.36, d * 0.6), Vector3(cx, 1.14, 0.05), _glass(), "glass", false)
			for row in 2:
				for j in int(cw / 0.12):
					var col: Color = neon_cols[(i + j + row) % neon_cols.size()]
					_b(n, Vector3(0.09, 0.13, 0.04), Vector3(cx - cw / 2.0 + 0.06 + j * 0.12, 1.03 + row * 0.15, 0.05 - row * 0.08), k.flat("candy_%d" % ((i + j + row) % 6), col.darkened(0.2), 0.5), "wood", false)
		# Register and card reader at each station.
		_monitor(n, Vector3(cx + cw / 2.0 + 0.1, 0.96, -d / 4.0), 180.0)
		_b(n, Vector3(0.08, 0.12, 0.05), Vector3(cx + cw / 2.0 + 0.3, 1.02, d / 4.0), black, "appliance", false)


## Hung over the back counter: lit menu boards.
func menu_board(n: Node3D, w: float) -> void:
	var panels := maxi(1, int(w / 1.4))
	var pw := w / panels - 0.08
	for i in panels:
		var x := -w / 2.0 + w * (i + 0.5) / panels
		_b(n, Vector3(pw + 0.04, 0.84, 0.06), Vector3(x, 2.75, 0.03), black, "crt", false)
		if i % 2 == 1:     # a poster, turned to fit the board's height
			_b(n, Vector3(pw, 0.78, 0.005), Vector3(x, 2.75, 0.063), k.flat("poster_backing", Color(0.05, 0.05, 0.06), 0.6), "glass", false)
			_poster_face(n, 0.78 / 1.48, 0.78, Vector3(x, 2.75, 0.0665), poster_mat())
		else:
			_b(n, Vector3(pw, 0.78, 0.005), Vector3(x, 2.75, 0.063), _glow("menu", [Color(0.95, 0.85, 0.6), Color(0.9, 0.3, 0.2), Color(0.25, 0.3, 0.6)][i % 3], 0.9), "glass", false)


## A return panel closing off the end of the concession stand.
func counter_end(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.92, d), Vector3(0, 0.46, 0), wood, "cabinet")
	_b(n, Vector3(w + 0.02, 0.04, d + 0.02), Vector3(0, 0.94, 0), stone_top, "porcelain", false)


## A popcorn cart on wheels (small theaters).
func popcorn_cart(n: Node3D, w: float, d: float) -> void:
	var red := k.flat("popcorn_red", Color(0.75, 0.08, 0.08), 0.4, 0.2)
	_b(n, Vector3(w, 0.8, d), Vector3(0, 0.45, 0), red, "appliance")
	_b(n, Vector3(w, 0.6, d), Vector3(0, 1.15, 0), _glass(), "glass", false)
	_b(n, Vector3(w - 0.05, 0.3, d - 0.05), Vector3(0, 0.98, 0), _glow("popcorn", Color(1.0, 0.85, 0.35), 0.9), "wood", false)
	_b(n, Vector3(w + 0.05, 0.15, d + 0.05), Vector3(0, 1.52, 0), red, "appliance", false)
	_solid(n, Vector3(w, 1.6, d), Vector3(0, 0.8, 0), "appliance")
	for s in [-1.0, 1.0]:
		_cyl(n, 0.08, 0.03, Vector3(s * w * 0.4, 0.08, d * 0.45), black)


## Pic'n'Mix: a wall of angled candy bins with scoops, a scale and bags.
func pick_n_mix(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.85, d), Vector3(0, 0.425, 0), wood, "cabinet")
	_b(n, Vector3(w, 1.2, 0.08), Vector3(0, 1.45, -d / 2.0 + 0.04), wood, "cabinet", false)
	_b(n, Vector3(w, 0.12, 0.3), Vector3(0, 2.1, -d / 2.0 + 0.15), _glow("pnm_sign", neon_cols[rng.randi() % neon_cols.size()], 1.4), "wood", false)
	var cols := maxi(2, int(w / 0.28))
	for row in 4:
		for j in cols:
			var col: Color = neon_cols[(j * 3 + row * 5) % neon_cols.size()]
			var x := -w / 2.0 + w * (j + 0.5) / cols
			var y := 0.95 + row * 0.27
			var z := -d / 2.0 + 0.2 + (3 - row) * 0.06
			_b(n, Vector3(w / cols - 0.03, 0.22, 0.22), Vector3(x, y, z), _glass(), "glass", false)
			_b(n, Vector3(w / cols - 0.05, 0.12, 0.18), Vector3(x, y - 0.04, z), k.flat("candy_%d" % ((j * 3 + row * 5) % 6), col.darkened(0.15), 0.5), "wood", false)
	_solid(n, Vector3(w, 2.0, d), Vector3(0, 1.0, 0), "cabinet")


## Self-serve ticket kiosk: a pedestal with a lit screen.
func ticket_kiosk(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.05, d), Vector3(0, 0.525, 0), k.flat("kiosk_white", Color(0.92, 0.92, 0.9), 0.35), "appliance")
	_b(n, Vector3(w, 0.55, 0.1), Vector3(0, 1.32, -d / 2.0 + 0.1), k.flat("kiosk_white", Color(0.92, 0.92, 0.9), 0.35), "appliance", false)
	_b(n, Vector3(w - 0.08, 0.45, 0.005), Vector3(0, 1.32, -d / 2.0 + 0.153), glow, "glass", false)
	_b(n, Vector3(w, 0.1, 0.04), Vector3(0, 1.7, -d / 2.0 + 0.1), _glow("kiosk_top", Color(0.9, 0.2, 0.25), 1.2), "appliance", false)


## The ticket taker's podium.
func ticket_podium(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.05, d), Vector3(0, 0.525, 0), k.flat("podium_black", Color(0.1, 0.1, 0.11), 0.4), "cabinet")
	_b(n, Vector3(w + 0.05, 0.04, d + 0.08), Vector3(0, 1.07, 0.02), metal, "cabinet", false)
	_b(n, Vector3(0.12, 0.08, 0.16), Vector3(0.1, 1.13, 0), black, "appliance", false)


# ------------------------------------------------------------------ games and decor

## Upright arcade cabinet: lit marquee, screen, control panel.
func arcade_cabinet(n: Node3D, w: float, d: float) -> void:
	var body := k.flat("arcade_%d" % (rng.randi() % 4), [Color(0.1, 0.1, 0.12), Color(0.15, 0.2, 0.45), Color(0.45, 0.1, 0.1), Color(0.2, 0.2, 0.22)][rng.randi() % 4], 0.5)
	_b(n, Vector3(w, 1.75, d * 0.7), Vector3(0, 0.875, -d * 0.15), body, "cabinet")
	_b(n, Vector3(w, 0.15, d * 0.45), Vector3(0, 0.95, d * 0.25), body, "cabinet", false)
	_b(n, Vector3(w - 0.1, 0.4, 0.005), Vector3(0, 1.3, d * 0.2 + 0.003), _glow("arcade_screen", neon_cols[rng.randi() % neon_cols.size()].darkened(0.3), 1.2), "glass", false)
	_b(n, Vector3(w - 0.04, 0.16, 0.005), Vector3(0, 1.66, d * 0.2 + 0.005), _glow("arcade_marquee", neon_cols[rng.randi() % neon_cols.size()], 1.6), "glass", false)
	for j in 2:
		_cyl(n, 0.02, 0.08, Vector3(-0.15 + j * 0.3, 1.06, d * 0.3), black)


## Claw machine: glass box of plush, a lit marquee, the claw on its gantry.
func claw_machine(n: Node3D, w: float, d: float) -> void:
	var body := k.flat("claw_body", [Color(0.85, 0.2, 0.45), Color(0.2, 0.55, 0.85), Color(0.95, 0.75, 0.2)][rng.randi() % 3], 0.4)
	_b(n, Vector3(w, 0.85, d), Vector3(0, 0.425, 0), body, "cabinet")
	_b(n, Vector3(w, 0.9, d), Vector3(0, 1.3, 0), _glass(), "glass", false)
	_b(n, Vector3(w, 0.2, d), Vector3(0, 1.85, 0), _glow("claw_top", neon_cols[rng.randi() % neon_cols.size()], 1.5), "cabinet", false)
	for j in 10:
		_ball(n, 0.09, 0.16, Vector3(rng.randf_range(-w * 0.35, w * 0.35), 0.95, rng.randf_range(-d * 0.35, d * 0.35)), k.flat("plush_%d" % (j % 5), neon_cols[j % neon_cols.size()].lightened(0.2), 0.95))
	_b(n, Vector3(0.05, 0.25, 0.05), Vector3(0.1, 1.6, 0.05), metal, "steel", false)
	_solid(n, Vector3(w, 1.95, d), Vector3(0, 0.975, 0), "cabinet")


## Hung: a lit poster case (one sheet, 27 x 40 in, in a chrome frame).
func poster_case(n: Node3D, w: float) -> void:
	var h := w * 1.48
	_b(n, Vector3(w + 0.1, h + 0.1, 0.08), Vector3(0, 1.55, 0.04), metal, "sheet_metal", false)
	_b(n, Vector3(w, h, 0.005), Vector3(0, 1.55, 0.083), k.flat("poster_backing", Color(0.05, 0.05, 0.06), 0.6), "glass", false)
	_poster_face(n, w, h, Vector3(0, 1.55, 0.0865), poster_mat())


## A cardboard standee: a poster on a stand.
func standee(n: Node3D, w: float, d: float) -> void:
	var h := w * 1.48
	_b(n, Vector3(w, h, 0.02), Vector3(0, h / 2.0 + 0.05, 0), k.flat("cardboard", Color(0.62, 0.55, 0.42), 0.95), "wood", false, 0.0)
	_poster_face(n, w, h, Vector3(0, h / 2.0 + 0.05, 0.0105), poster_mat())
	_b(n, Vector3(w, 0.05, d), Vector3(0, 0.025, 0), k.flat("standee_base", Color(0.15, 0.15, 0.16), 0.8), "wood", false)
	_solid(n, Vector3(w, h, d), Vector3(0, h / 2.0, 0), "wood")


## Hung high: neon wall art (a film reel, a strip of film, stars or a zigzag).
func neon_art(n: Node3D, w: float, kind := -1) -> void:
	if kind < 0:
		kind = rng.randi() % 4
	var c: Color = neon_cols[rng.randi() % neon_cols.size()]
	var c2: Color = neon_cols[rng.randi() % neon_cols.size()]
	var m := _glow("neon", c, 3.0)
	var m2 := _glow("neon", c2, 3.0)
	var y := 3.4
	var t := 0.04
	match kind:
		0:
			# Film reel: a ring with five holes.
			var rr := w * 0.3
			for i in 24:
				var a := TAU * i / 24.0
				_b(n, Vector3(rr * 0.28, t, t), Vector3(cos(a) * rr, y + sin(a) * rr, 0.03), m, "sheet_metal", false, 0.0).rotation.z = a + PI / 2.0
			for i in 5:
				var a := TAU * i / 5.0 + 0.3
				_ball(n, rr * 0.18, rr * 0.36, Vector3(cos(a) * rr * 0.55, y + sin(a) * rr * 0.55, 0.03), m2)
		1:
			# Film strip: two rails and frames, on a slant.
			var L := w
			var holder := Node3D.new()
			holder.position = Vector3(0, y, 0.03)
			holder.rotation.z = 0.25
			n.add_child(holder)
			for s in [-1.0, 1.0]:
				_b(holder, Vector3(L, t, t), Vector3(0, s * 0.3, 0), m, "sheet_metal", false)
			for i in int(L / 0.5) + 1:
				_b(holder, Vector3(t, 0.6, t), Vector3(-L / 2.0 + i * 0.5, 0, 0), m2, "sheet_metal", false)
		2:
			# Stars.
			for i in 4:
				var cx := -w / 2.0 + w * (i + 0.5) / 4.0
				var cy := y + (0.3 if i % 2 == 0 else -0.2)
				for j in 5:
					var a := TAU * j / 5.0
					var b := _b(n, Vector3(0.45, t, t), Vector3(cx, cy, 0.03), m if i % 2 == 0 else m2, "sheet_metal", false)
					b.rotation.z = a
		_:
			# Zigzag lightning.
			for i in 6:
				var b := _b(n, Vector3(w / 6.0 * 1.25, t, t), Vector3(-w / 2.0 + w * (i + 0.5) / 6.0, y + (0.25 if i % 2 == 0 else -0.25), 0.03), m, "sheet_metal", false)
				b.rotation.z = 0.6 if i % 2 == 0 else -0.6


## A tall bar table.
func high_top(n: Node3D, w: float, _d: float) -> void:
	_cyl(n, w * 0.45, 0.04, Vector3(0, 1.05, 0), stone_top)
	_cyl(n, 0.04, 1.03, Vector3(0, 0.52, 0), metal)
	_cyl(n, 0.22, 0.03, Vector3(0, 0.015, 0), metal)
	_solid(n, Vector3(w * 0.7, 1.07, w * 0.7), Vector3(0, 0.535, 0), "wood")


## A trash cabinet with a swing lid (lobby and corridors).
func trash_cabinet(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.0, d), Vector3(0, 0.5, 0), k.flat("trash_cab", Color(0.18, 0.18, 0.2), 0.5), "cabinet")
	_b(n, Vector3(w * 0.6, 0.2, 0.01), Vector3(0, 0.82, d / 2.0 + 0.005), metal, "sheet_metal", false)


## Hung over an auditorium door: the screen number in a lit box and, on the amber
## strip under it, the title of what's playing.
func screen_number(n: Node3D, w: float, num := 1, col := Color(1, 1, 1), title := "") -> void:
	_b(n, Vector3(w, 0.42, 0.06), Vector3(0, 2.62, 0.03), black, "sheet_metal", false)
	var strip: Material = _glow("ledstrip", Color(1.0, 0.5, 0.1), 1.4) if title == "" else k.flat("ledstrip_dark", Color(0.06, 0.03, 0.02), 0.3)
	_b(n, Vector3(w - 0.06, 0.12, 0.005), Vector3(0, 2.5, 0.063), strip, "glass", false)
	var l := Label3D.new()
	l.text = str(num)
	l.font_size = 96
	l.pixel_size = 0.0025
	l.modulate = col
	l.outline_size = 0
	l.position = Vector3(0, 2.7, 0.065)
	n.add_child(l)
	if title != "":
		var t := Label3D.new()
		t.text = title
		t.font_size = 40
		t.pixel_size = 0.0015
		t.width = (w - 0.1) / 0.0015
		t.autowrap_mode = TextServer.AUTOWRAP_OFF
		t.modulate = Color(1.0, 0.66, 0.22)
		t.shaded = false
		t.outline_size = 0
		t.position = Vector3(0, 2.5, 0.068)
		t.name = "Title"
		n.add_child(t)


# ------------------------------------------------------------------ the booth

## A digital cinema projector on its pedestal, lens toward +Z (the port).
func projector(n: Node3D, w: float, d: float) -> void:
	var grey := k.flat("projector_grey", Color(0.3, 0.31, 0.33), 0.4, 0.3)
	_b(n, Vector3(w * 0.8, 0.95, d * 0.7), Vector3(0, 0.475, -d * 0.1), black, "steel")
	_b(n, Vector3(w, 0.5, d), Vector3(0, 1.2, 0), grey, "steel")
	_cyl(n, 0.1, 0.2, Vector3(w * 0.2, 1.2, d / 2.0 + 0.08), black)
	var lens := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.06
	cm.height = 0.02
	lens.mesh = cm
	lens.material_override = _glow("lens", Color(0.85, 0.9, 1.0), 4.0)
	lens.rotation.x = PI / 2.0
	lens.position = Vector3(w * 0.2, 1.2, d / 2.0 + 0.19)
	n.add_child(lens)
	_cyl(n, 0.08, 0.6, Vector3(-w * 0.25, 1.75, -d * 0.2), metal)       # exhaust duct up


## A three-deck film platter (from the 35 mm days, still standing in the booth).
func film_platter(n: Node3D, w: float, _d: float) -> void:
	_cyl(n, 0.06, 1.7, Vector3(0, 0.85, 0), metal)
	for i in 3:
		_cyl(n, w * 0.48, 0.02, Vector3(0, 0.45 + i * 0.5, 0), metal)
		if rng.randf() < 0.6:
			_cyl(n, w * rng.randf_range(0.25, 0.42), 0.035, Vector3(0, 0.48 + i * 0.5, 0), k.flat("film", Color(0.12, 0.1, 0.08), 0.3))
	_solid(n, Vector3(w * 0.9, 1.7, w * 0.9), Vector3(0, 0.85, 0), "steel")


## Film cans stacked on a cart.
func film_cans(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.75, d), Vector3(0, 0.375, 0), metal, "steel")
	for i in 5:
		_cyl(n, 0.19, 0.06, Vector3(rng.randf_range(-0.1, 0.1), 0.78 + i * 0.065, rng.randf_range(-0.05, 0.05)), k.flat("film_can", Color(0.55, 0.56, 0.58), 0.4, 0.6))


# ------------------------------------------------------------------ seats

## One auditorium seat as a mesh with two surfaces (upholstery, frame), facing
## +Z, its origin on the floor at the middle of its footprint. kind "rocker":
## a 21 in rocker with a cup-holder arm on its left; "recliner": a 35 in power
## recliner with wide arms and a swivel tray.
func seat_mesh(kind: String, fabric_m: Material, frame_m: Material) -> ArrayMesh:
	var soft: Array = []
	var hard: Array = []
	if kind == "recliner":
		hard.append([Vector3(0.66, 0.36, 0.8), Vector3(0, 0.18, 0.02), 0.0])
		soft.append([Vector3(0.62, 0.14, 0.62), Vector3(0, 0.43, 0.08), 0.0])
		soft.append([Vector3(0.64, 0.74, 0.22), Vector3(0, 0.86, -0.3), -0.22])
		soft.append([Vector3(0.58, 0.2, 0.1), Vector3(0, 1.22, -0.36), -0.22])
		soft.append([Vector3(0.58, 0.18, 0.34), Vector3(0, 0.3, 0.36), 0.0])       # footrest, tucked
		for s in [-1.0, 1.0]:
			hard.append([Vector3(0.12, 0.62, 0.86), Vector3(s * 0.39, 0.31, -0.02), 0.0])
			soft.append([Vector3(0.13, 0.06, 0.6), Vector3(s * 0.39, 0.65, 0.0), 0.0])
		hard.append([Vector3(0.3, 0.02, 0.26), Vector3(0.39, 0.72, 0.28), 0.0])     # swivel tray
	else:
		hard.append([Vector3(0.05, 0.62, 0.55), Vector3(-0.255, 0.31, -0.02), 0.0])
		hard.append([Vector3(0.07, 0.04, 0.5), Vector3(-0.255, 0.63, 0.0), 0.0])
		hard.append([Vector3(0.09, 0.08, 0.09), Vector3(-0.255, 0.62, 0.23), 0.0])  # cup holder
		soft.append([Vector3(0.46, 0.11, 0.46), Vector3(0, 0.44, 0.06), 0.0])
		soft.append([Vector3(0.47, 0.62, 0.1), Vector3(0, 0.8, -0.2), -0.2])
		hard.append([Vector3(0.47, 0.6, 0.03), Vector3(0, 0.79, -0.265), -0.2])
		hard.append([Vector3(0.44, 0.04, 0.4), Vector3(0, 0.37, 0.06), 0.0])
	var mesh := ArrayMesh.new()
	for part: Array in [[soft, fabric_m], [hard, frame_m]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for b: Array in part[0]:
			var bm := BoxMesh.new()
			bm.size = b[0]
			var xf := Transform3D(Basis(Vector3.RIGHT, b[2]), b[1])
			st.append_from(bm, 0, xf)
		mesh = st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, part[1])
	return mesh
