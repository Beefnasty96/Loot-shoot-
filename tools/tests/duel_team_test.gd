extends SceneTree
## Team duels: the laptop's 2v2 and 3v3, hiring, bringing and upgrading a crew, both
## sides knowing who's who, orders, no shooting through friends, and who lives and dies.
## Then a 3v3 left to itself, you standing at the door: both sides find and shoot at each other.
## Run: godot --headless --fixed-fps 60 -s tools/tests/duel_team_test.gd   (ONLY=rules or fight)

var fails := 0
var P
var CrewT
var p: Profile


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_go.call_deferred()


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


func member(nm: String, shoot := 3) -> Dictionary:
	return {id = nm.to_lower(), seed = hash(nm), name = nm, shoot = shoot, fit = 2, tactics = 1, gun = 3, armour = 2, points = 0, wins = 0, kills = 0, going = true}


func level(size: int, tier: String, type := "suburban_house", sd := 55):
	P.mission = {type = type, seed = sd, reward = 1000, duel = tier, size = size, faction = Faction.MERCS, leader_gun = "akm", bonus = "", night = false,
		crew = CrewT.going(p, size).duplicate(true)}
	var lv = load(MapTypes.get_type(type).scene).instantiate()
	root.add_child(lv)
	current_scene = lv
	var n := 0
	while not lv.is_loaded and n < 1500:
		n += 1
		await physics_frame
	return lv


func _go() -> void:
	await process_frame
	CrewT = load("res://scripts/save/crew.gd")
	P = root.get_node("/root/Profiles")
	P.dir = "user://test_characters_team/"
	DirAccess.make_dir_recursive_absolute(P.dir)
	for fn in DirAccess.get_files_at(P.dir):
		DirAccess.remove_absolute(P.dir + fn)
	p = P.create("Captain", Appearance.new(), false)
	P.current = p
	P.roll_offers(p)
	if OS.get_environment("ONLY") != "fight":
		await rules()
	if OS.get_environment("ONLY") != "rules":
		await fight()
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)


func rules() -> void:
	# --- money and people
	check(p.hires.size() == 3 and p.crew.is_empty(), "three people looking for work, none of them yours")
	check(CrewT.fee(p.hires[0]) < CrewT.fee(p.hires[2]), "better people cost more ($%d to $%d)" % [CrewT.fee(p.hires[0]), CrewT.fee(p.hires[2])])
	check(P.duel_prize({duel = "brutal", size = 3}) == 3000 and P.duel_prize({duel = "brutal", size = 1}) == 1500 and P.duel_prize({duel = "easy", size = 1}) == 400,
		"prizes: $400 for the easiest, $3,000 for a brutal 3v3")
	check(p.duels.all(func(o): return int(o.reward) == P.duel_prize(o)), "and that's what the laptop offers")
	# --- the laptop
	var ls = load("res://scripts/ui/laptop_screen.gd").new()
	root.add_child(ls)
	ls.visible = true
	ls.tab = "duels"
	ls.duel_size = 2
	ls._fill()
	check(ls.find_children("Size_*", "Button", true, false).size() == 3 and ls.find_children("Duel_*", "Button", true, false).size() == 3, "the duels tab has 1v1, 2v2 and 3v3, three duels each")
	check((ls.find_child("WithYou", true, false) as Label).text.contains("nobody"), "it says who's coming: nobody yet")
	check((ls.find_child("Duel_brutal", true, false) as Button).text.contains("and 1"), "a brutal 2v2 is a leader and a veteran: '%s'" % (ls.find_child("Duel_brutal", true, false) as Button).text.split("\n")[0])
	p.money = 0
	ls.tab = "crew"
	ls._fill()
	var hb = ls.find_children("Hire_*", "Button", true, false)
	check(hb.size() == 3 and (hb[0] as Button).disabled, "the crew tab lists them; broke, you can't hire")
	p.money = 10000
	ls._fill()
	var first: Dictionary = p.hires[0]
	(ls.find_child("Hire_" + String(first.id), true, false) as Button).pressed.emit()
	check(p.crew.size() == 1 and p.hires.size() == 2 and p.money == 10000 - CrewT.fee(first) and first.going, "hired: paid for, and coming along")
	check(P.load_profile(p.id).crew.size() == 1, "and saved")
	ls._fill()
	(ls.find_child("Upgrades_" + String(first.id), true, false) as Button).pressed.emit()
	var up = ls.find_child("Up_shoot", true, false) as Button
	check(up != null and up.disabled, "no upgrades until he's survived something")
	first.points = 1
	ls._fill()
	var was := int(first.shoot)
	var cash := p.money
	(ls.find_child("Up_shoot", true, false) as Button).pressed.emit()
	check(int(first.shoot) == was + 1 and int(first.points) == 0 and p.money < cash, "a point and $%d makes him a better shot" % (cash - p.money))
	(ls.find_child("Crew_" + String(first.id), true, false) as Button).pressed.emit()
	check(not first.going and CrewT.going(p, 3).is_empty(), "press him to leave him at home")
	ls.queue_free()
	# --- on the job
	p.crew = [member("Mike"), member("Dana"), member("Ray")]
	check(CrewT.going(p, 2).size() == 1 and CrewT.going(p, 3).size() == 2, "one comes to a 2v2, two to a 3v3")
	var lv = await level(3, "brutal")
	check(lv.enemies.size() == 3 and lv.crew.size() == 2, "three of them, and two with you")
	check(lv.enemies[0].rank == "leader" and lv.enemies[1].rank == "veteran" and lv.enemies.all(func(e): return e.duelist and e.weapon == "gun"), "a leader and two veterans, all armed, all playing for keeps")
	var mike = lv.crew[0]
	var foe = lv.enemies[1]
	check(mike.title == "Mike" and mike.gun_id == "akm" and not mike.is_in_group("enemy") and mike.find_child("NameTag", false, false) != null, "Mike's there with his AKM and his name over his head")
	check(mike.global_position.distance_to(lv.player.global_position) < 4.0, "beside you")
	check(mike.model.equipment.get_slot("vest") != null, "in the plates you bought him")
	check(mike.foes == lv.enemies and foe.foes.has(mike) and foe.foes.has(lv.player) and mike.mates.has(lv.player), "both sides know who's who")
	await ticks(30)
	check(mike.target != lv.player and lv.enemies.has(mike.target), "he's after them, not you")
	# --- orders
	check(mike.prompt().contains("go and hunt"), "look at him: '%s'" % mike.prompt())
	mike.use(lv.player)
	check(not mike.following and mike.prompt().contains("stay with you"), "A sends him off to hunt")
	mike.use(lv.player)
	check(mike.following, "A again calls him back")
	# --- friends in the line of fire
	mike.global_position = lv.player.global_position + Vector3(0, 0, 3.0)
	check(mike._mate_in_line(lv.player.global_position + Vector3(0, 1.2, -6.0)), "he won't shoot through you")
	check(not mike._mate_in_line(lv.player.global_position + Vector3(6.0, 1.2, 3.0)), "but he will past you")
	# --- following
	var dest: Vector3 = lv.rooms.values()[0]
	lv.player.global_position = dest + Vector3(0, 0.1, 0)
	var before: float = mike.global_position.distance_to(dest)
	for e in lv.enemies:
		e.set_physics_process(false)
	await ticks(60 * 14)
	check(mike.global_position.distance_to(lv.player.global_position) < 6.5, "you go in, he comes with you (%.0f ft away, from %.0f)" % [mike.global_position.distance_to(lv.player.global_position) * 3.28, before * 3.28])
	# --- who did what
	foe.take_hit(_hit(foe, mike))
	check(foe.dead and mike.duel_kills == 1, "one of them goes down to Mike: his kill")
	check(not lv.cleared(), "two to go")
	lv.crew[1].die()
	lv.enemies[0].die()
	lv.enemies[2].die()
	await ticks(10)
	check(lv.cleared() and String(lv._hud.objective_text).contains("YOU WON"), "all three down: won")
	var line: String = CrewT.settle(p, lv, true, "brutal")
	check(p.crew.size() == 2 and p.crew.all(func(m): return m.name != "Dana"), "Dana's gone for good")
	check(int(p.crew[0].points) == 3 and int(p.crew[0].wins) == 1 and int(p.crew[0].kills) == 1, "Mike lives: a point for that, one for his kill, one for brutal")
	check(int(p.crew[1].points) == 0, "Ray stayed at home: nothing")
	check(line.contains("Dana didn't make it") and line.contains("Mike made it"), "you're told: '%s'" % line.strip_edges().replace("\n", " / "))
	lv.free()
	await ticks(2)
	lv = await level(2, "easy")
	check(lv.enemies.size() == 2 and lv.crew.size() == 1, "a 2v2: two of them, one with you")
	lv.player.vitals._die("test")
	await ticks(5)
	check(p.crew.size() == 2 and P.notice.contains("Mike got out alive"), "you die: it's over, but Mike gets home")
	lv.free()
	await ticks(2)


func _hit(e , by ) -> Dictionary:
	return {zone = "head", bone = "Head", damage = 500.0, direction = Vector3.FORWARD, position = e.global_position + Vector3(0, 1.6, 0), shooter = by.get_rid(),
		wound = {rate = 1.0, heavy = false, zone = "head", lost = 0.0}, mass_kg = 0.008, velocity = 700.0, collider = e._hitboxes[0], normal = Vector3.BACK, exit_pos = e.global_position + Vector3(0, 1.6, -0.2)}


func fight() -> void:
	p.crew = [member("Mike", 4), member("Dana", 4)]
	var lv = await level(3, "hard")
	for c in lv.crew:
		c.following = false                  # off you go
	lv.player.vitals.set_meta("test", true)
	var shots := {us = 0, them = 0}
	root.get_node("/root/Ballistics").gunshot.connect(func(_o, sh, _l):
		if lv and is_instance_valid(lv):
			for c in lv.crew:
				if c.get_rid() == sh:
					shots.us += 1
			for e in lv.enemies:
				if e.get_rid() == sh:
					shots.them += 1)
	var t := 0
	while t < 60 * 150 and not (shots.us > 0 and shots.them > 0 and (lv.enemies.any(func(e): return e.dead) or lv.crew.any(func(c): return c.dead) or lv.player.vitals.dead)):
		t += 1
		await physics_frame
	check(shots.us > 0 and shots.them > 0, "left to it, both sides find each other and shoot (%d from yours, %d from theirs)" % [shots.us, shots.them])
	check(t < 60 * 150, "and somebody goes down (after %.0f s: %d of theirs, %d of yours%s)" % [t / 60.0, lv.enemies.filter(func(e): return e.dead).size(), lv.crew.filter(func(c): return c.dead).size(), ", you" if lv.player.vitals.dead else ""])
	lv.free()
