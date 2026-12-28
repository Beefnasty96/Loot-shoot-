extends SceneTree
## Workbench rules and parts loot.
##  - Playing a character: away from a workbench only rail parts (optics, flip-up
##    sights, the carry handle, lights), suppressors and magazines swap; at the
##    stash house workbench anything does. On a mission a field swap takes 3 s.
##  - Test levels (no character) stay free.
##  - Parts turn up as loot (weighted: scopes and suppressors are rare); missions
##    have supply caches, the same for the same layout.
## Run: godot --headless --fixed-fps 60 -s tools/tests/workbench_test.gd

var f := 0
var fails := 0
var P
var p: Profile
var lv
var pl
var inv
var gun
var phase := ""
var t0 := 0
var cache_ids := []


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _mod_t(owner: InvItem, slot: String) -> Dictionary:
	return {kind = "mod", owner = owner, slot = slot, gun = gun}


func _process(_d: float) -> bool:
	f += 1
	if f == 2:
		P = root.get_node("/root/Profiles")
		P.dir = "user://test_characters_bench/"
		DirAccess.make_dir_recursive_absolute(P.dir)
		for fn in DirAccess.get_files_at(P.dir):
			DirAccess.remove_absolute(P.dir + fn)
		p = P.create("Bench Tester", Appearance.new(), false)
		var eq := Equipment.new()
		P.start_kit(eq)
		eq.arm(InvItem.rifle(AmmoDB.get_ammo("556_1_m193"), 30, true))
		p.equipment = SaveCodec.equipment_to(eq)
		P.save(p)
		P.current = p
		lv = load("res://scenes/stash_house.tscn").instantiate()
		root.add_child(lv)
	if f == 8:
		pl = lv.player
		inv = get_first_node_in_group("inventory_screen")
		gun = pl.character.equipment.get_weapon("primary")
		check(inv != null and gun != null and gun.def.id == "m4a1", "a character with an M4 at the stash house")
		inv.open(null)
		check(not inv.at_bench, "inventory opened normally: not at a workbench")
		var hg: InvItem = gun.mods.handguard
		check(not inv._can_work_on(hg), "the handguard needs a workbench")
		check(not inv._can_work_on(gun.mods.stock) and not inv._can_work_on(gun.mods.muzzle), "so do the stock and the flash hider")
		var rds := InvItem.create("rds_micro")
		check(inv._can_work_on(rds) and inv._can_work_on(gun.mods.upper_rail), "an optic and the carry handle swap anywhere")
		check(inv._can_work_on(InvItem.create("supp_556")) and inv._can_work_on(InvItem.create("light_m3")), "so do a suppressor and a light")
		check(inv._can_work_on(gun.wpn_mag), "and magazines")
		check(not inv._fits_slot(_mod_t(gun, "handguard"), InvItem.create("handguard_m4_mlok")), "can't drop a new handguard on the gun here")
		check(not inv._fits_slot(_mod_t(gun, "muzzle"), InvItem.create("supp_556")), "nor the suppressor over the flash hider (the hider needs a wrench)")
		check(inv._slot_for(gun, InvItem.create("stock_m500_pg")).is_empty() and inv._slot_for(gun, InvItem.create("handguard_m4_std")).is_empty(),
			"quick-fit (drop on the gun) won't do bench work either")
		var r: Dictionary = inv._install(gun, gun, "upper_rail", rds)
		check(r.ok and gun.mods.upper_rail.def.id == "rds_micro" and inv.busy == 0.0, "red dot on in place of the carry handle, at home: no wait")
		inv.close()
		# The workbench.
		pl.global_position = lv.workbench.global_position + Vector3(0.9, 0.05, 0.0)
		pl.rotation.y = PI / 2.0        # facing west, at the bench
	if f == 12:
		pl.look_toward(lv.workbench.global_position + Vector3(-0.3, 0.85, 0.0))   # the bench top
		var t = pl.interact_target()
		check(t == lv.workbench, "A at the basement workbench (%s)" % [t])
		t.use(pl)
		check(inv.is_open() and inv.at_bench, "it opens the inventory as a workbench")
		check(inv._can_work_on(gun.mods.handguard) and inv._fits_slot(_mod_t(gun, "handguard"), InvItem.create("handguard_m4_mlok")), "here the handguard comes off")
		var r: Dictionary = inv._install(gun, gun, "handguard", InvItem.create("handguard_m4_mlok"))
		check(r.ok and gun.mods.handguard.def.id == "handguard_m4_mlok" and inv.busy == 0.0, "M-LOK handguard on at the bench")
		inv.close()
		inv.open(null)
		check(not inv.at_bench, "walk away and it's field rules again")
		# A field swap on a mission takes time.
		P.mission = {type = "suburban_house", seed = 1, reward = 0}
		inv._install(gun, gun, "upper_rail", InvItem.create("holo"))
		check(is_equal_approx(inv.busy, 3.0), "on a mission an optic swap takes 3 s")
		pl.perks.owned.append("fast_hands")
		inv.busy = 0.0
		inv._did_work(gun.mods.values()[0])
		check(is_equal_approx(inv.busy, 1.5), "half that with the Fast Hands perk (%.1f s)" % inv.busy)
		pl.perks.owned.clear()
		inv.busy = 3.0
		inv.close()
		check(inv.is_open(), "you can't close the inventory mid-swap")
		t0 = f
		phase = "busy"
	if phase == "busy" and f == t0 + 200:
		check(inv.busy == 0.0, "done after 3 s")
		inv.close()
		check(not inv.is_open(), "then it closes")
		P.mission = {}
		P.current = null
		# Test levels: no rules.
		inv.open(null)
		check(inv._can_work_on(gun.mods.stock), "no character (test levels): any part, anywhere")
		inv.close()
		# Loot.
		var rng := RandomNumberGenerator.new()
		rng.seed = 99
		var counts := {}
		for i in 3000:
			var it: InvItem = WeaponDB.loot_part(rng)
			counts[it.def.id] = counts.get(it.def.id, 0) + 1
		# (Relative: the table grows with every gun's parts.)
		check(counts.get("supp_556", 0) < 60 and counts.get("handguard_m4_std", 0) > 6 * maxi(1, counts.get("supp_556", 0)),
			"parts loot: suppressor %d / 3000, ribbed handguard %d / 3000" % [counts.get("supp_556", 0), counts.get("handguard_m4_std", 0)])
		check(counts.size() == WeaponDB.LOOT_PARTS.size(), "every loot part turns up")
		var guns_ok := true
		for i in 40:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if not WeaponDB.stats(g).working:
				guns_ok = false
		check(guns_ok, "loot long guns are complete, working guns")
		check(load("res://scripts/character/npc.gd").PART_CHANCE > 0.0, "bodies can carry gun parts")
		lv.queue_free()
		phase = "house1"
		t0 = f
	if phase == "house1" and f == t0 + 2:
		lv = load("res://scenes/suburban_house.tscn").instantiate()
		lv.layout_seed = 2024
		root.add_child(lv)
		phase = "house1b"
		t0 = f
	if phase == "house1b" and f == t0 + 10:
		check(lv.caches.size() >= 1, "the house has %d supply cache(s)" % lv.caches.size())
		var ids := []
		for c in lv.caches:
			for e in c.grid.entries:
				ids.append(e.item.def.id)
		check(ids.size() >= 2, "with loot in: %s" % ", ".join(ids))
		var near := true
		for c in lv.caches:
			var best := 99.0
			for e in lv.enemies:
				best = minf(best, (e.post as Vector3).distance_to(c.global_position))
			# Beside the post, not on it (3-5 ft off, so the guard's body never covers the case).
			near = near and best < 1.8
		check(near, "beside where a hostile starts")
		cache_ids = ids
		lv.queue_free()
		phase = "house2"
		t0 = f
	if phase == "house2" and f == t0 + 2:
		lv = load("res://scenes/suburban_house.tscn").instantiate()
		lv.layout_seed = 2024
		root.add_child(lv)
		phase = "house2b"
		t0 = f
	if phase == "house2b" and f == t0 + 10:
		var ids := []
		for c in lv.caches:
			for e in c.grid.entries:
				ids.append(e.item.def.id)
		check(ids == cache_ids, "same layout, same caches")
		for fn in DirAccess.get_files_at(P.dir):
			DirAccess.remove_absolute(P.dir + fn)
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
