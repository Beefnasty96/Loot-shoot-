extends SceneTree
## The 27 newer bonus objectives, each in a real house with its hostiles: what loses it on
## the spot (sprinting, a burst, an aimed shot, too much weight, the wrong one dying
## first), and what it makes of your kills at the extraction (which gun, how far, how fast,
## how many headshots, how much of what you fired hit).
## Run: godot --headless --fixed-fps 60 -s tools/tests/bonus_more_test.gd

const SCENE := "res://scenes/suburban_house.tscn"

var fails := 0
var rs
var f := 0
var stage := 0
var pl
var bal
var t := {}
var foes: Array = []


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _load(seed_v: int) -> void:
	if rs:
		rs.free()
	t.clear()
	rs = load(SCENE).instantiate()
	rs.layout_seed = seed_v
	rs.want_plan = "block"          # (the kills below go by who is in that house)
	rs.spawn_enemies = true
	root.add_child(rs)
	f = 0


func _initialize() -> void:
	_load(2468)


func _track(ids: Array) -> void:
	for id: String in ids:
		var b := MissionBonus.new(id, "suburban_house")
		rs.add_child(b)
		t[id] = b


func _hitbox(e: Node) -> Hitbox:
	return e.find_children("*", "Hitbox", true, false)[0] as Hitbox


## One of your rounds into `e` (a bullet of its own), for every tracker.
func _hit(e: Node, pellets := 1) -> void:
	var ammo := AmmoType.new()
	ammo.pellets = pellets
	_impact({shooter = pl.get_rid(), collider = _hitbox(e), bullet = randi(), ammo = ammo})


## (Straight to the trackers: a made-up impact has none of what the HUD and the hostiles read.)
func _impact(info: Dictionary) -> void:
	for id: String in t:
		t[id]._on_impact(info)


func _fire(n := 1) -> void:
	for i in n:
		bal.gunshot.emit(pl.global_position, pl.get_rid(), 1.0)


## `e` dies by your hand: with what, from how far, hit where.
func _kill(e: Node, kind: String, id: String, dist := 5.0, zone := "thorax") -> void:
	e.set_meta("bonus_by", {kind = kind, id = id, optic = false, quiet = false, dist = dist})
	e.killed_zone = zone
	e.die()


func _why(id: String) -> String:
	var r: Dictionary = t[id].result()
	return "done" if r.done else String(r.why)


func _done(id: String) -> bool:
	return bool(t[id].result().done)


func _physics_process(_d: float) -> bool:
	f += 1
	if f < 25:
		return false
	if f > 25:
		if f == 25 + 20:
			return _after()
		return false
	pl = rs.player
	bal = root.get_node("/root/Ballistics")
	foes = rs.enemies.duplicate()
	for e in foes:
		e.set_physics_process(false)
		e.set_process(false)
	match stage:
		0:
			_statics()
			_rules()
		1:
			_kills_a()
		2:
			_kills_b()
	return false


func _after() -> bool:
	match stage:
		0:
			_rules_after()
		1:
			_kills_a_after()
		2:
			_kills_b_after()
			print("FAILS: %d" % fails)
			quit(1 if fails > 0 else 0)
			return true
	stage += 1
	_load([2468, 1357, 8642][stage])
	return false


func _statics() -> void:
	var tiers := {1: 0, 2: 0, 3: 0}
	var ok := true
	for id: String in MissionBonus.ALL:
		var b: Dictionary = MissionBonus.ALL[id]
		tiers[int(b.tier)] += 1
		ok = ok and String(b.name) != "" and String(b.text).length() > 10
		for g: String in b.get("guns", []):
			ok = ok and not WeaponDB.weapon(g).is_empty()
	check(ok and MissionBonus.ALL.size() == 42, "%d bonuses: %d easy, %d hard, %d brutal, every gun they name a real one" % [MissionBonus.ALL.size(), tiers[1], tiers[2], tiers[3]])
	var names := {}
	for id: String in MissionBonus.ALL:
		names[MissionBonus.ALL[id].name] = true
	check(names.size() == MissionBonus.ALL.size(), "no two share a name")
	var q := MissionBonus.time_limit("suburban_house", "quick")
	var b := MissionBonus.time_limit("suburban_house", "blitz")
	check(b < q and b >= 150.0 and MissionBonus.board_line({type = "mall", seed = 1, bonus = "blitz"}).contains("within "),
		"Blitz gives %s where In and out gives %s" % [MissionBonus.clock_text(b), MissionBonus.clock_text(q)])
	check(MissionBonus.pay("one_shot", "bank").cash > MissionBonus.pay("deadeye", "bank").cash and MissionBonus.pay("deadeye", "bank").cash > MissionBonus.pay("sharp", "bank").cash,
		"brutal pays more than hard, hard more than easy")


# ------------------------------------------------------------------ lost on the spot

func _rules() -> void:
	_track(["no_sprint", "semi_only", "hipfire", "light", "iron_will", "blitz", "sharp", "deadeye", "one_shot", "loot_all"])
	check(foes.size() >= 4 and rs.caches.size() >= 1, "a house with %d hostiles and %d cache%s" % [foes.size(), rs.caches.size(), "" if rs.caches.size() == 1 else "s"])
	var fa = pl.firearm
	check(fa != null and fa.gun != null, "you've a gun in your hand")
	# Semi, from the hip: nothing lost.
	fa.mode = "semi"
	pl.aiming = false
	_fire()
	check(not t.semi_only.failed and not t.hipfire.failed, "a shot on semi from the hip loses neither Trigger discipline nor From the hip")
	pl.aiming = true
	_fire()
	check(t.hipfire.failed and t.hipfire.why.contains("sights"), "an aimed shot loses From the hip (%s)" % t.hipfire.why)
	pl.aiming = false
	fa.mode = "auto"
	_fire()
	check(t.semi_only.failed and t.semi_only.why.contains("full auto"), "a shot on auto loses Trigger discipline (%s)" % t.semi_only.why)
	fa.mode = "semi"
	# On target: 3 shots so far, none hit. Two rifle hits and half a shell's pellets.
	_hit(foes[0])
	var one := AmmoType.new()
	var twice := randi()
	_impact({shooter = pl.get_rid(), collider = _hitbox(foes[0]), bullet = twice, ammo = one})
	_impact({shooter = pl.get_rid(), collider = _hitbox(foes[0]), bullet = twice, ammo = one})       # through the arm, into the chest
	for i in 4:
		_hit(foes[1], 8)
	_impact({shooter = foes[1].get_rid(), collider = _hitbox(foes[0]), bullet = randi(), ammo = one})        # (not yours)
	check(t.sharp.shots == 3 and absf(t.sharp.on_target - 2.5) < 0.001, "on target: 2 bullets and half a shell of 3 fired (%.1f); one bullet through two parts of him counts once" % t.sharp.on_target)
	check(_done("sharp") and _done("deadeye"), "83%% on target: Sharpshooter and Deadeye both stand")
	_fire()
	check(_done("sharp") and _why("deadeye").contains("62% on target") or _why("deadeye").contains("63% on target"), "a miss makes it 2.5 of 4: Sharpshooter still, Deadeye not (%s)" % _why("deadeye"))
	check(_done("one_shot") == (foes.size() >= 4), "One shot, one kill: %d rounds for %d hostiles" % [t.one_shot.shots, foes.size()])
	for i in foes.size():
		_fire()
	check(not _done("one_shot") and _why("one_shot").contains("rounds for"), "more rounds than hostiles loses it (%s)" % _why("one_shot"))
	check(t.sharp.hud_text().contains("% on target"), "HUD: '%s'" % t.sharp.hud_text())
	# Caches.
	check(not _done("loot_all") and t.loot_all.hud_text().contains("(0 / %d)" % rs.caches.size()), "Finders keepers: %s, '%s'" % [_why("loot_all"), t.loot_all.hud_text()])
	for c in rs.caches:
		c.searched = true
	check(_done("loot_all"), "every cache opened: done")
	# Sprinting, the clock, weight, meds (looked at over the next frames).
	pl.sprinting = true
	t.no_sprint._process(0.0)
	pl.sprinting = false
	t.blitz.clock = MissionBonus.time_limit("suburban_house", "blitz") + 1.0
	pl.vitals.treated.emit("IFAK: 1 bleed stopped")
	var eq = pl.character.equipment
	check(pl.carried_weight() < MissionBonus.LIGHT and not t.light.failed, "you start out light (%.1f lb of the 30 allowed)" % (pl.carried_weight() / 0.45359237))
	for i in 40:
		if pl.carried_weight() > MissionBonus.LIGHT + 0.5:
			break
		if not eq.store(InvItem.rifle(AmmoDB.get_ammo("556_1_m193"), 30)):
			eq.arm(InvItem.rifle(AmmoDB.get_ammo("556_1_m193"), 30))
			eq.equip(GearInstance.create("plate_carrier"))
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			Armor.dress(eq, rng)
			break


func _rules_after() -> void:
	check(t.no_sprint.failed, "sprinting loses Steady pace (%s)" % t.no_sprint.why)
	check(t.blitz.failed and t.blitz.why == "out of time", "Blitz runs out of time")
	check(t.iron_will.failed, "Iron will: lost to %s" % t.iron_will.why)
	check(t.light.failed and pl.carried_weight() > MissionBonus.LIGHT, "Featherweight at %.1f lb: %s" % [pl.carried_weight() / 0.45359237, t.light.why if t.light.failed else "kept"])


# ------------------------------------------------------------------ what your kills were

func _kills_a() -> void:
	_track(["period", "wheelgun", "bolt", "one_gun", "close", "mixed", "boom", "demolition", "headhunter", "surgeon", "clean", "leader_head", "first_blade", "double", "triple"])
	# The first with the knife, up close.
	_kill(foes[0], "knife", "knife", 1.0, "head")


func _kills_a_after() -> void:
	check(not t.first_blade.failed and _done("first_blade"), "Icebreaker: the first kill with the knife")
	check(_why("period").contains("knife") and _why("bolt").contains("knife"), "a knife kill isn't a period gun or a bolt action (%s)" % _why("period"))
	check(_done("one_gun") and _done("close") and _done("headhunter") and _done("clean"), "one knife kill to the head, from a yard: Old faithful, Up close, Headhunter and Clean work all stand")
	check(not _done("double") and _why("double").contains("within 3"), "One-two: %s" % _why("double"))
	# Two more a second apart with the Garand from across the yard, body shots.
	_kill(foes[1], "rifle", "garand", 20.0)
	for id: String in t:
		t[id].clock += 1.0
		t[id]._note_deaths()
	_kill(foes[2], "rifle", "garand", 20.0)
	for id: String in t:
		t[id]._note_deaths()
	check(_done("double") and t.double.best_streak(3.0) >= 2 and t.double.hud_text().ends_with("- done"), "two within a second: One-two done ('%s')" % t.double.hud_text())
	check(not _done("triple") or t.triple.best_streak(5.0) >= 3, "Hat trick so far: %d within 5 s" % t.triple.best_streak(5.0))
	check(_why("one_gun").contains("more than one"), "a second weapon loses Old faithful")
	check(_why("close") == "a kill from too far off", "65 ft is too far for Up close")
	check(_why("headhunter").contains("1 headshot of 3 kills") and _why("clean").contains("1 headshot of 3"), "Headhunter and Clean work: %s" % _why("headhunter"))
	check(_why("surgeon").contains("knife") or _why("surgeon").contains("rifle"), "Surgeon wants a pistol (%s)" % _why("surgeon"))
	check(t.mixed.hud_text().contains("(2 / 3)") and not _done("mixed"), "Variety pack: '%s'" % t.mixed.hud_text())
	# A blast gets a fourth (the real thing: Enemy.take_blast marks it).
	if foes.size() > 3:
		foes[3].take_blast(400.0, Vector3.FORWARD)
		if not foes[3].dead:
			foes[3].die()
		for id: String in t:
			t[id]._note_deaths()
		check(_done("mixed"), "knife, rifle and a blast: Variety pack done")
		check(t.boom.hud_text().contains("(1 / 3)") and _why("boom").contains("1 kill of 3"), "Fire in the hole: %s" % _why("boom"))
		check(_why("demolition").contains("knife") or _why("demolition").contains("rifle"), "Demolition wants nothing but blasts (%s)" % _why("demolition"))
		check(t.triple.best_streak(5.0) >= 3 and _done("triple"), "three within 5 s: Hat trick")
	check(_why("leader_head").contains("still alive") or rs.enemies.filter(func(e): return e.rank == "leader")[0].dead, "Message sent, with the leader not yet down: %s" % _why("leader_head"))
	check(_why("wheelgun").contains("the knife") or _why("wheelgun").contains("Garand"), "Cowboy up names what broke it: %s" % _why("wheelgun"))


func _kills_b() -> void:
	_track(["leader_first", "leader_last", "leader_head", "period", "wheelgun", "bolt", "first_blade", "one_gun"])
	var lead = rs.enemies.filter(func(e): return e.rank == "leader")
	check(lead.size() == 1, "one leader in the house")
	# Someone else first.
	var other = foes.filter(func(e): return e.rank != "leader")
	_kill(other[0], "rifle", "marlin1894", 6.0)


func _kills_b_after() -> void:
	var lead = rs.enemies.filter(func(e): return e.rank == "leader")[0]
	var other = foes.filter(func(e): return e.rank != "leader")
	check(t.leader_first.failed and t.leader_first.why.contains("someone else"), "Decapitation is lost when someone else dies first (%s)" % t.leader_first.why)
	check(t.first_blade.failed, "Icebreaker is lost when the first kill is with a gun (%s)" % t.first_blade.why)
	check(_done("period") and _done("wheelgun") and _done("bolt") and _done("one_gun"), "a Marlin kill suits Period piece, Cowboy up, One at a time and Old faithful")
	_kill(lead, "pistol", "python", 6.0, "head")
	for id: String in t:
		t[id]._note_deaths()
	check(t.leader_last.failed == (other.size() > 1), "Best for last: the leader going with others still up loses it (%s)" % t.leader_last.why)
	check(_done("leader_head"), "Message sent: the leader, to the head")
	check(_done("wheelgun") and _done("period") == false and _why("period").contains("Python"), "the Python's a wheel gun but not a period piece (%s)" % _why("period"))
	check(_why("bolt").contains("Python"), "nor a bolt action (%s)" % _why("bolt"))
	# Done right, on fresh trackers: him first for one, everyone else and then him for the other.
	var first := MissionBonus.new("leader_first", "suburban_house")
	var last := MissionBonus.new("leader_last", "suburban_house")
	rs.add_child(first)
	rs.add_child(last)
	first._died.clear()
	first._note_deaths()             # (it finds two already down: the wrong order for it)
	check(first.failed, "a leader who wasn't first can't be made first")
	for e in other:
		if not e.dead:
			_kill(e, "rifle", "marlin1894", 6.0)
	last._died.clear()
	last.deaths = 0
	last.failed = false
	# Best for last, replayed in the right order: the others, then him.
	for e in other:
		last._died[e] = [last.deaths, 1.0]
		last.deaths += 1
	last._note_deaths()
	check(not last.failed and bool(last.result().done), "everyone else, then the leader: Best for last done")
