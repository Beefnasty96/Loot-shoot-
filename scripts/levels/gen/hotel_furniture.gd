class_name HotelFurniture
extends HospitalExtras
## Hotel fittings, built like Furniture (each piece centred on its node, origin on the
## floor, back against the wall at -Z, front toward +Z): the guest room (beds with tall
## headboards, the nightstand and its lamp, the long dresser with the TV on it, the desk,
## an armchair, the luggage rack, the air conditioner under the window, drapes), the guest
## bathroom (vanity and mirror, the tub and its curtain, towels), the front desk and the
## key rack behind it, bell carts, housekeeping carts, the laundry's big machines, the
## breakfast buffet and its tables, the fitness room, and the pool deck (loungers,
## umbrella tables, palms).
## Sizes: queen bed 60 x 80 in, king 76 x 80 in, nightstand 24 in, dresser 20 in deep,
## tub 60 x 30 in, vanity 34 in high, front desk 42 in, a bell cart 24 x 48 in,
## a through-the-wall air conditioner 42 x 16 in.

var accent: Material            ## The hotel's colour: bed runners, chairs, the desk's front band.
var accent2: Material
var duvet: Material
var towel: Material
var headboard: Material
var brass_m: Material
var chrome_m: Material
var stone: Material
var carpet_red: Material
var canvas: Material
var dark_glass: Material


func _init(kit: LevelKit, r: RandomNumberGenerator) -> void:
	super(kit, r)
	accent = k.flat("hotel_accent", Color(0.16, 0.24, 0.42), 0.9)
	accent2 = k.flat("hotel_accent2", Color(0.7, 0.62, 0.45), 0.9)
	duvet = k.flat("hotel_duvet", Color(0.95, 0.95, 0.93), 0.95)
	towel = k.flat("hotel_towel", Color(0.96, 0.96, 0.95), 1.0)
	headboard = wood
	brass_m = k.flat("brass", Color(0.78, 0.62, 0.25), 0.35, 0.8)
	chrome_m = k.flat("hotel_chrome", Color(0.78, 0.8, 0.82), 0.2, 0.85)
	stone = k.flat("hotel_stone", Color(0.8, 0.77, 0.7), 0.3)
	carpet_red = k.flat("cart_carpet", Color(0.5, 0.1, 0.12), 1.0)
	canvas = k.flat("laundry_canvas", Color(0.88, 0.86, 0.78), 1.0)
	dark_glass = k.flat("hotel_dark_glass", Color(0.1, 0.13, 0.15), 0.1, 0.4)


func _cone(n: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, m: Material, seg := 12) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bot
	mesh.height = h
	mesh.radial_segments = seg
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	n.add_child(mi)
	return mi


func _suitcase(n: Node3D, at: Vector3, size: Vector3, rot := 0.0) -> void:
	var cols: Array = [Color(0.12, 0.12, 0.14), Color(0.35, 0.12, 0.12), Color(0.14, 0.22, 0.36), Color(0.3, 0.27, 0.2), Color(0.18, 0.3, 0.22)]
	var c: Color = cols[rng.randi() % cols.size()]
	var b := _b(n, size, at + Vector3(0, size.y / 2.0, 0), k.flat("suitcase_%s" % c.to_html(), c, 0.7), "upholstery", false, rot)
	k.box(Vector3(size.x * 0.3, 0.03, 0.03), Vector3(0, size.y / 2.0 + 0.015, 0), black, "wood", 0.0, false, b)


# ------------------------------------------------------------------ the guest room

## A hotel bed: the box base, the mattress under a white duvet, a runner across the foot
## in the hotel's colour, pillows, and a headboard up the wall wider than the bed.
func hotel_bed(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w - 0.06, 0.28, d - 0.1), Vector3(0, 0.14, 0.02), headboard, "wood")
	_b(n, Vector3(w, 0.3, d - 0.06), Vector3(0, 0.43, 0.03), duvet, "mattress")
	_b(n, Vector3(w + 0.02, 0.022, 0.5), Vector3(0, 0.592, d / 2.0 - 0.42), accent, "mattress", false)
	_b(n, Vector3(w + 0.12, 1.25, 0.06), Vector3(0, 0.625, -d / 2.0 + 0.03), headboard, "wood")
	var pillows := 2 if w < 1.8 else 3
	for i in pillows:
		var px := (i - (pillows - 1) / 2.0) * (w / pillows)
		_b(n, Vector3(w / pillows - 0.08, 0.13, 0.38), Vector3(px, 0.64, -d / 2.0 + 0.3), duvet, "mattress", false)
	if rng.randf() < 0.35:      # a made bed with its accent cushion
		_b(n, Vector3(0.42, 0.14, 0.2), Vector3(0, 0.66, -d / 2.0 + 0.56), accent2, "mattress", false)


## The nightstand between the beds: a drawer, the phone, the clock radio. (Its lamp is a
## light fixture the map hangs over it.)
func hotel_nightstand(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.6, d), Vector3(0, 0.3, 0), headboard, "cabinet")
	_b(n, Vector3(w - 0.08, 0.005, 0.01), Vector3(0, 0.42, d / 2.0 + 0.002), black, "wood", false)
	_b(n, Vector3(0.2, 0.07, 0.2), Vector3(-w * 0.22, 0.635, 0.04), k.flat("hotel_phone", Color(0.82, 0.78, 0.68), 0.5), "appliance", false)
	_b(n, Vector3(0.18, 0.08, 0.1), Vector3(w * 0.22, 0.64, 0.08), black, "appliance", false)


## The long dresser across from the beds with the TV on it (and the ice bucket on its tray).
func hotel_dresser(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.76, d), Vector3(0, 0.38, 0), headboard, "cabinet")
	_b(n, Vector3(w + 0.02, 0.03, d + 0.02), Vector3(0, 0.775, 0), headboard, "wood", false)
	var cols := maxi(2, int(w / 0.55))
	for i in cols:
		for j in 2:
			_b(n, Vector3(w / cols - 0.06, 0.006, 0.01), Vector3(-w / 2.0 + w * (i + 0.5) / cols, 0.25 + j * 0.28, d / 2.0 + 0.003), black, "wood", false)
	crt(n, 0.62, Vector3(-w * 0.18, 0.79, 0))
	if w > 1.3:
		_b(n, Vector3(0.3, 0.015, 0.22), Vector3(w * 0.3, 0.797, 0.02), black, "wood", false)
		_cyl(n, 0.085, 0.16, Vector3(w * 0.3, 0.88, 0.02), chrome_m)


## A writing desk with its lamp and chair (d includes room for the chair pulled out).
func hotel_desk(n: Node3D, w: float, d: float) -> void:
	var dd := d - 0.4
	var z0 := -d / 2.0 + dd / 2.0
	_b(n, Vector3(w, 0.05, dd), Vector3(0, 0.74, z0), headboard, "wood")
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(0.04, 0.72, dd - 0.04), Vector3(s * (w / 2.0 - 0.03), 0.36, z0), headboard, "wood", false)
	_b(n, Vector3(w - 0.08, 0.3, 0.02), Vector3(0, 0.56, z0 - dd / 2.0 + 0.03), headboard, "wood", false)
	_cyl(n, 0.05, 0.32, Vector3(w * 0.32, 0.92, z0 - 0.08), brass_m)
	_cone(n, 0.1, 0.16, 0.18, Vector3(w * 0.32, 1.14, z0 - 0.08), k.flat("shade", Color(0.95, 0.9, 0.78)), 10)
	_b(n, Vector3(0.22, 0.01, 0.28), Vector3(-w * 0.15, 0.77, z0 + 0.02), k.flat("notepad", Color(0.93, 0.93, 0.9), 0.8), "wood", false, 8.0)
	chair(n, accent, Vector3(0, 0, d / 2.0 - 0.25), 180.0)


## An upholstered armchair in the hotel's colour.
func armchair(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.42, d), Vector3(0, 0.21, 0), accent, "upholstery")
	_b(n, Vector3(w, 0.45, 0.18), Vector3(0, 0.64, -d / 2.0 + 0.09), accent, "upholstery")
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(0.14, 0.2, d - 0.1), Vector3(s * (w / 2.0 - 0.07), 0.52, 0.05), accent, "upholstery", false)
	_b(n, Vector3(w - 0.3, 0.1, d - 0.26), Vector3(0, 0.47, 0.06), accent2, "upholstery", false)


## A folding luggage rack, sometimes with a suitcase on it.
func luggage_rack(n: Node3D, w: float, d: float) -> void:
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(0.03, 0.5, 0.03), Vector3(s * (w / 2.0 - 0.03), 0.25, -d / 2.0 + 0.04), headboard, "wood", false)
		_b(n, Vector3(0.03, 0.5, 0.03), Vector3(s * (w / 2.0 - 0.03), 0.25, d / 2.0 - 0.04), headboard, "wood", false)
		_b(n, Vector3(0.03, 0.03, d), Vector3(s * (w / 2.0 - 0.03), 0.5, 0), headboard, "wood", false)
	for i in 3:
		_b(n, Vector3(w - 0.06, 0.008, 0.05), Vector3(0, 0.505, -d / 2.0 + d * (i + 0.5) / 3.0), black, "upholstery", false)
	_solid(n, Vector3(w, 0.5, d), Vector3(0, 0.25, 0), "wood")
	if rng.randf() < 0.55:
		_suitcase(n, Vector3(0, 0.51, 0), Vector3(w - 0.08, 0.24, d - 0.06))


## The air conditioner through the wall under the window: the beige case, the grille on
## top, the control flap.
func ptac(n: Node3D, w: float, d: float) -> void:
	var beige := k.flat("ptac_beige", Color(0.86, 0.83, 0.74), 0.6)
	_b(n, Vector3(w, 0.42, d), Vector3(0, 0.23, 0), beige, "sheet_metal")
	_b(n, Vector3(w - 0.08, 0.012, d - 0.08), Vector3(0, 0.446, 0), k.flat("ptac_grille", Color(0.4, 0.39, 0.36), 0.6), "sheet_metal", false)
	_b(n, Vector3(0.24, 0.06, 0.012), Vector3(w / 2.0 - 0.2, 0.36, d / 2.0 + 0.004), k.flat("ptac_flap", Color(0.7, 0.67, 0.6), 0.6), "sheet_metal", false)


## Drapes drawn back either side of a window, on a rod. (Hung: w = the window's width.)
func drapes(n: Node3D, w: float) -> void:
	_b(n, Vector3(w + 0.7, 0.03, 0.03), Vector3(0, 2.36, 0.07), brass_m, "wood", false)
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(0.42, 2.15, 0.07), Vector3(s * (w / 2.0 + 0.12), 1.28, 0.06), accent, "upholstery", false)
	_b(n, Vector3(w + 0.6, 0.22, 0.09), Vector3(0, 2.32, 0.07), accent2, "upholstery", false)


## The open closet by the door: the shelf, the rod with its hangers, the ironing board
## leaning in the corner, the little safe on the shelf.
func hotel_closet(n: Node3D, w: float, d: float) -> void:
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(0.03, 1.95, d), Vector3(s * (w / 2.0 - 0.015), 0.975, 0), headboard, "cabinet")
	_b(n, Vector3(w - 0.06, 0.03, d), Vector3(0, 1.72, 0), headboard, "wood", false)
	_b(n, Vector3(w - 0.06, 0.02, 0.02), Vector3(0, 1.6, 0), chrome_m, "steel", false)
	var hangers := int((w - 0.3) / 0.14)
	for i in hangers:
		_b(n, Vector3(0.008, 0.2, 0.38), Vector3(-w / 2.0 + 0.2 + i * 0.14, 1.49, 0), headboard, "wood", false)
	_b(n, Vector3(0.32, 1.35, 0.04), Vector3(w / 2.0 - 0.22, 0.7, -d / 2.0 + 0.06), k.flat("iron_board", Color(0.6, 0.66, 0.72), 0.8), "sheet_metal", false)
	_b(n, Vector3(0.36, 0.22, 0.3), Vector3(-w / 2.0 + 0.24, 1.845, -0.05), k.flat("room_safe", Color(0.2, 0.21, 0.22), 0.4, 0.5), "steel", false)
	_solid(n, Vector3(w, 0.1, d), Vector3(0, 1.72, 0), "wood")


## The refreshment cabinet: a small fridge below, the microwave and the coffee maker on top.
func refreshment_center(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.85, d), Vector3(0, 0.425, 0), headboard, "cabinet")
	_b(n, Vector3(w - 0.1, 0.6, 0.012), Vector3(0, 0.36, d / 2.0 + 0.004), black, "appliance", false)
	_b(n, Vector3(0.46, 0.27, 0.34), Vector3(-w * 0.12, 0.985, -0.03), black, "appliance", false)
	_b(n, Vector3(0.16, 0.26, 0.18), Vector3(w * 0.3, 0.98, 0), black, "appliance", false)


## A sleeper sofa and its table for a suite's sitting area are Furniture's sofa and
## coffee_table; this is the wet bar along its wall.
func wet_bar(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.86, d - 0.04), Vector3(0, 0.43, -0.02), headboard, "cabinet")
	_b(n, Vector3(w + 0.02, 0.04, d), Vector3(0, 0.88, 0), stone, "porcelain", false)
	_b(n, Vector3(0.4, 0.02, 0.32), Vector3(w * 0.22, 0.9, 0), chrome_m, "sheet_metal", false)
	_b(n, Vector3(0.46, 0.27, 0.34), Vector3(-w * 0.22, 1.035, -0.03), black, "appliance", false)
	_b(n, Vector3(w, 0.6, 0.3), Vector3(0, 1.85, -d / 2.0 + 0.15), headboard, "cabinet")


# ------------------------------------------------------------------ the guest bathroom

## The vanity: the cabinet, the stone top and its bowl, the tap, the mirror up the wall,
## folded towels and the tissue box.
func hotel_vanity(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.8, d - 0.04), Vector3(0, 0.4, -0.02), headboard, "cabinet")
	_b(n, Vector3(w + 0.02, 0.04, d), Vector3(0, 0.82, 0), stone, "porcelain", false)
	_b(n, Vector3(0.42, 0.012, 0.3), Vector3(0, 0.842, 0.02), porcelain, "porcelain", false)
	_b(n, Vector3(0.04, 0.14, 0.04), Vector3(0, 0.91, -d / 2.0 + 0.09), chrome_m, "steel", false)
	_b(n, Vector3(0.03, 0.03, 0.14), Vector3(0, 0.97, -d / 2.0 + 0.14), chrome_m, "steel", false)
	_b(n, Vector3(w - 0.06, 0.95, 0.02), Vector3(0, 1.5, -d / 2.0 + 0.012), mirror, "glass", false)
	if w > 0.75:
		_b(n, Vector3(0.22, 0.1, 0.16), Vector3(-w / 2.0 + 0.16, 0.89, 0), towel, "upholstery", false)
		_b(n, Vector3(0.12, 0.1, 0.12), Vector3(w / 2.0 - 0.12, 0.89, -0.04), k.flat("tissue_box", Color(0.75, 0.68, 0.5), 0.6), "wood", false)


## The toilet and its roll.
func hotel_toilet(n: Node3D, w: float, d: float) -> void:
	toilet(n, w, d)
	_b(n, Vector3(0.11, 0.11, 0.1), Vector3(w / 2.0 - 0.02, 0.62, -d / 2.0 + 0.06), towel, "upholstery", false)


## The tub across the end of the bathroom: the rod, the curtain drawn part way, the
## shower head, a towel over the edge.
func hotel_tub(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.5, d), Vector3(0, 0.25, 0), porcelain, "porcelain")
	_b(n, Vector3(w - 0.12, 0.02, d - 0.12), Vector3(0, 0.505, 0), k.flat("tub_in", Color(0.85, 0.88, 0.9), 0.1), "porcelain", false)
	_b(n, Vector3(w, 0.025, 0.025), Vector3(0, 1.98, d / 2.0 - 0.03), chrome_m, "steel", false)
	var cw := w * rng.randf_range(0.35, 0.6)
	var left := rng.randf() < 0.5
	_b(n, Vector3(cw, 1.45, 0.03), Vector3((-w / 2.0 + cw / 2.0) if left else (w / 2.0 - cw / 2.0), 1.25, d / 2.0 - 0.03), k.flat("shower_curtain", Color(0.93, 0.93, 0.9), 0.9), "upholstery", false)
	var hx := (w / 2.0 - 0.06) if left else (-w / 2.0 + 0.06)
	_b(n, Vector3(0.1, 0.05, 0.1), Vector3(hx, 1.95, 0), chrome_m, "steel", false)
	_b(n, Vector3(0.03, 0.03, 0.14), Vector3(hx, 0.75, 0), chrome_m, "steel", false)


## A chrome shelf of folded towels with a bar under it. (Hung.)
func towel_shelf(n: Node3D, w: float) -> void:
	_b(n, Vector3(w, 0.015, 0.22), Vector3(0, 1.62, 0.11), chrome_m, "steel", false)
	_b(n, Vector3(w, 0.015, 0.015), Vector3(0, 1.45, 0.16), chrome_m, "steel", false)
	var stacks := maxi(1, int(w / 0.3))
	for i in stacks:
		_b(n, Vector3(0.24, 0.12, 0.18), Vector3(-w / 2.0 + w * (i + 0.5) / stacks, 1.69, 0.11), towel, "upholstery", false)
	_b(n, Vector3(w * 0.5, 0.42, 0.02), Vector3(0, 1.24, 0.165), towel, "upholstery", false)


## The number by a guest room's door. (Hung.)
func room_number(n: Node3D, _w: float, text: String) -> void:
	_b(n, Vector3(0.2, 0.11, 0.012), Vector3(0, 1.55, 0.006), brass_m, "sheet_metal", false)
	var l := Label3D.new()
	l.text = text
	l.font_size = 56
	l.pixel_size = 0.0013
	l.outline_size = 0
	l.modulate = Color(0.1, 0.08, 0.05)
	l.position = Vector3(0, 1.55, 0.014)
	n.add_child(l)


## A framed sign with a line or two of text. (Hung.)
func wall_sign(n: Node3D, w: float, text: String, colour := Color(0.12, 0.16, 0.3)) -> void:
	var lines := text.count("\n") + 1
	var h := 0.16 + lines * 0.14
	_b(n, Vector3(w, h, 0.015), Vector3(0, 1.7, 0.008), k.flat("sign_board", Color(0.94, 0.93, 0.9), 0.6), "sheet_metal", false)
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.pixel_size = minf(0.0022, (w - 0.08) / (maxf(6.0, float(text.length()) / lines) * 26.0))
	l.outline_size = 0
	l.modulate = colour
	l.position = Vector3(0, 1.7, 0.017)
	n.add_child(l)


# ------------------------------------------------------------------ the lobby

## The front desk: the tall front with the hotel's band across it, the stone top, the
## clerks' work counter behind, two terminals, the bell.
func front_desk(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.08, 0.2), Vector3(0, 0.54, d / 2.0 - 0.1), headboard, "cabinet")
	_b(n, Vector3(w + 0.001, 0.22, 0.205), Vector3(0, 0.62, d / 2.0 - 0.1), accent, "cabinet", false)
	_b(n, Vector3(w + 0.06, 0.05, 0.38), Vector3(0, 1.105, d / 2.0 - 0.14), stone, "porcelain", false)
	_b(n, Vector3(w, 0.04, d - 0.2), Vector3(0, 0.76, -0.1), laminate, "wood")
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(0.05, 0.74, d - 0.2), Vector3(s * (w / 2.0 - 0.03), 0.37, -0.1), headboard, "cabinet", false)
	var posts := maxi(1, int(w / 1.6))
	for i in posts:
		var x := -w / 2.0 + w * (i + 0.5) / posts
		_monitor(n, Vector3(x, 0.78, -0.05), 180.0)
		_b(n, Vector3(0.42, 0.02, 0.15), Vector3(x, 0.79, -0.28), k.flat("beige_plastic", Color(0.86, 0.83, 0.74), 0.5), "appliance", false)
	_cyl(n, 0.045, 0.04, Vector3(w * 0.28, 1.15, d / 2.0 - 0.14), brass_m)
	_b(n, Vector3(0.18, 0.2, 0.1), Vector3(-w * 0.3, 1.23, d / 2.0 - 0.14), k.flat("brochures", Color(0.3, 0.55, 0.7), 0.6), "wood", false)


## The wall of key and mail slots behind the desk. (Hung.)
func key_rack(n: Node3D, w: float) -> void:
	var h := 1.1
	_b(n, Vector3(w, h, 0.12), Vector3(0, 1.55, 0.06), headboard, "cabinet", false)
	var cols := maxi(3, int(w / 0.16))
	var rows := 6
	for i in cols:
		for j in rows:
			if rng.randf() < 0.35:
				continue
			_b(n, Vector3(w / cols - 0.03, h / rows - 0.03, 0.01), Vector3(-w / 2.0 + w * (i + 0.5) / cols, 1.55 - h / 2.0 + h * (j + 0.5) / rows, 0.122), black, "wood", false)


## A brass bell cart: the carpeted deck, the posts bowed over to the hanging rail, bags.
func bell_cart(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.06, d), Vector3(0, 0.2, 0), brass_m, "sheet_metal")
	_b(n, Vector3(w - 0.06, 0.012, d - 0.06), Vector3(0, 0.236, 0), carpet_red, "upholstery", false)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_b(n, Vector3(0.03, 1.55, 0.03), Vector3(sx * (w / 2.0 - 0.03), 0.98, sz * (d / 2.0 - 0.03)), brass_m, "steel", false)
			_cyl(n, 0.06, 0.05, Vector3(sx * (w / 2.0 - 0.1), 0.06, sz * (d / 2.0 - 0.08)), black)
		_b(n, Vector3(0.03, 0.03, d - 0.03), Vector3(sx * (w / 2.0 - 0.03), 1.75, 0), brass_m, "steel", false)
	_b(n, Vector3(w - 0.03, 0.03, 0.03), Vector3(0, 1.75, 0), brass_m, "steel", false)
	_solid(n, Vector3(w, 0.1, d), Vector3(0, 1.75, 0), "steel")
	if rng.randf() < 0.65:
		_suitcase(n, Vector3(-w * 0.18, 0.24, 0), Vector3(w * 0.5, 0.26, d - 0.14))
		if rng.randf() < 0.6:
			_suitcase(n, Vector3(-w * 0.18, 0.5, 0.02), Vector3(w * 0.44, 0.2, d - 0.2), 6.0)
		if rng.randf() < 0.5:
			_suitcase(n, Vector3(w * 0.28, 0.24, 0), Vector3(0.22, 0.55, d - 0.2))


## A sofa-height lobby table with a vase of flowers.
func flower_table(n: Node3D, w: float, _d: float) -> void:
	_cyl(n, w / 2.0, 0.04, Vector3(0, 0.72, 0), headboard)
	_cyl(n, 0.06, 0.7, Vector3(0, 0.35, 0), headboard)
	_solid(n, Vector3(w * 0.8, 0.74, w * 0.8), Vector3(0, 0.37, 0), "wood")
	_cyl(n, 0.08, 0.28, Vector3(0, 0.88, 0), k.flat("vase", Color(0.3, 0.45, 0.6), 0.2))
	var cols: Array = [Color(0.85, 0.3, 0.35), Color(0.95, 0.8, 0.3), Color(0.9, 0.9, 0.88), Color(0.7, 0.4, 0.7)]
	var c: Color = cols[rng.randi() % cols.size()]
	_ball(n, 0.22, 0.34, Vector3(0, 1.16, 0), k.flat("flowers_%s" % c.to_html(), c, 0.9))


# ------------------------------------------------------------------ back of house

## A housekeeping cart: shelves of towels and sheets, the linen bag on one end, the
## rubbish bag on the other, spray bottles on top.
func housekeeping_cart(n: Node3D, w: float, d: float) -> void:
	var body := k.flat("hk_cart", Color(0.78, 0.76, 0.7), 0.6)
	var bw := w - 0.5
	_b(n, Vector3(bw, 0.04, d), Vector3(0, 0.16, 0), body, "sheet_metal")
	_b(n, Vector3(bw, 0.04, d), Vector3(0, 0.6, 0), body, "sheet_metal", false)
	_b(n, Vector3(bw, 0.04, d), Vector3(0, 1.02, 0), body, "sheet_metal", false)
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(0.03, 0.9, d), Vector3(s * (bw / 2.0 - 0.015), 0.59, 0), body, "sheet_metal", false)
	_b(n, Vector3(bw - 0.1, 0.3, d - 0.08), Vector3(0, 0.33, 0), towel, "upholstery", false)
	_b(n, Vector3(bw - 0.16, 0.26, d - 0.1), Vector3(0, 0.75, 0), towel, "upholstery", false)
	_b(n, Vector3(0.24, 0.72, d - 0.06), Vector3(-bw / 2.0 - 0.13, 0.55, 0), k.flat("linen_bag", Color(0.25, 0.38, 0.6), 0.95), "upholstery", false)
	_b(n, Vector3(0.24, 0.62, d - 0.06), Vector3(bw / 2.0 + 0.13, 0.5, 0), k.flat("rubbish_bag", Color(0.3, 0.31, 0.32), 0.9), "upholstery", false)
	for i in 3:
		_cyl(n, 0.035, 0.22, Vector3(-bw * 0.3 + i * 0.12, 1.15, 0.05), k.flat("spray_%d" % i, [Color(0.2, 0.5, 0.85), Color(0.9, 0.8, 0.2), Color(0.3, 0.7, 0.4)][i], 0.4))
	_solid(n, Vector3(w, 1.05, d), Vector3(0, 0.55, 0), "sheet_metal")


## A canvas laundry truck heaped with sheets.
func laundry_bin(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.68, d), Vector3(0, 0.48, 0), canvas, "upholstery")
	_b(n, Vector3(w + 0.03, 0.03, d + 0.03), Vector3(0, 0.83, 0), chrome_m, "steel", false)
	_b(n, Vector3(w - 0.1, 0.16, d - 0.1), Vector3(0, 0.9, 0), towel, "upholstery", false)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_cyl(n, 0.06, 0.05, Vector3(sx * (w / 2.0 - 0.1), 0.06, sz * (d / 2.0 - 0.1)), black)


## A big front-loading washer (or, drum up high, a dryer): stainless, the round door.
func big_washer(n: Node3D, w: float, d: float, dryer := false) -> void:
	var h := 1.85 if dryer else 1.45
	_b(n, Vector3(w, h, d), Vector3(0, h / 2.0, 0), _shine(), "appliance")
	var door := _cone(n, w * 0.3, w * 0.3, 0.05, Vector3(0, h * (0.6 if dryer else 0.52), d / 2.0 + 0.01), dark_glass, 16)
	door.rotation_degrees.x = 90.0
	_b(n, Vector3(w - 0.1, 0.12, 0.012), Vector3(0, h - 0.12, d / 2.0 + 0.004), black, "appliance", false)


func big_dryer(n: Node3D, w: float, d: float) -> void:
	big_washer(n, w, d, true)


## Wire shelves of folded sheets and towels.
func linen_shelves(n: Node3D, w: float, d: float) -> void:
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(0.03, 1.9, 0.03), Vector3(s * (w / 2.0 - 0.02), 0.95, -d / 2.0 + 0.02), chrome_m, "steel", false)
		_b(n, Vector3(0.03, 1.9, 0.03), Vector3(s * (w / 2.0 - 0.02), 0.95, d / 2.0 - 0.02), chrome_m, "steel", false)
	for i in 4:
		var y := 0.25 + i * 0.45
		_b(n, Vector3(w, 0.02, d), Vector3(0, y, 0), chrome_m, "sheet_metal", false)
		var stacks := maxi(1, int(w / 0.4))
		for j in stacks:
			if rng.randf() < 0.85:
				_b(n, Vector3(w / stacks - 0.06, rng.randf_range(0.14, 0.34), d - 0.08), Vector3(-w / 2.0 + w * (j + 0.5) / stacks, y + 0.18, 0), towel, "upholstery", false)
	_solid(n, Vector3(w, 1.9, d), Vector3(0, 0.95, 0), "upholstery")


## A folding table for the laundry: stacks of folded linen on it.
func folding_counter(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.04, d), Vector3(0, 0.88, 0), laminate, "wood")
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(0.05, 0.86, d - 0.1), Vector3(s * (w / 2.0 - 0.05), 0.43, 0), steel, "sheet_metal", false)
	for i in maxi(1, int(w / 0.6)):
		_b(n, Vector3(0.4, rng.randf_range(0.1, 0.3), d - 0.2), Vector3(-w / 2.0 + 0.35 + i * 0.6, 1.0, 0), towel, "upholstery", false)


# ------------------------------------------------------------------ breakfast

## The breakfast buffet: the counter, cereal dispensers, the waffle iron, the toaster,
## a pastry case, two coffee urns, a stack of plates.
func breakfast_buffet(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.86, d - 0.04), Vector3(0, 0.43, -0.02), headboard, "cabinet")
	_b(n, Vector3(w + 0.02, 0.04, d), Vector3(0, 0.88, 0), stone, "porcelain", false)
	var x := -w / 2.0 + 0.25
	var clear := k.flat("dispenser", Color(0.85, 0.8, 0.6), 0.2)
	for i in 3:
		if x > w / 2.0 - 0.3:
			break
		_cyl(n, 0.08, 0.36, Vector3(x, 1.2, -0.08), clear)
		_b(n, Vector3(0.18, 0.12, 0.2), Vector3(x, 0.96, -0.08), black, "appliance", false)
		x += 0.24
	x += 0.2
	if x < w / 2.0 - 0.3:
		_b(n, Vector3(0.32, 0.16, 0.36), Vector3(x, 0.98, 0), black, "appliance", false)      # the waffle iron
		x += 0.5
	if x < w / 2.0 - 0.3:
		_b(n, Vector3(0.36, 0.22, 0.3), Vector3(x, 1.01, 0), chrome_m, "appliance", false)   # the toaster
		x += 0.55
	if x < w / 2.0 - 0.5:
		_b(n, Vector3(0.6, 0.3, 0.4), Vector3(x + 0.15, 1.05, 0), k.mat("glass", func(): return k.flat("glass_flat", Color(0.7, 0.8, 0.9))), "glass", false)
		_b(n, Vector3(0.5, 0.08, 0.3), Vector3(x + 0.15, 0.95, 0), k.flat("pastry", Color(0.78, 0.58, 0.3), 0.8), "wood", false)
		x += 0.85
	var urns := 0
	while x < w / 2.0 - 0.2 and urns < 2:
		_cyl(n, 0.11, 0.42, Vector3(x, 1.11, -0.04), chrome_m)
		x += 0.32
		urns += 1
	if x < w / 2.0 - 0.15:
		_cyl(n, 0.12, 0.16, Vector3(x, 0.98, 0.04), porcelain)


## A breakfast table and its chairs (two across a small one, four round a bigger one).
func cafe_table(n: Node3D, w: float, d: float) -> void:
	var tw := minf(w, d) - 0.95
	_b(n, Vector3(tw, 0.04, tw), Vector3(0, 0.74, 0), laminate, "wood")
	_cyl(n, 0.04, 0.72, Vector3(0, 0.36, 0), steel)
	_b(n, Vector3(0.4, 0.03, 0.4), Vector3(0, 0.015, 0), steel, "sheet_metal", false)
	_solid(n, Vector3(tw * 0.6, 0.74, tw * 0.6), Vector3(0, 0.37, 0), "wood")
	chair(n, headboard, Vector3(0, 0, -tw / 2.0 - 0.22), 0.0)
	chair(n, headboard, Vector3(0, 0, tw / 2.0 + 0.22), 180.0)
	if w > 1.6:
		chair(n, headboard, Vector3(-tw / 2.0 - 0.22, 0, 0), 90.0)
		chair(n, headboard, Vector3(tw / 2.0 + 0.22, 0, 0), 270.0)


# ------------------------------------------------------------------ fitness

## A treadmill: the deck, the uprights, the console.
func treadmill(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.16, d), Vector3(0, 0.1, 0), black, "sheet_metal")
	_b(n, Vector3(w - 0.16, 0.012, d - 0.3), Vector3(0, 0.186, 0.08), k.flat("tread_belt", Color(0.16, 0.16, 0.17), 0.95), "upholstery", false)
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(0.05, 1.15, 0.05), Vector3(s * (w / 2.0 - 0.04), 0.7, -d / 2.0 + 0.2), steel, "steel", false)
		_b(n, Vector3(0.04, 0.04, 0.55), Vector3(s * (w / 2.0 - 0.04), 1.02, -d / 2.0 + 0.45), steel, "steel", false)
	_b(n, Vector3(w - 0.04, 0.3, 0.1), Vector3(0, 1.3, -d / 2.0 + 0.2), black, "appliance", false)
	_solid(n, Vector3(w, 1.3, 0.3), Vector3(0, 0.75, -d / 2.0 + 0.2), "sheet_metal")


## An elliptical trainer.
func elliptical(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w * 0.5, 0.12, d), Vector3(0, 0.08, 0), black, "sheet_metal")
	_cone(n, 0.28, 0.28, 0.12, Vector3(0, 0.4, -d / 2.0 + 0.32), steel, 14).rotation_degrees.z = 90.0
	_b(n, Vector3(0.06, 1.35, 0.06), Vector3(0, 0.8, -d / 2.0 + 0.2), steel, "steel", false)
	_b(n, Vector3(0.3, 0.22, 0.08), Vector3(0, 1.5, -d / 2.0 + 0.2), black, "appliance", false)
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(0.04, 1.2, 0.04), Vector3(s * w * 0.32, 0.95, -d / 2.0 + 0.5), steel, "steel", false)
		_b(n, Vector3(0.14, 0.04, 0.4), Vector3(s * w * 0.28, 0.3, d * 0.12), black, "sheet_metal", false)
	_solid(n, Vector3(w, 1.5, d * 0.6), Vector3(0, 0.75, -d * 0.2), "sheet_metal")


## A two-shelf rack of dumbbells.
func dumbbell_rack_small(n: Node3D, w: float, d: float) -> void:
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(0.05, 0.85, d), Vector3(s * (w / 2.0 - 0.03), 0.425, 0), black, "steel")
	for j in 2:
		var y := 0.38 + j * 0.38
		_b(n, Vector3(w, 0.03, d * 0.7), Vector3(0, y, 0), black, "steel", false)
		var per := int((w - 0.1) / 0.22)
		for i in per:
			var bell := _cone(n, 0.055 + j * 0.01, 0.055 + j * 0.01, 0.2, Vector3(-w / 2.0 + 0.16 + i * 0.22, y + 0.075, 0), k.flat("iron", Color(0.14, 0.14, 0.15), 0.5, 0.5), 8)
			bell.rotation_degrees.x = 90.0


## A flat weight bench.
func gym_bench(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.08, d), Vector3(0, 0.44, 0), black, "upholstery")
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(w + 0.1, 0.4, 0.05), Vector3(0, 0.2, s * (d / 2.0 - 0.12)), steel, "steel", false)
	_solid(n, Vector3(w, 0.4, d), Vector3(0, 0.2, 0), "steel")


## A mirror along a wall. (Hung.)
func gym_mirror(n: Node3D, w: float) -> void:
	_b(n, Vector3(w, 1.6, 0.015), Vector3(0, 1.2, 0.008), mirror, "glass", false)


# ------------------------------------------------------------------ the pool

## A pool lounger: the white frame, the slung back raised, sometimes a towel.
func pool_lounger(n: Node3D, w: float, d: float) -> void:
	var white := k.flat("lounger_white", Color(0.94, 0.94, 0.92), 0.5)
	var sling: Material = accent2 if rng.randf() < 0.5 else white
	_b(n, Vector3(w, 0.05, d * 0.62), Vector3(0, 0.32, d * 0.19), sling, "upholstery")
	var back := _b(n, Vector3(w, 0.05, d * 0.4), Vector3(0, 0.46, -d * 0.3), sling, "upholstery", false)
	back.rotation_degrees.x = 38.0
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(0.04, 0.04, d), Vector3(s * (w / 2.0 - 0.02), 0.28, 0), white, "steel", false)
		for z: float in [-d * 0.4, d * 0.4]:
			_b(n, Vector3(0.04, 0.28, 0.04), Vector3(s * (w / 2.0 - 0.02), 0.14, z), white, "steel", false)
	_solid(n, Vector3(w, 0.5, d * 0.4), Vector3(0, 0.4, -d * 0.3), "upholstery")
	if rng.randf() < 0.35:
		_b(n, Vector3(w * 0.7, 0.02, 0.5), Vector3(0, 0.355, d * 0.2), towel if rng.randf() < 0.6 else accent, "upholstery", false, rng.randf_range(-8.0, 8.0))


## A round patio table under an umbrella with its chairs.
func umbrella_table(n: Node3D, w: float, _d: float) -> void:
	var white := k.flat("lounger_white", Color(0.94, 0.94, 0.92), 0.5)
	_cyl(n, 0.45, 0.03, Vector3(0, 0.72, 0), white)
	_cyl(n, 0.025, 2.4, Vector3(0, 1.2, 0), white)
	_solid(n, Vector3(0.7, 0.74, 0.7), Vector3(0, 0.37, 0), "sheet_metal")
	_solid(n, Vector3(0.08, 1.7, 0.08), Vector3(0, 1.55, 0), "steel")
	var cols: Array = [Color(0.93, 0.93, 0.9), Color(0.2, 0.45, 0.7), Color(0.85, 0.35, 0.25), Color(0.9, 0.75, 0.3), Color(0.2, 0.55, 0.5)]
	var c: Color = cols[rng.randi() % cols.size()]
	_cone(n, 0.04, w * 0.62, 0.45, Vector3(0, 2.35, 0), k.mat("umbrella_%s" % c.to_html(), func():
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.9
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m), 8)
	var seats := 4 if w > 1.8 else 2
	for i in seats:
		var a := TAU * i / seats + PI / 4.0
		chair(n, white, Vector3(sin(a) * 0.72, 0, cos(a) * 0.72), rad_to_deg(a) + 180.0)


## A palm: the trunk leaning a little, fronds drooping from the crown. h = its height.
func palm_tree(n: Node3D, h: float, _d := 0.0) -> void:
	var bark := k.flat("palm_bark", Color(0.42, 0.34, 0.24), 1.0)
	var green := k.mat("palm_frond", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.2, 0.42, 0.16)
		m.roughness = 1.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)
	var lean := Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05))
	var segs := 4
	for i in segs:
		var y0 := h * i / segs
		_cone(n, 0.14 - 0.012 * i, 0.17 - 0.012 * i, h / segs + 0.02, Vector3(lean.x * y0 * 2.0, y0 + h / segs / 2.0, lean.z * y0 * 2.0), bark, 8)
	_solid(n, Vector3(0.3, h, 0.3), Vector3(lean.x * h, h / 2.0, lean.z * h), "wood")
	var top := Vector3(lean.x * h * 2.0, h, lean.z * h * 2.0)
	var fronds := 9
	for i in fronds:
		var a := TAU * i / fronds + rng.randf_range(-0.2, 0.2)
		var fl := rng.randf_range(1.7, 2.4)
		var piv := Node3D.new()
		piv.position = top
		piv.rotation = Vector3(0, a, 0)
		n.add_child(piv)
		var f1 := _b(piv, Vector3(0.42, 0.02, fl * 0.55), Vector3(0, 0.14, fl * 0.27), green, "wood", false)
		f1.rotation_degrees.x = -18.0
		var f2 := _b(piv, Vector3(0.3, 0.02, fl * 0.5), Vector3(0, 0.02, fl * 0.74), green, "wood", false)
		f2.rotation_degrees.x = 32.0
	_ball(n, 0.3, 0.5, top + Vector3(0, 0.05, 0), green)


## A clipped shrub for the beds along the front.
func shrub(n: Node3D, w: float, _d := 0.0) -> void:
	_ball(n, w / 2.0, w * 0.8, Vector3(0, w * 0.36, 0), k.flat("shrub_green", Color(0.2, 0.38, 0.17), 1.0))


## A shelf of rolled pool towels with the used-towel bin under it.
func towel_stand(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.5, d), Vector3(0, 0.75, 0), k.flat("towel_stand", Color(0.55, 0.42, 0.28), 0.7), "cabinet")
	for j in 3:
		for i in maxi(1, int(w / 0.2)):
			var roll := _cone(n, 0.07, 0.07, d * 0.6, Vector3(-w / 2.0 + 0.12 + i * 0.2, 0.55 + j * 0.35, d / 2.0 - d * 0.28), towel, 8)
			roll.rotation_degrees.x = 90.0
