extends SceneTree
## The Scavenger perks past tier 1, Fuse Box, Blood Bank and the Ironman perks, through the
## real thing: characters, the cabin, the laptop, missions, dying and coming home.
## Run: godot --headless --fixed-fps 60 -s tools/tests/perk_jobs_test.gd

var fails := 0
var P
var L


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	await process_frame
	for path in ["res://scenes/stash_house.tscn", "res://scenes/suburban_house.tscn", "res://scenes/main_menu.tscn", "res://scenes/strip_mall.tscn"]:
		load(path)
	P = root.get_node("/root/Profiles")
	L = root.get_node("/root/Loader")
	P.dir = "user://test_perk_jobs/"
	DirAccess.make_dir_recursive_absolute(P.dir)
	for fn in DirAccess.get_files_at(P.dir):
		DirAccess.remove_absolute(P.dir + fn)
	await _money()
	await _ironman()
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)


func ticks(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame


## Wait for a scene to be up (its script's file name).
func scene(script_name: String):
	for i in 60 * 120:
		await process_frame
		var s = current_scene
		if s and not L.active and s.get_script() and String(s.get_script().resource_path).ends_with(script_name):
			await ticks(3)
			return s
	check(false, "waited for " + script_name)
	return null


func has_item(gr, id: String) -> bool:
	return gr.entries.any(func(e): return e.item.def.id == id)


func in_stash(home, id: String) -> bool:
	return home.containers.any(func(c): return has_item(c.grid, id))


func job(home, offer: Dictionary) -> void:
	P.current.offers = [offer]
	P.start_mission(offer, home.player)


func _money() -> void:
	var p: Profile = P.create("Scavenger", Appearance.new(), false, true)
	check(p.money == 5000 and p.perks.has("trust_fund"), "Trust Fund: starts with $5,000")
	p.perks.xp = Perks.xp_for(40)
	p.perks.owned.append_array(["secure_pouch", "case_the_joint", "headhunter", "truck_bed", "insurance", "double_down", "jackpot", "fuse_box", "blood_bank", "war_stories"])
	P.play(p)
	var home = await scene("stash_house.gd")
	check(p.offers.size() == 3, "three jobs")
	# Fourth Option, bought at the laptop's perk screen.
	p.perks.owned.append("fourth_option")
	P.perks_changed()
	check(p.offers.size() == 4, "Fourth Option: a fourth as soon as you buy it")
	P.roll_offers(p)
	check(p.offers.size() == 4, "and from then on")
	# Case the Joint.
	home.laptop_screen.open(home.player)
	var jobs: Array = home.laptop_screen.find_children("Mission_*", "Button", true, false)
	# (Counted by what they are: "5 to 14 gangsters".)
	var crowds := Faction.ALL.map(func(x): return String(Faction.info(x).count).to_lower())
	check(jobs.size() == 4 and jobs.all(func(b): return crowds.any(func(c): return b.text.contains(c)) and b.text.contains("their leader carries")), "Case the Joint: '%s'" % jobs[0].text.get_slice("\n", 1).strip_edges())
	# Insurance.
	var ins: Button = home.laptop_screen.find_child("Insurance", true, false)
	check(ins != null and ins.text.contains("OFF"), "Insurance: '%s'" % (ins.text if ins else ""))
	ins.pressed.emit()
	await process_frame
	ins = home.laptop_screen.find_child("Insurance", true, false)
	check(p.insure and ins.text.contains("ON"), "switched on")
	home.laptop_screen.close()
	# Blood Bank.
	check(has_item(home.containers[3].grid, "blood_bag"), "Blood Bank: a pint in the footlocker")
	# Truck Bed.
	check(home.truck_bed != null and home.truck_bed.global_position.distance_to(home.truck.global_position) < 4.0, "Truck Bed: at the back of the truck")
	home._hud.open_inventory(home.truck_bed)
	home.truck_bed.grid.auto_place(InvItem.create("gold"))
	home._hud.inventory.close()
	check(P.load_profile(p.id).truck_bed.items.size() == 1, "what you put in it is saved")
	# Off to a house, insured, with gold in the pouch.
	var pl = home.player
	var eq: Equipment = pl.character.equipment
	eq.pouch.place(InvItem.create("docs"), Vector2i.ZERO)
	eq.arm(InvItem.rifle(AmmoDB.get_ammo("556_1_m193"), 30))
	eq.equip(GearInstance.create("backpack"))
	eq.store(InvItem.create("ifak"))
	eq.store(InvItem.create("medkit"))
	var worth: int = P.premium(pl)
	check(worth > 50, "covering what you've got on costs $%d" % worth)
	job(home, {type = "suburban_house", seed = 4321, reward = 400, leader_gun = "thompson", bonus = ""})
	check(p.money == 5000 - worth and p.insured, "paid as you leave")
	var lv = await scene("suburban_house.gd")
	await _building(lv)
	# Killed.
	var things: int = P._loose_items(lv.player.character.equipment).size()
	lv.truck_bed.grid.auto_place(InvItem.create("gpu"))
	lv.truck_bed.closed_up()
	lv.player.vitals._die("test")
	check(p.claims.size() == ceili(things / 2.0), "killed: half of your %d things are on the claim (%d)" % [things, p.claims.size()])
	check(not p.insured and P.notice.contains("insured"), "and you're told so")
	check(p.perks.streak == 0, "the streak's over")
	P.after_death()
	home = await scene("stash_house.gd")
	eq = home.player.character.equipment
	check(eq.get_weapon("primary") == null and eq.get_slot("back") == null, "home in plain clothes")
	check(eq.pouch != null and has_item(eq.pouch, "docs"), "Secure Pouch: what was in it still is")
	check(has_item(home.truck_bed.grid, "gold") and has_item(home.truck_bed.grid, "gpu"), "Truck Bed: so is what you loaded")
	check(p.deliveries.is_empty() and p.claims.size() > 0, "the insurance pays after the next one")
	# The next one: cleared, then doubled down.
	eq.arm(InvItem.pistol(AmmoDB.get_ammo("45_1_fmj230"), 7, true))
	for want in [["torso_outer", "blazer"], ["legs", "dress_pants"], ["feet", "dress_shoes"]]:
		eq.equip(GearInstance.create(want[1]))
	p.perks.owned.append("sunday_best")
	p.insure = false
	var money0: int = p.money
	job(home, {type = "suburban_house", seed = 77, reward = 400, leader_gun = "akm", bonus = ""})
	check(p.money == money0, "insurance off: nothing to pay")
	lv = await scene("suburban_house.gd")
	pl = lv.player
	var first: int = lv.enemies.size()
	check(not lv.extract_point.can_stay(pl), "Double Down: not before it's clear")
	for e in lv.enemies:
		e.die()
	await ticks(30)
	check(lv.extract_point.can_stay(pl) and lv.extract_point.prompt().contains("hold A"), "then: '%s'" % lv.extract_point.prompt())
	Input.action_press("interact")
	lv.extract_point.use(pl)
	await ticks(70)
	Input.action_release("interact")
	check(lv.reinforced and lv.enemies.size() >= first + 3 and not lv.cleared(), "hold A: %d more" % (lv.enemies.size() - first))
	check(P.on_mission() and not lv.extract_point.ready_to_go(), "you're not going anywhere yet")
	var near := INF
	for i in range(first, lv.enemies.size()):
		near = minf(near, lv.enemies[i].global_position.distance_to(pl.global_position))
	check(near > 5.0, "they don't turn up on top of you (nearest %.0f ft)" % (near * 3.28))
	# They come for you.
	var far0 := 0.0
	for i in range(first, lv.enemies.size()):
		far0 += lv.enemies[i].global_position.distance_to(pl.global_position)
	pl.vitals.set_process(false)
	await ticks(240)
	var far1 := 0.0
	for i in range(first, lv.enemies.size()):
		far1 += lv.enemies[i].global_position.distance_to(pl.global_position)
	check(far1 < far0 * 0.95, "they come looking (%.0f ft between you on average, then %.0f)" % [far0 / (lv.enemies.size() - first) * 3.28, far1 / (lv.enemies.size() - first) * 3.28])
	pl.vitals.damage.reset()
	pl.vitals.dead = false
	pl.vitals.close_call = false
	var leaders := 0
	for e in lv.enemies:
		if e.rank == "leader":
			leaders += 1
		if not e.dead:
			e.die()
	await ticks(30)
	check(lv.extract_point.ready_to_go() and not lv.extract_point.can_stay(pl), "all down: out, and only one second wave")
	var n: int = lv.enemies.size()
	money0 = p.money
	var xp0: int = p.perks.xp
	var due: int = P.mission_xp(pl).total
	lv.extract_point.use(pl)
	home = await scene("stash_house.gd")
	var pay := roundi((400 + n * P.PER_KILL + leaders * 300) * 2 * 1.15)
	check(p.money - money0 == pay, "Headhunter $300 a leader (%d), Double Down x2, Sunday Best +15%%: $%d (%d)" % [leaders, pay, p.money - money0])
	check(p.perks.xp - xp0 == roundi(due * 0.75), "Trust Fund: %d XP, not %d" % [p.perks.xp - xp0, due])
	check(p.perks.streak == 1, "one extraction in a row")
	check(p.claims.is_empty() and p.deliveries.is_empty(), "the insurance has paid")
	var got := 0
	for c in home.containers:
		got += c.grid.entries.size()
	check(got >= ceili(things / 2.0), "%d things in the stash" % got)
	# Under the Counter.
	p.perks.owned.append("under_the_counter")
	P.store_player(home.player)
	P.travel("res://scenes/strip_mall.tscn", "the strip mall", home.player)
	var mall = await scene("strip_mall.gd")
	var held: Array = mall.counter.grid.entries.filter(func(e): return e.item.get_meta("held", false))
	check(held.size() == 1, "Under the Counter: he's kept back a %s" % (held[0].item.def.display_name if held.size() else "nothing"))
	mall.save_shops()
	check(p.shops.pawn.held and JSON.stringify(p.shops.pawn).contains("\"held\":true"), "it's there until it's sold or the next job")
	P.travel("res://scenes/stash_house.tscn", "home", mall.player)
	await scene("stash_house.gd")


## What perks put in a building.
func _building(lv) -> void:
	var pl = lv.player
	var gun := ""
	for e in lv.enemies:
		if e.rank == "leader":
			gun = e.weapon_item.def.id
			check(e.model.equipment.grids(true).any(func(g): return has_item(g, "cash")), "Headhunter: the leader has cash on him")
	check(gun == "thompson", "Case the Joint: the leader carries what the board said (%s)" % gun)
	var r: Array = P.HOSTILES.suburban_house
	check(lv.enemies.size() >= r[0] and lv.enemies.size() <= r[1], "and there are as many as it said (%d: %d to %d)" % [lv.enemies.size(), r[0], r[1]])
	check(lv.jackpot != null and lv.jackpot.grid.entries.size() >= 2, "Jackpot: a locker with %s in it" % [lv.jackpot.grid.entries.map(func(e): return e.item.def.id)])
	check(lv.truck_bed != null and has_item(lv.truck_bed.grid, "gold"), "Truck Bed: here too, with the gold in it")
	check(lv.truck_bed.truck != null and lv.truck_bed.global_position.distance_to(pl.global_position) < 16.0, "parked %.0f ft away" % (lv.truck_bed.global_position.distance_to(pl.global_position) * 3.28))
	check(lv.breaker != null, "Fuse Box: a breaker panel")
	if lv.breaker == null:
		return
	var lit := func() -> int:
		var n := 0
		for l in lv.find_children("*", "OmniLight3D", true, false):
			if l.visible and l.light_energy > 0.0 and lv.is_indoor_point(l.global_position):
				n += 1
		return n
	var before: int = lit.call()
	pl.global_position = lv.breaker.global_position + lv.breaker.global_transform.basis.z * 0.8 - Vector3(0, 1.42, 0)
	await ticks(3)
	check(lv.breaker.prompt() == "A: throw the main breaker", "'%s'" % lv.breaker.prompt())
	lv.breaker.use(pl)
	await ticks(3)
	check(before > 0 and lit.call() == 0, "and the place goes dark (%d lights, then %d)" % [before, lit.call()])
	await ticks(120)
	check(lit.call() == 0, "and stays dark")


func _ironman() -> void:
	var p: Profile = P.create("Last Man", Appearance.new(), true)
	p.perks.owned.append_array(["last_will", "name_on_the_wall", "scar_tissue"])
	p.perks.xp = Perks.xp_for(8)
	p.stats.missions = 5
	check(p.perks.ironman and Profile.from_dict(p.to_dict()).perks.ironman, "an Ironman's perks know it")
	P.play(p)
	var home = await scene("stash_house.gd")
	home.containers[0].add(InvItem.create("painkillers"))
	home.containers[0].add(InvItem.create("scope_mildot"))
	job(home, {type = "suburban_house", seed = 9, reward = 400, leader_gun = "mp5", bonus = ""})
	var lv = await scene("suburban_house.gd")
	# Nearly dies, gets out: a scar.
	for e in lv.enemies:
		e.die()
	lv.player.vitals.damage.blood_ml = lv.player.vitals.damage.blood_max * 0.67
	lv.player.vitals.damage.wounds.append({zone = "arm_l", rate = 0.0, heavy = false, lost = 0.0})
	await ticks(30)
	lv.extract_point.use(lv.player)
	home = await scene("stash_house.gd")
	check(p.perks.scars == 1 and home.player.character._scars != null, "Scar Tissue: nearly died, got out, and it shows")
	job(home, {type = "suburban_house", seed = 10, reward = 400, leader_gun = "mp5", bonus = ""})
	lv = await scene("suburban_house.gd")
	lv.player.vitals._die("test")
	P.after_death()
	await scene("main_menu.gd")
	check(P.estate().plaques.size() == 1 and P.estate().plaques[0].name == "Last Man" and int(P.estate().plaques[0].level) >= 8, "Name on the Wall: remembered")
	var want: String = P.estate().will.get("id", "")
	check(want == "scope_mildot", "Last Will: the best thing in the stash (%s)" % want)
	var next: Profile = P.create("Next Man", Appearance.new(), false)
	check(next.money == 100 and next.deliveries.size() == 1 and P.estate().will.is_empty(), "the next character starts with $100 and it's theirs")
	P.play(next)
	home = await scene("stash_house.gd")
	check(in_stash(home, "scope_mildot") and next.deliveries.is_empty(), "waiting in the stash")
	var plaque = home.find_child("Plaque0", true, false)
	check(plaque != null and plaque.text.contains("Last Man"), "and there's a plaque: '%s'" % (plaque.text.replace("\n", ", ") if plaque else ""))
	check(P.create("One more", Appearance.new(), false).deliveries.is_empty(), "only the once")
