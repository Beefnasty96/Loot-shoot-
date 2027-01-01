extends "res://tools/tests/perk_case.gd"
## The movie classics (Desert Eagle, Model 29, Uzi, SPAS-12, sawed-off, M60) and the modern
## oddballs (P90, Vector, FAMAS, MP7, TEC-9): each one's data, model, sights, magazines and
## firing; the new calibres; and what's new in how guns work - the break action and both
## barrels, the SPAS-12's pump / semi switch, a 2-round burst, the .44's speedloaders, the
## belt, folding stocks, the P90's built-in sight; then hostiles, loot and the pawn shop.
## Run: godot --headless --fixed-fps 60 -s tools/tests/fun_guns_test.gd

const GUNS := ["deagle", "m29", "uzi", "tec9", "mp7", "vector", "p90", "famas", "m60", "spas12", "sawedoff"]
## id: [calibre, slot, rounds it holds, overall length mm (stock folded), barrel in]
const SPEC := {
	deagle = [".50 AE", "sidearm", 7, 273.0, 6.0], m29 = [".44 Magnum", "sidearm", 6, 305.0, 6.5], uzi = ["9x19mm", "primary", 32, 470.0, 10.2],
	tec9 = ["9x19mm", "sidearm", 32, 317.0, 5.0], mp7 = ["4.6x30mm", "primary", 40, 415.0, 7.1], vector = [".45 ACP", "primary", 25, 406.0, 5.5],
	p90 = ["5.7x28mm", "primary", 50, 500.0, 10.4], famas = ["5.56 NATO", "primary", 25, 757.0, 19.2], m60 = [".308 Win", "primary", 100, 1105.0, 22.0],
	spas12 = ["12 gauge", "primary", 8, 820.0, 21.5], sawedoff = ["12 gauge", "sidearm", 2, 495.0, 12.5],
}

var eq


func run() -> void:
	await yard()
	eq = p.character.equipment
	eq.equip(GearInstance.create("plate_carrier"))
	eq.equip(GearInstance.create("backpack"))
	await ticks(3)
	_ammo()
	_data()
	await _each()
	await _deagle()
	await _revolver()
	await _sawedoff()
	await _spas()
	await _bursts()
	await _open_bolts()
	await _stocks()
	await _p90()
	_hostiles()
	_loot()
	await _firefight()


func _arm(gun: InvItem) -> Object:
	eq.arm(gun)
	var long_gun := String(WeaponDB.weapon(gun.def.weapon_id).slot) == "primary"
	p._set_weapon("rifle" if long_gun else "pistol")
	var fa = p.primary_fa if long_gun else p.sidearm_fa
	fa.stop_reload()
	fa.bloom = 0.0
	return fa


func _ready_gun(id: String, rounds := -1, chamber := true, stock_out := false) -> Object:
	var w := WeaponDB.weapon(id)
	var fa = _arm(InvItem.loaded(id, AmmoDB.get_ammo(String(w.rig.zero_ammo)), rounds, chamber, "", stock_out))
	await ticks(6)
	return fa


## Fire one round now, `gap` seconds after the last.
func _shot(fa, gap := 1.0, auto := false) -> bool:
	fa._clock = fa._last_shot + gap
	fa._charge = 1.0
	fa._pump = 1.0
	if fa.viewmodel:
		fa.viewmodel._sprint = 0.0
		fa.viewmodel._wall = 0.0
	return fa._try_fire(fa._clock, auto)


func _fps(ammo_id: String, barrel_in: float) -> float:
	var a := AmmoDB.get_ammo(ammo_id)
	var per := a.fps_per_inch if a.fps_per_inch > 0.0 else a.muzzle_fps * 0.018
	return a.muzzle_fps + (barrel_in - a.reference_barrel_in) * per


func _ftlb(ammo_id: String, barrel_in: float) -> float:
	var a := AmmoDB.get_ammo(ammo_id)
	var v := _fps(ammo_id, barrel_in)
	return a.mass_grains * v * v / 450240.0


# ------------------------------------------------------------------ ammunition

func _ammo() -> void:
	var n := {}
	for cal in [".50 AE", ".44 Magnum", ".44 Special", "5.7x28mm", "4.6x30mm"]:
		n[cal] = AmmoDB.all_for(cal).size()
	check(n[".50 AE"] == 2 and n[".44 Magnum"] == 2 and n[".44 Special"] == 2 and n["5.7x28mm"] == 2 and n["4.6x30mm"] == 3,
		"five new calibres, eleven loads (%s)" % str(n))
	check(AmmoDB.fits(".44 Magnum", ".44 Special") and not AmmoDB.fits(".44 Special", ".44 Magnum") and not AmmoDB.fits(".44 Magnum", ".357 Magnum"),
		".44 Special goes in a .44 Magnum; a .357 doesn't")
	var e50 := _ftlb("50_1_jhp300", 6.0)
	var e44 := _ftlb("44_1_jhp240", 6.5)
	var e357 := _ftlb("357_1_jhp125", 6.0)
	var e45 := _ftlb("45_1_fmj230", 5.0)
	check(e50 > 1350.0 and e50 < 1550.0 and e44 > 850.0 and e44 < 1050.0 and e50 > e44 and e44 > e357 and e357 > e45,
		"muzzle energy in order: .50 AE %.0f ft-lb, .44 Magnum %.0f, .357 %.0f, .45 ACP %.0f" % [e50, e44, e357, e45])
	check(absf(_fps("57_1_ss190", 10.4) - 2350.0) < 1.0 and absf(_fps("46_1_dm11", 7.1) - 2360.0) < 1.0,
		"SS190 leaves the P90 at 2,350 fps, DM11 the MP7 at 2,360")
	var missing := []
	for cal in [".50 AE", ".44 Magnum", ".44 Special", "5.7x28mm", "4.6x30mm"]:
		for a in AmmoDB.all_for(cal):
			var d := ItemDB.get_def(a.id)
			if d == null or not ResourceLoader.exists(d.icon_path):
				missing.append(a.id)
	check(missing.is_empty(), "every new load is an item with an icon%s" % ("" if missing.is_empty() else ": " + ", ".join(missing)))
	var r50 := ItemDB.round_weight(AmmoDB.get_ammo("50_1_jhp300")) * 1000.0
	var r57 := ItemDB.round_weight(AmmoDB.get_ammo("57_1_ss190")) * 1000.0
	check(r50 > 27.0 and r50 < 31.0 and r57 > 5.5 and r57 < 6.5, "a .50 AE round weighs %.1f g, a 5.7 %.1f g" % [r50, r57])


# ------------------------------------------------------------------ the list

func _data() -> void:
	var bad := []
	for id: String in GUNS:
		var w := WeaponDB.weapon(id)
		var s: Array = SPEC[id]
		var gun := InvItem.loaded(id, AmmoDB.get_ammo(String(w.rig.zero_ammo)))
		var held: int = gun.wpn_mag.mag_count
		if String(w.caliber) != s[0] or String(w.slot) != s[1] or held != int(s[2]) or absf(float(w.barrel_in) - float(s[4])) > 0.01:
			bad.append("%s (%s, %s, %d)" % [id, w.caliber, w.slot, held])
		for what in [String(w.scene), "res://assets/icons/%s.png" % id, String(w.rig.view.arms), "res://assets/audio/%s.wav" % String(w.sound)]:
			if not ResourceLoader.exists(what):
				bad.append(what)
		if AmmoDB.get_ammo(String(w.rig.zero_ammo)).caliber != String(w.caliber):
			bad.append(id + " zero load")
	check(bad.is_empty(), "eleven guns: calibre, slot, capacity, barrel, model, icon, arms and sound%s" % ("" if bad.is_empty() else ": " + ", ".join(bad)))
	var no_icon := []
	for id in ["mag_deagle", "speedloader_44", "mag_uzi", "mag_tec9", "mag_mp7", "mag_g21_25", "mag_p90", "mag_famas", "belt_m60",
			"stock_uzi", "stock_mp7", "stock_vector", "stock_spas", "sight_p90"]:
		var d := ItemDB.get_def(id)
		if d == null or not ResourceLoader.exists(d.icon_path) or (d.is_mag() and not ResourceLoader.exists(d.scene_path)):
			no_icon.append(id)
	check(no_icon.is_empty(), "their magazines, stocks and the P90's sight are items with icons%s" % ("" if no_icon.is_empty() else ": " + ", ".join(no_icon)))
	check(ItemDB.get_def("mag_uzi").mag_family != ItemDB.get_def("mag_tec9").mag_family and ItemDB.get_def("mag_famas").mag_family != "stanag"
		and ItemDB.get_def("mag_g21_25").mag_family == "glock_45",
		"the Uzi's and the TEC-9's sticks don't swap, the FAMAS doesn't take STANAGs, the 25-round Glock magazine is a Glock magazine")
	var g30 := InvItem.glock30(AmmoDB.get_ammo("45_1_fmj230"), 10, true)
	check(WeaponDB.accepts(g30, "magazine", InvItem.create("mag_g21_25")), "so it goes in the Glock 30 too")


# ------------------------------------------------------------------ every gun in hand

func _each() -> void:
	var notes := []
	var bad := []
	for id: String in GUNS:
		var w := WeaponDB.weapon(id)
		var fa = await _ready_gun(id)
		press("aim", true)
		await seconds(1.0)
		var vm = fa.viewmodel
		for n in ["Muzzle", "EjectionPort", "SightFront", "SightRear", "Trigger"]:
			if vm.weapon.find_child(n, true, false) == null:
				bad.append("%s has no %s" % [id, n])
		# The eye sits on the line through the rear and front sights.
		var eye: Vector3 = p.fp_camera.global_position
		var rear: Vector3 = (vm.weapon.find_child("SightRear", true, false) as Node3D).global_position
		var front: Vector3 = (vm.weapon.find_child("SightFront", true, false) as Node3D).global_position
		var off := (front - eye).normalized().cross((rear - eye).normalized()).length()
		if off > 0.002:
			bad.append("%s sights off by %.4f" % [id, off])
		# As long as its maker says (stock folded), from the model itself.
		var box := _bounds(vm.weapon, ["StockOut"] if w.slots.has("stock") else [])
		var length := box.size.z * 1000.0
		if absf(length - float(SPEC[id][3])) > float(SPEC[id][3]) * 0.015:
			bad.append("%s is %.0f mm long, not %.0f" % [id, length, float(SPEC[id][3])])
		var before: int = fa.mag_item.mag_count + (1 if fa.chambered else 0)
		var ok := _shot(fa)
		await ticks(30)
		var after: int = fa.mag_item.mag_count + (1 if fa.chambered else 0)
		if not ok or after != before - 1:
			bad.append("%s fired %s, %d -> %d" % [id, ok, before, after])
		notes.append("%s %.0f mm" % [id, length])
		press("aim", false)
		await ticks(10)
	check(bad.is_empty(), "each comes up, has its markers, puts your eye on its sights, is the right length and fires (%s)%s" % [
		", ".join(notes), "" if bad.is_empty() else ": " + "; ".join(bad)])


func _bounds(root: Node3D, skip: Array) -> AABB:
	var out := AABB()
	var first := true
	var meshes: Array = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for n in meshes:
		var mi := n as MeshInstance3D
		var hidden := false
		var q: Node = mi
		while q != null and q != root.get_parent():
			if String(q.name) in skip or (q is Node3D and not (q as Node3D).visible):
				hidden = true
			q = q.get_parent()
		if hidden:
			continue
		var t: Transform3D = root.global_transform.affine_inverse() * mi.global_transform
		var b: AABB = t * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


# ------------------------------------------------------------------ Desert Eagle

func _deagle() -> void:
	var fa = await _ready_gun("deagle")
	for i in 8:
		_shot(fa)
		await ticks(12)
	check(fa.chambered == null and fa.mag_count == 0 and fa.slide_locked, "the Desert Eagle: 7 + 1, and the slide locks back on the last one")
	give(InvItem.magazine(AmmoDB.get_ammo("50_2_jsp325"), 7, "mag_deagle"))
	tap("reload")
	await seconds(3.4)
	check(fa.mag_count >= 6 and fa.chambered != null and fa.chambered.id == "50_2_jsp325", "a fresh magazine of the 325 grain load goes in (%d + %d)" % [
		fa.mag_count, 1 if fa.chambered else 0])
	var k50: float = float(fa.stats.recoil) * AmmoDB.get_ammo("50_1_jhp300").mass_grains * _fps("50_1_jhp300", 6.0)
	var k45: float = 1.0 * AmmoDB.get_ammo("45_1_fmj230").mass_grains * _fps("45_1_fmj230", 5.0)
	check(k50 / k45 > 1.5 and k50 / k45 < 2.2, "it kicks %.1f times as hard as a 1911 with ball" % (k50 / k45))


# ------------------------------------------------------------------ Model 29

func _revolver() -> void:
	var fa = await _ready_gun("m29")
	var cyl: InvItem = fa.mag_item
	check(fa.revolver and not fa.break_action and cyl.def.mag_capacity == 6 and fa.chambered == null, "the Model 29 fires from its six chambers")
	for i in 4:
		_shot(fa)
		await ticks(4)
	check(cyl.shells.size() == 2 and cyl.fired == 4, "four fired: two live, four empties still in the cylinder")
	# A .44 speedloader works; the Python's doesn't.
	give(InvItem.speedloader(AmmoDB.get_ammo("357_1_jhp125")))
	check(fa.speedloaders().is_empty(), "a .357 speedloader is no use to it")
	give(InvItem.speedloader_44(AmmoDB.get_ammo("44s_1_lrn246")))
	check(fa.speedloaders().size() == 1, "a .44 one is (loaded with .44 Special)")
	var had := count_of("44_1_jhp240")
	tap("reload")
	await seconds(3.0)
	check(not fa.reloading and cyl.shells.size() == 6 and cyl.fired == 0 and (cyl.shells[0] as AmmoType).caliber == ".44 Special" and count_of("44_1_jhp240") == had + 2,
		"speedloader: the empties out, the two live magnums back in your pocket, six Specials in (%d in it, %d magnums pocketed)" % [
			cyl.shells.size(), count_of("44_1_jhp240") - had])
	var hot := AmmoDB.get_ammo("44_1_jhp240")
	var mild := AmmoDB.get_ammo("44s_1_lrn246")
	check(mild.mass_grains * _fps(mild.id, 6.5) < 0.65 * hot.mass_grains * _fps(hot.id, 6.5), "the Special is the soft-shooting load")
	# Loose rounds, one at a time.
	for i in 3:
		_shot(fa)
		await ticks(4)
	give(InvItem.rounds("44_2_jsp240", 12))
	fa.selected = fa.ammo_types.find(AmmoDB.get_ammo("44_2_jsp240"))
	tap("reload")
	await seconds(5.5)
	check(not fa.reloading and cyl.shells.size() == 6 and cyl.fired == 0 and count_of("44_2_jsp240") == 9, "loose rounds: three empties out, three in by hand (%d left of 12)" % count_of("44_2_jsp240"))


# ------------------------------------------------------------------ sawed-off

func _sawedoff() -> void:
	var fa = await _ready_gun("sawedoff")
	var bar: InvItem = fa.mag_item
	check(fa.revolver and fa.break_action and bar.def.mag_capacity == 2 and bar.shells.size() == 2 and fa.gun.footprint() == Vector2i(3, 1),
		"the sawed-off: two chambers, three squares by one, in the holster")
	var crane := fa.viewmodel.weapon.find_child("Crane", true, false) as Node3D
	check(crane != null and crane.find_child("Barrel", true, false) != null and crane.find_child("Case1", true, false) != null, "its barrels, forend and shells hang on the hinge pin")
	_shot(fa)
	await ticks(3)
	check(bar.shells.size() == 1 and bar.fired == 1, "a pull is one barrel")
	_shot(fa, 0.2)
	await ticks(3)
	check(bar.shells.size() == 0 and bar.fired == 2 and not _shot(fa), "the second pull the other; the third is a click")
	give(InvItem.rounds("12_1_00buck", 10))
	fa.selected = fa.ammo_types.find(AmmoDB.get_ammo("12_1_00buck"))
	tap("reload")
	await seconds(0.3)
	var open_x := crane.rotation.x
	check(fa.reloading and absf(rad_to_deg(open_x)) > 15.0 and absf(crane.rotation.z) < 0.001, "X breaks it open: the barrels hinge down %.0f degrees" % absf(rad_to_deg(open_x)))
	var muzzle := fa.viewmodel.weapon.find_child("Muzzle", true, false) as Node3D
	var breech := fa.viewmodel.weapon.find_child("SightRear", true, false) as Node3D
	var gun_up: Vector3 = fa.viewmodel.weapon.global_transform.basis.y.normalized()
	check((muzzle.global_position - fa.viewmodel.weapon.global_position).dot(gun_up) < -0.05, "muzzles down, not up")
	await seconds(3.2)
	check(not fa.reloading and bar.shells.size() == 2 and bar.fired == 0 and count_of("12_1_00buck") == 8 and absf(crane.rotation.x) < 0.01,
		"two hulls out, two shells in, shut (%d shells left of 10)" % count_of("12_1_00buck"))
	check(breech != null, "(it has a rear mark to aim along)")
	# Both barrels.
	var m: String = fa.toggle_mode()
	check(m == "both", "hold Y: BOTH")
	var shots := [0]
	var on_shot := func(_a) -> void: shots[0] += 1
	fa.shot_fired.connect(on_shot)
	_shot(fa)
	await ticks(3)
	fa.shot_fired.disconnect(on_shot)
	check(bar.shells.size() == 0 and bar.fired == 2, "one pull empties both")
	fa.toggle_mode()
	# The short barrels cost speed.
	var buck := AmmoDB.get_ammo("12_1_00buck")
	var short := _fps(buck.id, 12.5)
	check(short < buck.muzzle_fps - 60.0 and short > buck.muzzle_fps * 0.75, "00 buck leaves 12.5 in barrels at %.0f fps (%.0f from a full-length one)" % [short, buck.muzzle_fps])
	own("fan_the_hammer")
	fa.mag_item.fired = 0
	fa.mag_item.tube_push(buck)
	press("fire", true)
	await seconds(0.6)
	check(not fa.fanning, "Fan the Hammer is for revolvers, not this")
	press("fire", false)
	own("fan_the_hammer", false)


# ------------------------------------------------------------------ SPAS-12

func _spas() -> void:
	var fa = await _ready_gun("spas12")
	check(fa.pump_gun and fa.autocycle and fa.mode == "semi" and fa.mag_item.def.mag_capacity == 8, "the SPAS-12 starts as a gas gun, 8 in the tube")
	_shot(fa)
	await seconds(0.3)
	check(fa.chambered != null and not fa.spent and fa.mag_count == 7, "semi: the next shell is in the chamber by itself")
	check(fa.forend_offset() == 0.0, "and the forend doesn't move")
	var m: String = fa.toggle_mode()
	check(m == "pump" and not fa.autocycle, "hold Y: PUMP")
	_shot(fa)
	await ticks(2)
	check(fa.spent and fa.chambered == null and not _shot(fa, 0.5), "pump: the hull stays in and it won't fire again")
	fa.pump()
	await seconds(0.2)
	check(fa.forend_offset() > 0.03, "pumping it brings the forend back (%.0f mm)" % (fa.forend_offset() * 1000.0))
	await seconds(0.5)
	check(fa.chambered != null and not fa.spent and fa.mag_count == 6, "a full stroke (%.2f s) chambers the next" % fa._cycle_time())
	var fe := fa.viewmodel.weapon.find_child("Forend", true, false) as Node3D
	check(fe != null and absf(float(WeaponDB.weapon("spas12").rig.travel) - 0.09) < 0.001, "(its forend is a piece of its own: 90 mm of stroke)")
	fa.toggle_mode()
	check(fa.mode == "semi" and fa.autocycle, "and back to SEMI")
	own("slam_fire_all")
	check(not fa.slam_fire, "(a gas gun doesn't slam-fire)")
	own("slam_fire_all", false)


# ------------------------------------------------------------------ bursts and rates

func _burst(fa) -> int:
	var before: int = fa.mag_count + (1 if fa.chambered else 0)
	fa._next_shot = 0.0
	press("fire", true)
	await seconds(0.6)
	press("fire", false)
	await ticks(4)
	return before - (fa.mag_count + (1 if fa.chambered else 0))


func _bursts() -> void:
	var fa = await _ready_gun("vector", -1, true, true)
	check(fa.gun.wpn_mag.def.id == "mag_g21_25" and fa.mag_count == 25, "the Vector comes with the 25-round magazine")
	var mags := fa.viewmodel.weapon.find_child("Magazine", true, false) as Node3D
	await ticks(4)
	check((mags.find_child("Mag25", true, false) as Node3D).visible and not (mags.find_child("Mag13", true, false) as Node3D).visible, "and shows it")
	while fa.mode != "burst":
		fa.toggle_mode()
	await ticks(2)
	var n: int = await _burst(fa)
	check(n == 2, "its burst is two rounds (%d)" % n)
	while fa.mode != "auto":
		fa.toggle_mode()
	n = await _burst(fa)
	check(n >= 11 and n <= 13, "auto: %d rounds in 0.6 s (1,200 a minute)" % n)
	var fam = await _ready_gun("famas")
	while fam.mode != "burst":
		fam.toggle_mode()
	await ticks(2)
	n = await _burst(fam)
	check(n == 3, "the FAMAS's burst is three (%d)" % n)
	check(float(WeaponDB.rig("vector").auto_climb) < 0.5 * float(WeaponDB.rig("mac10").auto_climb) and float(WeaponDB.weapon("vector").recoil) < float(WeaponDB.weapon("ump45").recoil),
		"the Vector climbs less than half as much as a MAC-10 and kicks less than a UMP")


func _open_bolts() -> void:
	var rates := []
	for id in ["uzi", "m60", "tec9", "mp7", "p90"]:
		var fa = await _ready_gun(id)
		while fa.mode != "auto":
			fa.toggle_mode()
		await ticks(2)
		var n: int = await _burst(fa)
		var want := float(WeaponDB.weapon(id).rpm) * 0.6 / 60.0
		rates.append("%s %d" % [id, n])
		if absf(n - want) > 1.6:
			check(false, "%s fired %d in 0.6 s, expected about %.1f" % [id, n, want])
	check(true, "rates of fire, rounds in 0.6 s: %s" % ", ".join(rates))
	check(bool(WeaponDB.rig("uzi").get("open_bolt", false)) and bool(WeaponDB.rig("m60").get("open_bolt", false)) and not bool(WeaponDB.rig("mp7").get("open_bolt", false)),
		"the Uzi and the M60 fire from an open bolt")
	var m60 = await _ready_gun("m60")
	check(WeaponDB.weapon("m60").modes == ["auto"] and m60.gun.wpn_mag.def.id == "belt_m60" and m60.gun.wpn_mag.def.mag_capacity == 100, "the M60: a 100-round belt, auto only")
	var kg: float = m60.gun.weight()
	check(kg > 11.5 and kg < 13.5 and float(WeaponDB.rig("m60").reload) >= 6.0, "%.1f lb with a full belt, and %.0f s to put a new one in" % [kg * 2.2046, float(WeaponDB.rig("m60").reload)])
	give(InvItem.magazine(AmmoDB.get_ammo("308_1_m80"), 100, "belt_m60"))
	m60.mag_item.mag_count = 3
	tap("reload")
	await seconds(4.0)
	check(m60.reloading, "still at it after 4 s")
	await seconds(5.0)
	check(not m60.reloading and m60.mag_count == 100, "a fresh belt: 100")


# ------------------------------------------------------------------ folding stocks

func _stocks() -> void:
	var bad := []
	var notes := []
	for id in ["uzi", "mp7", "vector", "spas12"]:
		var gun := InvItem.loaded(id, AmmoDB.get_ammo(String(WeaponDB.weapon(id).rig.zero_ammo)))
		var folded := gun.footprint()
		var r0 := float(WeaponDB.stats(gun).recoil)
		var aim0: Vector3 = WeaponDB.view_pose(gun).aim
		WeaponDB.toggle_fold(gun.mods.stock)
		var out := gun.footprint()
		var r1 := float(WeaponDB.stats(gun).recoil)
		var aim1: Vector3 = WeaponDB.view_pose(gun).aim
		if out.x != folded.x + 1 or r1 >= r0 * 0.8 or not (aim1.z > aim0.z + 0.1):
			bad.append("%s %s -> %s, recoil %.2f -> %.2f, eye %.2f -> %.2f" % [id, folded, out, r0, r1, aim0.z, aim1.z])
		var fa = _arm(gun)
		await ticks(6)
		var a := fa.viewmodel.weapon.find_child("StockOut", true, false) as Node3D
		var b := fa.viewmodel.weapon.find_child("StockFolded", true, false) as Node3D
		if a == null or b == null or not a.visible or b.visible:
			bad.append(id + " shows the wrong stock")
		notes.append("%s %d to %d squares" % [id, folded.x, out.x])
	check(bad.is_empty(), "four stocks swing out: a square longer, less kick, your eye closer (%s)%s" % [", ".join(notes), "" if bad.is_empty() else ": " + "; ".join(bad)])


# ------------------------------------------------------------------ P90

func _p90() -> void:
	var fa = await _ready_gun("p90")
	var s: Dictionary = WeaponDB.sight(fa.gun)
	check(String(s.kind) == "optic" and String(s.part) == "sight_p90" and float(s.magnification) == 1.0 and String(s.reticle.kind) == "holo",
		"the P90's ring sight is its sight: a circle and a dot, no magnification")
	var optic := fa.viewmodel.weapon.find_child("Optic", true, false) as Node3D
	check(optic != null and optic.find_child("Lens", true, false) != null and is_instance_valid(fa.optic_node), "it has the glass the reticle is drawn on")
	check(not WeaponDB.accepts(fa.gun, "sight", InvItem.create("holo")) and WeaponDB.weapon("p90").slots.sight.required, "and it stays on")
	var mag := fa.viewmodel.weapon.find_child("Magazine", true, false) as Node3D
	var box := _bounds(mag, [])
	check(box.size.z > 0.2 and box.size.y < 0.03 and box.position.y > 0.01, "the magazine lies flat along the top (%.0f mm long)" % (box.size.z * 1000.0))
	check((WeaponDB.rig("p90").mag_axis as Vector3).y > 0.0, "and lifts off upward")
	own("cowboy")
	check(fa.quirk_refuses() != "", "(a Cowboy won't use it: it's an optic)")
	own("cowboy", false)


# ------------------------------------------------------------------ hostiles, loot, the shop

func _hostiles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 60
	var bad := []
	for id: String in GUNS:
		var kit: Dictionary = EnemyArms.build(id, rng)
		var gun: InvItem = kit.item
		var prof: Dictionary = EnemyArms.profile(gun)
		var held: int = gun.wpn_mag.mag_count
		if held != int(SPEC[id][2]) or (kit.spares as Array).is_empty() or (String(WeaponDB.weapon(id).action) != "revolver" and gun.wpn_chamber == null):
			bad.append("%s built with %d" % [id, held])
		if String(prof.pose) != ("pistol" if String(SPEC[id][1]) == "sidearm" else "rifle"):
			bad.append(id + " pose")
	check(bad.is_empty(), "a hostile can carry any of them, loaded, with spares%s" % ("" if bad.is_empty() else ": " + ", ".join(bad)))
	var vec: Dictionary = EnemyArms.build("vector", rng)
	check((vec.item as InvItem).wpn_mag.def.id == "mag_g21_25" and ((vec.item as InvItem).mods.stock as InvItem).get_meta("extended", false),
		"theirs has the 25-round magazine and the stock out")
	var saw: Dictionary = EnemyArms.profile(EnemyArms.build("sawedoff", rng).item)
	var m60: Dictionary = EnemyArms.profile(EnemyArms.build("m60", rng).item)
	check(saw.revolver and float(saw.per_round) > 0.0 and int((saw.squeeze as Vector2i).y) == 1 and int((m60.squeeze as Vector2i).y) >= 3,
		"they fire the sawed-off a barrel at a time and reload it by hand; the M60 in bursts")
	var seen := {}
	for i in 4000:
		var g := EnemyArms.roll(rng)
		seen[g] = int(seen.get(g, 0)) + 1
	var all := true
	for id: String in GUNS:
		all = all and seen.has(id)
	check(all and int(seen.m60) < int(seen.famas), "mercenaries turn up with every one of them; the M60 is the rare one (%d M60s to %d FAMAS in 4,000)" % [int(seen.get("m60", 0)), int(seen.get("famas", 0))])
	var themed := {cartel = ["uzi", "tec9", "deagle"], cowboys = ["m29", "sawedoff"], football = ["spas12"], gangsters = ["sawedoff"], pirates = ["sawedoff"]}
	var miss := []
	for f: String in themed:
		for id: String in themed[f]:
			if not (Faction.info(f).guns as Dictionary).has(id):
				miss.append(f + " " + id)
	check(miss.is_empty() and (Faction.info("cartel").leader_guns as Dictionary).has("deagle"), "the cartel, cowboys, players, gangsters and pirates have the ones that suit them; the kingpin a Desert Eagle")


func _loot() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var got := {}
	var bad := []
	for i in 600:
		var lot := WeaponDB.loot_fun_gun(rng)
		var gun: InvItem = lot[0]
		var id := gun.def.weapon_id
		got[id] = int(got.get(id, 0)) + 1
		if lot.size() < 2:
			bad.append(id + " alone")
		for extra: InvItem in lot.slice(1):
			var d := extra.def
			if d.is_mag() and not d.mag_tube and not (d.mag_family in WeaponDB.weapon(id).slots.magazine.accepts):
				bad.append("%s with %s" % [id, d.id])
			if d.ammo_id != "" and not AmmoDB.fits(String(WeaponDB.weapon(id).caliber), d.caliber):
				bad.append("%s with %s" % [id, d.id])
	check(got.size() == 11 and bad.is_empty() and int(got.m60) < int(got.sawedoff), "as loot each comes with a magazine or rounds that fit it (600 draws: %s)%s" % [
		str(got), "" if bad.is_empty() else ": " + ", ".join(bad.slice(0, 6))])
	var one := WeaponDB.loot_fun_gun(rng, ["m60"])
	check((one[0] as InvItem).def.weapon_id == "m60", "(a draw can be kept to some of them)")
	check(WeaponDB.default_mag("vector") == "mag_g21_25" and WeaponDB.default_mag("uzi") == "mag_uzi" and WeaponDB.default_mag("m29") == "" and WeaponDB.default_mag("m4a1") == "mag_stanag",
		"each gun's usual magazine")


# ------------------------------------------------------------------ hostiles using them

func _rounds_in(e) -> int:
	var it: InvItem = e.weapon_item
	return (it.wpn_mag.mag_count if it.wpn_mag else 0) + (1 if it.wpn_chamber else 0)


func _firefight() -> void:
	# One hostile with each, awake, eight yards off: they bring it up and shoot it.
	_arm(InvItem.loaded("m29", AmmoDB.get_ammo("44_1_jhp240")))
	var quiet := []
	var held := []
	for id: String in GUNS:
		await put(Vector3.ZERO)
		heal()
		var e = foe(Vector3(0, 0, -7.5), id, "regular", true)
		e.rotation.y = PI               # facing you
		e.awareness = 1.0
		e.last_known = p.global_position
		var before := _rounds_in(e)
		var t := 0.0
		while t < 6.0 and _rounds_in(e) >= before:
			await seconds(0.25)
			t += 0.25
			heal()
			p.global_position = Vector3(0, 0.02, 0)
		if _rounds_in(e) >= before:
			quiet.append(id)
		if e.gun == null or not is_instance_valid(e.gun) or e.gun_id != id:
			held.append(id)
		e.queue_free()
		await ticks(4)
	heal()
	check(held.is_empty(), "a hostile holds each of them%s" % ("" if held.is_empty() else ": not " + ", ".join(held)))
	check(quiet.is_empty(), "and shoots at you with it inside six seconds%s" % ("" if quiet.is_empty() else ": not " + ", ".join(quiet)))
