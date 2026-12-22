extends SceneTree
## Saiga-12K: its figures (12 gauge, 16.9 in, semi only), the 8-round box magazine (the
## Benelli's and Mossberg's tubes don't fit), the side-folding stock (folded: shorter, kicks
## more; out: shouldered), its parts on the model, semi fire with buckshot, aiming through
## the notch and the post at 1.5x both ways, loot, the range, the pawn shop, saves, its hands.
## Run: godot --headless --fixed-fps 60 -s tools/tests/saiga_test.gd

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
		var buck: AmmoType = AmmoDB.get_ammo("12_1_00buck")
		var w: Dictionary = WeaponDB.weapon("saiga12k")
		check(w.caliber == "12 gauge" and w.slot == "primary" and w.kind == "shotgun" and w.modes == ["semi"], "Saiga-12K: 12 gauge, primary, semi only")
		check(absf(float(w.barrel_in) - 16.9) < 0.01, "16.9 in barrel")
		gun = InvItem.saiga(buck, 8, true)
		check(gun.wpn_mag.def.id == "mag_saiga" and gun.wpn_mag.mag_count == 8 and gun.wpn_mag.def.mag_capacity == 8 and gun.wpn_chamber != null,
			"comes with an 8-round magazine in, one chambered")
		check(WeaponDB.MAG_FAMILIES.get("saiga_12") == "12 gauge", "its magazine family is 12 gauge")
		check(not WeaponDB.accepts(gun, "magazine", InvItem.magazine(AmmoDB.get_ammo("762_1_ps"), 30, "mag_akm")), "an AKM magazine doesn't fit")
		var stock: InvItem = gun.mods.stock
		check(stock != null and WeaponDB.is_extended(stock), "the stock comes out")
		var st_out: Dictionary = WeaponDB.stats(gun)
		check(absf(st_out.weight - 3.6) < 0.03 and st_out.working, "3.6 kg (7.9 lb) without a magazine (%.2f), works" % st_out.weight)
		WeaponDB.toggle_fold(stock)
		var st_fold: Dictionary = WeaponDB.stats(gun)
		check(st_fold.recoil > st_out.recoil * 1.3, "folded it kicks more (%.2f vs %.2f)" % [st_fold.recoil, st_out.recoil])
		check(gun.footprint().x < InvItem.saiga(buck).footprint().x, "and it's a square shorter (%s)" % str(gun.footprint()))
		WeaponDB.toggle_fold(stock)
		var ok := true
		for id in ["saiga12k", "mag_saiga", "stock_saiga"]:
			ok = ok and ResourceLoader.exists(ItemDB.get_def(id).icon_path)
		check(ok, "icons for the gun, its magazine and its stock")
		var rng := RandomNumberGenerator.new()
		rng.seed = 64
		var n := 0
		for i in 800:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if g.def.id == "saiga12k":
				n += 1
				if g.wpn_mag.mag_count > 0 and g.wpn_mag.mag_ammo.caliber != "12 gauge":
					n = -999
		check(n > 8 and n < 60, "Saigas turn up as loot, loaded with 12 gauge (%d of 800)" % n)
		var bench := false
		var mags := 0
		for c in rs.get_children():
			if c.is_in_group("loot_container"):
				for e in c.grid.entries:
					var it: InvItem = e.item
					if it.def.id == "saiga12k":
						bench = true
					if it.def.id == "mag_saiga":
						mags += 1
		check(bench, "a Saiga-12K on the range's gun bench")
		check(mags >= 4, "Saiga magazines in the supply crate (%d)" % mags)
		var src := FileAccess.get_file_as_string("res://scripts/levels/strip_mall.gd")
		check(src.contains("\"mag_saiga\""), "the pawn shop can stock Saiga magazines")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "saiga12k" and back.wpn_mag.mag_count == 8 and WeaponDB.is_extended(back.mods.stock), "saves and loads, stock out")
		p = rs.player
		var eq = p.character.equipment
		eq.weapons.erase("primary")
		eq.arm(gun)
		p.switch_weapon("rifle")
	if f == 20:
		fa = p.primary_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and p.firearm == fa, "Saiga-12K in your hands")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_saiga.glb"), "with its own hands")
		var ok := true
		for n in ["Receiver", "TopCover", "Barrel", "Handguard", "Bolt", "Grip", "TriggerGroup", "Trigger", "StockOut", "Magazine", "Muzzle"]:
			if _node(n) == null or not _node(n).is_visible_in_tree():
				ok = false
				print("  missing/hidden: " + n)
		check(ok, "all of the Saiga's parts are on the model")
		check(_node("StockFolded") == null or not _node("StockFolded").is_visible_in_tree(), "the folded stock isn't shown with it out")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.4301) < 0.004 and absf(mz.y) < 0.002, "muzzle on the bore, 16.9 in out (%.3f)" % mz.z)
		Input.action_press("fire")
	if f == 24:
		Input.action_release("fire")
	if f == 40:
		Input.action_press("fire")
	if f == 44:
		Input.action_release("fire")
	if f == 70:
		check(shots == 2 and fa.mag_count == 6 and fa.chambered != null, "two shots, one per press (6 + 1 left)")
		Input.action_press("aim")
	if f == 70 + 70:
		var a := _aligned()
		check(a < 0.002, "stock out: eye, notch and post in a line (%.4f)" % a)
		eye_out = p.fp_camera.global_position.distance_to(_node("SightRear").global_position)
		check(eye_out > 0.24 and eye_out < 0.33, "shouldered, the eye on the comb (%.3f m)" % eye_out)
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "iron sights magnify 1.5x (%.1f deg)" % p.fp_camera.fov)
		Input.action_release("aim")
		WeaponDB.toggle_fold(gun.mods.stock)
		fa.refresh()
	if f == 140 + 40:
		check(_node("StockFolded") != null and _node("StockFolded").is_visible_in_tree() and not _node("StockOut").is_visible_in_tree(),
			"folded: the stock lies along the right side")
		Input.action_press("aim")
	if f == 180 + 70:
		var a := _aligned()
		check(a < 0.002, "stock folded: still in a line (%.4f)" % a)
		var eye_f: float = p.fp_camera.global_position.distance_to(_node("SightRear").global_position)
		check(eye_f > eye_out + 0.08, "folded, held out: the eye further back (%.3f m)" % eye_f)
		Input.action_release("aim")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
