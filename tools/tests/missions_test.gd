extends SceneTree
## Missions, start to finish, through the real scene changes:
##   pick a character -> stash house -> laptop mission -> the offered layout ->
##   nothing saved mid-mission -> clear it -> extract at the insertion point ->
##   home with the loot, paid; then a death (kit lost, home in plain clothes), an
##   Ironman death (character deleted, main menu), and closing the game
##   mid-mission (MIA: kit lost).
## Run: godot --headless --fixed-fps 60 -s tools/tests/missions_test.gd

var f := 0
var fails := 0
var P
var p: Profile
var state := "start"
var wait := 0
var n_enemies := 0
var kill_xp := 0
var xp0 := 0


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


func _launch(offer: Dictionary) -> void:
	p.offers = [offer]
	var lv = _scene()
	lv.laptop_screen.open(lv.player)
	var b: Button = lv.laptop_screen.find_child("Mission_%s_%d" % [offer.type, offer.seed], true, false)
	check(b != null, "the laptop offers the job (%s)" % offer.type)
	b.pressed.emit()


func _equipment(prof: Profile) -> Equipment:
	var eq := Equipment.new()
	SaveCodec.equipment_from(prof.equipment, eq)
	return eq


func _setup() -> void:
	# Load the scenes once on the main thread first (the loading screen's threaded
	# loads can't compile scripts that preload models in a headless run; the game's
	# main menu has them loaded already).
	for path in ["res://scenes/stash_house.tscn", "res://scenes/suburban_house.tscn", "res://scenes/main_menu.tscn"]:
		load(path)
	P = root.get_node("/root/Profiles")
	P.dir = "user://test_characters_missions/"
	DirAccess.make_dir_recursive_absolute(P.dir)
	for fn in DirAccess.get_files_at(P.dir):
		DirAccess.remove_absolute(P.dir + fn)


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
			p = P.create("Mission Tester", Appearance.new(), false)
			P.play(p)
			state = "home1"
		"home1":
			if _ready_scene("stash_house.gd"):
				var lv = _scene()
				check(lv.get_node_or_null("Notice") == null, "no news on the first visit")
				check(p.offers.size() == 3, "three jobs on the board")
				lv.laptop_screen.open(lv.player)
				check(lv.laptop_screen.find_children("Mission_*", "Button", true, false).size() == 3, "laptop shows them")
				lv.laptop_screen.close()
				_launch({type = "suburban_house", seed = 1234, reward = 400, bonus = ""})
				var saved: Profile = P.load_profile(p.id)
				check(saved.in_mission.get("seed", 0) == 1234 and saved.stats.missions == 1, "the save knows you're out (closing the game now is MIA)")
				state = "mission1"
		"mission1":
			if _ready_scene("suburban_house.gd"):
				var lv = _scene()
				check(lv.layout_seed == 1234, "the level is the layout the laptop offered")
				check(lv.extract_point != null and lv.extract_point.global_position.distance_to(lv.player.global_position) < 0.5, "extraction point where you came in")
				n_enemies = lv.enemies.size()
				check(n_enemies > 0 and not lv.cleared(), "%d hostiles inside" % n_enemies)
				check(lv.extract_point.prompt().contains("clear the area first"), "can't extract yet: '%s'" % lv.extract_point.prompt())
				lv.player.character.equipment.get_slot("legs").grids[1].place(InvItem.create("painkillers"), Vector2i.ZERO)
				P.store_player(lv.player)
				check(_equipment(P.load_profile(p.id)).get_slot("legs").grids[1].item_at(Vector2i.ZERO) == null, "nothing is saved mid-mission")
				# One goes to a headshot; it's worth half again.
				var P2 = root.get_node("/root/Profiles")
				for e in lv.enemies:
					kill_xp += P2.kill_xp(e)
				lv.enemies[0].killed_zone = "head"
				kill_xp += P2.kill_xp(lv.enemies[0]) - roundi(float(P2.RANK_XP[lv.enemies[0].rank]))
				for e in lv.enemies:
					e.die()
				wait = f + 10
				state = "clear1"
		"clear1":
			if f >= wait:
				var lv = _scene()
				check(lv.cleared() and lv.extract_point.prompt().begins_with("A: extract"), "all down: the extraction is open")
				check(lv._hud.objective_text.contains("extract") and lv._hud.objective_text.contains("ft"), "HUD: '%s'" % lv._hud.objective_text)
				var xp: Vector3 = lv.extract_point.global_position
				lv.player.global_position = xp + Vector3(1.2, 0.0, 0.0)
				lv.player.look_toward(xp + Vector3(0, 0.6, 0))
				var t = lv.player.interact_target()
				check(t == lv.extract_point, "looking at the stake where you came in: A is the extraction (%s)" % [t])
				t.use(lv.player)
				state = "home2"
		"home2":
			if _ready_scene("stash_house.gd"):
				var lv = _scene()
				var saved: Profile = P.load_profile(p.id)
				check(saved.stats.extracts == 1 and saved.stats.kills == n_enemies, "record: 1 extraction, %d kills" % n_enemies)
				check(saved.money == 400 + n_enemies * P.PER_KILL, "paid $%d" % saved.money)
				# Painkillers are the only loot: a tenth of their worth.
				var loot: int = roundi(ItemDB.get_def("painkillers").value * 0.1)
				check(saved.perks.xp == kill_xp + 200 + 100 + loot, "XP: kills %d + cleared 200 + out 100 + loot %d = %d" % [kill_xp, loot, saved.perks.xp])
				check(saved.perks.level() >= 1 and saved.perks.points_left() == saved.perks.level(), "level %d, and a point for each" % saved.perks.level())
				check(saved.in_mission.is_empty(), "back home: not out any more")
				check(_equipment(saved).get_slot("legs").grids[1].item_at(Vector2i.ZERO) != null, "the painkillers you found came home with you")
				check(saved.offers.size() == 3 and saved.offers.all(func(o): return o.seed != 1234), "a new set of jobs")
				var note = lv.find_child("Notice", true, false)
				check(note != null and note.text.contains("Extracted") and note.text.contains("XP:") and note.text.contains("LEVEL"), "home: '%s'" % (note.text.replace("\n", " ") if note else ""))
				# Spend a point at the laptop on the Rainy Day Kit.
				lv.laptop_screen.open(lv.player)
				var pb: Button = lv.laptop_screen.find_child("Perks", true, false)
				check(pb != null and pb.text.contains("point"), "the laptop has the perks: '%s'" % (pb.text if pb else ""))
				pb.pressed.emit()
				var pg = lv.laptop_screen.perk_page
				pg.show_tree("scavenger")
				pg.buttons.rainy_day_kit.pressed.emit()
				pg.buttons.rainy_day_kit.pressed.emit()
				check(P.load_profile(p.id).perks.owned == ["rainy_day_kit"], "a perk bought is saved at once")
				pg.close()
				check(lv.laptop_screen._panel.visible and lv.laptop_screen.is_open(), "and back to the laptop")
				lv.laptop_screen.close()
				_launch({type = "suburban_house", seed = 4321, reward = 400, bonus = ""})
				state = "mission2"
		"mission2":
			if _ready_scene("suburban_house.gd"):
				var lv = _scene()
				xp0 = p.perks.xp
				lv.enemies[0].die()
				kill_xp = root.get_node("/root/Profiles").kill_xp(lv.enemies[0])
				lv.player.vitals._die("test")
				wait = f + 5
				state = "dead2"
		"dead2":
			if f >= wait:
				var lv = _scene()
				var saved: Profile = P.load_profile(p.id)
				var eq := _equipment(saved)
				check(saved.stats.deaths == 1 and saved.in_mission.is_empty(), "the death is saved the moment it happens")
				check(eq.get_weapon("primary") == null and eq.get_weapon("melee") == null and eq.worn.has("torso_inner") and eq.get_slot("legs").grids[1].item_at(Vector2i.ZERO) == null,
					"standard character: weapons and loot gone, plain clothes left")
				check(eq.get_weapon("sidearm") != null and eq.get_weapon("sidearm").wpn_mag.mag_count == 7, "but the Rainy Day Kit's 1911 is waiting")
				check(saved.perks.xp == xp0 + kill_xp and saved.perks.has("rainy_day_kit"), "the kill's XP counts (+%d), and perks survive" % kill_xp)
				check(lv._hud._death.text.contains("Everything you carried is lost"), "death screen says so")
				var ev := InputEventAction.new()
				ev.action = "interact"
				ev.pressed = true
				lv._hud._unhandled_input(ev)
				state = "home3"
		"home3":
			if _ready_scene("stash_house.gd"):
				var lv = _scene()
				check(lv.player.character.equipment.weapons.size() == 1 and lv.player.available_weapons() == ["pistol"], "home in plain clothes with just the 1911")
				var note = lv.find_child("Notice", true, false)
				check(note != null and note.text.contains("killed"), "home: '%s'" % (note.text.replace("\n", " ") if note else ""))
				# Ironman
				p = P.create("Iron Tester", Appearance.new(), true)
				P.play(p)
				state = "iron_home"
		"iron_home":
			if _ready_scene("stash_house.gd") and P.current == p:
				_launch({type = "suburban_house", seed = 777, reward = 400, bonus = ""})
				state = "iron_mission"
		"iron_mission":
			if _ready_scene("suburban_house.gd"):
				var lv = _scene()
				lv.player.vitals._die("test")
				wait = f + 5
				state = "iron_dead"
		"iron_dead":
			if f >= wait:
				var lv = _scene()
				check(not FileAccess.file_exists(P.dir + p.id + ".json"), "Ironman death: the character's save is deleted")
				check(lv._hud._death.text.contains("Ironman"), "death screen says the character is gone")
				P.after_death()
				state = "menu"
		"menu":
			if _ready_scene("main_menu.gd"):
				var lv = _scene()
				var note = lv.find_child("Notice", true, false)
				check(note != null and note.text.contains("Iron Tester was killed"), "main menu: '%s'" % (note.text.replace("\n", " ") if note else ""))
				check(P.current == null, "no character selected")
				# Closing the game mid-mission: MIA next time you play.
				p = P.load_profile(P.list()[0].id)
				p.in_mission = {type = "bank", seed = 5}
				p.equipment = SaveCodec.equipment_to(_kit_with_rifle())
				P.save(p)
				P.play(p)
				state = "mia"
		"mia":
			if _ready_scene("stash_house.gd"):
				var saved: Profile = P.load_profile(p.id)
				check(saved.in_mission.is_empty() and _equipment(saved).get_weapon("primary") == null, "MIA: the rifle you went out with is gone")
				var note = _scene().find_child("Notice", true, false)
				check(note != null and note.text.contains("never made it back from the bank"), "home: '%s'" % (note.text.replace("\n", " ") if note else ""))
				P.current = null
				for fn in DirAccess.get_files_at(P.dir):
					DirAccess.remove_absolute(P.dir + fn)
				print("FAILS: %d" % fails)
				quit(1 if fails > 0 else 0)
	return false


func _kit_with_rifle() -> Equipment:
	var eq := Equipment.new()
	P.start_kit(eq)
	eq.arm(InvItem.rifle(AmmoDB.get_ammo("556_1_m193"), 30, true))
	return eq
