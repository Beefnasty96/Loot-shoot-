extends SceneTree
## Marlin 1894 Classic: .357 Magnum lever action, 18.63 in, 9 in the tube (.38 Special
## fits), the lever cycle (lever down: bolt back, brass case out, hammer cocked; up: the
## next round), loading through the gate a round at a time, aiming through the
## semi-buckhorn and bead at 1.5x, loot, the range, the pawn shop, saves, enemies.
## Run: godot --headless --fixed-fps 60 -s tools/tests/marlin_test.gd

var f := 0
var t0 := 0
var fails := 0
var rs
var p
var fa
var gun
var shots := 0
var lever_rest := Vector3.ZERO
var hammer_rest := Vector3.ZERO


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
		var jsp: AmmoType = AmmoDB.get_ammo("357_2_jsp158")
		var w: Dictionary = WeaponDB.weapon("marlin1894")
		check(w.caliber == ".357 Magnum" and w.action == "lever" and w.slot == "primary" and w.kind == "rifle", "Marlin 1894: .357 lever action, primary")
		check(absf(float(w.barrel_in) - 18.63) < 0.01, "18.63 in barrel")
		gun = InvItem.marlin(jsp, 9, true)
		check(gun.wpn_mag.def.id == "tube_1894" and gun.wpn_mag.mag_count == 9 and gun.wpn_chamber == jsp, "9 in the tube + 1 chambered")
		check(not gun.wpn_mag.tube_push(jsp), "and the tube takes no tenth")
		check(AmmoDB.fits(".357 Magnum", ".38 Special"), ".38 Special fits")
		check(WeaponDB.sight(gun).kind == "irons", "iron sights: semi-buckhorn and bead")
		var st := WeaponDB.stats(gun)
		check(st.working and absf(st.weight - 2.81) < 0.1, "works, 6.2 lb (%.2f kg)" % st.weight)
		check(ResourceLoader.exists(ItemDB.get_def("marlin1894").icon_path), "an icon")
		check(EnemyArms.profile(InvItem.marlin(jsp, 9, true)).rest.x > 0.69, "enemies work the lever between shots")
		var rng := RandomNumberGenerator.new()
		rng.seed = 51
		var n := 0
		for i in 600:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if g.def.id == "marlin1894":
				n += 1
				if g.wpn_mag.mag_count > 0 and not AmmoDB.fits(".357 Magnum", g.wpn_mag.mag_ammo.caliber):
					n = -999
		check(n > 8 and n < 50, "Marlins in loot, with .357 or .38 (%d of 600)" % n)
		var bench := false
		for c in rs.get_children():
			if c.is_in_group("loot_container"):
				for e in c.grid.entries:
					if (e.item as InvItem).def.id == "marlin1894":
						bench = true
		check(bench, "a Marlin on the range's gun bench")
		check(FileAccess.get_file_as_string("res://scripts/levels/strip_mall.gd").contains("\"marlin1894\""), "one on the pawn shop's rack")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "marlin1894" and back.wpn_mag.mag_count == 9 and back.wpn_chamber.id == "357_2_jsp158", "saves and loads")
		gun = InvItem.marlin(jsp, 8, true)
		p = rs.player
		var eq = p.character.equipment
		eq.weapons.erase("primary")
		eq.arm(gun)
		eq.store(InvItem.rounds("357_2_jsp158", 4))
		eq.store(InvItem.rounds("38_3_wc148", 2))
		p.switch_weapon("rifle")
	if f == 20:
		fa = p.primary_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and fa.pump_gun and fa.lever_gun and not fa.bolt_gun, "Marlin in your hands, a lever action")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_marlin.glb"), "with its own hands (wrist, forend)")
		var ok := true
		for nm in ["Receiver", "Barrel", "Bolt", "Lever", "Hammer", "Trigger", "Forend", "Stock", "SightFront", "SightRear", "Muzzle", "EjectionPort"]:
			if _node(nm) == null:
				ok = false
				print("  missing: " + nm)
		check(ok, "all of the Marlin's parts on the model")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.4732) < 0.003 and absf(mz.y) < 0.002, "muzzle on the bore, 18.63 in out (%.3f)" % -mz.z)
		lever_rest = _node("Lever").rotation
		hammer_rest = _node("Hammer").rotation
		shots = 0
		Input.action_press("fire")
	if f == 23:
		check(shots == 1 and fa.spent and fa.chambered == null, "bang: the case stays in the chamber")
		check(_node("Hammer").rotation.x < hammer_rest.x - 0.4, "the hammer has fallen")
	if f == 45:
		check(shots == 1 and fa._pump >= 1.0, "holding the trigger: nothing more")
		Input.action_release("fire")
		t0 = f
	if t0 > 0 and f == t0 + 12:
		check(_node("Lever").rotation.x > lever_rest.x + deg_to_rad(25.0), "let go: the lever swings down (%.0f deg)" % rad_to_deg(_node("Lever").rotation.x - lever_rest.x))
		check(fa._parts[0].slide.position.z > fa._parts[0].slide_rest.z + 0.03, "the bolt runs back")
		check(absf(_node("Hammer").rotation.x - hammer_rest.x) < 0.01, "and cocks the hammer")
		check(fa.bolt_hand_offset().length() > 0.02, "your hand rides the lever (%.0f mm)" % (fa.bolt_hand_offset().length() * 1000.0))
		check(not fa._hulls(), "out flies a brass case, not a hull")
		check(fa.forend_offset() == 0.0, "the forend stays put")
	if t0 > 0 and f == t0 + 45:
		check(not fa.spent and fa.chambered != null and fa.chambered.id == "357_2_jsp158" and fa.mag_count == 7, "lever up: the next round in, 7 + 1")
		check(fa.bolt_hand_offset() == Vector3.ZERO and (_node("Lever").rotation - lever_rest).length() < 0.01, "lever home, hand back on the wrist")
		fa.selected = fa.ammo_types.find(AmmoDB.get_ammo("38_3_wc148"))
		Input.action_press("reload")
	if t0 > 0 and f == t0 + 46:
		Input.action_release("reload")
	if t0 > 0 and f == t0 + 50:
		check(fa.reloading, "X: loading through the gate")
	if t0 > 0 and f == t0 + 140:
		check(not fa.reloading and fa.mag_count == 9 and fa.mag_ammo.id == "38_3_wc148",
			"two .38 wadcutters in: the tube's full again (9), a .38 next up (%d, %s)" % [fa.mag_count, fa.mag_ammo.id if fa.mag_ammo else "-"])
		Input.action_press("aim")
	if t0 > 0 and f == t0 + 220:
		var a := _aligned()
		check(a < 0.002, "eye, buckhorn notch and bead in a line (%.4f)" % a)
		var eye_back: float = p.fp_camera.global_position.distance_to(_node("SightRear").global_position)
		check(eye_back > 0.3 and eye_back < 0.38, "eye on the comb, %.0f mm behind the rear sight" % (eye_back * 1000.0))
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "iron sights magnify 1.5x (%.1f deg)" % p.fp_camera.fov)
		Input.action_release("aim")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
