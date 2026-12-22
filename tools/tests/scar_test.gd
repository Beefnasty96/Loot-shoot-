extends SceneTree
## FN SCAR-L: its figures (5.56, 16 in, semi / auto at ~600 rpm, 7.2 lb), any STANAG fits
## (an AKM magazine doesn't), its flash hider fits the M4 too, the side-folding stock (folded:
## shorter, kicks more), its parts on the model, the folding irons lie down under an optic,
## full auto, aiming through the peep and the hooded post at 1.5x (the peep hidden on the
## sights, shown at the hip), loot, the range, saves, its hands.
## Run: godot --headless --fixed-fps 60 -s tools/tests/scar_test.gd

var f := 0
var fails := 0
var rs
var p
var fa
var gun
var shots := 0
var eye_out := 0.0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shooting_range.tscn").instantiate()
	root.add_child(rs)


func _node(n: String) -> Node3D:
	return fa.viewmodel.weapon.find_child(n, true, false) as Node3D


func _shown(n: String) -> bool:
	var m := _node(n)
	return m != null and m.is_visible_in_tree()


func _on_shot(_a) -> void:
	shots += 1


func _aligned() -> float:
	var eye: Vector3 = p.fp_camera.global_position
	var rear := _node("SightRear").global_position
	var front := _node("SightFront").global_position
	return (front - eye).normalized().cross((rear - eye).normalized()).length()


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		var ball: AmmoType = AmmoDB.get_ammo("556_1_m193")
		var w: Dictionary = WeaponDB.weapon("scar_l")
		check(w.caliber == "5.56 NATO" and w.slot == "primary" and w.kind == "rifle" and w.modes == ["semi", "auto"] and w.rpm == 600,
			"SCAR-L: 5.56, primary, semi / auto at 600 rpm")
		check(absf(float(w.barrel_in) - 16.0) < 0.01, "16 in barrel")
		gun = InvItem.scar(ball, 30, true)
		check(gun.wpn_mag.def.id == "mag_stanag" and gun.wpn_mag.mag_count == 30 and gun.wpn_chamber != null, "comes with a STANAG in, one chambered")
		check(not WeaponDB.accepts(gun, "magazine", InvItem.magazine(AmmoDB.get_ammo("762_1_ps"), 30, "mag_akm")), "an AKM magazine doesn't fit")
		check(gun.mods.muzzle.def.id == "fh_scar" and WeaponDB.accepts(InvItem.rifle(ball, 30, true), "muzzle", InvItem.create("fh_scar")),
			"its own flash hider, which fits the M4 too")
		check(WeaponDB.accepts(gun, "upper_rail", InvItem.create("holo")) and WeaponDB.accepts(gun, "tactical", InvItem.create("light_m3"))
			and WeaponDB.accepts(gun, "muzzle", InvItem.create("supp_556")), "takes an optic, a light and the 5.56 can")
		var stock: InvItem = gun.mods.stock
		check(stock != null and WeaponDB.is_extended(stock), "the stock comes out")
		var st_out: Dictionary = WeaponDB.stats(gun)
		check(absf(st_out.weight - 3.27) < 0.03 and st_out.working, "3.27 kg (7.2 lb) without a magazine (%.2f), works" % st_out.weight)
		WeaponDB.toggle_fold(stock)
		var st_fold: Dictionary = WeaponDB.stats(gun)
		check(st_fold.recoil > st_out.recoil * 1.3, "folded it kicks more (%.2f vs %.2f)" % [st_fold.recoil, st_out.recoil])
		check(gun.footprint().x < InvItem.scar(ball).footprint().x, "and it's a square shorter (%s)" % str(gun.footprint()))
		WeaponDB.toggle_fold(stock)
		var ok := true
		for id in ["scar_l", "stock_scar", "fh_scar"]:
			ok = ok and ResourceLoader.exists(ItemDB.get_def(id).icon_path)
		check(ok, "icons for the gun, its stock and its flash hider")
		var rng := RandomNumberGenerator.new()
		rng.seed = 64
		var n := 0
		for i in 800:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if g.def.id == "scar_l":
				n += 1
				if g.wpn_mag.mag_count > 0 and g.wpn_mag.mag_ammo.caliber != "5.56 NATO":
					n = -999
		check(n > 8 and n < 60, "SCARs turn up as loot, loaded with 5.56 (%d of 800)" % n)
		var bench := false
		for c in rs.get_children():
			if c.is_in_group("loot_container"):
				for e in c.grid.entries:
					if (e.item as InvItem).def.id == "scar_l":
						bench = true
		check(bench, "a SCAR-L on the range's gun bench")
		check("scar_l" in EnemyArms.carried(), "enemies can carry it")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "scar_l" and back.wpn_mag.mag_count == 30 and WeaponDB.is_extended(back.mods.stock), "saves and loads, stock out")
		p = rs.player
		var eq = p.character.equipment
		eq.weapons.erase("primary")
		eq.arm(gun)
		p.switch_weapon("rifle")
	if f == 20:
		fa = p.primary_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and p.firearm == fa, "SCAR-L in your hands")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_scar.glb"), "with its own hands")
		var ok := true
		for n in ["Upper", "Lower", "Barrel", "Grip", "Trigger", "Selector", "Bolt", "SightLeafFront", "SightLeafRear", "Peep", "StockOut",
				"Magazine", "Part_fh_scar"]:
			if not _shown(n):
				ok = false
				print("  missing/hidden: " + n)
		check(ok, "all of the SCAR's parts are on the model, its flash hider on the thread")
		check(not _shown("StockFolded"), "the folded stock isn't shown with it out")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.4354) < 0.004 and absf(mz.y) < 0.002, "muzzle at the flash hider's end, 16 in of barrel (%.3f)" % mz.z)
		check(absf(_node("SightLeafRear").rotation.x) < 0.01 and absf(_node("SightLeafFront").rotation.x) < 0.01, "the irons stand up")
		fa.toggle_mode()
		check(fa.mode == "auto", "Y: AUTO")
		Input.action_press("fire")
	if f == 80:
		Input.action_release("fire")
		print("auto: %d in 1 s" % shots)
		check(shots >= 8 and shots <= 12, "full auto at ~600 rpm (%d in a second)" % shots)
		fa.toggle_mode()
	if f == 100:
		check(_shown("Peep"), "at the hip the peep is there")
		Input.action_press("aim")
	if f == 100 + 70:
		var a := _aligned()
		check(a < 0.002, "stock out: eye, peep and post in a line (%.4f)" % a)
		check(not _shown("Peep"), "on the sights you look straight through the peep (hidden)")
		eye_out = p.fp_camera.global_position.distance_to(_node("SightRear").global_position)
		check(eye_out > 0.12 and eye_out < 0.18, "shouldered, the eye 6 in behind the peep (%.3f m)" % eye_out)
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "iron sights magnify 1.5x (%.1f deg)" % p.fp_camera.fov)
		Input.action_release("aim")
		# An optic on the rail: the irons fold flat.
		gun.mods.upper_rail = InvItem.create("holo")
		fa.refresh()
	if f == 170 + 20:
		var r := _node("SightLeafRear").rotation.x
		var fr := _node("SightLeafFront").rotation.x
		check(r < -1.4 and fr > 1.4, "with a holographic sight on, the irons lie down (%.2f, %.2f)" % [r, fr])
		gun.mods.erase("upper_rail")
		WeaponDB.toggle_fold(gun.mods.stock)
		fa.refresh()
	if f == 190 + 20:
		check(absf(_node("SightLeafRear").rotation.x) < 0.01, "optic off: they stand back up")
		check(_shown("StockFolded") and not _shown("StockOut"), "folded: the stock lies along the right side")
		Input.action_press("aim")
	if f == 210 + 70:
		var a := _aligned()
		check(a < 0.002, "stock folded: still in a line (%.4f)" % a)
		var eye_f: float = p.fp_camera.global_position.distance_to(_node("SightRear").global_position)
		check(eye_f > eye_out + 0.1, "folded, held out: the eye further back (%.3f m)" % eye_f)
		Input.action_release("aim")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
