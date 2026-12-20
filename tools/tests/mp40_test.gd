extends SceneTree
## MP40: its figures (9.9 in barrel, 4 kg, 550 rpm, AUTO only, open bolt), the 32-round
## stick, the underfolding stock (folded: shorter, kicks more; out: shouldered), its parts
## on the model, aiming through the real notch and hooded post at 1.5x with the stock out
## and folded, fire, saves, loot, the range, the pawn shop, and its own hands.
## Run: godot --headless --fixed-fps 60 -s tools/tests/mp40_test.gd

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
		var ball: AmmoType = AmmoDB.get_ammo("9_1_fmj124")
		var w: Dictionary = WeaponDB.weapon("mp40")
		check(w.caliber == "9x19mm" and w.slot == "primary" and w.kind == "smg" and w.modes == ["auto"] and w.rpm == 550,
			"MP40: 9mm, primary, AUTO only at 550 rpm")
		check(WeaponDB.rig("mp40").get("open_bolt", false), "fires from an open bolt")
		check(absf(float(w.barrel_in) - 9.87) < 0.01, "9.9 in barrel")
		gun = InvItem.mp40(ball, 32, true)
		check(gun.wpn_mag.def.id == "mag_mp40" and gun.wpn_mag.mag_count == 32 and gun.wpn_mag.def.mag_capacity == 32 and gun.wpn_chamber != null,
			"comes with a 32-round stick in, cocked")
		check(not WeaponDB.accepts(gun, "magazine", InvItem.magazine(ball, 30, "mag_mp5")), "an MP5 magazine doesn't fit")
		check(WeaponDB.MAG_FAMILIES.get("mp40_9mm") == "9x19mm", "its magazine family is 9mm")
		var stock: InvItem = gun.mods.stock
		check(stock != null and WeaponDB.is_extended(stock), "the stock comes out")
		var st_out: Dictionary = WeaponDB.stats(gun)
		check(absf(st_out.weight - 3.97) < 0.03, "about 4 kg without a magazine (%.2f)" % st_out.weight)
		check(st_out.working, "works")
		WeaponDB.toggle_fold(stock)
		var st_fold: Dictionary = WeaponDB.stats(gun)
		check(st_fold.recoil > st_out.recoil * 1.3, "folded it kicks more (%.2f vs %.2f)" % [st_fold.recoil, st_out.recoil])
		check(gun.footprint().x < InvItem.mp40(ball).footprint().x, "and it's a square shorter (%s)" % str(gun.footprint()))
		WeaponDB.toggle_fold(stock)
		var ok := true
		for id in ["mp40", "mag_mp40", "stock_mp40"]:
			ok = ok and ResourceLoader.exists(ItemDB.get_def(id).icon_path)
		check(ok, "icons for the gun, its magazine and its stock")
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		var n := 0
		for i in 600:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if g.def.id == "mp40":
				n += 1
				if g.wpn_mag.mag_count > 0 and g.wpn_mag.mag_ammo.caliber != "9x19mm":
					n = -999
		check(n > 10 and n < 60, "MP40s turn up as loot, loaded with 9mm (%d of 600)" % n)
		var bench := false
		var crate_mags := 0
		for c in rs.get_children():
			if c.is_in_group("loot_container"):
				for e in c.grid.entries:
					var it: InvItem = e.item
					if it.def.id == "mp40":
						bench = true
					if it.def.id == "mag_mp40":
						crate_mags += 1
		check(bench, "an MP40 on the range's gun bench")
		check(crate_mags >= 3, "MP40 magazines in the supply crate (%d)" % crate_mags)
		var src := FileAccess.get_file_as_string("res://scripts/levels/strip_mall.gd")
		check(src.contains("\"mag_mp40\""), "the pawn shop can stock MP40 magazines")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "mp40" and back.wpn_mag.mag_count == 32 and WeaponDB.is_extended(back.mods.stock), "saves and loads, stock out")
		p = rs.player
		var eq = p.character.equipment
		eq.weapons.erase("primary")
		eq.arm(gun)
		p.switch_weapon("rifle")
	if f == 20:
		fa = p.primary_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and p.firearm == fa, "MP40 in your hands")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_mp40.glb"), "with its own hands (grip, magazine housing)")
		var ok := true
		for n in ["Receiver", "Barrel", "Bolt", "MagHousing", "Grip", "TriggerGuard", "Trigger", "StockOut", "Magazine", "Muzzle"]:
			if _node(n) == null or not _node(n).is_visible_in_tree():
				ok = false
				print("  missing/hidden: " + n)
		check(ok, "all of the MP40's parts are on the model")
		check(_node("StockFolded") == null or not _node("StockFolded").is_visible_in_tree(), "the folded stock isn't shown with it out")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.2508) < 0.003 and absf(mz.y) < 0.002, "muzzle on the bore, 9.9 in out (%.3f)" % mz.z)
		check(fa.mode == "auto", "AUTO")
		Input.action_press("fire")
	if f == 20 + 60:
		Input.action_release("fire")
		print("auto: %d in 1 s" % shots)
		check(shots >= 8 and shots <= 11, "full auto at ~550 rpm (%d in 1 s)" % shots)
		Input.action_press("aim")
	if f == 80 + 70:
		var a := _aligned()
		check(a < 0.002, "stock out: eye, notch and post in a line (%.4f)" % a)
		eye_out = p.fp_camera.global_position.distance_to(_node("SightRear").global_position)
		check(eye_out > 0.2 and eye_out < 0.3, "shouldered, the eye just behind the receiver (%.3f m)" % eye_out)
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "iron sights magnify 1.5x (%.1f deg)" % p.fp_camera.fov)
		Input.action_release("aim")
		WeaponDB.toggle_fold(gun.mods.stock)
		fa.refresh()
	if f == 150 + 40:
		Input.action_press("aim")
	if f == 190 + 70:
		var a := _aligned()
		check(a < 0.002, "stock folded: still in a line (%.4f)" % a)
		var eye_f: float = p.fp_camera.global_position.distance_to(_node("SightRear").global_position)
		check(eye_f > eye_out + 0.1, "folded, held out: the eye further back (%.3f m)" % eye_f)
		Input.action_release("aim")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
