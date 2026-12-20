extends SceneTree
## Enemy ranks: thugs, regulars and veterans from the level's mix, a leader promoted once
## everyone's spawned; each rank's stats (the player's four) and what they change -
## aim, reactions, noticing you, speed, armour, running out of breath - and the rank
## shown when you search the body.
## (No Enemy/Player class names here: they depend on autoloads.)
## Run: godot --headless --fixed-fps 60 -s tools/tests/enemy_rank_test.gd

var f := 0
var rs
var p
var fails := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shoot_house.tscn").instantiate()
	root.add_child(rs)


func _plate_ids(e) -> Array:
	var out := []
	var c: GearInstance = e.model.equipment.worn.get("vest")
	if c and c.item.id.begins_with("plate_carrier"):
		for g: InvGrid in c.grids:
			for en: Dictionary in g.entries:
				if (en.item as InvItem).def.is_plate():      # (pouches can hold other things: a leader's C4)
					out.append((en.item as InvItem).def.id)
	return out


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		# ---- the tables
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var n := {thug = 0, regular = 0, veteran = 0}
		for i in 3000:
			n[EnemyRank.pick(rng)] += 1
		check(absf(n.thug / 3000.0 - 0.3) < 0.04 and absf(n.regular / 3000.0 - 0.5) < 0.04 and absf(n.veteran / 3000.0 - 0.2) < 0.04,
			"the usual mix: 30%% thugs, 50%% regulars, 20%% veterans (%s)" % n)
		check(EnemyRank.pick(rng, {veteran = 1}) == "veteran", "a faction's own mix is used (all veterans)")
		var ok := true
		for r: String in EnemyRank.RANKS:
			var range_v: Vector2 = EnemyRank.info(r).levels
			for i in 20:
				var s := EnemyRank.roll_skills(r, rng)
				for st: String in Skills.STATS:
					ok = ok and s.level[st] >= range_v.x and s.level[st] <= range_v.y
		check(ok, "each rank's stats land in its range")
		var th := EnemyRank.info("thug")
		var ld := EnemyRank.info("leader")
		check(ld.aim < EnemyRank.info("veteran").aim and EnemyRank.info("veteran").aim < EnemyRank.info("regular").aim and EnemyRank.info("regular").aim < th.aim,
			"aim: leader > veteran > regular > thug")
		check(ld.react < th.react and ld.notice > th.notice and ld.armor > th.armor, "leaders react faster, notice you sooner, wear more armour")
	if f == 300:
		check(rs.is_loaded, "the shoot house is loaded")
		p = rs.player
		var ranks := {}
		for e in rs.enemies:
			ranks[e.rank] = int(ranks.get(e.rank, 0)) + 1
		print("ranks: ", ranks)
		check(int(ranks.get("leader", 0)) == 1, "one leader among %d hostiles" % rs.enemies.size())
		var leader = rs.enemies.filter(func(e): return e.rank == "leader")[0]
		check(leader.weapon == "gun", "the leader has a gun")
		var plates: Array = _plate_ids(leader)
		check(plates.size() >= 1 and plates.all(func(id): return id in ["plate_iiip", "plate_iv", "plate_iiia", "plate_iii"]) and (plates[0] in ["plate_iiip", "plate_iv"]),
			"and good plates (%s)" % [plates])
		check(leader.skills.lvl("marksmanship") >= 32 and leader.title == "Hostile - Leader", "high stats, and his body says Leader when searched")
		var all_titled := true
		for e in rs.enemies:
			all_titled = all_titled and e.title == "Hostile - %s" % EnemyRank.info(e.rank).name
		check(all_titled, "every body says its rank")
		# ---- the same shooter at the same spot: a thug against a leader.
		for e in rs.enemies:
			e.queue_free()
		rs.enemies.clear()
		var spot: Vector3 = p.global_position + Vector3(0, 0, -8)
		var a = rs.add_enemy(spot, p.global_position, "m1911", "holder")
		var b = rs.add_enemy(spot + Vector3(0.0, 0, 0.0), p.global_position, "m1911", "holder")
		var lrng := RandomNumberGenerator.new()
		lrng.seed = 3
		a.promote("thug", lrng)
		b.promote("leader", lrng)
		a.target = p
		b.target = p
		var ea: float = a.aim_error_deg()
		var eb: float = b.aim_error_deg()
		check(eb < ea * 0.55, "a leader aims about twice as tight as a thug (%.2f vs %.2f deg)" % [eb, ea])
		check(b.skills.speed_mult() > a.skills.speed_mult() * 1.15, "and moves faster (x%.2f vs x%.2f)" % [b.skills.speed_mult(), a.skills.speed_mult()])
		check(b.skills.melee_mult() > a.skills.melee_mult() and b.stamina.max_value > a.stamina.max_value, "hits harder with a knife and lasts longer running")
		# Running wears them out.
		var st: Stamina = a.stamina
		for i in 900:
			st.update(1.0 / 60.0, st.can_exert(), true)
		check(st.winded or st.value < st.max_value, "a running hostile gets winded and drops to a jog")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
