extends SceneTree
## Colt Python (.357 Magnum revolver): six chambers, double action (every pull turns the
## cylinder and drops the hammer), fired cases stay in until you swing it out; .38 Special
## fits; reload with a speedloader (everything out, live rounds back in your pockets, six
## in at once) or loose rounds one at a time (just the empties out); sights and saving.
## Run: godot --headless --fixed-fps 60 -s tools/tests/python_test.gd

var f := 0
var fails := 0
var rs
var p
var fa
var gun
var shots := 0
var step := 0
var wait := 0
var sl
var eq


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


func _pull(n: int) -> void:
	# n trigger pulls, 24 frames apart (the double-action pull takes 0.3 s).
	for i in n:
		pending.append(f + 2 + i * 24)


var pending: Array = []


func _loose(id: String) -> int:
	var n := 0
	for g in eq.grids(false):
		for e in g.entries:
			if e.item.def.id == id:
				n += e.item.count
	return n


func _process(_d: float) -> bool:
	f += 1
	for t in pending:
		if f == t:
			Input.action_press("fire")
		elif f == t + 2:
			Input.action_release("fire")
	if f == 3:
		var w: Dictionary = WeaponDB.weapon("python")
		check(w.caliber == ".357 Magnum" and w.slot == "sidearm" and w.rig.anim == "revolver", "Python: .357 Magnum revolver, in the holster")
		check(AmmoDB.fits(".357 Magnum", ".38 Special") and not AmmoDB.fits(".38 Special", ".357 Magnum"), ".38 Special goes in a .357, not the other way round")
		var jhp: AmmoType = AmmoDB.get_ammo("357_1_jhp125")
		var v := jhp.muzzle_fps * jhp.velocity_factor(6.0)
		print(".357 125gr JHP from the Python's 6 in: %d fps" % v)
		check(v > 1500.0 and v < 1600.0, "~1,550 fps from the 6 in barrel")
		gun = InvItem.python(jhp, 6)
		check(gun.wpn_mag.def.id == "cyl_python" and gun.wpn_mag.shells.size() == 6 and gun.wpn_mag.tube_full(), "six in the cylinder")
		check(ResourceLoader.exists("res://assets/icons/python.png") and ResourceLoader.exists("res://assets/icons/speedloader_357.png")
			and ResourceLoader.exists("res://assets/icons/ammo_38_wc.png"), "icons for the gun, the speedloader and the rounds")
		p = rs.player
		eq = p.character.equipment
		eq.arm(gun)
		eq.equip(GearInstance.create("vest", 0))
		sl = InvItem.speedloader(AmmoDB.get_ammo("357_2_jsp158"))
		for g in eq.grids(false):
			if g.auto_place(sl):
				break
		for g in eq.grids(false):
			if g.auto_place(InvItem.rounds("38_1_lrn158", 20)):
				break
		p.switch_weapon("pistol")
	if f == 20:
		fa = p.sidearm_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and fa.revolver, "Python in your hands, run as a revolver")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_python.glb"), "with hands laid on its grip")
		var ok := true
		for n in ["Frame", "Barrel", "Crane", "Cylinder", "Hammer", "Trigger", "Case0", "Case5"]:
			if _node(n) == null or not _node(n).is_visible_in_tree():
				ok = false
				print("  missing/hidden: " + n)
		check(ok, "frame, barrel, crane, cylinder, hammer, trigger and the six rounds on the model")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.194) < 0.003, "muzzle 7.6 in ahead of the cylinder's back face (%.4f)" % mz.z)
		var radius := _node("SightFront").global_position.distance_to(_node("SightRear").global_position)
		check(absf(radius - 0.19) < 0.004, "7.5 in sight radius (%.3f)" % radius)
		_pull(1)
		wait = f + 20
		step = 1
	elif step == 1 and f >= wait:
		check(shots == 1 and gun.wpn_mag.shells.size() == 5 and gun.wpn_mag.fired == 1, "one shot: five live, one fired case in its chamber")
		check(absf(fa._cyl_target + 60.0) < 0.1, "the cylinder turned a chamber")
		check(_node("Case5").is_visible_in_tree(), "the fired case is still in the cylinder")
		_pull(6)
		wait = f + 6 * 24 + 10
		step = 2
	elif step == 2 and f >= wait:
		check(shots == 6 and gun.wpn_mag.shells.is_empty() and gun.wpn_mag.fired == 6, "five more, then a click: six fired cases in it")
		Input.action_press("reload")
		wait = f + 2
		step = 20
	elif step == 20 and f >= wait:
		Input.action_release("reload")
		wait = f + 3
		step = 21
	elif step == 21 and f >= wait:
		check(fa.reloading and not fa._rv_speed.is_empty(), "X: swings out, going for the speedloader")
		wait = f + 120
		step = 3
	elif step == 3 and f >= wait:
		check(not fa.reloading and gun.wpn_mag.fired == 0, "the empties are out")
		check(gun.wpn_mag.shells.size() == 6 and gun.wpn_mag.shells[0].id == "357_2_jsp158", "six JSP in at once from the speedloader")
		check(sl.shells.is_empty(), "the speedloader is empty (still in your rig)")
		check(fa._crane < 0.01, "and the cylinder's swung shut")
		_pull(2)
		wait = f + 2 * 24 + 10
		step = 4
	elif step == 4 and f >= wait:
		check(gun.wpn_mag.shells.size() == 4 and gun.wpn_mag.fired == 2, "two more fired")
		Input.action_press("reload")
		wait = f + 2
		step = 40
	elif step == 40 and f >= wait:
		Input.action_release("reload")
		wait = f + 3
		step = 41
	elif step == 41 and f >= wait:
		check(fa.reloading and fa._rv_speed.is_empty(), "no loaded speedloader: loose rounds")
		wait = f + 200
		step = 5
	elif step == 5 and f >= wait:
		check(not fa.reloading, "done")
		var c = gun.wpn_mag
		var thirty_eights := 0
		for a in c.shells:
			if a.caliber == ".38 Special":
				thirty_eights += 1
		check(c.fired == 0 and c.shells.size() == 6 and thirty_eights == 2, "the two empties out, two .38 Special thumbed in (the JSPs stayed)")
		check(_loose("38_1_lrn158") == 18, "two .38 out of your pockets (18 left)")
		# Fire two, put in a full speedloader: everything comes out, the live ones go back in your pockets.
		for a in 6:
			sl.tube_push(AmmoDB.get_ammo("357_1_jhp125"))
		_pull(2)
		wait = f + 2 * 24 + 10
		step = 6
	elif step == 6 and f >= wait:
		var live: int = gun.wpn_mag.shells.size()
		var before := _loose("357_2_jsp158") + _loose("38_1_lrn158")
		set_meta("before", before)
		set_meta("live", live)
		Input.action_press("reload")
		wait = f + 2
		step = 60
	elif step == 60 and f >= wait:
		Input.action_release("reload")
		wait = f + 120
		step = 7
	elif step == 7 and f >= wait:
		var after := _loose("357_2_jsp158") + _loose("38_1_lrn158")
		check(after - int(get_meta("before")) == int(get_meta("live")), "the %d live rounds went back into your pockets" % int(get_meta("live")))
		check(gun.wpn_mag.shells.size() == 6 and gun.wpn_mag.shells[0].id == "357_1_jhp125", "and the speedloader's six are in")
		Input.action_press("aim")
		wait = f + 70
		step = 8
	elif step == 8 and f >= wait:
		var a := _aligned()
		check(a < 0.002, "aimed: eye, rear notch and front ramp in a line (%.4f)" % a)
		Input.action_release("aim")
		gun.wpn_mag.fired = 2
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "python" and back.wpn_mag.shells.size() == 6 and back.wpn_mag.fired == 2, "saves and loads (rounds and fired cases)")
		var s2 := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(sl))))
		check(s2.def.id == "speedloader_357" and s2.shells.is_empty(), "the speedloader saves too")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
