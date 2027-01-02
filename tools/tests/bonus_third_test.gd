extends SceneTree
## The third batch of bonus objectives (27), in real houses with their hostiles: what
## loses each one on the spot (jumping, cover, a reload, running dry, a hostile firing),
## and what it makes of your kills at the extraction. Each is tried missed and done.
## Run: godot --headless --fixed-fps 60 -s tools/tests/bonus_third_test.gd

const NEW := ["in_face", "reach", "never_dry", "low", "no_jump", "both_guns", "knock", "open_ground", "unaware", "long_arm", "lights", "borrowed",
	"spree", "clockwork", "two_hits", "butcher", "first_word", "big_iron", "action_movie", "pump_only", "no_reload", "personal", "hitman", "dead_quiet",
	"double_trouble", "flawless", "whirlwind"]

var fails := 0
var rs
var pl
var bal
var t := {}
var foes: Array = []


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_go.call_deferred()


func ticks(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame


func _house(ids: Array, sd := 2468) -> void:
	if rs:
		rs.free()
	t.clear()
	rs = load("res://scenes/suburban_house.tscn").instantiate()
	rs.layout_seed = sd
	rs.want_plan = "block"
	rs.spawn_enemies = true
	root.add_child(rs)
	await ticks(30)
	pl = rs.player
	bal = root.get_node("/root/Ballistics")
	foes = rs.enemies.duplicate()
	for e in foes:
		e.set_physics_process(false)
		e.set_process(false)
	for id: String in ids:
		var b := MissionBonus.new(id, "suburban_house")
		rs.add_child(b)
		t[id] = b
	await ticks(1)


func _kill(e: Node, kind: String, id: String, extra := {}, zone := "thorax") -> void:
	var tag := {kind = kind, id = id, optic = false, quiet = false, dist = 5.0}
	tag.merge(extra, true)
	e.set_meta("bonus_by", tag)
	e.killed_zone = zone
	e.die()


func _fire(n := 1, by = null, loud := 1.0) -> void:
	for i in n:
		bal.gunshot.emit((by if by else pl).global_position, (by if by else pl).get_rid(), loud)


func _done(id: String) -> bool:
	return bool(t[id].result().done)


func _why(id: String) -> String:
	return String(t[id].result().why)


func _go() -> void:
	await process_frame
	# --- the list
	var ok := true
	for id: String in NEW:
		ok = ok and MissionBonus.ALL.has(id)
	check(ok and MissionBonus.ALL.size() == 69, "27 new ones, 69 in all")
	var long := []
	for id: String in MissionBonus.ALL:
		if String(MissionBonus.ALL[id].name).length() + MissionBonus.text_for(id, "mall").length() > 112:
			long.append(id)
	check(long.is_empty(), "all short enough for the laptop %s" % [long])
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var at_house := {}
	var at_mall := {}
	for i in 4000:
		at_house[MissionBonus.roll(rng, "suburban_house")] = true
		at_mall[MissionBonus.roll(rng, "mall")] = true
	check(not at_house.has("whirlwind") and at_mall.size() == 69 and at_house.size() == 68, "a house may not have five hostiles, so it never asks for a Whirlwind; a mall asks for anything")
	var duel := {}
	for i in 4000:
		duel[MissionBonus.roll_duel(rng)] = true
	check(duel.has("double_trouble") and not duel.has("spree") and not duel.has("personal") and not duel.has("butcher"), "duels get the ones that work against one man")

	# --- what loses it on the spot
	await _house(NEW)
	check(NEW.all(func(id): return not t[id].failed), "nothing's lost to begin with")
	_fire(1, pl)
	check(not t.first_word.failed and _done("first_word"), "First word: you fired first")
	_fire(1, foes[0])
	check(not t.first_word.failed and t.dead_quiet.failed, "then one of them does: First word stands, Not one shot's lost (%s)" % t.dead_quiet.why)
	check(t.hitman.failed, "a loud shot loses Hitman")
	pl.cover.active = true
	t.open_ground._process(0.0)
	pl.cover.active = false
	check(t.open_ground.failed, "cover loses Out in the open")
	pl.vault.active = true
	t.no_jump._process(0.0)
	pl.vault.active = false
	check(t.no_jump.failed and t.no_jump.why.contains("climbed"), "climbing loses Feet on the floor")
	var fa = pl.firearm
	fa.reloading = true
	t.no_reload._process(0.0)
	t.never_dry._process(0.0)
	check(t.no_reload.failed and not t.never_dry.failed, "reloading loses One load, not Never dry")
	fa.reloading = false
	fa.chambered = null
	fa.mag_count = 0
	t.never_dry._process(0.0)
	check(t.never_dry.failed, "running dry loses Never dry")
	t.two_hits._been_hit()
	t.two_hits._been_hit()
	check(t.two_hits.hits == 1, "a shell's pellets are one hit")
	t.two_hits._hit_frame = -1
	t.two_hits._been_hit()
	check(_done("two_hits") and t.two_hits.hud_text().contains("hit 2 of 2"), "Barely a scratch: two hits are allowed ('%s')" % t.two_hits.hud_text())
	t.two_hits._hit_frame = -1
	t.two_hits._been_hit()
	check(t.two_hits.failed, "three aren't")
	pl.vitals.hurt.emit({})
	check(t.flawless.failed, "one loses Flawless")
	# Doors and lights.
	check(not _done("knock") and not _done("lights"), "no doors or lights broken yet")
	var doors: Array = root.get_tree().get_nodes_in_group("door").filter(func(d): return rs.is_ancestor_of(d))
	doors[0].break_apart(Vector3.FORWARD, 1.0)
	check(not _done("knock") and t.knock.hud_text().contains("1 / 2"), "Knock knock: '%s'" % t.knock.hud_text())
	doors[1].break_apart(Vector3.FORWARD, 1.0)
	check(_done("knock"), "two doors down: done")
	var lamps: Array = rs.find_children("*", "LightFixture", true, false)
	check(lamps.size() >= 5, "the house has %d lights" % lamps.size())
	for i in 5:
		for twice in 2:
			t.lights._on_impact({shooter = pl.get_rid(), collider = lamps[i], bullet = randi()})
	check(t.lights.lights == 5 and _done("lights"), "Lights out: five, each counted once")
	# The clock.
	foes[0].die()
	t.clockwork._process(0.0)
	t.clockwork.clock += 59.0
	t.clockwork._process(0.0)
	check(not t.clockwork.failed and t.clockwork.hud_text().contains("s left"), "Keep it moving: '%s'" % t.clockwork.hud_text())
	t.clockwork.clock += 2.0
	t.clockwork._process(0.0)
	check(t.clockwork.failed, "a minute without one loses it")

	# --- what it makes of your kills: a good run
	await _house(NEW)
	check(foes.size() >= 4, "a house with %d hostiles" % foes.size())
	var first := "nobody yet: " + ", ".join(NEW.filter(func(id): return _done(id)))
	check(not _done("in_face") and not _done("reach") and not _done("long_arm") and not _done("both_guns") and not _done("spree") and not _done("personal") and not _done("first_word"), first)
	_kill(foes[0], "pistol", "deagle", {dist = 1.5, low = true, found = true})
	foes[0].set_meta("cold", true)
	check(_done("in_face") and not _done("reach") and not _done("both_guns"), "one from five feet: In their face (%s)" % _why("both_guns"))
	check(_done("big_iron") and _done("action_movie") and not _done("pump_only"), "with the Desert Eagle: Big iron and Straight to video, not Pump it up (%s)" % _why("pump_only"))
	check(_why("long_arm").contains("too close"), "and too close for Keep your distance")
	_kill(foes[1], "rifle", "m60", {dist = 20.0, low = true, found = true})
	foes[1].set_meta("cold", true)
	check(_done("reach") and _done("both_guns") and _done("low") and _done("borrowed") and not _done("big_iron") and _done("action_movie"), "a second from 66 feet, crouched, with an M60 off the floor: Reach out, Long and short, Low and slow, Borrowed iron")
	check(not _done("unaware") and t.unaware.hud_text().contains("2 / 3"), "Never knew: '%s'" % t.unaware.hud_text())
	_kill(foes[2], "knife", "knife")
	foes[2].set_meta("cold", true)
	_kill(foes[3], "knife", "knife")
	check(_done("unaware") and _done("spree") and not _done("whirlwind"), "four in no time, three who never knew: Never knew, Killing spree; a Whirlwind takes five")
	check(not _done("butcher") and _why("butcher") == "2 of 3", "Butcher's bill: %s" % _why("butcher"))
	foes[1].set_meta("bonus_by", {kind = "knife", id = "knife"})
	check(_done("butcher"), "a third with the knife: done")

	# --- one gun each
	await _house(["long_arm", "pump_only", "double_trouble", "hitman", "personal", "flawless", "dead_quiet", "no_reload"], 1357)
	_fire(4, null, 0.3)
	for i in 3:
		t.flawless._on_impact({shooter = pl.get_rid(), collider = foes[0].find_children("*", "Hitbox", true, false)[0], bullet = i + 1, ammo = AmmoType.new()})
	check(_done("flawless"), "three of four on target and not a scratch: Flawless")
	_fire(1, null, 0.3)
	check(not _done("flawless") and _why("flawless").contains("%"), "three of five isn't (%s)" % _why("flawless"))
	_kill(foes[0], "shotgun", "spas12", {dist = 12.0})
	check(_done("pump_only") and _done("long_arm") and not _done("double_trouble"), "a SPAS-12 from 40 feet: Pump it up, Keep your distance")
	foes[0].set_meta("bonus_by", {kind = "shotgun", id = "sawedoff", dist = 3.0})
	check(_done("double_trouble") and not _done("pump_only") and not _done("hitman"), "the sawed-off: Double trouble only")
	foes[0].set_meta("bonus_by", {kind = "pistol", id = "m9", dist = 3.0})
	check(_done("hitman"), "a quiet pistol: Hitman")
	var lead: Array = foes.filter(func(e): return e.rank == "leader")
	check(lead.size() == 1 and not _done("personal"), "their leader's alive: not Personal yet")
	_kill(lead[0], "pistol", "m9")
	check(_why("personal").contains("knife"), "shot: no (%s)" % _why("personal"))
	lead[0].set_meta("bonus_by", {kind = "knife", id = "knife"})
	check(_done("personal"), "knifed: done")
	check(_done("dead_quiet") and _done("no_reload"), "nobody fired at you, and you never reloaded")

	# --- what gets noticed for real: a round into someone who hadn't seen you, a gun off the floor
	await _house(["unaware", "borrowed", "low"], 8642)
	var e = foes[0]
	e.target = pl
	e.awareness = 0.0
	e.take_hit(_round(e))
	check(bool(e.get_meta("cold", false)), "a round into someone who hadn't noticed: he never knew")
	var e2 = foes[1]
	e2.target = pl
	e2.awareness = 1.0
	e2.take_hit(_round(e2))
	e2.awareness = 0.0
	e2.take_hit(_round(e2))
	check(not bool(e2.get_meta("cold", true)), "one who had, did, whatever he's forgotten since")
	check(not bool(t.borrowed._gun_tag().get("found", true)), "the gun you came with isn't borrowed")
	var g: Dictionary = load("res://scripts/zombies/zombie_kit.gd").make_gun("m9")
	pl.character.equipment.arm(g.item)
	pl._set_weapon("pistol")
	await ticks(3)
	check(bool(t.borrowed._gun_tag().get("found", false)), "one you picked up in there is")
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)


func _round(e) -> Dictionary:
	return {ammo = AmmoDB.get_ammo("45_1_fmj230"), zone = "arm_l", damage = 1.0, result = "stopped", bone = "", organs = [],
		wound = {zone = "arm_l", bone = "", rate = 0.0, heavy = false, through = false, lost = 0.0}, position = e.global_position + Vector3(0, 1.2, 0), exit_pos = null,
		normal = Vector3.UP, collider = e.find_children("*", "Hitbox", true, false)[0], direction = Vector3.FORWARD, shooter = pl.get_rid(), distance = 12.0, bullet = 1}
