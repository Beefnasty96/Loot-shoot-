extends SceneTree
## Zombies mode, start to finish, through the real scene changes:
##   the laptop's Zombies tab (a button for every map, your record) -> a run at the
##   suburban house -> you start inside with the Zombies kit and 500 points, your own kit
##   saved at home -> boards on the ways in, guns on the walls, the box, the machines ->
##   round 1: the dead come, tear the boards off, claw; hits and kills pay points, a
##   headshot always kills, later rounds take more -> you mend when left alone -> buying
##   (wall gun, ammunition, the box, every machine, the upgrade) -> every power-up ->
##   the exfil opens after round 5: walk out with the pay -> a second run as an Ironman:
##   go down, half pay, the character lives -> a run the game closed on costs nothing.
## Run: godot --headless --fixed-fps 60 -s tools/tests/zombies_test.gd

var f := 0
var fails := 0
var P
var p: Profile
var state := "start"
var wait := 0
var money0 := 0
var kit0 := ""
var z1
var hp0 := 0.0
var ZK          ## ZombieKit, loaded once the autoloads are up (a test script can't name it: it compiles before they are).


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


func _setup() -> void:
	for path in ["res://scenes/stash_house.tscn", "res://scenes/suburban_house.tscn", "res://scenes/main_menu.tscn"]:
		load(path)
	P = root.get_node("/root/Profiles")
	ZK = load("res://scripts/zombies/zombie_kit.gd")
	P.dir = "user://test_characters_zombies/"
	DirAccess.make_dir_recursive_absolute(P.dir)
	for fn in DirAccess.get_files_at(P.dir):
		DirAccess.remove_absolute(P.dir + fn)


## What the stash house is telling you (it takes Profiles.notice and shows it).
func _notice() -> String:
	var text := ""
	for n in get_nodes_in_group("notice"):
		for c in n.find_children("*", "Label", true, false):
			text += (c as Label).text + "\n"
	return text


func _press(screen: Node, button: String) -> bool:
	var b: Button = screen.find_child(button, true, false)
	if b == null:
		return false
	b.pressed.emit()
	return true


func _hitbox(z: Node, zone: String):
	for h in z.find_children("*", "Hitbox", true, false):
		if h.zone == zone:
			return h
	return null


## One of your rounds into a zombie: `dmg` to `zone` (through the brain if `brain`).
func _shoot(z: Node, pl: Node, zone: String, dmg: float, brain := false) -> void:
	var hb = _hitbox(z, zone)
	var organs: Array = [{kind = "cns", name = "brain", id = "brain", zone = "head", extra = {}, chord_mm = 80.0}] if brain else []
	z.take_hit({ammo = AmmoDB.get_ammo("45_1_fmj230"), zone = zone, damage = dmg, result = "stopped", bone = hb.bone_name, organs = organs,
		wound = {zone = zone, bone = hb.bone_name, rate = 0.2, heavy = false, through = false, lost = 0.0}, position = hb.global_position, exit_pos = null,
		normal = Vector3.UP, collider = hb, direction = Vector3.FORWARD, shooter = pl.get_rid(), distance = 5.0, momentum = 3.0, deposited = 300.0, bullet = 0})


func _mags(pl: Node, family_of: InvItem) -> int:
	var fams: Array = WeaponDB.slots_of(family_of).magazine.accepts
	var n := 0
	for g: InvGrid in pl.character.equipment.grids(true):
		for e: Dictionary in g.entries:
			if (e.item as InvItem).def.is_mag() and (e.item as InvItem).def.mag_family in fams:
				n += 1
	return n


## Put every zombie that's up down, without points mattering.
func _clear(zr) -> void:
	zr.to_spawn = 0
	for z in zr.zombies.duplicate():
		z.killed_by = "body"
		z.damage._kill("wound")
		z.die()


func _process(_d: float) -> bool:
	f += 1
	if f > 60 * 400:
		print("TIMEOUT in state %s" % state)
		fails += 1
		quit(1)
	match state:
		"start":
			if f < 2:
				return false
			_setup()
			p = P.create("Zombie Tester", Appearance.new(), false)
			P.play(p)
			state = "home1"
		"home1":
			if _ready_scene("stash_house.gd"):
				var lv = _scene()
				var ls = lv.laptop_screen
				ls.open(lv.player)
				check(ls.find_child("Tab_zombies", true, false) != null and ls.find_child("Tab_jobs", true, false) != null and ls.find_child("Tab_duels", true, false) != null and ls.find_child("Tab_crew", true, false) != null,
					"the laptop has a ZOMBIES tab, after the board, the duels and the crew")
				check(ls.find_children("Zombies_*", "Button", true, false).is_empty(), "the mission board is as it was")
				_press(ls, "Tab_zombies")
				var zb: Array = ls.find_children("Zombies_*", "Button", true, false)
				check(zb.size() == MapTypes.available().size() and zb.size() >= 6, "a button for every map (%d)" % zb.size())
				check(ls.find_children("Mission_*", "Button", true, false).is_empty() and ls.find_children("Duel_*", "Button", true, false).is_empty(), "and no jobs or duels on it")
				check(ls.find_child("Zombies_suburban_house", true, false) != null and (ls.find_child("Zombies_suburban_house", true, false) as Button).text.contains("not tried yet"),
					"each says how you've done there: '%s'" % (ls.find_child("Zombies_suburban_house", true, false) as Button).text)
				var labels := ""
				for c in ls.find_children("*", "Label", true, false):
					labels += (c as Label).text + "\n"
				check(labels.contains("your own kit stays here") and labels.contains("Nothing you own is at risk"), "the tab explains the rules")
				check(labels.contains("Runs 0    Best round 0"), "and shows your record")
				money0 = p.money
				P.store_player(lv.player)
				kit0 = JSON.stringify(P.load_profile(p.id).equipment)
				P.zombie_seed = 4242
				check(_press(ls, "Zombies_suburban_house"), "pressing a map starts a run there")
				state = "run1"
		"run1":
			if _ready_scene("suburban_house.gd"):
				var lv = _scene()
				var zr = lv.zombie_run
				var pl = lv.player
				check(zr != null and lv.zombies and lv.layout_seed == 4242, "the house loads as a Zombies run")
				check(lv.enemies.is_empty() and lv.caches.is_empty() and lv.bonus == null, "nobody's home: no hostiles, no caches, no bonus")
				check(lv.is_indoor_point(pl.global_position + Vector3(0, 1.0, 0)), "you start inside")
				var eq: Equipment = pl.character.equipment
				var gun: InvItem = eq.get_weapon("sidearm")
				check(gun != null and gun.def.weapon_id == "m1911" and eq.get_weapon("melee") != null and eq.get_weapon("primary") == null, "with a 1911 and a knife")
				check(gun != null and _mags(pl, gun) == 4 and gun.wpn_chamber != null, "loaded, four spare magazines (%d)" % (_mags(pl, gun) if gun else -1))
				check(eq.get_slot("vest") != null and eq.get_slot("back") != null, "a rig and a pack to carry what you buy")
				check(ZK.grenades(pl) == 2, "and two grenades (%d)" % ZK.grenades(pl))
				var bad: Array = []
				for id: String in ZK.WALL.keys() + ZK.BOX.keys():
					if WeaponDB.weapon(id).is_empty() or ItemDB.get_def(id) == null:
						bad.append(id)
						continue
					var built: Dictionary = ZK.make_gun(id)
					var g0: InvItem = built.item
					if g0.wpn_mag == null or (built.spares as Array).is_empty() or (g0.wpn_chamber == null and String(WeaponDB.weapon(id).get("action", "")) != "revolver" and not g0.wpn_mag.def.mag_tube):
						bad.append(id)
				check(bad.is_empty(), "every gun on the walls and in the box (%d) is a real one, and comes loaded with spares%s" % [ZK.WALL.size() + ZK.BOX.size(), "" if bad.is_empty() else ": NOT " + ", ".join(bad)])
				var saved: Profile = P.load_profile(p.id)
				check(JSON.stringify(saved.equipment) == kit0, "your own kit is saved at home, untouched")
				check(bool(saved.in_mission.get("zombies", false)) and int(saved.zombies.runs) == 1, "the save knows you're on a run")
				check(zr.points == 500 and zr.phase == "intro" and zr.round_no == 0, "500 points, and a moment before round 1")
				# --- the place
				check(zr.barricades.size() >= 2, "the ways in are boarded up (%d)" % zr.barricades.size())
				check(zr.barricades.all(func(b): return b.boards == b.max_boards and b.boards >= 3), "every board on")
				var doors: Array = zr.barricades.filter(func(b): return not b.is_window)
				var windows: Array = zr.barricades.filter(func(b): return b.is_window)
				check(doors.size() >= 1, "outside doorways (%d) and windows (%d)" % [doors.size(), windows.size()])
				check(windows.all(func(b): return b.link != null and b.sill > 0.3), "a window's boards have a way in behind them")
				var out_ok := true
				for b in zr.barricades:
					if lv.is_indoor_point(b.global_position + b.out_dir * 1.0 + Vector3(0, 1.0, 0)) or not lv.is_indoor_point(b.global_position - b.out_dir * 1.0 + Vector3(0, 1.0, 0)):
						out_ok = false
				check(out_ok, "each faces outside")
				check(zr.wall_buys.size() >= 4, "guns on the walls (%d)" % zr.wall_buys.size())
				check(zr.box != null, "a mystery box")
				var kinds: Array = zr.machines.map(func(m): return m.kind)
				check(kinds.has("thick_hide") and kinds.has("last_stand") and kinds.has("upgrade"), "machines: %s" % ", ".join(kinds))
				var ids := {}
				for wb in zr.wall_buys:
					ids[wb.gun_id] = true
				check(ids.size() == zr.wall_buys.size(), "no gun on two walls")
				var spread := true
				var things: Array = zr.wall_buys + zr.machines + [zr.box]
				for i in things.size():
					for j in range(i + 1, things.size()):
						if (things[i] as Node3D).global_position.distance_to((things[j] as Node3D).global_position) < 1.5:
							spread = false
				check(spread, "nothing on top of anything else")
				check(lv.extract_point != null and lv.extract_point.prompt().contains("round 5") and not lv.extract_point.ready_to_go(), "the exfil: '%s'" % lv.extract_point.prompt())
				check(String(lv._hud.objective_text).contains("Round 1 in"), "the HUD counts down to round 1: '%s'" % lv._hud.objective_text)
				# --- the numbers
				check(zr.count_for(1) == 6 and zr.count_for(5) == 24 and zr.count_for(12) == 39, "more every round (6, 24 by round 5)")
				check(zr.pace_for(1, 0.0) == 0 and zr.pace_for(2, 0.0) == 0 and zr.pace_for(3, 0.0) == 1 and zr.pace_for(6, 0.0) == 2, "they shamble for two rounds, jog from 3, run from 6")
				check(zr.toughness_for(1) == 1.0 and zr.toughness_for(10) > 2.5, "and take more as the rounds go up")
				check(P.zombies_pay(5, true) == 750 and P.zombies_pay(5, false) == 375 and P.zombies_pay(3, true) == 300 and P.zombies_pay(10, true) == 1500, "pay: $100 a round, $250 for each fifth, half if you go down")
				zr.phase_t = 0.05
				wait = 0
				state = "round1"
		"round1":
			var lv = _scene()
			var zr = lv.zombie_run
			wait += 1
			if zr.zombies.size() >= 2 or wait > 600:
				check(zr.round_no == 1 and zr.phase == "round", "round 1 starts")
				check(zr.zombies.size() >= 2, "and the dead start coming (%d up, %d to come)" % [zr.zombies.size(), zr.to_spawn])
				check(zr.left() == 6, "six of them this round")
				var z = zr.zombies[0]
				z1 = z
				check(z.has_method("become") and z.has_method("take_blast") and z.pace == 0 and z.toughness == 1.0 and z.weapon_item == null, "a shambler with nothing in its hands")
				check(lv.enemies.has(z), "the level counts it")
				check(z.model.appearance.skin_tone.g > z.model.appearance.skin_tone.r, "grey-green")
				check(z.prompt() == "" and z.awareness == 1.0, "it knows where you are")
				hp0 = z.global_position.distance_to(lv.player.global_position)
				wait = 0
				state = "coming"
		"coming":
			var lv = _scene()
			var zr = lv.zombie_run
			wait += 1
			var torn := 0
			for b in zr.barricades:
				torn += b.torn
			var closer: bool = is_instance_valid(z1) and z1.global_position.distance_to(lv.player.global_position) < hp0 - 1.5
			if (torn > 0 and closer) or wait > 60 * 40:
				check(closer, "they come for you")
				check(torn > 0, "pulling the boards off on the way (%d)" % torn)
				# --- points
				var pl = lv.player
				lv.player.vitals.damage.immortal = true
				for z in zr.zombies:
					z.global_position = z.global_position    # (where they are is fine)
				var z = zr.zombies[0]
				var pts: int = zr.points
				_shoot(z, pl, "thorax", 10.0)
				check(zr.points == pts + 10 and not z.dead, "a hit pays 10")
				check(is_equal_approx(float(DamageModel.ZONES.thorax.max) - float(z.damage.hp.thorax), 10.0), "a body hit does what it does in round 1")
				z.toughness = 2.0
				_shoot(z, pl, "stomach", 20.0)
				check(is_equal_approx(float(DamageModel.ZONES.stomach.max) - float(z.damage.hp.stomach), 10.0), "a tougher one takes half of it")
				z.toughness = 5.0
				pts = zr.points
				var k: int = zr.kills
				_shoot(z, pl, "head", 5.0, true)
				check(z.dead and zr.kills == k + 1 and zr.headshots == 1, "through the brain it drops, however tough")
				check(zr.points == pts + 100, "a headshot kill pays 100 (%d)" % (zr.points - pts))
				check(not zr.zombies.has(z) and not z.is_in_group("interactable"), "down, and not a body to search")
				var z2 = zr.zombies[0]
				pts = zr.points
				for i in 12:
					if not z2.dead:
						_shoot(z2, pl, "thorax", 40.0)
				check(z2.dead and z2.killed_by == "body", "body shots kill too")
				check(zr.points >= pts + 60, "a kill pays 60")
				z1 = z
				wait = 0
				state = "bodies"
		"bodies":
			var lv = _scene()
			var zr = lv.zombie_run
			wait += 1
			if wait > int(zr.BODY_TIME * 60.0) + 30:
				check(not is_instance_valid(z1) or z1.is_queued_for_deletion(), "the bodies are cleared away")
				# --- a claw, and mending
				var pl = lv.player
				_clear(zr)
				pl.vitals.damage.immortal = false
				var zz = zr.spawn(pl.global_position - pl.global_transform.basis.z * 0.9)
				z1 = zz
				hp0 = pl.vitals._hp_missing()
				wait = 0
				state = "clawed"
		"clawed":
			var lv = _scene()
			var pl = lv.player
			wait += 1
			if pl.vitals._hp_missing() > hp0 + 1.0 or wait > 60 * 8:
				var took: float = pl.vitals._hp_missing() - hp0
				check(is_equal_approx(took, z1.CLAW_DAMAGE), "it claws you: %.0f HP" % took)
				check(not pl.vitals.dead and float(pl.vitals.damage.hp.head) == float(DamageModel.ZONES.head.max), "not at your head")
				_clear(lv.zombie_run)
				wait = 0
				state = "mending"
		"mending":
			var lv = _scene()
			var pl = lv.player
			wait += 1
			if wait == int(lv.zombie_run.REGEN_DELAY * 60.0) - 30:
				check(pl.vitals._hp_missing() > 10.0, "hurt stays hurt for a few seconds")
			if pl.vitals._hp_missing() <= 0.0 or wait > 60 * 20:
				check(pl.vitals._hp_missing() <= 0.0 and pl.vitals.damage.external_bleed_rate() <= 0.0, "left alone, you mend (%.1f s)" % (wait / 60.0))
				_buying(lv)
				state = "box"
				wait = 0
		"box":
			var lv = _scene()
			var zr = lv.zombie_run
			wait += 1
			if zr.box.state == "ready" or wait > 60 * 6:
				var pl = lv.player
				check(zr.box.state == "ready" and ZK.BOX.has(zr.box.offer), "the box stops on a gun: %s" % zr.box.offer)
				check(zr.box.prompt().contains("take"), "'%s'" % zr.box.prompt())
				var offer: String = zr.box.offer
				zr.box.use(pl)
				check(ZK.held(pl, offer) != null and zr.box.state == "shut", "A takes it")
				_powers(lv)
				state = "to5"
				wait = 0
		"to5":
			var lv = _scene()
			var zr = lv.zombie_run
			wait += 1
			# Through rounds 1 to 5 by putting each round's dead down as they come.
			if zr.phase == "round":
				_clear(zr)
			elif zr.phase == "break" and not zr.exfil_open:
				zr.phase_t = 0.0
			if zr.exfil_open or wait > 60 * 30:
				var pl = lv.player
				check(zr.rounds_done == 5 and zr.exfil_open and zr.phase == "break", "after round 5 the exfil opens (round %d)" % zr.rounds_done)
				check(lv.extract_point.ready_to_go() and lv.extract_point.prompt().contains("$750"), "'%s'" % lv.extract_point.prompt())
				check(String(lv._hud.objective_text).contains("EXFIL OPEN"), "the HUD says so: '%s'" % lv._hud.objective_text)
				check(is_equal_approx(zr.phase_t, zr.EXFIL_TIME) or zr.phase_t > zr.EXFIL_TIME - 2.0, "for %d s" % int(zr.EXFIL_TIME))
				money0 = p.money
				lv.extract_point.use(pl)
				state = "home2"
		"home2":
			if _ready_scene("stash_house.gd"):
				var lv = _scene()
				check(p.money == money0 + 750, "paid $750 for five rounds")
				check(P.mission.is_empty() and p.in_mission.is_empty(), "back home")
				check(JSON.stringify(P.load_profile(p.id).equipment) == kit0, "and your own kit is as you left it")
				var eq: Equipment = lv.player.character.equipment
				check(eq.get_weapon("primary") == null and eq.get_slot("vest") == null, "nothing from the run came home with you")
				check(int(p.zombies.best.get("suburban_house", 0)) == 5 and int(p.zombies.kills) > 0 and P.zombies_best(p) == 5, "best round 5 is on your record")
				var note := _notice()
				check(note.contains("after round 5") and note.contains("$750") and note.contains("XP"), "'%s'" % note.split("\n")[0])
				check(int(p.stats.deaths) == 0 and int(p.stats.missions) == 0, "it isn't a job: the job record is untouched")
				var ls = lv.laptop_screen
				ls.open(lv.player)
				_press(ls, "Tab_zombies")
				check((ls.find_child("Zombies_suburban_house", true, false) as Button).text.contains("best: round 5"), "the laptop shows it")
				ls.close()
				# --- an Ironman goes down
				p = P.create("Iron Zed", Appearance.new(), true)
				P.play(p)
				state = "home3"
		"home3":
			if _ready_scene("stash_house.gd") and P.current == p and _scene().player != null and wait >= 0:
				var lv = _scene()
				if lv.laptop_screen == null or P.current.name != "Iron Zed":
					return false
				var ls = lv.laptop_screen
				ls.open(lv.player)
				_press(ls, "Tab_zombies")
				var labels := ""
				for c in ls.find_children("*", "Label", true, false):
					labels += (c as Label).text + "\n"
				check(labels.contains("Ironman or not"), "an Ironman is told it's safe")
				kit0 = JSON.stringify(P.load_profile(p.id).equipment)
				money0 = p.money
				P.zombie_seed = 4242
				_press(ls, "Zombies_suburban_house")
				state = "run2"
		"run2":
			if _ready_scene("suburban_house.gd"):
				var lv = _scene()
				var zr = lv.zombie_run
				var pl = lv.player
				# Two rounds survived, then they get you.
				zr.start_round()
				_clear(zr)
				zr.end_round()
				zr.start_round()
				_clear(zr)
				zr.end_round()
				zr.start_round()
				check(zr.rounds_done == 2 and zr.round_no == 3, "two rounds survived, into the third")
				pl.vitals.take_hit({zone = "thorax", damage = 999.0, result = "stopped", wound_ratio = 1.0, depth_mm = 50.0, position = pl.global_position + Vector3(0, 1.3, 0),
					normal = Vector3.UP, collider = null, exit_pos = null, direction = Vector3.FORWARD})
				check(pl.vitals.dead, "they get you")
				check(FileAccess.file_exists(P.dir + p.id + ".json") and P.current == p and not p.dead, "the Ironman lives")
				check(p.money == money0 + 100, "half pay for two rounds: $100")
				check(int(p.zombies.best.get("suburban_house", 0)) == 2, "round 2 on the record")
				check(P.notice.contains("The dead got you") and P.notice.contains("round 3"), "'%s'" % P.notice.split("\n")[0])
				lv._hud._update_body()
				check(String(lv._hud._death.text).contains("THE DEAD GOT YOU") and String(lv._hud._death.text).contains("$100"), "the death screen says what you made")
				check(JSON.stringify(P.load_profile(p.id).equipment) == kit0, "the kit at home is untouched")
				P.after_death()
				state = "home4"
		"home4":
			if _ready_scene("stash_house.gd"):
				check(P.current == p and P.mission.is_empty(), "A takes you home")
				# --- the game closes in the middle of a run
				var lv = _scene()
				P.zombie_seed = 4242
				P.start_zombies("suburban_house", lv.player)
				state = "run3"
		"run3":
			if _ready_scene("suburban_house.gd"):
				var saved: Profile = P.load_profile(p.id)
				check(bool(saved.in_mission.get("zombies", false)), "mid-run, the save says so")
				P.notice = ""
				P.mission = {}
				P.play(saved)
				p = saved
				state = "home5"
		"home5":
			if _ready_scene("stash_house.gd"):
				check(p.in_mission.is_empty() and JSON.stringify(p.equipment) == kit0, "a run the game closed on costs nothing")
				check(_notice().contains("Zombies run") and int(p.stats.deaths) == 0, "'%s'" % _notice().split("\n")[0])
				print("FAILS: %d" % fails)
				quit(1 if fails else 0)
	return false


## Everything the points buy.
func _buying(lv) -> void:
	var zr = lv.zombie_run
	var pl = lv.player
	# --- a wall gun
	var wb = zr.wall_buys[0]
	for w in zr.wall_buys:
		if ItemDB.get_def(w.gun_id).weapon_slot == "primary":
			wb = w
			break
	zr.points = wb.cost - 10
	check(wb.prompt().contains("buy the") and wb.prompt().contains(str(wb.cost)) and wb.prompt().contains("you have"), "'%s'" % wb.prompt())
	wb.use(pl)
	check(ZK.held(pl, wb.gun_id) == null and zr.points == wb.cost - 10, "not enough points: no sale")
	zr.points = 5000
	wb.use(pl)
	var g: InvItem = ZK.held(pl, wb.gun_id)
	check(g != null and zr.points == 5000 - wb.cost, "enough: the %s is yours for %d" % [ZK.name_of(wb.gun_id), wb.cost])
	check(g != null and pl.active_weapon == "rifle" and pl.firearm.gun == g, "and in your hands")
	check(g != null and (g.wpn_chamber != null or String(WeaponDB.weapon(wb.gun_id).action) == "revolver") and g.wpn_mag != null, "loaded")
	check(pl.character.equipment.get_weapon("sidearm") != null, "the 1911 stays on your hip")
	check(wb.prompt().contains("ammunition") and wb.prompt().contains(str(wb.ammo_cost())), "now the wall sells its ammunition: '%s'" % wb.prompt())
	# Empty it, then buy ammunition.
	if g.wpn_mag.def.mag_tube:
		while g.wpn_mag.tube_pop() != null:
			pass
	else:
		g.wpn_mag.mag_count = 0
	g.wpn_chamber = null
	var pts: int = zr.points
	wb.use(pl)
	var full: bool = g.wpn_mag.tube_full() if g.wpn_mag.def.mag_tube else g.wpn_mag.mag_count == g.wpn_mag.def.mag_capacity
	check(zr.points == pts - wb.ammo_cost() and full, "half price fills it back up")
	# --- the machines
	for m in zr.machines:
		if m.kind == "upgrade":
			continue
		zr.points = 10000
		check(m.prompt().contains(ZK.PERKS[m.kind].name) and m.prompt().contains(str(m.cost())), "'%s'" % m.prompt())
		m.use(pl)
		check(zr.has_perk(m.kind) and pl.run_perks.has(m.kind) and zr.points == 10000 - m.cost(), "%s bought" % ZK.PERKS[m.kind].name)
		m.use(pl)
		check(zr.points == 10000 - m.cost(), "only once")
	# (Any a small house had no wall for: straight from the run.)
	for id: String in ZK.PERKS:
		if not zr.has_perk(id):
			zr.points = 10000
			zr.buy_perk(id, pl)
	check(zr.claw_mult() == 0.5, "Thick Hide: their hits do half")
	check(is_equal_approx(pl.firearm._reload_k() / pl.firearm._handling(), 1.6), "Speed Reload: reloads 1.6x as fast")
	pl._exert(0.016)
	check(is_equal_approx(pl.stamina.drain_k, 0.5 * pl.perks.pick("sprinter", 1.4, 1.0)), "Long Legs: sprinting costs half")
	var zz = zr.spawn(pl.global_position + Vector3(6, 0, 0))
	zz.toughness = 1.0
	_shoot(zz, pl, "stomach", 10.0)
	check(is_equal_approx(float(DamageModel.ZONES.stomach.max) - float(zz.damage.hp.stomach), 13.3), "Heavy Hitter: a third harder")
	# --- the upgrade bench
	var up = null
	for m in zr.machines:
		if m.kind == "upgrade":
			up = m
	zr.points = 6000
	if up:
		up.use(pl)
	else:
		zr.buy_upgrade(pl)
	check(ZK.upgraded(g) and zr.points == 1000, "the upgrade bench: 5,000 points")
	check(g.finish() == "gold" and g.full_name().contains("Gold"), "it looks the part: %s" % g.full_name())
	var before: float = float(zz.damage.hp.stomach)
	_shoot(zz, pl, "stomach", 10.0)
	check(is_equal_approx(before - float(zz.damage.hp.stomach), 10.0 * 1.33 * ZK.UPGRADE_DAMAGE), "and hits %.1fx as hard" % ZK.UPGRADE_DAMAGE)
	zr.points = 6000
	zr.buy_upgrade(pl)
	check(zr.points == 6000, "a gun's upgraded once")
	# --- Last Stand
	check(pl.vitals.last_stand, "Last Stand is waiting")
	pl.vitals.take_hit({zone = "thorax", damage = 999.0, result = "stopped", wound_ratio = 1.0, depth_mm = 50.0, position = pl.global_position + Vector3(0, 1.3, 0),
		normal = Vector3.UP, collider = null, exit_pos = null, direction = Vector3.FORWARD})
	check(not pl.vitals.dead and not pl.vitals.last_stand and pl.vitals.down_t > 0.0, "what would have killed you puts you on the floor instead")
	check(zr.can_rebuy_last_stand(), "and the machine will sell you another")
	pl.vitals.down_t = 0.0
	pl.vitals.damage.reset()
	_clear(zr)
	# --- a barricade
	var b = zr.barricades[0]
	b.fill()
	b.tear()
	b.tear()
	check(b.boards == b.max_boards - 2 and b.prompt().contains("put a board back"), "boards come off: '%s'" % b.prompt())
	var pts2: int = zr.points
	b.use(pl)
	check(b.boards == b.max_boards - 1 and zr.points == pts2 + 10, "A puts one back for 10 points")
	b.use(pl)
	check(b.boards == b.max_boards - 1, "one at a time")
	var zb = zr.spawn(b.global_position + b.out_dir * 1.0)
	check(zr.boards_near(zb) == b, "one of them outside it stops at the boards")
	b.boards = 0
	check(zr.boards_near(zb) == null, "and not once they're gone")
	b.fill()
	_clear(zr)
	# --- the box
	zr.points = 940
	zr.box.use(pl)
	check(zr.box.state == "shut" and zr.points == 940, "the box wants 950")
	zr.points = 1000
	zr.box.use(pl)
	check(zr.box.state == "rolling" and zr.points == 50, "paid: it rolls")


## Every power-up.
func _powers(lv) -> void:
	var zr = lv.zombie_run
	var pl = lv.player
	_clear(zr)
	var g: InvItem = pl.firearm.gun
	if g.wpn_mag and not g.wpn_mag.def.mag_tube:
		g.wpn_mag.mag_count = 1
	var pu = zr.drop(pl.global_position + Vector3(3, 0, 0), "max_ammo")
	check(pu.is_inside_tree() and pu.kind == "max_ammo", "a power-up on the floor")
	pu.take(pl)
	check(g.wpn_mag.tube_full() if g.wpn_mag.def.mag_tube else g.wpn_mag.mag_count == g.wpn_mag.def.mag_capacity, "Max Ammo fills your guns")
	for gr: InvGrid in pl.character.equipment.grids(true):
		for e: Dictionary in gr.entries.duplicate():
			if (e.item as InvItem).def.id == "m67":
				gr.remove(e.item)
	check(ZK.grenades(pl) == 0, "grenades thrown")
	zr.round_no = 2
	zr.start_round()
	check(ZK.grenades(pl) == 2, "a new round makes them up to two again")
	zr.round_no = 0
	zr.phase = "break"
	zr.phase_t = 999.0
	zr.drop(pl.global_position, "double_points").take(pl)
	var pts: int = zr.points
	zr.award(10)
	check(zr.points == pts + 20 and zr.double_t > 29.0, "Double Points: twice the points for 30 s")
	zr.double_t = 0.0
	zr.drop(pl.global_position, "insta_kill").take(pl)
	var z = zr.spawn(pl.global_position + Vector3(5, 0, 0))
	z.toughness = 9.0
	_shoot(z, pl, "leg_l", 1.0)
	check(z.dead and zr.insta_kill(), "Insta-Kill: anything kills")
	zr.insta_t = 0.0
	for i in 3:
		zr.spawn(pl.global_position + Vector3(5 + i, 0, 2))
	pts = zr.points
	var k: int = zr.kills
	zr.drop(pl.global_position, "nuke").take(pl)
	check(zr.zombies.is_empty() and zr.kills == k + 3 and zr.points == pts + 400, "Nuke: they all go down, +400")
	var b = zr.barricades[0]
	b.tear()
	b.tear()
	pts = zr.points
	zr.drop(pl.global_position, "carpenter").take(pl)
	check(b.boards == b.max_boards and zr.points == pts + 200, "Carpenter: every board back, +200")
	check(String(zr.hud_lines()).contains("ROUND") and String(zr.hud_lines()).contains("points") and String(zr.hud_lines()).contains("Thick Hide"), "the HUD: %s" % String(zr.hud_lines()).replace("\n", " | "))
	# Back to a clean round 1 for what follows.
	_clear(zr)
