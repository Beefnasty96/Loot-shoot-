extends SceneTree
## Winchester Model 1897: 12 gauge pump, 20 in, 5 in the tube, the trench gun (heat
## shield, bayonet adapter) and the riot gun (plain barrel) from one shape. Shot: the hull
## stays in until you let go, then it pumps (slide back with the bolt, out flies the hull,
## the hammer cocked; forward: the next shell). Slam fire: keep holding the trigger and
## it pumps and fires every time the slide closes. Loading a shell at a time, aiming down
## the receiver to the bead at 1.5x, loot, the range, factions, saves.
## Run: godot --headless --fixed-fps 60 -s tools/tests/m1897_test.gd

var f := 0
var t0 := 0
var fails := 0
var rs
var p
var fa
var gun
var shots := 0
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
		var buck: AmmoType = AmmoDB.get_ammo("12_1_00buck")
		for id in ["m1897", "m1897_riot"]:
			var w: Dictionary = WeaponDB.weapon(id)
			check(w.caliber == "12 gauge" and w.action == "pump" and w.kind == "shotgun" and absf(float(w.barrel_in) - 20.0) < 0.01 and w.rig.get("slam_fire", false),
				"%s: 12 gauge pump, 20 in, slam fire" % w.name)
			check(ResourceLoader.exists(ItemDB.get_def(id).icon_path) and ResourceLoader.exists(w.scene), "%s: its model and icon" % id)
		var trench := (load(WeaponDB.weapon("m1897").scene) as PackedScene).instantiate()
		var riot := (load(WeaponDB.weapon("m1897_riot").scene) as PackedScene).instantiate()
		check(trench.find_child("HeatShield", true, false) != null and trench.find_child("Bayonet", true, false) != null, "the trench gun has the heat shield and bayonet adapter")
		check(riot.find_child("HeatShield", true, false) == null and riot.find_child("Bayonet", true, false) == null, "the riot gun doesn't")
		trench.free()
		riot.free()
		gun = InvItem.m1897(buck, 5, true)
		check(gun.wpn_mag.def.id == "tube_m1897" and gun.wpn_mag.mag_count == 5 and gun.wpn_chamber == buck, "5 in the tube + 1 chambered")
		check(not gun.wpn_mag.tube_push(buck), "and the tube takes no sixth")
		var st := WeaponDB.stats(gun)
		check(st.working and absf(st.weight - 3.63) < 0.1, "works, 8 lb (%.2f kg)" % st.weight)
		var rng := RandomNumberGenerator.new()
		rng.seed = 97
		var n := 0
		var trenches := 0
		for i in 1200:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if g.def.id in ["m1897", "m1897_riot"]:
				n += 1
				if g.def.id == "m1897":
					trenches += 1
				if g.wpn_mag.mag_count > 0 and g.wpn_mag.mag_ammo.caliber != "12 gauge":
					n = -999
		check(n > 10 and n < 90 and trenches > 0 and trenches < n, "1897s in loot, both kinds (%d of 1200, %d trench guns)" % [n, trenches])
		check(int(Faction.info("cowboys").guns.get("m1897_riot", 0)) > 0 and int(Faction.info("gangsters").guns.get("m1897_riot", 0)) > 0,
			"cowboys and gangsters carry riot guns")
		var bench := false
		for c in rs.get_children():
			if c.is_in_group("loot_container"):
				for e in c.grid.entries:
					if (e.item as InvItem).def.id == "m1897":
						bench = true
		check(bench, "a trench gun on the range's gun bench")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "m1897" and back.wpn_mag.mag_count == 5 and back.wpn_chamber.id == "12_1_00buck", "saves and loads")
		gun = InvItem.m1897(buck, 4, true)
		p = rs.player
		var eq = p.character.equipment
		eq.weapons.erase("primary")
		eq.arm(gun)
		eq.store(InvItem.rounds("12_1_00buck", 6))
		p.switch_weapon("rifle")
	if f == 20:
		fa = p.primary_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and fa.pump_gun and fa.slam_fire and not fa.lever_gun and not fa.autocycle, "the trench gun in your hands, a slam-fire pump")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_m1897.glb"), "with its own hands (wrist, slide)")
		var ok := true
		for nm in ["Receiver", "Barrel", "MagTube", "Bolt", "Hammer", "Trigger", "TriggerGuard", "Forend", "Stock", "HeatShield", "Bayonet", "SightFront", "SightRear", "Muzzle", "EjectionPort"]:
			if _node(nm) == null:
				ok = false
				print("  missing: " + nm)
		check(ok, "all of the 1897's parts on the model")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.508) < 0.003 and absf(mz.y) < 0.002, "muzzle on the bore, 20 in out (%.3f)" % -mz.z)
		hammer_rest = _node("Hammer").rotation
		shots = 0
		Input.action_press("fire")
	if f == 23:
		check(shots == 1 and fa.spent and fa.chambered == null, "bang: the hull stays in the chamber")
		check(_node("Hammer").rotation.x < hammer_rest.x - 0.4, "the hammer has fallen")
		Input.action_release("fire")
		t0 = f
	if t0 > 0 and f == t0 + 12:
		check(fa.forend_offset() > 0.04 and fa._parts[0].slide.position.z > fa._parts[0].slide_rest.z + 0.04, "let go: the slide comes back, the bolt out of the back of the receiver")
		check(absf(_node("Hammer").rotation.x - hammer_rest.x) < 0.01, "and the hammer's cocked")
	if t0 > 0 and f == t0 + 40:
		check(not fa.spent and fa.chambered != null and fa.mag_count == 3 and shots == 1, "slide forward: the next shell in, 3 + 1")
		# Slam fire: hold the trigger. One shot, then it pumps and fires every time it closes.
		shots = 0
		Input.action_press("fire")
	if t0 > 0 and f == t0 + 40 + 80:
		check(shots >= 3, "holding the trigger: slam fire, %d shots in 1.33 s" % shots)
	if t0 > 0 and f == t0 + 40 + 130:
		Input.action_release("fire")
	if t0 > 0 and f == t0 + 40 + 140:
		check(fa.mag_count == 0 and fa.chambered == null and shots == 4, "it ran the tube dry: 4 shots, nothing left (%d shots, %d in the tube)" % [shots, fa.mag_count])
		# A fresh press after pumping by hand doesn't slam-fire: load two, chamber one.
		Input.action_press("reload")
	if t0 > 0 and f == t0 + 40 + 141:
		Input.action_release("reload")
	if t0 > 0 and f == t0 + 40 + 260:
		check(fa.mag_count + (1 if fa.chambered else 0) >= 2, "X: shells back in (%d in the tube, chambered %s)" % [fa.mag_count, fa.chambered != null])
		Input.action_press("aim")
	if t0 > 0 and f == t0 + 40 + 340:
		var a := _aligned()
		check(a < 0.002, "eye, the top of the receiver and the bead in a line (%.4f)" % a)
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "iron sights magnify 1.5x (%.1f deg)" % p.fp_camera.fov)
		Input.action_release("aim")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
