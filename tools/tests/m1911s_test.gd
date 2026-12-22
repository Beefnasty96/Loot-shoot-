extends SceneTree
## The 1911s, rebuilt from one shape: the stainless Colt Government Model (m1911), the WWI
## M1911 and the railed 1911 Tactical. Their figures, one magazine family, each with its own
## grips and sights (model nodes) that swap for any other 1911's (their own models then),
## the Tactical's rail takes a light straight on, the rail adapter fits the other two; icons,
## the range, the pawn shop, saves; in your hand: the 1911 hands, every part on the model, the
## muzzle on the bore, eye / notch / post in a line, and it fires.
## Run: godot --headless --fixed-fps 60 -s tools/tests/m1911s_test.gd

const IDS := ["m1911", "m1911_ww1", "m1911_tac"]
const OWN := {m1911 = ["GripsRosewood", "SightsGI"], m1911_ww1 = ["GripsWalnut", "SightsGI"], m1911_tac = ["GripsG10", "SightsNovak"]}

var f := 0
var fails := 0
var rs
var p
var fa
var guns := {}
var shots := 0
var cur := 0
var start := 0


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


func _hold(id: String) -> void:
	var eq = p.character.equipment
	eq.weapons.erase("sidearm")
	eq.arm(guns[id])
	p.switch_weapon("pistol")


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		var ball: AmmoType = AmmoDB.get_ammo("45_1_fmj230")
		for id in IDS:
			var w: Dictionary = WeaponDB.weapon(id)
			check(w.caliber == ".45 ACP" and w.slot == "sidearm" and w.kind == "pistol" and absf(float(w.barrel_in) - 5.0) < 0.01,
				"%s: a .45 sidearm with a 5 in barrel" % w.name)
		check(WeaponDB.weapon("m1911").name == "Colt Government Model" and ItemDB.get_def("m1911").short_name == "Government"
			and ItemDB.get_def("m1911_tac").short_name == "1911 Tac", "names: Colt Government Model, M1911 (WWI), 1911 Tactical")
		guns.m1911 = InvItem.pistol(ball, 7, true)
		guns.m1911_ww1 = InvItem.pistol(ball, 7, true, "m1911_ww1")
		guns.m1911_tac = InvItem.pistol(ball, 8, true, "m1911_tac", "mag_1911_8")
		var ok := true
		for id in IDS:
			for m in ["mag_1911", "mag_1911_8"]:
				ok = ok and WeaponDB.accepts(guns[id], "magazine", InvItem.magazine(ball, 1, m))
			ok = ok and not WeaponDB.accepts(guns[id], "magazine", InvItem.magazine(ball, 1, "mag_g30"))
		check(ok, "every 1911 magazine fits all three (and a Glock's doesn't)")
		check(guns.m1911.mods.grips.def.id == "grips_1911_walnut" and guns.m1911_ww1.mods.grips.def.id == "grips_1911_ww1"
			and guns.m1911_tac.mods.grips.def.id == "grips_1911_g10", "each comes with its own grips")
		check(guns.m1911.mods.sights.def.id == "sights_1911_gi" and guns.m1911_ww1.mods.sights.def.id == "sights_1911_gi"
			and guns.m1911_tac.mods.sights.def.id == "sights_1911_novak", "GI sights on the Colt and the WWI gun, Novak-style on the Tactical")
		var light := InvItem.create("light_m3")
		check(WeaponDB.accepts(guns.m1911_tac, "tactical", light) and not WeaponDB.slots_of(guns.m1911_tac).has("mount"),
			"the Tactical's own rail takes a light, no adapter")
		var rail := InvItem.create("rail_1911")
		check(WeaponDB.accepts(guns.m1911, "mount", rail) and WeaponDB.accepts(guns.m1911_ww1, "mount", rail), "the rail adapter fits the Colt and the WWI gun")
		for id in IDS:
			for g in ["grips_1911_walnut", "grips_1911_ww1", "grips_1911_g10", "grips_1911_rubber"]:
				ok = ok and WeaponDB.accepts(guns[id], "grips", InvItem.create(g))
			for s in ["sights_1911_gi", "sights_1911_novak", "sights_1911_night"]:
				ok = ok and WeaponDB.accepts(guns[id], "sights", InvItem.create(s))
		check(ok, "all four grips and all three sights fit any of them")
		var st: Dictionary = WeaponDB.stats(guns.m1911)
		check(st.working and absf(st.weight - 1.06) < 0.03, "the Colt: 1.06 kg with its barrel, grips and sights (%.3f), works" % st.weight)
		ok = true
		for id in IDS + ["grips_1911_ww1", "grips_1911_g10", "sights_1911_novak", "grips_1911_walnut", "sights_1911_gi"]:
			ok = ok and ResourceLoader.exists(ItemDB.get_def(id).icon_path)
			if not ResourceLoader.exists(ItemDB.get_def(id).icon_path):
				print("  no icon: " + id)
		check(ok, "icons for the three guns and the new grips and sights")
		ok = true
		for id in ["grips_1911_walnut", "grips_1911_ww1", "grips_1911_g10", "sights_1911_gi", "sights_1911_novak"]:
			ok = ok and ResourceLoader.exists(WeaponDB.part(id).scene)
		check(ok, "the grips and sights have their own models too")
		var found := {}
		for c in rs.get_children():
			if c.is_in_group("loot_container"):
				for e in c.grid.entries:
					found[(e.item as InvItem).def.id] = true
		check(found.has("m1911") and found.has("m1911_ww1") and found.has("m1911_tac") and found.has("grips_1911_g10"),
			"all three on the range's bench, with the new grips and sights")
		var src := FileAccess.get_file_as_string("res://scripts/levels/strip_mall.gd")
		check(src.contains("\"m1911_ww1\"") and src.contains("\"m1911_tac\""), "the pawn shop has them")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(guns.m1911_tac))))
		check(back.def.id == "m1911_tac" and back.wpn_mag.mag_count == 8 and back.mods.sights.def.id == "sights_1911_novak", "saves and loads")
		var eye := 0.0
		for id in IDS:
			eye += absf(float((WeaponDB.rig(id).view as Dictionary).aim.y) + 0.0204)
		check(eye < 0.0001, "one eye height for all three (every sight set is 20.4 mm tall)")
		p = rs.player
		_hold(IDS[0])
		start = f
	# Each gun in turn: 40 frames to come up, then look, swap, aim and fire.
	var k := f - start
	if cur < IDS.size() and k == 25:
		var id: String = IDS[cur]
		fa = p.sidearm_fa if p.get("sidearm_fa") != null else p.firearm
		if not fa.shot_fired.is_connected(_on_shot):
			fa.shot_fired.connect(_on_shot)
		check(fa.gun == guns[id] and fa.viewmodel.arms_scene.resource_path.ends_with("arms_m1911.glb"), "%s in your hand, the 1911 hands" % id)
		var ok := true
		for n in ["Frame", "Slide", "Barrel", "Hammer", "Trigger", "Magazine", "Muzzle"] + OWN[id]:
			if not _shown(n):
				ok = false
				print("  missing/hidden: " + n)
		check(ok, "%s: its parts are on the model, its own grips and sights showing" % id)
		check(fa.viewmodel.weapon.find_children("Part_grips*", "", true, false).is_empty()
			and fa.viewmodel.weapon.find_children("Part_sights*", "", true, false).is_empty(), "%s: not doubled up by the parts' own models" % id)
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.1315) < 0.003 and absf(mz.y) < 0.002, "%s: muzzle on the bore, 5 in from the breech (%.4f)" % [id, mz.z])
		Input.action_press("aim")
	if cur < IDS.size() and k == 95:
		var id: String = IDS[cur]
		var eye: Vector3 = p.fp_camera.global_position
		var rear := _node("SightRear").global_position
		var front := _node("SightFront").global_position
		var a := (front - eye).normalized().cross((rear - eye).normalized()).length()
		check(a < 0.002, "%s: eye, notch and front sight in a line (%.4f)" % [id, a])
		var before := shots
		Input.action_press("fire")
		set_meta("before", before)
	if cur < IDS.size() and k == 100:
		Input.action_release("fire")
	if cur < IDS.size() and k == 110:
		Input.action_release("aim")
		var id: String = IDS[cur]
		check(shots > int(get_meta("before")), "%s fires" % id)
		# Someone else's grips and sights: the parts' own models, the gun's own nodes hidden.
		var g: InvItem = guns[id]
		g.mods.grips = InvItem.create("grips_1911_ww1" if id != "m1911_ww1" else "grips_1911_g10")
		g.mods.sights = InvItem.create("sights_1911_night")
		fa.refresh()
	if cur < IDS.size() and k == 115:
		var id: String = IDS[cur]
		var other := "grips_1911_ww1" if id != "m1911_ww1" else "grips_1911_g10"
		check(not _shown(OWN[id][0]) and not _shown(OWN[id][1]) and _shown("Part_" + other) and _shown("Part_sights_1911_night"),
			"%s: another 1911's grips and night sights go on, its own come off" % id)
		cur += 1
		if cur < IDS.size():
			_hold(IDS[cur])
			start = f
		else:
			print("FAILS: %d" % fails)
			quit(1 if fails > 0 else 0)
	return false

