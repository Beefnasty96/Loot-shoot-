extends SceneTree
## M14: its figures (22 in barrel, 4.1 kg, 700 rpm, SEMI / AUTO, closed bolt, 7.62 NATO),
## the 20- and 10-round magazines, its parts on the model, aiming through the real peep and
## post at 1.5x, fire, saves, loot, the range, the pawn shop, and its own hands.
## Run: godot --headless --fixed-fps 60 -s tools/tests/m14_test.gd

var f := 0
var fails := 0
var rs
var p
var fa
var gun
var shots := 0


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
		var ball: AmmoType = AmmoDB.get_ammo("308_1_m80")
		var w: Dictionary = WeaponDB.weapon("m14")
		check(w.caliber == ".308 Win" and w.slot == "primary" and w.kind == "rifle" and w.modes == ["semi", "auto"] and w.rpm == 700,
			"M14: 7.62x51 (.308 loads), primary, SEMI / AUTO at 700 rpm")
		check(not WeaponDB.rig("m14").get("open_bolt", false), "closed bolt")
		check(absf(float(w.barrel_in) - 22.0) < 0.01, "22 in barrel")
		gun = InvItem.m14(ball, 20, true)
		check(gun.wpn_mag.def.id == "mag_m14" and gun.wpn_mag.mag_count == 20 and gun.wpn_mag.def.mag_capacity == 20 and gun.wpn_chamber != null,
			"comes with a 20-round magazine in, chambered")
		check(WeaponDB.accepts(gun, "magazine", InvItem.magazine(ball, 10, "mag_m14_10")), "the 10-round magazine fits")
		check(not WeaponDB.accepts(gun, "magazine", InvItem.magazine(ball, 30, "mag_stanag")), "a STANAG doesn't")
		check(not WeaponDB.accepts(gun, "magazine", InvItem.magazine(ball, 30, "mag_akm")), "an AK magazine doesn't")
		check(WeaponDB.MAG_FAMILIES.get("m14_762") == ".308 Win", "its magazine family is 7.62 NATO")
		var st := WeaponDB.stats(gun)
		check(absf(st.weight - 4.1) < 0.5, "heavy: about 4.1 kg (%.2f)" % st.weight)
		check(st.working, "works")
		var ok := true
		for id in ["m14", "mag_m14", "mag_m14_10"]:
			ok = ok and ResourceLoader.exists(ItemDB.get_def(id).icon_path)
		check(ok, "icons for the gun and its magazines")
		# Loot, range, pawn shop.
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		var n := 0
		for i in 600:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if g.def.id == "m14":
				n += 1
				if g.wpn_mag.mag_count > 0 and g.wpn_mag.mag_ammo.caliber != ".308 Win":
					n = -999
		check(n > 8 and n < 70, "M14s turn up as loot, loaded with .308 (%d of 600)" % n)
		var bench := false
		var crate_mags := 0
		for c in rs.get_children():
			if c.is_in_group("loot_container"):
				for e in c.grid.entries:
					var it: InvItem = e.item
					if it.def.id == "m14":
						bench = true
					if it.def.id == "mag_m14" or it.def.id == "mag_m14_10":
						crate_mags += 1
		check(bench, "an M14 on the range's gun bench")
		check(crate_mags >= 4, "M14 magazines in the supply crate (%d)" % crate_mags)
		var src := FileAccess.get_file_as_string("res://scripts/levels/strip_mall.gd")
		check(src.contains("\"mag_m14\""), "the pawn shop can stock M14 magazines")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "m14" and back.wpn_mag.mag_count == 20, "saves and loads")
		p = rs.player
		var eq = p.character.equipment
		eq.weapons.erase("primary")
		eq.arm(gun)
		p.switch_weapon("rifle")
	if f == 20:
		fa = p.primary_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and p.firearm == fa, "M14 in your hands")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_m14.glb"), "with its own hands (grip, handguard)")
		var ok := true
		for n in ["Receiver", "Barrel", "Bolt", "Forend", "Stock", "TriggerGuard", "Trigger", "Magazine", "Muzzle"]:
			if _node(n) == null or not _node(n).is_visible_in_tree():
				ok = false
				print("  missing/hidden: " + n)
		check(ok, "all of the M14's parts are on the model")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.5576) < 0.003 and absf(mz.y) < 0.002, "muzzle on the bore, 22 in out (%.3f)" % mz.z)
		check(fa.mode == "semi", "starts on SEMI")
		Input.action_press("fire")
	if f == 22:
		Input.action_release("fire")
		check(shots == 1, "SEMI: one shot")
	if f == 30:
		check(fa.toggle_mode() == "auto", "Y: AUTO")
		shots = 0
		Input.action_press("fire")
	if f == 30 + 60:
		Input.action_release("fire")
		print("auto: %d in 1 s" % shots)
		check(shots >= 10 and shots <= 13, "full auto at ~700 rpm (%d in 1 s)" % shots)
		Input.action_press("aim")
	if f == 90 + 130:
		check(_node("SightRear") != null, "aimed: through the real peep (no overlay)")
		var a := _aligned()
		check(a < 0.002, "eye, peep and post in a line (%.4f)" % a)
		var eye_back: float = p.fp_camera.global_position.distance_to(_node("SightRear").global_position)
		check(eye_back > 0.06 and eye_back < 0.13, "the eye behind the peep (%.3f m)" % eye_back)
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "iron sights magnify 1.5x (%.1f deg)" % p.fp_camera.fov)
		Input.action_release("aim")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
