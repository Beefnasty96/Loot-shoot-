extends SceneTree
## Ingram MAC-10 in .45 ACP: a holster gun with the 30-round magazine, SEMI / AUTO at
## ~1,090 rpm, the open bolt (rests back, runs forward to fire, stays forward when it
## runs dry, back again after the reload), the folding wire stock (pulled out: less kick,
## a square longer, shouldered aim pose, the other model node; saved), the parts (the
## can, the strap and its own hands, the rail mount with an optic), aiming through the
## real peep and post at 1.5x, and MAC-10s turning up as loot.
## Run: godot --headless --fixed-fps 60 -s tools/tests/mac10_test.gd

var f := 0
var fails := 0
var rs
var p
var fa
var gun
var shots := 0
var auto_shots := 0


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


func _bolt_back() -> float:
	var d: Dictionary = fa._parts[0]
	return (d.slide as Node3D).position.z - (d.slide_rest as Vector3).z


func _aligned() -> float:
	var eye: Vector3 = p.fp_camera.global_position
	var rear := _node("SightRear").global_position
	var front := _node("SightFront").global_position
	return (front - eye).normalized().cross((rear - eye).normalized()).length()


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		# ---------------------------------------------------------- the gun
		var w: Dictionary = WeaponDB.weapon("mac10")
		check(w.caliber == ".45 ACP" and w.kind == "pistol" and w.slot == "sidearm", "MAC-10: .45 ACP machine pistol, in the holster")
		check(w.modes == ["semi", "auto"] and w.rpm >= 1050 and w.rpm <= 1150, "SEMI / AUTO at ~1,090 rpm")
		check(WeaponDB.rig("mac10").get("open_bolt", false), "fires from an open bolt")
		var fmj: AmmoType = AmmoDB.get_ammo("45_1_fmj230")
		var v := fmj.muzzle_fps * fmj.velocity_factor(5.75)
		print("230 gr FMJ from 5.75 in: %d fps" % v)
		check(v > 840.0 and v < 940.0, "230 gr FMJ: a little faster than from the 1911, still subsonic")
		gun = InvItem.machine_pistol(fmj, 30, true)
		check(gun.wpn_mag != null and gun.wpn_mag.def.id == "mag_mac10" and gun.wpn_mag.mag_count == 30 and gun.wpn_chamber != null,
			"comes with a 30-round magazine in, cocked")
		check(not WeaponDB.accepts(gun, "magazine", InvItem.magazine(fmj, 7)), "a 1911 magazine doesn't go in")
		check(WeaponDB.accepts(gun, "magazine", InvItem.magazine(fmj, 10, "mag_mac10")), "a MAC-10 magazine does")
		check(WeaponDB.MAG_FAMILIES.get("mac10_45") == ".45 ACP", "its magazine family is .45")
		check(gun.mods.has("stock") and gun.mods.stock.def.id == "stock_mac10", "comes with the wire stock")
		var st := WeaponDB.stats(gun)
		check(absf(st.weight - 2.84) < 0.01, "2.84 kg empty with the stock (%.2f)" % st.weight)
		check(st.working, "works")
		# ---------------------------------------------------------- the stock
		var folded_size: Vector2i = gun.footprint()
		var folded_recoil: float = st.recoil
		var folded_aim: Vector3 = WeaponDB.view_pose(gun).aim
		check(WeaponDB.folding_stock(gun) == gun.mods.stock, "the stock folds")
		check(WeaponDB.toggle_fold(gun.mods.stock), "pull it out")
		var st2 := WeaponDB.stats(gun)
		check(st2.recoil < folded_recoil * 0.7, "pulled out it kicks much less (%.2f -> %.2f)" % [folded_recoil, st2.recoil])
		check(gun.footprint() == folded_size + Vector2i(1, 0), "and the gun takes a square more (%s -> %s)" % [folded_size, gun.footprint()])
		var out_aim: Vector3 = WeaponDB.view_pose(gun).aim
		check(out_aim.z > folded_aim.z + 0.15, "shouldered: the eye comes up close behind the peep (%.3f -> %.3f)" % [folded_aim.z, out_aim.z])
		check(absf(WeaponDB.sight(gun).eye.z + out_aim.z) < 0.001, "the sight follows the pose")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "mac10" and WeaponDB.is_extended(back.mods.stock) and back.wpn_mag.mag_count == 30, "saves pulled out, and loads")
		check(not WeaponDB.toggle_fold(gun.mods.stock), "fold it back")
		check(gun.footprint() == folded_size and absf(WeaponDB.stats(gun).recoil - folded_recoil) < 0.001, "folded again: as it was")
		# ---------------------------------------------------------- the model
		var model: Node3D = (load(gun.def.scene_path) as PackedScene).instantiate()
		root.add_child(model)
		WeaponDB.assemble(gun, model)
		var sf := model.find_child("StockFolded", true, false) as Node3D
		var so := model.find_child("StockOut", true, false) as Node3D
		check(sf != null and so != null and sf.visible and not so.visible, "model: the stock folded over the top")
		gun.mods.stock.set_meta("extended", true)
		WeaponDB.assemble(gun, model)
		check(not sf.visible and so.visible, "model: the stock pulled out")
		var stock: InvItem = gun.mods.stock
		gun.mods.erase("stock")
		WeaponDB.assemble(gun, model)
		check(not sf.visible and not so.visible and WeaponDB.stats(gun).working, "no stock: none shown, still fires")
		stock.set_meta("extended", false)
		gun.mods.stock = stock
		model.queue_free()
		# ---------------------------------------------------------- parts
		check(WeaponDB.accepts(gun, "muzzle", InvItem.create("supp_mac10")) and not WeaponDB.accepts(gun, "muzzle", InvItem.create("supp_45")),
			"its own can screws on (the 1911's doesn't)")
		check(WeaponDB.accepts(gun, "strap", InvItem.create("strap_mac10")), "the strap goes on")
		check(WeaponDB.accepts(gun, "mount", InvItem.create("rail_mac10")), "the rail mount goes on")
		var rail := InvItem.create("rail_mac10")
		check(WeaponDB.accepts(rail, "optic", InvItem.create("rds_micro")), "and takes an optic")
		# Loot: MAC-10s, loaded with .45.
		var rng := RandomNumberGenerator.new()
		rng.seed = 10
		var ok := true
		for i in 50:
			var g: InvItem = WeaponDB.loot_machine_pistol(rng)
			ok = ok and g.def.id == "mac10" and (g.wpn_mag.mag_count == 0 or g.wpn_mag.mag_ammo.caliber == ".45 ACP")
		check(ok, "MAC-10 loot comes loaded with .45")
		check(FileAccess.get_file_as_string("res://scripts/levels/mission_level.gd").contains("loot_machine_pistol"), "mission caches turn up MAC-10s")

		p = rs.player
		var eq = p.character.equipment
		eq.arm(gun)
		eq.equip(GearInstance.create("vest", 0))
		var placed := false
		for g in eq.grids(false):
			if g.auto_place(InvItem.magazine(AmmoDB.get_ammo("45_2_jhp230"), 30, "mag_mac10")):
				placed = true
				break
		check(placed, "a spare magazine in the rig")
		p.switch_weapon("pistol")
	if f == 20:
		fa = p.sidearm_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and p.firearm == fa, "MAC-10 in your hands")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_mac10.glb"), "with its own hands (left one round the front)")
		var ok := true
		for n in ["Receiver", "Barrel", "Bolt", "TriggerGroup", "Trigger", "Selector", "RearSight", "FrontSight", "Magazine", "StockFolded"]:
			if _node(n) == null or not _node(n).is_visible_in_tree():
				ok = false
				print("  missing/hidden: " + n)
		check(ok, "all of the MAC-10's parts are on the model")
		check(not _node("StockOut").is_visible_in_tree(), "the stock is folded")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.146) < 0.003 and absf(mz.y) < 0.002, "muzzle 5.75 in ahead of the bolt face, on the bore (%.3f)" % mz.z)
		var radius := _node("SightFront").global_position.distance_to(_node("SightRear").global_position)
		check(absf(radius - 0.193) < 0.005, "7.6 in sight radius, peep to post (%.3f m)" % radius)
		print("bolt back %.3f" % _bolt_back())
		check(absf(_bolt_back() - 0.075) < 0.002, "cocked: the bolt (and the knob on top) rests back")
		check(fa.mode == "semi", "selector starts on SEMI")
		Input.action_press("fire")
	if f == 22:
		Input.action_release("fire")
		check(shots == 1, "SEMI: one shot")
	if f == 23:
		check(_bolt_back() > 0.0, "the bolt's going home behind the shot")
	if f == 30:
		check(absf(_bolt_back() - 0.075) < 0.002, "and back, cocked again")
		check(fa.toggle_mode() == "auto", "Y: AUTO")
		shots = 0
		Input.action_press("fire")
	if f == 30 + 60:
		Input.action_release("fire")
		auto_shots = shots
		print("auto: %d in 1 s" % shots)
		check(shots >= 17 and shots <= 19, "full auto at ~1,090 rpm (%d in 1 s)" % shots)
	if f == 92:
		Input.action_press("fire")
	if f == 92 + 60:
		Input.action_release("fire")
		check(fa.mag_count == 0 and fa.chambered == null, "magazine run dry (30 + 1 = %d shots)" % (shots + 1))
	if f == 160:
		check(fa.slide_locked and absf(_bolt_back()) < 0.002, "empty: the bolt stays forward")
		Input.action_press("reload")
	if f == 162:
		Input.action_release("reload")
	if f == 162 + 260:
		check(not fa.reloading and fa.chambered != null and fa.chambered.id == "45_2_jhp230", "reload from the rig, and charge it")
		check(absf(_bolt_back() - 0.075) < 0.002, "the bolt's back, cocked")
		Input.action_press("aim")
	if f == 422 + 70:
		# No overlay: you aim through the gun's own peep and post.
		check(_node("RearSight").is_visible_in_tree(), "aimed: through the real peep (no overlay)")
		var a := _aligned()
		check(a < 0.002, "eye, peep and front post in a line (%.4f)" % a)
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "iron sights magnify 1.5x like every gun's (%.1f deg)" % p.fp_camera.fov)
		var eye: Vector3 = p.fp_camera.global_position
		print("eye %.0f mm behind the peep (stock folded)" % (eye.distance_to(_node("SightRear").global_position) * 1000.0))
		# Pull the stock out (in the gun's parts) while aiming: shouldered, eye close.
		WeaponDB.toggle_fold(gun.mods.stock)
		fa.refresh()
	if f == 422 + 140:
		check(_node("StockOut").is_visible_in_tree() and not _node("StockFolded").is_visible_in_tree(), "stock pulled out on the model")
		var eye: Vector3 = p.fp_camera.global_position
		var d := eye.distance_to(_node("SightRear").global_position)
		print("eye %.0f mm behind the peep (stock out)" % (d * 1000.0))
		check(d < 0.12, "shouldered: the eye close behind the peep")
		check(_aligned() < 0.002, "still in line through the sights")
		Input.action_release("aim")
		WeaponDB.toggle_fold(gun.mods.stock)
		# The strap: the left hand goes through it.
		gun.mods.strap = InvItem.create("strap_mac10")
		gun.mods.muzzle = InvItem.create("supp_mac10")
		var rail := InvItem.create("rail_mac10")
		rail.mods.optic = InvItem.create("rds_micro")
		gun.mods.mount = rail
		fa.refresh()
	if f == 422 + 160:
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_mac10_strap.glb"), "strap on: the other hand holds it")
		check(fa.viewmodel.weapon.find_child("Part_strap_mac10", true, false) != null, "the strap is on the model")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.395) < 0.004, "the can puts the muzzle 11.5 in further out (%.3f)" % mz.z)
		check(fa.stats.sound == "shot_45_supp" and fa.stats.loudness < 0.3 and not fa.stats.flash, "suppressed: quiet, no flash")
		check(fa.sight.kind == "optic" and fa.sight.part == "rds_micro", "aims through the red dot on the rail")
		check(absf(fa.sight.eye.y - (0.050 + float(WeaponDB.part("rds_micro").get("axis_h", 0.04)))) < 0.001, "on the dot's axis over the rail")
		var st := WeaponDB.stats(gun)
		print("size with the can: %s" % gun.footprint())
		check(gun.footprint().x == 4, "the can makes it two squares longer")
		check(st.recoil < 0.8, "can and strap hold it down (recoil %.2f)" % st.recoil)
		# The inventory: Y on the stock row of the open gun pulls it out.
		var inv = null
		for c in rs.find_children("*", "Control", true, false):
			if c.has_method("_toggle_fold"):
				inv = c
		inv.open(null)
		inv._mod_gun = gun
		inv._relayout()
		var row := -1
		for i in inv._targets.size():
			if inv._targets[i].kind == "mod" and inv._targets[i].slot == "stock":
				row = i
		check(row >= 0, "the open gun has a stock row")
		inv._cursor = row
		var ev := InputEventAction.new()
		ev.action = "switch_weapon"
		ev.pressed = true
		inv._input(ev)
		check(WeaponDB.is_extended(gun.mods.stock) and inv._mod_gun == gun, "Y on it pulls the stock out (the gun stays open)")
		check(fa.viewmodel.weapon.find_child("StockOut", true, false).is_visible_in_tree(), "and the gun in your hands shows it")
		inv._input(ev)
		check(not WeaponDB.is_extended(gun.mods.stock), "Y again folds it")
		inv.close()
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
