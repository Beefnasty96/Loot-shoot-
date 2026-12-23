extends SceneTree
## Kar98k (7.92x57 Mauser): the three Mauser loads; 5 + 1 in the internal box; the bolt
## (fire, the case stays until you let go, then the hand turns the bolt a quarter turn up,
## back, home, down); X into an empty box: five of one load go in at once off a stripper
## clip, then the bolt closes on the top one; with rounds already in, a round at a time;
## aimed through the notch to the post at 1.5x; the model's parts; saving; loot, the range,
## the pawn shop's rare list.
## Run: godot --headless --fixed-fps 60 -s tools/tests/k98_test.gd

var f := 0
var fails := 0
var rs
var p
var fa
var gun
var shots := 0
var t0 := 0
var t1 := 0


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
		# ---------------------------------------------------------- the cartridge
		var loads := AmmoDB.all_for("7.92x57 Mauser")
		check(loads.size() == 3, "three 7.92x57 Mauser loads (%d)" % loads.size())
		var ss: AmmoType = AmmoDB.get_ammo("792_1_ss")
		var smk: AmmoType = AmmoDB.get_ammo("792_2_smk")
		var sp: AmmoType = AmmoDB.get_ammo("792_3_sp196")
		check(ss != null and smk != null and sp != null and is_equal_approx(ss.reference_barrel_in, 23.6), "s.S. ball, S.m.K. steel core, 196gr soft point, quoted from the 23.6 in barrel")
		check(ss.muzzle_fps == 2480.0 and ss.mass_grains == 198.0, "s.S.: 198gr at 2,480 fps")
		check(Armor.threat(ss) == 1 and Armor.threat(smk) == 3, "a rifle round (s.S. threat %d); S.m.K. is armour piercing (threat %d)" % [Armor.threat(ss), Armor.threat(smk)])
		check(sp.expands() and not ss.expands(), "the soft point expands, ball doesn't")
		var ok := true
		for a: AmmoType in loads:
			var d := ItemDB.get_def(a.id)
			ok = ok and d != null and d.caliber == "7.92x57 Mauser" and ResourceLoader.exists(d.icon_path)
		check(ok, "loose rounds of each load as items, with icons")

		# ---------------------------------------------------------- the rifle
		var w: Dictionary = WeaponDB.weapon("k98k")
		check(w.caliber == "7.92x57 Mauser" and w.action == "bolt" and w.slot == "primary" and absf(float(w.barrel_in) - 23.6) < 0.01,
			"Kar98k: 7.92x57 bolt action, 23.6 in, primary slot")
		check(absf(float(w.weight) * 2.20462 - 8.6) < 0.1, "8.6 lb empty")
		check(ResourceLoader.exists(w.scene) and ResourceLoader.exists(ItemDB.get_def("k98k").icon_path), "its model and icon")
		gun = InvItem.k98k(ss, 5, true)
		check(gun.wpn_mag.def.id == "box_k98" and gun.wpn_mag.mag_count == 5 and gun.wpn_chamber == ss, "5 in the box + 1 chambered")
		check(not gun.wpn_mag.tube_push(ss), "and the box takes no sixth")
		check(WeaponDB.sight(gun).kind == "irons", "iron sights")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "k98k" and back.wpn_mag.mag_count == 5 and back.wpn_chamber.id == "792_1_ss", "saves and loads")

		# Loot: about one long gun in 33.
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var n := 0
		var right := true
		for i in 1200:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if g.def.id == "k98k":
				n += 1
				if g.wpn_mag.mag_count > 0 and g.wpn_mag.mag_ammo.caliber != "7.92x57 Mauser":
					right = false
		check(n > 18 and n < 60 and right, "Kar98ks turn up as loot, loaded with 7.92 Mauser (%d of 1200)" % n)
		check(FileAccess.get_file_as_string("res://scripts/shooting_range.gd").contains("InvItem.k98k("), "on the range's gun bench")
		check(FileAccess.get_file_as_string("res://scripts/levels/strip_mall.gd").contains("\"k98k\""), "now and then in the pawn shop")

		p = rs.player
		var eq = p.character.equipment
		eq.weapons.erase("primary")
		eq.arm(gun)
		eq.store(InvItem.rounds("792_2_smk", 7))
		eq.store(InvItem.rounds("792_3_sp196", 2))
		p.switch_weapon("rifle")
	if f == 20:
		fa = p.primary_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and fa.pump_gun and fa.bolt_gun, "Kar98k in your hands, worked by hand")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_k98.glb"), "with its own hands")
		var ok := true
		for nm in ["Stock", "Receiver", "Barrel", "Bolt", "Shroud", "TriggerGuard", "Trigger", "Muzzle", "EjectionPort", "SightFront", "SightRear"]:
			if _node(nm) == null:
				ok = false
				print("  missing: " + nm)
		check(ok, "stock, receiver, barrel, bolt, sleeve, bottom metal, trigger and the markers on the model")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.600) < 0.004, "muzzle 23.6 in ahead of the bolt face (%.3f m)" % -mz.z)
		check(fa.bolt_pose() == Vector2.ZERO and fa.bolt_hand_offset() == Vector3.ZERO, "bolt closed, hand on the wrist")
		shots = 0
		Input.action_press("fire")
	if f == 23:
		check(shots == 1 and fa.spent and fa.chambered == null, "bang: the fired case stays in the chamber")
	if f == 40:
		check(shots == 1 and fa._pump >= 1.0, "holding the trigger: nothing more")
		Input.action_release("fire")
		t0 = f
	if t0 > 0 and f == t0 + 22:
		var bp: Vector2 = fa.bolt_pose()
		check(bp.x > 0.5 or bp.y > 0.0, "let go: the bolt turns up (%.2f) and comes back" % bp.x)
		check(_node("Bolt").rotation.z > deg_to_rad(40.0) or bp.y > 0.0, "a quarter turn up (%.0f deg)" % rad_to_deg(_node("Bolt").rotation.z))
	if t0 > 0 and f == t0 + 80:
		check(not fa.spent and fa.chambered != null and fa.chambered.id == "792_1_ss" and fa.mag_count == 4, "case out, the next round in: 4 + 1")
		check(fa.bolt_pose() == Vector2.ZERO, "bolt down")
		# Shoot the rest out, working the bolt each time.
		t1 = f
	if t1 > 0 and f > t1 and f < t1 + 600:
		var k := (f - t1) % 85
		if k == 1:
			Input.action_press("fire")
		elif k == 4:
			Input.action_release("fire")
	if t1 > 0 and f == t1 + 600:
		Input.action_release("fire")
		check(fa.mag_count == 0 and fa.chambered == null and shots == 6, "five more shots: empty (%d shots)" % shots)
		# X into the empty box: the S.m.K. (7 loose) goes in as a whole clip.
		fa.selected = fa.ammo_types.find(AmmoDB.get_ammo("792_2_smk"))
		Input.action_press("reload")
	if t1 > 0 and f == t1 + 601:
		Input.action_release("reload")
	if t1 > 0 and f == t1 + 606:
		check(fa.reloading and fa._stripping and fa.bolt_pose().x > 0.5, "X: the bolt open, a stripper clip on the guide")
	if t1 > 0 and f == t1 + 606 + 60:
		check(fa.mag_count == 0, "a second and a half to strip it in (nothing yet at 1 s)")
	if t1 > 0 and f == t1 + 606 + 170:
		check(not fa.reloading and fa.mag_count == 4 and fa.chambered != null and fa.chambered.id == "792_2_smk",
			"five in at once, the bolt closes on the top one: 4 + 1 (%d + %s)" % [fa.mag_count, fa.chambered != null])
		# Top up the box a round at a time: two loose soft points.
		fa.selected = fa.ammo_types.find(AmmoDB.get_ammo("792_3_sp196"))
		Input.action_press("reload")
	if t1 > 0 and f == t1 + 606 + 171:
		Input.action_release("reload")
	if t1 > 0 and f == t1 + 606 + 180:
		check(fa.reloading and not fa._stripping, "into a part-full box: a round at a time")
	if t1 > 0 and f == t1 + 606 + 260:
		check(not fa.reloading and fa.mag_count == 5 and fa.mag_ammo.id == "792_3_sp196", "topped up to 5 + 1, the soft point on top (%d)" % fa.mag_count)
		Input.action_press("aim")
	if t1 > 0 and f == t1 + 606 + 330:
		var a := _aligned()
		check(a < 0.002, "eye, the notch and the post in a line (%.4f)" % a)
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 3.75))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "its iron sights magnify 3.75x (%.1f deg)" % p.fp_camera.fov)
		Input.action_release("aim")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
