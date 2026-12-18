extends SceneTree
## Benelli M4 Super 90: its published figures (18.5 in barrel, 3.82 kg, 40 in with the
## stock out, 7 + 1), the self-cycling action (every pull of the trigger is a shot, the
## bolt runs back and forward by itself, the forend and the left hand stay put), tube
## loading from the rig, aiming through the real ghost ring and post at 1.5x, an optic on
## the rail, saves, and Benelli M4s on the range, in the pawn shop's rack list and as loot.
## Run: godot --headless --fixed-fps 60 -s tools/tests/benelli_test.gd

var f := 0
var fails := 0
var rs
var p
var fa
var gun
var shots := 0
var rest_z := 0.0
var max_back := 0.0
var forend_rest := Vector3.ZERO
var forend_moved := 0.0
var left_moved := 0.0
var t0 := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shooting_range.tscn").instantiate()
	root.add_child(rs)


func _node(n: String) -> Node3D:
	return fa.viewmodel.weapon.find_child(n, true, false) as Node3D


func _aligned() -> float:
	var eye: Vector3 = p.fp_camera.global_position
	var rear := _node("SightRear").global_position
	var front := _node("SightFront").global_position
	return (front - eye).normalized().cross((rear - eye).normalized()).length()


## Watch the bolt and the forend while a shot cycles.
func _watch() -> void:
	var bolt := _node("Bolt")
	max_back = maxf(max_back, bolt.position.z - rest_z)
	forend_moved = maxf(forend_moved, _node("Forend").position.distance_to(forend_rest))
	var vm = p.viewmodel
	var sk: Skeleton3D = vm._skel
	left_moved = maxf(left_moved, (sk.get_bone_pose_position(vm._left_bone) - sk.get_bone_rest(vm._left_bone).origin).length())


func _process(_d: float) -> bool:
	f += 1
	if fa != null and f >= 21 and f < 55:
		_watch()
	if f == 3:
		var w: Dictionary = WeaponDB.weapon("benelli_m4")
		check(w.caliber == "12 gauge" and w.slot == "primary" and w.kind == "shotgun", "Benelli M4: 12 gauge shotgun in the primary slot")
		check(w.modes == ["semi"] and w.rig.anim == "pump" and w.rig.autocycle, "semi-auto only, self-cycling")
		check(w.barrel_in == 18.5, "18.5 in barrel")
		var empty_w := InvItem.create("benelli_m4").weight()
		check(absf(empty_w - 3.82) < 0.01, "3.82 kg (8.4 lb) empty (%.2f)" % empty_w)
		gun = InvItem.benelli(AmmoDB.get_ammo("12_1_00buck"), 7, true)
		check(gun.label() == "7+1" and gun.wpn_mag.def.mag_capacity == 7 and gun.wpn_mag.def.mag_tube, "a 7-shell tube and one in the chamber (%s)" % gun.label())
		check(WeaponDB.accepts(gun, "optic", InvItem.create("holo")) and WeaponDB.accepts(gun, "optic", InvItem.create("prism_4x")), "takes the red dot, holo and 4x on the rail")
		check(ResourceLoader.exists(ItemDB.get_def("benelli_m4").icon_path), "has its icon")
		# Loot, the range and the pawn shop.
		var rng := RandomNumberGenerator.new()
		rng.seed = 91
		var n := 0
		var m5 := 0
		for i in 600:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if g.def.id == "benelli_m4":
				n += 1
				if g.wpn_mag.mag_count > 0 and g.wpn_mag.mag_ammo.caliber != "12 gauge":
					n = -999
			elif g.def.id == "m500":
				m5 += 1
		check(n > 20 and n < m5 + 20, "Benelli M4s turn up as loot, loaded with 12 gauge, a bit less often than Mossbergs (%d vs %d of 600)" % [n, m5])
		var bench := false
		for c in rs.get_tree().get_nodes_in_group("loot_container"):
			for e in c.grid.entries:
				var it: InvItem = e.item
				if it.def.id == "benelli_m4" and it.wpn_mag.mag_count == 7 and it.wpn_chamber == null:
					bench = true
		check(bench, "a Benelli M4 on the range's gun bench, tube full, chamber empty")
		check(FileAccess.get_file_as_string("res://scripts/levels/strip_mall.gd").contains("\"benelli_m4\""), "one in the pawn shop's rack")

		p = rs.player
		var eq = p.character.equipment
		eq.weapons.erase("primary")
		eq.arm(gun)
		eq.equip(GearInstance.create("vest", 0))
		for g in eq.grids(false):
			if g.auto_place(InvItem.rounds("12_1_00buck", 20)):
				break
		p.switch_weapon("rifle")
	if f == 20:
		fa = p.primary_fa
		fa.shot_fired.connect(func(_a): shots += 1)
		check(fa.gun == gun and p.firearm == fa and fa.pump_gun and fa.autocycle, "Benelli M4 in your hands: a pump-gun rig that cycles itself")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_benelli.glb"), "with its own hands (right hand on the pistol grip)")
		var ok := true
		for nm in ["SightRear", "SightFront", "Receiver", "Barrel", "MagTube", "Forend", "Bolt", "Trigger", "Grip", "Stock", "Muzzle"]:
			if _node(nm) == null or not _node(nm).is_visible_in_tree():
				ok = false
				print("  missing/hidden: " + nm)
		check(ok, "all of the Benelli's parts are on the model")
		var model := fa.viewmodel.weapon as Node3D
		var lo := INF
		var hi := -INF
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			if String(mi.name).begins_with("@"):
				continue
			var ab: AABB = (mi as MeshInstance3D).get_aabb()
			for k in 8:
				var z := model.to_local((mi as MeshInstance3D).global_transform * ab.get_endpoint(k)).z
				lo = minf(lo, z)
				hi = maxf(hi, z)
		check(absf((hi - lo) / 0.0254 - 39.85) < 0.3, "about 40 in overall, stock out (%.2f)" % ((hi - lo) / 0.0254))
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z - lo) < 0.004 and absf(mz.y) < 0.002, "muzzle at the end of the barrel, on the bore (%.3f)" % mz.z)
		var radius := _node("SightFront").global_position.distance_to(_node("SightRear").global_position)
		print("sight radius %.1f in" % (radius / 0.0254))
		check(radius / 0.0254 > 23.0 and radius / 0.0254 < 24.5, "ghost ring to post: about 23.7 in")
		rest_z = _node("Bolt").position.z
		forend_rest = _node("Forend").position
		shots = 0
		Input.action_press("fire")
	if f == 23:
		check(shots == 1, "one pull: one shot")
		check(fa._pump < 1.0, "the bolt is already cycling (no need to let go of the trigger)")
	if f == 45:
		check(not fa.spent and fa.chambered != null and fa.mag_count == 6, "hull out, the next shell up by itself: 6 + 1 (%d)" % fa.mag_count)
		check(shots == 1, "holding the trigger doesn't fire again (semi)")
		print("bolt ran back %.0f mm, forend moved %.1f mm, left hand %.1f mm" % [max_back * 1000.0, forend_moved * 1000.0, left_moved * 1000.0])
		check(max_back > 0.05, "the bolt runs back through the ejection port (%.0f mm)" % (max_back * 1000.0))
		check(forend_moved < 0.0005 and left_moved < 0.0005, "the forend and the left hand stay put")
		Input.action_release("fire")
	if f == 55:
		check(absf(_node("Bolt").position.z - rest_z) < 0.001, "the bolt is home again")
		t0 = f
	# Fire the other seven as fast as you can pull.
	if f > 55 and f < 55 + 160 and shots < 8:
		if (f - 55) % 8 == 1:
			Input.action_press("fire")
		if (f - 55) % 8 == 4:
			Input.action_release("fire")
	if f == 230:
		Input.action_release("fire")
		check(shots == 8, "7 + 1: eight shots (%d)" % shots)
		check(fa.chambered == null and fa.mag_count == 0 and not fa.spent, "empty: 0 + 0, the hull's out too")
		var before := shots
		Input.action_press("fire")
		Input.action_release("fire")
		check(shots == before, "empty: a click, no shot")
	if f == 240:
		Input.action_press("reload")
	if f == 242:
		Input.action_release("reload")
	if f == 245:
		check(fa.reloading, "X starts loading shells")
		t0 = 242
	if f > 245 and not fa.reloading and t0 > 0:
		var secs := (f - t0) / 60.0
		print("loaded the tube in %.1f s" % secs)
		check(fa.mag_count == 7, "seven shells go in one at a time (%d)" % fa.mag_count)
		check(secs > 2.4 and secs < 3.6, "about 0.4 s a shell (%.1f s)" % secs)
		t0 = 0
	if f == 460:
		check(fa.chambered != null and fa.mag_count == 6, "then the bolt chambers one: 6 + 1 (%d)" % fa.mag_count)
		Input.action_press("aim")
	if f == 520:
		check(_node("SightRear").is_visible_in_tree(), "aimed: through the real ghost ring (no overlay)")
		var a := _aligned()
		check(a < 0.002, "eye, ring and post in a line (%.4f)" % a)
		var eye: Vector3 = p.fp_camera.global_position
		var behind := (eye - _node("SightRear").global_position).length()
		check(behind > 0.07 and behind < 0.11, "eye 2.8-4.3 in behind the ring (%.0f mm)" % (behind * 1000.0))
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "iron sights magnify 1.5x (%.1f deg)" % p.fp_camera.fov)
		Input.action_release("aim")
		gun.mods.optic = InvItem.create("holo")
		fa.refresh()
	if f == 540:
		check(fa.sight.kind == "optic", "a holo sight on the rail: aim through it")
		check(fa.optic_node != null and fa.optic_node.is_visible_in_tree(), "and it shows on the gun")
		var rail_top := _node("Receiver").global_position
		check(fa.optic_node.global_position.distance_to(rail_top) > 0.01, "sitting up on the rail")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "benelli_m4" and back.mods.optic.def.id == "holo" and back.wpn_mag.def.id == "tube_benelli", "saves and loads with its optic and tube")
		p.view = 1
		p._apply_view()
	if f == 550:
		check(p.character.pose_mode == 3, "third person: long-gun hold")
		var lh: Vector3 = p.character.grip_left.global_position
		var rh: Vector3 = p.character.grip_right.global_position
		check(lh.distance_to(rh) > 0.25, "hands apart along the shotgun (%.2f m)" % lh.distance_to(rh))
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
