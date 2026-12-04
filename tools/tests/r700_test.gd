extends SceneTree
## Remington 700 SPS Tactical (.308 Win) and the 3.5-10x mil-dot scope: the five .308
## loads and what a 20 in barrel does to them; 4 + 1 in the internal box; no sights of
## its own (a scope goes on its rail); variable power with the D-pad while aiming;
## the bolt: fire, the case stays until you let go of the trigger, then the hand works
## the bolt (out goes the case, in goes the next round); X opens the bolt and loads
## rounds one at a time (top up to 4 + 1; the last one in fires first); the model's
## parts; saving; R700s in loot.
## Run: godot --headless --fixed-fps 60 -s tools/tests/r700_test.gd

var f := 0
var fails := 0
var rs
var p
var fa
var gun
var shots := 0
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


func _on_shot(_a) -> void:
	shots += 1


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		# ---------------------------------------------------------- the cartridge
		var ids := ["308_1_m80", "308_2_m118lr", "308_3_168smk", "308_4_sp150", "308_5_m61ap"]
		var ok := true
		for id in ids:
			var a: AmmoType = AmmoDB.get_ammo(id)
			ok = ok and a != null and a.caliber == ".308 Win" and is_equal_approx(a.reference_barrel_in, 24.0)
		check(ok, "five .308 Win loads, quoted from a 24 in barrel")
		var lr: AmmoType = AmmoDB.get_ammo("308_2_m118lr")
		var v := lr.muzzle_fps * lr.velocity_factor(20.0)
		print("M118LR from 20 in: %d fps" % v)
		check(v > 2520.0 and v < 2590.0, "M118LR loses ~100 fps from the 20 in barrel (%d fps)" % v)
		check(AmmoDB.get_ammo("308_4_sp150").expands() and not AmmoDB.get_ammo("308_1_m80").expands(), "the soft point expands, ball doesn't")
		check(AmmoDB.get_ammo("308_5_m61ap").hard_barrier_factor < 0.6, "M61 AP is the one for steel")
		check(ItemDB.get_def("308_1_m80") != null and ItemDB.get_def("308_1_m80").icon_path.ends_with("ammo_308_m80.png"), "loose .308 as an inventory item, with its icon")

		# ---------------------------------------------------------- the rifle
		var w: Dictionary = WeaponDB.weapon("r700")
		check(w.caliber == ".308 Win" and w.action == "bolt" and w.slot == "primary", "R700: .308 bolt action, primary slot")
		gun = InvItem.bolt_rifle(lr, 4, true)
		check(gun.wpn_mag.def.id == "box_r700" and gun.wpn_mag.mag_count == 4 and gun.wpn_chamber == lr, "4 in the internal box + 1 chambered")
		check(not gun.wpn_mag.tube_push(lr), "and the box takes no fifth")
		check(WeaponDB.sight(gun).kind == "none", "no iron sights: bare, you can only point it")
		var scope := InvItem.create("scope_mildot")
		check(WeaponDB.accepts(gun, "optic", scope), "the 3.5-10x goes on its rail")
		check(WeaponDB.accepts(InvItem.rifle(AmmoDB.get_ammo("556_1_m193"), 30, true), "upper_rail", scope), "(and on an M4's)")
		gun.mods.optic = scope
		var sg: Dictionary = WeaponDB.sight(gun)
		check(sg.kind == "optic" and is_equal_approx(sg.magnification, 3.5) and absf(sg.fov - 20.0 / 3.5) < 0.01,
			"scoped: starts at 3.5x, %.1f deg field" % sg.fov)
		check(sg.reticle.kind == "mildot" and load("res://scripts/weapons/optic_view.gd").KINDS.has("mildot"), "mil-dot reticle")
		var steps := WeaponDB.zoom_steps(Vector2(3.5, 10.0))
		check(steps.size() == 6 and is_equal_approx(steps[0], 3.5) and is_equal_approx(steps[5], 10.0), "six power steps 3.5x-10x: %s" % [steps])
		scope.set_meta("power", 10.0)
		check(absf(WeaponDB.sight(gun).fov - 2.0) < 0.01, "10x: a 2 deg field (11 ft at 100 yd)")
		scope.set_meta("power", 3.5)
		var eye: Vector3 = sg.eye
		check(eye.z > 0.27 and eye.z < 0.29 and absf(eye.y - 0.0512) < 0.002, "your eye 3.6 in behind the eyepiece, 2 in over the bore (%s)" % eye)
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "r700" and back.wpn_mag.mag_count == 4 and back.wpn_chamber.id == "308_2_m118lr" and back.mods.optic.def.id == "scope_mildot",
			"saves and loads, scope and all")

		# Loot: about one long gun in ten is an R700, most with a scope.
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var n := 0
		var scoped := 0
		for i in 400:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if g.def.id == "r700":
				n += 1
				if g.mods.has("optic"):
					scoped += 1
		check(n > 20 and n < 65 and scoped > n * 0.4, "R700s in loot: %d of 400, %d scoped" % [n, scoped])

		p = rs.player
		var eq = p.character.equipment
		eq.weapons.erase("primary")
		eq.arm(gun)
		eq.store(InvItem.rounds("308_1_m80", 6))
		eq.store(InvItem.rounds("308_5_m61ap", 1))
		p.switch_weapon("rifle")
	if f == 20:
		fa = p.primary_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and fa.pump_gun and fa.bolt_gun, "R700 in your hands, worked by hand")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_bolt.glb"), "with its own hands (pistol grip, forend)")
		var ok := true
		for nm in ["Stock", "Receiver", "Barrel", "Bolt", "Shroud", "Rail", "TriggerGuard", "Part_scope_mildot"]:
			if _node(nm) == null:
				ok = false
				print("  missing: " + nm)
		check(ok, "stock, receiver, barrel, bolt, shroud, rail, bottom metal and the scope on the model")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.507) < 0.004, "muzzle 20 in ahead of the bolt face (%.3f m)" % -mz.z)
		check(fa.bolt_pose() == Vector2.ZERO and fa.bolt_hand_offset() == Vector3.ZERO, "bolt closed, hand on the grip")
		shots = 0
		Input.action_press("fire")
	if f == 23:
		check(shots == 1 and fa.spent and fa.chambered == null, "bang: the fired case stays in the chamber")
	if f == 50:
		check(shots == 1 and fa.spent and fa._pump >= 1.0, "holding the trigger: nothing happens (no second shot, no cycle)")
		Input.action_release("fire")
		t0 = f
	if f == t0 + 18 and t0 > 0:
		var bp: Vector2 = fa.bolt_pose()
		check(bp.x > 0.5 or bp.y > 0.0, "let go: the bolt turns up (%.2f) and comes back" % bp.x)
		check(fa.bolt_hand_offset().length() > 0.05, "your hand has gone to the knob (%.0f mm off the grip)" % (fa.bolt_hand_offset().length() * 1000.0))
		Input.action_press("fire")      # can't fire mid-cycle
	if f == t0 + 20 and t0 > 0:
		Input.action_release("fire")
		check(shots == 1, "no shot mid-cycle")
	if f == t0 + 70 and t0 > 0:
		check(not fa.spent and fa.chambered != null and fa.chambered.id == "308_2_m118lr" and fa.mag_count == 3, "case out, next round in: 3 + 1")
		check(fa.bolt_pose() == Vector2.ZERO and fa.bolt_hand_offset() == Vector3.ZERO, "bolt down, hand back on the grip")
		# Top up: X opens the bolt and presses one round in past the chambered one.
		fa.selected = fa.ammo_types.find(AmmoDB.get_ammo("308_5_m61ap"))
		Input.action_press("reload")
	if f == t0 + 71 and t0 > 0:
		Input.action_release("reload")
	if f == t0 + 75 and t0 > 0:
		check(fa.reloading and fa.bolt_pose().x > 0.5, "X: the bolt opens to load")
	if f == t0 + 160 and t0 > 0:
		check(not fa.reloading and fa.mag_count == 4 and fa.chambered != null and fa.chambered.id == "308_2_m118lr",
			"topped up to 4 + 1 (the chambered round stays)")
		check(fa.mag_ammo.id == "308_5_m61ap", "the AP round went in last, so it feeds next")
		check(fa.bolt_pose() == Vector2.ZERO, "and the bolt's closed")
		check(not fa.zoom_scope(1), "not aiming: D-pad picks loads, not power")
		Input.action_press("aim")
	if f == t0 + 200 and t0 > 0:
		check(fa.zoom_scope(1) and fa.sight.magnification > 3.6, "aiming: D-pad right turns the power up (%.1fx)" % fa.sight.magnification)
		for i in 6:
			fa.zoom_scope(1)
		check(is_equal_approx(fa.sight.magnification, 10.0), "to 10x and no further")
	if f == t0 + 240 and t0 > 0:
		var want := rad_to_deg(2.0 * atan(tan(deg_to_rad(2.0) / 2.0) / 0.85))     # 10x: its 2 deg field fills the screen
		var sm: String = root.get_node("/root/Settings").scope_mode
		if sm != "pip":
			check(absf(p.fp_camera.fov - want) < 0.5, "the view closes in on the 10x field (%.1f deg)" % p.fp_camera.fov)
		check(p.look_scale() < 0.25, "and the look slows down to match (%.2f)" % p.look_scale())
		Input.action_release("aim")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
