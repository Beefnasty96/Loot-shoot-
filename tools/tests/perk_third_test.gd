extends "res://tools/tests/perk_more_test.gd"
## The third batch of perks (Gunner, Duelist, Undertaker, four quirks, two Ironman perks),
## each tried where it works: guns and hostiles in a yard, a real 3v3 at the suburban
## house, the crew's prices and what becomes of them, and a real Zombies run.
## Run: godot --headless --fixed-fps 60 -s tools/tests/perk_third_test.gd

var P
var CrewT


func run() -> void:
	P = root.get_node("/root/Profiles")
	CrewT = load("res://scripts/save/crew.gd")
	P.dir = "user://test_characters_third/"
	DirAccess.make_dir_recursive_absolute(P.dir)
	for fn in DirAccess.get_files_at(P.dir):
		DirAccess.remove_absolute(P.dir + fn)
	await yard()
	hud = load("res://scripts/hud.gd").new()
	hud.player = p
	world.add_child(hud)
	v = p.vitals
	m = p.moves
	s = p.senses
	eq = p.character.equipment
	eq.equip(GearInstance.create("chest_rig" if GearDB.get_item("chest_rig") else "plate_carrier"))
	await ticks(3)
	var by := {}
	for id: String in PerkDB.PERKS:
		by[PerkDB.PERKS[id].tree] = int(by.get(PerkDB.PERKS[id].tree, 0)) + 1
	check(by.gunner == 15 and by.duelist == 15 and by.undertaker == 15, "three new trees of 15")
	await _gunner()
	await _gunner_hits()
	await _quirks_iron()
	world.free()
	_crew_money()
	await _duel()
	await _zombies()


func _gun(id: String) -> Object:
	var built: Dictionary = load("res://scripts/zombies/zombie_kit.gd").make_gun(id)
	var fa = _arm(built.item)
	for sp in built.spares:
		give(sp)
	return fa


func _gunner() -> void:
	var mp5 = _gun("mp5a4")
	await ticks(20)
	var r := await both("bullet_hose", func() -> float: return mp5._perk_kick())
	check(_near(r[0], 1.0) and _near(r[1], 0.85), "Bullet Hose: the MP5 kicks 15% less")
	mp5.mode = "auto"
	r = await both("lean_into_it", func() -> float:
		mp5._shots_in_burst = 7
		return mp5._perk_kick())
	check(_near(r[1], 0.6), "Lean Into It: the 7th round of a burst climbs 40% less")
	r = await both("lean_into_it", func() -> float:
		mp5._shots_in_burst = 4
		return mp5._perk_kick())
	check(_near(r[0], r[1]), "the 4th doesn't")
	r = await both("greased_bolt", func() -> float: return mp5.shot_interval())
	check(_near(r[0] / r[1], 1.15, 0.001), "Greased Bolt: a round every %.0f ms, not %.0f" % [r[1] * 1000.0, r[0] * 1000.0])
	r = await both("settle_down", func() -> float:
		mp5.bloom = 2.0
		mp5._process(0.1)
		return 2.0 - mp5.bloom)
	check(_ratio(r, 1.5), "Settle Down: the aim comes back half as fast again")
	var reload := func(fa) -> float:
		fa.reloading = false
		fa._dumped = false
		fa._start_reload()
		var t: float = fa._reload_len
		var was: bool = fa.reloading
		fa.stop_reload()
		return t if was else -1.0
	mp5.mag_count = 3
	r = await both("big_mags", reload.bind(mp5))
	check(r[0] > 0.0 and _ratio(r, 0.8), "Big Mags: a 30-round magazine in %.2f s, not %.2f" % [r[1], r[0]])
	own("keep_it_coming")
	var slow: float = reload.call(mp5)
	var e = foe(Vector3(0, 0, -8))
	m.on_kill(e)
	var quick: float = reload.call(mp5)
	check(_near(slow / quick, 1.4), "Keep It Coming: after a kill, %.2f s, not %.2f" % [quick, slow])
	m._process(5.5)
	check(_near(reload.call(mp5), slow), "for five seconds")
	own("keep_it_coming", false)
	r = await both("pack_rat", reload.bind(mp5))
	check(_near(r[1] / r[0], 1.0 / 0.9), "Pack Rat: reloads a tenth slower")
	r = await both("pack_rat", func() -> float: return p.free_kg())
	check(_near(r[1] - r[0], 20.0 * 0.4536), "and 20 lb don't count")
	# Room Broom, Big Bore.
	r = await both("room_broom", func() -> float: return m.hit_mult({distance = 5.0}, e))
	check(_ratio(r, 1.2), "Room Broom: 20% more from a submachine gun close in")
	r = await both("room_broom", func() -> float: return m.hit_mult({distance = 12.0}, e))
	check(_ratio(r, 1.0), "not from 40 feet")
	r = await both("big_bore", func() -> float: return m.hit_mult({ammo = AmmoDB.all_for(".308 Win")[0], distance = 30.0}, e))
	check(_ratio(r, 1.15), "Big Bore: .308 hits 15% harder")
	r = await both("big_bore", func() -> float: return m.hit_mult({ammo = AmmoDB.all_for("5.56 NATO")[0], distance = 30.0}, e))
	check(_ratio(r, 1.0), "5.56 doesn't")
	for cal: String in PerkDB.BIG_BORES:
		if AmmoDB.all_for(cal).is_empty():
			check(false, "no such caliber: " + cal)
	# Quick Shoulder: how far up the gun is after a tenth of a second.
	r = await both("quick_shoulder", func() -> float:
		p.aiming = false
		await seconds(1.0)
		press("aim", true)
		await ticks(5)
		var a: float = p.primary_fa.viewmodel._aim if "_aim" in p.primary_fa.viewmodel else -1.0
		press("aim", false)
		return a)
	check(r[1] > r[0] * 1.05, "Quick Shoulder: the gun's further up after the same time (%.2f, not %.2f)" % [r[1], r[0]])
	# One for the Road.
	var mags := func() -> int:
		var n := 0
		for g in eq.grids(true):
			for it in g.entries:
				n += 1 if it.item.def.is_mag() else 0
		return n
	check(m.spare_mag() == null, "no One for the Road, no free magazine")
	own("one_for_the_road")
	eq.equip(GearInstance.create("backpack"))
	var before: int = mags.call()
	var got = m.spare_mag()
	check(got != null and got.mag_count == got.def.mag_capacity and mags.call() == before + 1, "One for the Road: a full %s in your rig" % (got.def.display_name if got else "?"))
	var pump = _gun("m500")
	await ticks(20)
	got = m.spare_mag()
	check(got != null and not got.def.is_mag(), "loose shells for a pump")
	own("one_for_the_road", false)
	# Choked Up: pellets on target, by how far they fly from the line.
	var spread := func() -> float:
		var dirs := []
		var bal = root.get_node("/root/Ballistics")
		p.aiming = true
		seed(5)
		var n0: int = bal.bullets.size() if "bullets" in bal else -1
		for i in 12:
			pump.chambered = AmmoDB.get_ammo("12_1_00buck")
			pump.spent = false
			pump.hammer_down = false
			pump.slide_locked = false
			_shot(pump, 1.0)
			if n0 >= 0:
				var mean := Vector3.ZERO
				var mine: Array = bal.bullets.slice(-9)
				for b in mine:
					mean += b.vel.normalized() if "vel" in b else b.velocity.normalized()
				mean = mean.normalized()
				for b in mine:
					dirs.append((b.vel if "vel" in b else b.velocity).normalized().angle_to(mean))
		var t := 0.0
		for d in dirs:
			t += d
		return t / maxf(1.0, dirs.size())
	r = await both("choked_up", spread)
	check(r[0] > 0.0 and absf(r[1] / r[0] - 0.75) < 0.12, "Choked Up: the pattern's a quarter tighter (%.2f of it)" % (r[1] / maxf(r[0], 0.00001)))
	p.aiming = false
	e.queue_free()


func _gunner_hits() -> void:
	_arm(InvItem.rifle(AmmoDB.get_ammo("556_1_m193"), 30))
	await seconds(2.0)                       # (the buckshot from Choked Up is still flying)
	var e = foe(Vector3(0, 0, -4))
	await ticks(5)
	own("plate_ringer")
	_hit_foe(e, "thorax", 1.0, {result = "plate", armor = {}})
	check(e.stunned >= 1.0, "Plate Ringer: his plate stops it, and he's stunned for a second")
	own("plate_ringer", false)
	_mend(e)
	_hit_foe(e, "thorax", 1.0, {result = "plate", armor = {}})
	check(e.stunned < 0.5, "without it he isn't")
	_mend(e)
	own("knock_em_back")
	var buck := AmmoDB.get_ammo("12_1_00buck")
	_hit_foe(e, "thorax", 2.0, {ammo = buck, distance = 9.0})
	check(e.knocked_t <= 0.0, "Knock 'Em Back: not from 30 feet")
	_hit_foe(e, "thorax", 2.0, {ammo = buck, distance = 3.0})
	check(e.knocked_t > 0.0, "from 10, he's on the floor")
	own("knock_em_back", false)
	_mend(e)
	# Curtain of Lead, Rock and Roll.
	var near := {position = e.global_position + Vector3(0.5, 1.0, 0), shooter = p.get_rid(), collider = world.get_child(0)}
	var err := func() -> float:
		e._on_impact(near)
		return e.aim_error_deg()
	var r := await both("curtain_of_lead", err)
	check(_ratio(r, 1.5), "Curtain of Lead: pinned down by you he aims half as badly again (%.1f deg, not %.1f)" % [r[1], r[0]])
	e._suppressed = 0.0
	m.rock_and_roll()
	check(e._suppressed == 0.0, "no Rock and Roll, nobody ducks")
	own("rock_and_roll")
	var fa = p.primary_fa
	fa.mode = "auto"
	fa.mag_count = 29
	fa._shots_in_burst = 0
	for i in 9:
		_shot(fa, 0.08, true)
	check(e._suppressed == 0.0, "nine rounds: not yet")
	_shot(fa, 0.08, true)
	check(e._suppressed > 0.0, "Rock and Roll: the tenth, and his head's down")
	own("rock_and_roll", false)
	fa.mode = "semi"
	e.queue_free()


func _quirks_iron() -> void:
	var pk = p.perks
	var e = foe(Vector3(0, 0, -6))
	own("hothead")
	check(_near(m.hit_mult({distance = 9.0}, e), 1.0), "Hothead: nothing till you're hit")
	_hit("thorax", 2.0)
	check(_near(m.hit_mult({distance = 9.0}, e), 1.3), "then your rounds do 30% more")
	m._process(5.5)
	check(_near(m.hit_mult({distance = 9.0}, e), 1.0), "for five seconds")
	own("hothead", false)
	heal()
	var took := func() -> float:
		heal()
		var a: float = v.damage.hp.thorax
		_hit("thorax", 10.0)
		return a - v.damage.hp.thorax
	pk.extracts = 12
	var r := await both("hard_to_kill", took)
	check(_ratio(r, 0.88), "Hard to Kill: 12 times out alive, 12%% less damage (%.1f, not %.1f)" % [r[1], r[0]])
	pk.extracts = 60
	r = await both("hard_to_kill", took)
	check(_ratio(r, 0.8), "20% at the most")
	pk.extracts = 0
	heal()
	only(["mercenary"])
	check(P.perk_pay(1000, pk, {}, eq) == 1250 and _near(pk.xp_mult(), 0.85), "Mercenary: a quarter more money, 15% less XP")
	only(["bookworm"])
	check(P.perk_pay(1000, pk, {}, eq) == 800 and _near(pk.xp_mult(), 1.2), "Bookworm: the other way round")
	only(["showman"])
	check(P.perk_pay(1000, pk, {duel = "easy"}, eq) == 1150 and P.perk_pay(1000, pk, {}, eq) == 1000, "Showman: duels pay 15% more, jobs the same")
	only(["double_or_nothing"])
	check(pk.bonus_mult(true) == 2.0 and pk.bonus_mult(false) == 1.0, "Double or Nothing: bonuses double in a duel")
	only(["double_or_nothing", "legend"])
	check(pk.bonus_mult(true) == 3.0 and pk.bonus_mult(false) == 1.5, "Legend: half as much again anywhere")
	only([])
	e.queue_free()


func _member(nm: String) -> Dictionary:
	return {id = nm.to_lower(), seed = hash(nm), name = nm, shoot = 2, fit = 2, tactics = 1, gun = 3, armour = 0, points = 0, wins = 0, kills = 0, going = true}


var prof


func _crew_money() -> void:
	prof = P.create("Boss", Appearance.new(), false)
	P.current = prof
	prof.perks.owned.assign(["talent_scout"])
	P.roll_offers(prof)
	var pro: Dictionary = prof.hires[2]
	check(prof.hires.size() == 3 and pro.shoot >= 4 and pro.tactics == 2 and pro.gun >= 4, "Talent Scout: one of the three's a pro (%s, $%d)" % [CrewT.line(pro), CrewT.price(prof, pro)])
	var full: int = CrewT.price(prof, pro)
	prof.perks.owned.assign(["good_terms"])
	check(absi(CrewT.price(prof, pro) - roundi(full * 0.75)) <= 10, "Good Terms: he asks $%d, not $%d" % [CrewT.price(prof, pro), full])
	prof.money = CrewT.price(prof, pro)
	check(CrewT.hire(prof, pro) and prof.money == 0, "and that's what you pay")
	var c := _member("Mike")
	prof.perks.owned.assign(["fast_learners"])
	check(CrewT.upgrade_price(prof, c, "shoot") == 450 and CrewT.cost(c, "shoot") == 600, "Fast Learners: $450 for what was $600")
	c.points = 1
	prof.money = 450
	check(CrewT.upgrade(prof, c, "shoot") and prof.money == 0 and c.shoot == 3, "and that's what you pay")
	prof.perks.owned.assign([])
	check(CrewT.room(prof) == 4, "four on the books")
	prof.perks.owned.assign(["deep_bench"])
	prof.crew = [_member("A"), _member("B"), _member("C"), _member("D")]
	prof.hires = [_member("E"), _member("F"), _member("G")]
	prof.money = 99999
	check(CrewT.hire(prof, prof.hires[0]) and CrewT.hire(prof, prof.hires[0]) and not CrewT.hire(prof, prof.hires[0]) and prof.crew.size() == 6, "Deep Bench: six, and no more")
	var ls = load("res://scripts/ui/laptop_screen.gd").new()
	root.add_child(ls)
	ls.visible = true
	ls.tab = "crew"
	ls._fill()
	check(ls.find_children("Crew_*", "Button", true, false).size() == 6, "all six on the laptop")
	ls.free()


func _level(mission: Dictionary):
	P.mission = mission
	var lv = load(MapTypes.get_type(String(mission.type)).scene).instantiate()
	root.add_child(lv)
	current_scene = lv
	var n := 0
	while not lv.is_loaded and n < 2500:
		n += 1
		await physics_frame
	p = lv.player
	v = p.vitals
	m = p.moves
	s = p.senses
	eq = p.character.equipment
	return lv


func _duel() -> void:
	prof.crew = [_member("Mike"), _member("Dana")]
	prof.perks.owned.assign(["company_vests", "first_aid_class", "sixth_sense", "overwatch", "rattled", "grudge_match", "last_man"])
	var lv = await _level({type = "suburban_house", seed = 55, reward = 1000, duel = "hard", size = 3, faction = Faction.MERCS, leader_gun = "akm", bonus = "", night = false, crew = CrewT.going(prof, 3).duplicate(true)})
	check(lv.crew.size() == 2 and lv.enemies.size() == 3, "a 3v3")
	for e in lv.enemies + lv.crew:
		sleep(e)
	var mike = lv.crew[0]
	check(Armor.plates_of(mike.model.equipment).front != null and int(prof.crew[0].armour) == 0, "Company Vests: Mike owns no armor, and he's wearing plates")
	check(mike.patch_more == 2, "First Aid Class: two more dressings each")
	var e = lv.enemies[0]
	# Sixth Sense.
	for o in lv.enemies:
		o.global_position = p.global_position + Vector3(0, 30, 40)
	s._warn()
	check(s.alert == "", "nobody near: nothing")
	e.global_position = p.global_position + Vector3(6, 0, 0)
	s._warn()
	check(s.alert.contains("20 ft"), "Sixth Sense: '%s'" % s.alert)
	# Overwatch.
	s.marks.clear()
	mike.target = e
	mike.can_see_target = false
	s._warn()
	check(s.marks.is_empty(), "Mike sees nobody: nobody's marked")
	mike.can_see_target = true
	s._warn()
	check(s.marks.has(e), "Overwatch: Mike sees him, so you do")
	# Rattled.
	e.target = p
	_hit_foe(e, "arm_l", 1.0)
	check(e.stunned >= 1.5, "Rattled: the first hit, and he can't shoot back")
	e.stunned = 0.0
	_hit_foe(e, "arm_l", 1.0)
	check(e.stunned < 1.5, "only the first")
	# Grudge Match, Last Man Standing.
	check(_near(m.hit_mult({distance = 9.0}, e), 1.0) and not m.last_man(), "both your people up: no grudge, and you're not alone")
	lv.crew[1].die()
	check(_near(m.hit_mult({distance = 9.0}, e), 1.25) and not m.last_man(), "Grudge Match: Dana's down, 25% more")
	mike.die()
	check(m.last_man(), "Mike too: you're the last man standing")
	var took := func() -> float:
		v.damage.reset()
		var a: float = v.damage.hp.thorax
		_hit("thorax", 10.0)
		return a - v.damage.hp.thorax
	var with_it: float = took.call()
	own("last_man", false)
	var without: float = took.call()
	check(_near(with_it / without, 0.7), "Last Man Standing: hits do 30%% less (%.1f, not %.1f)" % [with_it, without])
	# What becomes of them.
	prof.perks.owned.assign(["no_man_left"])
	var line: String = CrewT.settle(prof, lv, true, "hard")
	check(prof.crew.size() == 1 and line.contains("pulled through") and line.contains("didn't make it"), "No Man Left Behind: one of the two lives (%s)" % line.strip_edges().replace("\n", " / "))
	prof.crew = [_member("Mike"), _member("Dana")]
	check(not CrewT.settle(prof, lv, false, "hard").contains("pulled through") and prof.crew.is_empty(), "not if you lose")
	mike.dead = false
	prof.crew = [_member("Mike")]
	prof.perks.owned.assign(["good_teacher"])
	CrewT.settle(prof, lv, true, "hard")
	check(int(prof.crew[0].points) == 2, "Good Teacher: two points for coming home, not one")
	lv.free()
	await ticks(3)


func _zombies() -> void:
	var all: Array = PerkDB.in_tree("undertaker")
	prof.perks.owned.assign(all)
	var ZK = load("res://scripts/zombies/zombie_kit.gd")
	var job := {type = "suburban_house", seed = 4, zombies = true, reward = 0, faction = Faction.MERCS, night = false}
	var lv = await _level(job)
	var zr = lv.zombie_run
	check(zr != null and zr.points == 1000, "Pocket Change: 1,000 points to start")
	check(ZK.held(p, "m500") != null and ZK.held(p, "m1911") != null, "Trunk Gun: the Mossberg as well as the 1911")
	check(v.last_stand and zr.perks.has("last_stand") and zr.last_stands == 0, "Spare Coffin: Last Stand, not counted against the machine")
	check(_near(zr.claw_mult(), 0.8), "Leather Jacket: claws do a fifth less")
	check(zr.box_cost() == 650 and zr.machine_cost("upgrade") == 4000 and zr.machine_cost("thick_hide") == 2000, "High Roller and Regular Customer: the box 650, the bench 4,000, Thick Hide 2,000")
	check(zr.box == null or zr.box.prompt().contains("650"), "the box says so")
	zr.points = 2000
	check(zr.buy_perk("thick_hide", p) and zr.points == 0, "and that's what you pay")
	# Boards.
	var b = zr.barricades[0]
	b.tear()
	b.tear()
	check(b.prompt().contains("+20"), "Good Carpenter: '%s'" % b.prompt())
	b.use(p)
	check(zr.points == 20, "20 points a board")
	b._repair_ms = Time.get_ticks_msec() - 300
	b.use(p)
	check(b.boards == b.max_boards, "and the next after 0.3 s")
	# Long Party, Quick Mend.
	zr.collect("double_points")
	check(_near(zr.double_t, 45.0), "Long Party: 45 seconds")
	zr.double_t = 0.0
	v.damage.apply("thorax", 20.0)
	zr._hurt_t = 3.2
	var hp: float = v.damage.hp.thorax
	zr._regen(0.5)
	check(v.damage.hp.thorax > hp, "Quick Mend: mending after three seconds")
	# The dead.
	zr.phase = "round"
	zr.round_no = 1
	zr.to_spawn = 0
	var put := func(at: Vector3):
		var z = zr.spawn(at)
		z.set_physics_process(false)
		return z
	var z = put.call(p.global_position + Vector3(0, 0, -3))
	check(_near(zr.damage_mult({weapon = "blade"}, z), 3.0), "Bayonet Drill: the knife does three times the damage")
	own("volatile", false)
	zr.points = 0
	z.killed_by = "head"
	z.die()
	check(zr.points == 150, "Bounty: 150 for a headshot")
	# Volatile.
	own("volatile")
	var far = put.call(p.global_position + Vector3(0, 0, -9))
	var a = put.call(p.global_position + Vector3(0, 0, -3))
	var c = put.call(p.global_position + Vector3(1.0, 0, -3.5))
	a.killed_by = "head"
	a.dead = true
	zr.burst(a)
	check(c.dead and not far.dead, "Volatile: the one beside it goes too, the one 20 feet off doesn't")
	a.dead = false
	var went := 0
	for i in 600:
		went += 1 if zr.rng.randf() < zr.VOLATILE_CHANCE else 0
	check(went > 60 and went < 140, "about one in six (%d of 600)" % went)
	# Going down: Last Stand first, then Last Rites, then that's it.
	var d1 = put.call(p.global_position + Vector3(2, 0, -5))
	check(v._not_today("thorax") and not v.last_stand and not m.rites_used, "down once: Last Stand")
	await ticks(3)
	check(not d1.dead, "the dead are still up")
	check(v._not_today("thorax") and m.rites_used, "down again: Last Rites")
	await ticks(3)
	check(d1.dead and far.dead, "every one of them drops")
	check(not v._not_today("thorax"), "and there's no third time")
	# Paid in Full.
	zr.rounds_done = 5
	check(zr.pay_now(false) == P.zombies_pay(5, true), "Paid in Full: going down pays $%d" % zr.pay_now(false))
	var cash: int = prof.money
	P.zombies_end(p, false)
	check(prof.money - cash == P.zombies_pay(5, true) and not P.notice.contains("half"), "and that's what you get")
	lv.free()
	P.mission = {}
	await ticks(3)
	# The same run with none of it.
	prof.perks.owned.assign([])
	lv = await _level(job)
	zr = lv.zombie_run
	check(zr.points == 500 and ZK.held(p, "m500") == null and not v.last_stand and zr.box_cost() == 950 and zr.repair_points() == 10 and _near(zr.claw_mult(), 1.0) and zr.machine_cost("upgrade") == 5000,
		"without the perks a run's as it was")
	lv.free()
	P.mission = {}
	await ticks(3)
