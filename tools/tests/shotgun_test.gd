extends SceneTree
## Mossberg 500 + 12 gauge: the five loads (velocity from an 18.5 in barrel, pellet
## penetration in gel, the slug), pattern sizes, and the pump gun in your hands:
## every pellet a projectile, the hull stays in until you let go of the trigger,
## 5 + 1, shell-by-shell loading from your rig (tap fire to stop), last in first out,
## the bead on the receiver when aimed, the left arm riding the pump, third person.
## Run: godot --headless --fixed-fps 60 -s tools/tests/shotgun_test.gd

var f := 0
var fails := 0
var lab: Node3D
var hits: Array = []
var B
var rs
var p
var fa
var shots := 0
var wall_hits: Array = []
var t0 := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	seed(500)
	lab = Node3D.new()
	lab.position = Vector3(0, 0, -2000)
	root.add_child(lab)


func box(size: Vector3, pos: Vector3, mat: String) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	b.position = pos
	b.set_meta("material", mat)
	lab.add_child(b)
	return b


func clear_lab() -> void:
	for c in lab.get_children():
		c.free()


## One projectile of a load straight down -Z through the lab; returns the impacts.
func shoot(ammo_id: String) -> Array:
	hits.clear()
	var a := AmmoDB.get_ammo(ammo_id)
	B.fire(lab.global_position + Vector3(0, 1.5, 0), Vector3(0, 0, -1), a, RID(), a.velocity_factor(18.5))
	for i in 40:
		B._physics_process(1.0 / 60.0)
	return hits.duplicate()


func gel(hs: Array) -> Dictionary:
	for h in hs:
		if h.material == "gel":
			return h
	return {}


func _process(_d: float) -> bool:
	f += 1
	if f == 2:
		B = root.get_node("/root/Ballistics")
		B.debug_enabled = false
		B.impact.connect(func(i): hits.append(i))
		var loads := AmmoDB.all_for("12 gauge")
		check(loads.size() == 5, "five 12 gauge loads (%s)" % ", ".join(loads.map(func(a): return a.short_name)))
		var buck := AmmoDB.get_ammo("12_1_00buck")
		var v := buck.muzzle_fps * buck.velocity_factor(18.5)
		print("00 buck from 18.5 in: %d fps" % roundi(v))
		check(v > 1180.0 and v < 1260.0, "00 buck loses ~100 fps from 30 in to 18.5 in (%d fps)" % roundi(v))
		check(buck.pellets == 9 and absf(buck.payload_kg() * 1000.0 - 31.4) < 0.5, "nine .33 in pellets, 1 1/8 oz of shot (%.1f g)" % (buck.payload_kg() * 1000.0))
		var e := buck.muzzle_energy_ftlb()
		check(e > 1800.0 and e < 2000.0, "00 buck carries ~1,900 ft-lb at the muzzle (%d)" % roundi(e))
		var slug := AmmoDB.get_ammo("12_5_slug")
		check(slug.pellets == 1 and slug.expands(), "the slug is one projectile and flattens")
		var sh := ItemDB.get_def("12_1_00buck")
		check(sh != null and sh.max_stack == 20 and sh.caliber == "12 gauge", "shells come 20 to a square")
		check(absf(sh.weight_kg * 1000.0 - 44.0) < 3.0, "a 00 buck shell weighs ~44 g (%.0f)" % (sh.weight_kg * 1000.0))
		# Pattern sizes: 90% of pellets inside this many inches at 7 yd.
		for id in ["12_1_00buck", "12_2_00rr", "12_4_4buck"]:
			var a := AmmoDB.get_ammo(id)
			var rs_: Array = []
			for i in 4000:
				var d: Vector3 = load("res://scripts/weapons/firearm.gd").pellet_dir(Vector3(0, 0, -1), a.pattern_moa)
				rs_.append(Vector2(d.x, d.y).length() / -d.z * 7.0 * 36.0)
			rs_.sort()
			var r90: float = rs_[int(rs_.size() * 0.9)]
			print("  %s: 90%% of pellets within %.1f in of centre at 7 yd" % [a.short_name, r90])
			if id == "12_1_00buck":
				check(r90 > 3.0 and r90 < 4.0, "00 buck patterns ~7 in across at 7 yd (an inch per yard) (r %.1f in)" % r90)
			if id == "12_2_00rr":
				check(r90 > 1.5 and r90 < 2.1, "the tight-pattern wad holds about half that (r %.1f in)" % r90)
	if f == 3:
		box(Vector3(1, 1, 1.2), Vector3(0, 1.5, -3.6), "gel")
	if f == 5:
		print("== gel at 3 m, from an 18.5 in barrel (one pellet / the slug) ==")
		var d := {}
		for a in AmmoDB.all_for("12 gauge"):
			var g := gel(shoot(a.id))
			d[a.id] = g.depth_mm / 25.4
			print("  %-34s %s  depth %.1f in  wound x%.2f  dmg %d" % [a.display_name, g.result, g.depth_mm / 25.4, g.get("wound_ratio", 1.0), g.damage])
		check(d["12_1_00buck"] > 13.5 and d["12_1_00buck"] < 16.5, "a 00 buck pellet goes ~15 in (%.1f)" % d["12_1_00buck"])
		check(d["12_4_4buck"] > 8.0 and d["12_4_4buck"] < 11.5, "a #4 buck pellet stops short of 12 in (%.1f)" % d["12_4_4buck"])
		check(d["12_3_1buck"] > d["12_4_4buck"] and d["12_3_1buck"] < d["12_1_00buck"], "#1 buck in between")
		check(d["12_5_slug"] > 13.0 and d["12_5_slug"] < 18.0, "the slug flattens and stops at 13-18 in (%.1f)" % d["12_5_slug"])
		clear_lab()
		box(Vector3(1, 1, 0.0127), Vector3(0, 1.5, -3.0), "drywall")
		box(Vector3(1, 1, 0.0127), Vector3(0, 1.5, -3.1), "drywall")
		box(Vector3(1, 1, 1.2), Vector3(0, 1.5, -4.3), "gel")
	if f == 7:
		var d4: float = gel(shoot("12_4_4buck")).get("depth_mm", 0.0) / 25.4
		var ds: float = gel(shoot("12_5_slug")).get("depth_mm", 0.0) / 25.4
		print("== through a stud wall (2 x 1/2 in drywall) then gel: #4 buck %.1f in, slug %.1f in" % [d4, ds])
		check(ds > d4 + 4.0, "the slug keeps going through a wall far better than #4 buck")
		clear_lab()
		rs = load("res://scenes/shooting_range.tscn").instantiate()
		root.add_child(rs)
	# ---------------------------------------------------------------- in your hands
	if f == 20:
		var crate_shells := 0
		var bench_gun = null
		for c in rs.get_tree().get_nodes_in_group("loot_container"):
			for e in c.grid.entries:
				var it: InvItem = e.item
				if it.def.is_ammo() and it.def.caliber == "12 gauge":
					crate_shells += it.count
				if it.def.id == "m500":
					bench_gun = it
		check(crate_shells == 200, "the range's supply crate has 40 shells of each 12 gauge load (%d)" % crate_shells)
		check(bench_gun != null and bench_gun.wpn_chamber == null and bench_gun.wpn_mag.mag_count == 5, "the gun bench has a Mossberg 500, tube full, chamber empty")
		p = rs.player
		var eq = p.character.equipment
		var gun := InvItem.shotgun(AmmoDB.get_ammo("12_1_00buck"), 5, true)
		check(gun.label() == "5+1" and gun.wpn_mag.def.mag_tube, "a Mossberg 500 loaded 5 + 1 (%s)" % gun.label())
		check(gun.info().contains("Tube (next first): 00 Buck"), "its info lists the tube, next shell first")
		var empty_w := InvItem.create("m500").weight()
		check(absf(empty_w - 3.06) < 0.01 and gun.weight() > empty_w + 0.25, "6.75 lb empty, plus six shells (%.2f kg)" % gun.weight())
		eq.arm(gun)
		eq.equip(GearInstance.create("vest", 0))
		var placed := 0
		for id_n in [["12_1_00buck", 12], ["12_5_slug", 3]]:
			for g in eq.grids(false):
				if g.auto_place(InvItem.rounds(id_n[0], id_n[1])):
					placed += 1
					break
		check(placed == 2, "loose 00 buck and slugs in the rig")
		fa = p.primary_fa
		fa.shot_fired.connect(func(_a): shots += 1)
		B.impact.connect(_on_impact)
		p.switch_weapon("rifle")
		check(p.firearm == fa and fa.gun == gun and fa.pump_gun, "the primary slot draws the shotgun (a pump gun)")
		check(p.viewmodel.weapon.find_child("Forend", true, false) != null, "its model has a forend that moves")
		# A private lane: floor, and a wall 7 yd out.
		var floor := StaticBody3D.new()
		var fcs := CollisionShape3D.new()
		var fsh := BoxShape3D.new()
		fsh.size = Vector3(20, 1, 60)
		fcs.shape = fsh
		floor.add_child(fcs)
		rs.add_child(floor)
		floor.global_position = Vector3(400, -0.5, 360)
		var wall := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(6, 6, 0.3)
		cs.shape = sh
		wall.add_child(cs)
		wall.set_meta("material", "test_wall")
		rs.add_child(wall)
		wall.global_position = Vector3(400, 1.6, 380 - 6.4 - 0.15)
		p.global_position = Vector3(400, 0.05, 380)
		p.rotation = Vector3.ZERO
		p.pitch = 0.0
		Input.action_press("aim")
	if f == 60:
		var vm = p.viewmodel
		var cam: Camera3D = p.fp_camera
		var front: Vector3 = cam.to_local(vm.weapon.find_child("SightFront", true, false).global_position)
		var rear: Vector3 = cam.to_local(vm.weapon.find_child("SightRear", true, false).global_position)
		print("aimed: bead %s, receiver top %s (camera space, m)" % [front, rear])
		check(vm.aim_amount() > 0.99, "on the bead")
		var bead_deg := rad_to_deg(atan2(-front.y, -front.z))
		var rec_deg := rad_to_deg(atan2(-rear.y, -rear.z))
		check(absf(front.x) < 0.003 and bead_deg > 0.0 and bead_deg < 1.6 and bead_deg < rec_deg + 0.2,
			"the bead sits just on top of the receiver, centred (%.2f / %.2f deg below the eye)" % [bead_deg, rec_deg])
		check(-rear.z > 0.15 and -rear.z < 0.25, "cheek on the comb: the receiver is %.0f mm from the eye" % (-rear.z * 1000.0))
		wall_hits.clear()
		shots = 0
		Input.action_press("fire")
	if f == 63:
		check(shots == 1 and wall_hits.size() == 9, "one shot, nine pellet holes in the wall (%d)" % wall_hits.size())
		var c := Vector2.ZERO
		for h in wall_hits:
			c += Vector2(h.position.x, h.position.y) / wall_hits.size()
		var r := 0.0
		for h in wall_hits:
			r = maxf(r, Vector2(h.position.x, h.position.y).distance_to(c))
		var eye_y: float = p.fp_camera.global_position.y
		print("7 yd pattern: widest pellet %.1f in from the centre, centre %+.1f in vs the bead line" % [r / 0.0254, (c.y - eye_y) / 0.0254])
		check(r / 0.0254 < 7.0, "the pattern at 7 yd fits in a hand span (%.1f in)" % (r / 0.0254))
		check(absf(c.x - 400.0) < 0.06 and absf(c.y - eye_y) < 0.08, "and centres on the bead (regulated for 00 buck at 25 yd)")
		check(fa.spent and fa.chambered == null, "the empty hull stays in while the trigger is held")
	if f == 80:
		check(fa.spent and fa.mag_count == 5, "still holding the trigger: no pump yet")
		Input.action_press("fire")   # held: nothing happens
		Input.action_release("fire")
	if f == 83:
		check(fa._pump < 1.0, "let go of the trigger: it pumps")
	if f == 120:
		check(not fa.spent and fa.chambered != null and fa.mag_count == 4, "hull out, the next shell up: 4 + 1")
		check(fa.chambered.id == "12_1_00buck", "00 buck chambered")
		# Fire the rest as fast as the pump allows.
		shots = 0
		t0 = f
	if f > 120 and f < 120 + 200 and shots < 5:
		if (f - 120) % 4 == 1:
			Input.action_press("fire")
		if (f - 120) % 4 == 3:
			Input.action_release("fire")
	if f == 330:
		Input.action_release("fire")
		check(shots == 5, "the other five shells fire (%d)" % shots)
		check(fa.chambered == null and fa.mag_count == 0, "empty: 0 + 0")
	if f == 360:
		# Choose slugs for the last shell: fill with buck, then top up with a slug.
		fa.selected = fa.ammo_types.find(AmmoDB.get_ammo("12_1_00buck"))
		Input.action_press("reload")
	if f == 362:
		Input.action_release("reload")
	if f == 365:
		check(fa.reloading, "X starts loading shells")
		t0 = 362
	if f > 365 and not fa.reloading and t0 > 0:
		var secs := (f - t0) / 60.0
		print("loaded the tube in %.1f s" % secs)
		check(fa.mag_count == 5, "five shells go in one at a time (%.1f s)" % secs)
		check(secs > 1.9 and secs < 2.9, "about 0.4 s a shell")
		t0 = 0
	if f == 560:
		check(fa.chambered != null and fa.mag_count == 4, "then it pumps one into the chamber: 4 + 1")
		fa.selected = fa.ammo_types.find(AmmoDB.get_ammo("12_5_slug"))
		Input.action_press("reload")
	if f == 562:
		Input.action_release("reload")
	if f == 700:
		check(fa.mag_count == 5 and fa.mag_item.mag_ammo.id == "12_5_slug", "top up with a slug: it's the next one out (last in, first out)")
		Input.action_press("fire")
	if f == 703:
		Input.action_release("fire")
	if f == 760:
		check(fa.chambered != null and fa.chambered.id == "12_5_slug", "fire the buck in the chamber, pump: the slug comes up")
		# Take three out, then load and stop after one with a tap of the trigger.
		for i in 3:
			fa.mag_item.tube_pop()
		fa.selected = fa.ammo_types.find(AmmoDB.get_ammo("12_1_00buck"))
		Input.action_press("reload")
	if f == 762:
		Input.action_release("reload")
	if f == 780:
		Input.action_press("fire")
	if f == 782:
		Input.action_release("fire")
	if f == 850:
		check(not fa.reloading and fa.mag_count == 2, "a tap of the trigger stops the loading after the shell in hand (tube %d)" % fa.mag_count)
		check(fa.chambered != null and fa.chambered.id == "12_5_slug", "and doesn't fire")
		# The left arm rides the forend.
		fa.pump()
	if f == 862:
		var vm = p.viewmodel
		var sk: Skeleton3D = vm._skel
		var off: Vector3 = sk.get_bone_pose_position(vm._left_bone) - sk.get_bone_rest(vm._left_bone).origin
		print("mid-pump: forend back %.0f mm, left arm moved %.0f mm" % [fa.forend_offset() * 1000.0, off.length() * 1000.0])
		check(fa.forend_offset() > 0.05 and absf(off.length() - fa.forend_offset()) < 0.01, "mid-pump the left hand goes back with the forend")
	if f == 900:
		check(fa.chambered != null and fa.chambered.id == "12_1_00buck" and fa.mag_count == 1, "pumping with a live slug in throws it out and feeds the next")
		Input.action_release("aim")
		p.view = 1
		p._apply_view()
	if f == 910:
		check(p.character.pose_mode == 3, "third person: long-gun hold")
		var lh: Vector3 = p.character.grip_left.global_position
		var rh: Vector3 = p.character.grip_right.global_position
		check(lh.distance_to(rh) > 0.3, "hands apart along the shotgun (%.2f m)" % lh.distance_to(rh))
		print("%d failure(s)" % fails)
		quit(1 if fails else 0)
	return false


func _on_impact(i: Dictionary) -> void:
	if i.material == "test_wall":
		wall_hits.append(i)
