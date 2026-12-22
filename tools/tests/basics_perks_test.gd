extends SceneTree
## Basics perks: a new character has to learn sprinting, the crosshair, the ammo counter,
## the stamina meter, the body diagram and the hostile count (1 point each, their own tab).
## Older characters, test levels and tests know them already. Checks the rules and saving,
## then in the range: none of them work or show until bought; then a mission's objective
## line without and with Head Count.
## Run: godot --headless --fixed-fps 60 -s tools/tests/basics_perks_test.gd

var f := 0
var fails := 0
var rs
var house
var P
var stage := 0
var wait := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shooting_range.tscn").instantiate()
	root.add_child(rs)


func _hud() -> Node:
	for c in rs.get_children():
		if c.get_script() == load("res://scripts/hud.gd"):
			return c
	return null


func _press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.action_press(action)


func _release(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = false
	Input.parse_input_event(ev)
	Input.action_release(action)


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		check(PerkDB.TREES[0] == "basics" and PerkDB.in_tree("basics").size() == 6, "a Basics tab first, with six perks")
		check(PerkDB.PERKS.size() >= 114, "%d perks in all" % PerkDB.PERKS.size())
		var old := Perks.new()
		var ok := true
		for b in Perks.BASICS:
			ok = ok and old.has(b) and Perks.cost(b) == 1
		check(ok and old.points_spent() == 0, "an older character knows every basic, free; each costs 1 point")
		check(old.why_not("basic_sprint") == "You have this one", "and can't buy them again")
		var from_old := Perks.from_dict({xp = 500, owned = ["braced"]})
		check(not from_old.fresh and from_old.has("basic_ammo"), "an old save (no 'fresh') keeps them")
		var fresh := Perks.new()
		fresh.fresh = true
		ok = true
		for b in Perks.BASICS:
			ok = ok and not fresh.has(b)
		check(ok, "a new character knows none of them")
		check(fresh.why_not("basic_sprint").begins_with("Costs 1 point"), "level 0: no points yet ('%s')" % fresh.why_not("basic_sprint"))
		fresh.gain(Perks.xp_for(1))
		check(fresh.buy("basic_sprint") and fresh.has("basic_sprint") and fresh.points_left() == 0, "level 1: one point buys Sprint")
		var fresh2 := Perks.new()
		fresh2.fresh = true
		fresh2.gain(Perks.xp_for(4))
		check(fresh2.why_not("shoulder_check") == "Learn Sprint (Basics) first", "Shoulder Check needs Sprint first")
		var back := Perks.from_dict(fresh.to_dict())
		check(back.fresh and back.has("basic_sprint") and not back.has("basic_crosshair"), "saved and loaded: still learning, Sprint kept")
		P = root.get_node("/root/Profiles")
		P.dir = "user://test_basics/"
		DirAccess.make_dir_recursive_absolute(P.dir)
		for fn in DirAccess.get_files_at(P.dir):
			DirAccess.remove_absolute(P.dir + fn)
		var prof: Profile = P.create("Rookie", Appearance.new(), false)
		check(prof.perks.fresh and not prof.perks.has("basic_crosshair"), "Profiles.create: a new character starts without them")
		check(P.load_profile(prof.id).perks.fresh, "and the save says so")
		# In the range, playing a fresh character.
		var p = rs.player
		p.perks = Perks.new()
		p.perks.fresh = true
	if f == 10:
		var p = rs.player
		var hud = _hud()
		check(not hud._crosshair.visible, "no crosshair")
		check(not hud._ammo_big.visible and not hud._ammo_info.visible, "no ammo counter")
		check(not hud._stamina_bg.visible, "no stamina meter")
		check(not hud._body["thorax"].visible and not hud._body_text.visible, "no body diagram")
		_press("move_forward")
	if f == 14:
		_press("sprint")
	if f == 16:
		_release("sprint")
	if f == 30:
		var p = rs.player
		check(not p.sprinting, "L3 doesn't sprint")
		_release("move_forward")
		for b in Perks.BASICS:
			p.perks.owned.append(b)
	if f == 36:
		var p = rs.player
		var hud = _hud()
		check(hud._crosshair.visible and hud._ammo_big.visible and hud._stamina_bg.visible and hud._body["thorax"].visible,
			"bought: the crosshair, the ammo counter, the stamina meter and the body diagram show")
		_press("move_forward")
	if f == 40:
		_press("sprint")
	if f == 42:
		_release("sprint")
	if f == 56:
		var p = rs.player
		check(p.sprinting, "and L3 sprints")
		_release("move_forward")
		rs.queue_free()
		house = load("res://scenes/suburban_house.tscn").instantiate()
		root.add_child(house)
		stage = 1
		wait = f + 40
	if stage == 1 and f == wait:
		house.player.perks.fresh = true
		house.player.perks.owned.clear()
		wait = f + 10
		stage = 2
	if stage == 2 and f == wait:
		var t: String = house._hud.objective_text
		check(t.begins_with("Clear the building") and not t.contains("Hostiles"), "a mission without Head Count: '%s'" % t)
		house.player.perks.owned.append("basic_head_count")
		wait = f + 10
		stage = 3
	if stage == 3 and f == wait:
		var t: String = house._hud.objective_text
		check(t.begins_with("Hostiles: "), "with it: '%s'" % t)
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
