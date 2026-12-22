extends SceneTree
## M1 Garand: its figures (.30-06, 24 in, 9.5 lb, semi only), the 8-round en-bloc clip
## (no other magazine fits); eight shots and the clip pings out, the bolt stays open; a full
## clip goes in from the top and the bolt closes on its own (no charging); with a part-used
## clip in, X pops it out and you catch the chambered round; the model's parts, aiming
## through the aperture and the post at 1.5x, loot, the range, the pawn shop, saves.
## Run: godot --headless --fixed-fps 60 -s tools/tests/garand_test.gd

var f := 0
var fails := 0
var rs
var p
var fa
var gun
var shots := 0
var t0 := 0
var step := 0
var wait := 0
var loose_before := 0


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


func _loose(id: String) -> int:
	var n := 0
	for g: InvGrid in p.character.equipment.grids():
		for e in g.entries:
			if (e.item as InvItem).def.id == id:
				n += (e.item as InvItem).count
	return n


func _clips() -> Array:
	var out := []
	for g: InvGrid in p.character.equipment.grids(false):
		for e in g.entries:
			if (e.item as InvItem).def.id == "clip_garand":
				out.append(e.item)
	return out


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		var ball: AmmoType = AmmoDB.get_ammo("3006_1_m2ball")
		var w: Dictionary = WeaponDB.weapon("garand")
		check(w.caliber == ".30-06" and w.slot == "primary" and w.kind == "rifle" and w.modes == ["semi"], "M1 Garand: .30-06, primary, semi only")
		check(absf(float(w.barrel_in) - 24.0) < 0.01, "24 in barrel")
		check(AmmoDB.all_for(".30-06").size() == 5 and ball.muzzle_fps == 2805.0, ".30-06: five loads, M2 ball at 2,805 fps")
		check(ball.caliber in Armor.RIFLE_CALIBERS, ".30-06 counts as a rifle round for armour")
		gun = InvItem.garand(ball, 7, true)
		check(gun.wpn_mag.def.id == "clip_garand" and gun.wpn_mag.mag_count == 7 and gun.wpn_mag.def.mag_capacity == 8 and gun.wpn_chamber != null,
			"comes with a clip in (seven left) and one chambered")
		check(not WeaponDB.accepts(gun, "magazine", InvItem.magazine(AmmoDB.get_ammo("308_1_m80"), 20, "mag_m14")), "an M14 magazine doesn't fit")
		var dry := InvItem.garand(ball, 0, false)
		check(dry.wpn_mag == null and dry.wpn_chamber == null, "shot dry: no clip in, nothing chambered")
		var st: Dictionary = WeaponDB.stats(gun)
		check(absf(st.weight - 4.31) < 0.03 and st.working, "9.5 lb without a clip (%.2f kg), works" % st.weight)
		var ok := true
		for id in ["garand", "clip_garand", "3006_1_m2ball", "3006_2_m2ap", "3006_3_m72", "3006_4_sp150", "3006_5_sp180"]:
			ok = ok and ResourceLoader.exists(ItemDB.get_def(id).icon_path)
		check(ok, "icons for the gun, the clip and every .30-06 load")
		var rng := RandomNumberGenerator.new()
		rng.seed = 41
		var n := 0
		for i in 600:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if g.def.id == "garand":
				n += 1
				if g.wpn_mag != null and g.wpn_mag.mag_ammo.caliber != ".30-06":
					n = -999
		check(n > 10 and n < 50, "Garands turn up as loot, loaded with .30-06 (%d of 600)" % n)
		var bench := false
		var clips := 0
		var rounds := 0
		for c in rs.get_children():
			if c.is_in_group("loot_container"):
				for e in c.grid.entries:
					var it: InvItem = e.item
					if it.def.id == "garand":
						bench = true
					if it.def.id == "clip_garand":
						clips += 1
					if it.def.caliber == ".30-06" and it.def.category == ItemDef.Category.AMMO:
						rounds += 1
		check(bench, "a Garand on the range's gun bench")
		check(clips >= 8 and rounds >= 5, "clips (%d) and loose .30-06 (%d loads) in the supply crate" % [clips, rounds])
		var src := FileAccess.get_file_as_string("res://scripts/levels/strip_mall.gd")
		check(src.contains("\"clip_garand\"") and src.contains("\".30-06\""), "the pawn shop can stock clips and .30-06")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "garand" and back.wpn_mag.mag_count == 7 and back.wpn_chamber != null, "saves and loads")
		p = rs.player
		var eq = p.character.equipment
		eq.weapons.erase("primary")
		eq.arm(gun)
		# Two full clips in the pockets for the reloads.
		for i in 2:
			var c := InvItem.magazine(ball, 8, "clip_garand")
			var placed := false
			for g: InvGrid in eq.grids(false):
				if g.auto_place(c):
					placed = true
					break
			check(placed, "a spare clip in a pocket")
		p.switch_weapon("rifle")
	if f == 20:
		fa = p.primary_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and p.firearm == fa, "Garand in your hands")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_garand.glb"), "with its own hands")
		var ok := true
		for n in ["Receiver", "Barrel", "Bolt", "Forend", "Stock", "TriggerGuard", "Trigger", "Magazine", "Muzzle"]:
			if _node(n) == null or not _node(n).is_visible_in_tree():
				ok = false
				print("  missing/hidden: " + n)
		check(ok, "all of the Garand's parts are on the model, the clip showing")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.6087) < 0.004 and absf(mz.y) < 0.002, "muzzle on the bore, 24 in out (%.3f)" % mz.z)
		Input.action_press("aim")
	if f == 20 + 70:
		var a := _aligned()
		check(a < 0.002, "eye, aperture and post in a line (%.4f)" % a)
		var eye: float = p.fp_camera.global_position.distance_to(_node("SightRear").global_position)
		check(eye > 0.07 and eye < 0.12, "the eye 3.5 in behind the aperture (%.3f m)" % eye)
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "iron sights magnify 1.5x (%.1f deg)" % p.fp_camera.fov)
		Input.action_release("aim")
		step = 1
		t0 = f
	# Eight shots, one every 12 frames (semi: a press each).
	if step == 1:
		var k := f - t0
		if k % 12 == 0 and k / 12 < 8:
			Input.action_press("fire")
		if k % 12 == 4:
			Input.action_release("fire")
		if k == 8 * 12 + 20:
			check(shots == 8, "eight shots (%d)" % shots)
			check(fa.mag_item == null and fa.chambered == null, "the clip's gone, the chamber's empty")
			check(fa.clips_ejected == 1, "the empty clip pinged out after the 8th")
			check(fa.slide_locked, "the bolt stays open")
			var flying := false
			for b in rs.get_tree().current_scene.get_children() if rs.get_tree().current_scene else root.get_children():
				if b is RigidBody3D and b.find_child("ClipEmpty", true, false) != null:
					flying = true
			for b in root.get_children():
				if b is RigidBody3D and b.find_child("ClipEmpty", true, false) != null:
					flying = true
			check(flying, "and you see it fly")
			Input.action_press("fire")
			step = 2
			wait = f + 4
	if step == 2 and f == wait:
		Input.action_release("fire")
		check(shots == 8, "nothing more to fire")
		Input.action_press("reload")
		step = 3
		wait = f + 4
	if step == 3 and f == wait:
		Input.action_release("reload")     # (X loads on release: held, it checks the magazine)
		step = 31
		wait = f + 5
	if step == 31 and f == wait:
		check(fa.reloading, "X: a clip goes in")
		step = 4
	if step == 4 and not fa.reloading:
		check(fa.mag_item != null and fa.mag_count == 7 and fa.chambered != null and not fa.slide_locked,
			"in, and the bolt slammed home on its first round: 7 + 1, no charging")
		check(_clips().size() == 1, "one spare clip left")
		# Fire three, then swap: the part-used clip pops out with 4, the chambered round is caught.
		step = 5
		t0 = f
		shots = 0
	if step == 5:
		var k := f - t0
		if k % 12 == 0 and k / 12 < 3:
			Input.action_press("fire")
		if k % 12 == 4:
			Input.action_release("fire")
		if k == 3 * 12 + 10:
			check(shots == 3 and fa.mag_count == 4, "three more: 4 + 1 left")
			loose_before = _loose("3006_1_m2ball")
			Input.action_press("reload")
			step = 6
			wait = f + 4
	if step == 6 and f == wait:
		Input.action_release("reload")
		step = 61
		wait = f + 5
	if step == 61 and f == wait:
		check(fa.reloading and fa.chambered == null, "X: the op rod comes back, the chambered round flies out")
		step = 7
	if step == 7 and not fa.reloading:
		check(_loose("3006_1_m2ball") == loose_before + 1, "you caught it: one loose round in a pocket")
		var cl := _clips()
		check(cl.size() == 1 and (cl[0] as InvItem).mag_count == 4, "the part-used clip (4) went back in your pocket")
		check(fa.mag_count == 7 and fa.chambered != null, "the fresh clip: 7 + 1")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	if f > 3000:
		check(false, "timed out at step %d" % step)
		quit(1)
	return false
