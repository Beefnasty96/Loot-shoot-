extends SceneTree
## Bonus objectives: every job on the laptop comes with one (easy / hard / brutal, paying
## more the harder it is and the bigger the place), shown on the board; on the mission the
## HUD shows it, it's lost the moment you break it (a note says why), and extracting with
## it done pays the bonus cash and XP; missing it costs nothing.
## Run: godot --headless --fixed-fps 60 -s tools/tests/bonus_test.gd

var f := 0
var fails := 0
var P
var p: Profile
var state := "start"
var wait := 0
var money0 := 0
var n := 0
var extra: Array = []


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _ready_scene(script_name: String) -> bool:
	var s = current_scene
	var ld = root.get_node("/root/Loader")
	return s != null and not ld.active and s.get_script() != null and String(s.get_script().resource_path).ends_with(script_name)


func _launch(offer: Dictionary) -> void:
	p.offers = [offer]
	var lv = current_scene
	lv.laptop_screen.open(lv.player)
	var b: Button = lv.laptop_screen.find_child("Mission_%s_%d" % [offer.type, offer.seed], true, false)
	check(b != null and b.text.contains("BONUS ("), "the laptop shows the job's bonus: '%s'" % (b.text.replace("\n", " | ") if b else ""))
	b.pressed.emit()


func _hitbox(e: Node) -> Hitbox:
	return e.find_children("*", "Hitbox", true, false)[0] as Hitbox


## A tracker of another kind, alongside the level's (for the rules that end it early).
func _tracker(lv: Node, id: String) -> MissionBonus:
	var t := MissionBonus.new(id, "suburban_house")
	lv.add_child(t)
	extra.append(t)
	return t


func _statics() -> void:
	var ok := true
	for id: String in MissionBonus.ALL:
		var b: Dictionary = MissionBonus.ALL[id]
		ok = ok and String(b.name) != "" and int(b.tier) in [1, 2, 3] and String(b.text) != ""
	check(ok and MissionBonus.ALL.size() >= 12, "%d bonuses, each with a name, a tier and what to do" % MissionBonus.ALL.size())
	var tiers := {1: 0, 2: 0, 3: 0}
	var seen := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 3000:
		var id := MissionBonus.roll(rng)
		tiers[int(MissionBonus.ALL[id].tier)] += 1
		seen[id] = true
	check(tiers[1] > 1200 and tiers[1] < 1500 and tiers[2] > 900 and tiers[2] < 1200 and tiers[3] > 450 and tiers[3] < 750,
		"easy, hard and brutal ones come up (%d / %d / %d of 3000)" % [tiers[1], tiers[2], tiers[3]])
	check(seen.size() == MissionBonus.ALL.size(), "every bonus turns up")
	var h1 := MissionBonus.pay("marksman", "suburban_house")
	var h3 := MissionBonus.pay("ghost", "suburban_house")
	var m3 := MissionBonus.pay("ghost", "mall")
	check(h1.cash == 300 and h1.xp == 150 and h3.cash == 1200 and h3.xp == 600 and m3.cash > h3.cash, "harder pays more ($%d / $%d), and a mall more than a house ($%d)" % [h1.cash, h3.cash, m3.cash])
	check(MissionBonus.time_limit("mall") > MissionBonus.time_limit("suburban_house") and MissionBonus.time_limit("suburban_house") >= 300.0,
		"In and out: %s for a house, %s for a mall" % [MissionBonus.clock_text(MissionBonus.time_limit("suburban_house")), MissionBonus.clock_text(MissionBonus.time_limit("mall"))])
	var old := {type = "bank", seed = 42, reward = 900}
	var old2 := old.duplicate()
	MissionBonus.ensure(old)
	MissionBonus.ensure(old2)
	check(MissionBonus.ALL.has(String(old.bonus)) and old.bonus == old2.bonus, "a job from an old save gets a bonus (the same one for its layout): %s" % old.bonus)
	var none := {type = "bank", seed = 42, reward = 900, bonus = ""}
	MissionBonus.ensure(none)
	check(none.bonus == "" and MissionBonus.board_line(none) == "", "a job can have none")
	check(MissionBonus.board_line({type = "school", seed = 1, bonus = "quick"}).contains("within "), "the board says how long In and out gives you")


func _process(_d: float) -> bool:
	f += 1
	if f > 60 * 240:
		print("TIMEOUT in state %s" % state)
		quit(1)
		return true
	match state:
		"start":
			if f < 2:
				return false
			_statics()
			for path in ["res://scenes/stash_house.tscn", "res://scenes/suburban_house.tscn", "res://scenes/main_menu.tscn"]:
				load(path)
			P = root.get_node("/root/Profiles")
			P.dir = "user://test_characters_bonus/"
			DirAccess.make_dir_recursive_absolute(P.dir)
			for fn in DirAccess.get_files_at(P.dir):
				DirAccess.remove_absolute(P.dir + fn)
			p = P.create("Bonus Tester", Appearance.new(), false)
			P.play(p)
			state = "home1"
		"home1":
			if _ready_scene("stash_house.gd"):
				check(p.offers.size() >= 3 and p.offers.all(func(o): return MissionBonus.ALL.has(String(o.get("bonus", "")))), "every job on the board comes with a bonus")
				money0 = p.money
				_launch({type = "suburban_house", seed = 2468, reward = 400, bonus = "sidearm"})
				state = "mission1"
		"mission1":
			if _ready_scene("suburban_house.gd"):
				var lv = current_scene
				check(lv.bonus != null and lv.bonus.id == "sidearm", "the mission brings its bonus along")
				wait = f + 5
				state = "m1_kill"
		"m1_kill":
			if f >= wait:
				var lv = current_scene
				check(lv._hud.objective_text.contains("Bonus: Sidearm only"), "HUD: '%s'" % lv._hud.objective_text.replace("\n", " | "))
				check(lv.player.firearm != null and lv.bonus._gun_tag().kind == "pistol", "with the 1911 out, your hits are pistol hits")
				n = lv.enemies.size()
				for e in lv.enemies:
					lv.bonus._on_impact({shooter = lv.player.get_rid(), collider = _hitbox(e)})
					e.die()
				wait = f + 10
				state = "m1_out"
		"m1_out":
			if f >= wait:
				var lv = current_scene
				check(lv.bonus.kills().size() == n and lv.bonus.result().done, "every kill with a pistol: done")
				lv.extract_point.use(lv.player)
				state = "home2"
		"home2":
			if _ready_scene("stash_house.gd"):
				var saved: Profile = P.load_profile(p.id)
				var bp := MissionBonus.pay("sidearm", "suburban_house")
				check(saved.money == money0 + 400 + n * P.PER_KILL + bp.cash, "paid the job, the kills and the bonus ($%d)" % (saved.money - money0))
				check(int(saved.stats.bonuses) == 1, "the record counts the bonus")
				var note = current_scene.find_child("Notice", true, false)
				check(note != null and note.text.contains("BONUS: Sidearm only done") and note.text.contains("bonus %d" % bp.xp), "home: '%s'" % (note.text.replace("\n", " | ") if note else ""))
				money0 = saved.money
				_launch({type = "suburban_house", seed = 1357, reward = 400, bonus = "rifleman"})
				state = "mission2"
		"mission2":
			if _ready_scene("suburban_house.gd"):
				wait = f + 5
				state = "m2_rules"
		"m2_rules":
			if f >= wait:
				var lv = current_scene
				var pl = lv.player
				var bal = root.get_node("/root/Ballistics")
				var quiet := _tracker(lv, "quiet")
				var irons := _tracker(lv, "irons")
				var thrifty := _tracker(lv, "thrifty")
				bal.gunshot.emit(pl.global_position, pl.get_rid(), 0.3)
				check(not quiet.failed and not irons.failed and thrifty.shots == 1, "a suppressed shot from iron sights breaks neither")
				bal.gunshot.emit(pl.global_position, pl.get_rid(), 1.0)
				check(quiet.failed and pl.med_notice.contains("Bonus lost: Quiet professional"), "an unsuppressed one loses Quiet professional, and says so: '%s'" % pl.med_notice)
				bal.gunshot.emit(pl.global_position, lv.enemies[0].get_rid(), 1.0)
				check(thrifty.shots == 2, "their shots aren't yours")
				for i in 3 * lv.enemies.size():
					bal.gunshot.emit(pl.global_position, pl.get_rid(), 1.0)
				check(not thrifty.result().done and thrifty.result().why.contains("allowed"), "Make them count: %s" % thrifty.result().why)
				var hit := _tracker(lv, "untouched")
				var meds := _tracker(lv, "no_meds")
				pl.vitals.treated.emit("NOT TODAY.")
				check(not meds.failed, "a perk saving your life isn't medical supplies")
				pl.vitals.treated.emit("IFAK: 1 bleed stopped")
				pl.vitals.hurt.emit({})
				check(hit.failed and meds.failed, "hit: Untouchable lost; patched up: Walk it off lost")
				var ghost := _tracker(lv, "ghost")
				var quick := _tracker(lv, "quick")
				var light := _tracker(lv, "travel_light")
				var bare := _tracker(lv, "bare")
				var rng := RandomNumberGenerator.new()
				rng.seed = 3
				Armor.dress(pl.character.equipment, rng)
				pl.spotted = true
				quick.clock = MissionBonus.time_limit("suburban_house") + 1.0
				wait = f + 45
				state = "m2_rules2"
		"m2_rules2":
			if f >= wait:
				var lv = current_scene
				var by := {}
				for t: MissionBonus in extra:
					by[t.id] = t
				check(by.ghost.failed and by.quick.failed and by.travel_light.failed and by.bare.failed,
					"seen: Ghost; out of time: In and out; plates on: Travel light and Bare minimum, all lost")
				# Kills: a pistol kill and a grenade kill break Rifleman; three headshots make Marksman.
				var marks := _tracker(lv, "marksman")
				var pl = lv.player
				for i in mini(3, lv.enemies.size()):
					var e = lv.enemies[i]
					lv.bonus._on_impact({shooter = pl.get_rid(), collider = _hitbox(e)})
					e.killed_zone = "head"
					e.die()
				if lv.enemies.size() > 3:
					lv.enemies[3].take_blast(400.0, Vector3.FORWARD)
					check(lv.enemies[3].get_meta("bonus_by", {}).get("kind", "") == "explosive", "a blast marks who it got")
				check(marks.result().done == (lv.enemies.size() >= 3), "Marksman: three headshot kills")
				for e in lv.enemies:
					if not e.dead:
						e.die()
				check(not lv.bonus.result().done and lv.bonus.result().why.contains("pistol"), "Rifleman missed: %s" % lv.bonus.result().why)
				for t in extra:
					t.queue_free()
				extra.clear()
				wait = f + 10
				state = "m2_out"
		"m2_out":
			if f >= wait:
				var lv = current_scene
				n = lv.enemies.size()
				lv.extract_point.use(lv.player)
				state = "home3"
		"home3":
			if _ready_scene("stash_house.gd"):
				var saved: Profile = P.load_profile(p.id)
				check(saved.money == money0 + 400 + n * P.PER_KILL, "missed: no bonus, but the job pays as usual ($%d)" % (saved.money - money0))
				check(int(saved.stats.bonuses) == 1, "and the record doesn't count it")
				var note = current_scene.find_child("Notice", true, false)
				check(note != null and note.text.contains("Bonus missed: Rifleman"), "home: '%s'" % (note.text.replace("\n", " | ") if note else ""))
				current_scene.laptop_screen.open(current_scene.player)
				var lbl := false
				for c in current_scene.laptop_screen.find_children("*", "Label", true, false):
					if (c as Label).text.contains("Bonuses 1"):
						lbl = true
				check(lbl, "the laptop's record shows it")
				print("FAILS: %d" % fails)
				quit(1 if fails > 0 else 0)
	return false
