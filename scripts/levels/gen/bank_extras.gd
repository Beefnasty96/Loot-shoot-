class_name BankExtras
extends BankFurniture
## More for a generated bank: the security office, the coin room, safe-deposit viewing
## booths, a wealth-management office, the mail room, a trading floor and a call centre,
## and other things to keep in the vault. Same rules as Furniture: origin on the floor
## at the middle of the footprint, back to -Z, front to +Z.


func _bx(name: String, c: Color, rough := 0.5, metal_v := 0.0) -> Material:
	return k.flat("bx_" + name, c, rough, metal_v)


func _screen(name: String, c: Color, e := 0.9) -> Material:
	return k.mat("bx_glow_" + name, func():
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = e
		return m)


## See-through: shrink-wrap, a glass case.
func _clear(name: String, c: Color) -> Material:
	return k.mat("bx_clear_" + name, func():
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05
		return m)


# ------------------------------------------------------------------ security office

## A wall of camera monitors, three rows.
func cctv_wall(n: Node3D, w: float) -> void:
	var cols := maxi(2, int(w / 0.55))
	var cw := w / cols
	_b(n, Vector3(w + 0.06, 1.2, 0.06), Vector3(0, 1.65, 0.03), black, "sheet_metal", false)
	for c in cols:
		for row in 3:
			var hue := float((c * 3 + row) % 5) / 5.0
			_b(n, Vector3(cw - 0.06, 0.32, 0.01), Vector3(-w / 2.0 + (c + 0.5) * cw, 1.25 + row * 0.38, 0.065), _screen("cctv_%d" % ((c + row) % 4), Color(0.35 + hue * 0.1, 0.45, 0.4 + hue * 0.15), 0.7), "glass", false)


func security_desk(n: Node3D, w: float, d: float) -> void:
	var dd := d - 0.4
	var z0 := -d / 2.0 + dd / 2.0
	_b(n, Vector3(w, 0.76, dd), Vector3(0, 0.38, z0), _bx("sec_desk", Color(0.25, 0.26, 0.28), 0.5), "cabinet")
	_b(n, Vector3(w + 0.04, 0.04, dd + 0.04), Vector3(0, 0.78, z0), _bx("sec_top", Color(0.12, 0.12, 0.13), 0.4), "wood", false)
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.5, 0.32, 0.04), Vector3(s * w * 0.22, 1.0, z0 - dd / 2.0 + 0.12), black, "crt", false, -s * 10.0)
		_b(n, Vector3(0.46, 0.28, 0.005), Vector3(s * w * 0.22, 1.0, z0 - dd / 2.0 + 0.143), _screen("sec_monitor", Color(0.35, 0.5, 0.45), 0.8), "glass", false, -s * 10.0)
	_b(n, Vector3(0.3, 0.06, 0.2), Vector3(0, 0.83, z0 + 0.1), black, "appliance", false)
	chair(n, black, Vector3(0, 0, d / 2.0 - 0.22), 180.0)


func gun_locker(n: Node3D, w: float, d: float) -> void:
	var green := _bx("locker_olive", Color(0.25, 0.3, 0.22), 0.45, 0.35)
	_b(n, Vector3(w, 1.85, d), Vector3(0, 0.925, 0), green, "steel")
	_b(n, Vector3(0.004, 1.75, 0.01), Vector3(0, 0.925, d / 2.0 + 0.005), black, "steel", false)
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.03, 0.18, 0.04), Vector3(s * 0.05, 1.05, d / 2.0 + 0.02), _bx("chrome_handle", Color(0.75, 0.77, 0.78), 0.2, 0.9), "steel", false)
	_b(n, Vector3(0.12, 0.12, 0.02), Vector3(0.22, 1.25, d / 2.0 + 0.012), black, "steel", false)


func key_cabinet(n: Node3D, w: float) -> void:
	_b(n, Vector3(w, 0.5, 0.08), Vector3(0, 1.5, 0.04), _bx("key_cab", Color(0.6, 0.62, 0.64), 0.4, 0.5), "sheet_metal", false)
	for i in 12:
		_b(n, Vector3(0.025, 0.05, 0.005), Vector3(-w / 2.0 + 0.06 + (i % 6) * (w - 0.12) / 5.0, 1.62 - (i / 6) * 0.18, 0.083), _bx("key_tag_%d" % (i % 3), [Color(0.9, 0.2, 0.15), Color(0.2, 0.5, 0.9), Color(0.95, 0.8, 0.2)][i % 3], 0.5), "sheet_metal", false)


# ------------------------------------------------------------------ coin room, viewing booths

## A pile of canvas coin bags, cinched and tagged.
func coin_bags(n: Node3D, w: float, d: float) -> void:
	var canvas := _bx("coin_canvas", Color(0.75, 0.68, 0.52), 0.95)
	for i in rng.randi_range(5, 9):
		_ball(n, rng.randf_range(0.11, 0.15), rng.randf_range(0.22, 0.32), Vector3(rng.randf_range(-w / 2.5, w / 2.5), 0.13 + (i / 4) * 0.18, rng.randf_range(-d / 2.5, d / 2.5)), canvas)
	_solid(n, Vector3(w, 0.5, d), Vector3(0, 0.25, 0), "sandbag")


## A private booth for opening a safe-deposit box: a counter, a chair, side panels.
func viewing_booth(n: Node3D, w: float, d: float) -> void:
	var panel := _bx("booth_wood", Color(0.42, 0.28, 0.18), 0.5)
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.04, 1.6, d), Vector3(s * (w / 2.0 - 0.02), 0.8, 0), panel, "wood")
	_b(n, Vector3(w - 0.08, 0.04, 0.55), Vector3(0, 0.76, -d / 2.0 + 0.28), panel, "wood")
	_b(n, Vector3(w - 0.08, 0.74, 0.04), Vector3(0, 0.37, -d / 2.0 + 0.04), panel, "wood", false)
	_b(n, Vector3(0.45, 0.12, 0.25), Vector3(0, 0.84, -d / 2.0 + 0.28), _bx("deposit_box", Color(0.55, 0.57, 0.6), 0.3, 0.7), "sheet_metal", false)
	chair(n, _bx("booth_chair", Color(0.35, 0.08, 0.08), 0.5), Vector3(0, 0, d / 2.0 - 0.3), 180.0)


# ------------------------------------------------------------------ wealth management

## A leather chesterfield sofa, buttoned and dark.
func chesterfield(n: Node3D, w: float, d: float) -> void:
	var lea := _bx("oxblood_leather", Color(0.32, 0.08, 0.06), 0.4)
	_b(n, Vector3(w, 0.42, d), Vector3(0, 0.21, 0), lea, "upholstery")
	_b(n, Vector3(w, 0.4, 0.18), Vector3(0, 0.62, -d / 2.0 + 0.09), lea, "upholstery")
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.2, 0.4, d), Vector3(s * (w / 2.0 - 0.1), 0.6, 0), lea, "upholstery", false)
	for i in 6:
		_ball(n, 0.012, 0.02, Vector3(-w / 2.0 + 0.3 + i * (w - 0.6) / 5.0, 0.7, -d / 2.0 + 0.185), _bx("button_brass", Color(0.75, 0.6, 0.25), 0.3, 0.8))


func bar_cart(n: Node3D, w: float, d: float) -> void:
	var brass := _bx("cart_brass", Color(0.78, 0.62, 0.25), 0.3, 0.85)
	for y in [0.25, 0.75]:
		_b(n, Vector3(w, 0.02, d), Vector3(0, y, 0), _bx("cart_glass", Color(0.75, 0.82, 0.85), 0.1), "glass", false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_b(n, Vector3(0.02, 0.85, 0.02), Vector3(sx * (w / 2.0 - 0.02), 0.425, sz * (d / 2.0 - 0.02)), brass, "steel", false)
	for i in 4:
		_cyl(n, 0.035, 0.28, Vector3(-w / 3.0 + i * w / 4.5, 0.9, 0), _bx("bottle_%d" % i, [Color(0.4, 0.2, 0.05), Color(0.2, 0.35, 0.15), Color(0.85, 0.85, 0.8), Color(0.55, 0.15, 0.1)][i], 0.1))
	_solid(n, Vector3(w, 0.85, d), Vector3(0, 0.425, 0), "glass")


func globe_bar(n: Node3D, _w: float, _d: float) -> void:
	for a in 3:
		var leg := Vector3(cos(a * TAU / 3.0), 0, sin(a * TAU / 3.0)) * 0.22
		_b(n, Vector3(0.04, 0.55, 0.04), leg + Vector3(0, 0.27, 0), wood, "wood", false)
	_ball(n, 0.3, 0.6, Vector3(0, 0.82, 0), _bx("old_globe", Color(0.72, 0.62, 0.4), 0.6))
	_solid(n, Vector3(0.6, 1.1, 0.6), Vector3(0, 0.55, 0), "wood")


# ------------------------------------------------------------------ mail room

func mail_sorter(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.9, d), Vector3(0, 0.45, 0), wood, "cabinet")
	var cols := maxi(3, int(w / 0.25))
	_b(n, Vector3(w, 0.9, 0.3), Vector3(0, 1.4, -d / 2.0 + 0.15), wood, "cabinet")
	for c in cols:
		for row in 3:
			_b(n, Vector3(w / cols - 0.03, 0.26, 0.01), Vector3(-w / 2.0 + (c + 0.5) * w / cols, 1.08 + row * 0.29, -d / 2.0 + 0.305), _bx("slot_dark", Color(0.15, 0.1, 0.07), 0.9), "cabinet", false)
			if rng.randf() < 0.5:
				_b(n, Vector3(w / cols - 0.06, 0.12, 0.1), Vector3(-w / 2.0 + (c + 0.5) * w / cols, 1.04 + row * 0.29, -d / 2.0 + 0.27), _bx("envelope", Color(0.95, 0.93, 0.85), 0.9), "cabinet", false)


func mail_cart(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.6, d), Vector3(0, 0.5, 0), _bx("mail_canvas", Color(0.62, 0.55, 0.42), 0.95), "upholstery")
	_b(n, Vector3(w, 0.03, d), Vector3(0, 0.18, 0), metal, "sheet_metal", false)
	for i in 8:
		_b(n, Vector3(0.22, 0.02, 0.12), Vector3(rng.randf_range(-w / 3.0, w / 3.0), 0.81 + i * 0.012, rng.randf_range(-d / 4.0, d / 4.0)), _bx("envelope", Color(0.95, 0.93, 0.85), 0.9), "upholstery", false, rng.randf_range(-30, 30))


# ------------------------------------------------------------------ trading floor, call centre

## A trader's desk: six screens on an arm, two phones, a keyboard each (d includes the chair).
func trading_desk(n: Node3D, w: float, d: float) -> void:
	var dd := d - 0.4
	var z0 := -d / 2.0 + dd / 2.0
	_b(n, Vector3(w, 0.04, dd), Vector3(0, 0.74, z0), _bx("trade_top", Color(0.15, 0.15, 0.17), 0.4), "wood")
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.04, 0.72, dd - 0.06), Vector3(s * (w / 2.0 - 0.05), 0.36, z0), metal, "sheet_metal")
	for row in 2:
		for c in 3:
			var x := (c - 1) * 0.46
			_b(n, Vector3(0.44, 0.26, 0.03), Vector3(x, 1.0 + row * 0.28, z0 - dd / 2.0 + 0.12), black, "crt", false)
			_b(n, Vector3(0.41, 0.23, 0.005), Vector3(x, 1.0 + row * 0.28, z0 - dd / 2.0 + 0.137), _screen("ticker_%d" % ((row + c) % 3), [Color(0.1, 0.45, 0.2), Color(0.5, 0.12, 0.1), Color(0.15, 0.25, 0.5)][(row + c) % 3], 0.9), "glass", false)
	_b(n, Vector3(0.18, 0.06, 0.2), Vector3(w / 2.0 - 0.2, 0.79, z0 + 0.05), black, "appliance", false)
	chair(n, black, Vector3(0, 0, d / 2.0 - 0.22), 180.0)


## A row of call-centre stations: low dividers, a screen and a headset each.
func headset_desk(n: Node3D, w: float, d: float) -> void:
	var dd := d - 0.4
	var z0 := -d / 2.0 + dd / 2.0
	var seats := maxi(1, int(w / 1.1))
	_b(n, Vector3(w, 0.04, dd), Vector3(0, 0.74, z0), laminate if get("laminate") else wood, "wood")
	_b(n, Vector3(w, 0.45, 0.04), Vector3(0, 0.98, z0 - dd / 2.0 + 0.02), _bx("divider_fabric", Color(0.35, 0.4, 0.48), 0.95), "upholstery")
	for i in seats:
		var x := -w / 2.0 + (i + 0.5) * w / seats
		if i > 0:
			_b(n, Vector3(0.04, 0.45, dd), Vector3(x - w / seats / 2.0, 0.98, z0), _bx("divider_fabric", Color(0.35, 0.4, 0.48), 0.95), "upholstery", false)
		_b(n, Vector3(0.4, 0.25, 0.03), Vector3(x, 1.0, z0 - dd / 2.0 + 0.15), black, "crt", false)
		_b(n, Vector3(0.37, 0.22, 0.005), Vector3(x, 1.0, z0 - dd / 2.0 + 0.167), _screen("call_screen", Color(0.3, 0.45, 0.7), 0.8), "glass", false)
		_ball(n, 0.06, 0.03, Vector3(x + 0.25, 0.78, z0 + 0.1), black)
		chair(n, black, Vector3(x, 0, d / 2.0 - 0.22), 180.0)
	_b(n, Vector3(0.04, 0.72, dd), Vector3(-w / 2.0 + 0.02, 0.36, z0), metal, "sheet_metal", false)
	_b(n, Vector3(0.04, 0.72, dd), Vector3(w / 2.0 - 0.02, 0.36, z0), metal, "sheet_metal", false)


# ------------------------------------------------------------------ the hall, the vault

## A self-service kiosk: a slim cabinet, a touch screen, a slot for cards.
func self_kiosk(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 1.5, d), Vector3(0, 0.75, 0), _bx("kiosk_white", Color(0.92, 0.93, 0.94), 0.3), "appliance")
	_b(n, Vector3(w - 0.08, 0.35, 0.01), Vector3(0, 1.22, d / 2.0 + 0.005), _screen("kiosk_screen", Color(0.25, 0.5, 0.85), 1.0), "glass", false)
	_b(n, Vector3(w - 0.04, 0.1, 0.01), Vector3(0, 1.45, d / 2.0 + 0.006), _screen("kiosk_band", Color(0.1, 0.35, 0.65), 1.2), "glass", false)
	_b(n, Vector3(0.12, 0.02, 0.02), Vector3(0, 0.95, d / 2.0 + 0.01), black, "appliance", false)


## Shrink-wrapped bricks of banknotes on a pallet.
func cash_pallet(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.14, d), Vector3(0, 0.07, 0), _bx("pallet_wood", Color(0.65, 0.52, 0.35), 0.8), "wood_crate")
	var green := _bx("banknotes", Color(0.5, 0.6, 0.45), 0.9)
	var layers := rng.randi_range(3, 5)
	_b(n, Vector3(w - 0.08, layers * 0.12, d - 0.08), Vector3(0, 0.14 + layers * 0.06, 0), green, "wood_crate")
	_b(n, Vector3(w - 0.06, layers * 0.12 + 0.01, d - 0.06), Vector3(0, 0.14 + layers * 0.06, 0), _clear("shrink_wrap", Color(0.9, 0.93, 0.95, 0.3)), "glass", false)


## A crate for a painting, stencilled FRAGILE, leaning on its edge.
func art_crate(n: Node3D, w: float, d: float) -> void:
	var ply := _bx("crate_ply", Color(0.75, 0.6, 0.4), 0.85)
	_b(n, Vector3(w, 1.3, d), Vector3(0, 0.65, 0), ply, "wood_crate")
	_b(n, Vector3(w * 0.6, 0.12, 0.005), Vector3(0, 0.9, d / 2.0 + 0.003), _bx("stencil_red", Color(0.75, 0.12, 0.08), 0.8), "wood_crate", false)
	for s in [-1.0, 1.0]:
		_b(n, Vector3(0.06, 1.3, d + 0.01), Vector3(s * (w / 2.0 - 0.03), 0.65, 0), _bx("crate_batten", Color(0.6, 0.45, 0.28), 0.85), "wood_crate", false)


## A glass case of jewellery on velvet.
func jewelry_case(n: Node3D, w: float, d: float) -> void:
	_b(n, Vector3(w, 0.85, d), Vector3(0, 0.425, 0), wood2 if get("wood2") else wood, "cabinet")
	_b(n, Vector3(w - 0.04, 0.02, d - 0.04), Vector3(0, 0.86, 0), _bx("velvet", Color(0.12, 0.08, 0.25), 0.95), "cabinet", false)
	for i in 6:
		_ball(n, 0.02, 0.03, Vector3(-w / 2.5 + i * w / 7.0, 0.885, rng.randf_range(-d / 4.0, d / 4.0)), _bx("gem_%d" % (i % 3), [Color(0.9, 0.1, 0.15), Color(0.2, 0.4, 0.95), Color(0.95, 0.95, 1.0)][i % 3], 0.05, 0.3))
	_b(n, Vector3(w, 0.25, d), Vector3(0, 1.0, 0), _clear("case_glass", Color(0.85, 0.92, 0.95, 0.2)), "glass")
