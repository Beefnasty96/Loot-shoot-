extends SceneTree
## Duels, start to finish, through the real scene changes:
##   the laptop's second tab and its three duels (easy, hard, brutal: prize by difficulty,
##   a bonus each) -> a hard duel -> one opponent at the right rank with the gun the board
##   named -> he hunts, fights from cover, patches himself up and doesn't run -> kill him,
##   walk out, take the prize (no pay by the head) -> then a duel lost: kit gone.
## Run: godot --headless --fixed-fps 60 -s tools/tests/duel_test.gd

var f := 0
var fails := 0
var P
var p: Profile
var state := "start"
var wait := 0
var money0 := 0
var walked := 0.0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _scene():
	return current_scene


func _ready_scene(script_name: String) -> bool:
	var s = current_scene
	var ld = root.get_node("/root/Loader")
	return s != null and not ld.active and s.get_script() != null and String(s.get_script().resource_path).ends_with(script_name)


func _equipment(prof: Profile) -> Equipment:
	var eq := Equipment.new()
	SaveCodec.equipment_from(prof.equipment, eq)
	return eq


func _setup() -> void:
	for path in ["res://scenes/stash_house.tscn", "res://scenes/suburban_house.tscn", "res://scenes/main_menu.tscn"]:
		load(path)
	P = root.get_node("/root/Profiles")
	P.dir = "user://test_characters_duels/"
	DirAccess.make_dir_recursive_absolute(P.dir)
	for fn in DirAccess.get_files_at(P.dir):
		DirAccess.remove_absolute(P.dir + fn)


func _press(screen: Node, button: String) -> bool:
	var b: Button = screen.find_child(button, true, false)
	if b == null:
		return false
	b.pressed.emit()
	return true


func _process(_d: float) -> bool:
	f += 1
	if f > 60 * 300:
		print("TIMEOUT in state %s" % state)
		fails += 1
		quit(1)
	match state:
		"start":
			if f < 2:
				return false
			_setup()
			p = P.create("Duel Tester", Appearance.new(), false)
			P.play(p)
			state = "home1"
		"home1":
			if _ready_scene("stash_house.gd"):
				var lv = _scene()
				# --- the offers
				check(p.duels.size() == 9 and p.duels.slice(0, 3).map(func(o): return o.duel) == ["easy", "hard", "brutal"] and p.duels.map(func(o): return o.size) == [1, 1, 1, 2, 2, 2, 3, 3, 3], "three duels at each size: easy, hard, brutal")
				check(int(p.duels[0].reward) < int(p.duels[1].reward) and int(p.duels[1].reward) < int(p.duels[2].reward),
					"the prize goes up with the difficulty ($%d, $%d, $%d)" % [p.duels[0].reward, p.duels[1].reward, p.duels[2].reward])
				check(p.duels.all(func(o): return MissionBonus.DUEL.has(String(o.bonus))), "each has a bonus that makes sense against one man")
				check(p.duels.all(func(o): return MapTypes.get_type(String(o.type)).has("scene")), "each is on one of the existing maps")
				var types := {}
				for o: Dictionary in p.duels.slice(0, 3):
					types[o.type] = true
				check(types.size() == 3, "three different places")
				for id: String in MissionBonus.DUEL:
					if not MissionBonus.ALL.has(id):
						check(false, "duel bonus '%s' exists" % id)
				var rr := RandomNumberGenerator.new()
				rr.seed = 5
				var seen := {}
				for i in 300:
					seen[int(MissionBonus.ALL[MissionBonus.roll_duel(rr)].tier)] = true
				check(seen.size() == 3, "duel bonuses come easy, hard and brutal")
				check(P.load_profile(p.id).duels.size() == 9, "the duels are saved with the character")
				# --- the laptop
				var ls = lv.laptop_screen
				ls.open(lv.player)
				check(ls.find_child("Tab_jobs", true, false) != null and ls.find_child("Tab_duels", true, false) != null, "the laptop has two tabs")
				check(ls.find_children("Mission_*", "Button", true, false).size() == 3 and ls.find_children("Duel_*", "Button", true, false).is_empty(),
					"the first tab is the mission board, as before")
				_press(ls, "Tab_duels")
				var db: Array = ls.find_children("Duel_*", "Button", true, false)
				check(db.size() == 3 and ls.find_children("Mission_*", "Button", true, false).is_empty(), "the second tab lists the three duels")
				check(db.size() == 3 and (db[0] as Button).text.contains("EASY") and (db[2] as Button).text.contains("BRUTAL") and (db[1] as Button).text.contains("prize $%d" % int(p.duels[1].reward)),
					"each says its difficulty and prize: '%s'" % ((db[1] as Button).text.split("\n")[0] if db.size() == 3 else ""))
				check(db.size() == 3 and (db[0] as Button).text.contains("BONUS"), "and its bonus")
				var labels := ""
				for c in ls.find_children("*", "Label", true, false):
					labels += (c as Label).text + "\n"
				check(labels.contains("one life each"), "the tab explains the rules")
				check(labels.contains("Duels won 0"), "the record counts duels won")
				_press(ls, "Tab_jobs")
				check(ls.find_children("Mission_*", "Button", true, false).size() == 3, "and back to the board")
				# --- take the hard one, somewhere known
				p.duels[1] = {type = "suburban_house", seed = 1234, reward = 2500, duel = "hard", faction = Faction.MERCS, leader_gun = "akm", bonus = "", night = false}
				_press(ls, "Tab_duels")
				money0 = p.money
				check(_press(ls, "Duel_hard"), "pressing a duel takes it")
				state = "duel1"
		"duel1":
			if _ready_scene("suburban_house.gd"):
				var lv = _scene()
				var e = lv.duelist
				check(lv.duel == "hard" and lv.enemies.size() == 1 and e != null and lv.enemies[0] == e, "one opponent in the place, nobody else")
				var others := 0
				for c in lv.get_children():
					if c.get_script() == e.get_script() and c != e and not c.is_queued_for_deletion():
						others += 1
				check(others == 0, "the map's other hostiles are gone")
				check(e.rank == "veteran" and e.duelist and e.duel_tier == 1 and e.role == "pusher", "he's a veteran, and he knows what this is")
				check(e.gun_id == "akm", "carrying the gun the board named (%s)" % e.gun_id)
				check(e.global_position.distance_to(lv.player.global_position) > 6.0, "he starts well away from you (%.0f ft)" % (e.global_position.distance_to(lv.player.global_position) * 3.28084))
				check(lv.extract_point != null and lv.extract_point.prompt().contains("clear the area first"), "no walking out while he's alive")
				# --- how he plays it (the decisions, one at a time)
				e.run_away()
				e.panic()
				check(e.fleeing_t == 0.0 and not e.panicked, "he doesn't run and he doesn't panic")
				e.state = e.State.IDLE
				e.awareness = 0.0
				e._decide()
				check(e.state == e.State.SEARCH and e._search_points.size() >= 3 and e.awareness >= 0.5, "no post to stand: he goes looking, room by room (%d stops)" % e._search_points.size())
				e._search_points.clear()
				e._decide()
				check(e.state == e.State.SEARCH and not e._search_points.is_empty(), "been everywhere: he goes round again instead of going back to a post")
				e.state = e.State.COMBAT
				e.awareness = 1.0
				e.can_see_target = true
				e._state_t = 10.0
				e._decide()
				check(e.state == e.State.COVER, "after a few shots in the open he gets back behind something")
				e.state = e.State.COVER
				e.can_see_target = false
				e._unseen = 10.0
				e._state_t = 1.0
				e.damage.add_wound({rate = 6.0, heavy = false, zone = "arm_l", lost = 0.0})
				check(e.damage.external_bleed_rate() > 0.0, "(he's bleeding)")
				e._decide()
				check(e.damage.external_bleed_rate() == 0.0 and e.patched == 1, "out of your sight, he dresses the wound")
				e.state = e.State.COMBAT
				e.can_see_target = false
				e._unseen = 0.5
				e._state_t = 2.0
				e.awareness = 1.0
				e.last_known = lv.player.global_position
				e._goal = Vector3.INF
				e._decide()
				check(e._goal == Vector3.INF, "lost sight of you: he holds the angle first (%.1f s) instead of charging" % e._hold)
				e._unseen = e._hold + 1.0
				e._decide()
				check(e._goal != Vector3.INF, "then he comes for you")
				# ... and left to himself, he really does go looking.
				e.state = e.State.IDLE
				e.awareness = 0.0
				e.last_known = Vector3.INF
				e.can_see_target = false
				e.set_meta("from", e.global_position)
				e.stunned = 60.0                 # (walking, not shooting: he'd have you dead before the eight seconds are up)
				wait = f + 60 * 8
				state = "duel1_hud"
		"duel1_hud":
			if f % 30 == 0:
				var d1 = _scene().duelist
				walked += d1.global_position.distance_to(d1.get_meta("from"))
				d1.set_meta("from", d1.global_position)
			if f >= wait:
				var lv = _scene()
				check(String(lv._hud.objective_text).contains("DUEL") and String(lv._hud.objective_text).contains("one life each"), "HUD: '%s'" % String(lv._hud.objective_text).split("\n")[0])
				check(walked > 3.0 and lv.duelist.state != lv.duelist.State.IDLE, "in eight seconds he walks %.0f ft, %s" % [walked * 3.28084,
					lv.duelist.State.keys()[lv.duelist.state].to_lower()])
				lv.duelist.die()
				wait = f + 10
				state = "duel1_won"
		"duel1_won":
			if f >= wait:
				var lv = _scene()
				check(lv.cleared() and String(lv._hud.objective_text).contains("YOU WON"), "he's down: '%s'" % String(lv._hud.objective_text).split("\n")[0])
				lv.player.perks.owned.append("double_down")
				check(not lv.extract_point.prompt().contains("reinforcements"), "no staying for a second wave in a duel: '%s'" % lv.extract_point.prompt())
				var xp: Vector3 = lv.extract_point.global_position
				lv.player.global_position = xp + Vector3(1.2, 0.0, 0.0)
				lv.player.look_toward(xp + Vector3(0, 0.6, 0))
				var t = lv.player.interact_target()
				check(t == lv.extract_point, "back where you came in")
				t.use(lv.player)
				state = "home2"
		"home2":
			if _ready_scene("stash_house.gd"):
				var saved: Profile = P.load_profile(p.id)
				check(saved.money == money0 + 2500, "the prize, and nothing by the head: $%d" % (saved.money - money0))
				check(int(saved.stats.get("duels", 0)) == 1 and saved.stats.extracts == 1 and saved.stats.kills == 1, "record: one duel won")
				var said := ""
				for n in get_nodes_in_group("notice"):
					for c in n.find_children("*", "Label", true, false):
						said += (c as Label).text
				check(said.contains("You won the hard duel") and said.contains("Prize $2500"), "home: '%s'" % said.split("\n")[0])
				check(saved.duels.size() == 9 and int(saved.duels[1].seed) != 1234, "three new duels on the laptop")
				# --- and one lost
				var lv = _scene()
				p.duels[2] = {type = "suburban_house", seed = 4321, reward = 6000, duel = "brutal", faction = Faction.MERCS, leader_gun = "", bonus = "", night = false}
				lv.laptop_screen.open(lv.player)
				_press(lv.laptop_screen, "Tab_duels")
				_press(lv.laptop_screen, "Duel_brutal")
				state = "duel2"
		"duel2":
			if _ready_scene("suburban_house.gd"):
				var lv = _scene()
				check(lv.duelist != null and lv.duelist.rank == "leader" and lv.duelist.duel_tier == 2 and lv.enemies.size() == 1, "the brutal one is a leader")
				check(lv.duelist._hold > lv.duelist.skills.level.size() * 0.0 + 4.4, "and a patient one (holds %.1f s)" % lv.duelist._hold)
				lv.player.vitals._die("test")
				wait = f + 5
				state = "dead2"
		"dead2":
			if f >= wait:
				var saved: Profile = P.load_profile(p.id)
				var eq := _equipment(saved)
				check(saved.stats.deaths == 1 and saved.in_mission.is_empty() and int(saved.stats.get("duels", 0)) == 1, "one life: the loss is saved the moment it happens (deaths %d, duels %d, in mission %s)" % [saved.stats.deaths, int(saved.stats.get("duels", 0)), saved.in_mission])
				check(eq.get_weapon("primary") == null, "and what you carried is gone")
				check(String(P.notice).contains("You lost the duel"), "'%s'" % String(P.notice).split("\n")[0])
				print("FAILS: %d" % fails)
				quit(1 if fails else 0)
	return false
