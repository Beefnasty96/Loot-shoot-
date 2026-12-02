extends SceneTree
## Mossberg 500 parts: the standard barrel, stock and forend are pieces of its own
## model; the 20 in barrel moves the muzzle; a heat shield fits either barrel; the
## pistol-grip stock brings its own first-person hands; the light forend rides the
## pump; the side saddle carries shells (X fills it with the tube full, reloading
## takes from it first and faster) and they're saved with the gun.
## Run: godot --headless --fixed-fps 60 -s tools/tests/m500_parts_test.gd

var f := 0
var rs
var p
var fa
var gun
var fails := 0
var t0 := 0
var phase := ""
var beam_z := 0.0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shooting_range.tscn").instantiate()
	root.add_child(rs)


func _vm() -> Node3D:
	return fa.viewmodel.weapon


func _node(n: String) -> Node3D:
	return _vm().find_child(n, true, false) as Node3D


func _muzzle_z() -> float:
	var model := _vm().get_child(0) as Node3D
	return model.to_local((fa._parts[0].muzzle as Node3D).global_position).z


func _mount(owner: InvItem, slot: String, id: String) -> void:
	owner.mods.erase(slot)
	if id != "":
		owner.mods[slot] = InvItem.create(id)
	fa.refresh()


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		p = rs.player
		gun = InvItem.shotgun(AmmoDB.get_ammo("12_1_00buck"), 5, true)
		p.character.equipment.weapons.erase("primary")
		p.character.equipment.arm(gun)
		check(p.character.equipment.store(InvItem.create("12_5_slug", 10)), "10 slugs in a pocket")
		p.switch_weapon("rifle")
	if f == 20:
		fa = p.primary_fa
		check(gun.mods.barrel.def.id == "barrel_m500_18" and gun.mods.stock.def.id == "stock_m500_std" and gun.mods.forend.def.id == "forend_m500_std",
			"stock 500: 18.5 in barrel, standard stock, ribbed forend")
		check(is_equal_approx(WeaponDB.stats(gun).weight, 3.06), "still 3.06 kg all together (%.2f)" % WeaponDB.stats(gun).weight)
		check(_node("Barrel").visible and _node("Stock").visible and _node("Pad").visible and (_node("Forend") as GeometryInstance3D).layers != 0, "all on the model")
		check(absf(_muzzle_z() + 0.4709) < 0.001, "muzzle at 18.5 in")

		_mount(gun, "barrel", "barrel_m500_20")
		var st: Dictionary = WeaponDB.stats(gun)
		check(not _node("Barrel").visible and _node("Part_barrel_m500_20") != null, "20 in barrel replaces the 18.5 on the model")
		check(absf(_muzzle_z() + 0.509) < 0.001 and st.barrel_in == 20.0, "muzzle 1.5 in further out, 20 in for the ballistics")
		gun.mods.barrel.mods.heat_shield = InvItem.create("heat_shield_m500")
		fa.refresh()
		check(_node("Part_heat_shield_m500") != null, "heat shield on the 20 in barrel")
		check(WeaponDB.accepts(InvItem.create("barrel_m500_18"), "heat_shield", InvItem.create("heat_shield_m500")), "and it fits the 18.5 in too")

		var arms_before: String = fa.viewmodel.arms_scene.resource_path
		_mount(gun, "stock", "stock_m500_pg")
		check(not _node("Stock").visible and not _node("Pad").visible and _node("Part_stock_m500_pg") != null, "pistol-grip stock on, the standard one off")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_shotgun_pg.glb") and arms_before.ends_with("arms_shotgun.glb"),
			"the first-person hands change to hold the pistol grip")
		check(_node("Part_heat_shield_m500") != null and _node("Part_barrel_m500_20") != null, "the rest of the build survives the rebuild")
		check(WeaponDB.stats(gun).ergo > st.ergo, "easier to handle")

		_mount(gun, "forend", "forend_m500_light")
		var forend := _node("Forend")
		var part := _node("Part_forend_m500_light")
		check(forend.visible and (forend as GeometryInstance3D).layers == 0 and part != null and part.get_parent() == forend,
			"light forend rides on the pump's node (the ribbed one is hidden)")
		check(fa.has_light(), "and has a light")
		beam_z = (fa._parts[0].beam as Node3D).global_position.z if fa._parts[0].beam else 0.0
		var model := _vm().get_child(0) as Node3D
		check(absf(model.to_local((fa._parts[0].beam as Node3D).global_position).z + 0.346) < 0.003, "the beam comes out of the front")
		fa.pump()
		t0 = f
	if t0 > 0 and f == t0 + 8 and phase == "":
		var model := _vm().get_child(0) as Node3D
		var lz := model.to_local((fa._parts[0].beam as Node3D).global_position).z
		check(lz > -0.346 + 0.02, "pumping moves the light back with the forend (%.3f)" % lz)
		phase = "pumped"
	if phase == "pumped" and f == t0 + 70:
		while not gun.wpn_mag.tube_full():      # the pump fed a shell: top the tube back up
			gun.wpn_mag.tube_push(AmmoDB.get_ammo("12_1_00buck"))
		phase = "saddle"
		_mount(gun, "side_saddle", "saddle_m500")
		check(fa.saddle() != null and fa.saddle_room() == 6 and _node("Part_saddle_m500") != null, "side saddle on, empty")
		check(gun.wpn_mag.tube_full(), "tube is full")
		fa._start_reload()
		check(fa.reloading and fa._filling_saddle, "X with the tube full fills the side saddle")
		t0 = f
	if phase == "saddle" and f == t0 + 240:
		check(fa.saddle().shells.size() == 6 and not fa.reloading, "six slugs in the saddle")
		check(p.primary_fa.shell_count(AmmoDB.get_ammo("12_5_slug")) == 4, "taken from your pocket (4 left)")
		var shown := 0
		for i in 6:
			if _node("Shell%d" % i) and _node("Shell%d" % i).visible:
				shown += 1
		check(shown == 6, "and you can see them on the gun")
		# Empty two out of the tube, then reload: they come from the saddle, faster.
		gun.wpn_mag.tube_pop()
		gun.wpn_mag.tube_pop()
		fa.refresh()
		check(is_equal_approx(fa._shell_step(), float(fa.rig.reload) * 0.7), "loading from the saddle is quicker per shell")
		fa._start_reload()
		phase = "load"
		t0 = f
	if phase == "load" and f == t0 + 120:
		check(gun.wpn_mag.tube_full() and fa.saddle().shells.size() == 4, "the tube refilled from the saddle (4 left on it)")
		check(p.primary_fa.shell_count(AmmoDB.get_ammo("12_5_slug")) == 4, "pocket untouched")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.mods.side_saddle.shells.size() == 4 and back.mods.stock.def.id == "stock_m500_pg"
			and back.mods.barrel.mods.heat_shield.def.id == "heat_shield_m500", "the build and the saddle's shells save")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
