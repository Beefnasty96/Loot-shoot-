extends SceneTree
## Steyr AUG A1: its figures (20 in barrel, 3.6 kg, 680 rpm, SEMI / AUTO, 5.56), the
## 30- and 42-round magazines, the built-in 1.5x scope (ring reticle, 70 mm eye relief), its parts on the model, aiming through the real peep and
## post at 1.5x, fire, saves, loot, the range, the pawn shop, and its own hands.
## Run: godot --headless --fixed-fps 60 -s tools/tests/aug_test.gd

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
		var ball: AmmoType = AmmoDB.get_ammo("556_1_m193")
		var w: Dictionary = WeaponDB.weapon("aug_a1")
		check(w.caliber == "5.56 NATO" and w.slot == "primary" and w.kind == "rifle" and w.modes == ["semi", "auto"] and w.rpm == 680,
			"AUG: 5.56, primary, SEMI / AUTO at 680 rpm")
		check(not WeaponDB.rig("aug_a1").get("open_bolt", false), "closed bolt")
		check(absf(float(w.barrel_in) - 20.0) < 0.01, "20 in barrel")
		gun = InvItem.aug(ball, 30, true)
		check(gun.wpn_mag.def.id == "mag_aug" and gun.wpn_mag.mag_count == 30 and gun.wpn_mag.def.mag_capacity == 30 and gun.wpn_chamber != null,
			"comes with a 30-round magazine in, chambered")
		check(WeaponDB.accepts(gun, "magazine", InvItem.magazine(ball, 42, "mag_aug_42")), "the 42-round magazine fits")
		check(not WeaponDB.accepts(gun, "magazine", InvItem.magazine(ball, 30, "mag_stanag")), "a STANAG doesn't (it takes its own)")
		check(not WeaponDB.weapon("aug_a1").slots.has("optic") and not WeaponDB.weapon("aug_a1").slots.has("upper_rail"), "no rail: no other optics go on")
		check(WeaponDB.MAG_FAMILIES.get("aug_556") == "5.56 NATO", "its magazine family is 5.56")
		var sg := WeaponDB.sight(gun)
		check(sg.kind == "optic" and sg.part == "scope_aug" and absf(sg.magnification - 1.5) < 0.01 and sg.reticle.kind == "ring",
			"aims through its built-in 1.5x scope, ring reticle")
		check(gun.mods.has("scope") and not WeaponDB.field_swappable(gun.mods.scope), "the scope is part of the gun (bench only)")
		check(not WeaponDB.accepts(gun, "scope", InvItem.create("prism_4x")), "another scope doesn't fit its place")
		var st := WeaponDB.stats(gun)
		check(absf(st.weight - 3.6) < 0.05, "3.6 kg with its scope (%.2f)" % st.weight)
		check(st.working, "works")
		var ok := true
		for id in ["aug_a1", "mag_aug", "mag_aug_42", "scope_aug"]:
			ok = ok and ResourceLoader.exists(ItemDB.get_def(id).icon_path)
		check(ok, "icons for the gun and its magazines")
		# Loot, range, pawn shop.
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		var n := 0
		for i in 600:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if g.def.id == "aug_a1":
				n += 1
				if g.wpn_mag.mag_count > 0 and g.wpn_mag.mag_ammo.caliber != "5.56 NATO":
					n = -999
		check(n > 8 and n < 50, "AUGs turn up as loot, loaded with 5.56 (%d of 600)" % n)
		var bench := false
		var crate_mags := 0
		for c in rs.get_children():
			if c.is_in_group("loot_container"):
				for e in c.grid.entries:
					var it: InvItem = e.item
					if it.def.id == "aug_a1":
						bench = true
					if it.def.id == "mag_aug" or it.def.id == "mag_aug_42":
						crate_mags += 1
		check(bench, "an AUG on the range's gun bench")
		check(crate_mags >= 4, "AUG magazines in the supply crate (%d)" % crate_mags)
		var src := FileAccess.get_file_as_string("res://scripts/levels/strip_mall.gd")
		check(src.contains("\"mag_aug\""), "the pawn shop can stock AUG magazines")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "aug_a1" and back.wpn_mag.mag_count == 30 and back.mods.has("scope"), "saves and loads")
		p = rs.player
		var eq = p.character.equipment
		eq.weapons.erase("primary")
		eq.arm(gun)
		p.switch_weapon("rifle")
	if f == 20:
		fa = p.primary_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and p.firearm == fa, "AUG in your hands")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_aug.glb"), "with its own hands (pistol grip, front grip)")
		var ok := true
		for n in ["Receiver", "Bolt", "FrontGrip", "Safety", "Scope", "Ocular", "Lens", "Trigger", "Magazine", "Muzzle"]:
			if _node(n) == null or not _node(n).is_visible_in_tree():
				ok = false
				print("  missing/hidden: " + n)
		check(ok, "all of the AUG's parts are on the model")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.3417) < 0.003 and absf(mz.y) < 0.002, "muzzle on the bore, 0.34 m ahead of the origin (%.3f)" % mz.z)
		check(fa.optic_node != null and fa.optic_node.name == "Scope", "the scope is the optic the view looks through")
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
		check(_node("SightRear") != null, "aimed: through the scope")
		var a := _aligned()
		check(a < 0.002, "eye on the scope's axis (%.4f)" % a)
		var eye_back: float = p.fp_camera.global_position.distance_to(_node("SightRear").global_position)
		check(eye_back > 0.07 and eye_back < 0.09, "70 mm of eye relief behind the eyepiece (%.3f m)" % eye_back)
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "the scope magnifies 1.5x (%.1f deg)" % p.fp_camera.fov)
		Input.action_release("aim")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
