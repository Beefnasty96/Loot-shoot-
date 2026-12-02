extends SceneTree
## M4 parts: handguards and muzzle devices are real, swappable parts of the model.
## The stock pieces (quad rail, six-position stock, A2 flash hider) are nodes of the
## M4's own model, hidden when they come off; the new parts are their own models.
## Run: godot --headless --fixed-fps 60 -s tools/tests/m4_parts_test.gd

var f := 0
var rs
var p
var gun
var fails := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shooting_range.tscn").instantiate()
	root.add_child(rs)


func _mount(slot: String, id: String) -> void:
	gun.mods.erase(slot)
	if id != "":
		gun.mods[slot] = InvItem.create(id)
	p.primary_fa.refresh()


func _vm() -> Node3D:
	return p.primary_fa.viewmodel.weapon


func _node(n: String) -> Node3D:
	return _vm().find_child(n, true, false) as Node3D


func _muzzle_z() -> float:
	var model := _vm().get_child(0) as Node3D
	return model.to_local((p.primary_fa._parts[0].muzzle as Node3D).global_position).z


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		p = rs.player
		gun = p.character.equipment.get_weapon("primary")
		p.switch_weapon("rifle")
	if f == 30:
		check(gun.mods.handguard.def.id == "rail_m4_quad" and gun.mods.stock.def.id == "stock_m4_6pos" and gun.mods.muzzle.def.id == "fh_a2",
			"stock M4: quad rail, six-position stock, A2 birdcage")
		check(_node("Handguard").visible and _node("buttstock").visible and _node("flash_hider").visible, "all three on the model")
		check(absf(_muzzle_z() + 0.4255) < 0.001, "muzzle at the front of the birdcage")

		# Handguards
		_mount("handguard", "handguard_m4_std")
		check(not _node("Handguard").visible and _node("Part_handguard_m4_std") != null, "ribbed handguard replaces the quad rail on the model")
		check(not WeaponDB.accepts(gun.mods.handguard, "tactical", InvItem.create("light_m3")), "ribbed handguard: nowhere to put a light")
		var st: Dictionary = WeaponDB.stats(gun)
		check(st.working and is_equal_approx(st.weight, 2.95 + 0.20 + 0.23 + 0.25 + 0.06), "ribbed handguard: gun works, %.2f kg" % st.weight)
		_mount("handguard", "handguard_m4_mlok")
		check(_node("Part_handguard_m4_mlok") != null and _node("Part_handguard_m4_std") == null, "M-LOK handguard on, ribbed one off")
		gun.mods.handguard.mods.tactical = InvItem.create("light_m3")
		p.primary_fa.refresh()
		var light := _node("Part_light_m3")
		check(light != null and p.primary_fa.has_light(), "a light fits the M-LOK rail section")
		var lp := (_vm().get_child(0) as Node3D).to_local(light.global_position)
		check(absf(lp.y + 0.0304) < 0.001 and absf(lp.z + 0.165) < 0.001, "on the rail face under the handguard")
		gun.mods.erase("handguard")
		check(not WeaponDB.stats(gun).working, "no handguard: the gun isn't usable")
		_mount("handguard", "rail_m4_quad")
		check(_node("Handguard").visible, "quad rail back")

		# Muzzle devices
		var base: Dictionary = WeaponDB.stats(gun)
		_mount("muzzle", "")
		check(WeaponDB.stats(gun).working and not _node("flash_hider").visible, "bare muzzle: works, birdcage gone")
		check(absf(_muzzle_z() + 0.386) < 0.001, "flash from the end of the barrel")
		_mount("muzzle", "fh_3prong")
		check(absf(_muzzle_z() + (0.3703 + 0.056)) < 0.001, "three-prong: muzzle at its tip")
		check(is_equal_approx(WeaponDB.stats(gun).flash_scale, 0.35), "three-prong: a third of the flash")
		_mount("muzzle", "brake_556")
		st = WeaponDB.stats(gun)
		check(is_equal_approx(st.recoil, base.recoil * 0.78) and is_equal_approx(st.loudness, 1.25) and st.flash_scale > 1.0,
			"brake: 22% less recoil, 25% louder, bigger flash")
		_mount("muzzle", "supp_556")
		st = WeaponDB.stats(gun)
		check(is_equal_approx(st.loudness, 0.4) and not st.flash and st.sound == "shot_556_supp", "suppressor: 40% as loud, no flash, suppressed sound")
		check(st.size == base.size + Vector2i(1, 0), "suppressor makes the gun a cell longer")
		check(absf(_muzzle_z() + (0.3703 + 0.160)) < 0.001, "suppressor: muzzle 6.3 in further out")
		check(ResourceLoader.exists("res://assets/audio/shot_556_supp.wav"), "suppressed 5.56 sound exists")
		_mount("muzzle", "fh_a2")
		check(_node("flash_hider").visible and absf(_muzzle_z() + 0.4255) < 0.001, "birdcage back, muzzle back")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
