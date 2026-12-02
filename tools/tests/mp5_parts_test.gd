extends SceneTree
## MP5 parts: the slim handguard and fixed stock are pieces of its own model (2.54 kg
## all together); the A3 stock replaces the fixed one and makes the gun a square
## shorter in your gear; the light handguard shines from its nose; the claw mount
## takes an optic (and the irons still work under it); the 3-lug can moves the muzzle
## out, hides the flash, quiets the shot, and with subsonic 147gr is quieter again
## with its own sound; the build saves; MP5s in loot sometimes come with parts on.
## Run: godot --headless --fixed-fps 60 -s tools/tests/mp5_parts_test.gd

var f := 0
var fails := 0
var rs
var p
var fa
var gun
var shots: Array = []


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shooting_range.tscn").instantiate()
	root.add_child(rs)


func _node(n: String) -> Node3D:
	return fa.viewmodel.weapon.find_child(n, true, false) as Node3D


func _model_z(n: Node3D) -> float:
	var model := fa.viewmodel.weapon.get_child(0) as Node3D
	return model.to_local(n.global_position).z


func _mount(owner: InvItem, slot: String, id: String) -> void:
	owner.mods.erase(slot)
	if id != "":
		owner.mods[slot] = InvItem.create(id)
	fa.refresh()


func _on_gunshot(_o, _s, l) -> void:
	shots.append(l)


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		p = rs.player
		root.get_node("/root/Ballistics").gunshot.connect(_on_gunshot)
		gun = InvItem.smg(AmmoDB.get_ammo("9_3_jhp147"), 30, true)
		p.character.equipment.weapons.erase("primary")
		p.character.equipment.arm(gun)
		p.switch_weapon("rifle")
		p.global_position = Vector3(0, 0.05, 10)
		p.rotation = Vector3.ZERO
	if f == 20:
		fa = p.primary_fa
		check(gun.mods.handguard.def.id == "handguard_mp5_slim" and gun.mods.stock.def.id == "stock_mp5_a2" and not gun.mods.has("mount") and not gun.mods.has("muzzle"),
			"stock MP5A4: slim handguard, fixed stock, nothing on the notches or the lugs")
		var st: Dictionary = WeaponDB.stats(gun)
		check(is_equal_approx(st.weight, 2.54) and st.size == Vector2i(4, 2), "2.54 kg all together, 4x2 (%.2f kg)" % st.weight)
		check(_node("Handguard").visible and _node("Stock").visible, "handguard and stock are on the model")
		check(absf(_model_z(fa._parts[0].muzzle) + 0.226) < 0.002, "muzzle at the end of the barrel")

		# --- A3 stock
		_mount(gun, "stock", "stock_mp5_a3")
		var a3: Dictionary = WeaponDB.stats(gun)
		check(not _node("Stock").visible and _node("Part_stock_mp5_a3") != null, "A3 stock on, the fixed one off")
		check(a3.size == Vector2i(3, 2), "collapsed it fits in 3x2")
		check(is_equal_approx(a3.weight, 2.88) and a3.recoil > st.recoil, "heavier (2.88 kg, like the real A3) and kicks a bit more")
		check(_node("Handguard").visible and _node("Receiver").visible, "the rest of the gun stays")

		# --- light handguard
		_mount(gun, "handguard", "handguard_mp5_light")
		check(not _node("Handguard").visible and _node("Part_handguard_mp5_light") != null, "light handguard replaces the slim one")
		check(fa.has_light(), "and it has a light")
		var beam := fa._parts[0].beam as Node3D
		check(beam != null and absf(_model_z(beam) + 0.1865) < 0.003, "shining from the nose, under the front sight")
		check(WeaponDB.stats(gun).ergo < a3.ergo, "fatter in the hand (ergo %d -> %d)" % [a3.ergo, WeaponDB.stats(gun).ergo])

		# --- claw mount and optics
		check(not WeaponDB.accepts(gun, "mount", InvItem.create("holo")), "an optic doesn't go straight on the receiver")
		var claw := InvItem.create("claw_mp5")
		check(WeaponDB.accepts(gun, "mount", claw) and WeaponDB.field_swappable(claw), "the claw mount does, and it goes on in the field (lever, no tools)")
		gun.mods.mount = claw
		fa.refresh()
		check(_node("Part_claw_mp5") != null, "claw mount on the receiver")
		check(WeaponDB.sight(gun).kind == "irons", "with nothing on it you still aim with the irons (see-through)")
		check(WeaponDB.accepts(claw, "optic", InvItem.create("holo")) and WeaponDB.accepts(claw, "optic", InvItem.create("prism_4x")),
			"the red dot, holo and 4x all fit its rail")
		claw.mods.optic = InvItem.create("holo")
		fa.refresh()
		var sg: Dictionary = WeaponDB.sight(gun)
		check(sg.kind == "optic" and sg.part == "holo" and absf(sg.eye.y - (0.062 + 0.0442)) < 0.001, "holo on the claw: your eye goes up to its window (%.3f m)" % sg.eye.y)
		check(_node("Part_holo") != null, "and it's on the model")

		# --- suppressor
		var can := InvItem.create("supp_mp5")
		check(WeaponDB.accepts(gun, "muzzle", can) and WeaponDB.field_swappable(can), "the 3-lug can fits, in the field")
		check(not WeaponDB.accepts(gun, "muzzle", InvItem.create("supp_556")), "a 5.56 can doesn't")
		gun.mods.muzzle = can
		fa.refresh()
		var sc: Dictionary = WeaponDB.stats(gun)
		check(absf(_model_z(fa._parts[0].muzzle) + 0.392) < 0.003, "muzzle out at the end of the can (%.3f)" % _model_z(fa._parts[0].muzzle))
		check(not sc.flash and absf(sc.loudness - 0.35) < 0.001 and sc.sound == "shot_9mm_supp", "no flash, a third as loud")
		check(sc.size == Vector2i(4, 2), "a square longer again (A3 + can: 4x2)")
		shots.clear()
		Input.action_press("fire")
	if f == 23:
		Input.action_release("fire")
		check(shots.size() == 1 and absf(shots[0] - 0.21) < 0.01, "147gr subsonic through the can: no crack, quieter still (%.2f)" % (shots[0] if shots.size() else -1.0))
		check(fa._audio.stream == fa._streams.get("shot_9mm_supp_sub"), "and it sounds like it (just the thup and the bolt)")
		# Swap the magazine for supersonic 124gr.
		gun.wpn_mag = InvItem.magazine(AmmoDB.get_ammo("9_1_fmj124"), 30, "mag_mp5")
		gun.wpn_chamber = AmmoDB.get_ammo("9_1_fmj124")
		fa.chambered = gun.wpn_chamber
		fa.refresh()
		shots.clear()
	if f == 40:
		Input.action_press("fire")
	if f == 43:
		Input.action_release("fire")
		check(shots.size() == 1 and absf(shots[0] - 0.35) < 0.01, "124gr is supersonic from the MP5: its crack stays (%.2f)" % (shots[0] if shots.size() else -1.0))
		check(fa._audio.stream == fa._streams.get("shot_9mm_supp"), "with the supersonic sound")

		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.mods.stock.def.id == "stock_mp5_a3" and back.mods.handguard.def.id == "handguard_mp5_light"
			and back.mods.mount.mods.optic.def.id == "holo" and back.mods.muzzle.def.id == "supp_mp5", "the whole build saves and loads")

		# Loot: MP5s turn up with parts on; the parts turn up loose too.
		var rng := RandomNumberGenerator.new()
		rng.seed = 9
		var a3s := 0
		var optics := 0
		for i in 600:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if g.def.id != "mp5a4":
				continue
			if g.mods.stock.def.id == "stock_mp5_a3":
				a3s += 1
			if g.mods.has("mount") and g.mods.mount.mods.has("optic"):
				optics += 1
		check(a3s > 15 and optics > 10, "loot MP5s with an A3 stock (%d) or a claw-mounted optic (%d)" % [a3s, optics])
		var loose := {}
		rng.seed = 3
		for i in 2000:
			loose[WeaponDB.loot_part(rng).def.id] = true
		check(loose.has("claw_mp5") and loose.has("stock_mp5_a3") and loose.has("handguard_mp5_light") and loose.has("supp_mp5"), "all four turn up as loose parts")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
